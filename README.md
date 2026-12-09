# Iris

<img src="docs/icon.svg" width="96" align="right" />

A lightweight, always-on-top HUD for macOS and Windows — live system vitals and synced song lyrics in a single draggable overlay, so you never have to tab away.

> Status: **work in progress.** This page describes **1.10.0**, the Flutter version and the first to run on both macOS and Windows. Get it from the [latest release](https://github.com/LarryHsiao/Iris/releases/latest).

*The screenshot is from the earlier Swift app; the Flutter bar looks much the same.*

![Iris overlay with an audio spectrum strip, on-call chip, lyrics, ring gauges, disk dot discs, and weather tile](docs/screenshot.png)

## Features

Air quality, focus, meetings, Claude, typing and the spectrum are off at first; switch them on in Settings (Tiles and Content) and press **Apply**.

- **Synced lyrics** — follows Spotify's current track and shows time-synced lyrics from [lrclib.net](https://lrclib.net). Some songs have none and show the title only.
- **Album artwork and progress** — the track's cover beside the lyric line (click it to play or pause) and a thin progress bar along the bottom.
- **System gauges** — CPU, GPU and memory rings, network up and down, and battery charge.
- **Disk dot gauge** — free space as a disc of dots; the colour warns as it runs low. Further volumes can be switched on in Settings.
- **Weather tile** — condition and temperature from Open-Meteo, located by IP (no permission, no key). Expanding it also shows air quality and pollen.
- **Air-quality tile** — the current European AQI, coloured by band.
- **Upcoming meetings** — the next event within four hours from an `.ics` calendar link (Settings → Content → Calendar); all-day events are skipped. While a track is shown, a tile counts down in a ring that changes colour as it nears; with nothing playing the event is written out instead. As a meeting becomes imminent, a chip above the bar offers **Join** when the event carries a meeting link. Some rarer repeat rules show only the first occurrence.
- **Focus / Pomodoro tile** — click to start or pause; right-click resets, middle-click (a mouse's, not a trackpad's) skips the phase. A notification marks the end of a phase, with an optional extra sound; on Windows, notifications have not been seen to work.
- **Audio spectrum** — bars driven by the system's sound output, above, below or behind the bar, fading out in silence.
- **On-call chip** — lights up while you are in a call in apps such as Teams, Zoom, Slack, Discord or LINE; click it to bring that app forward.
- **Claude-thinking tile** — shown while any Claude Code session is mid-turn (see below).
- **Typing-speed tile** — words per minute, and your personal best. Iris counts key presses and never records which keys.
- **Wi-Fi name and public IP** — an opt-in line in the expanded network panel; the IP comes from `api.ipify.org`.
- **Expandable tiles** — while a track is shown, click CPU, GPU, memory or network for a recent-history graph, or disk, weather or meetings for detail; it folds away after a few seconds. With nothing playing, the left side shows the next event, the weather or the clock, and tiles do not expand.
- **Auto-hide on fullscreen**, **launch at login** (macOS 13 or later), **thin mode**, and a bar you can drag anywhere, its position remembered.
- **Menu-bar (tray) icon** — click to show or hide the bar; right-click for Settings or to quit.
- **Updates** — a released build looks for a newer one, asks before installing, and offers **Check for Updates…** in the menu.

## Planned

- Additional media sources (Apple Music, system-wide Now Playing)
- User-configurable layout and themes
- Per-display positioning

## Requirements

- **macOS** 12 or later (13 for the audio spectrum and launch at login; 12 has not been tried), or **Windows** 11
- Spotify desktop app, for the track and lyrics

## Install

**macOS:** download `Iris.dmg` from the [latest release](https://github.com/LarryHsiao/Iris/releases/latest), open it and drag `Iris.app` into `Applications`. Iris has no Dock icon; look for it in the menu bar.

**Windows:** download `iris-setup-<version>.exe` from the [latest release](https://github.com/LarryHsiao/Iris/releases/latest) and run it. It is signed with a self-signed certificate, so expect Windows to warn of an unknown publisher.

**Coming from 1.9.0 or earlier:** this version takes the old app's place. Download it by hand once, as the old app cannot update itself. Settings are not carried over.

Neither published package, nor the in-app update, has been tried yet.

## Platform notes

**macOS** asks for access as each feature first needs it:

- **Control of Spotify** — the track, cover and lyrics.
- **Screen Recording** — the audio spectrum. It starts on the launch after you allow it, and if the system ends the capture (after sleep or a display change) switching it off and on restarts it.
- **Notifications** — the end of a focus or break phase; asked when you first start one.
- **Location** — the Wi-Fi name. With Location Services off the name shows as a dash.

Hiding for a fullscreen app follows a second or two behind.

**Windows:**

- **Typing speed** needs a low-level keyboard hook. Windows hands it each key press; Iris only counts them. Some antivirus tools may flag it. The hook runs whenever the tile is switched on, including while the bar is hidden.
- **Wi-Fi name** may need Location access.
- **On-call** is read from Windows' record of which app uses the microphone; calls in a browser show as "Browser call".
- **Spectrum** needs no permission.

Settings and the bar position are kept in `~/Library/Application Support/Iris/state.json` (macOS) or `%APPDATA%\Iris\state.json` (Windows).

## Build from source

Flutter 3.47.9, pinned in `.fvmrc`, used through [fvm](https://fvm.app/). macOS also needs Xcode and CocoaPods (the updater plugin does not support Swift Package Manager); Windows needs Visual Studio 2022 with the C++ desktop workload.

```bash
fvm flutter run -d macos          # or -d windows
fvm flutter analyze
fvm flutter test
fvm flutter build macos           # or windows
```

Building the signed DMG and installer, and publishing them, are described in [Releasing](docs/releasing.md).

## Claude indicator (optional)

Iris can show a tile while any Claude Code session is mid-turn. Two hook scripts write a marker file to `~/.claude/iris-status/` (there, whatever the config root) at each turn boundary, and Iris shows the tile while a marker is present. A marker older than three minutes is removed, so a missed `Stop` hook does not leave the tile on.

**Install from Iris:** Settings → Content → Claude, check the **Claude config root** (`~/.claude` by default), then **Install hooks**. The scripts go into `<root>/hooks/` and are registered in `<root>/settings.json`; existing hooks are kept and a backup of `settings.json` is written first. Then switch on **Show Claude-thinking tile** and press **Apply**. On macOS the scripts use `/usr/bin/python3`, which comes with Apple's Command Line Tools.

**By hand, on macOS:** copy `assets/claude-hooks/iris-claude-on.sh` and `iris-claude-off.sh` to `~/.claude/hooks/`, make them executable, and add this to `~/.claude/settings.json`:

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

On Windows the scripts are the `.ps1` files beside them; installing from Iris is the simpler way there.

## The earlier Swift app

The sources under `Iris/` are the 1.9.0 macOS app that the Flutter version replaces. It still builds from `Iris.xcodeproj` (or `./dev.sh`) on macOS 26.1 with Xcode 26.1, and gets no new releases.

## License

[MIT](LICENSE) © Larry Hsiao
