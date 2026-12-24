# Security

## Which versions get fixes

The newest release. To hear about new ones, turn on Check automatically on the About page of the settings.

## How to report a problem

Please do not write the details in a public issue.

1. Open the [Security tab](https://github.com/dronchik123124/LiveNotch/security) and press "Report a vulnerability". Only the maintainer sees such a report.
2. If the button is not there, open an issue that says only that you have found a security problem. You will be told where to send the rest.

Tell which version it is, what somebody could do with the problem and how to repeat it. This is a project of one person, so an answer can take a few days.

## What is good to know

- Live Notch may hold the permission to control the Mac, for the volume and brightness keys. The hardened runtime keeps other programs from putting code into it.
- The releases are signed with a certificate of the project's own, because there is no paid Apple developer account, and Apple has not checked them. Every release has a SHA-256, and you can [build the app yourself](README.md#build-from-source).
- The helper of Agent Sessions gets prompts, commands and file contents from Claude Code. It drops them at once and passes on only what the island shows. A way to make it pass on more is a security problem.
- Live Notch changes `~/.claude/settings.json` only after you agree, and only its own hooks.
