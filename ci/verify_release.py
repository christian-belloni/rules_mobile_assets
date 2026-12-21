#!/usr/bin/env python3
"""Verifies the integrity advertised in a release's notes against its archive.

usage: verify_release.py [<tag>]   (defaults to the latest tag)
"""

import base64
import hashlib
import os
import re
import subprocess
import sys
import tempfile


def main():
    if len(sys.argv) > 1:
        tag = sys.argv[1]
    else:
        tag = subprocess.check_output(
            ["git", "describe", "--tags", "--abbrev=0"], text=True
        ).strip()

    body = subprocess.check_output(
        ["gh", "release", "view", tag, "--json", "body", "-q", ".body"], text=True
    )
    match = re.search(r'integrity = "(sha256-[^"]+)"', body)
    if not match:
        sys.exit("no integrity found in the notes for %s" % tag)
    expected = match.group(1)

    version = tag.removeprefix("v")
    asset = "rules_mobile_assets-%s.tar.gz" % version
    with tempfile.TemporaryDirectory() as work:
        subprocess.run(
            ["gh", "release", "download", tag, "--pattern", asset, "--dir", work, "--clobber"],
            check=True,
        )
        digest = hashlib.sha256(open(os.path.join(work, asset), "rb").read()).digest()
        actual = "sha256-" + base64.b64encode(digest).decode()

    print("%s: %s" % (tag, "ok" if actual == expected else "MISMATCH (notes %s, actual %s)" % (expected, actual)))
    sys.exit(0 if actual == expected else 1)


if __name__ == "__main__":
    main()
