"""Repository rule and module extension for the prebuilt resizer binary.

Every release publishes `resizer-{version}-{triple}.tar.gz` on the module's
GitHub releases. The extension creates one repository per supported platform
(or per configured triple), each exposing the binary and a toolchain with the
matching `exec_compatible_with` constraints.

Usage in the root MODULE.bazel:

```starlark
prebuilt = use_extension("@rules_mobile_assets//mobile_assets/toolchains:prebuilt_binaries.bzl", "prebuilt_binaries")
prebuilt.tool(name = "resizer_prebuilt", tool = "resizer")
use_repo(
    prebuilt,
    "resizer_prebuilt_aarch64-apple-darwin",
    "resizer_prebuilt_aarch64-unknown-linux-musl",
    "resizer_prebuilt_x86_64-apple-darwin",
    "resizer_prebuilt_x86_64-pc-windows-gnullvm",
    "resizer_prebuilt_x86_64-unknown-linux-musl",
)
register_toolchains(
    "@resizer_prebuilt_aarch64-apple-darwin//:default",
    "@resizer_prebuilt_aarch64-unknown-linux-musl//:default",
    "@resizer_prebuilt_x86_64-apple-darwin//:default",
    "@resizer_prebuilt_x86_64-pc-windows-gnullvm//:default",
    "@resizer_prebuilt_x86_64-unknown-linux-musl//:default",
)
```

Use `@rules_mobile_assets//mobile_assets/toolchains/portable:resizer` instead
(via `--extra_toolchains`) to build the resizer from source.
"""

_DEFAULT_URL_TEMPLATE = "https://github.com/christian-belloni/rules_mobile_assets/releases/download/v{version}/{tool}-{version}-{triple}.tar.gz"

# Supported prebuilt platforms: triple -> exec platform constraints.
# Must match the release matrix in ci/binaries.py.
SUPPORTED_PLATFORMS = {
    "aarch64-apple-darwin": [
        "@platforms//os:osx",
        "@platforms//cpu:aarch64",
    ],
    "x86_64-apple-darwin": [
        "@platforms//os:osx",
        "@platforms//cpu:x86_64",
    ],
    "x86_64-unknown-linux-musl": [
        "@platforms//os:linux",
        "@platforms//cpu:x86_64",
    ],
    "aarch64-unknown-linux-musl": [
        "@platforms//os:linux",
        "@platforms//cpu:aarch64",
    ],
    "x86_64-pc-windows-gnullvm": [
        "@platforms//os:windows",
        "@platforms//cpu:x86_64",
    ],
}

def _repr_list(values):
    return "[%s]" % ", ".join(["\"%s\"" % value for value in values])

def _prebuilt_binary_repository_impl(rctx):
    tool = rctx.attr.tool
    triple = rctx.attr.triple

    url = rctx.attr.urls.get(triple)
    if not url:
        if not rctx.attr.version:
            fail("Either `urls` or `version` must be set for prebuilt_binaries.tool()")
        template = rctx.attr.url_template or _DEFAULT_URL_TEMPLATE
        url = template.format(version = rctx.attr.version, triple = triple, tool = tool)
    sha256 = rctx.attr.sha256s.get(triple, "")
    if not sha256:
        # The release publishes a `<archive>.sha256` sidecar next to each archive.
        checksum = rctx.download(
            url = url + ".sha256",
            output = "archive.sha256",
            allow_fail = True,
        )
        if checksum.success:
            sha256 = rctx.read("archive.sha256").split(" ")[0]

    rctx.download_and_extract(url = url, sha256 = sha256)

    windows = "windows" in triple
    binary = tool + (".exe" if windows else "")
    if not rctx.path(binary).exists:
        fail("No %s found in the downloaded archive" % binary)

    if not windows:
        # Extracted archives lose the executable bit on some platforms.
        result = rctx.execute(["chmod", "+x", binary])
        if result.return_code != 0:
            fail("Failed to chmod the %s binary: %s" % (tool, result.stderr))

    # The toolchain target is named `default` so the file name `resizer` in the
    # filegroup below stays a plain file reference on every host.
    rctx.file("BUILD.bazel", """
load("@rules_mobile_assets//mobile_assets/toolchains:resizer_toolchain.bzl", "declare_resizer_toolchain")

filegroup(
    name = "resizer_bin",
    srcs = ["{binary}"],
    visibility = ["//visibility:public"],
)

# {triple}
declare_resizer_toolchain(
    name = "default",
    resizer = ":resizer_bin",
    exec_compatible_with = {exec_compatible_with},
    visibility = ["//visibility:public"],
)
""".format(
        binary = binary,
        exec_compatible_with = _repr_list(rctx.attr.exec_compatible_with),
        triple = triple,
    ))

prebuilt_binary_repository = repository_rule(
    implementation = _prebuilt_binary_repository_impl,
    attrs = {
        "exec_compatible_with": attr.string_list(
            doc = "Constraints on the execution platform for this binary.",
        ),
        "sha256s": attr.string_dict(
            doc = "Optional SHA-256 of the archive, keyed by host triple.",
        ),
        "tool": attr.string(
            doc = "Binary name, e.g. resizer.",
            mandatory = True,
        ),
        "triple": attr.string(
            doc = "Target triple of the binary, e.g. aarch64-apple-darwin.",
            mandatory = True,
        ),
        "url_template": attr.string(
            doc = "URL template with {version}, {triple} and {tool} placeholders.",
        ),
        "urls": attr.string_dict(
            doc = "Optional archive URL, keyed by host triple.",
        ),
        "version": attr.string(
            doc = "Module release version, e.g. 2.0.1.",
        ),
    },
    doc = "Downloads a prebuilt resizer binary for one platform and declares its toolchain.",
)

_tool_tag = tag_class(
    attrs = {
        "name": attr.string(
            doc = "Repository name prefix; generated repositories are named `<name>_<triple>`.",
            mandatory = True,
        ),
        "tool": attr.string(
            doc = "Binary name, e.g. resizer.",
            mandatory = True,
        ),
        "platforms": attr.string_list(
            doc = "Triples to generate toolchains for; defaults to every supported platform.",
        ),
        "sha256s": attr.string_dict(
            doc = "Optional SHA-256 of the archive, keyed by host triple.",
        ),
        "url_template": attr.string(
            doc = "URL template with {version}, {triple} and {tool} placeholders.",
        ),
        "urls": attr.string_dict(
            doc = "Optional archive URL, keyed by host triple.",
        ),
        "version": attr.string(
            doc = "Module release version; defaults to the declaring module's version.",
        ),
    },
    doc = "Downloads prebuilt resizer binaries for the supported platforms.",
)

def _prebuilt_binaries_extension_impl(mctx):
    for module in mctx.modules:
        for tag in module.tags.tool:
            platforms = tag.platforms or SUPPORTED_PLATFORMS.keys()
            for triple in platforms:
                if triple not in SUPPORTED_PLATFORMS:
                    fail("Unsupported platform '%s' for prebuilt_binaries.tool(); supported: %s" % (
                        triple,
                        ", ".join(SUPPORTED_PLATFORMS.keys()),
                    ))
                prebuilt_binary_repository(
                    name = "%s_%s" % (tag.name, triple),
                    exec_compatible_with = SUPPORTED_PLATFORMS[triple],
                    tool = tag.tool,
                    triple = triple,
                    sha256s = tag.sha256s,
                    url_template = tag.url_template,
                    urls = tag.urls,
                    version = tag.version or module.version,
                )

prebuilt_binaries = module_extension(
    implementation = _prebuilt_binaries_extension_impl,
    tag_classes = {"tool": _tool_tag},
    doc = "Provides prebuilt resizer toolchains for the supported platforms.",
)
