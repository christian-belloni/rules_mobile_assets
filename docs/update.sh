#!/usr/bin/env bash
# Regenerates docs/*.md from the stardoc targets.
set -euo pipefail
cd "$(dirname "$0")/.."

bazel build //mobile_assets:all

for doc in common ios macos android apple; do
    # Stardoc outputs are read-only.
    rm -f "docs/${doc}.md"
    cp "bazel-bin/mobile_assets/${doc}.md" "docs/${doc}.md"
done
