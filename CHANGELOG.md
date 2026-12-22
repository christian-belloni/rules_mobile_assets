# Changelog

## Unreleased

- Drop WORKSPACE support (`WORKSPACE`, `WORKSPACE.bzlmod` and the examples').
- Android base-language strings are written only to `values-<lang>/`, not
  also to `values/`.
- `mobile_assets/private` is no longer a public package.
- Remove the unused `SharedAssetProvider.icons` field.
- Remove the deprecated `output_to_genfiles` flag.
- Add golden and analysis tests, a downstream consumer module, and `.sha256`
  sidecars for the release binaries.
- Add `assets.json` manifests rendered by the `mobile_assets` module extension.
- Add explicit `resource_name` / `key` attributes to the image, color and
  string definition rules.
- Namespace `others` outputs under the owning target to avoid collisions
  between asset rules in the same package.
- Add `swift_asset_constants`, generating per-category Swift constant types
  with implicit bundle, appearance and locale resolution (optional SwiftUI
  helpers).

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
