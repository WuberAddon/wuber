#!/usr/bin/env python3
"""Wuber: puts a new coin strip into the coin rows of parts.tga and touches nothing else.

    python tools/art/coin_paste.py <strip.tga> <parts.tga> [--out new_parts.tga]

The strip is the coin flipbook (flipbook.py --green-key --frames 8 --cell 64 --cols 8): 512 x 64, 32-bit.
parts.tga is 512 x 256; Effects.lua reads the coins from rows 192-255 (SHEETS.coins y0 = 192, counted from the
top). Only the bytes of those rows are written; the header and rows 0-191 stay byte-equal, whichever way up the
file stores its rows. Without --out, parts.tga is changed in place.
Needs Python 3 and numpy. Tool only: it writes nothing into Wuber/ unless you point it there.
"""
import argparse
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import greenkey  # noqa: E402

PARTS_W, PARTS_H = 512, 256
STRIP_W, STRIP_H = 512, 64
Y0 = 192  # first coin row, from the top (Effects.lua SHEETS.coins y0)


class CoinError(Exception):
    pass


def paste(strip_path, parts_path, out_path=None):
    strip = greenkey.read_tga(strip_path)  # RGBA, top row first
    if strip.shape[:2] != (STRIP_H, STRIP_W):
        raise CoinError("the strip is %d x %d, want %d x %d" % (strip.shape[1], strip.shape[0], STRIP_W, STRIP_H))
    with open(parts_path, "rb") as f:
        data = bytearray(f.read())
    w, h, top_down, off = greenkey.tga_info(bytes(data))
    if (w, h) != (PARTS_W, PARTS_H):
        raise CoinError("parts.tga is %d x %d, want %d x %d" % (w, h, PARTS_W, PARTS_H))
    stride = w * 4
    bgra = strip[..., [2, 1, 0, 3]]
    for y in range(STRIP_H):
        row = Y0 + y
        file_row = row if top_down else h - 1 - row
        start = off + file_row * stride
        data[start:start + stride] = bgra[y].tobytes()
    with open(out_path or parts_path, "wb") as f:
        f.write(bytes(data))
    return out_path or parts_path


def main(argv=None):
    ap = argparse.ArgumentParser(description="Write a 512 x 64 coin strip into rows 192-255 of parts.tga.")
    ap.add_argument("strip")
    ap.add_argument("parts")
    ap.add_argument("--out", default=None, help="write here instead of changing parts.tga in place")
    args = ap.parse_args(argv)
    try:
        path = paste(args.strip, args.parts, args.out)
    except (CoinError, greenkey.GreenKeyError) as e:
        print("coin_paste: " + str(e), file=sys.stderr)
        return 2
    print("%s: rows %d-%d replaced, rows 0-%d unchanged" % (path, Y0, Y0 + STRIP_H - 1, Y0 - 1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
