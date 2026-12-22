load("//mobile_assets/private:manifest.bzl", "parse_manifest")

_VALID = """{
  "schema_version": 1,
  "app_icon": "icons/app.svg",
  "images": [
    { "name": "logo", "base": "images/logo.png", "dark": "images/logo_dark.png" }
  ],
  "colors": [
    { "name": "brand", "base": "#0A141E", "dark": "#F0F0F080" }
  ],
  "strings": {
    "base_language": "en",
    "resources": [
      { "key": "greeting", "values": { "en": "Hello", "it": "Ciao" } }
    ]
  },
  "others": ["fonts/Inter.ttf"]
}"""

_INVALID_SCHEMA = """{
  "schema_version": 2,
  "app_icon": "icons/app.svg"
}"""

_INVALID_UNKNOWN_KEY = """{
  "schema_version": 1,
  "app_icon": "icons/app.svg",
  "foo": 1
}"""

_INVALID_DUPLICATE = """{
  "schema_version": 1,
  "app_icon": "icons/app.svg",
  "colors": [
    { "name": "brand", "base": "#000000" },
    { "name": "brand", "base": "#ffffff" }
  ]
}"""

_INVALID_PATH = """{
  "schema_version": 1,
  "app_icon": "../icons/app.svg"
}"""

_INVALID_COLOR = """{
  "schema_version": 1,
  "app_icon": "icons/app.svg",
  "colors": [
    { "name": "brand", "base": "#12345" }
  ]
}"""

_INVALID_KEY = """{
  "schema_version": 1,
  "app_icon": "icons/app.svg",
  "strings": {
    "resources": [
      { "key": "1bad", "values": { "en": "Hello" } }
    ]
  }
}"""

_CASES = [
    ("valid", _VALID, ""),
    ("invalid_schema", _INVALID_SCHEMA, "schema_version must be 1"),
    ("invalid_unknown_key", _INVALID_UNKNOWN_KEY, "unknown key 'foo'"),
    ("invalid_duplicate", _INVALID_DUPLICATE, "duplicate name 'brand'"),
    ("invalid_path", _INVALID_PATH, "app_icon: expected a relative path"),
    ("invalid_color", _INVALID_COLOR, "expected #RRGGBB or #RRGGBBAA"),
    ("invalid_key", _INVALID_KEY, "invalid key '1bad'"),
]

def _manifest_test_impl(ctx):
    result = parse_manifest(json.decode(ctx.attr.document))
    errors = "\n".join(result.errors)

    if ctx.attr.expect_error:
        if not errors:
            return [AnalysisTestResultInfo(success = False, message = "expected an error")]
        if ctx.attr.expect_error not in errors:
            return [AnalysisTestResultInfo(
                success = False,
                message = "expected '%s' in:\n%s" % (ctx.attr.expect_error, errors),
            )]
        return [AnalysisTestResultInfo(success = True, message = "")]

    if errors:
        return [AnalysisTestResultInfo(success = False, message = errors)]
    return [AnalysisTestResultInfo(success = True, message = "")]

manifest_test = rule(
    implementation = _manifest_test_impl,
    analysis_test = True,
    test = True,
    attrs = {
        "document": attr.string(mandatory = True),
        "expect_error": attr.string(),
    },
)

def manifest_test_suite(name):
    """Declares one test per manifest fixture."""
    for case_name, document, expect_error in _CASES:
        manifest_test(
            name = case_name + "_test",
            document = document,
            expect_error = expect_error,
        )
    native.test_suite(name = name)
