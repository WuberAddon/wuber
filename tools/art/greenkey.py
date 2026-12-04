#!/usr/bin/env python3
"""Wuber: turns a still on a green screen (#00FF00) into a game texture with a clean transparent edge.

    python tools/art/greenkey.py <in.png> <size pow2> <out.tga>

How the key works (shared with flipbook.py --green-key and badge_split.py):
- alpha comes from the colour distance to pure green: under LO it is 0, over HI it is 255, a soft ramp between.
  Dark parts are far from green (black is 255 away), so they stay opaque.
- de-spill: on edge pixels (not fully opaque, or within EDGE px of a pixel that is not) green is pulled down to
  max(r, b), so no green fringe shows over a dark window.
A picture that is not square is first padded to a square with green (nothing is cut off), then resized.
Writes a 32-bit TGA the way tools/make_media.py does (uncompressed, 8 alpha bits, rows bottom-up).
Needs Python 3, Pillow, numpy. Tool only: it writes nothing into Wuber/.
"""
import os
import struct
import sys

import numpy as np
from PIL import Image

GREEN = (0, 255, 0)
LO = 70.0    # colour distance to #00FF00 at or under which a pixel is background (alpha 0)
HI = 150.0   # distance at or over which a pixel is fully opaque
EDGE = 2     # pixels this close to a see-through pixel count as edge pixels for the de-spill


class GreenKeyError(Exception):
    pass


def key_alpha(rgb):
    """rgb: float array (h, w, 3). Returns alpha 0..255 as float."""
    d = np.sqrt(rgb[..., 0] ** 2 + (255.0 - rgb[..., 1]) ** 2 + rgb[..., 2] ** 2)
    return np.clip((d - LO) / (HI - LO), 0.0, 1.0) * 255.0


def grow(mask, n):
    """mask grown by n pixels (8-neighbour), numpy only."""
    out = mask.copy()
    for _ in range(n):
        m = out.copy()
        m[1:, :] |= out[:-1, :]
        m[:-1, :] |= out[1:, :]
        m[:, 1:] |= out[:, :-1]
        m[:, :-1] |= out[:, 1:]
        m[1:, 1:] |= out[:-1, :-1]
        m[:-1, :-1] |= out[1:, 1:]
        m[1:, :-1] |= out[:-1, 1:]
        m[:-1, 1:] |= out[1:, :-1]
        out = m
    return out


def key_rgba(rgb):
    """rgb: array (h, w, 3), any number type. Returns uint8 RGBA (h, w, 4), keyed and de-spilled."""
    f = np.clip(np.asarray(rgb, dtype=np.float64), 0, 255)
    a = key_alpha(f)
    edge = grow(a < 255.0, EDGE)
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    g = np.where(edge, np.minimum(g, np.maximum(r, b)), g)
    out = np.dstack([r, g, b, a])
    out[a <= 0.0, :3] = 0.0  # fully clear pixels carry no colour
    return np.clip(np.rint(out), 0, 255).astype(np.uint8)


def pad_square(img, fill=GREEN):
    img = img.convert("RGB")
    w, h = img.size
    if w == h:
        return img
    s = max(w, h)
    canvas = Image.new("RGB", (s, s), fill)
    canvas.paste(img, ((s - w) // 2, (s - h) // 2))
    return canvas


def write_tga(img, path):
    """Uncompressed true-colour TGA, 32 bits, 8 alpha bits, rows stored bottom-up (as tools/make_media.py)."""
    img = img.convert("RGBA")
    w, h = img.size
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    px = img.tobytes("raw", "BGRA")
    stride = w * 4
    rows = [px[i * stride:(i + 1) * stride] for i in range(h)]
    rows.reverse()
    with open(path, "wb") as f:
        f.write(header)
        f.write(b"".join(rows))


def tga_info(data):
    """(w, h, top_down, pixel offset) of an uncompressed 32-bit TGA, or raises GreenKeyError in plain words."""
    if len(data) < 18:
        raise GreenKeyError("not a TGA (too short)")
    idlen, cmap, kind = data[0], data[1], data[2]
    w = int.from_bytes(data[12:14], "little")
    h = int.from_bytes(data[14:16], "little")
    bpp, desc = data[16], data[17]
    if kind != 2 or cmap != 0 or bpp != 32:
        raise GreenKeyError("not an uncompressed 32-bit TGA (type %d, %d bits)" % (kind, bpp))
    off = 18 + idlen
    if len(data) < off + w * h * 4:
        raise GreenKeyError("TGA is cut short: %d bytes for %d x %d" % (len(data), w, h))
    return w, h, bool(desc & 0x20), off


def read_tga(path):
    """RGBA uint8 array (h, w, 4), top row first."""
    with open(path, "rb") as f:
        data = f.read()
    w, h, top_down, off = tga_info(data)
    px = np.frombuffer(data[off:off + w * h * 4], dtype=np.uint8).reshape(h, w, 4)
    if not top_down:
        px = px[::-1]
    return px[..., [2, 1, 0, 3]].copy()


def convert(src, size, dst):
    img = pad_square(Image.open(src))
    if img.size != (size, size):
        img = img.resize((size, size), Image.LANCZOS)
    rgba = key_rgba(np.asarray(img))
    write_tga(Image.fromarray(rgba, "RGBA"), dst)
    return os.path.getsize(dst), size * size * 4


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if len(argv) != 3:
        print(__doc__)
        return 2
    try:
        size = int(argv[1])
    except ValueError:
        size = 0
    if size < 1 or size & (size - 1):
        print("greenkey: size must be a power of two", file=sys.stderr)
        return 2
    file_bytes, mem = convert(argv[0], size, argv[2])
    print("%s: %d x %d, file %d bytes, texture memory %d bytes (%d x %d x 4)" % (argv[2], size, size, file_bytes, mem, size, size))
    return 0


if __name__ == "__main__":
    sys.exit(main())
