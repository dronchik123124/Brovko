# Contributing

Thank you for looking here. Bug reports, ideas, translations and code are all welcome, in English or in Ukrainian.

## Bugs and ideas

[Open an issue](https://github.com/dronchik123124/LiveNotch/issues/new/choose). For a bug add your Mac model, the version of macOS, the version of Live Notch from its About page and what you did just before it. The About page has a button that copies the versions.

Please look through screenshots and recordings before you attach them. The island shows track titles, events and names of projects.

A security problem goes another way, see [SECURITY.md](SECURITY.md).

## Code

For anything larger than a small fix open an issue first, so that nobody writes a week of code in the wrong direction.

1. Open `LiveNotch.xcodeproj` with Xcode 27.3 or newer and press Run. No Apple account is needed.
2. Make the change. The logic lives in `LiveNotchCore` and has tests, the app around it is in `LiveNotch`.
3. Press Command-U. Warnings count as errors.
4. Send a pull request. GitHub builds it and runs the tests once more.

What helps a change to get in:

- One pull request is one change, and so is one commit. A commit message says what the commit does: "Add overshoot to the volume HUD".
- New logic comes with tests. A change that can be seen comes with a screenshot or a short recording.
- Comments are in English and only where the code does not explain itself.
- The island costs nothing when nothing happens: no timers that always run, no animations that nobody sees.
- Live Notch sends nothing anywhere. A change that goes online needs a good reason and a word about it in the README.
- No new dependencies without talking about it first.

`project.yml` describes the Xcode project. After a change there run `xcodegen generate` and commit both. New files need nothing: Xcode finds them by itself.

## Texts and translations

All the texts are in `LiveNotch/Resources/Localizable.xcstrings`. After you change a text in the code, build the app and run `scripts/strings.sh`: it brings the text into the catalog. The tests fail when a text has no Ukrainian translation. If you do not speak Ukrainian, say so in the pull request, and it will be translated for you.

Want Live Notch in your language? Open an issue, and we will find out what is missing for it.

## Characters

You can draw a character for Agent Sessions without any code. [Art/README.md](Art/README.md) explains how. Send only drawings that you made yourself or that have a license which allows it.

## License

By sending a change you agree that it is published under the [GNU GPL v3.0](LICENSE), like the rest of the project.
