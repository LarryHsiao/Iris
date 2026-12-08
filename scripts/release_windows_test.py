#!/usr/bin/env python3
"""Tests for release_windows.py.

git and openssl are real, against a throwaway remote and a throwaway key;
GitHub and the signing tool are stubs that record how they were called. Nothing
leaves the machine. Runs on macOS and Linux: the stubs are shell scripts.
"""

import base64
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

SCRIPTS = Path(__file__).parent
sys.path.insert(0, str(SCRIPTS))
import release_windows  # noqa: E402
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
INSTALLER = "build/publish/iris-setup-1.10.0.exe"
FEED = """<?xml version='1.0' encoding='UTF-8'?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
    <channel>
        <title>Iris</title>
        <item><sparkle:version>16</sparkle:version><enclosure url="https://example/Iris.dmg" sparkle:os="macos" /></item>
    </channel>
</rss>
"""
GH = """#!/bin/sh
echo "gh $* token=$GH_TOKEN" >> "$CALLS"
case "$1 $2" in
  "release view")
    [ -z "$GITHUB_DOWN" ] || { echo "HTTP 502" >&2; exit 1; }
    [ -n "$RELEASE_EXISTS$PUBLISHED" ] || { echo "release not found" >&2; exit 1; }
    case "$*" in *assets*) [ -z "$PUBLISHED" ] || echo iris-setup-1.10.0.exe ;; esac ;;
  "release download")
    while [ "$1" != --dir ]; do shift; done
    printf published > "$2/iris-setup-1.10.0.exe" ;;
  "release upload") [ -z "$UPLOAD_FAILS" ] ;;
esac
"""
FVM = """#!/bin/sh
echo "fvm $*" >> "$CALLS"
for last; do :; done
[ -f "$last" ] && echo "key file was there" >> "$CALLS"
echo "$last" > "$CALLS.keypath"
[ "$2" = flutter ] && exit 0
[ -z "$SIGNED" ] || { echo "$SIGNED"; exit 0; }
eval "file=\\${$(($# - 1))}"
signature=$(openssl dgst -sha1 -binary "$file" | openssl dgst -sha1 -sign "$last" | openssl base64 | head -c 400)
[ -z "$WRONG_SIGNATURE" ] || signature=$(printf other | openssl dgst -sha1 -sign "$last" | openssl base64)
printf 'sparkle:dsaSignature="%s" length="0"' "$signature"
"""


POWERSHELL = """#!/bin/sh
echo "powershell installer=$IRIS_INSTALLER" >> "$CALLS"
[ -z "$UNSIGNED" ] || { echo "NotSigned "; exit 0; }
echo "UnknownError ${SIGNER:-%s}"
""" % release_windows.CODE_SIGNER


def key_pair(folder):
    """A throwaway DSA key pair: (private PEM bytes, public PEM bytes)."""
    parameters, private = folder / "param.pem", folder / "priv.pem"
    run = lambda *a: subprocess.run(["openssl", *a], check=True, capture_output=True)
    run("dsaparam", "-out", str(parameters), "2048")
    run("gendsa", "-out", str(private), str(parameters))
    public = run("dsa", "-in", str(private), "-pubout").stdout
    return private.read_bytes(), public


@unittest.skipIf(os.name == "nt", "the stubs are shell scripts")
class ReleaseWindowsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        cls.private, cls.public = key_pair(Path(folder.name))

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.box = Path(folder.name)
        self.repo, self.origin = self.box / "repo", self.box / "origin.git"
        self.calls = self.box / "calls"
        self.calls.touch()
        self.git(self.box, "init", "--bare", "-b", "main", str(self.origin))
        self.git(self.box, "clone", str(self.origin), str(self.repo))
        self.fill_repository()
        self.stub("gh", GH)
        self.stub("fvm", FVM)
        self.stub("powershell", POWERSHELL)

    def git(self, where, *arguments):
        done = subprocess.run(["git", "-C", str(where), *arguments],
                              check=True, capture_output=True, text=True)
        return done.stdout.strip()

    def fill_repository(self):
        self.git(self.repo, "config", "user.name", "Test")
        self.git(self.repo, "config", "user.email", "test@example.com")
        (self.repo / "scripts").mkdir()
        for name in ("release_windows.py", "update_appcast.py"):
            shutil.copy(SCRIPTS / name, self.repo / "scripts" / name)
        (self.repo / "pubspec.yaml").write_text("name: iris\nversion: 1.10.0+16\n")
        (self.repo / ".gitignore").write_text("build/\n")
        (self.repo / "dsa_pub.pem").write_bytes(self.public)
        (self.repo / "windows/runner").mkdir(parents=True)
        (self.repo / "windows/runner/Runner.rc").write_text(
            'DSAPub      DSAPEM      "../../dsa_pub.pem"\n')
        (self.repo / "appcast.xml").write_text(FEED)
        self.git(self.repo, "checkout", "-B", "main")
        self.commit_and_tag("start")
        (self.repo / "build/publish").mkdir(parents=True)
        (self.repo / INSTALLER).write_bytes(b"installer")
        self.stamp(self.git(self.repo, "rev-parse", "HEAD"))

    def commit_and_tag(self, message):
        self.git(self.repo, "add", "-A")
        self.git(self.repo, "commit", "-m", message)
        self.git(self.repo, "tag", "-f", "v1.10.0")
        self.git(self.repo, "push", "-f", "origin", "main", "v1.10.0")

    def stamp(self, commit):
        (self.repo / (INSTALLER + ".commit")).write_text(commit + "\n")

    def stub(self, name, body):
        folder = self.box / "bin"
        folder.mkdir(exist_ok=True)
        (folder / name).write_text(body)
        (folder / name).chmod(0o755)

    def release(self, *arguments, **variables):
        environment = {
            "PATH": f"{self.box / 'bin'}{os.pathsep}{os.environ['PATH']}",
            "HOME": str(self.box), "CALLS": str(self.calls), "GH_TOKEN": "token",
            "WINDOWS_UPDATE_KEY_BASE64": base64.b64encode(self.private).decode(),
            **variables,
        }
        return subprocess.run(
            [sys.executable, str(self.repo / "scripts/release_windows.py"), *arguments],
            env=environment, capture_output=True, text=True,
        )

    def called(self, text):
        return text in self.calls.read_text()

    def feed(self):
        return self.git(self.origin, "show", "main:appcast.xml")

    def windows_entry(self):
        for enclosure in ET.fromstring(self.feed().encode()).iter("enclosure"):
            if enclosure.get(SPARKLE + "os") == "windows":
                return enclosure
        return None

    def assert_stopped_before_upload(self, result, saying):
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn(saying, result.stderr)
        self.assertFalse(self.called("gh release upload"))
        self.assertIsNone(self.windows_entry())

    def test_a_release_uploads_and_enters_the_installer(self):
        expected = ("1.10.0+16", str(len(b"installer")))
        result = self.release("refs/tags/v1.10.0")
        self.assertEqual(result.returncode, 0, result.stderr)
        entry = self.windows_entry()
        self.assertEqual((entry.get(SPARKLE + "version"), entry.get("length")), expected)
        signature = entry.get(SPARKLE + "dsaSignature")
        self.assertEqual("".join(signature.split()), signature)
        self.assertRegex(self.calls.read_text(),
                         r"(?m)^powershell installer=.*iris-setup-1\.10\.0\.exe$")
        self.assertTrue(self.called("fvm flutter pub get"))
        self.assertTrue(self.called("gh release create v1.10.0 --verify-tag"))
        self.assertTrue(self.called(f"gh release upload v1.10.0 {INSTALLER}"))
        self.assertIn("Iris.dmg", self.feed())

    def test_the_private_key_does_not_outlive_the_run(self):
        expected = False
        self.release("v1.10.0")
        self.assertTrue(self.called("key file was there"))
        keypath = Path(Path(str(self.calls) + ".keypath").read_text().strip())
        self.assertEqual(keypath.exists(), expected)

    def test_a_branch_releases_nothing(self):
        expected = 0
        result = self.release("v2-rewrite")
        self.assertEqual(result.returncode, expected)
        self.assertFalse(self.called("gh"))

    def test_a_tag_unlike_pubspec_is_refused(self):
        self.assert_stopped_before_upload(self.release("v9.9.9"), "pubspec")

    def test_a_checkout_off_the_tag_is_refused(self):
        self.git(self.repo, "commit", "--allow-empty", "-m", "later")
        self.assert_stopped_before_upload(self.release("v1.10.0"), "not the commit")

    def test_an_installer_from_another_commit_is_refused(self):
        self.stamp("0000000")
        self.assert_stopped_before_upload(self.release("v1.10.0"), "this commit")

    def test_an_app_built_without_the_public_key_is_refused(self):
        (self.repo / "dsa_pub.pem").unlink()
        self.commit_and_tag("no key")
        self.stamp(self.git(self.repo, "rev-parse", "HEAD"))
        self.assert_stopped_before_upload(self.release("v1.10.0"), "dsa_pub.pem")

    def test_a_private_key_that_does_not_match_is_refused(self):
        with tempfile.TemporaryDirectory() as folder:
            other, _ = key_pair(Path(folder))
        result = self.release(
            "v1.10.0", WINDOWS_UPDATE_KEY_BASE64=base64.b64encode(other).decode())
        self.assert_stopped_before_upload(result, "does not match")

    def test_a_newer_windows_build_in_the_feed_is_refused(self):
        (self.repo / "appcast.xml").write_text(FEED.replace(
            "</channel>",
            '<item><enclosure url="u" sparkle:os="windows" '
            'sparkle:version="1.11.0+17" /></item></channel>'))
        self.commit_and_tag("newer")
        self.stamp(self.git(self.repo, "rev-parse", "HEAD"))
        result = self.release("v1.10.0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("newer", result.stderr)
        self.assertFalse(self.called("gh release upload"))

    def test_a_published_installer_is_signed_not_replaced(self):
        expected = str(len(b"published"))
        result = self.release("v1.10.0", PUBLISHED="1")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(self.called("gh release upload"))
        self.assertEqual(self.windows_entry().get("length"), expected)

    def test_github_not_answering_stops_the_release(self):
        self.assert_stopped_before_upload(
            self.release("v1.10.0", GITHUB_DOWN="1"), "cannot ask GitHub")

    def test_an_unreadable_signature_stops_the_release(self):
        self.assert_stopped_before_upload(
            self.release("v1.10.0", SIGNED="garbage"), "signature")

    def test_an_installer_without_a_code_signature_is_refused(self):
        self.assert_stopped_before_upload(
            self.release("v1.10.0", UNSIGNED="1"), "code signature")

    def test_an_installer_signed_by_another_certificate_is_refused(self):
        self.assert_stopped_before_upload(
            self.release("v1.10.0", SIGNER="0" * 40), "another certificate")

    def test_a_signature_the_app_would_reject_is_refused(self):
        self.assert_stopped_before_upload(
            self.release("v1.10.0", WRONG_SIGNATURE="1"), "would reject")

    def test_an_app_that_does_not_carry_the_key_is_refused(self):
        (self.repo / "windows/runner/Runner.rc").write_text("// no key\n")
        self.commit_and_tag("no resource")
        self.stamp(self.git(self.repo, "rev-parse", "HEAD"))
        self.assert_stopped_before_upload(self.release("v1.10.0"), "Runner.rc")

    def vault(self, answer):
        hook = self.box / ".claude/hooks/secret.sh"
        hook.parent.mkdir(parents=True)
        hook.write_text(f'echo "secret.sh $*" >> "$CALLS"\n{answer}\n')

    def test_the_key_comes_from_the_vault_when_not_given(self):
        expected = "secret.sh winsparkle-dsa-key password -"
        self.vault(f"printf %s {base64.b64encode(self.private).decode()}")
        result = self.release("v1.10.0", WINDOWS_UPDATE_KEY_BASE64="")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(self.called(expected))

    def test_a_key_that_is_not_base64_is_refused_without_a_traceback(self):
        result = self.release("v1.10.0", WINDOWS_UPDATE_KEY_BASE64="abc")
        self.assert_stopped_before_upload(result, "not base64")
        self.assertNotIn("Traceback", result.stderr)

    def test_a_resource_naming_another_key_is_refused(self):
        (self.repo / "windows/runner/Runner.rc").write_text(
            'DSAPub      DSAPEM      "../../other.pem"\n')
        self.commit_and_tag("other key")
        self.stamp(self.git(self.repo, "rev-parse", "HEAD"))
        self.assert_stopped_before_upload(self.release("v1.10.0"), "Runner.rc")

    def test_no_key_anywhere_stops_the_release(self):
        self.vault("exit 1")
        self.assert_stopped_before_upload(
            self.release("v1.10.0", WINDOWS_UPDATE_KEY_BASE64=""), "winsparkle-dsa-key")

    def test_without_a_token_the_owner_sign_in_is_used(self):
        expected = "gh auth token --user LarryHsiao"
        self.release("v1.10.0", GH_TOKEN="")
        self.assertTrue(self.called(expected))

    def test_a_dry_run_before_main_has_a_feed_still_shows_the_entry(self):
        expected = "1.10.0+16"
        self.git(self.repo, "rm", "-q", "appcast.xml")
        self.commit_and_tag("no feed")
        (self.repo / "appcast.xml").write_text(FEED)
        self.stamp(self.git(self.repo, "rev-parse", "HEAD"))
        result = self.release("v1.10.0", "--dry-run")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(expected, result.stdout)

    def test_a_failed_upload_leaves_the_feed_alone(self):
        result = self.release("v1.10.0", UPLOAD_FAILS="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertIsNone(self.windows_entry())

    def test_a_refused_push_is_tried_again(self):
        hook = self.origin / "hooks/pre-receive"
        hook.write_text('#!/bin/sh\n[ -f once ] && exit 0\ntouch once\nexit 1\n')
        hook.chmod(0o755)
        result = self.release("v1.10.0")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIsNotNone(self.windows_entry())

    def test_a_dry_run_changes_nothing_remote(self):
        expected = self.feed()
        result = self.release("v1.10.0", "--dry-run")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("1.10.0+16", result.stdout)
        self.assertEqual(self.feed(), expected)
        self.assertFalse(self.called("gh release"))
        self.assertEqual(len(self.git(self.repo, "worktree", "list").splitlines()), 1)


class SignatureTest(unittest.TestCase):
    """What Windows answers: "<status> <thumbprint of the signer>"."""

    OURS = release_windows.CODE_SIGNER

    def problem(self, answer):
        return release_windows.signature_problem(answer)

    def test_our_certificate_is_accepted_trusted_or_not(self):
        expected = None
        for status in ("Valid", "UnknownError"):
            self.assertEqual(self.problem(f"{status} {self.OURS}\n"), expected)

    def test_a_file_changed_after_signing_is_refused(self):
        expected = "no intact code signature"
        self.assertIn(expected, self.problem(f"HashMismatch {self.OURS}"))

    def test_an_unsigned_file_or_no_answer_is_refused(self):
        expected = "no intact code signature"
        for answer in ("NotSigned ", ""):
            self.assertIn(expected, self.problem(answer))

    def test_another_certificate_is_refused_even_when_trusted(self):
        expected = "another certificate"
        self.assertIn(expected, self.problem("Valid " + "0" * 40))


class BashTest(unittest.TestCase):
    """On Windows "bash" on the PATH may be WSL, which cannot see the vault hook."""

    def test_windows_uses_the_bash_beside_git(self):
        with tempfile.TemporaryDirectory() as folder:
            expected = Path(folder) / "bin/bash.exe"
            expected.parent.mkdir()
            expected.touch()
            git = str(Path(folder) / "cmd/git.exe")
            found = release_windows.bash_for("nt", {"git": git, "bash": "wsl"}.get)
        self.assertEqual(found, str(expected))

    def test_windows_without_it_takes_the_one_on_the_path(self):
        expected = "bash"
        self.assertEqual(release_windows.bash_for("nt", {}.get), expected)

    def test_elsewhere_takes_the_one_on_the_path(self):
        expected = "bash"
        self.assertEqual(release_windows.bash_for("posix", {"git": "/g"}.get), expected)


if __name__ == "__main__":
    unittest.main()
