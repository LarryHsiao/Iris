# Iris

<img src="docs/icon.svg" width="96" align="right" />

A lightweight, always-on-top HUD for macOS — live system vitals and synced song lyrics in a single draggable overlay, so you never have to tab away.

> Status: **work in progress.**

![Iris overlay with an audio spectrum strip, on-call chip, lyrics, ring gauges, disk dot discs, and weather tile](docs/screenshot.png)

## Features

- **Synced lyrics** — follows Spotify's current track and streams time-synced lyrics from [lrclib.net](https://lrclib.net), scrolling in real time.
- **Album artwork** — shows the current track's cover art alongside the lyric line.
- **Playback progress bar** — a thin bar at the bottom of the overlay tracks position within the current track.
- **System ring gauges** — CPU, GPU, and memory usage as compact ring indicators; network shows live up/down throughput; battery shows charge and charging state.
- **Disk dot gauge** — free space rendered as a phyllotactic disc of dots, filled center-outward; green when healthy, yellow under 20%, red under 5%. Multiple volumes can be monitored side by side (system by default; others opt-in via Settings).
- **Weather tile** — current condition icon plus temperature, fetched from Open-Meteo with IP-based geolocation (no permission, no API key).
- **Air-quality tile** — current European AQI from Open-Meteo, banded from green through amber to deep red and violet at the hazardous end; expanding the tile reveals PM2.5, PM10, and grass/tree/weed pollen.
- **Upcoming-meeting tile** — reads your Calendar for the next event and shows a countdown ring that shifts colour with urgency: slate-blue while the meeting is far off, yellow once inside the imminent window's double, red and pulsing once inside the imminent window itself, then green while the meeting is in session. The imminent window is the **Imminent banner at** slider under Settings → Calendar (1–30 min, default 5). Expanding the tile reveals a **Join** button when the event carries a Teams, Zoom, Google Meet, or Webex link. Opt-in; needs Calendar access.
- **Focus / Pomodoro tile** — click-to-start work and break phases with configurable durations; optional notification and sound on phase change.
- **Audio spectrum visualizer** — live FFT of the system audio output, rendered as bars that can sit above, below, or behind the lyric bar. Volume-scaled and fades out when playback is silent. First use prompts for Screen Recording access.
- **On-call banner** — a compact chip lights up when you're in a call on Teams, Zoom, Slack, Discord, Webex, FaceTime, Skype, LINE, or Google Meet. No private APIs.
- **Claude-thinking tile** — a rotating sparkle joins the tile row while any Claude Code session is mid-turn, with the elapsed seconds beneath it; vanishes when no session is live. Opt-in; needs the hook scripts shipped under `Iris/Scripts/claude-hooks/` (see below).
- **Typing-speed tile** — a ring shows words per minute over a rolling 5-second window while you type, and your personal best when you stop; the arc is your speed against that best, amber when you match or beat it. Iris reads only the system's key-press count, never which keys, and nothing leaves the Mac. Opt-in under Settings → Content → Typing.
- **Wi-Fi name & public IP** — opt-in row in the expanded network panel showing the current SSID and egress IP. SSID needs Location permission; the IP is fetched from `api.ipify.org`.
- **Auto-hide on fullscreen** — overlay quietly steps aside when a fullscreen app takes the screen, and returns when you leave fullscreen.
- **Launch at login** — toggle in Settings to start Iris with the system.
- **Thin mode** — collapses tile labels for a narrower bar when screen real estate is dear.
- **Draggable overlay** — float it anywhere on screen; position is saved and restored across launches.
- **Menu-bar control** — toggle visibility or open Settings via the `ʟ` status item.

## Planned

- Additional media sources (Apple Music, system-wide Now Playing)
- User-configurable layout and themes
- Per-display positioning

## Requirements

- macOS 26.1+
- Xcode 26.1+ (to build from source)
- Spotify desktop app (for lyrics)

## Install

Download `Iris.dmg` from the [latest release](https://github.com/LarryHsiao/Iris/releases/latest), mount it, and drag `Iris.app` into `Applications`.

**First launch:** because Iris is a menu-bar-only app (no Dock icon), the usual Gatekeeper confirmation dialog can end up hidden when you double-click. Instead, **right-click `Iris.app` → Open** the first time. After that, launch it normally.

If the app appears to launch but nothing shows up, the quarantine flag is still attached — clear it with:

```bash
xattr -rd com.apple.quarantine /Applications/Iris.app
```

## Build

Open `Iris.xcodeproj` in Xcode and run the `Iris` scheme.

From a terminal, `./dev.sh` builds the Debug configuration, stops any running Iris, and launches the fresh build.

## Claude indicator (optional)

Iris can show a rotating sparkle tile while any Claude Code session is mid-turn. The signal comes from two hook scripts that write a marker file to `~/.claude/iris-status/` on each turn boundary; Iris polls that directory and shows the tile while any marker is present.

**One-click install:** open Iris → Settings → Content → Claude, click the ⓘ next to **Show Claude-thinking tile**, then **Install hooks**. Iris copies the bundled scripts into `~/.claude/hooks/` and patches `~/.claude/settings.json`, preserving any existing hook entries. A timestamped backup of `settings.json` is written first. The toggle flips on automatically when the install succeeds.

**Manual install** (if you'd rather not have the app touch your config): place the two scripts shipped under `Iris/Scripts/claude-hooks/` (or pulled out of `Iris.app/Contents/Resources/`) at `~/.claude/hooks/iris-claude-on.sh` and `~/.claude/hooks/iris-claude-off.sh`, mark them executable, and add the following under `~/.claude/settings.json`'s `hooks` block:

```json
{
  "hooks": {
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "~/.claude/hooks/iris-claude-on.sh" }] }],
    "PreToolUse":       [{ "hooks": [{ "type": "command", "command": "~/.claude/hooks/iris-claude-on.sh" }] }],
    "PostToolUse":      [{ "hooks": [{ "type": "command", "command": "~/.claude/hooks/iris-claude-on.sh" }] }],
    "Stop":             [{ "hooks": [{ "type": "command", "command": "~/.claude/hooks/iris-claude-off.sh" }] }]
  }
}
```

Then toggle **Show Claude-thinking tile** on. The tile vanishes when no marker is present. Iris also sweeps any marker older than three minutes, so a missed `Stop` hook will not leave a tile stuck on.

## Windows (Flutter port, in progress)

The features above describe the macOS app, built from the Swift sources under `Iris/`. A Windows version is being written in Flutter under `lib/` and `windows/`.

**Requirements:** Windows 11, [Flutter 3.47.9](https://docs.flutter.dev/) (pinned in `.fvmrc`), Visual Studio 2022 with the C++ desktop workload, and Spotify for lyrics.

```powershell
fvm flutter run -d windows        # run
fvm flutter analyze               # static analysis
fvm flutter test                  # tests
fvm flutter build windows         # release build in build\windows\x64\runner\Release
```

Settings and the bar position are kept in `%APPDATA%\Iris\state.json`. Right-click the tray icon for settings or to quit; click it to show or hide the bar. On the focus tile, right-click resets and middle-click skips the phase.

How it differs from macOS:

- **Meetings** come from an `.ics` calendar link (Settings → Content → Calendar), not from a system calendar. Some rarer repeat rules show only the first occurrence.
- **Typing speed** needs a low-level keyboard hook. Windows hands the hook each key press; Iris only counts them and never records which keys. Some antivirus tools may flag it. The hook runs only while the tile is shown.
- **On-call** is read from Windows' record of which app is using the microphone. Calls in a browser show as "Browser call".
- **Spectrum** needs no permission, and does not scale with the volume level.
- **Claude hooks** are PowerShell scripts, installed from Settings into the Claude config root typed there. Iris watches `%USERPROFILE%\.claude\iris-status` for their markers.
- There is no release yet. A released build looks for updates at launch, and daily if the user agrees when WinSparkle asks; **Check for Updates…** asks on demand. None of this has been tried on Windows: in particular, whether Iris quits by itself for the installer (if it does not, setup asks for it to be closed).

**Releasing:** `scripts\build_windows.ps1` builds a signed installer (it needs Inno Setup 6, `signtool`, and the certificate in `WINDOWS_CODESIGN_PFX_BASE64` and `CERT_PASSWORD`); `python3 scripts/release_windows.py v<version>` uploads it to that GitHub release and enters it in `appcast.xml`, under the same rules as the macOS release below plus a check of the installer's code signature, and needs `openssl` on the PATH and the private half of the update key, from `WINDOWS_UPDATE_KEY_BASE64` or else the vault item `winsparkle-dsa-key` (the public half is `dsa_pub.pem`, built into the app through `windows/runner/Runner.rc`). Neither has been run on Windows. Tests, on macOS or Linux: `python3 scripts/release_windows_test.py` and, with PowerShell, `python3 scripts/build_windows_test.py`.

## macOS (Flutter port, in progress)

The same Flutter sources run on macOS, with the Mac code under `lib/macos/` and `macos/`. It is to replace the Swift app: it carries the same bundle id (`com.larryhsiao.Iris`), so installing it takes the Swift app's place. Its settings are its own; the Swift app's are not read.

**Requirements:** macOS 12 or later (13 for the audio spectrum), [Flutter 3.47.9](https://docs.flutter.dev/) (pinned in `.fvmrc`), Xcode, and Spotify for lyrics.

```bash
fvm flutter run -d macos          # run
fvm flutter analyze               # static analysis
fvm flutter test                  # tests
fvm flutter build macos           # release build in build/macos/Build/Products/Release
```

Settings and the bar position are kept in `~/Library/Application Support/Iris/state.json`. Right-click the menu-bar icon for settings or to quit; click it to show or hide the bar. On the focus tile, right-click resets and middle-click skips the phase.

macOS asks for access as each feature first needs it:

- **Control of Spotify** — the track, its cover and synced lyrics.
- **Screen Recording** — the audio spectrum, which reads the system's sound output. It starts on the launch after you allow it.
- **Location** — the Wi-Fi name.

How it differs from the Swift app:

- **Meetings** come from an `.ics` calendar link (Settings → Content → Calendar), not from the system Calendar. Some rarer repeat rules show only the first occurrence.
- **Claude hooks** are installed from Settings into the Claude config root typed there, as the same shell scripts.
- **Spectrum** stops if the system ends the capture (it may after a display change or sleep); switch it off and on to restart it.
- **Fullscreen** hiding follows a second or two behind.
- There is no release yet.

`scripts/publish_macos.sh` builds a signed, notarized `build/publish/flutter/Iris.dmg` and publishes nothing. On your own Mac it needs a Developer ID Application certificate in the keychain and the Vaultwarden item `apple-notarization`, read through `~/.claude/hooks/secret.sh`; on a build agent it takes the certificate and an App Store Connect API key from environment variables, listed at the top of the script. `bash scripts/publish_macos_test.sh` tests both paths without building or signing anything.

**Releasing:** after the build, `scripts/release_macos.sh v<version>` uploads the DMG to that GitHub release, signs it for Sparkle and enters it in `appcast.xml` on `main`; `--dry-run` shows the change and publishes nothing. It does nothing unless given a `vX.Y.Z` tag, so a build agent can run it on every build. It stops unless that tag is what is checked out and pushed, the DMG was built from it, is notarized and carries that version, and the feed holds nothing newer; it never replaces a DMG already on the release, so running it again finishes a release that stopped half way (the file already there is checked for ticket, version and key, not for the commit it came from). `main` must already hold `appcast.xml`. Tests: `bash scripts/release_macos_test.sh`.

**Updates:** a released Mac build looks for a newer one at launch and once a day, through [Sparkle](https://sparkle-project.org/) and `appcast.xml` on the `main` branch, and asks before installing; **Check for Updates…** in the menu-bar menu asks on demand. Debug builds do not check. `scripts/update_appcast.py` writes the feed (`python3 scripts/update_appcast_test.py` tests it). Building for macOS needs CocoaPods, because the updater plugin does not support Swift Package Manager.

## License

[MIT](LICENSE) © Larry Hsiao
