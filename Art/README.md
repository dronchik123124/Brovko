# Characters

Agent Sessions loads each character from a picture and a description. You can add another without writing code.

## Add your own

1. Make a folder with two files in it: `character.json` and `sheet.png`.
2. Put the folder into `~/Library/Application Support/Brovko/Characters/`.
3. Start Brovko again and choose the character under Agent Sessions > Look.

A folder named `claude` replaces the bundled character. The `brovko` folder stays available to saved settings but is hidden in the picker. A character with a mistake in it is left out, and the
log says which one.

## The picture

`sheet.png` is a grid of square cells with a transparent background. Every pose has a row of its own, and its frames go
from left to right. Our cells are 24 by 24 pixels, one pixel of the drawing is one pixel of the file. Draw on black,
because that is what the island looks like.

## The description

```json
{
  "name": "Brovko",
  "cell": 24,
  "poses": {
    "sit": {"row": 1, "rate": 3, "frames": [0, 0, 0, 1]},
    "ask": {"row": 8, "rate": 8, "frames": [0, 1, 2, 3], "times": 5, "then": "wait"},
    "puppy": {"row": 17, "rate": 4, "size": 12, "frames": [0, 1]}
  }
}
```

- `cell` is the side of a cell in pixels, from 8 to 256.
- `row` is the row of the pose, counted from 0.
- `frames` are the cells to show, in this order. A frame can come more than once.
- `rate` is how many frames a second, from 0.1 to 60.
- `times` and `then`: after so many repeats another pose takes over. Without them the pose goes on.
- `size` is for a drawing smaller than the cell. It is counted from the left top corner.

## The poses

Only `sit` is required. When a pose is missing, the one in the last column is shown.

| Pose | When | Instead |
| --- | --- | --- |
| `enter` | a session has started | `sit` |
| `sit` | nothing special | |
| `think` | thinking | `sit` |
| `sniff` | reads or looks for something | `work` |
| `dig` | changes files | `work` |
| `run` | runs a command | `work` |
| `look` | looks on the web | `work` |
| `work` | any other tool | `think` |
| `ask` | needs a permission | `sit` |
| `wait` | has asked and waits, reached through `then` | `ask` |
| `done` | has finished | `ball` |
| `ball` | waits for the next prompt | `sit` |
| `fail` | stopped by an error | `sleep` |
| `halt` | stopped by you | `sit` |
| `sleep` | nothing has happened for a while | `sit` |
| `leave` | the session is over | `done` |
| `puppy` | one for each subagent | not shown |

`then` may name any row of the description, also one that is not in this table. Our dog goes to `gone`, an empty cell.

## Edit the built-in characters

Each character has three text files in `Art/brovko` or `Art/claude`.

- `palette.txt` gives every color a letter.
- `parts.txt` has the head, the body, the paws and the rest, one letter for a pixel and a dot for nothing.
- `poses.txt` puts the parts together into frames.

Run `python3 scripts/sprites.py claude` or `python3 scripts/sprites.py brovko` to rebuild the corresponding folder under `Characters`. To see all the poses at once,
add `--preview file.png`.

## Codex artwork

Only the still image in `CodexPreview.imageset` appears in Settings. The animated character lives outside the app in
`Art/codex/ready`. Its two files use the same format as Claude, including the mini character in the `puppy` row.
The first frame of `sit` is the terminal face used in Settings.

Rebuild the separate artwork with `python3 scripts/sprites.py codex --output Art/codex/ready`.
Add `--preview /tmp/codex-poses.png` to see every frame. The folder name in `Characters` becomes the character ID,
so keep this pack outside that folder until Codex support is enabled.

# Devices

The headphones, keyboards and other devices in the notices are pictures too. Each device is a strip of small views, from
its back to its front. Brovko shows them one after another, and that looks like a turn. Nothing is
calculated in 3D while the app runs, so a device looks the same on every Mac.

`Devices` has a strip for every kind of device and `views.json`, which says how large one view is and from which side it
was taken. `scripts/devices.swift` draws them:

```sh
scripts/devices.swift                            # everything
scripts/devices.swift mouse                      # only the mouse
scripts/devices.swift mouse --preview mouse.png  # large and from four sides, changes nothing in Devices
```

It needs Xcode or its command line tools, and a graphics card with ray tracing: any Apple silicon, or a recent AMD.

## Our own

The file `Art/devices/<name>.metal` builds a device from simple shapes, and the first lines say how it stands. The
name is the one from `Device.Kind` in the code. The shapes, the paints, the lamps and the camera are in
`Art/devices/studio`, the same for all devices. If a device does not fit into its view, the script says so.

## Made by other people

AirPods, AirPods Pro and AirPods Max are models that their authors have published under CC BY 4.0. Only the pictures are
in this repository, not the models, and without the models the script leaves these pictures alone. To draw them again,
open the `source` from `Art/devices/<name>.json`, download the model as GLB and save it as `Art/devices/<name>.glb`. Git
leaves these files out.

The `.json` says whose the model is and how to show it:

- `author`, `license` and `source` have to be in `THIRD_PARTY_NOTICES.md` as well, a test checks that.
- `pitch` and `yaw` turn the device, in radians. `zoom` and `shift` fit it into the view.
- `paints` has a paint from `studio/paints.metal` for every material of the file, in the same order.
- `parts` are the pieces to show, by the names from the file, with a place and a turn in degrees for each. The rest of
  the file is left out. Without `parts` the whole file is shown.

Take only models that were made by the person who publishes them and have a license like CC0 or CC BY. The files that
Apple offers for AR are not free to use, also when somebody else has uploaded them.
