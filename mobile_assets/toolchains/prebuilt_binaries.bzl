"""Repository rule and module extension for the prebuilt resizer binary.

Every release publishes `resizer-{version}-{triple}.tar.gz` on the module's
GitHub releases. The extension creates one repository per tool, exposing the
binary and a default toolchain.

Usage in the root MODULE.bazel:

```starlark
prebuilt = use_extension("@rules_mobile_assets//mobile_assets/toolchains:prebuilt_binaries.bzl", "prebuilt_binaries")
prebuilt.tool(name = "resizer_prebuilt", tool = "resizer")
use_repo(prebuilt, "resizer_prebuilt")
register_toolchains("@resizer_prebuilt//:default")
```

Register `@rules_mobile_assets//mobile_assets/toolchains:resizer` instead (via
`--extra_toolchains`) when a prebuilt binary is not available for your platform.
"""

_DEFAULT_URL_TEMPLATE = "https://github.com/christian-belloni/rules_mobile_assets/releases/download/v{version}/{tool}-{version}-{triple}.tar.gz"

def _host_triple(rctx):
    os_name = rctx.os.name.lower()
    arch = rctx.os.arch.lower()

    if "mac" in os_name or "darwin" in os_name:
        os_part = "apple-darwin"
    elif "linux" in os_name:
        os_part = "unknown-linux-gnu"
    elif "windows" in os_name:
        os_part = "pc-windows-gnullvm"
    else:
        fail("Unsupported host OS for prebuilt binaries: %s" % os_name)

    if arch in ["aarch64", "arm64"]:
        cpu = "aarch64"
    elif arch in ["x86_64", "amd64"]:
        cpu = "x86_64"
    else:
        fail("Unsupported host architecture for prebuilt binaries: %s" % arch)

    return cpu + "-" + os_part

def _prebuilt_binary_repository_impl(rctx):
    tool = rctx.attr.tool
    triple = rctx.attr.triple or _host_triple(rctx)

    url = rctx.attr.urls.get(triple)
    if not url:
        if not rctx.attr.version:
            fail("Either `urls` or `version` must be set for prebuilt_binaries.tool()")
        template = rctx.attr.url_template or _DEFAULT_URL_TEMPLATE
        url = template.format(version = rctx.attr.version, triple = triple, tool = tool)
    sha256 = rctx.attr.sha256s.get(triple, "")

    result = rctx.download_and_extract(url = url, sha256 = sha256, allow_fail = True)
    if not result.success:
        # The release for this version hasn't been published yet (or has no
        # binary for this platform). Fall back to building from source.
        print("prebuilt binary %s for %s is unavailable; falling back to the source-built resizer" % (tool, triple))
        rctx.file("BUILD.bazel", """
load("@rules_mobile_assets//mobile_assets/toolchains:resizer_toolchain.bzl", "declare_resizer_toolchain")

declare_resizer_toolchain(
    name = "default",
    visibility = ["//visibility:public"],
)
""")
        return

    windows = "windows" in triple
    binary = tool + (".exe" if windows else "")
    if not rctx.path(binary).exists:
        fail("No %s found in the downloaded archive" % binary)

    if not windows:
        # Extracted archives lose the executable bit on some platforms.
        result = rctx.execute(["chmod", "+x", binary])
        if result.return_code != 0:
            fail("Failed to chmod the %s binary: %s" % (tool, result.stderr))

    rctx.file("BUILD.bazel", """
load("@rules_mobile_assets//mobile_assets/toolchains:resizer_toolchain.bzl", "declare_resizer_toolchain")

filegroup(
    name = "resizer_bin",
    srcs = ["{binary}"],
    visibility = ["//visibility:public"],
)

declare_resizer_toolchain(
    name = "default",
    resizer = ":resizer_bin",
    visibility = ["//visibility:public"],
)
""".format(binary = binary))

prebuilt_binary_repository = repository_rule(
    implementation = _prebuilt_binary_repository_impl,
    attrs = {
        "sha256s": attr.string_dict(
            doc = "Optional SHA-256 of the archive, keyed by host triple.",
        ),
        "tool": attr.string(
            doc = "Binary name, e.g. resizer.",
            mandatory = True,
        ),
        "triple": attr.string(
            doc = "Override the detected host triple (for testing).",
        ),
        "url_template": attr.string(
            doc = "URL template with {version}, {triple} and {tool} placeholders.",
        ),
        "urls": attr.string_dict(
            doc = "Optional archive URL, keyed by host triple.",
        ),
        "version": attr.string(
            doc = "Module release version, e.g. 1.0.0.",
        ),
    },
    doc = "Downloads a prebuilt resizer binary for the host platform.",
)

_tool_tag = tag_class(
    attrs = {
        "name": attr.string(
            doc = "Repository name to generate.",
            mandatory = True,
        ),
        "tool": attr.string(
            doc = "Binary name, e.g. resizer.",
            mandatory = True,
        ),
        "sha256s": attr.string_dict(
            doc = "Optional SHA-256 of the archive, keyed by host triple.",
        ),
        "triple": attr.string(
            doc = "Override the detected host triple (for testing).",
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
    doc = "Downloads a prebuilt resizer binary for the host.",
)

def _prebuilt_binaries_extension_impl(mctx):
    for module in mctx.modules:
        for tag in module.tags.tool:
            prebuilt_binary_repository(
                name = tag.name,
                tool = tag.tool,
                sha256s = tag.sha256s,
                triple = tag.triple,
                url_template = tag.url_template,
                urls = tag.urls,
                version = tag.version or module.version,
            )

prebuilt_binaries = module_extension(
    implementation = _prebuilt_binaries_extension_impl,
    tag_classes = {"tool": _tool_tag},
    doc = "Provides a prebuilt resizer binary for the host platform.",
)
