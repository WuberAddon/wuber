#!/usr/bin/env python3
"""Wuber 2.6.5 moment 12, "Beamed up": converts ChatGPT's beam sheets into one addon flipbook.

The source is four 1024 x 1024 PNG pages (<slug>-p1.png .. -p4.png), each 4 x 2 cells of 256 x 512 px: 32 frames at
18 fps (1.78 s), straight WHITE colour with the light in alpha, drawn additively and tinted in the game. The column
of light runs down from the TOP edge of its cell (that edge is lit on purpose: on the rider's screen the quad's top
sits on the top of the screen) to the rider's feet at 87.9% of the cell's height.

Output: Wuber/Media/fx/ad_beam_<letter>.tga, 1024 x 1024, a 10-column grid of 96 x 192 px frames (32 used, row-major),
white colour, alpha resized with Lanczos, packed losslessly (tools/art/tga_rle.py) like every other texture. The
bottom row and the two side columns of every frame are kept clear (no light bleeding into the next frame when the
game filters); the top row keeps its light. Wuber/FX/Effects.lua BOOKS.beam reads the same grid.

Before writing, every page is checked: the right size, white colour (no coloured fringe) and the bottom and side
edges of every cell clear. A failing page stops the run (exit 1).

    python tools/make_fx_beam.py <beam folder> [--letter c]

The source art is data only: nothing in the folder but the PNG pages is read.
"""
import argparse
import importlib.util
import os
import struct
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
OUT = os.path.join(ROOT, "Wuber", "Media", "fx")
SHEET = 1024
CELL_W, CELL_H, COLS = 96, 192, 10
PAGES, PER_PAGE = 4, 8          # 4 pages of 4 x 2 cells
SRC_W, SRC_H = 256, 512


def check_page(path):
    im = Image.open(path)
    problems = []
    if im.size != (1024, 1024):
        problems.append("size %dx%d, want 1024x1024" % im.size)
    rgba = np.asarray(im.convert("RGBA")).astype(np.int32)
    a = rgba[..., 3]
    vis = a > 8
    if vis.any():
        off = (rgba[..., :3][vis].min(axis=1) < 250).mean()
        if off > 0.001:
            problems.append("colour fringe: %.2f%% of the visible pixels are not white" % (off * 100))
    cells = []
    for i in range(PER_PAGE):
        cy, cx = (i // 4) * SRC_H, (i % 4) * SRC_W
        c = a[cy:cy + SRC_H, cx:cx + SRC_W]
        edge = max(c[-2:].max(), c[:, :2].max(), c[:, -2:].max())
        if edge > 2:
            problems.append("frame %d: light on its bottom or side edge (alpha %d)" % (i, edge))
        cells.append(c.astype(np.float64) / 255.0)
    return cells, problems


def build(folder, letter):
    frames = []
    for p in range(1, PAGES + 1):
        path = os.path.join(folder, "sheets", "12-beam-up-%s-p%d.png" % (letter, p))
        cells, problems = check_page(path)
        if problems:
            raise SystemExit("SKIP %s: %s" % (os.path.basename(path), "; ".join(problems[:4])))
        frames += cells
    out = np.zeros((SHEET, SHEET))
    for k, f in enumerate(frames):
        im = Image.fromarray(f.astype(np.float32), "F").resize((CELL_W, CELL_H), Image.LANCZOS)
        fa = np.clip(np.asarray(im), 0, 1)
        fa[-1, :] = 0
        fa[:, 0] = fa[:, -1] = 0
        y, x = (k // COLS) * CELL_H, (k % COLS) * CELL_W
        out[y:y + CELL_H, x:x + CELL_W] = fa
    return out, len(frames)


def write_tga(alpha, path):
    a = np.clip(np.round(alpha * 255), 0, 255).astype(np.uint8)
    h, w = a.shape
    px = np.dstack([np.full_like(a, 255), np.full_like(a, 255), np.full_like(a, 255), a])  # BGRA, white
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    with open(path, "wb") as f:
        f.write(header + px[::-1].tobytes())


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("folder")
    ap.add_argument("--letter", default="c")
    ap.add_argument("--out", default=OUT)
    args = ap.parse_args(argv)
    spec = importlib.util.spec_from_file_location("tga_rle", os.path.join(HERE, "art", "tga_rle.py"))
    packer = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(packer)
    alpha, n = build(args.folder, args.letter)
    out = os.path.join(args.out, "ad_beam_%s.tga" % args.letter)
    write_tga(alpha, out)
    _, after, _ = packer.compress_file(out)  # lossless, checked by decoding it again
    print("ad_beam_%s  %d frames of %dx%d  %d bytes" % (args.letter, n, CELL_W, CELL_H, after))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
