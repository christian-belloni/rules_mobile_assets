load("//mobile_assets/toolchains:resizer_toolchain.bzl", "RESIZER_TOOLCHAIN_TYPE")
load(":providers.bzl", "SharedAssetProvider")

COMMON_ATTRS = {
    "resources": attr.label(doc = "shared_assets target", mandatory = True, providers = [SharedAssetProvider]),
}

def copy_image(*, ctx, image, dest):
    args = ctx.actions.args()
    args.add("convert")
    args.add("--image", image)
    args.add("--out", dest)

    ctx.actions.run(
        inputs = [image],
        arguments = [args],
        executable = ctx.toolchains[RESIZER_TOOLCHAIN_TYPE].resizer,
        outputs = [dest],
        mnemonic = "GenerateImage",
        execution_requirements = {"supports-path-mapping": "1"},
    )
