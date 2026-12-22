"""Repository rule that renders an asset manifest into real asset rules."""

load(":manifest.bzl", "parse_manifest")

def _quote(value):
    value = value.replace("\\", "\\\\")
    value = value.replace("\"", "\\\"")
    value = value.replace("\n", "\\n")
    value = value.replace("\t", "\\t")
    return "\"%s\"" % value

def _color_lines(lines, target, color):
    lines.append("color_asset(")
    lines.append("    name = %s," % _quote(target))
    lines.append("    alpha = %d," % color["alpha"])
    lines.append("    red = %d," % color["red"])
    lines.append("    green = %d," % color["green"])
    lines.append("    blue = %d," % color["blue"])
    lines.append(")")
    lines.append("")

def _render_build(manifest, target_name, visibility):
    lines = [
        "load(",
        "    \"@rules_mobile_assets//mobile_assets:defs.bzl\",",
        "    \"color_asset\",",
        "    \"color_resource\",",
        "    \"image_resource\",",
        "    \"shared_assets\",",
        "    \"string_collection\",",
        "    \"string_resource\",",
        ")",
        "",
    ]

    images = []
    for image in manifest["images"]:
        target = "image_" + image["name"]
        images.append(_quote(":" + target))
        lines.append("image_resource(")
        lines.append("    name = %s," % _quote(target))
        lines.append("    resource_name = %s," % _quote(image["name"]))
        lines.append("    base_image = %s," % _quote(image["base"]))
        if image["dark"]:
            lines.append("    dark_theme = %s," % _quote(image["dark"]))
        lines.append(")")
        lines.append("")

    colors = []
    for index, color in enumerate(manifest["colors"]):
        target = "color_" + color["name"]
        colors.append(_quote(":" + target))

        base_target = "_color_base_%d" % index
        _color_lines(lines, base_target, color["base"])

        dark_target = None
        if color["dark"]:
            dark_target = "_color_dark_%d" % index
            _color_lines(lines, dark_target, color["dark"])

        lines.append("color_resource(")
        lines.append("    name = %s," % _quote(target))
        lines.append("    resource_name = %s," % _quote(color["name"]))
        lines.append("    base_color = %s," % _quote(":" + base_target))
        if dark_target:
            lines.append("    dark_theme = %s," % _quote(":" + dark_target))
        lines.append(")")
        lines.append("")

    localizations = []
    for resource in manifest["strings"]["resources"]:
        target = "string_" + resource["key"]
        localizations.append(_quote(":" + target))
        lines.append("string_resource(")
        lines.append("    name = %s," % _quote(target))
        lines.append("    key = %s," % _quote(resource["key"]))
        lines.append("    values = {")
        for lang in sorted(resource["values"].keys()):
            lines.append("        %s: %s," % (_quote(lang), _quote(resource["values"][lang])))
        lines.append("    },")
        lines.append(")")

    lines.append("string_collection(")
    lines.append("    name = \"strings\",")
    lines.append("    base_language = %s," % _quote(manifest["strings"]["base_language"]))
    lines.append("    localizations = [%s]," % ", ".join(localizations))
    lines.append(")")
    lines.append("")

    lines.append("shared_assets(")
    lines.append("    name = %s," % _quote(target_name))
    lines.append("    app_icon = %s," % _quote(manifest["app_icon"]))
    lines.append("    colors = [%s]," % ", ".join(colors))
    lines.append("    images = [%s]," % ", ".join(images))
    lines.append("    others = [%s]," % ", ".join([_quote(other) for other in manifest["others"]]))
    lines.append("    strings = \":strings\",")
    lines.append("    visibility = [%s]," % _quote(visibility))
    lines.append(")")
    lines.append("")

    return "\n".join(lines)

def _assets_repository_impl(rctx):
    manifest_path = rctx.path(rctx.attr.manifest)
    result = parse_manifest(json.decode(rctx.read(manifest_path)))
    if result.errors:
        fail("invalid manifest %s:\n  %s" % (manifest_path, "\n  ".join(result.errors)))

    package_dir = manifest_path.dirname
    for file in result.manifest["files"]:
        source = package_dir.get_child(file)
        if not source.exists:
            fail("manifest references a missing file: %s" % file)
        rctx.symlink(source, file)

    rctx.file(
        "BUILD.bazel",
        _render_build(result.manifest, rctx.attr.target_name, rctx.attr.target_visibility),
    )

assets_repository = repository_rule(
    implementation = _assets_repository_impl,
    attrs = {
        "manifest": attr.label(
            allow_single_file = [".json"],
            mandatory = True,
            doc = "assets.json to render.",
        ),
        "target_name": attr.string(
            default = "assets",
            doc = "Name of the generated SharedAssetProvider target.",
        ),
        "target_visibility": attr.string(
            default = "//visibility:public",
            doc = "Visibility of the generated targets.",
        ),
    },
    doc = "Renders an asset manifest into a repository of asset rules.",
)
