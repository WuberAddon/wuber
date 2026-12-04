#!/usr/bin/env python3
"""Wuber: a contact sheet of a clip, to find the times to cut (step 0 of the convert plan).

    python tools/art/contact.py <clip> <out.png> [--fps 2] [--size 160] [--cols 8] [--rows 2]

One tile every 1/fps seconds (default every half second, 16 tiles: 8 s of a Flow clip), each a centre square
of the frame scaled to --size px, laid out --cols by --rows. The same ffmpeg filter as the convert plan:
fps=2,crop=ih:ih,scale=160:160,tile=8x2 (here the square is min(iw, ih), so a tall clip works too).
Tile n (counting from 0, row by row) starts at n / fps seconds.
Needs ffmpeg on PATH. Tool only: it writes nothing into Wuber/.
"""
import argparse
import os
import shutil
import subprocess
import sys


def contact_filter(fps, size, cols, rows):
    return "fps=%s,crop=min(iw\\,ih):min(iw\\,ih),scale=%d:%d:flags=lanczos,tile=%dx%d" % (fps, size, size, cols, rows)


def make(clip, out, fps=2.0, size=160, cols=8, rows=2):
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg is not on PATH")
    if not os.path.isfile(clip):
        raise RuntimeError("no such clip: " + clip)
    d = os.path.dirname(os.path.abspath(out))
    os.makedirs(d, exist_ok=True)
    cmd = [ffmpeg, "-v", "error", "-y", "-i", clip, "-vf", contact_filter(fps, size, cols, rows), "-frames:v", "1", out]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0 or not os.path.isfile(out):
        raise RuntimeError("ffmpeg failed: " + (res.stderr.strip() or "no output"))
    return out


def main(argv=None):
    ap = argparse.ArgumentParser(description="Contact sheet of a clip: one tile every 1/fps seconds.")
    ap.add_argument("clip")
    ap.add_argument("out", help="the png to write")
    ap.add_argument("--fps", type=float, default=2.0, help="tiles a second (default 2)")
    ap.add_argument("--size", type=int, default=160, help="tile side in px (default 160)")
    ap.add_argument("--cols", type=int, default=8)
    ap.add_argument("--rows", type=int, default=2)
    a = ap.parse_args(argv)
    try:
        make(a.clip, a.out, a.fps, a.size, a.cols, a.rows)
    except RuntimeError as e:
        print("contact: " + str(e), file=sys.stderr)
        return 2
    step = 1.0 / a.fps
    print("%s: %d x %d tiles of %d px, tile n starts at n x %.2f s (row by row)" % (a.out, a.cols, a.rows, a.size, step))
    return 0


if __name__ == "__main__":
    sys.exit(main())
