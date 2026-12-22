load("@aspect_bazel_lib//lib:copy_file.bzl", "COPY_FILE_TOOLCHAINS")
load("//mobile_assets/toolchains:resizer_toolchain.bzl", "RESIZER_TOOLCHAIN_TYPE")
load(":apple.bzl", "generate_colors", "generate_images", "generate_others", "generate_strings")
load(":common.bzl", "COMMON_ATTRS")
load(":providers.bzl", "ColorProvider", "ColorResourceProvider", "ImageResourceProvider", "LocalizationProvider", "LocalizationResourceProvider", "SharedAssetProvider")

def _ios_assets_impl(ctx):
    resources = ctx.attr.resources[SharedAssetProvider]
    resource_path = "%s/Resources.xcassets" % ctx.attr.name
    root_contents = ctx.actions.declare_file("%s/Contents.json" % resource_path)

    ctx.actions.write(output = root_contents, content = EMPTY_CONTENTS)

    icon = _generate_ios_app_icon(ctx, resources.app_icon, resource_path)

    images = generate_images(ctx, resources.images, resource_path)

    colors = generate_colors(ctx, resources.colors, resource_path)

    strings = generate_strings(ctx, resources.strings, "%s/Localizations" % ctx.attr.name)
    others = []
    if resources.others != None:
        others = generate_others(ctx, resources.others)

    return DefaultInfo(
        files = depset(images + icon + [root_contents] + colors + strings + others),
    )

ios_assets = rule(
    implementation = _ios_assets_impl,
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
      "filename" : "universal.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    },
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""

def _generate_ios_app_icon(ctx, app_icon, common_directory):
    base_directory = "%s/AppIcon.appiconset" % common_directory

    contents_json = ctx.actions.declare_file("%s/Contents.json" % base_directory)

    ctx.actions.write(output = contents_json, content = APP_ICON_CONTENTS)

    universal_icon = ctx.actions.declare_file("%s/universal.png" % base_directory)

    args = ctx.actions.args()
    args.add("resize")
    args.add("--svg", app_icon)
    args.add("--size", "1024")
    args.add("--out", universal_icon)

    ctx.actions.run(
        inputs = [app_icon],
        arguments = [args],
        executable = ctx.toolchains[RESIZER_TOOLCHAIN_TYPE].resizer,
        outputs = [universal_icon],
        mnemonic = "GenerateIcon",
        execution_requirements = {"supports-path-mapping": "1"},
    )

    return [universal_icon, contents_json]
