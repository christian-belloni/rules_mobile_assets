#!/usr/bin/env bash
# Patches a partially attached release: downloads the run's artifacts, builds
# any missing platform legs locally, uploads everything and verifies integrity.
#
# Use it after a hosted runner cancels a leg (macOS jobs are occasionally
# cancelled at ~15 minutes regardless of timeout-minutes).
#
# usage: ci/patch_release.sh <tag> <run-id>
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

TAG="${1:?usage: $0 <tag> <run-id>}"
RUN="${2:?usage: $0 <tag> <run-id>}"
VERSION="${TAG#v}"

DIST=$(mktemp -d)
trap 'rm -rf "$DIST"' EXIT

gh run download "$RUN" -D "$DIST" || true
# Artifacts are downloaded into per-name subdirectories; flatten them.
find "$DIST" -mindepth 2 -type f -exec mv {} "$DIST"/ \;
find "$DIST" -mindepth 1 -type d -exec rm -rf {} +

while IFS='|' read -r triple flags; do
    archive="$DIST/resizer-$VERSION-$triple.tar.gz"
    if [ -f "$archive" ]; then
        continue
    fi
    echo "Building the missing $triple leg"
    # shellcheck disable=SC2086 # the flags are word-split on purpose
    bazel build -c opt //tools/resizer:resizer $flags
    python3 ci/package_binary.py resizer "$triple" "$TAG" "$DIST"
done < <(python3 ci/binaries.py platforms)

shopt -s nullglob
archives=("$DIST"/*.tar.gz)
if [ "${#archives[@]}" = 0 ]; then
    echo "no archives to upload" >&2
    exit 1
fi

gh release upload "$TAG" --clobber "$DIST"/*.tar.gz "$DIST"/*.tar.gz.sha256

python3 ci/verify_release.py "$TAG"
