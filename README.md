# rules_mobile_assets

Rules to streamline asset management when targeting multiple platforms

## Overview
 - Declarative api to define colors, localizations and images
 - iOS/MacOS resource bundling
 - Android resource bundling

## Planned features
 - [x] Custom machine-readable format to define assets
 - [x] Repository rule to generate assets definition
 - [x] Codegen to define swift constants
 - [ ] Codegen to define kotlin constants

## Installation

The rules are consumed with Bzlmod. Add the module to your `MODULE.bazel`:

```starlark
bazel_dep(name = "rules_mobile_assets", version = "2.0.1")
```

If the release is not on the Bazel Central Registry yet, use the release archive
instead (`integrity` is printed in the release notes):

```starlark
bazel_dep(name = "rules_mobile_assets", version = "2.0.1")

archive_override(
    module_name = "rules_mobile_assets",
    integrity = "sha256-<integrity from the release notes>",
    strip_prefix = "rules_mobile_assets-2.0.1",
    urls = ["https://github.com/christian-belloni/rules_mobile_assets/releases/download/v2.0.1/rules_mobile_assets-2.0.1.tar.gz"],
)
```

### Toolchains

The resizer tool (icon generation and image conversion) is consumed through a
Bazel toolchain. Prebuilt toolchains for every supported platform (macOS
arm64/x86_64, Linux x86_64/aarch64 musl, Windows x86_64) are registered by
default, each constrained with `exec_compatible_with`, so no Rust toolchain is
needed and toolchain resolution picks the binary for the execution platform.

To build the resizer from source instead (requires a Rust toolchain), add to
your `.bazelrc`:

```
common --extra_toolchains=@rules_mobile_assets//mobile_assets/toolchains/portable:resizer
```

App icon SVGs must not contain `<text>` elements. No fonts are loaded (they
would come from the host machine and make the output non-reproducible), so such
SVGs are rejected at build time.

## Usage

### Assets definition

`BUILD.bazel`

```starlark
load(
    "@rules_mobile_assets//mobile_assets:defs.bzl",
    "color_asset",
    "color_resource",
    "image_resource",
    "shared_assets",
    "string_collection",
    "string_resource",
)

# Define an image
image_resource(
    name = "example_image",
    base_image = "images/my_image.png",
    # Optional dark theme image
    dark_theme = "images/my_dark_theme_image.png",
)

# Define a color asset
color_asset(
    name = "example_color",
    alpha = 255,
    red = 150,
    green = 20,
    blue = 100,
)
# Optional dark theme color
color_asset(
    name = "example_color_dark",
    ...
)

# Bundle the color resources together
color_resource(
    name = "example_color",
    base_color = "example_color",
    dark_theme = "example_color_dark",
)

# Define a localized string
string_resource(
    name = "example_string",
    values = {
        "it": "la mia stringa",
        "en": "My string",
        ...
    }
)

# Bundle the localized strings together
string_collection(
    name = "locales",
    base_language = "en",
    localizations = ["example_string", ...]
)

# Bundle all the resources together
shared_assets(
    name = "shared_assets",
    app_icon = "icons/my_logo.svg",
    colors = [
        "example_color", 
        ...
    ],
    images = [
        ":example_image",
        ...
    ],
    others = ["images/other.txt"],
    strings = "locales",
    visibility = ["//visibility:public"],
)
```


### iOS usage

`my_ios_app/BUILD`

```starlark
load("@rules_mobile_assets//mobile_assets:ios.bzl", "ios_assets")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_application")

ios_assets(
    name = "ios_assets",
    resources = "//:shared_assets",
)

ios_application(
    name = "my_application",
    resources = [:ios_assets],
    ...,
)
```
#### Plist support


When one of the known keys is defined as a localization you can use additional_plist to localize the final Info.plist file

```starlark
KNOWN_KEYS = [
    "NSCameraUsageDescription",
    "NSMicrophoneUsageDescription",
    "NSPhotoLibraryUsageDescription",
    "NSAppleMusicUsageDescription",
]
```

```starlark
load("@rules_mobile_assets//mobile_assets:apple.bzl", "additional_plist")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_application")

additional_plist(
    name = "localized_info_plist",
    resources = "<shared_assets_target>"
)

ios_application(
    name = "my_application",
    infoplists = ["MyInfo.plist", ":localized_info_plist"]
)
```

### Android usage

`my_android_app/BUILD`

```starlark
load("@rules_mobile_assets//mobile_assets:android.bzl", "android_assets")

android_assets(
    name = "android_assets",
    resources = "//:shared_assets",
)

android_binary(
    name = "my_app",
    resource_files = ":android_assets",
    ...,
)
```

## Extending

The asset providers and the steps to add a new platform, UI framework or asset
kind are documented in [docs/extending.md](docs/extending.md).
