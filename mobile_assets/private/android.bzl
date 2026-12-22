load("@aspect_bazel_lib//lib:copy_file.bzl", "COPY_FILE_TOOLCHAINS")
load("@aspect_bazel_lib//lib:strings.bzl", "hex")
load("//mobile_assets/toolchains:resizer_toolchain.bzl", "RESIZER_TOOLCHAIN_TYPE")
load(":common.bzl", "COMMON_ATTRS", "copy_image", "generate_others")
load(":providers.bzl", "ColorProvider", "ColorResourceProvider", "ImageResourceProvider", "LocalizationProvider", "LocalizationResourceProvider", "SharedAssetProvider")

def _android_assets_impl(ctx):
    resources = ctx.attr.resources[SharedAssetProvider]

    base_path = "%s/res" % ctx.attr.name

    strings = _generate_strings(ctx, resources.strings, base_path)
    colors = _generate_colors(ctx, resources.colors, base_path)
    images = _generate_images(ctx, resources.images, base_path)
    icons = _generate_app_icons(ctx, resources.app_icon, base_path)
    others = generate_others(ctx, resources.others)

    return DefaultInfo(
        files = depset(direct = strings + colors + images + icons + others),
    )

SIZES = {
    "xxxhdpi": 192,
    "xxhdpi": 144,
    "xhdpi": 96,
    "hdpi": 72,
    "mdpi": 48,
}

def _generate_app_icons(ctx, app_icon, common_directory):
    icons = []
    sizes = []
    for size_folder in SIZES:
        icons.append(ctx.actions.declare_file("{}/mipmap-{}/ic_launcher.webp".format(common_directory, size_folder)))
        sizes.append(SIZES[size_folder])

    args = ctx.actions.args()
    args.add("resize")
    args.add("--svg", app_icon)
    for size, icon in zip(sizes, icons):
        args.add("--size", str(size))
        args.add("--out", icon)
    args.add("--webp")

    # One process parses the SVG once and renders every density.
    ctx.actions.run(
        inputs = [app_icon],
        arguments = [args],
        executable = ctx.toolchains[RESIZER_TOOLCHAIN_TYPE].resizer,
        outputs = icons,
        mnemonic = "GenerateIcon",
        execution_requirements = {"supports-path-mapping": "1"},
    )

    return icons

def _generate_images(ctx, images, common_directory):
    ret = []
    seen = {}
    for image in images:
        values = _generate_image(ctx, image[ImageResourceProvider], common_directory)
        for v in values:
            if v.path in seen:
                fail("duplicate image output '{}': two image resources share the same basename".format(v.path))
            seen[v.path] = True
            ret.append(v)
    return ret

def _generate_image(ctx, image, common_directory):
    base_image = image.base_image
    dark_image = image.dark_theme or base_image

    base_image_dest = ctx.actions.declare_file("{}/drawable/{}.png".format(common_directory, image.name))

    copy_image(ctx = ctx, image = base_image, dest = base_image_dest)

    dark_image_dest = ctx.actions.declare_file("{}/drawable-night/{}.png".format(common_directory, image.name))

    copy_image(ctx = ctx, image = dark_image, dest = dark_image_dest)

    return [base_image_dest, dark_image_dest]

def _generate_colors(ctx, colors, common_directory):
    base_out = ctx.actions.declare_file("{}/values/colors.xml".format(common_directory))
    dark_out = ctx.actions.declare_file("{}/values-night/colors.xml".format(common_directory))

    format_base = ["<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<resources>\n"]
    format_dark = ["<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<resources>\n"]

    for color in colors:
        base, dark = _generate_color(ctx, color[ColorResourceProvider], common_directory)
        format_base.append(base)
        format_dark.append(dark)
    format_base.append("</resources>")
    format_dark.append("</resources>")

    ctx.actions.write(output = base_out, content = "".join(format_base))
    ctx.actions.write(output = dark_out, content = "".join(format_dark))

    return [base_out, dark_out]

def _generate_color(ctx, color, common_directory):
    name = color.name
    base = color.base[ColorProvider]
    dark = base
    if color.dark != None:
        dark = color.dark[ColorProvider]

    base_format = "<color name=\"{}\">#{}</color>\n".format(name, _rgb_to_hex(base))
    dark_format = "<color name=\"{}\">#{}</color>\n".format(name, _rgb_to_hex(dark))

    return (base_format, dark_format)

def _rgb_to_hex(color):
    return "{}{}{}{}".format(_hex(color.alpha), _hex(color.red), _hex(color.green), _hex(color.blue)).replace("0x", "")

def _hex(val):
    val = hex(val).replace("0x", "")
    if len(val) != 2:
        val = "0" + val
    return val

def _localization_entries(strings):
    """Groups (key, value) pairs by language in one pass."""
    entries = {}
    for localization in strings.localizations:
        localization = localization[LocalizationResourceProvider]
        for lang, value in localization.values.items():
            if lang not in entries:
                entries[lang] = []
            entries[lang].append((localization.key, value))
    return entries

def _generate_strings(ctx, strings, common_directory):
    strings = strings[LocalizationProvider]
    entries = _localization_entries(strings)
    files = []
    for lang in sorted(entries.keys()):
        files += _acc_lang(ctx, entries[lang], common_directory, lang)

    return files

def _acc_lang(ctx, entries, common_directory, lang):
    out_file = ctx.actions.declare_file("{}/values-{}/lang.xml".format(common_directory, lang))

    format = ["""<?xml version="1.0" encoding="utf-8"?>\n<resources>\n"""]
    for key, val in entries:
        format.append(write_entry(key, val))
    format.append("\n</resources>")
    ctx.actions.write(output = out_file, content = "".join(format))

    return [out_file]

def write_entry(key, val):
    val = val.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&apos;")
    return "<string name=\"{}\">{}</string>\n".format(key, val)

android_assets = rule(
    doc = "Extracts the necessary metadata from shared_assets and produces the required directory structure for android_{binary, library} resource_files",
    implementation = _android_assets_impl,
    attrs = COMMON_ATTRS,
    toolchains = COPY_FILE_TOOLCHAINS + [RESIZER_TOOLCHAIN_TYPE],
)
