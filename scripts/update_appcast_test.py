#!/usr/bin/env python3
"""Tests for update_appcast.py. Those that write use their own empty feed."""

import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

SCRIPT = Path(__file__).with_name("update_appcast.py")
LIVE_FEED = Path(__file__).parent.parent / "appcast.xml"
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
EMPTY_FEED = """<?xml version='1.0' encoding='UTF-8'?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
    <channel>
        <title>Iris</title>
    </channel>
</rss>
"""

MAC = ["--os", "macos", "--version", "1.10.0", "--build", "16", "--ed-signature", "ed=="]
WINDOWS = [
    "--os", "windows", "--version", "1.10.0",
    "--full-version", "1.10.0+16", "--dsa-signature", "dsa==",
]


class UpdateAppcastTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.feed = Path(folder.name) / "appcast.xml"
        self.feed.write_text(EMPTY_FEED, encoding="utf-8")

    def run_script(self, *arguments, url="https://example/Iris.dmg"):
        return subprocess.run(
            [sys.executable, str(SCRIPT), "--appcast", str(self.feed),
             "--pub-date", "Tue, 08 Dec 2026 00:00:00 +0000",
             "--url", url, "--length", "7", *arguments],
            capture_output=True, text=True,
        )

    def enclosures(self):
        return [e for e in ET.parse(self.feed).getroot().iter("enclosure")]

    def test_the_repository_feed_has_a_channel_to_write_into(self):
        expected = "Iris"
        self.assertEqual(ET.parse(LIVE_FEED).getroot().findtext("channel/title"), expected)

    def test_a_mac_entry_carries_build_and_signature(self):
        expected = ("16", "1.10.0", "ed==", "macos", "7")
        self.assertEqual(self.run_script(*MAC).returncode, 0)
        item = ET.parse(self.feed).getroot().find("channel/item")
        enclosure = item.find("enclosure")
        self.assertEqual(
            (item.findtext(SPARKLE + "version"),
             item.findtext(SPARKLE + "shortVersionString"),
             enclosure.get(SPARKLE + "edSignature"),
             enclosure.get(SPARKLE + "os"),
             enclosure.get("length")),
            expected,
        )

    def test_the_lowest_system_is_stated_when_given(self):
        expected = "12.0"
        self.run_script(*MAC, "--minimum-system", expected)
        item = ET.parse(self.feed).getroot().find("channel/item")
        self.assertEqual(item.findtext(SPARKLE + "minimumSystemVersion"), expected)

    def test_a_windows_entry_carries_the_full_version(self):
        expected = ("1.10.0+16", "dsa==", "windows")
        self.assertEqual(self.run_script(*WINDOWS).returncode, 0)
        enclosure = self.enclosures()[0]
        self.assertEqual(
            tuple(enclosure.get(SPARKLE + n) for n in ("version", "dsaSignature", "os")),
            expected,
        )

    def test_publishing_again_replaces_only_that_system(self):
        expected = [("windows", "https://example/w.exe"), ("macos", "https://example/new.dmg")]
        self.run_script(*MAC, url="https://example/old.dmg")
        self.run_script(*WINDOWS, url="https://example/w.exe")
        self.run_script(*MAC, url="https://example/new.dmg")
        self.assertEqual(
            [(e.get(SPARKLE + "os"), e.get("url")) for e in self.enclosures()], expected
        )

    def test_a_mac_entry_without_a_signature_is_refused(self):
        expected = self.feed.read_text()
        result = self.run_script("--os", "macos", "--version", "1.10.0", "--build", "16")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.feed.read_text(), expected)

    def test_a_windows_entry_without_a_full_version_is_refused(self):
        expected = self.feed.read_text()
        result = self.run_script("--os", "windows", "--version", "1.10.0", "--dsa-signature", "d")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.feed.read_text(), expected)


if __name__ == "__main__":
    unittest.main()
