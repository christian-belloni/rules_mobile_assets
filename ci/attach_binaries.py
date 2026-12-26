#!/usr/bin/env python3
"""Attaches built binaries (or the previous release's) to a release."""

import glob
import os
import shutil
import subprocess
import sys

from binaries import PLATFORMS, TOOLS


def download_previous(tag, repository, directory):
    subprocess.run(
        [
            "gh", "release", "download", tag,
            "-R", repository,
            "--pattern", "*-*.tar.gz",
            "--pattern", "*-*.tar.gz.sha256",
            "--dir", directory,
            "--clobber",
        ],
        check=False,
    )


def main():
    tag = os.environ["TAG"]
    version = tag.removeprefix("v")
    previous = os.environ.get("PREVIOUS", "")
    previous_version = previous.removeprefix("v")
    changed = {tool for tool in os.environ.get("CHANGED", "").split(",") if tool}
    repository = os.environ["GITHUB_REPOSITORY"]
    dist = "dist"
    os.makedirs(dist, exist_ok=True)

    missing = []
    for tool, info in TOOLS.items():
        if tool in changed:
            for platform in PLATFORMS:
                expected = "%s-%s-%s.tar.gz" % (info["asset"], version, platform["triple"])
                if not os.path.exists(os.path.join(dist, expected)):
                    missing.append(expected)
        elif previous:
            previous_dir = os.path.join("previous", tool)
            os.makedirs(previous_dir, exist_ok=True)
            download_previous(previous, repository, previous_dir)
            for path in glob.glob(os.path.join(previous_dir, info["asset"] + "-*")):
                name = os.path.basename(path).replace(previous_version, version)
                dest = os.path.join(dist, name)
                if path.endswith(".sha256"):
                    # The sidecar names the archive, so rewrite it with the new version.
                    with open(path) as f:
                        content = f.read()
                    with open(dest, "w") as f:
                        f.write(content.replace(previous_version, version))
                else:
                    shutil.copy2(path, dest)

    files = sorted(
        glob.glob(os.path.join(dist, "*.tar.gz"))
        + glob.glob(os.path.join(dist, "*.tar.gz.sha256"))
    )
    if files:
        subprocess.run(["gh", "release", "upload", tag, "--clobber"] + files, check=True)
    else:
        print("nothing to attach", file=sys.stderr)

    if missing:
        print("missing binaries:", file=sys.stderr)
        for name in missing:
            print("  " + name, file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
