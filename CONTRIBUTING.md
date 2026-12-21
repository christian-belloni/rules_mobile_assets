# Contributing

## Setup

- Bazel 9.4.0 (pinned in `.bazelversion`).
- A Rust toolchain is only needed when building the resizer from source; the
  prebuilt toolchain is registered by default.

## Build and test

```sh
bazel build //...
bazel test //...
(cd examples && bazel build //...)
(cd e2e/consumer && bazel build //...)
for test in ci/*_test.py; do python3 "$test"; done
```

## Invariants

The generated output tree is part of the public API:

- Android: `res/{drawable,drawable-night}/...`, `res/{values,values-night}/...`,
  `res/values-<lang>/...`, `res/mipmap-<density>/...`.
- Apple: `Resources.xcassets/...` with real `Contents.json` files (no
  symlinks), and `Localizations/<lang>.lproj/...`.

Golden tests in `tests/` compare the trees byte for byte for text outputs.
Update them deliberately when the layout changes.

## Commits

Small, focused commits with a short imperative subject. Release commits are
`Release <version>`.

## Releases

See `ci/manually_release_next_version.sh` for the bootstrap sequence (seed the
new version's toolchain archives before building it) and `CHANGELOG.md` for the
version notes.
