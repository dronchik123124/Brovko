# Brovko

English | [Українська](README-ua.md)

A native macOS app that lives in the MacBook notch.

Brovko is at an early stage. The island around the notch already opens, closes and follows your fingers, but it does not show music, volume or anything else from your Mac yet. There is nothing to download, for now you can only build it yourself.

## What works now

- At rest you see nothing new. Point at the notch and it grows a little, click it and a card opens with the time, the date and a settings button.
- Swipe down with two fingers on the notch to open the card and up to close it. The shape follows your fingers.
- Every movement can be interrupted at any moment and goes on from where it is. The Motion page has presets, sliders and a live preview.
- A display without a notch gets a capsule. It comes out when the pointer touches the middle of the top edge. You can have a notch drawn there instead.
- Brovko can stay on the main display, the built-in one, the one with the pointer, or on all of them.
- It hides in fullscreen and in Mission Control. Both can be turned off.
- Right-click the notch or click the paw in the menu bar for settings, pause and quit. If the menu bar is full, macOS may hide the paw. On macOS 27 look behind the arrow, or just open Brovko again: that shows the settings and ends a pause.
- English and Ukrainian, with no restart needed.

Brovko does not ask for any permissions so far. Typing in another app is never interrupted: the card takes the keyboard only after you click inside it, and Esc gives it back.

### Known limits

Some new MacBook Pro models have an island around the camera drawn by macOS itself, and no app can draw over it. On those Brovko is meant to show its capsule below the camera. This has not been tried on such a Mac yet.

## Build from source

You need a Mac with Xcode. Brovko is meant for macOS 14 or newer, on Apple Silicon and Intel. So far it has only been tried on one Apple Silicon MacBook Pro with macOS 27 and Xcode 27.3.

1. Open `Brovko.xcodeproj`.
2. Choose the Brovko scheme and press Run.

The build is signed ad-hoc by default, so no Apple account is needed. To use your own certificate, copy `Config/Local.example.xcconfig` to `Local.xcconfig` in the project root and put the certificate name there. Git ignores that file.

`Brovko.xcodeproj` is generated from `project.yml`. If you change `project.yml`, run `xcodegen generate` ([XcodeGen](https://github.com/yonaskolb/XcodeGen)). If you change a text in the interface, run `scripts/strings.sh`, which brings it into the catalog for translation.

## Roadmap

- Volume, brightness and keyboard backlight indicators
- Now Playing
- Agent Sessions: shows the status of your Claude Code sessions
- Battery, devices, Focus and calendar

## Privacy

Brovko has no accounts, analytics or telemetry.

## License

[MIT](LICENSE)

Brovko is an independent project, not affiliated with or endorsed by Anthropic or Apple.
