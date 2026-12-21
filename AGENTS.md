# AGENTS.md

Guidance for coding agents working in this repository.

## Layout

- `mobile_assets/`: public rules (`defs.bzl`, `ios.bzl`, `macos.bzl`,
  `android.bzl`, `apple.bzl`) and `private/` implementations.
- `mobile_assets/toolchains/`: resizer toolchain type; `portable/` builds from
  source, `prebuilt/` downloads the release binary.
- `tools/resizer/`: the Rust image/icon tool (`resize`, `convert`).
- `tests/`: fixtures, golden output trees and analysis tests.
- `ci/`: release and binary-distribution scripts.
- `examples/` and `e2e/consumer/`: standalone modules (both listed in
  `.bazelignore`).

## Commands

```sh
bazel build //...
bazel test //...
for test in ci/*_test.py; do python3 "$test"; done
(cd examples && bazel build //...)
(cd e2e/consumer && bazel build //...)
```

## Rules

- Never make an action read the host filesystem. Fonts, resources and other
  files must be declared inputs or removed (see the resizer's text rejection).
- Prefer `ctx.actions.run` with a declared tool over `run_shell`.
- Keep the generated directory layout stable: Android `res/...` and Apple
  `Contents.json` trees are covered by golden tests in `tests/`.
- Every new output path needs a golden update and a CHANGELOG entry.
- Code in `tools/resizer` is edition 2024.
