#!/usr/bin/env python3
"""Make the phone pictures in site/assets/img from the offline preview renderer's screens.

Each screen is a PNG plus a JSON file from the renderer (the window rectangle "win", the pixel scale "px" and the
screen size). The renderer draws Wuber's phone over a grey checkerboard with a drop shadow. This script:

1. crops the phone with a margin and removes the checkerboard that touches the crop's edge (as the first build did,
   so the pictures keep their sizes and the page layout does not move);
2. fits the phone's outer outline (a rounded rectangle) and makes everything outside it fully
   transparent, with an anti-aliased edge: no checkerboard or shadow is left in the corners, so the page's own
   CSS shadow and the portal glow show round the phone;
3. writes <name>-360.webp and <name>-720.webp (WebP keeps the alpha channel).

    python tools/site-images.py --screens <renderer output folder> [--out site/assets/img] [--only ride-list]
    python tools/site-images.py --check [--out site/assets/img]   # corners: alpha 0 outside, 255 inside
    python tools/site-images.py --portal [--out site/assets/img]  # the hero portal from Wuber/Media/portal_still.tga

Needs Pillow, numpy and scipy. Nothing here goes into the addon.
"""
import argparse
import json
import math
import os
import sys

# renderer screen id -> picture name on the site
SCREENS = {
    "02_home_folded": "ride-list",
    "13_confirm_folded": "confirm",
    "17_tracker_folded": "ride-tracker",
    "19_pay_folded": "pay",
    "22_stranger_folded": "stranger-warning",
    "26_trips_folded": "trips",
    "32_console_open_folded": "drive-big-button",
    "51_crew_folded": "crew",
    "62_earnings_heatmap_folded": "earnings",
    "58_raid_folded": "raid-summons",
}
WIDTHS = (360, 720)
MARGIN = 130          # px round the window rectangle, so the shadow is inside the first crop
RIM_CHROMA = 20       # the phone rim is tinted; the checkerboard and its shadow are grey
SS = 4                # supersampling of the outline mask


def _np():
    import numpy as np
    return np


def crop_screen(png, meta):
    """Crop the phone and key out the edge-touching grey background (alpha 0 there)."""
    np = _np()
    from PIL import Image
    from scipy import ndimage
    im = Image.open(png).convert("RGB")
    j = json.load(open(meta, encoding="utf-8"))
    px = j["px"]
    H = j["screen"][1]
    l, b, w, h = j["win"]
    box = (max(0, int(l * px) - MARGIN), max(0, int(H - (b + h) * px) - MARGIN),
           min(im.size[0], int((l + w) * px) + MARGIN), min(im.size[1], int(H - b * px) + MARGIN))
    c = np.asarray(im.crop(box)).astype(int)
    grey = (c.max(axis=2) - c.min(axis=2)) <= 8
    lab, _ = ndimage.label(grey)
    edge = set(np.unique(np.concatenate([lab[0, :], lab[-1, :], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    a = np.where(bg, 0, 255).astype(np.uint8)
    rgba = np.dstack([c.astype(np.uint8), a])
    # keep the biggest piece only
    lab2, n = ndimage.label(a > 0)
    if n > 1:
        sizes = ndimage.sum(a > 0, lab2, range(1, n + 1))
        keep = 1 + int(np.argmax(sizes))
        rgba[lab2 != keep, 3] = 0
    o = Image.fromarray(rgba, "RGBA")
    return o.crop(o.getchannel("A").getbbox())


def _rim(arr):
    np = _np()
    rgb = arr[:, :, :3].astype(int)
    return ((rgb.max(axis=2) - rgb.min(axis=2)) >= RIM_CHROMA) & (arr[:, :, 3] > 0)


def fit_outline(arr):
    """Fit the phone's outer rounded rectangle: returns (left, top, right, bottom, radius) in pixels (floats)."""
    np = _np()
    rim = _rim(arr)
    hh, ww = rim.shape

    def first(line):
        idx = np.flatnonzero(line)
        return idx[0] if idx.size else None

    rows = range(int(hh * 0.3), int(hh * 0.7))
    cols = range(int(ww * 0.3), int(ww * 0.7))
    lefts = [first(rim[y, :]) for y in rows]
    rights = [ww - 1 - first(rim[y, ::-1]) for y in rows if first(rim[y, ::-1]) is not None]
    tops = [first(rim[:, x]) for x in cols]
    bottoms = [hh - 1 - first(rim[::-1, x]) for x in cols if first(rim[::-1, x]) is not None]
    med = lambda v: float(np.median([x for x in v if x is not None]))
    # side buttons stick out on a few rows only: the median is the body edge
    L, T = med(lefts) - 0.25, med(tops) - 0.25
    R, B = med(rights) + 1.25, med(bottoms) + 1.25

    # radius: least squares on the first rim pixel of each row in the four corners
    def corner_rows(flipx, flipy):
        m = rim[:, ::-1] if flipx else rim
        m = m[::-1, :] if flipy else m
        L0 = (ww - R) if flipx else L
        T0 = (hh - B) if flipy else T
        pts = []
        for y in range(int(math.ceil(T0)), int(T0) + 160):
            if y >= hh:
                break
            x = first(m[y, :])
            if x is not None:
                pts.append((y + 0.5 - T0, x - 0.25 - L0))
        return pts

    best = None
    allpts = []
    for fx in (False, True):
        for fy in (False, True):
            allpts += corner_rows(fx, fy)
    for r10 in range(80, 2400, 5):
        r = r10 / 10.0
        err, n = 0.0, 0
        for dy, dx in allpts:
            if dy >= r:
                continue
            pred = r - math.sqrt(max(0.0, r * r - (r - dy) ** 2))
            err += min(abs(pred - dx), 6.0)
            n += 1
        if n < 10:
            continue
        score = err / n
        if best is None or score < best[0]:
            best = (score, r)
    return L, T, R, B, best[1]


def outline_mask(size, L, T, R, B, r):
    """An anti-aliased rounded-rectangle mask (Pillow 'L' image)."""
    from PIL import Image, ImageDraw
    w, h = size
    big = Image.new("L", (w * SS, h * SS), 0)
    ImageDraw.Draw(big).rounded_rectangle((L * SS, T * SS, R * SS - 1, B * SS - 1), radius=r * SS, fill=255)
    return big.resize((w, h), Image.BOX)


def clear_outside(im):
    """Everything outside the phone body (its rounded outline) becomes alpha 0.

    The thin side buttons are left out on purpose: they sit on the renderer's shadow and checkerboard, so keeping
    them would bring back a ragged grey fringe; at the sizes the site shows they are about 2 px wide."""
    np = _np()
    from PIL import Image
    arr = np.asarray(im.convert("RGBA")).copy()
    L, T, R, B, r = fit_outline(arr)
    cover = np.asarray(outline_mask(im.size, L, T, R, B, r)).astype(np.float32) / 255.0
    a = np.minimum(arr[:, :, 3].astype(np.float32), cover * 255.0)
    arr[:, :, 3] = np.round(a).astype(np.uint8)
    arr[arr[:, :, 3] == 0, :3] = 0
    return Image.fromarray(arr, "RGBA"), (L, T, R, B, r)


def write_sizes(im, out, name):
    from PIL import Image
    paths = []
    for w in WIDTHS:
        h = round(im.size[1] * w / im.size[0])
        small = im.resize((w, h), Image.LANCZOS)
        # resampling rings faintly (alpha 1-8) past the anti-aliased edge: make that fully transparent
        alpha = small.getchannel("A").point(lambda v: 0 if v <= 8 else v)
        small.putalpha(alpha)
        p = os.path.join(out, "%s-%d.webp" % (name, w))
        small.save(p, "WEBP", quality=82, method=6, alpha_quality=100)
        paths.append(p)
    return paths


def check_image(path):
    """Problems with one picture: alpha must be 0 outside the phone's outline and 255 just inside it."""
    np = _np()
    from PIL import Image
    arr = np.asarray(Image.open(path).convert("RGBA"))
    a = arr[:, :, 3]
    H, W = a.shape
    L, T, R, B, r = fit_outline(arr)
    name = os.path.basename(path)
    problems = []
    d = r * (1 - 1 / math.sqrt(2))  # where the arc crosses the corner's diagonal
    for cx, cy, sx, sy in ((L, T, 1, 1), (R, T, -1, 1), (L, B, 1, -1), (R, B, -1, -1)):
        for off, want in ((-2.5, 0), (-max(3.0, d * 0.6), 0), (4.0, 255)):
            x = int(round(cx + sx * (d + off) - (1 if sx < 0 else 0)))
            y = int(round(cy + sy * (d + off) - (1 if sy < 0 else 0)))
            if 0 <= x < W and 0 <= y < H and a[y, x] != want:
                problems.append("%s: alpha %d at (%d,%d), want %d" % (name, a[y, x], x, y, want))
    if a[H // 2, W // 2] != 255:
        problems.append("%s: centre not opaque" % name)
    # stray pixels: anything visible more than 1.5 px outside the outline
    m = np.asarray(outline_mask((W, H), L - 1.5, T - 1.5, R + 1.5, B + 1.5, r + 1.5)) == 0
    stray = int(np.count_nonzero(m & (a > 0)))
    if stray:
        problems.append("%s: %d visible pixels outside the phone" % (name, stray))
    return problems


PORTAL_SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Wuber", "Media", "portal_still.tga")
PORTAL_WIDTHS = (256, 512)


def write_portal(out, src=PORTAL_SRC):
    """The home hero's portal: the addon's Ride-screen portal picture as portal-256.webp and portal-512.webp (alpha kept).

    The site turns it as the addon does (one turn every 8 seconds, anticlockwise), so it is only resized here."""
    from PIL import Image
    im = Image.open(src).convert("RGBA")
    paths = []
    for w in PORTAL_WIDTHS:
        small = im if im.size[0] == w else im.resize((w, w), Image.LANCZOS)
        p = os.path.join(out, "portal-%d.webp" % w)
        small.save(p, "WEBP", quality=80, method=6, alpha_quality=70)
        paths.append(p)
        print("portal-%d.webp %d bytes" % (w, os.path.getsize(p)))
    return paths


def check(out):
    """Check every phone picture in out. Returns a list of problems."""
    problems = []
    for name in SCREENS.values():
        for w in WIDTHS:
            p = os.path.join(out, "%s-%d.webp" % (name, w))
            if not os.path.exists(p):
                problems.append("%s: missing" % p)
            else:
                problems += check_image(p)
    return problems


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--screens", help="the renderer's output folder (<id>.png and <id>.json)")
    ap.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "site", "assets", "img"))
    ap.add_argument("--only", action="append", help="one picture name (repeatable)")
    ap.add_argument("--check", action="store_true", help="only check the corners of the pictures in --out")
    ap.add_argument("--portal", action="store_true", help="only make the hero portal from Wuber/Media/portal_still.tga")
    args = ap.parse_args(argv)
    out = os.path.normpath(args.out)
    if args.portal:
        write_portal(out)
        return 0
    if not args.check:
        if not args.screens:
            ap.error("--screens is needed to build the pictures")
        for sid, name in SCREENS.items():
            if args.only and name not in args.only:
                continue
            png, meta = os.path.join(args.screens, sid + ".png"), os.path.join(args.screens, sid + ".json")
            im = crop_screen(png, meta)
            im, fit = clear_outside(im)
            write_sizes(im, out, name)
            print("%-18s %dx%d  outline l=%.1f t=%.1f r=%.1f b=%.1f radius=%.1f" % ((name,) + im.size + fit))
    problems = check(out)
    for p in problems:
        print("PROBLEM", p)
    print("site-images: %d problems" % len(problems))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
