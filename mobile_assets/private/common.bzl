load("//mobile_assets/toolchains:resizer_toolchain.bzl", "RESIZER_TOOLCHAIN_TYPE")
load(":providers.bzl", "SharedAssetProvider")

COMMON_ATTRS = {
    "resources": attr.label(doc = "shared_assets target", mandatory = True, providers = [SharedAssetProvider]),
}

def copy_image(*, ctx, image, dest):
    ctx.actions.run(
        inputs = [image],
        arguments = ["convert", "--image", image.path, "--out", dest.path],
        executable = ctx.toolchains[RESIZER_TOOLCHAIN_TYPE].resizer,
        outputs = [dest],
        mnemonic = "GenerateImage",
    )
