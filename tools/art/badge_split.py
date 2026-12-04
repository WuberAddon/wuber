#!/usr/bin/env python3
"""Wuber: the six badges from one green-screen picture or clip.

    python tools/art/badge_split.py stills <in.png> <out folder> [--size 64] [--margin 0.08]
    python tools/art/badge_split.py sheet <bolt.tga> <star.tga> <flame.tga> <moon.tga> <crystal.tga> <skull.tga> --out badges.tga

stills: keys the picture on #00FF00 (tools/art/greenkey.py), finds the six badges left to right (runs of columns
that hold anything opaque, specks under MIN_AREA of the picture ignored), squares each box with a margin (padded with
green where the square leaves the picture), keys it, resizes to --size and writes badge_<id>.tga. Prints the six
boxes (x, y, w, h in source pixels), so the same box can go to flipbook.py --crop for that badge's clip frames.

sheet: takes six flipbook sheets of 10 frames each (flipbook.py --frames 10 --cell 64 --green-key, one per badge, in
the order of BADGE_IDS) and places their runs at frames 0, 10, 20, 30, 40, 50 (row-major, 8 columns of 64) of a
512 x 512 sheet: the BADGE_FIRST table in Wuber/FX/Effects.lua. Frames 60 to 63 stay clear.
Needs Python 3, Pillow, numpy. Tool only: it writes nothing into Wuber/.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import greenkey  # noqa: E402

# Order of the badges left to right in the picture, and their first frame in badges.tga (Effects.lua BADGE_FIRST)
BADGE_IDS = ("bolt", "star", "flame", "moon", "crystal", "skull")
BADGE_FIRST = {"bolt": 0, "star": 10, "flame": 20, "moon": 30, "crystal": 40, "skull": 50}
RUN = 10          # frames per badge run (Effects.lua BOOKS badge_<id>.count)
SHEET = 512       # badges.tga is 512 x 512
CELL = 64
COLS = 8
MIN_AREA = 0.001  # a blob smaller than this part of the picture is a speck, not a badge


class BadgeError(Exception):
    pass


def find_boxes(rgb, count=len(BADGE_IDS)):
    """Boxes (x, y, w, h) of the non-green blobs, left to right. rgb: array (h, w, 3)."""
    solid = greenkey.key_alpha(np.asarray(rgb, dtype=np.float64)) >= 128.0
    h, w = solid.shape
    cols = solid.any(axis=0)
    runs = []
    x = 0
    while x < w:
        if cols[x]:
            x0 = x
            while x < w and cols[x]:
                x += 1
            runs.append((x0, x))
        else:
            x += 1
    boxes = []
    for x0, x1 in runs:
        part = solid[:, x0:x1]
        if part.sum() < MIN_AREA * w * h:
            continue
        rows = np.nonzero(part.any(axis=1))[0]
        boxes.append((x0, int(rows[0]), x1 - x0, int(rows[-1]) + 1 - int(rows[0])))
    if len(boxes) != count:
        raise BadgeError("found %d badges, want %d (boxes %s): the badges must stand apart left to right on clean green"
                         % (len(boxes), count, boxes))
    return boxes


def square_box(box, margin):
    """The square round a box, centred on it, each side the longer side plus margin x that side on both ends."""
    x, y, w, h = box
    side = int(round(max(w, h) * (1.0 + 2.0 * margin)))
    cx, cy = x + w / 2.0, y + h / 2.0
    return int(round(cx - side / 2.0)), int(round(cy - side / 2.0)), side, side


def cut_square(img, sq):
    """Cut a square out of a picture; where it leaves the picture, green fills in."""
    x, y, s, _ = sq
    canvas = Image.new("RGB", (s, s), greenkey.GREEN)
    canvas.paste(img.convert("RGB"), (-x, -y))
    return canvas


def stills(src, outdir, size=64, margin=0.08):
    img = Image.open(src).convert("RGB")
    boxes = find_boxes(np.asarray(img))
    os.makedirs(outdir, exist_ok=True)
    out = []
    for bid, box in zip(BADGE_IDS, boxes):
        sq = square_box(box, margin)
        piece = cut_square(img, sq).resize((size, size), Image.LANCZOS)
        path = os.path.join(outdir, "badge_%s.tga" % bid)
        greenkey.write_tga(Image.fromarray(greenkey.key_rgba(np.asarray(piece)), "RGBA"), path)
        out.append({"id": bid, "box": box, "square": sq, "file": path})
    return out


def read_run(path, cell=CELL, frames=RUN):
    """The first frames of a flipbook sheet, as a list of RGBA arrays (cell, cell, 4)."""
    px = greenkey.read_tga(path)
    h, w = px.shape[:2]
    if w % cell or h % cell:
        raise BadgeError("%s is %d x %d, not a grid of %d px cells" % (path, w, h, cell))
    cols = w // cell
    if cols * (h // cell) < frames:
        raise BadgeError("%s holds %d cells, want %d frames" % (path, cols * (h // cell), frames))
    out = []
    for i in range(frames):
        r, c = divmod(i, cols)
        out.append(px[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell])
    return out


def build_sheet(run_paths, out_path, cell=CELL, frames=RUN):
    if len(run_paths) != len(BADGE_IDS):
        raise BadgeError("want %d runs (%s), got %d" % (len(BADGE_IDS), ", ".join(BADGE_IDS), len(run_paths)))
    sheet = np.zeros((SHEET, SHEET, 4), dtype=np.uint8)
    cols = SHEET // cell
    placed = []
    for bid, path in zip(BADGE_IDS, run_paths):
        first = BADGE_FIRST[bid]
        for i, f in enumerate(read_run(path, cell, frames)):
            r, c = divmod(first + i, cols)
            sheet[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = f
        placed.append({"id": bid, "first": first, "file": path})
    greenkey.write_tga(Image.fromarray(sheet, "RGBA"), out_path)
    return placed


def main(argv=None):
    ap = argparse.ArgumentParser(description="The six badges: stills from one green picture, or the 512 x 512 run sheet.")
    sub = ap.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("stills", help="six 64 px stills from one green-screen picture")
    a.add_argument("src")
    a.add_argument("outdir")
    a.add_argument("--size", type=int, default=64)
    a.add_argument("--margin", type=float, default=0.08, help="space round each badge, as a part of its longer side")
    b = sub.add_parser("sheet", help="six 10-frame runs into badges.tga")
    b.add_argument("runs", nargs="+", help="six flipbook sheets in the order " + " ".join(BADGE_IDS))
    b.add_argument("--out", required=True)
    b.add_argument("--cell", type=int, default=CELL)
    args = ap.parse_args(argv)
    try:
        if args.cmd == "stills":
            if args.size < 1 or args.size & (args.size - 1):
                raise BadgeError("--size must be a power of two")
            for s in stills(args.src, args.outdir, args.size, args.margin):
                print("%-8s box x %d y %d w %d h %d  -> %s  (flipbook.py --crop %d:%d:%d:%d)"
                      % ((s["id"],) + tuple(s["box"]) + (s["file"],) + tuple(max(0, v) for v in s["square"])))
        else:
            for p in build_sheet(args.runs, args.out, args.cell):
                print("%-8s frames %d-%d  <- %s" % (p["id"], p["first"], p["first"] + RUN - 1, p["file"]))
            print("sheet %s: %d x %d, file %d bytes" % (args.out, SHEET, SHEET, os.path.getsize(args.out)))
    except (BadgeError, greenkey.GreenKeyError) as e:
        print("badge_split: " + str(e), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
