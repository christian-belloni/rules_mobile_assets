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
import time

from binaries import TOOLS, tools_to_build
from package_binary import package

# Musl legs are subject to transient toolchain download and runner failures.
MUSL_ATTEMPTS = 3


def attempts_for(triple):
    """The number of build attempts for a triple (musl legs are retried)."""
    return MUSL_ATTEMPTS if "musl" in triple else 1


def build(target, flags, triple):
    """Builds a target, retrying musl legs; returns whether it succeeded."""
    attempts = attempts_for(triple)
    for attempt in range(1, attempts + 1):
        print("Building %s (attempt %d/%d)" % (target, attempt, attempts), flush=True)
        result = subprocess.run(["bazel", "build", "-c", "opt", target, *flags])
        if result.returncode == 0:
            return True
        if attempt < attempts:
            print("attempt %d failed; retrying" % attempt, flush=True)
            time.sleep(5 * attempt)
    return False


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
        if not build(info["target"], flags, args.triple):
            failures.append(tool)
            continue
        print(package(tool, args.triple, args.tag, args.dist), flush=True)

    if failures:
        sys.exit("failed to build: %s" % ", ".join(failures))


if __name__ == "__main__":
    main()
