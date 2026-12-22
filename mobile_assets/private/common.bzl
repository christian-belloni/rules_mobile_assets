load("@aspect_bazel_lib//lib:copy_file.bzl", "copy_file_action")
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

def generate_others(ctx, others):
    files = []
    seen = {}
    for other in others:
        if other.basename in seen:
            fail("duplicate asset '{}': two files with the same basename would overwrite each other".format(other.basename))
        seen[other.basename] = True
        files.append(generate_other(ctx, other))
    return files

def generate_other(ctx, other):
    # Namespaced by target: several asset rules may live in the same package.
    other_dest = ctx.actions.declare_file("%s/%s" % (ctx.attr.name, other.basename))

    copy_file_action(ctx, src = other, dst = other_dest)

    return other_dest
