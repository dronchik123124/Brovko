# Brovko

English | [Українська](README-ua.md)

A native macOS app that will live in the MacBook notch.

Brovko is at the very start. The project builds and runs, but it does not show anything yet, and there is nothing to download.

## Build from source

You need a Mac with Xcode. The project is tested with Xcode 27.3 and targets macOS 14 or newer, on Apple Silicon and Intel.

1. Open `Brovko.xcodeproj`.
2. Choose the Brovko scheme and press Run.

The build is signed ad-hoc by default, so no Apple account is needed. To use your own certificate, copy `Config/Local.example.xcconfig` to `Local.xcconfig` in the project root and put the certificate name there. Git ignores that file.

`Brovko.xcodeproj` is generated from `project.yml`. If you change `project.yml`, run `xcodegen generate` ([XcodeGen](https://github.com/yonaskolb/XcodeGen)).

## Roadmap

- The notch shape and its motion
- Volume, brightness and keyboard backlight indicators
- Now Playing
- Agent Sessions: shows the status of your Claude Code sessions
- Battery, devices, Focus and calendar

## Privacy

Brovko has no accounts, analytics or telemetry.

## License

[MIT](LICENSE)

Brovko is an independent project, not affiliated with or endorsed by Anthropic or Apple.
