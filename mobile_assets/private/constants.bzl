"""Name helpers shared by the constant generators."""

_SWIFT_KEYWORDS = [
    "actor",
    "any",
    "as",
    "associatedtype",
    "async",
    "await",
    "break",
    "case",
    "catch",
    "class",
    "continue",
    "default",
    "defer",
    "deinit",
    "do",
    "else",
    "enum",
    "extension",
    "fallthrough",
    "false",
    "fileprivate",
    "for",
    "func",
    "guard",
    "if",
    "import",
    "in",
    "init",
    "inout",
    "internal",
    "is",
    "let",
    "macro",
    "nil",
    "nonisolated",
    "open",
    "operator",
    "package",
    "precedencegroup",
    "private",
    "protocol",
    "public",
    "repeat",
    "rethrows",
    "return",
    "self",
    "Self",
    "some",
    "static",
    "struct",
    "subscript",
    "super",
    "switch",
    "throw",
    "throws",
    "true",
    "try",
    "typealias",
    "var",
    "where",
    "while",
]

def lower_camel(name):
    """Converts an asset identifier to lowerCamelCase."""
    parts = name.split("_")
    result = ""
    for part in parts:
        if not part:
            continue
        if not result:
            result = part[:1].lower() + part[1:]
        else:
            result += part[:1].upper() + part[1:]
    return result or "asset"

def swift_case_name(name):
    """A valid Swift enum case name for an asset identifier."""
    value = lower_camel(name)
    if value in _SWIFT_KEYWORDS:
        value += "_"
    return value

def case_names(keys, kind):
    """Pairs every key with its Swift case name, failing on collisions.

    Args:
        keys: Asset identifiers.
        kind: Human-readable asset kind, used in the error message.

    Returns:
        A list of (key, case name) tuples in input order.
    """
    result = []
    seen = {}
    for key in keys:
        name = swift_case_name(key)
        if name in seen:
            fail("duplicate Swift case '{}' for {} '{}' and '{}'".format(name, kind, seen[name], key))
        seen[name] = key
        result.append((key, name))
    return result
