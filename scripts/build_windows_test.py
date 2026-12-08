#!/usr/bin/env python3
"""Runs build_windows.ps1 with every outside tool replaced by a stub.

Checks the script's own steps: order of signing, what it leaves behind and what
it removes. It says nothing about Flutter, Inno Setup or signtool themselves.
Runs on macOS and Linux with PowerShell (pwsh) installed; the stubs are shell
scripts, so it is skipped on Windows.
"""

import base64
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("build_windows.ps1")
INSTALLER = "build/publish/iris-setup-1.10.0.exe"
RUNTIME = ("msvcp140.dll", "vcruntime140.dll", "vcruntime140_1.dll")
STUBS = {
    "git": 'case "$1" in rev-parse) echo abc123 ;; status) printf "%s" "$DIRTY" ;; esac',
    "fvm": 'echo "fvm $*" >> "$CALLS"\n'
           '[ "$2" = build ] || exit 0\n'
           '[ -z "$BUILD_FAILS" ] || exit 1\n'
           'mkdir -p build/windows/x64/runner/Release\n'
           'echo app > build/windows/x64/runner/Release/iris.exe',
    "ISCC": 'echo "ISCC $*" >> "$CALLS"\n'
            'mkdir -p build/installer\n'
            'echo setup > "build/installer/iris-setup-${1#/DMyAppVersion=}.exe"',
    "signtool": 'for last; do :; done\necho "signtool $last" >> "$CALLS"\n'
                'echo "$3" > "$CALLS.pfx"',
}


@unittest.skipIf(os.name == "nt" or not shutil.which("pwsh"), "needs pwsh, not on Windows")
class BuildWindowsTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        box = Path(folder.name)
        self.repo, self.calls = box / "repo", box / "calls"
        self.bin = box / "bin"
        (self.repo / "scripts").mkdir(parents=True)
        self.bin.mkdir()
        self.calls.touch()
        shutil.copy(SCRIPT, self.repo / "scripts")
        (self.repo / "pubspec.yaml").write_text("name: iris\nversion: 1.10.0+16\n")
        self.runtime = box / "system32"
        self.runtime.mkdir()
        for name in RUNTIME:
            (self.runtime / name).write_text("dll")
        for name, body in STUBS.items():
            (self.bin / name).write_text(f"#!/bin/sh\n{body}\n")
            (self.bin / name).chmod(0o755)

    def build(self, **variables):
        environment = {
            **os.environ,
            "PATH": f"{self.bin}{os.pathsep}{os.environ['PATH']}",
            "CALLS": str(self.calls), "DIRTY": "", "BUILD_FAILS": "",
            "WINDOWS_CODESIGN_PFX_BASE64": base64.b64encode(b"pfx").decode(),
            "CERT_PASSWORD": "p", "VC_RUNTIME_DIR": str(self.runtime),
            **variables,
        }
        return subprocess.run(
            ["pwsh", "-NoProfile", "-File", str(self.repo / "scripts/build_windows.ps1")],
            env=environment, capture_output=True, text=True,
        )

    def signed(self):
        return [Path(line.split(" ", 1)[1].replace("\\", "/")).name
                for line in self.calls.read_text().splitlines()
                if line.startswith("signtool")]

    def certificate_remains(self):
        recorded = Path(f"{self.calls}.pfx")
        return recorded.exists() and Path(recorded.read_text().strip()).exists()

    def test_leaves_a_signed_installer_and_its_commit(self):
        expected = (["iris.exe", "iris-setup-1.10.0.exe"], "abc123")
        result = self.build()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue((self.repo / INSTALLER).exists())
        stamp = (self.repo / (INSTALLER + ".commit")).read_text().strip()
        self.assertEqual((self.signed(), stamp), expected)

    def test_puts_the_visual_c_runtime_beside_the_app(self):
        expected = sorted(RUNTIME)
        self.build()
        release = self.repo / "build/windows/x64/runner/Release"
        self.assertEqual(sorted(p.name for p in release.glob("*.dll")), expected)

    def test_marks_a_build_with_uncommitted_changes(self):
        expected = "abc123-dirty"
        self.build(DIRTY=" M lib/main.dart")
        self.assertEqual((self.repo / (INSTALLER + ".commit")).read_text().strip(), expected)

    def test_removes_the_certificate_afterwards(self):
        expected = False
        self.build()
        self.assertEqual(self.certificate_remains(), expected)

    def test_a_failed_build_leaves_no_earlier_installer(self):
        expected = False
        (self.repo / "build/publish").mkdir(parents=True)
        (self.repo / INSTALLER).write_text("old")
        result = self.build(BUILD_FAILS="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.repo / INSTALLER).exists(), expected)

    def test_a_missing_certificate_stops_before_the_build(self):
        expected = ""
        result = self.build(WINDOWS_CODESIGN_PFX_BASE64="")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.calls.read_text(), expected)


if __name__ == "__main__":
    unittest.main()
