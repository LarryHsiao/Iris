#!/usr/bin/env python3
"""Publish the installer build_windows.ps1 built: upload it to the GitHub release
of a version tag, sign it for WinSparkle and enter it in appcast.xml on main.

  python3 scripts/release_windows.py <branch-or-tag> [--dry-run]

The Windows twin of release_macos.sh, with the same rules: nothing happens
unless given a vX.Y.Z tag; the tag must be pubspec.yaml's version and what is
checked out and pushed; the installer must be built from that commit and carry an
intact code signature by CODE_SIGNER; the feed must hold nothing newer; an
installer already published is never replaced (only the commit it came from
cannot be checked then); the update signature must verify with the key the app
carries; and --dry-run changes nothing on GitHub.

Needs: git set up to commit and push to main; gh, with GH_TOKEN or else a
sign-in for the repository's owner; fvm; openssl and powershell; dsa_pub.pem in
the repository, named as DSAPub in windows/runner/Runner.rc; and the matching
private key, base64, in WINDOWS_UPDATE_KEY_BASE64 or else in the Vaultwarden
item winsparkle-dsa-key, read through ~/.claude/hooks/secret.sh (needs bash).
The key is written to a temporary folder only while signing.
"""

import argparse
import base64
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from pathlib import Path

OWNER = "LarryHsiao"
REPOSITORY = f"{OWNER}/Iris"
RESOURCES = Path("windows/runner/Runner.rc")
# The SHA-1 thumbprint of our code-signing certificate (vault item
# windows-codesign). It is self-signed, so it is named here rather than trusted.
CODE_SIGNER = "71BC3C7ECCC8405D4C79EFEDF1D22E3301270E83"
# An intact signature reads Valid where the certificate is trusted and
# UnknownError where it is not; a changed file reads HashMismatch.
INTACT = ("Valid", "UnknownError")
SIGNATURE_PROBE = ("$s = Get-AuthenticodeSignature -LiteralPath $env:IRIS_INSTALLER; "
                   "Write-Output ('{0} {1}' -f $s.Status, $s.SignerCertificate.Thumbprint)")
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
PUBLIC_KEY = Path("dsa_pub.pem")
VAULT_ITEM = "winsparkle-dsa-key"
PUSH_ATTEMPTS = 5


class Refused(Exception):
    """The release must not go on."""


def run(*command, cwd=None, check=True):
    """Runs a tool, found on the PATH (fvm is a .bat file on Windows)."""
    tool = shutil.which(command[0]) or command[0]
    try:
        # No input, so a tool that asks for a passphrase fails instead of waiting.
        done = subprocess.run([tool, *command[1:]], cwd=cwd, capture_output=True,
                              encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
    except FileNotFoundError:
        raise Refused(f"{command[0]} is not on the PATH") from None
    if check and done.returncode != 0:
        raise Refused(f"{command[0]} {command[1]} failed: {done.stderr.strip()}")
    return done


def bash_for(system, which):
    """Git's own bash on Windows: the one on the PATH may be WSL's, which cannot
    see the vault hook or the vault."""
    git = which("git")
    if system == "nt" and git:
        beside = Path(git).parent.parent / "bin/bash.exe"
        if beside.exists():
            return str(beside)
    return "bash"


def signature_problem(answer):
    """Why SIGNATURE_PROBE's "<status> <thumbprint>" will not do, or None."""
    words = answer.split()
    if len(words) != 2 or words[0] not in INTACT:
        return f"has no intact code signature ({' '.join(words) or 'no answer'})"
    if words[1].upper() != CODE_SIGNER:
        return f"is signed by another certificate ({words[1]})"
    return None


class Release:
    def __init__(self, tag, dry_run, work):
        self.tag, self.dry_run, self.work = tag, dry_run, work
        self.tree = work / "main"
        self.version, self.full_version = self.read_version()
        self.name = f"iris-setup-{self.version}.exe"
        self.local = Path("build/publish") / self.name

    def read_version(self):
        text = Path("pubspec.yaml").read_text(encoding="utf-8")
        found = re.search(r"^version:\s*(\d+\.\d+\.\d+)\+(\d+)", text, re.M)
        if not found:
            raise Refused("no version x.y.z+n in pubspec.yaml")
        version, build = found.groups()
        if self.tag != f"v{version}":
            raise Refused(f"tag {self.tag} is not pubspec.yaml's version {version}")
        return version, f"{version}+{build}"

    def refuse(self, reason):
        """A dry run may come before the release is possible: it only reports."""
        if not self.dry_run:
            raise Refused(reason)
        print(f"note: a real release would stop here: {reason}")

    def require_tag_here(self):
        ref = f"refs/tags/{self.tag}"
        listed = run("git", "ls-remote", "origin", ref, ref + "^{}").stdout.split()
        # An annotated tag lists itself, then the commit it names.
        if not listed:
            self.refuse(f"tag {self.tag} is not on the remote")
        elif listed[-2] != self.head():
            self.refuse(f"tag {self.tag} is not the commit checked out here")

    def head(self):
        return run("git", "rev-parse", "HEAD").stdout.strip()

    def fetch_main(self):
        run("git", "fetch", "--quiet", "origin", "+refs/heads/main:refs/remotes/origin/main")

    def open_main(self):
        self.fetch_main()
        run("git", "worktree", "add", "--quiet", "--detach", str(self.tree), "origin/main")
        if not (self.tree / "appcast.xml").exists():
            self.refuse("main has no appcast.xml; merge it into main first")
            shutil.copy("appcast.xml", self.tree / "appcast.xml")
            run("git", "add", "appcast.xml", cwd=self.tree)
        if not self.dry_run:
            run("git", "push", "--quiet", "--dry-run", "origin", "HEAD:main", cwd=self.tree)

    def published_names(self):
        """Only "release not found" means none: "cannot tell" must stop."""
        answer = run("gh", "release", "view", self.tag, "--repo", REPOSITORY,
                     "--json", "assets", "--jq", ".assets[].name", check=False)
        if answer.returncode == 0:
            return answer.stdout.split()
        if "release not found" in answer.stderr:
            return []
        raise Refused(f"cannot ask GitHub about {self.tag}: {answer.stderr.strip()}")

    def choose_installer(self):
        """A published file wins over the local one."""
        if not self.dry_run and self.name in self.published_names():
            run("gh", "release", "download", self.tag, "--repo", REPOSITORY,
                "--pattern", self.name, "--dir", str(self.work))
            print(f"note: {self.tag} already has {self.name}; entering that file")
            return self.work / self.name, True
        if not self.local.exists():
            raise Refused(f"no {self.local}; run scripts/build_windows.ps1 first")
        stamp = Path(f"{self.local}.commit")
        if not stamp.exists() or stamp.read_text().strip() != self.head():
            self.refuse(f"{self.local} was not built from this commit, "
                        "or was built with uncommitted changes")
        return self.local, False

    def require_code_signature(self, installer):
        # Handed over in the environment, so no path needs quoting.
        os.environ["IRIS_INSTALLER"] = str(installer.resolve())
        done = run("powershell", "-NoProfile", "-NonInteractive", "-Command",
                   SIGNATURE_PROBE, check=False)
        problem = signature_problem(done.stdout)
        if problem:
            raise Refused(f"{installer} {problem} {done.stderr.strip()}".strip())

    def require_key_in_app(self):
        """Without it the installed app could check no update at all."""
        resources = RESOURCES.read_text(encoding="utf-8", errors="replace")
        named = rf'^\s*DSAPub\s+DSAPEM\s+"\.\./\.\./{re.escape(PUBLIC_KEY.name)}"'
        if not re.search(named, resources, re.M):
            raise Refused(f"{RESOURCES} does not carry {PUBLIC_KEY} as DSAPub")

    def private_key(self):
        """The key as PEM bytes: from the environment, else from the vault."""
        value = os.environ.get("WINDOWS_UPDATE_KEY_BASE64", "").strip()
        if not value:
            hook = Path.home() / ".claude/hooks/secret.sh"
            # "-": no fallback to some other environment variable.
            answer = run(bash_for(os.name, shutil.which), hook.as_posix(),
                         VAULT_ITEM, "password", "-", check=False)
            value = answer.stdout.strip() if answer.returncode == 0 else ""
        if not value:
            raise Refused("no update key: set WINDOWS_UPDATE_KEY_BASE64 or make "
                          f"the vault item {VAULT_ITEM} readable")
        try:
            return base64.b64decode("".join(value.split()), validate=True)
        except ValueError:
            raise Refused("the update key is not base64 of a PEM file") from None

    def write_key(self):
        """The private key, on disk, checked against the one the app carries."""
        if not PUBLIC_KEY.exists():
            raise Refused(f"no {PUBLIC_KEY}: the app cannot check any update")
        path = self.work / "dsa_priv.pem"
        path.write_bytes(self.private_key())
        public = run("openssl", "dsa", "-in", str(path), "-pubout").stdout
        if public.split() != PUBLIC_KEY.read_text().split():
            raise Refused(f"the private key does not match {PUBLIC_KEY}")
        return path

    def sign(self, installer):
        self.require_key_in_app()
        key = self.write_key()
        try:
            # The signing tool lives in a plugin folder this puts in place.
            run("fvm", "flutter", "pub", "get")
            output = run("fvm", "dart", "run", "auto_updater:sign_update",
                         str(installer), str(key)).stdout
        finally:
            key.unlink()
        found = re.search(r'sparkle:dsaSignature="([^"]+)"', output)
        if not found:
            raise Refused(f"cannot read a signature from: {output.strip()}")
        # openssl wraps long output over lines.
        signature = "".join(found.group(1).split())
        self.require_verifies(installer, signature)
        return signature

    def require_verifies(self, installer, signature):
        """WinSparkle signs the SHA-1 of the file's SHA-1; check it as it will."""
        digest, binary = self.work / "digest", self.work / "signature"
        run("openssl", "dgst", "-sha1", "-binary", "-out", str(digest), str(installer))
        try:
            binary.write_bytes(base64.b64decode(signature, validate=True))
        except ValueError:
            raise Refused("the signature is not base64") from None
        checked = run("openssl", "dgst", "-sha1", "-verify", str(PUBLIC_KEY),
                      "-signature", str(binary), str(digest), check=False)
        if checked.returncode != 0:
            raise Refused("the app would reject this update signature")

    def refuse_downgrade(self):
        def order(version):
            return tuple(int(part) for part in re.split(r"[.+]", version))

        for enclosure in ET.parse(self.tree / "appcast.xml").getroot().iter("enclosure"):
            if enclosure.get(SPARKLE + "os") != "windows":
                continue
            offered = enclosure.get(SPARKLE + "version")
            if order(offered) > order(self.full_version):
                raise Refused(f"the feed already offers a newer build ({offered})")

    def write_feed(self, installer_size, signature):
        stamp = time.strftime("%d %b %Y %H:%M:%S +0000", time.gmtime())
        day = ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")[time.gmtime().tm_wday]
        run(sys.executable, "scripts/update_appcast.py",
            "--appcast", str(self.tree / "appcast.xml"), "--os", "windows",
            "--version", self.version, "--full-version", self.full_version,
            "--dsa-signature", signature, "--length", str(installer_size),
            "--pub-date", f"{day}, {stamp}",
            "--url", f"https://github.com/{REPOSITORY}/releases/download/{self.tag}/{self.name}")
        ET.parse(self.tree / "appcast.xml")

    def upload(self, installer):
        view = ("gh", "release", "view", self.tag, "--repo", REPOSITORY)
        if run(*view, check=False).returncode != 0:
            created = run("gh", "release", "create", self.tag, "--verify-tag", "--title",
                          self.tag, "--generate-notes", "--repo", REPOSITORY, check=False)
            if created.returncode != 0:
                run(*view)  # The macOS job may have created it a moment ago.
        run("gh", "release", "upload", self.tag, installer.as_posix(), "--repo", REPOSITORY)

    def push_feed(self, size, signature):
        """Starts again from main on a refusal: the macOS job writes it too."""
        message = f"chore: publish {self.tag} to the update feed"
        for attempt in range(1, PUSH_ATTEMPTS + 1):
            self.fetch_main()
            run("git", "reset", "--quiet", "--hard", "origin/main", cwd=self.tree)
            self.refuse_downgrade()
            self.write_feed(size, signature)
            run("git", "commit", "--quiet", "-m", message, "appcast.xml", cwd=self.tree)
            push = run("git", "push", "--quiet", "origin", "HEAD:main",
                       cwd=self.tree, check=False)
            if push.returncode == 0:
                return
            print(f"push refused (attempt {attempt} of {PUSH_ATTEMPTS}); trying again")
            time.sleep(1)
        raise Refused("could not push the feed to main; the installer is uploaded, "
                      "the feed is not. Run this again.")

    def sign_in(self):
        if not os.environ.get("GH_TOKEN"):
            token = run("gh", "auth", "token", "--user", OWNER).stdout.strip()
            os.environ["GH_TOKEN"] = token

    def publish(self):
        self.require_tag_here()
        self.open_main()
        if not self.dry_run:
            self.sign_in()
        installer, published = self.choose_installer()
        self.require_code_signature(installer)
        self.refuse_downgrade()
        size = installer.stat().st_size
        signature = self.sign(installer)
        if self.dry_run:
            self.write_feed(size, signature)
            print(run("git", "diff", "HEAD", "--", "appcast.xml", cwd=self.tree).stdout)
            print(f"==> Dry run: would upload {installer} to {self.tag}.")
            return
        if not published:
            self.upload(installer)
        self.push_feed(size, signature)
        print(f"==> Released {self.tag}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ref")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    tag = args.ref.removeprefix("refs/").removeprefix("tags/")
    if not re.fullmatch(r"v\d+\.\d+\.\d+", tag):
        print(f"Not a version tag ({args.ref}); nothing to release.")
        return 0
    os.chdir(Path(__file__).resolve().parent.parent)
    # Windows may hold a file of the worktree a moment longer than we do.
    forgiving = {"ignore_cleanup_errors": True} if sys.version_info >= (3, 10) else {}
    with tempfile.TemporaryDirectory(**forgiving) as folder:
        release = None
        try:
            release = Release(tag, args.dry_run, Path(folder))
            release.publish()
        except Refused as reason:
            print(f"error: {reason}", file=sys.stderr)
            return 1
        finally:
            if release and release.tree.exists():
                run("git", "worktree", "remove", "--force", str(release.tree), check=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
