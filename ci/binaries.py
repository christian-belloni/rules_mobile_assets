#!/usr/bin/env python3
"""Binary release metadata and the dynamic GitHub Actions matrix.

One place knows which tools are published, where their Bazel targets and
binaries live, and which platforms they are built for. The release workflow
uses it to build only the changed (tool, platform) pairs in a single matrix.
"""

import argparse
import json

# Tool key -> Bazel target, built binary and release asset prefix.
TOOLS = {
    "resizer": {
        "binary": "resizer",
        "target": "//tools/resizer:resizer",
        "path": "bazel-bin/tools/resizer/resizer",
        "asset": "resizer",
    },
}

# Target triple, runner and extra Bazel flags.
PLATFORMS = [
    {"triple": "aarch64-apple-darwin", "os": "macos-latest", "platform": ""},
    {"triple": "x86_64-apple-darwin", "os": "macos-15-intel", "platform": ""},
    {
        "triple": "x86_64-unknown-linux-musl",
        "os": "ubuntu-latest",
        "platform": (
            "--platforms=@rules_rs//rs/platforms:x86_64-unknown-linux-musl "
            "--extra_toolchains=@llvm//toolchain:all"
        ),
    },
    {
        "triple": "aarch64-unknown-linux-musl",
        "os": "ubuntu-24.04-arm",
        "platform": (
            "--platforms=@rules_rs//rs/platforms:aarch64-unknown-linux-musl "
            "--extra_toolchains=@llvm//toolchain:all"
        ),
    },
    {
        "triple": "x86_64-pc-windows-gnullvm",
        "os": "ubuntu-latest",
        "platform": (
            "--platforms=@rules_rs//rs/platforms:x86_64-pc-windows-gnullvm "
            "--extra_toolchains=@llvm//toolchain:all "
            "--@rules_rust//rust/settings:experimental_use_cc_common_link=True"
        ),
    },
]


def tools_to_build(changed, force=False):
    """The changed tool keys (or every tool when forced)."""
    if force:
        return list(TOOLS)
    return [tool for tool in TOOLS if tool in changed]


def platforms():
    """The matrix include entries: one job per platform."""
    return [
        {
            "triple": platform["triple"],
            "os": platform["os"],
            "platform": platform["platform"],
            "skip": False,
        }
        for platform in PLATFORMS
    ]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("matrix", help="Print the platform matrix include JSON.")
    commands.add_parser("tools", help="Print the tool keys, one per line.")
    commands.add_parser("detect", help="Print 'key binary asset' lines for change detection.")
    commands.add_parser("platforms", help="Print 'triple|flags' lines.")
    args = parser.parse_args()

    if args.command == "matrix":
        print(json.dumps(platforms(), separators=(",", ":")))
    elif args.command == "tools":
        print("\n".join(TOOLS))
    elif args.command == "detect":
        for tool, info in TOOLS.items():
            print("%s %s %s" % (tool, info["binary"], info["asset"]))
    elif args.command == "platforms":
        for platform in PLATFORMS:
            print("%s|%s" % (platform["triple"], platform["platform"]))


if __name__ == "__main__":
    main()
