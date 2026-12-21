#!/usr/bin/env python3
"""Tests for binaries_changed.py against throwaway git repositories."""

import os
import subprocess
import tempfile
import unittest

from binaries_changed import changed

MODULE = """module(
    name = "rules_mobile_assets",
    version = "{module_version}",
)

toolchains.toolchain(edition = "2024", version = "1.92.0")

crate.from_cargo(
    name = "resizer_crates",
    platform_triples = ["aarch64-apple-darwin"],
)
"""


def git(directory, *args):
    subprocess.run(["git", *args], cwd=directory, check=True, capture_output=True)


class ChangedTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = self.tmp.name
        git(self.dir, "init", "-q")
        git(self.dir, "config", "user.email", "test@example.com")
        git(self.dir, "config", "user.name", "Test")
        os.makedirs(os.path.join(self.dir, "tools/resizer/src"))
        self.write("MODULE.bazel", MODULE.format(module_version="1.0.0"))
        self.write("tools/resizer/Cargo.toml", "[package]\nname = \"resizer\"\n")
        self.write("tools/resizer/src/main.rs", "fn main() {}\n")
        self.commit("v1")

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, name, content):
        with open(os.path.join(self.dir, name), "w") as f:
            f.write(content)

    def commit(self, tag=None):
        git(self.dir, "add", "-A")
        git(self.dir, "commit", "-q", "-m", "commit")
        if tag:
            git(self.dir, "tag", tag)

    def test_source_change_rebuilds(self):
        self.write("tools/resizer/src/main.rs", "fn main() { let _ = 1; }\n")
        self.commit("v2")
        self.assertTrue(changed("resizer", "v1", "v2", self.dir))

    def test_module_version_bump_does_not_rebuild(self):
        self.write("MODULE.bazel", MODULE.format(module_version="1.0.1"))
        self.commit("v2")
        self.assertFalse(changed("resizer", "v1", "v2", self.dir))

    def test_toolchain_version_change_rebuilds(self):
        self.write(
            "MODULE.bazel",
            MODULE.format(module_version="1.0.0").replace("1.92.0", "1.93.0"),
        )
        self.commit("v2")
        self.assertTrue(changed("resizer", "v1", "v2", self.dir))

    def test_unrelated_module_change_does_not_rebuild(self):
        self.write(
            "MODULE.bazel",
            MODULE.format(module_version="1.0.0") + "\nbazel_dep(name = \"platforms\", version = \"1.1.0\")\n",
        )
        self.commit("v2")
        self.assertFalse(changed("resizer", "v1", "v2", self.dir))

    def test_missing_previous_tag_rebuilds(self):
        self.assertTrue(changed("resizer", "", "v1", self.dir))

    def test_unknown_binary(self):
        with self.assertRaises(ValueError):
            changed("nope", "v1", "v1", self.dir)


if __name__ == "__main__":
    unittest.main()
