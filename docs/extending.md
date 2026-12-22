# Extending the rules

The ruleset is split into asset *definitions* (providers) and per-platform
*renderers* (rules that turn providers into files). A new platform or UI
framework is a new renderer; a new asset kind is a new provider plus a
definition rule.

```
shared_assets            -> SharedAssetProvider
  image_resource         -> ImageResourceProvider
  color_asset            -> ColorProvider
  color_resource         -> ColorResourceProvider
  string_resource        -> LocalizationResourceProvider
  string_collection      -> LocalizationProvider

ios_assets / macos_assets / android_assets / additional_plist
  consume SharedAssetProvider and produce files
```

## Providers

Providers are defined in `mobile_assets/private/providers.bzl` and
re-exported from `mobile_assets/providers.bzl`:

```starlark
load("@rules_mobile_assets//mobile_assets:providers.bzl", "SharedAssetProvider")
```

### `SharedAssetProvider`

The bundle produced by `shared_assets`; every platform rule takes one through
the `resources` attribute (`COMMON_ATTRS` in
`mobile_assets/private/common.bzl` enforces the provider).

| Field | Type | Meaning |
| :-- | :-- | :-- |
| `app_icon` | `File` | The app icon file (an SVG is expected by the resizer). |
| `images` | `list[Target]` | Targets providing `ImageResourceProvider`. |
| `strings` | `Target` | Target providing `LocalizationProvider`. |
| `colors` | `list[Target]` | Targets providing `ColorResourceProvider`. |
| `others` | `list[File]` | Arbitrary files copied verbatim under the target's output directory. |

### `ImageResourceProvider`

| Field | Type | Meaning |
| :-- | :-- | :-- |
| `name` | `string` | Resource name (the `resource_name` attr, defaulting to the base image's basename stem). |
| `base_image` | `File` | Light-theme image. |
| `dark_theme` | `File` or `None` | Optional dark-theme image. |

### `ColorProvider`

| Field | Type | Meaning |
| :-- | :-- | :-- |
| `alpha`, `red`, `green`, `blue` | `int` | Channel values (0-255). |

### `ColorResourceProvider`

| Field | Type | Meaning |
| :-- | :-- | :-- |
| `name` | `string` | Resource name (the defining target's name). |
| `base` | `Target` | Provides `ColorProvider` for the light theme. |
| `dark` | `Target` or `None` | Optional `ColorProvider` for the dark theme. |

### `LocalizationProvider`

| Field | Type | Meaning |
| :-- | :-- | :-- |
| `base_language` | `string` | Language code used as the default. |
| `localizations` | `list[Target]` | Targets providing `LocalizationResourceProvider`. |

### `LocalizationResourceProvider`

| Field | Type | Meaning |
| :-- | :-- | :-- |
| `key` | `string` | Resource key (the defining target's name). |
| `values` | `dict[string, string]` | Language code to translated value. |

Each localization may define a different set of languages. Collect the union
and sort it for deterministic output:

```starlark
def _languages(strings):
    langs = {}
    for localization in strings.localizations:
        for lang in localization[LocalizationResourceProvider].values:
            langs[lang] = True
    return sorted(langs.keys())
```

## The resizer toolchain

Image work is never hardcoded to a binary. Rules declare the toolchain and read
the executable from it:

```starlark
load("//mobile_assets/toolchains:resizer_toolchain.bzl", "RESIZER_TOOLCHAIN_TYPE")

my_rule = rule(
    implementation = _my_impl,
    toolchains = [RESIZER_TOOLCHAIN_TYPE],
)
```

```starlark
ctx.actions.run(
    inputs = [source_image],
    arguments = ["convert", "--image", source_image.path, "--out", output.path],
    executable = ctx.toolchains[RESIZER_TOOLCHAIN_TYPE].resizer,
    outputs = [output],
    mnemonic = "GenerateImage",
)
```

Two variants exist in `mobile_assets/toolchains/`: `portable` (built from
source) and `prebuilt` (downloaded release binary, registered by default).
Subcommands: `resize` (SVG to PNG or WebP, with `--webp`) and `convert` (any
supported image to PNG). `resize` rejects SVGs containing `<text>`.

## Declarative manifests

Instead of writing the definition rules by hand, an asset bundle can be
described by an `assets.json` manifest. The `mobile_assets` module extension
renders it into a repository of regular rules:

```starlark
# MODULE.bazel
mobile_assets = use_extension("@rules_mobile_assets//mobile_assets:extensions.bzl", "mobile_assets")
mobile_assets.assets(
    name = "my_assets",
    manifest = "//assets:assets.json",
)
use_repo(mobile_assets, "my_assets")
```

`@my_assets//:assets` is a `SharedAssetProvider`, so it is used exactly like a
`shared_assets` target.

### Manifest

```json
{
  "schema_version": 1,
  "app_icon": "icons/app.svg",
  "images": [
    { "name": "logo", "base": "images/logo.png", "dark": "images/logo_dark.png" }
  ],
  "colors": [
    { "name": "brand", "base": "#0A141E", "dark": "#F0F0F080" }
  ],
  "strings": {
    "base_language": "en",
    "resources": [
      { "key": "greeting", "values": { "en": "Hello", "it": "Ciao" } }
    ]
  },
  "others": ["fonts/Inter.ttf"]
}
```

- Paths are relative POSIX paths from the manifest's package; files outside
  it, with `..`, or with backslashes are rejected, and every referenced file
  must exist.
- Colors are `#RRGGBB` or `#RRGGBBAA` (alpha last).
- Names and keys must match `[A-Za-z_][A-Za-z0-9_]*` and are unique per section.
- The JSON schema is `mobile_assets/manifest.schema.json`.

The generated repository symlinks every referenced file at the same relative
path and writes one `BUILD.bazel`:

| Manifest | Generated target |
| :-- | :-- |
| bundle | `//:assets` |
| image `name` | `//:image_<name>` |
| color `name` | `//:color_<name>` (plus `//:_color_base_<i>`, `//:_color_dark_<i>`) |
| string `key` | `//:string_<key>` |
| strings | `//:strings` |

Target names are namespaced; resource names come from the manifest through the
`resource_name` and `key` attributes, so they are stable even if the generated
target names change.

## Generating constants

`swift_asset_constants` turns a bundle into typed Swift constants:

```starlark
load("@rules_mobile_assets//mobile_assets:constants.bzl", "swift_asset_constants")

swift_asset_constants(
    name = "MobileAssets",
    resources = "//assets:shared",
    prefix = "Gen",   # GenColor, GenString, GenImage
    swiftui = False,  # also emit SwiftUI conveniences
)
```

The outputs are declared under `<target>/` and are compiled together:

- `GenColor`: one case per color, with `uiColor` (UIKit) or `nsColor` (AppKit).
- `GenString`: one case per string key, with `localized`.
- `GenImage`: one case per image, with `uiImage`/`nsImage`.

Resolution is implicit: the main bundle, the ambient appearance and the user's
locale. Use `rawValue` when you need to look a resource up yourself. Empty
categories are omitted.

With `swiftui = True`, colors and images also get `color: Color` and
`image: Image?`.

Kotlin constant generation is planned; see `docs/plans/kotlin-constants.md`.

## Writing a new platform renderer

1. Add the implementation in `mobile_assets/private/<platform>.bzl` and a
   thin public wrapper in `mobile_assets/<platform>.bzl`.
2. Load what you need:

   ```starlark
   load("//mobile_assets/toolchains:resizer_toolchain.bzl", "RESIZER_TOOLCHAIN_TYPE")
   load(":common.bzl", "COMMON_ATTRS", "copy_image")
   load(":providers.bzl", "ColorProvider", "ColorResourceProvider", "ImageResourceProvider",
        "LocalizationProvider", "LocalizationResourceProvider", "SharedAssetProvider")
   ```

3. Read the bundle, declare outputs under a directory named after the target
   so several instances can coexist, and return a depset:

   ```starlark
   def _web_assets_impl(ctx):
       resources = ctx.attr.resources[SharedAssetProvider]
       root = "%s/web" % ctx.attr.name
       files = []

       for image in resources.images:
           info = image[ImageResourceProvider]
           base = info.base_image
           dark = info.dark_theme or info.base_image
           for src, name in [(base, "light.png"), (dark, "dark.png")]:
               out = ctx.actions.declare_file("%s/images/%s/%s" % (root, base.basename, name))
               copy_image(ctx = ctx, image = src, dest = out)
               files.append(out)

       for color in resources.colors:
           info = color[ColorResourceProvider]
           base = info.base[ColorProvider]
           out = ctx.actions.declare_file("%s/colors/%s.css" % (root, info.name))
           ctx.actions.write(
               output = out,
               content = ":root { --%s: rgba(%d, %d, %d, %d); }\n" % (
                   info.name, base.red, base.green, base.blue, base.alpha),
           )
           files.append(out)

       return DefaultInfo(files = depset(files))

   web_assets = rule(
       implementation = _web_assets_impl,
       attrs = COMMON_ATTRS,
       toolchains = [RESIZER_TOOLCHAIN_TYPE],
   )
   ```

4. For strings, iterate the language union and write one file per language.
   Apple's `Localizable.strings` / `InfoPlist.strings` split in
   `mobile_assets/private/apple.bzl` is a good reference.
5. Use `ctx.actions.write` or `ctx.actions.expand_template` for text formats;
   never `run_shell` with host tools.

## Adding a new asset kind

1. Define the provider in `mobile_assets/private/providers.bzl` and re-export
   it from `mobile_assets/providers.bzl`.
2. Add the definition rule in `mobile_assets/private/defs.bzl` and re-export it
   from `mobile_assets/defs.bzl`.
3. Add the field to `SharedAssetProvider` and to `shared_assets`.
4. Handle the new field in every renderer (`ios`, `macos`, `android`, and any
   new platform rule). Missing a renderer is an error in the rule
   implementation, not a silent omission.

## Testing a new format

- Add fixture resources to `tests/assets/BUILD.bazel`.
- Instantiate the new rule in `tests/BUILD.bazel` and add a `golden_test` with a
  `tests/golden/<name>/structure.txt` plus the expected text outputs.
- Add an `analysis_test` in `tests/analysis/` asserting the exact output paths
  and the action mnemonics.
- Regenerate the API docs with `docs/update.sh` and add a CHANGELOG entry.

## Conventions

- Outputs are rooted at `ctx.attr.name`; never write outside the target's
  output directory.
- Iterate inputs in declaration order and sort language keys.
- Return `DefaultInfo(files = depset(...))`; keep transitive data in depsets.
- `Contents.json` and similar metadata must be real files with stable bytes
  (no symlinks, no host-dependent content).
