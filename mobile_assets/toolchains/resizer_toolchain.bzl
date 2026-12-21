"""The resizer toolchain: the image and icon processing executable."""

RESIZER_TOOLCHAIN_TYPE = Label("//mobile_assets/toolchains:resizer_toolchain_type")

def _resizer_toolchain_impl(ctx):
    return [platform_common.ToolchainInfo(
        resizer = ctx.attr.resizer[DefaultInfo].files_to_run,
    )]

resizer_toolchain = rule(
    implementation = _resizer_toolchain_impl,
    attrs = {
        "resizer": attr.label(
            cfg = "exec",
            default = Label("//tools/resizer"),
            doc = "The resizer executable.",
            executable = True,
        ),
    },
    doc = "Provides the resizer executable.",
)

def declare_resizer_toolchain(name, **kwargs):
    """Declares a `resizer_toolchain` together with its `toolchain()` target.

    Args:
        name: Name of the resulting `toolchain` target.
        **kwargs: Forwarded to `resizer_toolchain`, e.g. `resizer`.
    """
    impl_name = name + "_impl"
    resizer_toolchain(name = impl_name, **kwargs)
    native.toolchain(
        name = name,
        toolchain = ":" + impl_name,
        toolchain_type = RESIZER_TOOLCHAIN_TYPE,
    )
