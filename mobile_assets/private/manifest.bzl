"""Parses and validates the JSON asset manifest.

The manifest is consumed by the `mobile_assets` module extension, which
renders a BUILD file of regular asset rules. `parse_manifest` is pure so it can
be unit tested without a repository rule.
"""

SCHEMA_VERSION = 1

_ALLOWED_KEYS = ["app_icon", "colors", "images", "others", "schema_version", "strings"]

_IDENTIFIER_START = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_"
_IDENTIFIER_CHARS = _IDENTIFIER_START + "0123456789"
_HEX_CHARS = "0123456789abcdefABCDEF"

def _result(manifest, errors):
    return struct(manifest = manifest, errors = errors)

def _is_identifier(value):
    if type(value) != "string" or not value:
        return False
    if value[0] not in _IDENTIFIER_START:
        return False
    for char in value.elems():
        if char not in _IDENTIFIER_CHARS:
            return False
    return True

def _is_path(value):
    """A relative POSIX path inside the manifest's package."""
    if type(value) != "string" or not value:
        return False
    if value.startswith("/") or value.startswith("./") or "\\" in value:
        return False
    for part in value.split("/"):
        if part in ["", ".", ".."]:
            return False
    return True

def _parse_color(value, where, errors):
    if type(value) != "string" or not value.startswith("#") or len(value) not in [7, 9]:
        errors.append("%s: expected #RRGGBB or #RRGGBBAA, got %s" % (where, value))
        return None
    digits = value[1:]
    for char in digits.elems():
        if char not in _HEX_CHARS:
            errors.append("%s: invalid hex color %s" % (where, value))
            return None
    alpha = 255
    if len(digits) == 8:
        alpha = int(digits[6:8], 16)
    return {
        "alpha": alpha,
        "red": int(digits[0:2], 16),
        "green": int(digits[2:4], 16),
        "blue": int(digits[4:6], 16),
    }

def _parse_images(data, files, errors):
    images = []
    seen = {}
    values = data.get("images", [])
    if type(values) != "list":
        errors.append("images: expected a list")
        return images

    for index, image in enumerate(values):
        where = "images[%d]" % index
        if type(image) != "dict":
            errors.append("%s: expected an object" % where)
            continue
        name = image.get("name")
        if not _is_identifier(name):
            errors.append("%s: invalid name '%s'" % (where, name))
        elif name in seen:
            errors.append("%s: duplicate name '%s'" % (where, name))
        else:
            seen[name] = True

        base = image.get("base")
        if not _is_path(base):
            errors.append("%s.base: expected a relative path" % where)
            base = None
        else:
            files[base] = True

        dark = image.get("dark")
        if dark != None:
            if not _is_path(dark):
                errors.append("%s.dark: expected a relative path" % where)
                dark = None
            else:
                files[dark] = True

        if name and base:
            images.append({"name": name, "base": base, "dark": dark})
    return images

def _parse_colors(data, errors):
    colors = []
    seen = {}
    values = data.get("colors", [])
    if type(values) != "list":
        errors.append("colors: expected a list")
        return colors

    for index, color in enumerate(values):
        where = "colors[%d]" % index
        if type(color) != "dict":
            errors.append("%s: expected an object" % where)
            continue
        name = color.get("name")
        if not _is_identifier(name):
            errors.append("%s: invalid name '%s'" % (where, name))
        elif name in seen:
            errors.append("%s: duplicate name '%s'" % (where, name))
        else:
            seen[name] = True

        base = _parse_color(color.get("base"), where + ".base", errors)
        dark = None
        if "dark" in color:
            dark = _parse_color(color.get("dark"), where + ".dark", errors)

        if name and base:
            colors.append({"name": name, "base": base, "dark": dark})
    return colors

def _parse_strings(data, errors):
    strings = {"base_language": "en", "resources": []}
    value = data.get("strings", {})
    if type(value) != "dict":
        errors.append("strings: expected an object")
        return strings

    base_language = value.get("base_language", "en")
    if type(base_language) != "string" or not base_language:
        errors.append("strings.base_language: expected a non-empty string")
    else:
        strings["base_language"] = base_language

    resources = value.get("resources", [])
    if type(resources) != "list":
        errors.append("strings.resources: expected a list")
        return strings

    seen = {}
    for index, resource in enumerate(resources):
        where = "strings.resources[%d]" % index
        if type(resource) != "dict":
            errors.append("%s: expected an object" % where)
            continue
        key = resource.get("key")
        if not _is_identifier(key):
            errors.append("%s: invalid key '%s'" % (where, key))
        elif key in seen:
            errors.append("%s: duplicate key '%s'" % (where, key))
        else:
            seen[key] = True

        values = resource.get("values")
        if type(values) != "dict" or not values:
            errors.append("%s.values: expected a non-empty object" % where)
            continue
        for lang, text in values.items():
            if type(lang) != "string" or not lang:
                errors.append("%s.values: invalid language '%s'" % (where, lang))
            if type(text) != "string":
                errors.append("%s.values.%s: expected a string" % (where, lang))

        if key:
            strings["resources"].append({"key": key, "values": values})
    return strings

def parse_manifest(data):
    """Validates a decoded manifest.

    Args:
        data: The JSON document decoded with `json.decode`.

    Returns:
        A struct with `manifest` (the normalized dict, or None) and `errors`
        (a list of human-readable messages).
    """
    errors = []
    if type(data) != "dict":
        return _result(None, ["manifest must be a JSON object"])

    for key in data.keys():
        if key not in _ALLOWED_KEYS:
            errors.append("unknown key '%s'" % key)

    if data.get("schema_version") != SCHEMA_VERSION:
        errors.append("schema_version must be %d" % SCHEMA_VERSION)

    files = {}
    app_icon = data.get("app_icon")
    if not _is_path(app_icon):
        errors.append("app_icon: expected a relative path")
        app_icon = None
    else:
        files[app_icon] = True

    images = _parse_images(data, files, errors)
    colors = _parse_colors(data, errors)
    strings = _parse_strings(data, errors)

    others = data.get("others", [])
    if type(others) != "list":
        errors.append("others: expected a list")
        others = []
    else:
        for index, other in enumerate(others):
            if not _is_path(other):
                errors.append("others[%d]: expected a relative path" % index)
            else:
                files[other] = True

    manifest = {
        "schema_version": SCHEMA_VERSION,
        "app_icon": app_icon,
        "images": images,
        "colors": colors,
        "strings": strings,
        "others": [other for other in others if _is_path(other)],
        "files": sorted(files.keys()),
    }
    return _result(manifest, errors)
