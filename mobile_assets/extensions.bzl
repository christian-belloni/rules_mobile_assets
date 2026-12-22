"""Module extension for declarative asset manifests.

Usage in the root MODULE.bazel:

```starlark
mobile_assets = use_extension("@rules_mobile_assets//mobile_assets:extensions.bzl", "mobile_assets")
mobile_assets.assets(
    name = "my_assets",
    manifest = "//assets:assets.json",
)
use_repo(mobile_assets, "my_assets")
```

Then use `@my_assets//:assets` wherever a `shared_assets` target is expected.
"""

load("//mobile_assets/private:assets_repository.bzl", "assets_repository")

_assets = tag_class(
    attrs = {
        "name": attr.string(
            doc = "Repository name to generate.",
            mandatory = True,
        ),
        "manifest": attr.label(
            allow_single_file = [".json"],
            doc = "The assets.json manifest.",
            mandatory = True,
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
    doc = "Renders one asset manifest into a repository.",
)

def _mobile_assets_extension_impl(mctx):
    for module in mctx.modules:
        for tag in module.tags.assets:
            assets_repository(
                name = tag.name,
                manifest = tag.manifest,
                target_name = tag.target_name,
                target_visibility = tag.target_visibility,
            )

mobile_assets = module_extension(
    implementation = _mobile_assets_extension_impl,
    tag_classes = {"assets": _assets},
    doc = "Provides asset repos generated from JSON manifests.",
)
