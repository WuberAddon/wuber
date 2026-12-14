#!/usr/bin/env python3
"""Build the Stowaways creature textures from the layered art sheets.

    python -I tools/make_stow_art.py <art folder> [--cell 128] [--manifest out.json] [--out DIR]

<art folder> holds (or has in sheets/) five sheets of 8 columns (s1 .. s8) x 4 rows of square cells:
stow-3d-body, -eyes-white, -eyes-pupil, -top (rows 1 calm, 2 delighted) and stow-3d (calm, blink, delighted,
cheeky). Only the PNGs are read. Writes stow.tga (8 x 8 cells: body calm, body delighted, white calm, white
delighted, pupil calm, pupil delighted, full blink, full cheeky) and stow_top.tga (calm, delighted), both
32-bit RLE TGA with rows stored bottom-up. Exit 0 ok, 1 a cell failed its checks (nothing written), 2 bad input.
Needs Pillow.
"""
import argparse
import json
import os
import site
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(os.path.join(HERE, "art"))
import tga_rle  # noqa: E402

try:
    from PIL import Image, ImageChops
except ImportError:  # python -I leaves the per-user packages out: add only that folder back
    site.addsitedir(site.getusersitepackages())
    from PIL import Image, ImageChops

ROOT = os.path.dirname(HERE)
NAMES = ["Fizzle", "Hitch", "Shortcut", "Backseat", "Roundabout", "Detour", "Layover", "Jetlag"]
TOP_COLUMN = 2       # Shortcut's glasses: the only creature with a top layer
SHEETS = {"body": "stow-3d-body.png", "white": "stow-3d-eyes-white.png", "pupil": "stow-3d-eyes-pupil.png",
          "top": "stow-3d-top.png", "full": "stow-3d.png"}
# output rows of stow.tga: (label, source sheet, source row)
ROWS = [("body calm", "body", 0), ("body delighted", "body", 1), ("white calm", "white", 0),
        ("white delighted", "white", 1), ("pupil calm", "pupil", 0), ("pupil delighted", "pupil", 1),
        ("full blink", "full", 1), ("full cheeky", "full", 3)]
FACES = [("calm", 0, 0), ("delighted", 1, 2)]     # (face, layer row, full-sheet row)
EDGE = 2             # source pixels at each side of a cell that must be clear
TOLERANCE = 8        # largest channel difference (of 255) between the stacked layers and the full face
PUPIL_ROOM = 4       # pupil travel, in pixels of a 256 px cell
SOLID = 128          # alpha from which a pixel counts as part of the eye
BUDGET = 1500000     # bytes, both textures together


def load(folder):
    if os.path.isdir(os.path.join(folder, "sheets")):
        folder = os.path.join(folder, "sheets")
    sheets = {}
    for key, name in SHEETS.items():
        path = os.path.join(folder, name)
        if not os.path.isfile(path):
            raise ValueError("missing sheet " + name)
        sheets[key] = Image.open(path, formats=("PNG",)).convert("RGBA")
    w, h = sheets["body"].size
    if w % 8 or h != w // 2:
        raise ValueError("sheets must be 8 x 4 square cells, got %d x %d" % (w, h))
    for key, im in sheets.items():
        if im.size != (w, h):
            raise ValueError("%s is %d x %d, the body sheet is %d x %d" % ((SHEETS[key],) + im.size + (w, h)))
    return sheets, w // 8


def cell(sheet, col, row, size):
    return sheet.crop((col * size, row * size, (col + 1) * size, (row + 1) * size))


def mask(img):
    return img.getchannel("A").point(lambda a: 255 if a >= SOLID else 0)


def edges_clear(img):
    s = img.size[0]
    a = img.getchannel("A")
    return not any(a.crop(box).getbbox() for box in
                   ((0, 0, s, EDGE), (0, s - EDGE, s, s), (0, 0, EDGE, s), (s - EDGE, 0, s, s)))


def layer_difference(layers, full):
    """Largest premultiplied channel difference between the stacked layers and the full face."""
    stack = layers[0]
    for layer in layers[1:]:
        stack = Image.alpha_composite(stack, layer)
    pairs = zip(stack.convert("RGBa").split(), full.convert("RGBa").split())
    return max(ImageChops.difference(a, b).getextrema()[1] for a, b in pairs)


def pupil_outside(pupil, white, size):
    """Pupil pixels that leave the white at any whole-pixel offset inside the travel circle."""
    radius = PUPIL_ROOM * size / 256.0
    reach = int(radius)
    p, w = mask(pupil), mask(white)
    pad = reach + 1
    canvas = (size + 2 * pad, size + 2 * pad)
    room = Image.new("L", canvas, 0)
    room.paste(w, (pad, pad))
    worst = 0
    for dx in range(-reach, reach + 1):
        for dy in range(-reach, reach + 1):
            if dx * dx + dy * dy > radius * radius:
                continue
            moved = Image.new("L", canvas, 0)
            moved.paste(p, (pad + dx, pad + dy))
            worst = max(worst, ImageChops.subtract(moved, room).histogram()[255])
    return worst


def check(sheets, size):
    """Return (failures, measurements). A failure is (creature number, text)."""
    failures, measures = [], []
    for col, name in enumerate(NAMES):
        def fail(text):
            failures.append((col + 1, "s%d %s: %s" % (col + 1, name, text)))

        used = [(label, key, row) for label, key, row in ROWS]
        used += [("full calm", "full", 0), ("full delighted", "full", 2)]
        if col == TOP_COLUMN:
            used += [("top calm", "top", 0), ("top delighted", "top", 1)]
        for label, key, row in used:
            img = cell(sheets[key], col, row, size)
            if not img.getchannel("A").getbbox():
                fail(label + " is empty")
            elif not edges_clear(img):
                fail("%s touches the outer %d px" % (label, EDGE))
        if col != TOP_COLUMN:
            for row in (0, 1):
                if cell(sheets["top"], col, row, size).getchannel("A").getbbox():
                    fail("has a top layer that would be dropped")
        entry = {"creature": "s%d" % (col + 1), "name": name}
        for face, layer_row, full_row in FACES:
            layers = [cell(sheets[k], col, layer_row, size) for k in ("body", "white", "pupil", "top")]
            diff = layer_difference(layers, cell(sheets["full"], col, full_row, size))
            if diff > TOLERANCE:
                fail("%s layers differ from the full face by %d (limit %d)" % (face, diff, TOLERANCE))
            out = pupil_outside(layers[2], layers[1], size)
            if out:
                fail("%s pupils leave the white: %d px at the travel limit" % (face, out))
            box = mask(layers[2]).getbbox()
            eyes = [round((box[0] + box[2]) / 2.0 * 256 / size, 1), round((box[1] + box[3]) / 2.0 * 256 / size, 1)] \
                if box else None
            entry[face] = {"difference": diff, "pupil_outside": out, "eye_midpoint_256": eyes}
        measures.append(entry)
    return failures, measures


def shrink(img, side):
    """Lanczos on premultiplied colour, so clear pixels do not darken the edge."""
    return img.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA")


def pow2(n):
    p = 1
    while p < n:
        p *= 2
    return p


def write_tga(img, path):
    w, h = img.size
    px = img.tobytes("raw", "BGRA")
    stride = w * 4
    bottom_up = b"".join(px[y * stride:(y + 1) * stride] for y in range(h - 1, -1, -1))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 10, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    with open(path, "wb") as f:
        f.write(header + tga_rle.rle_encode_scanlines(bottom_up, w, h))
    return os.path.getsize(path)


def build(sheets, size, side, out):
    atlas = Image.new("RGBA", (pow2(8 * side),) * 2, (0, 0, 0, 0))
    for r, (_, key, row) in enumerate(ROWS):
        for col in range(8):
            atlas.paste(shrink(cell(sheets[key], col, row, size), side), (col * side, r * side))
    top = Image.new("RGBA", (pow2(2 * side), pow2(side)), (0, 0, 0, 0))
    for row in (0, 1):
        top.paste(shrink(cell(sheets["top"], TOP_COLUMN, row, size), side), (row * side, 0))
    os.makedirs(out, exist_ok=True)
    return {name: {"width": img.size[0], "height": img.size[1], "bytes": write_tga(img, os.path.join(out, name))}
            for name, img in (("stow.tga", atlas), ("stow_top.tga", top))}


def main(argv=None):
    ap = argparse.ArgumentParser(description="Build the Stowaways creature textures.")
    ap.add_argument("folder", help="the art folder (the PNG sheets, or a folder with sheets/)")
    ap.add_argument("--cell", type=int, default=128, help="output cell size in pixels")
    ap.add_argument("--manifest", help="also write the cell map and measurements as JSON")
    ap.add_argument("--out", default=os.path.join(ROOT, "Wuber", "Media", "stow"), help="output folder")
    args = ap.parse_args(argv)
    if args.cell < 1:
        ap.error("--cell must be positive")
    try:
        sheets, size = load(args.folder)
    except (OSError, ValueError) as e:
        print("make_stow_art: %s" % e)
        return 2
    failures, measures = check(sheets, size)
    for _, text in failures:
        print("FAIL " + text)
    if failures:
        bad = sorted({n for n, _ in failures})
        print("make_stow_art: %d failing creature(s): %s; nothing written" % (len(bad), ", ".join("s%d" % n for n in bad)))
        return 1
    files = build(sheets, size, args.cell, args.out)
    total = sum(f["bytes"] for f in files.values())
    for name, info in files.items():
        print("%s %d x %d %d bytes" % (name, info["width"], info["height"], info["bytes"]))
    print("total %d bytes (%s the %d byte budget)" % (total, "within" if total < BUDGET else "OVER", BUDGET))
    print("layers against full faces: largest difference %d; pupil pixels outside the white: 0"
          % max(m[f]["difference"] for m in measures for f, _, _ in FACES))
    if args.manifest:
        with open(args.manifest, "w", encoding="utf-8", newline="\n") as f:
            json.dump({"cell": args.cell, "columns": NAMES, "rows": [label for label, _, _ in ROWS],
                       "top_columns": ["calm", "delighted"], "files": files, "creatures": measures}, f, indent=1)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
