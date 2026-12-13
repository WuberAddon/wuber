#!/usr/bin/env python3
"""Wuber 2.6.5 "after dark" moments: converts ChatGPT's round-2 effect sheets into the addon's TGA flipbooks.

The source sheets are 1024 x 1024 PNGs, 4 x 4 cells of 256 px, straight WHITE colour with the light in alpha, drawn
additively ("ADD") and tinted in the game (SetVertexColor). Each finished variation of a moment becomes one sheet
Wuber/Media/fx/ad_<moment>_<letter>.tga: 512 x 512, the same 4 x 4 grid at --cell px a frame (the rest of the sheet
clear), white colour, alpha resized with Lanczos, packed losslessly (tools/art/tga_rle.py) like every other texture.

Before writing anything every frame is checked: the source must be white (no coloured fringe) and every cell's
outer two pixels clear (no light bleeding into the next frame when the game filters). A failing sheet is reported
and skipped (exit 1).

    python tools/make_fx_after_dark.py <round2 folder> [--cell 128] [--only summon,thanks] [--manifest out.json]

The source art is data only: nothing in the folder but the PNG sheets is read.
"""
import argparse
import glob
import json
import os
import re
import struct
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
OUT = os.path.join(ROOT, "Wuber", "Media", "fx")
SHEET = 512
GRID = 4

# source file prefix -> the moment's short name in the addon (Wuber/FX/Effects.lua AFTER_DARK)
MOMENTS = [
    ("01-summon-starts", "summon"),
    ("02-booking-accepted", "booking"),
    ("03-driver-found", "found"),
    ("04-arrival", "arrival"),
    ("05-thanks-for-riding", "thanks"),
    ("06-ride-complete", "complete"),
    ("07-big-fare", "bigfare"),
    ("08-five-stars", "fivestar"),
    ("09-gold-goal", "goal"),
    ("10-milestone", "milestone"),
    ("11-warlock-portal", "plate"),
    ("11-nameplate", "plate"),
]


def sources(folder):
    """[(moment, letter, coupon, path)] for every finished sheet in folder/sheets and folder/nameplate."""
    found = []
    paths = sorted(glob.glob(os.path.join(folder, "sheets", "*.png")) + glob.glob(os.path.join(folder, "nameplate", "*.png")) + glob.glob(os.path.join(folder, "nameplate", "sheets", "*.png")))
    for p in paths:
        base = os.path.splitext(os.path.basename(p))[0]
        for prefix, name in MOMENTS:
            m = re.match(re.escape(prefix) + r"[a-z-]*?-([a-z])(-coupon)?$", base)
            if m:
                found.append((name + ("_coupon" if m.group(2) else ""), m.group(1), bool(m.group(2)), p))
                break
        else:
            if "nameplate" in p.replace("\\", "/").split("/"):
                m = re.match(r".*-([a-z])$", base)
                if m:
                    found.append(("plate", m.group(1), False, p))
    return found


def check_source(path):
    """Returns (alpha as float 0..1, problems)."""
    im = Image.open(path)
    problems = []
    if im.size != (1024, 1024):
        problems.append("size %dx%d, want 1024x1024" % im.size)
    rgba = np.asarray(im.convert("RGBA")).astype(np.int32)
    a = rgba[..., 3]
    vis = a > 8
    if vis.any():
        rgb = rgba[..., :3][vis]
        off = (rgb.min(axis=1) < 250).mean()
        if off > 0.001:
            problems.append("colour fringe: %.2f%% of the visible pixels are not white" % (off * 100))
    cell = im.size[0] // GRID
    for i in range(GRID * GRID):
        cy, cx = (i // GRID) * cell, (i % GRID) * cell
        c = a[cy:cy + cell, cx:cx + cell]
        edge = max(c[:2].max(), c[-2:].max(), c[:, :2].max(), c[:, -2:].max())
        if edge > 2:
            problems.append("frame %d: light on its edge (alpha %d)" % (i, edge))
    return a.astype(np.float64) / 255.0, problems


def frames_alpha(alpha, cell):
    src = alpha.shape[0] // GRID
    out = np.zeros((SHEET, SHEET))
    for i in range(GRID * GRID):
        cy, cx = (i // GRID) * src, (i % GRID) * src
        fr = Image.fromarray(alpha[cy:cy + src, cx:cx + src].astype(np.float32), "F").resize((cell, cell), Image.LANCZOS)
        fa = np.clip(np.asarray(fr), 0, 1)
        # the resampled edge stays clear: one clear pixel round every frame
        fa[0, :] = fa[-1, :] = 0
        fa[:, 0] = fa[:, -1] = 0
        y, x = (i // GRID) * cell, (i % GRID) * cell
        out[y:y + cell, x:x + cell] = fa
    return out


def write_tga(alpha, path):
    a = np.clip(np.round(alpha * 255), 0, 255).astype(np.uint8)
    h, w = a.shape
    px = np.dstack([np.full_like(a, 255), np.full_like(a, 255), np.full_like(a, 255), a])  # BGRA, white
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    rows = px[::-1].tobytes()
    with open(path, "wb") as f:
        f.write(header + rows)


def rle():
    import importlib.util
    spec = importlib.util.spec_from_file_location("tga_rle", os.path.join(HERE, "art", "tga_rle.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("folder")
    ap.add_argument("--cell", type=int, default=128)
    ap.add_argument("--cells", default="", help="per moment, e.g. thanks_coupon=96,plate=64")
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--manifest", default="")
    args = ap.parse_args(argv)
    per = dict((k, int(v)) for k, v in (kv.split("=") for kv in args.cells.split(",") if kv))
    only = set(x for x in args.only.split(",") if x)
    packer = rle()
    bad, made = 0, []
    for moment, letter, coupon, path in sources(args.folder):
        if only and moment not in only:
            continue
        cell = per.get(moment, args.cell)
        assert cell * GRID <= SHEET, cell
        alpha, problems = check_source(path)
        name = "ad_%s_%s" % (moment, letter)
        if problems:
            bad += 1
            print("SKIP %s (%s): %s" % (name, os.path.basename(path), "; ".join(problems[:4])))
            continue
        out = os.path.join(args.out, name + ".tga")
        write_tga(frames_alpha(alpha, cell), out)
        before, after, _ = packer.compress_file(out)  # lossless, checked by decoding it again
        made.append({"name": name, "moment": moment, "letter": letter, "cell": cell, "bytes": after, "source": os.path.basename(path)})
        print("%-22s cell %3d  %7d bytes" % (name, cell, after))
    total = sum(m["bytes"] for m in made)
    print("made %d sheets, %d bytes; %d skipped" % (len(made), total, bad))
    if args.manifest:
        with open(args.manifest, "w") as f:
            json.dump(made, f, indent=1)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
