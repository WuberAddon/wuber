#!/usr/bin/env python3
"""The shared pictures of version 3 (Wuber/Media/v3): one set that draws every window, card, button, sheet and pop-up at
any size, in all four looks and in any theme colour.

    python tools/art/make_v3_art.py                 # draws every picture into Wuber/Media/v3
    python tools/art/make_v3_art.py --only layer    # only the pictures whose name starts with this
    python tools/art/make_v3_art.py --lua FILE      # writes no picture, only the table of sizes and places for the Lua side

Needs Python 3 with Pillow, numpy and scipy. Reads only pictures of this repository. The same input gives the same bytes.
Test: python tools/art/test_make_v3_art.py

How the pictures work together
- Nothing here has a window's size in it. Straight edges are plain strips the game stretches; only the corners are art.
- Every picture is white with the shape in its alpha, so the game can multiply it into any colour. The ten layer_*_own
  pictures are the exception: moving layers whose own shades one tint cannot give (OWN_COLOURS says why each is there).
- The game shrinks a large picture badly, so a shape that is shown at many sizes comes either drawn at every pixel size
  on a sheet (corner, edge, glyph, mark) or as a ladder of files about 1.4 times apart (disc, hole, runes, swirl, streak).
- No picture is larger than 1024 x 1024, every side is a power of two, 32-bit TGA, run-length packed, bottom row first.
"""
import argparse
import importlib.util
import math
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "..", "Wuber", "Media")
OUT = os.path.join(MEDIA, "v3")

THEMES = ("arcane_plasma", "fel_fire", "molten", "frost", "liquid_gold", "shadow", "midnight_neon", "daylight_deluxe",
          "colorblind_safe")
# Moving layers that also ship in their own colours: at the strength their theme shows them, white art under the best single
# tint would be more than 5 of 255 steps off somewhere. All the others look the same tinted, so they ship once, in white.
OWN_COLOURS = ("arcane_plasma_2", "arcane_plasma_3", "fel_fire_3", "frost_3", "liquid_gold_2", "liquid_gold_3", "shadow_2",
               "midnight_neon_1", "midnight_neon_3", "colorblind_safe_1")

LADDER = {
    "disc": (512, 362, 256, 180, 128, 90, 64, 44, 32, 22),
    "runes": (1024, 724, 512, 362, 256, 180, 128),
    "swirl": (512, 362, 256, 180, 128, 90, 64, 44, 32),
    "streak": (512, 362, 256, 180, 128, 90, 64, 44, 32),
}
HOLES = [(frac, size) for frac in (0.8, 0.566, 0.375) for size in (512, 256, 128, 64)]
CORNER = range(2, 129)                                                            # corner sheet: radius in pixels
EDGE = {t: range(t + 1, 97) for t in (1, 2, 3, 4)}                                # line thickness -> outside radius in pixels
LIP = list(range(5, 37)) + list(range(39, 61, 3))                                   # radius in pixels
MARK_SIZES = (8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 27, 30, 34, 38, 43, 48, 54, 60)
MARK_BIG = 126                                                                    # the same marks once more, for large badges
PAD = 2                                                                           # a quarter goes on this far past its middle


# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------

def grid(w, h=None):
    """Pixel centres: x and y, each (h, w)."""
    y, x = np.mgrid[:h or w, :w]
    return x + 0.5, y + 0.5


def cov(distance):
    """How much of a pixel lies inside an edge, from its signed distance to it in pixels (inside is negative)."""
    return np.clip(0.5 - distance, 0, 1)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def pow2(n):
    p = 16
    while p < n:
        p *= 2
    return p


def centred(a, size):
    n = a.shape[0]
    if n == size:
        return a
    out = np.zeros((size, size))
    o = (size - n) // 2
    out[o:o + n, o:o + n] = a
    return out


def average(a, k):
    """Every k x k block of a as one pixel."""
    h, w = a.shape
    return a.reshape(h // k, k, w // k, k).mean(axis=(1, 3))


def tga(alpha, rgb=None):
    """The bytes of a picture. alpha: 0..1 (h, w). rgb: None for white, or 0..1 (h, w, 3)."""
    h, w = alpha.shape
    if w & (w - 1) or h & (h - 1) or max(w, h) > 1024:
        raise ValueError("not a size the game takes: %d x %d" % (w, h))
    px = np.empty((h, w, 4), np.uint8)
    px[..., 3] = np.clip(np.rint(alpha * 255), 0, 255)
    px[..., :3] = 255 if rgb is None else np.clip(np.rint(rgb[..., ::-1] * 255), 0, 255)
    px = px[::-1].copy()
    out = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 10, 0, 0, 0, 0, 0, w, h, 32, 8))
    whole = px.view(np.uint32).reshape(h, w)
    for y in range(h):
        row, raw = whole[y], px[y].tobytes()
        same = np.concatenate([row[1:] == row[:-1], [False]])
        x = 0
        while x < w:
            n = 1
            while n < 128 and same[x + n - 1]:
                n += 1
            if n > 1:
                out.append(127 + n)
                out += raw[x * 4:x * 4 + 4]
            else:
                while x + n < w and n < 128 and not same[x + n]:
                    n += 1
                out.append(n - 1)
                out += raw[x * 4:(x + n) * 4]
            x += n
    return bytes(out)


def pack(items, size=1024, gap=2):
    """Places items [(key, alpha)] on a sheet, tallest first, row by row. Gives (sheet, {key: (x, y)})."""
    sheet, at = np.zeros((size, size)), {}
    x, y, row = gap, gap, 0
    for key, a in sorted(items, key=lambda i: -i[1].shape[0]):
        h, w = a.shape
        if x + w + gap > size:
            x, y, row = gap, y + row + gap, 0
        if y + h + gap > size:
            raise ValueError("the sheet is too small, no room for %r" % (key,))
        sheet[y:y + h, x:x + w] = a
        at[key] = (x, y)
        x, row = x + w + gap, max(row, h)
    return sheet, at


# ---------------------------------------------------------------------------
# Shapes with round corners
# ---------------------------------------------------------------------------

def disc(n):
    x, y = grid(n)
    return cov(np.hypot(x - n / 2, y - n / 2) - n / 2)


def hole(frac, size):
    """All solid but for a round hole, frac of the picture wide. Cuts the inside edge of a ring and of a shadow."""
    x, y = grid(size)
    return 1 - cov(np.hypot(x - size / 2, y - size / 2) - size / 2 * frac)


def corner(r):
    """The top left quarter of a disc of radius r. Two pixels more to the right and below, so a corner that does not lie
    exactly on the screen's pixels picks up more of the same shape and not an empty gap."""
    x, y = grid(r + PAD)
    return cov(np.hypot(x - r, y - r) - r)


def edge(r, t):
    """The top left quarter of a ring: outside radius r, t pixels thick. As strong on the bend as on a straight run."""
    x, y = grid(r + PAD)
    d = np.hypot(x - r, y - r)
    return np.clip(cov(d - r) - (cov(d - (r - t)) if r > t else 0), 0, 1)


def lip_height(r):
    return max(1, int(math.floor(2 * r / 34.0 + 0.5)))


def lip(r):
    """The light that catches the upper edge of a button: a crescent that thins out on the way down the bend."""
    x, y = grid(r + PAD)
    t = lip_height(r)
    return np.clip(cov(np.hypot(x - r, y - r) - r) - cov(np.hypot(x - r, y - t - r) - r), 0, 1)


def shadow():
    """One corner of a soft shadow, 176 units wide: 66 outside the edge, 110 inside, blurred by 22."""
    n, unit, r = 256, 176 / 256, 38
    y, x = np.mgrid[-200:360, -200:360] + 0.5
    inside = (np.hypot(np.minimum(x - r, 0), np.minimum(y - r, 0)) <= r) & (x > 0) & (y > 0)
    soft = gaussian_filter(inside.astype(float), 22, mode="nearest")
    gx, gy = grid(n)
    cx, cy = gx * unit - 66, gy * unit - 66
    return map_coordinates(soft, [cy + 199.5, cx + 199.5], order=1) * smooth((np.minimum(cx, cy) + 66) / 14)


# ---------------------------------------------------------------------------
# Light
# ---------------------------------------------------------------------------

def light(kind):
    n = 64 if kind == "spark" else 256
    x, y = grid(n)
    r = np.hypot(x - n / 2, y - n / 2) / (n / 2 - 1)
    if kind == "fall":        # a straight ramp from the middle to the rim: the shine on the glass, the light behind the portal
        return np.clip(1 - r, 0, 1)
    if kind == "glow":        # a bell that is nothing at the rim
        return np.exp(-(r / 0.42) ** 2) * smooth((1 - r) / 0.25)
    return np.clip(np.exp(-(r / 0.16) ** 2) + 0.42 * np.exp(-(r / 0.42) ** 2), 0, 1) * smooth((1 - r) / 0.3)


def fade():
    """Nothing at the top, solid at the foot, soft at both ends. The shade under words starts and ends with it."""
    _, y = grid(8, 256)
    return smooth((y - 0.5) / 255)


def grain():
    g = np.random.default_rng(7).normal(0, 1, (128, 128))
    g = g + 0.6 * np.roll(g, 1, 0)
    return (g - g.min()) / (g.max() - g.min())


def portal_light(kind):
    x, y = grid(256)
    r = np.hypot(x - 128, y - 128)
    if kind == "wave":        # the ring that runs outwards when a summon is ready
        return np.where(r < 116, np.exp(-((r - 116) / 13) ** 2), np.exp(-((r - 116) / 3) ** 2)) * smooth((127 - r) / 4)
    if kind == "vig":         # darkens the rim of the disc
        return smooth((r / 127 - 0.62) / 0.38) * cov(r - 127)
    yy, xx = np.mgrid[-128:128, -128:128] + 0.5     # discglow: the light round a disc of 146 in a picture of 212
    soft = gaussian_filter((np.hypot(xx, yy) < 73).astype(float), 11)
    k = 212 / 256
    return map_coordinates(soft, [(y - 128) * k + 127.5, (x - 128) * k + 127.5], order=1) * smooth((106 - r * k) / 8)


# ---------------------------------------------------------------------------
# The portal, without its violet
# ---------------------------------------------------------------------------

def read(*path):
    with Image.open(os.path.join(MEDIA, *path)) as im:
        return np.asarray(im.convert("RGBA")).astype(float)


_kept = {}


def kept(name, make):
    if name not in _kept:
        _kept[name] = make()
    return _kept[name]


def runes(n):
    """The rune ring at n pixels: its circles and ticks drawn anew, its signs from fx/runes.tga."""
    signs = kept("signs", lambda: zoom(read("fx", "runes.tga")[..., 3] / 255, 8, order=3, mode="nearest", grid_mode=True))
    fine = max(1, int(round(2048 / n)))
    m = n * fine
    k = m / 256
    x, y = grid(m)
    x, y = x / k, y / k
    r = np.hypot(x - 128, y - 128)

    def line(radius, width, strength):
        return np.clip(0.5 - (np.abs(r - radius) - width / 2) * k, 0, 1) * strength

    turn = np.degrees(np.arctan2(y - 128, x - 128))
    off = (turn + 2.5) % 5 - 2.5
    tick = (np.clip(0.5 - (np.abs(np.radians(off) * r) - 0.42) * k, 0, 1)
            * np.clip(0.5 - (np.abs(r - 93.3) - 2.3) * k, 0, 1) * 0.6)
    sign = map_coordinates(signs, [y * 8 - 0.5, x * 8 - 0.5], order=1)
    sign = np.clip((sign - 0.5) * k * 0.55 + 0.5, 0, 1) * ((r > 102.4) & (r < 120.3))
    return average(np.maximum.reduce([line(122.9, 1.75, 1.0), line(99.35, 1.5, 0.92), line(88.35, 1.15, 0.62), tick, sign]), fine)


def runes_glow():
    ring = runes(256)
    x, y = grid(256)
    soft = gaussian_filter(ring, 2.6, mode="constant") + 0.9 * gaussian_filter(ring, 7)
    return np.clip(soft * 1.15, 0, 1) * smooth((127.5 - np.hypot(x - 128, y - 128)) / 3.5)


def sweep():
    """A tail of light for the rune band while a driver is being looked for: long behind, soft in front."""
    x, y = grid(512)
    r = np.hypot(x - 256, y - 256) / 2
    turn = np.degrees(np.arctan2(y - 256, x - 256)) % 360
    tail = np.where(turn < 150, (turn / 150) ** 2.4, 0) * smooth((150 - turn) / 30)
    return np.clip(tail * 1.35, 0, 1) * np.exp(-((r - 110) / 7.5) ** 2)


def swirl_parts():
    """The violet portal (portal_still.tga) taken apart: body, bright streaks and gold dust, each a strength from 0 to 1."""
    a = read("portal_still.tga")
    al = a[..., 3:] / 255
    dark, mid, hot = np.array([13, 9, 52.0]), np.array([154, 93, 218.0]), np.array([254, 206, 255.0])
    c = a[..., :3] * al + np.array([13, 8, 32.0]) * (1 - al)
    gold = np.clip((c[..., 0] - c[..., 2] - 6) / 40, 0, 1) * np.clip((c[..., 0] - 50) / 60, 0, 1)

    def along(p, q):          # how far from p to q a pixel's colour lies, and how far off that line
        d = q - p
        t = np.clip(((c - p) @ d) / (d @ d), 0, 1)
        return t, ((c - (p + t[..., None] * d)) ** 2).sum(axis=2)

    t1, e1 = along(dark, mid)
    t2, e2 = along(mid, hot)
    body, streak = np.where(e1 <= e2, t1, 1.0), np.where(e1 <= e2, 0.0, t2)
    dusty = gold > 0.08
    clean = gaussian_filter((~dusty).astype(float), 2.2)

    def mend(z):              # under the dust, what lies round it
        return np.where(dusty, gaussian_filter(np.where(dusty, 0, z), 2.2) / np.maximum(clean, 1e-3), z)

    body, streak = mend(body), mend(streak)
    x, y = grid(512)
    rim = smooth((254 - np.hypot(x - 256, y - 256)) / 6)
    peak = c.max(axis=2)
    speck = np.clip((peak - gaussian_filter(peak, 4) - 6) / 40, 0, 1) * np.clip((c[..., 0] - 0.86 * c[..., 2]) / 26, 0, 1)
    speck *= np.clip(1 - gaussian_filter(streak, 3) * 4, 0, 1) * np.clip(1 - (gaussian_filter(body, 4) - 0.45) * 4, 0, 1)
    dust = np.clip(gaussian_filter(np.maximum(gold, speck), 0.65) * 2, 0, 1)
    return {"swirl": body * rim, "streak": streak * rim, "dust": dust * rim}


def swirl(part, n):
    a = kept("swirl", swirl_parts)[part]
    if n == 512:
        return a
    return np.clip(np.asarray(Image.fromarray(np.float32(a)).resize((n, n), Image.LANCZOS)), 0, 1)


# ---------------------------------------------------------------------------
# The moving layers
# ---------------------------------------------------------------------------

def layer(name):
    """skins/layer_<name>.tga as cover and colour, so that plain blending looks like added light at night and never washes
    out over snow. Gives (alpha, rgb)."""
    a = read("skins", "layer_%s.tga" % name) / 255
    if name.startswith("daylight"):        # that theme's layers darken a light window
        alpha = 1 - a[..., :3].min(axis=2)
        rgb = (a[..., :3] - (1 - alpha[..., None])) / np.maximum(alpha[..., None], 1e-3)
    else:
        lit = a[..., :3] * a[..., 3:]
        alpha = lit.max(axis=2)
        rgb = lit / np.maximum(alpha[..., None], 1e-3)
    faint = alpha < 3 / 255
    if faint.any():
        rgb[faint] = rgb[~faint].mean(axis=0)
    return alpha, np.clip(rgb, 0, 1)


def tint(alpha, rgb):
    """The one colour that, multiplied into the white picture, comes nearest to the layer's own colours."""
    w = alpha ** 2
    return (rgb * w[..., None]).sum(axis=(0, 1)) / w.sum()


# ---------------------------------------------------------------------------
# Small signs
# ---------------------------------------------------------------------------

FINE = 8


def stroke(draw, points, width):
    """A line with round ends and round joints."""
    r = width / 2
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = math.hypot(x1 - x0, y1 - y0)
        if n > 0:
            nx, ny = (y0 - y1) / n * r, (x1 - x0) / n * r
            draw.polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], fill=255)
    for x, y in points:
        draw.ellipse([x - r, y - r, x + r, y + r], fill=255)


def shapes(w, h, box, items):
    """items on a box of its own units, box wide, drawn FINE times larger: ('poly', points), ('rect', x0, y0, x1, y1, r),
    ('gone', ...) for a rect cut out again, ('line', points, width)."""
    k = w * FINE / box
    im = Image.new("L", (w * FINE, h * FINE), 0)
    d = ImageDraw.Draw(im)
    for it in items:
        if it[0] == "poly":
            d.polygon([(x * k, y * k) for x, y in it[1]], fill=255)
        elif it[0] == "line":
            stroke(d, [(x * k, y * k) for x, y in it[1]], it[2] * k)
        else:
            x0, y0, x1, y1, r = it[1:]
            d.rounded_rectangle([x0 * k, y0 * k, x1 * k - 1, y1 * k - 1], r * k, fill=255 if it[0] == "rect" else 0)
    return average(np.asarray(im) / 255.0, FINE)


def signal(n):
    m = n // 2
    bar = max(2, round(n * 11 / 64))
    gap = (n - 4 * bar) // 3
    im = np.zeros((m, n))
    for i, part in enumerate((0.36, 0.53, 0.74, 1.0)):
        tall, x = max(2, round(m * 0.94 * part)), i * (bar + gap)
        im[m - tall:m, x:x + bar] = 1
        if bar >= 4:
            for y in (m - tall, m - 1):
                im[y, x] *= 0.45
                im[y, x + bar - 1] *= 0.45
    return im


def battery(n):
    m, t, body = 2 * round(n / 4), max(1, round(n / 16)), n - max(2, round(n / 11))
    return shapes(n, m, n, [
        ("rect", 0, 0, body, m, m * 0.24), ("gone", t, t, body - t, m - t, max(0, m * 0.24 - t)),
        ("rect", body + (0 if n < 24 else max(1, t // 2)), round(m * 0.32), n, m - round(m * 0.32), n / 22 * 0.8)])


def battfill(n):
    m, t, body = 2 * round(n / 4), max(1, round(n / 16)), n - max(2, round(n / 11))
    g = t + max(1, round(n / 22))
    im = np.zeros((m, n))
    im[g:m - g, g:g + round((body - 2 * g) * 0.82)] = 1
    return im


def pause(n):
    im = np.zeros((n, n))
    w, g = max(2, round(n * 0.18)), max(2, round(n * 0.2))
    g += (n - g) % 2
    x, t = (n - g) // 2 - w, round(n * 0.22)
    im[t:n - t, x:x + w] = 1
    im[t:n - t, n - x - w:n - x] = 1
    if w >= 4:
        for yy in (t, n - t - 1):
            for xx in (x, x + w - 1, n - x - w, n - x - 1):
                im[yy, xx] = 0.4
    return im


def cap(n):
    """The driver's cap, the same on both sides."""
    def big(points):
        return [((x - 32) * 1.3 + 32, (y - 31.3) * 1.3 + 32) for x, y in points]

    half = [(32, 22.6), (37.6, 23.5), (42.2, 26.0), (43.4, 28.6), (41.8, 31.0), (40.6, 32.0)]
    side = []
    for i in range(len(half) - 1):
        p0, p1, p2, p3 = (np.array(half[min(len(half) - 1, i + o)] if i + o >= 0 else (64 - half[1][0], half[1][1]), float)
                          for o in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, 12, endpoint=False):
            side.append(tuple(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                     + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    side.append(half[-1])
    visor = [(22.8, 37.4)] + [(32 - 9.2 * math.cos(math.pi * t), 37.4 + 3.8 * math.sin(math.pi * t) ** 0.8)
                              for t in np.linspace(0.02, 0.98, 24)] + [(41.2, 37.4)]
    return shapes(n, n, 64, [("poly", big(side + [(64 - x, y) for x, y in reversed(side)])),
                             ("poly", big([(23.6, 33.2), (40.4, 33.2), (40.4, 36.2), (23.6, 36.2)])), ("poly", big(visor))])


def hoop(n):
    """A whole thin ring, for a small round choice."""
    t = max(1.0, n * 1.5 / 24)
    x, y = grid(n)
    d = np.hypot(x - n / 2, y - n / 2) - n / 2
    return np.clip(cov(d) - cov(d + t), 0, 1)


_lines = {"back": ([(20.3, 7.2), (11.8, 16), (20.3, 24.8)], 4.6), "next": ([(11.7, 7.2), (20.2, 16), (11.7, 24.8)], 4.6),
          "chev": ([(11.5, 7), (20.5, 16), (11.5, 25)], 3.6)}
_small = list(range(6, 25)) + list(range(26, 41, 2)) + list(range(44, 61, 4))
_wide = list(range(10, 84, 2))
GLYPH = {name: (_small, lambda n, v=v: shapes(n, n, 32, [("line",) + v])) for name, v in _lines.items()}
GLYPH.update({
    "close": (_small, lambda n: shapes(n, n, 32, [("line", [(6, 6), (26, 26)], 5), ("line", [(26, 6), (6, 26)], 5)])),
    "play": (_small, lambda n: shapes(n, n, 32, [("poly", [(11, 8), (24, 16), (11, 24)]),
                                                 ("line", [(11, 8), (24, 16), (11, 24), (11, 8)], 3)])),
    "pause": (_small, pause), "signal": (_wide, signal), "battery": (_wide, battery), "battfill": (_wide, battfill),
    "cap": ([n for n in _small if n >= 16] + list(range(64, 117, 4)), cap),
    "dot": (list(range(4, 109, 2)), disc), "hoop": (list(range(16, 50, 2)) + [54, 58, 62, 68], hoop),
})


def media_tool():
    """tools/make_media.py: it holds the outlines of Wuber's badges, ranks and medals."""
    def load():
        spec = importlib.util.spec_from_file_location("make_media", os.path.join(HERE, "..", "make_media.py"))
        tool = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(tool)
        return tool
    return kept("media", load)


def mark_paths():
    """The sign on every badge, rank and medal: name -> (filled outline, drawn line, how thick), on a grid of 24."""
    m = media_tool()
    out = {name: (path, "", 0) for name, path in m.PG.items()}
    out.update({name: ("", path, m.CHEVRON_STROKE if name.startswith("chevron") else 2.2) for name, path in m.PS.items()})
    out["shades"] = (m.BALLER_SHADES_GLYPH, "", 0)
    return out


def mark(name, n):
    """A badge's sign, white, n pixels wide; its own grid of 24 fills the picture."""
    fill, line, width = mark_paths()[name]
    tool, m = media_tool(), n * FINE
    im = tool.glyph_mask(m, fill, "", (0, 0, m))
    for points, closed in tool.svg_subpaths(line):
        p = [(x * m / 24, y * m / 24) for x, y in points]
        stroke(ImageDraw.Draw(im), p + p[:1] if closed else p, width * m / 24)
    return average(np.asarray(im) / 255.0, FINE)


# ---------------------------------------------------------------------------
# The whole set
# ---------------------------------------------------------------------------

def sheet_items():
    """What lies on each sheet: name -> [(key, picture)]. A key is (kind, size)."""
    white = [(("white", 16), np.ones((16, 16)))]

    def rings(*thick):
        return [(("edge%d" % t, r), edge(r, t)) for t in thick for r in EDGE[t]]

    return {
        "corner": lambda: white + [(("corner", r), corner(r)) for r in CORNER],
        "edge": lambda: rings(1, 2) + [(("lip", r), lip(r)) for r in LIP],
        "edge_thick": lambda: rings(3, 4),
        "glyph": lambda: [((kind, n), draw(n)) for kind, (sizes, draw) in GLYPH.items() for n in sizes],
        "mark": lambda: [((name, n), mark(name, n)) for name in mark_paths() for n in MARK_SIZES],
        "mark_big": lambda: [((name, MARK_BIG), mark(name, MARK_BIG)) for name in mark_paths()],
    }


def sheet(name):
    return kept("sheet " + name, lambda: pack(sheet_items()[name]()))


def pictures():
    """Every picture of the set: file name -> a function that gives (alpha, rgb or None)."""
    out = {name: (lambda name=name: (sheet(name)[0], None)) for name in sheet_items()}
    for name, sizes in LADDER.items():
        draw = {"disc": disc, "runes": runes}.get(name) or (lambda n, name=name: swirl(name, n))
        for n in sizes:
            out["%s_%d" % (name, n)] = lambda n=n, draw=draw: (centred(draw(n), pow2(n)), None)
    for frac, size in HOLES:
        out["hole_%d_%d" % (round(frac * 1000), size)] = lambda frac=frac, size=size: (hole(frac, size), None)
    for kind in ("fall", "glow", "spark"):
        out[kind] = lambda kind=kind: (light(kind), None)
    for kind in ("wave", "vig", "discglow"):
        out[kind] = lambda kind=kind: (portal_light(kind), None)
    for name, draw in (("shadow", shadow), ("fade", fade), ("grain", grain), ("runes_glow", runes_glow), ("sweep", sweep),
                       ("dust", lambda: swirl("dust", 512))):
        out[name] = lambda draw=draw: (draw(), None)
    for theme in THEMES:
        for i in (1, 2, 3):
            name = "%s_%d" % (theme, i)
            out["layer_" + name] = lambda name=name: (layer(name)[0], None)
            if name in OWN_COLOURS:
                out["layer_%s_own" % name] = lambda name=name: layer(name)
    return out


def lua_table():
    """Sizes and places for the Lua side. Places are short strings, one per kind, so they cost nothing until one is read."""
    def flat(pairs):
        return "{ %s }" % ", ".join("%g" % v for p in pairs for v in p)

    out = ["{"]
    for name, sizes in LADDER.items():
        out.append("\t%s = %s, -- content, picture" % (name, flat((n, pow2(n)) for n in sizes)))
    out.append("\thole = %s, -- how much of the picture is hole, picture" % flat(HOLES))
    out.append("\tsheet = 1024,")
    for name in sheet_items():
        items, at = sheet_items()[name](), sheet(name)[1]
        kinds = {}
        for (kind, n), a in items:
            kinds.setdefault(kind, []).append((n, at[(kind, n)], a.shape))
        out.append("\t-- %s: size=x,y%s" % (name, "" if name != "glyph" else " and ,wide,tall where it is not square"))
        for kind, rows in kinds.items():
            text = " ".join("%d=%d,%d%s" % (n, x, y, ",%d,%d" % (w, h) if name == "glyph" and (w, h) != (n, n) else "")
                            for n, (x, y), (h, w) in rows)
            out.append('\t%s = "%s",' % (kind if name not in ("mark", "mark_big") else "%s_%s" % (name, kind), text))
    out.append("\t-- the moving layers: file, then the colour to multiply it by, then the cover at its strongest spot")
    out.append("\tlayer = {")
    for theme in THEMES:
        for i in (1, 2, 3):
            name = "%s_%d" % (theme, i)
            alpha, rgb = layer(name)
            top = np.unravel_index(np.argmax(alpha), alpha.shape)
            own = name in OWN_COLOURS
            c, spot = (np.ones(3), rgb[top]) if own else (tint(alpha, rgb),) * 2
            out.append('\t\t%s = { "layer_%s%s", %s, spot = { %s } },' % (
                name, name, "_own" if own else "", ", ".join("%.3f" % v for v in c),
                ", ".join("%.3f" % v for v in (*spot, alpha.max()))))
    return "\n".join(out + ["\t},", "}"]) + "\n"


def main(argv=None):
    ap = argparse.ArgumentParser(description="Draws the shared pictures of version 3.")
    ap.add_argument("--only", default="", help="only the pictures whose name starts with this")
    ap.add_argument("--out", default=OUT, help="another folder to write to")
    ap.add_argument("--lua", metavar="FILE", help="write the table of sizes and places here, and no picture")
    args = ap.parse_args(argv)
    if args.lua:
        with open(args.lua, "w", encoding="utf-8", newline="\n") as f:
            f.write("return " + lua_table())
        return 0
    os.makedirs(args.out, exist_ok=True)
    total = count = 0
    for name, draw in pictures().items():
        if not name.startswith(args.only):
            continue
        data = tga(*draw())
        with open(os.path.join(args.out, name + ".tga"), "wb") as f:
            f.write(data)
        total, count = total + len(data), count + 1
    print("%d pictures, %.1f MB" % (count, total / 1048576))
    return 0


if __name__ == "__main__":
    sys.exit(main())
