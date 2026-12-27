# Changelog

## Unreleased

- Register prebuilt resizer toolchains for every supported platform, with
  `exec_compatible_with` constraints so toolchain resolution picks the binary
  matching the execution platform.

## 2.0.1

- Fix an invalid trailing comma in the generated iOS `AppIcon.appiconset/Contents.json`,
  which made `actool` reject the asset catalog.
- Golden tests now validate every generated JSON file.
- Select a Windows host platform carrying the MSVC ABI constraint so the
  Windows Rust toolchain resolves.
- Only verify resizer archives against their `.sha256` sidecars.

## 2.0.0

This release contains breaking changes.

- Drop WORKSPACE support (`WORKSPACE`, `WORKSPACE.bzlmod` and the examples').
- Providers carry `File` values instead of targets for `app_icon`,
  `base_image`, `dark_theme` and `others`.
- Android base-language strings are written only to `values-<lang>/`, not
  also to `values/`.
- `others` are emitted for Android too and namespaced under the owning target.
- `mobile_assets/private` is no longer a public package.
- Remove the unused `SharedAssetProvider.icons` field.
- Remove the deprecated `output_to_genfiles` flag.
- Add explicit `resource_name` / `key` attributes to the image, color and
  string definition rules.
- Add `assets.json` manifests rendered by the `mobile_assets` module extension.
- Add `swift_asset_constants`, generating per-category Swift constant types
  with implicit bundle, appearance and locale resolution (optional SwiftUI
  helpers).
- The resizer no longer reads host fonts or resources; SVGs containing
  `<text>` are rejected.
- The resizer is consumed through a toolchain: prebuilt by default, with a
  portable source-built variant available.
- Icons of all sizes are rendered in one action per icon set, actions use
  `ctx.actions.args()` with path mapping, and PNG inputs are copied without a
  decode/encode round trip.
- Add golden and analysis tests, a downstream consumer module, and `.sha256`
  sidecars for the release binaries.
- Dependency updates: rules_rs 0.2.7, resvg 0.51, clap 4.6, image-webp 0.2.5,
  bazel_skylib 1.9.2, llvm 0.8.28, apple_support 2.14.0.

## 1.0.2

- Build the Linux binaries against musl, producing static executables that
  run on any Linux distribution.
- Retry musl builds up to three times before reporting a failure.

## 1.0.1

- Add an MIT license, included in packaged archives.
- Split the resizer toolchain into portable (source-built) and prebuilt
  variants; the prebuilt toolchain is registered by default.
- Build the Windows binary with windows-gnullvm on Linux and the Intel macOS
  binary on an Intel runner.
- Keep release notes in sync when re-uploading the source archive, and verify
  their integrity after attaching binaries.

## 1.0.0

First stable release.

- Hermetic asset generation: the resizer no longer reads host fonts or
  external resources, and SVGs containing `<text>` are rejected.
- Copy actions use bazel_lib's hermetic coreutils; Apple `Contents.json`
  files are generated with `expand_template` instead of a shell `cp`.
- The resizer is consumed through a toolchain. A prebuilt binary is registered
  by default, with the source-built toolchain available as an override.
- Localization languages are collected across every string resource, and
  duplicate resource basenames fail with a clear error.
- Dependency updates, including rules_rs 0.2.7 and resvg 0.51.
