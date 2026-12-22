load(":providers.bzl", "ColorProvider", "ColorResourceProvider", "ImageResourceProvider", "LocalizationProvider", "LocalizationResourceProvider", "SharedAssetProvider")

def _shared_assets_impl(ctx):
    return SharedAssetProvider(
        app_icon = ctx.file.app_icon,
        images = ctx.attr.images,
        strings = ctx.attr.strings,
        colors = ctx.attr.colors,
        others = ctx.files.others,
    )

shared_assets = rule(
    implementation = _shared_assets_impl,
    attrs = {
        "app_icon": attr.label(allow_single_file = True, mandatory = True),
        "images": attr.label_list(allow_files = True, providers = [ImageResourceProvider]),
        "strings": attr.label(mandatory = True, providers = [LocalizationProvider]),
        "colors": attr.label_list(providers = [ColorResourceProvider]),
        "others": attr.label_list(allow_files = True),
    },
)

def _image_resource_impl(ctx):
    name = ctx.attr.resource_name
    if not name:
        name = ctx.file.base_image.basename.split(".")[0]
    return ImageResourceProvider(
        name = name,
        base_image = ctx.file.base_image,
        dark_theme = ctx.file.dark_theme,
    )

image_resource = rule(
    implementation = _image_resource_impl,
    attrs = {
        "base_image": attr.label(mandatory = True, allow_single_file = True),
        "dark_theme": attr.label(allow_single_file = True),
        "resource_name": attr.string(
            doc = "Resource name; defaults to the base image's basename without extension.",
        ),
    },
)

def _color_asset_impl(ctx):
    return ColorProvider(
        alpha = ctx.attr.alpha,
        red = ctx.attr.red,
        green = ctx.attr.green,
        blue = ctx.attr.blue,
    )

color_asset = rule(
    implementation = _color_asset_impl,
    attrs = {
        "alpha": attr.int(mandatory = True),
        "red": attr.int(mandatory = True),
        "green": attr.int(mandatory = True),
        "blue": attr.int(mandatory = True),
    },
)

def _color_resource_impl(ctx):
    return ColorResourceProvider(
        name = ctx.attr.resource_name or ctx.attr.name,
        base = ctx.attr.base_color,
        dark = ctx.attr.dark_theme,
    )

color_resource = rule(
    implementation = _color_resource_impl,
    attrs = {
        "base_color": attr.label(mandatory = True),
        "dark_theme": attr.label(),
        "resource_name": attr.string(
            doc = "Resource name; defaults to the target name.",
        ),
    },
)

def _string_resource(ctx):
    return LocalizationResourceProvider(
        key = ctx.attr.key or ctx.attr.name,
        values = ctx.attr.values,
    )

string_resource = rule(
    implementation = _string_resource,
    attrs = {
        "values": attr.string_dict(mandatory = True),
        "key": attr.string(
            doc = "Resource key; defaults to the target name.",
        ),
    },
)

def _string_collection_impl(ctx):
    return LocalizationProvider(
        base_language = ctx.attr.base_language,
        localizations = ctx.attr.localizations,
    )

string_collection = rule(
    implementation = _string_collection_impl,
    attrs = {
        "base_language": attr.string(default = "en"),
        "localizations": attr.label_list(),
    },
)
