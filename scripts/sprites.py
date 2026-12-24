#!/usr/bin/env python3
"""Draws a character from its parts: scripts/sprites.py [name] [--preview file.png] [--output folder]

Reads Art/<name> and writes Characters/<name>, which is what the app loads. See Art/README.md.
Needs nothing but Python.
"""

import argparse
import json
import struct
import sys
import zlib
from pathlib import Path

CELL = 24
ROOT = Path(__file__).resolve().parent.parent


def fail(message):
    sys.exit(f"sprites.py: {message}")


def read_palette(path):
    colors = {}
    for line in path.read_text().splitlines():
        if line.strip():
            letter, color = line.split()
            colors[letter] = tuple(bytes.fromhex(color)) + (255,)
    return colors


def read_blocks(path):
    """Splits a file into named blocks. Lines that start with # are notes."""
    blocks, lines = [], None
    for line in path.read_text().splitlines():
        if line.startswith("#") or not line.strip():
            continue
        if line.startswith("="):
            lines = []
            blocks.append((line[1:].split(), lines))
        elif lines is None:
            fail(f"{path.name} starts without a name")
        else:
            lines.append(line)
    return blocks


def draw(frame, parts, palette, size, pose):
    pixels = [[(0, 0, 0, 0)] * CELL for _ in range(CELL)]
    for layer in frame.split("|"):
        name, left, top = layer.split()
        if name not in parts:
            fail(f"{pose} wants a part that does not exist: {name}")
        for y, row in enumerate(parts[name], int(top)):
            for x, letter in enumerate(row, int(left)):
                if letter == "." or not (0 <= x < size and 0 <= y < size):
                    continue
                if letter not in palette:
                    fail(f"{name} uses a color that does not exist: {letter}")
                pixels[y][x] = palette[letter]
    return pixels


def read_pose(lines):
    settings, frames = {}, []
    for line in lines:
        word, _, rest = line.partition(" ")
        if word == "play":
            settings["frames"] = [int(number) for number in rest.split()]
        elif word == "times":
            settings["times"] = int(rest)
        elif word == "then":
            settings["then"] = rest.strip()
        else:
            frames.append(line)
    settings.setdefault("frames", list(range(len(frames))))
    return settings, frames


def write_png(path, rows):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0)
    data = b"".join(b"\0" + b"".join(bytes(pixel) for pixel in row) for row in rows)
    parts = [chunk(b"IHDR", header), chunk(b"sRGB", b"\0"), chunk(b"IDAT", zlib.compress(data, 9)), chunk(b"IEND", b"")]
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + b"".join(parts))


def enlarge(rows, scale):
    """The sheet on black, the way the island shows it."""
    black = (0, 0, 0, 255)
    return [
        [pixel if pixel[3] else black for pixel in row for _ in range(scale)]
        for row in rows for _ in range(scale)
    ]


def main():
    parser = argparse.ArgumentParser(description="Build a pixel character from its parts and poses.")
    parser.add_argument("name", nargs="?", default="brovko")
    parser.add_argument("--preview", type=Path, help="write a contact sheet on black")
    parser.add_argument("--output", type=Path, help="write the character outside the app's Characters folder")
    args = parser.parse_args()
    name, preview = args.name, args.preview
    art = ROOT / "Art" / name
    target = args.output or ROOT / "Characters" / name
    if not art.is_dir():
        fail(f"there is no {art}")

    palette = read_palette(art / "palette.txt")
    parts = {words[0]: lines for words, lines in read_blocks(art / "parts.txt")}
    rows, poses = [], {}
    for row, (words, lines) in enumerate(read_blocks(art / "poses.txt")):
        pose, rate = words[0], float(words[1])
        size = int(words[2]) if len(words) > 2 else CELL
        settings, frames = read_pose(lines)
        rows.append([draw(frame, parts, palette, size, pose) for frame in frames])
        poses[pose] = {"row": row, "rate": rate, **({"size": size} if size != CELL else {}), **settings}

    columns = max(len(row) for row in rows)
    empty = [[(0, 0, 0, 0)] * CELL for _ in range(CELL)]
    sheet = []
    for row in rows:
        cells = row + [empty] * (columns - len(row))
        sheet += [[pixel for cell in cells for pixel in cell[y]] for y in range(CELL)]

    target.mkdir(parents=True, exist_ok=True)
    write_png(target / "sheet.png", sheet)
    lines = ",\n".join(f"    {json.dumps(pose)}: {json.dumps(settings)}" for pose, settings in poses.items())
    (target / "character.json").write_text(
        f'{{\n  "name": {json.dumps(name.capitalize())},\n  "cell": {CELL},\n  "poses": {{\n{lines}\n  }}\n}}\n'
    )
    if preview:
        write_png(preview, enlarge(sheet, 6))


main()
