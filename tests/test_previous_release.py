"""Offline checks for selecting the release that can run in the rollback replay."""
import hashlib
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import run_addon


class PublishedPrevious(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.stage = Path(folder.name)
        self.name = "WhatNow-0.1.0-alpha.9.zip"
        self.data = b"incomplete ZIP"
        self.digest = hashlib.sha256(self.data).hexdigest()
        self.pin = f"{self.digest}  {self.name}\n"

    def fetch(self, pin, candidate="0.1.0-alpha.10"):
        return run_addon.published_previous(self.stage, candidate, pin)

    def download(self, command, *, check):
        self.assertTrue(check)
        self.assertEqual(command[-1],
                         f"https://github.com/felipebarbosa4/whatnow/releases/download/v0.1.0-alpha.9/{self.name}")
        Path(command[command.index("--output") + 1]).write_bytes(self.data)

    @patch("run_addon.subprocess.run")
    def test_reject_before_download(self, download):
        for pin in ("", self.pin * 2, self.pin[1:], self.pin.replace(".9.zip", ".8.zip"),
                    self.pin.replace(self.name, "../" + self.name)):
            with self.subTest(pin=pin), self.assertRaises(ValueError):
                self.fetch(pin)
        for version in ("0.1.0-alpha.1", "0.1.0-alpha.010", "0.1.0", "../0.1.0-alpha.10"):
            with self.subTest(version=version), self.assertRaises(ValueError):
                self.fetch(self.pin, version)
        download.assert_not_called()

    @patch("run_addon.verify")
    def test_failed_transfer_or_substitution_cannot_reach_zip_reader(self, verify):
        with patch("run_addon.subprocess.run", side_effect=subprocess.CalledProcessError(22, "curl")):
            with self.assertRaises(subprocess.CalledProcessError):
                self.fetch(self.pin)
        with patch("run_addon.subprocess.run", side_effect=self.download):
            with self.assertRaisesRegex(ValueError, "SHA-256"):
                self.fetch(self.pin.replace(self.digest, "0" * 64))
        verify.assert_not_called()

    def test_matching_digest_still_requires_a_valid_zip(self):
        from zipfile import BadZipFile
        with patch("run_addon.subprocess.run", side_effect=self.download):
            with self.assertRaises(BadZipFile):
                self.fetch(self.pin)

    def test_matching_digest_still_requires_the_previous_version(self):
        self.data = run_addon.package(self.stage / "candidate").read_bytes()
        pin = f"{hashlib.sha256(self.data).hexdigest()}  {self.name}\n"
        with patch("run_addon.subprocess.run", side_effect=self.download):
            with self.assertRaisesRegex(ValueError, "Unexpected addon version"):
                self.fetch(pin)


if __name__ == "__main__":
    unittest.main()
