# Releasing Iris (Flutter)

One version tag builds and publishes both platforms. Any `v*` tag starts both
jobs and neither release step has `--dry-run`, so **pushing a tag that matches
`pubspec.yaml` publishes**.
Each platform has its own job; both add to one GitHub release and one update
feed, `appcast.xml` on `main`. The feed's address is fixed inside every shipped
app: move or rename it and installed apps find no more updates.

```
git tag vX.Y.Z pushed
  ├─ macOS job:   publish_macos.sh   → release_macos.sh <tag>
  └─ Windows job: build_windows.ps1  → release_windows.py <tag>
                        ↓
        GitHub release vX.Y.Z:  Iris.dmg · iris-setup-X.Y.Z.exe
                        ↓
        appcast.xml on main  →  Sparkle (macOS) / WinSparkle (Windows)
```

**State on 2026-12-09:** 1.10.0 is released, the first release made this way
(tag `v1.10.0` on `e0f6175`; TeamCity macOS build 4, Windows build 3). Both
packages are on the GitHub release and both entries are in the feed.

## Not yet checked

- [ ] Install the published DMG and try it.
- [ ] Install the published Windows installer and try it.
- [ ] Update from 1.10.0 to a later release, on both platforms. The macOS update
      has only run between local builds, from a local feed.
- [ ] The points under *Check on the first Windows run*, below.

There is no safe trial tag: the scripts act only on `v<version in pubspec.yaml>`,
and a run uploads the files and changes the feed every installed app trusts.
Deleting the tag undoes neither. To rehearse, first add `--dry-run` to both
release steps.

People on the Swift app (1.9.0 and earlier) have no updater: they download
1.10.0 or later by hand once. The Swift app's settings are not carried over.

## Making a release

1. Set `version:` in `pubspec.yaml` to `X.Y.Z+n`. `n` must be higher than every
   earlier release (the last Swift build was 15).
2. Move the `CHANGELOG.md` entries under `## [X.Y.Z]`, with the date.
3. Commit, and get it onto `main`.
4. Tag that commit `vX.Y.Z` and push the tag. Do not use `/publish-macos`: it
   builds the Swift app, and its tag would start these jobs.

A release job stops unless the tag matches `pubspec.yaml` and is what is checked
out, the artifact was built from that commit and is properly signed, and the feed
holds nothing newer. Nearly all of this is checked before anything is uploaded;
a push to `main` can still fail afterwards.

**If a job stops half way** (the file is uploaded, the feed is not), run it
again. A published file is never replaced; it is checked and entered in the feed,
except for the commit it was built from, which cannot be checked then.

**A published file that is wrong** is not fixed by re-running. Release a higher
version.

## Both jobs: how they see the tag

As Orthanc's do:

- VCS root: default branch `refs/heads/main`, branch specification
  `+:refs/tags/*`, with **Use tags in branch specification** on.
- VCS trigger: branch filter `+:v*`.
- Checkout mode: on the agent (the scripts need `.git`).

Use exactly `+:refs/tags/*`. With `+:refs/tags/v*` the branch arrives as
`1.10.0`, the scripts answer "Not a version tag", and the build is green having
released nothing.

## macOS job

```bash
fvm flutter analyze && fvm flutter test && scripts/publish_macos.sh
```

```bash
scripts/release_macos.sh "%teamcity.build.branch%"
```

All parameters are the password type, which TeamCity hides. The seven hold the
same values as Orthanc's macOS job.

| Parameter | Holds |
|---|---|
| `env.DEVELOPER_ID_CERT_BASE64` | Developer ID Application `.p12`, base64 |
| `env.DEVELOPER_ID_CERT_PASSWORD` | its password |
| `env.NOTARY_API_KEY_BASE64` | App Store Connect API key `.p8`, base64 |
| `env.NOTARY_API_KEY_ID` | that key's id |
| `env.NOTARY_API_ISSUER_ID` | issuer UUID (team keys only) |
| `env.KEYCHAIN_PASSWORD` | any value |
| `env.GH_TOKEN` | a token that can write releases |

The agent needs: Xcode, fvm, CocoaPods, gh, python3; git set up to commit and to
push to `main`; and the Sparkle private key in its login keychain (the key whose
public half Orthanc also ships). That keychain must be unlocked in the agent's
session and let `generate_keys` and `sign_update` read the key without a dialog.
Run one such build at a time per agent user.

## Windows job

`call` is needed: `fvm` is a batch file, and without it the script ends there.

```bat
call fvm flutter analyze || exit /b 1
call fvm flutter test || exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build_windows.ps1
```

```bat
python3 scripts\release_windows.py "%teamcity.build.branch%"
```

| Parameter | Holds |
|---|---|
| `env.WINDOWS_CODESIGN_PFX_BASE64` | code-signing `.pfx`, base64 (vault item `windows-codesign`) |
| `env.CERT_PASSWORD` | its password (same item) |
| `env.GH_TOKEN` | a token that can write releases and push to `main` |

Those three are the password type. These are plain, and let git push to `main`
with `GH_TOKEN`, as the agent machine holds no stored GitHub password:

| Parameter | Value |
|---|---|
| `env.GIT_CONFIG_COUNT` | `1` |
| `env.GIT_CONFIG_KEY_0` | `credential.https://github.com.helper` |
| `env.GIT_CONFIG_VALUE_0` | `!gh auth git-credential` |
| `env.GCM_INTERACTIVE` | `never` |
| `env.GIT_TERMINAL_PROMPT` | `0` |

A "Cannot prompt because user interactivity has been disabled" line from git is
expected: its credential manager declines before `gh` answers.

The certificate is self-signed, so the release step
does not ask whether Windows trusts it. It asks that the signature is intact and
made by the certificate whose thumbprint is `CODE_SIGNER` in
`scripts/release_windows.py`; a new certificate means a new value there. People
installing should expect Windows to warn of an unknown publisher.

The agent needs: fvm, Visual Studio's C++ desktop workload, Inno Setup 6.3 or
later, the Windows SDK's `signtool`, Python 3.9 or later answering to `python3`
(a python.org install may offer only `python`), `openssl` on the PATH, gh, and
git set up to commit and to push to `main`.

For the update key, in the agent account's home it needs
`.claude\hooks\secret.sh`, Git for Windows' bash with `curl` and `jq`, and a
running, unlocked `bw serve` (`localhost:8087`, or `BW_SERVE_URL`) holding
`winsparkle-dsa-key`. Without that, add the parameter
`env.WINDOWS_UPDATE_KEY_BASE64`: the private PEM file, base64.

**Check on the first Windows run:**

- The installed app starts on a PC without Visual Studio.
- Iris quits by itself when an update installs. If it does not, setup asks for
  it to be closed: the updater plugin sends that request from a thread Flutter
  does not expect.
- Paths with spaces or `&` do not trip the `.bat` tools.

## Doing it by hand, on a Mac

```bash
scripts/publish_macos.sh
scripts/release_macos.sh vX.Y.Z --dry-run   # then without --dry-run
```

This uses the keychain, the vault item `apple-notarization` and, for GitHub, a
`gh` sign-in for LarryHsiao.

## Keys

| Key | Public half | Private half |
|---|---|---|
| macOS updates (EdDSA) | `SUPublicEDKey` in `macos/Runner/Info.plist` | login keychain |
| Windows updates (DSA) | `dsa_pub.pem`, built in by `windows/runner/Runner.rc` | vault item `winsparkle-dsa-key` |

An installed app accepts updates only from the key built into it. Losing a
private half means those users must download by hand.

## Tests of the scripts

```bash
bash scripts/publish_macos_test.sh
bash scripts/release_macos_test.sh
python3 scripts/update_appcast_test.py
python3 scripts/release_windows_test.py
python3 scripts/build_windows_test.py      # needs PowerShell (pwsh)
```

They use stand-ins for Apple, GitHub and the Windows tools, and run on macOS.
On Windows, `release_windows_test.py` skips the tests that need shell stand-ins.
