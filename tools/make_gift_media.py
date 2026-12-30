#!/usr/bin/env python3
"""Wuber 3.0.0: the pictures of a gifted ride (Wuber/UI/Gift.lua): a wrapped present in parts, and wrapping paper for a card.

    python tools/make_gift_media.py [--preview PNG]

Everything is drawn here, from sums; nothing is loaded.
  fx/gift.tga   512 x 512, colour, BLEND: the parts of the present, each in the place it has when it is shut (CELLS below)
  fx/wrap.tga   512 x 512, colour, BLEND: the paper round a card, torn down the middle: its left piece over its right piece
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_media as mm

SS = 5  # drawn this many times larger, then brought down
# name -> x, y, w, h in gift.tga (the same numbers stand in Wuber/UI/Gift.lua)
CELLS = {"body": (0, 0, 256, 224), "lid": (256, 0, 256, 128), "bow": (256, 128, 256, 160), "fan": (0, 224, 256, 288),
         "curl1": (256, 288, 64, 64), "curl2": (320, 288, 64, 64), "slip1": (384, 288, 64, 64), "slip2": (448, 288, 64, 64),
         "coin": (256, 352, 96, 96), "spool": (352, 352, 160, 96), "tail": (256, 448, 96, 64)}

VIOLET = {"left": ((158, 108, 255), (104, 56, 214)), "right": ((112, 62, 220), (66, 30, 150)), "top": ((196, 156, 255), (150, 100, 250))}
GOLD = {"left": ((255, 226, 128), (240, 172, 44)), "right": ((236, 176, 58), (196, 122, 22)), "top": ((255, 240, 176), (255, 208, 92))}


def big(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def pts(p):
    return [(x * SS, y * SS) for x, y in p]


def mask(size, poly, soft=0.0, rnd=0.0):
    """a polygon as a mask, its corners rounded by rnd"""
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(pts(poly), fill=255)
    if rnd:
        m = m.filter(ImageFilter.GaussianBlur(rnd * SS)).point(lambda v: 255 if v > 128 else 0)
    if soft:
        m = m.filter(ImageFilter.GaussianBlur(soft * SS))
    return m


def ramp(size, y0, y1, top, low):
    """a colour that goes from top to low between the heights y0 and y1"""
    h = size[1]
    k = np.clip((np.arange(h) / SS - y0) / max(1e-6, y1 - y0), 0, 1)[:, None]
    a = np.array(top)[None] * (1 - k) + np.array(low)[None] * k
    return Image.fromarray(np.repeat(np.concatenate([a, np.full((h, 1), 255)], 1)[:, None, :], size[0], 1).round().astype(np.uint8), "RGBA")


def lay(img, m, fill, alpha=1.0):
    """fill (a colour or a picture) through the mask m"""
    if isinstance(fill, tuple):
        fill = Image.new("RGBA", img.size, fill[:3] + (255,))
    if alpha < 1:
        m = m.point(lambda v: int(v * alpha + 0.5))
    f = fill.copy()
    f.putalpha(ImageChops.multiply(f.getchannel("A"), m))
    img.alpha_composite(f)


def small(img, w, h):
    """brought down with the colour of the seen pixels, so no dark rim comes in"""
    a = np.asarray(img).astype(np.float64)
    al = a[..., 3:] / 255.0
    pre = [Image.fromarray((a[..., i] * al[..., 0]).astype(np.float32), "F").resize((w, h), Image.BOX) for i in range(3)]
    sa = np.asarray(Image.fromarray(al[..., 0].astype(np.float32), "F").resize((w, h), Image.BOX))
    rgb = np.stack([np.asarray(p) for p in pre], -1) / np.maximum(sa, 1e-4)[..., None]
    out = np.concatenate([np.clip(rgb, 0, 255), np.clip(sa * 255, 0, 255)[..., None]], -1).round().astype(np.uint8)
    return mm.bleed(Image.fromarray(out, "RGBA"))


def lerp(p, q, k):
    return p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k


def star4(d, x, y, r, fill):
    d.polygon(pts([(x, y - r), (x + r * 0.2, y - r * 0.2), (x + r, y), (x + r * 0.2, y + r * 0.2), (x, y + r), (x - r * 0.2, y + r * 0.2), (x - r, y), (x - r * 0.2, y - r * 0.2)]), fill=fill)


def face(img, side, a, b, high, seed, rnd=2.0, stars=True, band=(0.39, 0.61)):
    """one upright side of the present: from a to b along its upper edge, high units tall, with its ribbon"""
    quad = [a, b, (b[0], b[1] + high), (a[0], a[1] + high)]
    y0, y1 = min(a[1], b[1]), max(a[1], b[1]) + high
    whole = mask(img.size, quad, rnd=rnd)
    lay(img, whole, ramp(img.size, y0, y1, *VIOLET[side]))
    if stars:  # Wuber's little four-pointed stars, printed on the paper
        pr = Image.new("L", img.size, 0)
        d = ImageDraw.Draw(pr)
        for i in range(5):
            for j in range(5):
                k = 0.06 + i * 0.22 + (j % 2) * 0.11
                x, y = lerp(a, b, k)
                star4(d, x, y + 10 + j * 23 + seed, 5.2 if (i + j) % 2 else 3.4, 255)
        lay(img, ImageChops.multiply(pr, whole), (226, 204, 255), 0.42)
    p, q = lerp(a, b, band[0]), lerp(a, b, band[1])
    rib = mask(img.size, [p, q, (q[0], q[1] + high), (p[0], p[1] + high)])
    # (a soft shade of the ribbon on the paper)
    lay(img, ImageChops.multiply(rib.filter(ImageFilter.GaussianBlur(3 * SS)), whole), (40, 12, 96), 0.55)
    lay(img, ImageChops.multiply(rib, whole), ramp(img.size, y0, y1, *GOLD[side]))
    for k, tone, al in ((0.12, (255, 250, 214), 0.75), (0.88, (150, 84, 10), 0.45)):
        u, v = lerp(p, q, k - 0.05), lerp(p, q, k + 0.05)
        lay(img, ImageChops.multiply(mask(img.size, [u, v, (v[0], v[1] + high), (u[0], u[1] + high)]), whole), tone, al)
    return whole


def box_points(cx, y, half, deep):
    """left, front, right, back corner of a flat lid seen from a little above"""
    return (cx - half, y), (cx, y + deep), (cx + half, y), (cx, y - deep)


def body():
    w, h = CELLS["body"][2:]
    img = big(w, h)
    L, F, R, B = box_points(128, 52, 92, 34)
    high = 118
    # the foot's shade on what it stands on
    lay(img, mask(img.size, [(L[0] + 6, L[1] + high), (128, F[1] + high + 5), (R[0] - 6, R[1] + high), (128, F[1] + high - 30)], soft=5), (6, 2, 20), 0.6)
    lay(img, mask(img.size, [L, B, R, F], rnd=1.0), ramp(img.size, B[1], F[1], (255, 252, 226), (255, 196, 70)))  # (the light in it, seen when the lid is off)
    face(img, "left", L, F, high, 6)
    face(img, "right", F, R, high, 12)
    edge = mask(img.size, [(F[0] - 0.9, F[1]), (F[0] + 0.9, F[1]), (F[0] + 0.9, F[1] + high - 2), (F[0] - 0.9, F[1] + high - 2)], soft=0.5)
    lay(img, edge, (232, 212, 255), 0.65)
    # what the lid's rim throws on the sides
    for a, b in ((L, F), (F, R)):
        rim = mask(img.size, [a, b, (b[0], b[1] + 26), (a[0], a[1] + 26)], soft=7)
        rim = ImageChops.multiply(rim, img.getchannel("A").point(lambda v: 255 if v > 250 else 0))
        cut = mask(img.size, [a, b, (b[0], b[1] + high), (a[0], a[1] + high)])
        lay(img, ImageChops.multiply(rim, cut), (24, 6, 66), 0.3)
    return small(img, w, h)


def lid():
    w, h = CELLS["lid"][2:]
    img = big(w, h)
    L, F, R, B = box_points(128, 42, 100, 37)
    high = 34
    face(img, "left", L, F, high, 0, stars=False, band=(0.395, 0.605))
    face(img, "right", F, R, high, 0, stars=False, band=(0.395, 0.605))
    top = mask(img.size, [L, B, R, F], rnd=1.6)
    lay(img, top, ramp(img.size, B[1], F[1], *VIOLET["top"]))
    for (a, b), (c, d) in (((L, F), (B, R)), ((L, B), (F, R))):
        band = [lerp(a, b, 0.4), lerp(a, b, 0.6), lerp(c, d, 0.6), lerp(c, d, 0.4)]
        m = mask(img.size, band)
        lay(img, ImageChops.multiply(m.filter(ImageFilter.GaussianBlur(2.5 * SS)), top), (60, 20, 130), 0.4)
        lay(img, ImageChops.multiply(m, top), ramp(img.size, B[1], F[1], *GOLD["top"]))
    d = ImageDraw.Draw(img)
    for a, b in ((L, F), (F, R)):  # the light on the upper edge
        d.line(pts([lerp(a, b, 0.03), lerp(a, b, 0.97)]), fill=(255, 246, 255, 210), width=int(1.6 * SS))
    d.line(pts([(128, F[1]), (128, F[1] + high - 3)]), fill=(240, 226, 255, 150), width=int(1.4 * SS))
    return small(img, w, h)


def bez(p0, p1, p2, p3, n=40):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * e for a, b, c, e in zip(p0, p1, p2, p3)))
    return out


def flip(p, cx=128):
    return [(2 * cx - x, y) for x, y in p]


def bow():
    w, h = CELLS["bow"][2:]
    img = big(w, h)
    k = (128, 104)
    tail = bez(k, (112, 112), (92, 130), (62, 142)) + [(72, 149), (70, 158)] + bez((70, 158), (102, 146), (124, 128), (134, 110))
    loop = bez(k, (112, 60), (74, 14), (38, 24)) + bez((38, 24), (4, 36), (20, 92), (60, 104)) + bez((60, 104), (86, 112), (110, 112), k)
    hole = bez((104, 92), (88, 66), (66, 42), (46, 46)) + bez((46, 46), (28, 52), (40, 82), (66, 92)) + bez((66, 92), (80, 97), (96, 97), (104, 92))
    fold = bez((118, 98), (96, 72), (78, 40), (44, 32)) + bez((44, 32), (76, 46), (92, 74), (118, 98))
    for side in ("left", "right"):
        f = flip if side == "right" else (lambda p: p)
        m = mask(img.size, f(tail), rnd=1.0)
        lay(img, m, ramp(img.size, 104, 158, *(GOLD["right"] if side == "left" else ((226, 160, 44), (176, 104, 16)))))
    for side in ("left", "right"):
        f = flip if side == "right" else (lambda p: p)
        m = mask(img.size, f(loop), rnd=1.6)
        lay(img, m.filter(ImageFilter.GaussianBlur(3 * SS)), (60, 24, 4), 0.35)
        lay(img, m, ramp(img.size, 18, 112, (255, 238, 160), (236, 164, 40)))
        hm = mask(img.size, f(hole), rnd=1.2)
        lay(img, hm, ramp(img.size, 40, 98, (150, 78, 10), (214, 136, 28)))
        lay(img, ImageChops.multiply(mask(img.size, f(fold), soft=1.2), m), (255, 252, 226), 0.95)
        # where the loop goes into the knot it is gathered and darker
        lay(img, ImageChops.multiply(mask(img.size, f([(104, 84), (150, 84), (150, 122), (104, 122)]), soft=7), m), (150, 80, 8), 0.55)
    kn = Image.new("L", img.size, 0)
    ImageDraw.Draw(kn).rounded_rectangle([108 * SS, 86 * SS, 148 * SS, 122 * SS], radius=13 * SS, fill=255)
    lay(img, kn.filter(ImageFilter.GaussianBlur(3 * SS)), (70, 30, 4), 0.5)
    lay(img, kn, ramp(img.size, 86, 122, (255, 244, 178), (238, 168, 44)))
    lay(img, ImageChops.multiply(mask(img.size, [(114, 90), (134, 90), (128, 100), (116, 101)], soft=1.6), kn), (255, 255, 240), 0.9)
    return small(img, w, h)


def fan():
    """light that comes out of the open box: rays that widen upwards, white"""
    w, h = CELLS["fan"][2:]
    yy, xx = np.mgrid[0:h * 2, 0:w * 2] / 2.0
    x, y = xx - 128, (h - 6) - yy
    ang = np.arctan2(x, np.maximum(y, 0.01) + 74)  # (the rays start under the box's edge, so they are as wide as the opening)
    r = np.hypot(x, np.maximum(y, 0)) / (h - 10)
    v = np.zeros_like(x)
    rnd = np.random.RandomState(5)
    for i in range(15):
        c, wide, s = rnd.uniform(-0.46, 0.46), rnd.uniform(0.012, 0.05), rnd.uniform(0.35, 0.95)
        v += s * np.exp(-((ang - c) / wide) ** 2)
    v = v * 0.62 + 0.42 * np.exp(-(ang / 0.3) ** 2)
    v *= np.clip(1 - r, 0, 1) ** 1.25 * np.clip((0.56 - np.abs(ang)) / 0.16, 0, 1) * np.clip(y / 5, 0, 1)
    edge = np.clip((126 - np.abs(x)) / 14, 0, 1) * np.clip(yy / 14, 0, 1)
    a = np.clip(v * edge, 0, 1) * 255
    al = Image.fromarray(a.astype(np.uint8), "L").resize((w, h), Image.BOX)
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    img.putalpha(al)
    return img


def curl(tones):
    """a curl of ribbon"""
    img = big(64, 64)
    front, back = tones
    run = [(8 + i * 48 / 60.0, 32 + 13 * math.sin(i / 60.0 * math.pi * 3.0)) for i in range(61)]
    for i in range(60):
        (x0, y0), (x1, y1) = run[i], run[i + 1]
        slope = math.cos(i / 60.0 * math.pi * 3.0)
        t = 7.0 * (0.35 + 0.65 * abs(slope))
        ImageDraw.Draw(img).polygon(pts([(x0, y0 - t), (x1 + 0.4, y1 - t), (x1 + 0.4, y1 + t), (x0, y0 + t)]), fill=(front if slope > 0 else back) + (255,))
    return small(img, 64, 64)


def slip(top, low):
    img = big(64, 64)
    m = mask(img.size, [(16, 24), (46, 16), (50, 40), (20, 48)], rnd=1.5)
    lay(img, m, ramp(img.size, 16, 48, top, low))
    lay(img, ImageChops.multiply(mask(img.size, [(16, 24), (46, 16), (47, 22), (17, 30)], soft=1), m), (255, 255, 255), 0.5)
    return small(img, 64, 64)


def coin():
    img = big(96, 96)
    d = ImageDraw.Draw(img)

    def disc(r, fill, dy=0.0):
        m = Image.new("L", img.size, 0)
        ImageDraw.Draw(m).ellipse([(48 - r) * SS, (48 - r + dy) * SS, (48 + r) * SS, (48 + r + dy) * SS], fill=255)
        lay(img, m, fill)
    disc(41, (150, 86, 10), 2.5)
    disc(41, ramp(img.size, 7, 89, (255, 232, 140), (226, 150, 30)))
    disc(34, ramp(img.size, 14, 82, (214, 136, 24), (255, 216, 104)))
    disc(32, ramp(img.size, 16, 80, (255, 214, 98), (240, 170, 44)))
    star4(d, 48, 49.5, 22, (176, 104, 14, 255))
    star4(d, 48, 48, 22, (255, 250, 220, 255))
    return small(img, 96, 96)


def tail():
    """the left end of a ribbon that lies behind it: cut like a flag's, in its shade"""
    img = big(96, 64)
    m = mask(img.size, [(4, 8), (92, 8), (92, 56), (4, 56), (24, 32)])
    lay(img, m, ramp(img.size, 8, 56, (226, 158, 44), (178, 106, 18)))
    for y, tone, al in ((12, (255, 232, 150), 0.7), (50, (120, 62, 6), 0.45)):
        lay(img, ImageChops.multiply(mask(img.size, [(0, y), (96, y), (96, y + 3), (0, y + 3)]), m), tone, al)
    lay(img, ImageChops.multiply(mask(img.size, [(66, 0), (100, 0), (100, 64), (66, 64)], soft=8), m), (70, 30, 0), 0.6)  # (the ribbon's own shadow on it)
    return small(img, 96, 64)


def spool():
    """a length of ribbon, flat: it lies across a card"""
    img = big(160, 96)
    m = mask(img.size, [(3, 24), (157, 24), (157, 72), (3, 72)])
    lay(img, m, ramp(img.size, 24, 72, (255, 232, 142), (236, 166, 40)))
    for y, tone, al in ((28, (255, 252, 220), 0.8), (66, (150, 84, 10), 0.45)):
        lay(img, mask(img.size, [(3, y), (157, y), (157, y + 3), (3, y + 3)]), tone, al)
    return small(img, 160, 96)


def gift():
    out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    made = {"body": body, "lid": lid, "bow": bow, "fan": fan, "curl1": lambda: curl(((255, 210, 92), (196, 124, 22))),
            "curl2": lambda: curl(((176, 128, 255), (96, 50, 200))), "slip1": lambda: slip((255, 236, 156), (240, 172, 46)),
            "slip2": lambda: slip((206, 172, 255), (130, 80, 240)), "coin": coin, "spool": spool, "tail": tail}
    for name, (x, y, w, h) in CELLS.items():
        img = made[name]()
        # (two clear pixels round each part: the game reads between neighbours)
        clear = Image.new("L", (w, h), 0)
        ImageDraw.Draw(clear).rectangle((2, 2, w - 3, h - 3), fill=255)
        img.putalpha(ImageChops.multiply(img.getchannel("A"), clear))
        out.paste(img, (x, y))
    return out


# ---- the paper round a card -------------------------------------------------

def tear(h, seed=3):
    """where the paper tears: x for each height"""
    rnd = np.random.RandomState(seed)
    ys, xs = [0.0], [256 + rnd.uniform(-8, 8)]
    side = 1
    while ys[-1] < h:
        ys.append(ys[-1] + rnd.uniform(9, 22))
        xs.append(256 + side * rnd.uniform(5, 20))
        side = -side
    return ys, xs


def wrap():
    W, H = 512, 256
    img = big(W, H)
    whole = Image.new("L", img.size, 0)
    ImageDraw.Draw(whole).rounded_rectangle([3 * SS, 3 * SS, (W - 3) * SS - 1, (H - 3) * SS - 1], radius=26 * SS, fill=255)
    lay(img, whole, ramp(img.size, 0, H, (150, 98, 252), (78, 36, 172)))
    pr = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(pr)
    for j in range(7):
        for i in range(12):
            star4(d, 22 + i * 44 + (j % 2) * 22, 22 + j * 36, 9 if (i + j) % 2 else 6, 255)
    lay(img, ImageChops.multiply(pr, whole), (226, 204, 255), 0.4)
    # folds in the paper: broad soft light from the upper left
    for x, al in ((70, 0.20), (190, 0.12), (330, 0.18), (450, 0.10)):
        lay(img, ImageChops.multiply(mask(img.size, [(x, 0), (x + 34, 0), (x - 26, H), (x - 60, H)], soft=9), whole), (255, 240, 255), al)
    # the ribbon that runs along the card
    rib = mask(img.size, [(0, 106), (W, 106), (W, 150), (0, 150)])
    lay(img, ImageChops.multiply(rib.filter(ImageFilter.GaussianBlur(5 * SS)), whole), (40, 12, 96), 0.55)
    lay(img, ImageChops.multiply(rib, whole), ramp(img.size, 106, 150, (255, 230, 138), (238, 168, 42)))
    lay(img, ImageChops.multiply(mask(img.size, [(0, 110), (W, 110), (W, 113), (0, 113)]), whole), (255, 252, 220), 0.8)
    lay(img, ImageChops.multiply(mask(img.size, [(0, 144), (W, 144), (W, 147), (0, 147)]), whole), (150, 84, 10), 0.45)
    # a thin light round the edge
    inner = Image.new("L", img.size, 0)
    ImageDraw.Draw(inner).rounded_rectangle([5 * SS, 5 * SS, (W - 5) * SS - 1, (H - 5) * SS - 1], radius=24 * SS, fill=255)
    lay(img, ImageChops.subtract(whole, inner), (222, 196, 255), 0.7)
    ys, xs = tear(H)
    line = list(zip(xs, ys))
    out = Image.new("RGBA", (W, 2 * H), (0, 0, 0, 0))
    for n, (end, off) in enumerate((((-10, H + 40), 5), ((W + 10, H + 40), -5))):
        far = end[0]
        poly = line + [(far, line[-1][1]), (far, -5)]
        cut = mask(img.size, poly)
        # the torn edge shows the paper's white inside
        inside = mask(img.size, [(x - off, y) for x, y in line] + [(far, line[-1][1]), (far, -5)])
        piece = img.copy()
        lay(piece, ImageChops.subtract(whole, inside), (246, 236, 255), 0.95)
        piece.putalpha(ImageChops.multiply(piece.getchannel("A"), cut))
        out.paste(small(piece, W, H), (0, n * H))
    return out


TEXTURES = [("fx/gift", gift), ("fx/wrap", wrap)]


def main(argv):
    seen = []
    for name, fn in TEXTURES:
        img = fn().convert("RGBA")
        mm.write_tga(img, os.path.join(mm.OUT, name + ".tga"))
        print(mm.check(name, img))
        seen.append(img)
    if argv[:1] == ["--preview"]:
        sheet = Image.new("RGBA", (1560, 1040), (30, 24, 52, 255))
        ImageDraw.Draw(sheet).rectangle((0, 520, 1560, 1040), fill=(226, 232, 242, 255))
        for row in (0, 520):
            for i, img in enumerate(seen):
                sheet.alpha_composite(img, (4 + i * 520, 4 + row))
            shut = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
            for part, at in (("body", (128, 180)), ("lid", (128, 180)), ("bow", (128, 110))):
                x, y, w, h = CELLS[part]
                shut.alpha_composite(seen[0].crop((x, y, x + w, y + h)), at)
            sheet.alpha_composite(shut, (1040, row))
        sheet.save(argv[1])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
