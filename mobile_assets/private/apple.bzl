load("@aspect_bazel_lib//lib:copy_file.bzl", "copy_file_action")
load("@aspect_bazel_lib//lib:strings.bzl", "hex")
load(":common.bzl", "copy_image")
load(":providers.bzl", "ColorProvider", "ColorResourceProvider", "ImageResourceProvider", "LocalizationProvider", "LocalizationResourceProvider", "SharedAssetProvider")

def generate_images(ctx, images, common_directory):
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
    base_image = image.base_image[DefaultInfo].files.to_list()[0]
    dark_image = base_image
    if image.dark_theme != None:
        dark_image = image.dark_theme[DefaultInfo].files.to_list()[0]

    base_image_name = base_image.basename.split(".")[0]

    resource_path = "{}/{}.imageset".format(common_directory, base_image_name)

    base_image_dest = ctx.actions.declare_file("{}/base.png".format(resource_path))

    copy_image(ctx = ctx, image = base_image, dest = base_image_dest)

    dark_image_dest = ctx.actions.declare_file("{}/dark.png".format(resource_path))

    copy_image(ctx = ctx, image = dark_image, dest = dark_image_dest)

    contents_json = ctx.actions.declare_file("{}/Contents.json".format(resource_path))
    ctx.actions.expand_template(
        template = ctx.file._apple_image_template,
        output = contents_json,
        substitutions = {},
    )

    return [base_image_dest, dark_image_dest, contents_json]

def generate_colors(ctx, colors, common_directory):
    ret = []
    for color in colors:
        values = _generate_color(ctx, color[ColorResourceProvider], common_directory)
        for v in values:
            ret.append(v)
    return ret

COLOR_CONTENTS = """
{
  "colors" : [
    {
      "color" : {
        "color-space" : "display-p3",
        "components" : {
          "alpha" : "{ALPHA}",
          "blue" : "{BLUE}",
          "green" : "{GREEN}",
          "red" : "{RED}"
        }
      },
      "idiom" : "universal"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "color" : {
        "color-space" : "display-p3",
        "components" : {
          "alpha" : "{D_ALPHA}",
          "blue" : "{D_BLUE}",
          "green" : "{D_GREEN}",
          "red" : "{D_RED}"
        }
      },
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""

def _hex(color):
    value = hex(color).replace("0x", "")
    if len(value) != 2:
        return "0x0{}".format(value)
    else:
        return "0x{}".format(value)

def _generate_color(ctx, color, common_directory):
    name = color.name

    _color = color
    color = _color.base[ColorProvider]

    base_alpha = "{}".format(color.alpha)
    base_red = _hex(color.red)
    base_green = _hex(color.green)
    base_blue = _hex(color.blue)

    color = _color.base[ColorProvider]
    if _color.dark != None:
        color = _color.dark[ColorProvider]

    dark_alpha = "{}".format(color.alpha)
    dark_red = _hex(color.red)
    dark_green = _hex(color.green)
    dark_blue = _hex(color.blue)

    contents_json = ctx.actions.declare_file("{}/{}.colorset/Contents.json".format(common_directory, name))

    ctx.actions.expand_template(
        template = ctx.file._apple_color_template,
        output = contents_json,
        substitutions = {
            "{ALPHA}": base_alpha,
            "{RED}": base_red,
            "{GREEN}": base_green,
            "{BLUE}": base_blue,
            "{D_ALPHA}": dark_alpha,
            "{D_RED}": dark_red,
            "{D_GREEN}": dark_green,
            "{D_BLUE}": dark_blue,
        },
    )

    return [contents_json]

KNOWN_KEYS = [
    "NSCameraUsageDescription",
    "NSMicrophoneUsageDescription",
    "NSPhotoLibraryUsageDescription",
    "NSAppleMusicUsageDescription",
]

def _acc_lang(ctx, strings, common_directory, lang):
    out_file = ctx.actions.declare_file("{}/{}.lproj/Localizable.strings".format(common_directory, lang))
    out_file_plist = ctx.actions.declare_file("{}/{}.lproj/InfoPlist.strings".format(common_directory, lang))
    format = ""
    format_plist = ""
    for vals in strings.localizations:
        vals = vals[LocalizationResourceProvider]
        if lang not in vals.values:
            continue
        val = vals.values[lang]
        key = vals.key
        if key in KNOWN_KEYS:
            format_plist += "\"{}\" = \"{}\";\n".format(key, val)
        else:
            format += "\"{}\" = \"{}\";\n".format(key, val)

    ctx.actions.write(output = out_file, content = format)
    ctx.actions.write(output = out_file_plist, content = format_plist)
    return [out_file, out_file_plist]

def _languages(strings):
    langs = {}
    for localization in strings.localizations:
        for lang in localization[LocalizationResourceProvider].values:
            langs[lang] = True
    return sorted(langs.keys())

def generate_strings(ctx, strings, common_directory):
    strings = strings[LocalizationProvider]
    files = []
    for lang in _languages(strings):
        files += _acc_lang(ctx, strings, common_directory, lang)
    return files

def generate_others(ctx, others):
    files = []
    seen = {}
    for other in others:
        other = other.files.to_list()[0]
        if other.basename in seen:
            fail("duplicate asset '{}': two files with the same basename would overwrite each other".format(other.basename))
        seen[other.basename] = True
        files.append(generate_other(ctx, other))
    return files

def generate_other(ctx, other):
    other_dest = ctx.actions.declare_file(other.basename)

    copy_file_action(ctx, src = other, dst = other_dest)

    return other_dest

PLIST_TEMPLATE = """
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
{CONTENT}</dict>
</plist>
"""

PLIST_KEY_TEMPLATE = """    <key>{KEY}</key>
    <string>{VALUE}</string>
"""

def _additional_plist_impl(ctx):
    resources = ctx.attr.resources[SharedAssetProvider]
    strings = resources.strings[LocalizationProvider]
    lang = strings.base_language
    format = ""
    for pair in strings.localizations:
        pair = pair[LocalizationResourceProvider]
        key = pair.key
        value = pair.values[lang]
        value = value.replace("&", "&amp;")

        if key in KNOWN_KEYS:
            format += PLIST_KEY_TEMPLATE.replace("{KEY}", key).replace("{VALUE}", value)

    out = ctx.actions.declare_file("Info_%s.plist" % ctx.attr.name)
    format = PLIST_TEMPLATE.replace("{CONTENT}", format)
    ctx.actions.write(output = out, content = format)

    return DefaultInfo(files = depset([out]))

additional_plist = rule(
    implementation = _additional_plist_impl,
    attrs = {
        "resources": attr.label(mandatory = True, providers = [SharedAssetProvider]),
    },
    output_to_genfiles=True
)
