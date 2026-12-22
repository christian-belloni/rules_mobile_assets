load("@aspect_bazel_lib//lib:copy_file.bzl", "COPY_FILE_TOOLCHAINS")
load("//mobile_assets/toolchains:resizer_toolchain.bzl", "RESIZER_TOOLCHAIN_TYPE")
load(":apple.bzl", "generate_colors", "generate_images", "generate_others", "generate_strings")
load(":common.bzl", "COMMON_ATTRS")
load(":providers.bzl", "ColorProvider", "ColorResourceProvider", "ImageResourceProvider", "LocalizationProvider", "LocalizationResourceProvider", "SharedAssetProvider")

def _macos_assets_impl(ctx):
    resources = ctx.attr.resources[SharedAssetProvider]
    resource_path = "%s/Resources.xcassets" % ctx.attr.name
    root_contents = ctx.actions.declare_file("%s/Contents.json" % resource_path)

    ctx.actions.write(output = root_contents, content = EMPTY_CONTENTS)

    icon = _generate_macos_app_icon(ctx, resources.app_icon, resource_path)

    images = generate_images(ctx, resources.images, resource_path)

    colors = generate_colors(ctx, resources.colors, resource_path)

    strings = generate_strings(ctx, resources.strings, "%s/Localizations" % ctx.attr.name)
    others = []
    if resources.others != None:
        others = generate_others(ctx, resources.others)

    return DefaultInfo(
        files = depset(images + icon + [root_contents] + colors + strings + others),
    )

macos_assets = rule(
    implementation = _macos_assets_impl,
    attrs = {
        "_apple_image_template": attr.label(default = "@rules_mobile_assets//mobile_assets/private/templates:apple_image_template.tpl", allow_single_file = True),
        "_apple_color_template": attr.label(default = "@rules_mobile_assets//mobile_assets/private/templates:apple_color_template.tpl", allow_single_file = True),
    } | COMMON_ATTRS,
    toolchains = COPY_FILE_TOOLCHAINS + [RESIZER_TOOLCHAIN_TYPE],
)

EMPTY_CONTENTS = """
{
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""

APP_ICON_CONTENTS = """
{
  "images" : [
    {
      "filename" : "16.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "16x16"
    },
    {
      "filename" : "16x2.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "16x16"
    },
    {
      "filename" : "32.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "32x32"
    },
    {
      "filename" : "32x2.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "32x32"
    },
    {
      "filename" : "128.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "128x128"
    },
    {
      "filename" : "128x2.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "128x128"
    },
    {
      "filename" : "256.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "256x256"
    },
    {
      "filename" : "256x2.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "256x256"
    },
    {
      "filename" : "512.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "512x512"
    },
    {
      "filename" : "512x2.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "512x512"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""

SIZES = {
    "16.png": "16x16",
    "16x2.png": "32x32",
    "32.png": "32x32",
    "32x2.png": "64x64",
    "128.png": "128x128",
    "128x2.png": "256x256",
    "256.png": "256x256",
    "256x2.png": "512x512",
    "512.png": "512x512",
    "512x2.png": "1024x1024",
}

def _generate_macos_app_icon(ctx, app_icon, common_directory):
    base_directory = "%s/AppIcon.appiconset" % common_directory

    contents_json = ctx.actions.declare_file("%s/Contents.json" % base_directory)

    ctx.actions.write(output = contents_json, content = APP_ICON_CONTENTS)

    icons = []

    args = ctx.actions.args()
    args.add("resize")
    args.add("--svg", app_icon)
    for filename in SIZES:
        size = SIZES[filename].split("x")[0]
        icon = ctx.actions.declare_file("{}/{}".format(base_directory, filename))
        args.add("--size", size)
        args.add("--out", icon)
        icons.append(icon)

    # One process parses the SVG once and renders every size.
    ctx.actions.run(
        inputs = [app_icon],
        arguments = [args],
        executable = ctx.toolchains[RESIZER_TOOLCHAIN_TYPE].resizer,
        outputs = icons,
        mnemonic = "GenerateIcon",
        execution_requirements = {"supports-path-mapping": "1"},
    )

    return [contents_json] + icons
