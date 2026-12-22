load(
    "@rules_mobile_assets//mobile_assets:defs.bzl",
    "color_asset",
    "color_resource",
    "shared_assets",
    "string_collection",
    "string_resource",
)

LANGS = ["en", "fr", "de", "it", "es", "ja", "ko", "pt"]

def stress_assets(name, count = 200):
    """Defines a large asset bundle for profiling (manual target)."""
    localizations = []
    colors = []
    for i in range(count):
        key = "key_%d" % i
        string_resource(
            name = key,
            values = {
                lang: "value %d in %s" % (i, lang)
                for lang in LANGS
            },
        )
        localizations.append(":" + key)

        color = "color_%d" % i
        color_asset(
            name = color + "_base",
            alpha = 255,
            blue = (i * 7) % 256,
            green = (i * 3) % 256,
            red = i % 256,
        )
        color_resource(
            name = color,
            base_color = ":" + color + "_base",
        )
        colors.append(":" + color)

    string_collection(
        name = "strings",
        base_language = "en",
        localizations = localizations,
    )

    shared_assets(
        name = name,
        app_icon = "//tests/assets:icon.svg",
        colors = colors,
        strings = ":strings",
        visibility = ["//visibility:public"],
    )
