#!/usr/bin/env python3
"""Tests for binaries.py matrix generation."""

import os
import re
import unittest

from binaries import PLATFORMS, TOOLS, platforms, tools_to_build


class SupportedPlatformsTest(unittest.TestCase):
    def test_starlark_supported_platforms_match_release_matrix(self):
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        path = os.path.join(
            root, "mobile_assets", "toolchains", "prebuilt_binaries.bzl"
        )
        with open(path) as f:
            text = f.read()
        block = text.split("SUPPORTED_PLATFORMS = {", 1)[1].split("}", 1)[0]
        triples = re.findall(r'"([^"]+)":', block)
        self.assertEqual(triples, [platform["triple"] for platform in PLATFORMS])


class PlatformsTest(unittest.TestCase):
    def test_one_entry_per_platform(self):
        entries = platforms()
        self.assertEqual(
            [entry["triple"] for entry in entries],
            [platform["triple"] for platform in PLATFORMS],
        )
        self.assertTrue(all(not entry["skip"] for entry in entries))

    def test_platform_flags_are_preserved(self):
        by_triple = {entry["triple"]: entry for entry in platforms()}
        self.assertIn(
            "--platforms=@rules_rs//rs/platforms:x86_64-pc-windows-gnullvm",
            by_triple["x86_64-pc-windows-gnullvm"]["platform"],
        )

    def test_linux_legs_are_musl(self):
        triples = [entry["triple"] for entry in platforms()]
        self.assertIn("x86_64-unknown-linux-musl", triples)
        self.assertIn("aarch64-unknown-linux-musl", triples)
        self.assertNotIn("x86_64-unknown-linux-gnu", triples)
        self.assertNotIn("aarch64-unknown-linux-gnu", triples)


class ToolsToBuildTest(unittest.TestCase):
    def test_no_changes(self):
        self.assertEqual(tools_to_build(set()), [])

    def test_one_tool(self):
        self.assertEqual(tools_to_build({"resizer"}), ["resizer"])

    def test_force_everything(self):
        self.assertEqual(tools_to_build(set(), force=True), list(TOOLS))


if __name__ == "__main__":
    unittest.main()
