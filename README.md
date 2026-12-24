<div align="center">

<img src="Art/icon.png" alt="Live Notch icon: a black notch with two eyes" width="128" height="128">

# Live Notch

**English** · [Українська](README-ua.md)

**The notch of your MacBook, finally doing something useful.**

Live Notch turns the black gap at the top of the screen into a small island. It shows the music that plays, the volume and the brightness, the battery, your next event and what your Claude Code sessions are busy with. When there is nothing to say, it stays out of the way.

[![Build](https://github.com/dronchik123124/LiveNotch/actions/workflows/build.yml/badge.svg)](https://github.com/dronchik123124/LiveNotch/actions/workflows/build.yml)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue)](LICENSE)
![Platform: macOS 14 or newer](https://img.shields.io/badge/macOS-14%20or%20newer-black)
![Apple Silicon and Intel](https://img.shields.io/badge/Apple%20Silicon%20%7C%20Intel-lightgrey)

<img src="Art/screenshots/en/demo.gif" alt="A track plays in the closed island, the card opens, the volume changes, and a session asks for permission" width="760">

[What it shows](#what-it-shows) · [Install](#install) · [Gestures](#gestures) · [Agent Sessions](#agent-sessions) · [Privacy](#privacy) · [Known limits](#known-limits) · [Build](#build-from-source)

</div>

> [!NOTE]
> The first download is being prepared and will appear on the [Releases](https://github.com/dronchik123124/LiveNotch/releases) page. Until then you can [build Live Notch yourself](#build-from-source) in a couple of minutes, without an Apple developer account.

## Why

The notch takes a piece of the menu bar and gives nothing back. Meanwhile the things you want to know for a second, such as which song this is, how loud it is or whether a long task is done, make you switch windows or cover half of the picture with a system indicator.

Live Notch puts them where your eyes already pass. It is a native app written in Swift, its movements behave like real springs, and it never takes the keyboard away while you type.

## What it shows

<table>
  <tr>
    <td width="50%" valign="top"><img src="Art/screenshots/en/music.png" alt="The open card with a track, a slider and buttons"><br><b>Music.</b> The cover and a small wave beside the camera, and the name of each new track for a moment. The card has a slider, the usual buttons, a list of sound outputs and one more button of your choice: favorite, copy a link, shuffle or repeat.</td>
    <td width="50%" valign="top"><img src="Art/screenshots/en/agents.png" alt="The card with three sessions of Claude Code"><br><b>Agent Sessions.</b> A pixel character shows what your Claude Code sessions are doing and calls you when one of them needs permission. <a href="#agent-sessions">More below</a>.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><img src="Art/screenshots/en/volume.png" alt="The volume bar beside the camera"><br><b>Volume, brightness, keyboard light.</b> Indicators in the notch, with your own style and colors. They can appear next to the ones from macOS or replace them.</td>
    <td width="50%" valign="top"><img src="Art/screenshots/en/battery.png" alt="A notice about a low battery"><br><b>Battery.</b> A short notice when power is connected or disconnected, when the battery is low or full, and when Low Power Mode is turned on or off.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><img src="Art/screenshots/en/airpods.png" alt="AirPods Pro with the charge of each earbud and the case"><br><b>Devices.</b> Headphones, speakers, keyboards, mice, trackpads and game controllers turn around in the notch when they connect, disconnect or run low.</td>
    <td width="50%" valign="top"><img src="Art/screenshots/en/agents-permission.png" alt="A session asks for permission"><br><b>Requests.</b> When Claude needs your permission, the island grows for a moment and says which session it is.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><img src="Art/screenshots/en/calendar.png" alt="The next event with a Join button"><br><b>Calendar.</b> The next event with a countdown, and a Join button when it has a link to a call.</td>
    <td width="50%" valign="top"><img src="Art/screenshots/en/duo.png" alt="Music on the left and the next event on the right"><br><b>Duo.</b> Music on the left, the next event on the right, in one card.</td>
  </tr>
</table>

And the details:

- **Movement you can catch.** The shape follows your fingers, and any movement can be interrupted halfway. The Motion page has presets, sliders and a live preview.
- **At home on every desktop.** The island stays in its place when you switch desktops. It hides in fullscreen and in Mission Control, and you can turn off both. If you keep it in fullscreen, it still makes way for a fullscreen video, and only alerts, news of your sessions and the volume come out for a moment. This can be turned off too.
- **Displays without a notch** get a capsule that comes out when the pointer touches the middle of the top edge. You can have a notch drawn there instead.
- **One display or all of them:** the main one, the built-in one, the one with the pointer, or every display.
- **Hidden from recordings.** The island can be left out of screenshots and screen sharing.
- **Settings that explain themselves.** The "i" beside a setting tells what it does and plays it on a small island.
- **English and Ukrainian,** switched without a restart.

## It introduces itself

<table>
  <tr>
    <td width="50%"><img src="Art/screenshots/en/introduction.png" alt="The first page of the introduction: a notch with two eyes says hi"></td>
    <td width="50%"><img src="Art/screenshots/en/gestures.png" alt="The page with the gestures: fingers on a trackpad and a list with check marks"></td>
  </tr>
</table>

At the first launch a short introduction shows what comes out of the notch and lets you try each gesture right there. You can open it again from the About page.

<p align="center"><img src="Art/screenshots/en/settings.png" alt="The settings with an explanation that plays a notice about the charger" width="620"></p>

## Install

You need macOS 14 or newer, on Apple Silicon or Intel.

1. Download the image from the [newest release](https://github.com/dronchik123124/LiveNotch/releases/latest) and open it.
2. Drag Live Notch to Applications.
3. Open it from there. macOS stops the first launch, and here is what to do.

**macOS 15 and newer.** Press Done in the warning, not Move to Trash. Open System Settings > Privacy & Security, scroll down to Security, press Open Anyway beside "Live Notch was blocked to protect your Mac" and confirm it with your password or Touch ID.

**macOS 14.** Control-click Live Notch in Applications, choose Open and press Open once more.

The warning appears because Apple checks apps only for developers with a paid account, and this project has none. The code is open, and an app that you [build yourself](#build-from-source) opens without the warning.

<details>
<summary><b>Check the file, or do it without System Settings</b></summary>

Every release shows the SHA-256 of its image. Compare it with the one of your file:

```sh
shasum -a 256 ~/Downloads/LiveNotch-1.0.0.dmg
```

The warning comes from a mark that the browser puts on a download, and everything copied from the image gets the same mark. After you have checked the SHA-256, you can take the mark off, but only before you open the image:

```sh
xattr -d com.apple.quarantine ~/Downloads/LiveNotch-1.0.0.dmg
```

</details>

**New versions.** Live Notch can ask GitHub once a day whether there is a newer version. This is off until you turn it on, in the introduction or on the About page. To update, quit Live Notch, drag the new one to Applications and choose Replace. The settings and the permissions stay, and macOS stops the first launch once more.

**To remove it,** press Disconnect on the Agent Sessions page if you have connected it, turn off Launch at login, quit Live Notch and move it to the Trash.

## Gestures

Swipes are made with two fingers on the trackpad, over the notch. Any of them can be turned off in the settings.

| Gesture | What it does |
|---|---|
| Point at the notch | It grows a little to show that it is there |
| Click, or swipe down | Opens the card |
| Swipe down on the open card, or click a dot | Next page of the card |
| Swipe up on the open card | Closes it |
| Swipe left or right while music plays | Next or previous track |
| Swipe up on the closed island | Hides this activity until something new happens in it |
| Swipe left without music | Hides everything, a swipe right brings it back |
| Swipe right over a fullscreen video | Brings the island back, a swipe left hides it again |
| Right-click | Settings, pause and quit |

The small notch with eyes in the menu bar opens the same menu. If the menu bar is full, macOS may hide it. On macOS 27 look behind the arrow, or just open Live Notch again: that shows the settings and ends a pause.

## Agent Sessions

Live Notch shows the status of Claude Code sessions, both in the terminal and in the desktop app. The character turns pages while Claude reads, writes with a pencil while it edits and types on a keyboard while a command runs. Up to three small characters stand for subagents.

- When a session needs permission, the island pulses and shows the name of the project.
- The card lists your sessions with the time each has been working and the step of its plan. Click one to bring its app to the front.
- A finished session leaves the island after ten seconds and stays in the card for a while. If you were away, it waits until you are back. Both times can be changed.
- **Preview in the island** plays every state with sample sessions, even before you connect anything.

**To turn it on,** open the Agent Sessions page in the settings and press Connect. You see exactly what will be added to `~/.claude/settings.json` before anything changes, and a copy of the old file is kept in `~/Library/Application Support/LiveNotch/Backups`. Your own hooks stay as they are. If Live Notch cannot read the file, it leaves it alone.

**How it works.** The hooks start a tiny helper, `livenotch-hook`, which passes the event to Live Notch and quits. It never answers Claude Code and gives itself half a second at most. When Live Notch is not running, nothing happens.

**Before you delete Live Notch,** press Disconnect. It takes the hooks and the helper away again.

You can [draw your own character](Art/README.md): it needs a picture and a short description, no code. A preview of Codex is in the list too, but its sessions are not connected yet.

## Permissions

Live Notch works without any permissions. macOS asks for one only when you turn on or press something that needs it:

| Permission | What needs it |
|---|---|
| **Control of the volume and brightness keys** | Replacing the indicators from macOS. The settings say where to turn it on in your version of macOS. |
| **Automation** | The favorite button in Music and a link from a browser, where Live Notch looks for the tab by its title. Also the buttons when it talks to Music and Spotify directly. |
| **Calendars** | The next event. Live Notch only reads the calendars of this Mac and never changes them. |
| **System audio recording** | The live wave, which follows the real sound of the player. It is off by default and works from macOS 14.4. While it listens, macOS shows a purple dot. The sound is not saved and goes nowhere. |

## Privacy

No accounts, no analytics, no telemetry. Live Notch goes online in two cases only: to ask GitHub for the number of the newest version, if you turn that on or press Check, and to download a cover from Spotify's servers when it talks to Spotify directly. GitHub gets nothing about you or your Mac, except what every website sees.

For Agent Sessions the helper passes on the kind of event, the name of the project folder, the name of the tool, the step of the plan, the app the session runs in and a few technical marks, such as the number of the process. Claude Code also hands it your prompts, commands and file contents. The helper drops them at once: they are not sent to Live Notch, not saved and not logged. The names stay in memory and are gone when Live Notch quits.

## Known limits

- **MacBook Pro with an island from Apple.** Some new models have an island around the camera drawn by macOS itself, and no app can draw over it. There Live Notch is meant to show its capsule below the camera. This has not been tried on such a Mac yet.
- **Music.** macOS has no official way to learn what other apps play, so an update may break it. Live Notch then goes on with Music and Spotify only, and the Now Playing page says so. It has been tried with Spotify and with YouTube in Safari and Chrome, but not yet with the Music app from Apple.
- **Focus.** The settings have a page for Focus, but macOS does not tell a self-signed app when a Focus turns on. Until there is a build with an Apple certificate, expect nothing from it.
- **Devices and battery.** macOS has its own warnings for a low battery and for AirPods, and no app can turn them off, so you may see both. Device notices have been tried mostly with made-up devices. On older Macs, where the speaker and the jack are one sound device, wired headphones are not noticed.
- **Mute key.** While an app records sound, the mute key stays with macOS, because it may mute the microphone.
- **Agent Sessions.** A session appears with its next event, so after Live Notch starts it may take a moment. A click brings the app to the front, but not the exact tab. A search through files often looks like a command, because that is how Claude Code reports it. You cannot answer a permission request from the island.

## Build from source

You need a Mac with Xcode. Live Notch is meant for macOS 14 or newer, on Apple Silicon and Intel. So far it has been tried on one Apple Silicon MacBook Pro with macOS 27 and Xcode 27.3.

1. Clone the repository:

   ```sh
   git clone https://github.com/dronchik123124/LiveNotch.git
   ```

2. Open `LiveNotch.xcodeproj`.
3. Choose the LiveNotch scheme and press Run.

The build is signed ad-hoc by default, so no Apple account is needed. macOS may then ask for the permissions again after a new build. To avoid that, copy `Config/Local.example.xcconfig` to `Local.xcconfig` in the project root and put the name of your own certificate there. Git ignores that file.

<details>
<summary><b>For developers</b></summary>

| Folder | What is inside |
|---|---|
| `LiveNotch` | The app: windows, views, settings and everything that listens to macOS |
| `LiveNotchCore` | The logic without any interface: states, priorities, geometry, springs. All the tests are here |
| `LiveNotchHook` | The helper of Agent Sessions |
| `Art`, `Characters`, `Devices` | Drawings of the characters and devices, and what is made from them |
| `scripts` | Tools that make the pictures, collect the texts for translation and build the image of a release |

- `LiveNotch.xcodeproj` is generated from `project.yml`. After a change there run `xcodegen generate` ([XcodeGen](https://github.com/yonaskolb/XcodeGen)).
- After a change of a text in the interface build the app and run `scripts/strings.sh`. It brings the text into the catalog for translation.
- `python3 scripts/sprites.py claude` draws a character from the text files in `Art`, and `scripts/devices.swift` draws the devices. See [Art/README.md](Art/README.md).
- `scripts/release.sh` builds the image of a release from the last commit and puts it into `dist` together with its SHA-256.
- Run the tests with Command-U. Warnings count as errors.

</details>

## Roadmap

- Focus notices that work in every build
- The player on the lock screen
- Codex in Agent Sessions

## Contributing

Found a bug or have an idea? [Open an issue](https://github.com/dronchik123124/LiveNotch/issues/new/choose). For a bug, please add the details that the About page copies for you and what you did just before it.

[CONTRIBUTING.md](CONTRIBUTING.md) tells how to send code, a translation or a character. Security problems go through [SECURITY.md](SECURITY.md), and [CHANGELOG.md](CHANGELOG.md) tells what is new.

## License

Copyright (C) 2026 dronchik. Live Notch is free software under the [GNU General Public License v3.0](LICENSE). You can use, study, change and share it. If you share a changed version, its source code has to be open under the same license.

Software and pictures by other people are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Live Notch is an independent project, not affiliated with or endorsed by Anthropic or Apple.
