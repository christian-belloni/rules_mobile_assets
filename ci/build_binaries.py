#!/usr/bin/env python3
"""Builds and packages every changed tool for one platform.

One job per platform keeps the Bazel server (and its caches) warm across
tools, while packaging immediately after each build because `bazel-bin`
points at the configuration of the last build.
"""

import argparse
import shlex
import subprocess
import sys

from binaries import TOOLS, tools_to_build
from package_binary import package


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--triple", required=True, help="Host triple being built.")
    parser.add_argument("--platform", default="", help="Extra Bazel flags for this triple.")
    parser.add_argument("--changed", default="", help="Comma-separated changed tool keys.")
    parser.add_argument("--tag", required=True, help="Release tag, e.g. v1.0.0.")
    parser.add_argument("--dist", default="dist", help="Output directory.")
    args = parser.parse_args()

    changed = {tool for tool in args.changed.split(",") if tool}
    flags = shlex.split(args.platform)

    failures = []
    for tool in tools_to_build(changed):
        info = TOOLS[tool]
        print("Building %s for %s" % (tool, args.triple), flush=True)
        result = subprocess.run(
            ["bazel", "build", "-c", "opt", info["target"], *flags],
        )
        if result.returncode != 0:
            failures.append(tool)
            continue
        print(package(tool, args.triple, args.tag, args.dist), flush=True)

    if failures:
        sys.exit("failed to build: %s" % ", ".join(failures))


if __name__ == "__main__":
    main()
