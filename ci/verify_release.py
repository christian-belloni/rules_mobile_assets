#!/usr/bin/env python3
"""Verifies release integrity.

Checks the source archive against the SRI advertised in the release notes and
every binary archive against its published `.sha256` sidecar.

usage: verify_release.py [<tag>]   (defaults to the latest tag)
"""

import base64
import hashlib
import os
import re
import subprocess
import sys
import tempfile


def _download(tag, work, *patterns):
    args = ["gh", "release", "download", tag, "--dir", work, "--clobber"]
    for pattern in patterns:
        args += ["--pattern", pattern]
    subprocess.run(args, check=True)


def _sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def _check_binaries(tag, work):
    _download(tag, work, "resizer-*.tar.gz", "resizer-*.tar.gz.sha256")
    archives = sorted(
        name
        for name in os.listdir(work)
        if name.startswith("resizer-") and name.endswith(".tar.gz")
    )
    if not archives:
        return ["no binary archives found"]

    failures = []
    for archive in archives:
        path = os.path.join(work, archive)
        sidecar = path + ".sha256"
        if not os.path.exists(sidecar):
            failures.append("%s: missing checksum sidecar" % archive)
            continue
        with open(sidecar) as f:
            expected = f.read().split()[0]
        actual = _sha256(path)
        if actual != expected:
            failures.append("%s: expected %s, got %s" % (archive, expected, actual))
    return failures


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

    failures = []
    with tempfile.TemporaryDirectory() as work:
        _download(tag, work, asset)
        digest = hashlib.sha256(open(os.path.join(work, asset), "rb").read()).digest()
        actual = "sha256-" + base64.b64encode(digest).decode()
        if actual != expected:
            failures.append("%s: notes say %s, actual %s" % (asset, expected, actual))

        failures.extend(_check_binaries(tag, work))

    if failures:
        for failure in failures:
            print(failure, file=sys.stderr)
        sys.exit(1)
    print("%s: ok" % tag)


if __name__ == "__main__":
    main()
