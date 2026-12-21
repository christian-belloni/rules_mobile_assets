#!/usr/bin/env python3
"""Packages one built binary as a release asset.

usage: package_binary.py <tool> <triple> <tag> <dist dir>
"""

import hashlib
import os
import shutil
import sys
import tarfile
import tempfile

from binaries import TOOLS


def package(tool, triple, tag, dist):
    """Packages the built binary and returns the archive path."""
    version = tag.removeprefix("v")
    info = TOOLS[tool]

    source = info["path"]
    windows = "windows" in triple
    if not os.path.exists(source):
        source += ".exe"
    if not os.path.exists(source):
        sys.exit("missing binary %s" % source)

    member = info["asset"] + (".exe" if windows else "")
    os.makedirs(dist, exist_ok=True)
    archive = os.path.join(dist, "%s-%s-%s.tar.gz" % (info["asset"], version, triple))

    with tempfile.TemporaryDirectory() as work:
        members = [member]
        shutil.copy2(source, os.path.join(work, member))
        if os.path.exists("LICENSE"):
            shutil.copy2("LICENSE", os.path.join(work, "LICENSE"))
            members.append("LICENSE")
        with tarfile.open(archive, "w:gz") as tar:
            for name in members:
                tar.add(os.path.join(work, name), arcname=name)

    with open(archive, "rb") as f:
        digest = hashlib.sha256(f.read()).hexdigest()
    with open(archive + ".sha256", "w") as f:
        f.write("%s  %s\n" % (digest, os.path.basename(archive)))
    return archive


def main():
    tool, triple, tag, dist = sys.argv[1:5]
    print(package(tool, triple, tag, dist))


if __name__ == "__main__":
    main()
