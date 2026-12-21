"""The resizer toolchain: the image and icon processing executable.

Rules read the executable through
`ctx.toolchains[RESIZER_TOOLCHAIN_TYPE].resizer`. Toolchains only take effect
when registered; this module registers a prebuilt one by default and the
source-built `//mobile_assets/toolchains:resizer` is available for development.
"""

RESIZER_TOOLCHAIN_TYPE = Label("//mobile_assets/toolchains:resizer_toolchain_type")

def _resizer_toolchain_impl(ctx):
    default_info = ctx.attr.resizer[DefaultInfo]

    # Works for both an executable rule (rust_binary) and a plain filegroup
    # (a downloaded prebuilt binary).
    executable = default_info.files_to_run.executable if default_info.files_to_run else None
    if not executable:
        files = default_info.files.to_list()
        if len(files) != 1:
            fail("resizer must produce exactly one file, got %d" % len(files))
        executable = files[0]

    return [platform_common.ToolchainInfo(
        resizer = executable,
    )]

resizer_toolchain = rule(
    implementation = _resizer_toolchain_impl,
    attrs = {
        "resizer": attr.label(
            cfg = "exec",
            default = Label("//tools/resizer"),
            doc = "The resizer executable (an executable rule or a single-file filegroup).",
        ),
    },
    doc = "Provides the resizer executable.",
)

def declare_resizer_toolchain(name, resizer = None, **kwargs):
    """Declares a `resizer_toolchain` together with its `toolchain()` target.

    Args:
        name: Name of the resulting `toolchain` target.
        resizer: Label of the resizer executable. Defaults to the source-built
            `//tools/resizer`.
        **kwargs: Forwarded to the `toolchain()` rule, e.g.
            `exec_compatible_with` or `visibility`.
    """
    impl_name = name + "_impl"
    if resizer:
        resizer_toolchain(name = impl_name, resizer = resizer)
    else:
        resizer_toolchain(name = impl_name)
    native.toolchain(
        name = name,
        toolchain = ":" + impl_name,
        toolchain_type = RESIZER_TOOLCHAIN_TYPE,
        **kwargs
    )
