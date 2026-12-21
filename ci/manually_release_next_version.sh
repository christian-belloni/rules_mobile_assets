#!/usr/bin/env bash
# manually_release_next_version: cut the next release without waiting on CI
# prebuilt binaries, then build and attach every binary locally.
#
# Use it when GitHub runners are unavailable (or flaky):
#   1. bump the version references,
#   2. commit "Release X", tag vX and push,
#   3. cancel the tag-triggered Release run and dispatch release.yaml with
#      skip_tests=true and skip_binaries=true,
#   4. cross-compile the resizer for every platform and upload the archives.
#
# Prerequisites:
#   - a clean working tree (only CHANGELOG.md may be pending),
#   - CHANGELOG.md already contains the "## <next version>" section,
#   - gh authenticated and bazel available.
#
# Usage: ci/manually_release_next_version.sh [--dry-run] [--version <x.y.z>]
#        ci/manually_release_next_version.sh --binaries-only <tag>
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

DRY_RUN=0
BINARIES_ONLY=""
VERSION=""
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --binaries-only)
            BINARIES_ONLY="${2:?--binaries-only needs a tag}"
            shift
            ;;
        --version)
            VERSION="${2:?--version needs a version}"
            shift
            ;;
        *)
            echo "usage: $0 [--dry-run] [--version <x.y.z>] [--binaries-only <tag>]" >&2
            exit 2
            ;;
    esac
    shift
done
if [ -n "$VERSION" ] && [ -n "$BINARIES_ONLY" ]; then
    echo "--version cannot be combined with --binaries-only" >&2
    exit 2
fi

run() {
    if [ "$DRY_RUN" = 1 ]; then
        echo "+ $*"
    else
        "$@"
    fi
}

# triple|bazel platform flags
PLATFORMS=(
    "aarch64-apple-darwin|"
    "x86_64-apple-darwin|--platforms=@build_bazel_apple_support//platforms:macos_x86_64"
    "x86_64-unknown-linux-musl|--platforms=@rules_rs//rs/platforms:x86_64-unknown-linux-musl --extra_toolchains=@llvm//toolchain:all"
    "aarch64-unknown-linux-musl|--platforms=@rules_rs//rs/platforms:aarch64-unknown-linux-musl --extra_toolchains=@llvm//toolchain:all"
    "x86_64-pc-windows-gnullvm|--platforms=@rules_rs//rs/platforms:x86_64-pc-windows-gnullvm --extra_toolchains=@llvm//toolchain:all --@rules_rust//rust/settings:experimental_use_cc_common_link=True"
)
TARGET="//tools/resizer:resizer"
ASSET="resizer"

if [ -n "$BINARIES_ONLY" ]; then
    TAG="$BINARIES_ONLY"
    NEXT="${TAG#v}"
    echo "Attaching binaries to $TAG"
else
    CURRENT=$(sed -n 's/^    version = "\([0-9]*\.[0-9]*\.[0-9]*\)",$/\1/p' MODULE.bazel | head -1)
    [ -n "$CURRENT" ] || { echo "cannot read the version from MODULE.bazel" >&2; exit 1; }
    if [ -n "$VERSION" ]; then
        NEXT="$VERSION"
    else
        NEXT=$(echo "$CURRENT" | awk -F. '{print $1"."$2"."$3+1}')
    fi
    grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' <<< "$NEXT" || {
        echo "invalid version: $NEXT (expected x.y.z)" >&2
        exit 1
    }
    [ "$NEXT" != "$CURRENT" ] || { echo "already at $CURRENT" >&2; exit 1; }
    TAG="v$NEXT"
    echo "Releasing $CURRENT -> $NEXT"
fi

if [ "$DRY_RUN" = 0 ] && [ -z "$BINARIES_ONLY" ]; then
    pending=$(git status --porcelain | grep -v '^ M CHANGELOG.md$' || true)
    if [ -n "$pending" ]; then
        echo "the working tree is not clean (only CHANGELOG.md may be pending):" >&2
        echo "$pending" >&2
        exit 1
    fi
    grep -q "^## $NEXT " CHANGELOG.md || {
        echo "add the '## $NEXT' section to CHANGELOG.md first" >&2
        exit 1
    }
    [ -z "$(git rev-parse -q --verify "refs/tags/$TAG")" ] || { echo "$TAG already exists" >&2; exit 1; }
fi

if [ -z "$BINARIES_ONLY" ]; then
    # 1. Bump the version references.
    run python3 - "$CURRENT" "$NEXT" <<'PY'
import sys

current, next_version = sys.argv[1], sys.argv[2]
for path in ["MODULE.bazel", "README.md", "e2e/consumer/MODULE.bazel"]:
    text = open(path).read()
    limit = 1 if path == "MODULE.bazel" else -1
    text = text.replace("releases/download/v%s/" % current, "releases/download/v%s/" % next_version)
    text = text.replace('version = "%s"' % current, 'version = "%s"' % next_version, limit)
    text = text.replace("rules_mobile_assets-%s" % current, "rules_mobile_assets-%s" % next_version)
    open(path, "w").write(text)
PY

    # 2. Commit, tag and push.
    run git add -A
    run git commit -m "Release $NEXT"
    run git tag "$TAG"
    run git push origin main
    run git push origin "$TAG"

    # 3. Cancel the tag-triggered release and dispatch one without binaries.
    if [ "$DRY_RUN" = 0 ]; then
        for _ in $(seq 1 30); do
            RUN=$(gh run list --workflow=release.yaml --limit 10 \
                --json databaseId,headBranch -q ".[] | select(.headBranch == \"$TAG\") | .databaseId" | head -1)
            [ -n "$RUN" ] && break
            sleep 5
        done
        if [ -n "${RUN:-}" ]; then
            gh run cancel "$RUN"
        fi
        gh workflow run release.yaml --ref main -f tag_name="$TAG" -f skip_tests=true -f skip_binaries=true
    fi
fi

# 4. Seed the new release's toolchain archives from the previous release, then
#    build every binary and attach it.
DIST=$(mktemp -d)
trap 'rm -rf "$DIST"' EXIT

if [ "$DRY_RUN" = 0 ]; then
    for _ in $(seq 1 60); do
        gh release view "$TAG" >/dev/null 2>&1 && break
        sleep 5
    done

    # A fresh version has no assets yet, so builds at this version cannot
    # resolve the prebuilt toolchain until archives exist under the new names.
    existing=$(gh release view "$TAG" --json assets -q '.assets[].name' 2>/dev/null | grep -c "^$ASSET-" || true)
    previous=$(git describe --tags --abbrev=0 "$TAG^" 2>/dev/null || true)
    if [ "$existing" = 0 ] && [ -n "$previous" ]; then
        seed=$(mktemp -d)
        gh release download "$previous" --pattern "$ASSET-*.tar.gz" --dir "$seed" || true
        previous_version="${previous#v}"
        for file in "$seed"/*.tar.gz; do
            [ -e "$file" ] || continue
            mv "$file" "$seed/$(basename "${file/${previous_version}/${NEXT}}")"
        done
        gh release upload "$TAG" --clobber "$seed"/*.tar.gz || true
        rm -rf "$seed"
    fi
fi

for platform in "${PLATFORMS[@]}"; do
    triple="${platform%%|*}"
    flags="${platform#*|}"
    echo "Building $TARGET for $triple"
    if [ "$DRY_RUN" = 1 ]; then
        echo "+ bazel build -c opt $TARGET $flags"
        continue
    fi

    # shellcheck disable=SC2086 # the flags are word-split on purpose
    bazel build -c opt "$TARGET" $flags
    python3 ci/package_binary.py resizer "$triple" "$TAG" "$DIST"
done

if [ "$DRY_RUN" = 0 ]; then
    gh release upload "$TAG" --clobber "$DIST"/*.tar.gz
fi
shopt -s nullglob
archives=("$DIST"/*.tar.gz)
echo "Attached ${#archives[@]} archives to $TAG"
