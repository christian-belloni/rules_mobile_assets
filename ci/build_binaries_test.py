#!/usr/bin/env python3
"""Tests for build_binaries.py retry policy."""

import unittest

from build_binaries import MUSL_ATTEMPTS, attempts_for


class AttemptsTest(unittest.TestCase):
    def test_gnu_is_not_retried(self):
        self.assertEqual(attempts_for("x86_64-unknown-linux-gnu"), 1)

    def test_musl_is_retried(self):
        self.assertEqual(attempts_for("x86_64-unknown-linux-musl"), MUSL_ATTEMPTS)

    def test_other_platforms_are_not_retried(self):
        self.assertEqual(attempts_for("aarch64-apple-darwin"), 1)
        self.assertEqual(attempts_for("x86_64-pc-windows-gnullvm"), 1)


if __name__ == "__main__":
    unittest.main()
