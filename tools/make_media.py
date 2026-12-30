#!/usr/bin/env python3
"""Wuber: builds every texture in Wuber/Media as a 32-bit uncompressed TGA.

All art is original and drawn here from simple shapes. Shapes are white on transparent so
the addon tints them with SetVertexColor; a few (the icons, the map backdrops) carry their
own colours. Everything is drawn 8x larger and scaled down, so the edges are smooth.

    python3 tools/make_media.py          # writes Wuber/Media/*.tga and checks each one
    python3 tools/make_media.py --emblem-preview tools/emblems_phone_preview.png
                                         # the flat phone emblems at their in-game sizes (a picture for people)
    python3 tools/make_media.py --flatfx-preview tools/flat_effects_preview.png
                                         # the flat effects (portal mark, arrival, milestone, paid, coin), likewise
    python3 tools/make_media.py --crown-gold [--big] [--rerender] [--frames DIR] [--preview PNG]
                                         # Media/fx/crown_gold.tga: the founder's crown in gold (the gold rank look); --big:
                                         # Media/fx/crown_gold_big.tga, the celebration's crown at 96 px a cell. Needs
                                         # Blender for its frames (tools/fx/crown_blend.py, variant "gold")
    python tools/make_media.py --gold-marks [--preview PNG]
                                         # the gold rank's flat marks in gold: Media/portal_gold.tga (the map pin's mark),
                                         # Media/fx/milestone_gold.tga (the milestone pop) and Media/fx/marks_gold.tga
                                         # (the badges, the rank medals and the milestone tile)
    python tools/make_media.py --glowup [--preview PNG]
                                         # 2.9.0 GLOW UP: Media/fx/glow_ui.tga, the screens' 256 x 64 atlas (cells: GLOW_CELLS)
"""
import math
import os
import random
import re
import struct
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Wuber", "Media")
SS = 8  # supersampling factor

FONT_DIRS = ["/usr/share/fonts/truetype/google-fonts", "/usr/share/fonts/opentype/inter", "/usr/share/fonts/truetype/dejavu"]
BOLD_FONTS = ["Poppins-Bold.ttf", "Inter-ExtraBold.otf", "Inter-Bold.otf", "DejaVuSans-Bold.ttf"]
BRAND = os.path.join(HERE, "..", "brand")
POPPINS_DIR = "/usr/share/fonts/truetype/google-fonts"
POPPINS = ["Poppins-Regular.ttf", "Poppins-Medium.ttf", "Poppins-Bold.ttf"]
OFL_SOURCES = [
    "/root/.rustup/toolchains/stable-x86_64-unknown-linux-gnu/share/doc/rust/licenses/OFL-1.1.txt",
    "/usr/share/common-licenses/OFL-1.1",
]


def bold_font(px):
    for d in FONT_DIRS:
        for name in BOLD_FONTS:
            p = os.path.join(d, name)
            if os.path.exists(p):
                return ImageFont.truetype(p, px)
    return ImageFont.load_default()


# ---------------------------------------------------------------------------
# Writing and checking
# ---------------------------------------------------------------------------

def write_tga(img, path):
    """Uncompressed true-colour TGA, 32 bits, 8 alpha bits, rows stored bottom-up."""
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


def pow2(n):
    return n > 0 and (n & (n - 1)) == 0


def check(name, img):
    path = os.path.join(OUT, name + ".tga")
    back = Image.open(path)
    back.load()
    assert back.format == "TGA", name
    assert back.mode == "RGBA", (name, back.mode)
    assert back.size == img.size, (name, back.size)
    assert pow2(back.size[0]) and pow2(back.size[1]), (name, back.size)
    with open(path, "rb") as f:
        head = f.read(18)
    assert head[2] == 2 and head[16] == 32, (name, "not uncompressed 32-bit")
    diff = ImageChops.difference(back.convert("RGBA"), img.convert("RGBA")).getbbox()
    assert diff is None, (name, "pixels differ after reload", diff)
    alpha = back.getchannel("A")
    lo, hi = alpha.getextrema()
    return "%-14s %4dx%-4d alpha %3d..%3d  %6d bytes" % (name, back.size[0], back.size[1], lo, hi, os.path.getsize(path))


# ---------------------------------------------------------------------------
# Drawing helpers (work at SS x size, then scale down)
# ---------------------------------------------------------------------------

def canvas(w, h):
    """A big alpha mask to draw on."""
    return Image.new("L", (w * SS, h * SS), 0)


def finish(mask, w, h, blur=0.0):
    """Scale the mask down; return white with that alpha."""
    small = mask.resize((w, h), Image.LANCZOS) if SS > 1 else mask
    if blur:
        small = small.filter(ImageFilter.GaussianBlur(blur))
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    img.putalpha(small)
    return img


def S(v):
    return v * SS


def disc(d, cx, cy, r, fill=255):
    d.ellipse([S(cx - r), S(cy - r), S(cx + r), S(cy + r)], fill=fill)


def thick_line(d, pts, width, fill=255):
    """A polyline with round joins and caps."""
    sp = [(S(x), S(y)) for x, y in pts]
    d.line(sp, fill=fill, width=int(S(width)), joint="curve")
    for x, y in pts:
        disc(d, x, y, width / 2.0, fill)


def star_points(cx, cy, r_out, r_in, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.radians(rot + i * 180.0 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# ---------------------------------------------------------------------------
# The textures
# ---------------------------------------------------------------------------

def rounded():
    """64x64, corner radius 16: a 9-slice source (corners 0..0.25 and 0.75..1)."""
    m = canvas(64, 64)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S(64) - 1, S(64) - 1], radius=S(16), fill=255)
    return finish(m, 64, 64)


def rounded_edge():
    """64x64, corner radius 16: the outline of rounded() only, one texel wide (2.6.0 flat cards: a 1 px edge that
    stays a ring on a see-through card; the same 9-slice corners as rounded())."""
    m = canvas(64, 64)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S(64) - 1, S(64) - 1], radius=S(16), outline=255, width=S(1))
    return finish(m, 64, 64)


def pill():
    """64x32 with fully round ends: a 3-slice source (caps 0..0.25 and 0.75..1)."""
    m = canvas(64, 32)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S(64) - 1, S(32) - 1], radius=S(16), fill=255)
    return finish(m, 64, 32)


def shadow():
    """64x64 soft shadow of a rounded rect: 9-slice, corners are the four quarters."""
    m = canvas(64, 64)
    ImageDraw.Draw(m).rounded_rectangle([S(18), S(18), S(46), S(46)], radius=S(10), fill=255)
    img = finish(m, 64, 64)
    a = img.getchannel("A").filter(ImageFilter.GaussianBlur(6))
    # the blur leaves the middle a little weak; lift it so the shadow reads under a card
    a = a.point(lambda v: min(255, int(v * 1.25)))
    img.putalpha(a)
    return img


def circle():
    m = canvas(64, 64)
    disc(ImageDraw.Draw(m), 32, 32, 31.5)
    return finish(m, 64, 64)


def ring(size=64, stroke=5.0, blur=0.0):
    m = canvas(size, size)
    d = ImageDraw.Draw(m)
    c = size / 2.0
    disc(d, c, c, c - 0.5)
    disc(d, c, c, c - 0.5 - stroke, 0)
    return finish(m, size, size, blur)


def glow():
    """64x64 soft round glow (for dots and halos)."""
    img = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    a = Image.new("L", (64, 64), 0)
    px = a.load()
    for y in range(64):
        for x in range(64):
            r = math.hypot(x + 0.5 - 32, y + 0.5 - 32) / 32.0
            v = max(0.0, 1.0 - r)
            px[x, y] = int(255 * v * v)
    img.putalpha(a)
    return img


def pin():
    """64x64 teardrop map pin with a round hole (the addon puts a white dot in it)."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    cx, cy, r = 32, 24, 19
    disc(d, cx, cy, r)
    # the point: tangent lines from the tip to the circle
    tip = (32, 62)
    dist = tip[1] - cy
    ang = math.asin(r / dist)
    left = (cx - r * math.cos(ang), cy + r * math.sin(ang))
    right = (cx + r * math.cos(ang), cy + r * math.sin(ang))
    d.polygon([(S(left[0]), S(left[1])), (S(right[0]), S(right[1])), (S(tip[0]), S(tip[1]))], fill=255)
    disc(d, cx, cy, 7.5, 0)
    return finish(m, 64, 64)


def summon():
    """64x64 portal glyph: a ring with a four-point spark inside and two orbiting motes."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    disc(d, 32, 32, 27)
    disc(d, 32, 32, 22, 0)
    # four-point spark, concave sides
    pts = []
    for i in range(8):
        r = 15 if i % 2 == 0 else 4.2
        a = math.radians(-90 + i * 45)
        pts.append((S(32 + r * math.cos(a)), S(32 + r * math.sin(a))))
    d.polygon(pts, fill=255)
    disc(d, 44.5, 19.5, 2.6)
    disc(d, 19.5, 44.5, 2.0)
    return finish(m, 64, 64)


def ride():
    """64x64 minimal car from simple shapes (body, cabin, two wheels)."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    # cabin (a trapezoid with soft corners)
    d.rounded_rectangle([S(17), S(17), S(47), S(34)], radius=S(6), fill=255)
    # body
    d.rounded_rectangle([S(6), S(28), S(58), S(46)], radius=S(7), fill=255)
    # windows cut out of the cabin
    d.rounded_rectangle([S(21), S(21), S(30.5), S(29)], radius=S(2.5), fill=0)
    d.rounded_rectangle([S(33.5), S(21), S(43), S(29)], radius=S(2.5), fill=0)
    # wheel arches cut, then wheels
    for wx in (19, 45):
        disc(d, wx, 46, 8.5, 0)
        disc(d, wx, 46, 6.2)
        disc(d, wx, 46, 2.2, 0)
    return finish(m, 64, 64)


def check_mark():
    m = canvas(64, 64)
    thick_line(ImageDraw.Draw(m), [(17, 33.5), (28, 44.5), (48, 22)], 7.0)
    return finish(m, 64, 64)


def star(filled=True):
    m = canvas(32, 32)
    d = ImageDraw.Draw(m)
    pts = star_points(16, 17, 14.5, 6.2)
    if filled:
        d.polygon([(S(x), S(y)) for x, y in pts], fill=255)
    else:
        thick_line(d, pts + [pts[0]], 2.2)
    return finish(m, 32, 32)


def radar():
    """256x256 conic sweep: bright leading edge at 12 o'clock fading out behind (clockwise)."""
    n = 256
    a = Image.new("L", (n, n), 0)
    px = a.load()
    trail = 110.0  # degrees of fading tail
    c = n / 2.0
    for y in range(n):
        for x in range(n):
            dx, dy = x + 0.5 - c, y + 0.5 - c
            r = math.hypot(dx, dy)
            if r > c - 1:
                edge = max(0.0, 1.0 - (r - (c - 1)))  # soft rim
            else:
                edge = 1.0
            if edge <= 0:
                continue
            # angle measured clockwise from straight up (screen coords: y grows downwards)
            ang = (math.degrees(math.atan2(dx, -dy)) + 360.0) % 360.0
            behind = (360.0 - ang) % 360.0  # how far behind the leading edge (at 0) we are
            if behind > trail:
                continue
            t = 1.0 - behind / trail
            v = t ** 2.2
            # a little brighter towards the rim, quieter at the centre
            v *= 0.55 + 0.45 * min(1.0, r / c)
            px[x, y] = int(255 * v * edge)
    img = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    img.putalpha(a)
    return img


def fade():
    """32x256 vertical: clear at the top, solid at the bottom (smoothstep)."""
    a = Image.new("L", (32, 256), 0)
    px = a.load()
    for y in range(256):
        t = (y + 0.5) / 256.0
        v = t * t * (3 - 2 * t)
        for x in range(32):
            px[x, y] = int(255 * v)
    img = Image.new("RGBA", (32, 256), (255, 255, 255, 0))
    img.putalpha(a)
    return img


def gradient():
    """256x256 opaque dark backdrop: #1C1C1E at the top easing to black, faint centre glow."""
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 255))
    px = img.load()
    top = (0x1C, 0x1C, 0x1E)
    for y in range(256):
        t = (y + 0.5) / 256.0
        k = (1 - t) ** 1.6
        for x in range(256):
            r = math.hypot(x + 0.5 - 128, y + 0.5 - 90) / 181.0
            g = max(0.0, 1.0 - r) * 0.08
            px[x, y] = tuple(min(255, int(top[i] * k + 255 * g * 0.35)) for i in range(3)) + (255,)
    return img


def map_fallback():
    """256x256 opaque 'night map': dark ground with faint roads and a river. Drawn from a
    fixed seed, so every build is the same."""
    rnd = random.Random(1458)
    big = Image.new("RGBA", (S(256), S(256)), (0x15, 0x15, 0x17, 255))
    d = ImageDraw.Draw(big)
    # blocks of slightly lighter ground
    for _ in range(18):
        x, y = rnd.uniform(-20, 236), rnd.uniform(-20, 236)
        w, h = rnd.uniform(30, 80), rnd.uniform(30, 80)
        d.rounded_rectangle([S(x), S(y), S(x + w), S(y + h)], radius=S(10), fill=(0x19, 0x19, 0x1B, 255))
    # a river
    pts = []
    for i in range(0, 13):
        t = i / 12.0
        pts.append((S(-10 + 276 * t), S(170 + 30 * math.sin(t * 5.2) - 60 * t)))
    d.line(pts, fill=(0x16, 0x1B, 0x22, 255), width=S(14), joint="curve")
    # roads: gentle curves across, and a few short streets
    for _ in range(7):
        y0, y1 = rnd.uniform(0, 256), rnd.uniform(0, 256)
        bend = rnd.uniform(-40, 40)
        pts = [(S(-10 + 27.6 * i), S(y0 + (y1 - y0) * i / 10.0 + bend * math.sin(i / 10.0 * math.pi))) for i in range(11)]
        d.line(pts, fill=(0x24, 0x24, 0x27, 255), width=S(rnd.choice([2, 2, 3])), joint="curve")
    for _ in range(6):
        x0, x1 = rnd.uniform(0, 256), rnd.uniform(0, 256)
        pts = [(S(x0 + (x1 - x0) * i / 10.0), S(-10 + 27.6 * i)) for i in range(11)]
        d.line(pts, fill=(0x22, 0x22, 0x25, 255), width=S(2), joint="curve")
    return big.resize((256, 256), Image.LANCZOS)


def letter_w(size, box, fill=(255, 255, 255, 255), img=None, scale=0.78):
    """Draws a bold white W centred in box on img (RGBA, size x size at SS)."""
    font = bold_font(int(S(size) * scale))
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = d.textbbox((0, 0), "W", font=font)
    tw, th = x1 - x0, y1 - y0
    bx0, by0, bx1, by1 = box
    d.text(((bx0 + bx1 - tw) / 2.0 - x0, (by0 + by1 - th) / 2.0 - y0), "W", font=font, fill=fill)


def w_icon(disc_shape):
    """Fallback icon when the brand art is missing: black tile or disc with a bold white W."""
    big = Image.new("RGBA", (S(64), S(64)), (255, 255, 255, 0))
    d = ImageDraw.Draw(big)
    if disc_shape:
        d.ellipse([0, 0, S(64) - 1, S(64) - 1], fill=(0, 0, 0, 255))
    else:
        d.rounded_rectangle([0, 0, S(64) - 1, S(64) - 1], radius=S(12), fill=(0, 0, 0, 255))
    letter_w(64, (0, 0, S(64), S(64)), img=big, scale=0.56 if disc_shape else 0.62)
    return big.resize((64, 64), Image.LANCZOS)


def brand(name):
    p = os.path.join(BRAND, name)
    if not os.path.exists(p):
        print("note: %s not found, using the plain W instead" % p)
        return None
    return Image.open(p).convert("RGBA")


def bleed(img):
    """Colour art: every fully clear pixel takes the colour of the nearest visible pixels
    (a pull-push fill: coarser and coarser averages fill the holes), so filtering at the
    edge never pulls in a fringe. Alpha is unchanged. (White RGB in clear pixels is only
    for the tintable white shapes.)"""
    import numpy as np
    arr = np.asarray(img.convert("RGBA")).astype(np.float64)
    alpha = arr[..., 3]
    known = (alpha > 0).astype(np.float64)
    rgb = arr[..., :3] * known[..., None]
    levels = [(rgb, known)]
    while min(levels[-1][1].shape) > 1:
        c, m = levels[-1]
        h, w = m.shape
        h2, w2 = (h + 1) // 2, (w + 1) // 2
        cp = np.zeros((h2 * 2, w2 * 2, 3)); cp[:h, :w] = c
        mp = np.zeros((h2 * 2, w2 * 2)); mp[:h, :w] = m
        c2 = cp.reshape(h2, 2, w2, 2, 3).sum(axis=(1, 3))
        m2 = mp.reshape(h2, 2, w2, 2).sum(axis=(1, 3))
        levels.append((c2, m2))
    # push: from the coarsest level down, fill each level's holes from the one above
    c, m = levels[-1]
    col = np.where(m[..., None] > 0, c / np.maximum(m, 1e-9)[..., None], 0)
    for c, m in reversed(levels[:-1]):
        h, w = m.shape
        up = np.repeat(np.repeat(col, 2, axis=0), 2, axis=1)[:h, :w]
        own = np.where(m[..., None] > 0, c / np.maximum(m, 1e-9)[..., None], 0)
        col = np.where(m[..., None] > 0, own, up)
    keep = alpha > 0
    out = arr.copy()
    out[..., :3] = np.where(keep[..., None], arr[..., :3], col)
    out = np.clip(np.round(out), 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def portal_disc(size, ring_px, ring_rgb=(28, 28, 30)):
    """the author's round portal art at `size`, inside a thin dark ring, clear outside."""
    src = brand("author-portal-256.png")
    if src is None:
        return None
    big = size * SS
    art = src.resize((big, big), Image.LANCZOS)
    # a clean circular mask (the source's own edge is soft)
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, big - 1, big - 1], fill=255)
    inner = Image.new("L", (big, big), 0)
    r = ring_px * SS
    ImageDraw.Draw(inner).ellipse([r, r, big - 1 - r, big - 1 - r], fill=255)
    out = Image.new("RGBA", (big, big), ring_rgb + (255,))
    filled = Image.new("RGBA", (big, big), ring_rgb + (255,))
    filled.paste(art.convert("RGB"), (0, 0), inner)
    out = filled
    out.putalpha(mask)
    out = out.resize((size, size), Image.LANCZOS)
    return bleed(out)


def icon():
    """64x64 addon icon (the TOC's): the author's portal in a thin dark ring."""
    return portal_disc(64, 3) or w_icon(False)


def minimap():
    """64x64 minimap button face: the portal in a thin dark ring."""
    return portal_disc(64, 4) or w_icon(True)


def portal():
    """256x256 the author's portal, clear outside the circle."""
    src = brand("author-portal-256.png")
    if src is None:
        return w_icon(True).resize((256, 256), Image.LANCZOS)
    return bleed(src.resize((256, 256), Image.LANCZOS))


def badge():
    """512x512 the author's badge for the splash, with softly rounded corners."""
    src = brand("author-badge-512.png")
    if src is None:
        return w_icon(False).resize((512, 512), Image.LANCZOS)
    src = src.resize((512, 512), Image.LANCZOS).convert("RGB")
    mask = Image.new("L", (S(512), S(512)), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S(512) - 1, S(512) - 1], radius=S(56), fill=255)
    mask = mask.resize((512, 512), Image.LANCZOS)
    out = src.convert("RGBA")
    out.putalpha(mask)
    return bleed(out)


def header():
    """1024x512 from the author's wide scene (the middle 512 rows), opaque."""
    src = brand("author-wide-1024.png")
    if src is None:
        return gradient().resize((1024, 512), Image.LANCZOS)
    src = src.convert("RGB")
    w, h = src.size
    if w != 1024:
        src = src.resize((1024, int(h * 1024 / w)), Image.LANCZOS)
        w, h = src.size
    top = max(0, (h - 512) // 2)
    crop = src.crop((0, top, 1024, top + 512))
    if crop.size != (1024, 512):
        crop = crop.resize((1024, 512), Image.LANCZOS)
    out = crop.convert("RGBA")
    out.putalpha(255)
    return out


def pill_outline():
    """64x32 pill outline (1.5 px), a 3-slice like pill: the premium badge's gold edge."""
    m = canvas(64, 32)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, S(64) - 1, S(32) - 1], radius=S(16), fill=255)
    d.rounded_rectangle([S(1.6), S(1.6), S(64 - 1.6) - 1, S(32 - 1.6) - 1], radius=S(16 - 1.6), fill=0)
    return finish(m, 64, 32)


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


VIOLET, MAGENTA, NIGHT, NIGHT_TOP, LINE = (hexrgb("883FDA"), hexrgb("E467FC"), hexrgb("0B0B16"),
                                           hexrgb("141228"), hexrgb("333154"))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t + 0.5) for i in range(3))


def radar_vm():
    """256x256 radar sweep in colour: magenta leading edge fading to violet behind."""
    base = radar()
    a = base.getchannel("A")
    out = Image.new("RGBA", base.size)
    px, pa = out.load(), a.load()
    n = base.size[0]
    c = n / 2.0
    for y in range(n):
        for x in range(n):
            al = pa[x, y]
            dx, dy = x + 0.5 - c, y + 0.5 - c
            ang = (math.degrees(math.atan2(dx, -dy)) + 360.0) % 360.0
            behind = (360.0 - ang) % 360.0
            t = min(1.0, behind / 110.0)
            px[x, y] = mix(MAGENTA, VIOLET, t) + (al,)
    return bleed(out)


def hgrad():
    """256x8 opaque bar: violet on the left to magenta on the right (progress line)."""
    img = Image.new("RGBA", (256, 8))
    px = img.load()
    for x in range(256):
        col = mix(VIOLET, MAGENTA, x / 255.0)
        for y in range(8):
            px[x, y] = col + (255,)
    return img


def winbg():
    """512x1024: the whole window's background at 1.4x (504x840 used = 360x600 on screen):
    night gradient #141228 at the top to #0B0B16, radius 18, a 1 px #333154 edge.
    The addon shows it with SetTexCoord(0, 504/512, 0, 840/1024)."""
    W_, H_, k = 504, 840, 1.4
    shape = Image.new("L", (W_ * 4, H_ * 4), 0)
    ImageDraw.Draw(shape).rounded_rectangle([0, 0, W_ * 4 - 1, H_ * 4 - 1], radius=int(18 * k * 4), fill=255)
    inner = Image.new("L", (W_ * 4, H_ * 4), 0)
    e = int(1.0 * k * 4)
    ImageDraw.Draw(inner).rounded_rectangle([e, e, W_ * 4 - 1 - e, H_ * 4 - 1 - e], radius=int((18 - 1) * k * 4), fill=255)
    shape = shape.resize((W_, H_), Image.LANCZOS)
    inner = inner.resize((W_, H_), Image.LANCZOS)
    body = Image.new("RGB", (W_, H_))
    bp = body.load()
    for y in range(H_):
        t = min(1.0, y / (H_ * 0.55))
        t = t * t * (3 - 2 * t)
        col = mix(NIGHT_TOP, NIGHT, t)
        for x in range(W_):
            bp[x, y] = col
    edge = Image.new("RGB", (W_, H_), LINE)
    rgb = Image.composite(body, edge, inner)
    canvas_ = Image.new("RGBA", (512, 1024), NIGHT + (0,))
    piece = rgb.convert("RGBA")
    piece.putalpha(shape)
    canvas_.paste(piece, (0, 0))
    return bleed(canvas_)


def wordmark():
    """256x64 'Wuber' in a heavy sans, white, left-aligned, vertically centred.
    Shown at 96x24 (keep the 4:1 shape)."""
    big = Image.new("L", (S(256), S(64)), 0)
    d = ImageDraw.Draw(big)
    font = bold_font(int(S(64) * 0.80))
    x0, y0, x1, y1 = d.textbbox((0, 0), "Wuber", font=font)
    tw, th = x1 - x0, y1 - y0
    if tw > S(250):  # never clip
        font = bold_font(int(S(64) * 0.80 * S(250) / tw))
        x0, y0, x1, y1 = d.textbbox((0, 0), "Wuber", font=font)
        tw, th = x1 - x0, y1 - y0
    d.text((S(2) - x0, (S(64) - th) / 2.0 - y0), "Wuber", font=font, fill=255)
    return finish(big, 256, 64)


def close_glyph():
    m = canvas(32, 32)
    d = ImageDraw.Draw(m)
    thick_line(d, [(10, 10), (22, 22)], 2.6)
    thick_line(d, [(22, 10), (10, 22)], 2.6)
    return finish(m, 32, 32)


def back_glyph():
    m = canvas(32, 32)
    thick_line(ImageDraw.Draw(m), [(19, 8.5), (11.5, 16), (19, 23.5)], 2.8)
    return finish(m, 32, 32)


def search_glyph():
    m = canvas(32, 32)
    d = ImageDraw.Draw(m)
    disc(d, 14, 14, 8.5)
    disc(d, 14, 14, 6.0, 0)
    thick_line(d, [(20.5, 20.5), (26, 26)], 3.0)
    return finish(m, 32, 32)


def arc():
    """64x64 spinner arc: 270 degrees of a ring with round ends."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    stroke = 5.0
    r = 32 - 0.5 - stroke / 2.0
    d.arc([S(32 - r - stroke / 2), S(32 - r - stroke / 2), S(32 + r + stroke / 2), S(32 + r + stroke / 2)],
          start=-90, end=180, fill=255, width=int(S(stroke)))
    for ang in (-90, 180):
        a = math.radians(ang)
        disc(d, 32 + r * math.cos(a), 32 + r * math.sin(a), stroke / 2.0)
    return finish(m, 64, 64)


def gear_glyph():
    """64x64 settings cog: eight teeth, a hole in the middle."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    disc(d, 32, 32, 20)
    for i in range(8):
        a = math.radians(i * 45)
        ca, sa = math.cos(a), math.sin(a)
        # a tooth: a short rounded bar pointing out
        thick_line(d, [(32 + 18 * ca, 32 + 18 * sa), (32 + 25 * ca, 32 + 25 * sa)], 9.5)
    disc(d, 32, 32, 8.5, 0)
    return finish(m, 64, 64)


def heart_points(cx, cy, s, n=120):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * s, cy - y * s))
    return pts


def heart(filled=True):
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    pts = heart_points(32, 30, 1.65)
    if filled:
        d.polygon([(S(x), S(y)) for x, y in pts], fill=255)
    else:
        thick_line(d, pts + [pts[0]], 4.6)
    return finish(m, 64, 64)


def bell_glyph():
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    # the dome and skirt
    d.pieslice([S(16), S(10), S(48), S(42)], 180, 360, fill=255)
    d.polygon([(S(16), S(26)), (S(48), S(26)), (S(53), S(46)), (S(11), S(46))], fill=255)
    d.rounded_rectangle([S(9), S(43), S(55), S(49)], radius=S(3), fill=255)
    disc(d, 32, 54, 5.5)  # the clapper
    disc(d, 32, 9, 3.5)   # the top knob
    return finish(m, 64, 64)


def chat_glyph():
    """64x64 speech bubble (round 9: the Drive footer's Messages): a rounded body, a tail at the
    lower left, three dots cut out."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([S(6), S(10), S(58), S(46)], radius=S(12), fill=255)
    d.polygon([(S(14), S(40)), (S(30), S(44)), (S(12), S(58))], fill=255)
    for x in (20, 32, 44):
        disc(d, x, 28, 4.2, 0)
    return finish(m, 64, 64)


def crown_glyph():
    """64x64 crown: three points with balls, a band."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.polygon([(S(8), S(20)), (S(20), S(36)), (S(32), S(14)), (S(44), S(36)), (S(56), S(20)),
               (S(52), S(46)), (S(12), S(46))], fill=255)
    d.rounded_rectangle([S(11), S(48), S(53), S(55)], radius=S(2.5), fill=255)
    for x, y in ((8, 18), (32, 11), (56, 18)):
        disc(d, x, y, 4.5)
    disc(d, 32, 37, 4, 0)  # a gem hole
    return finish(m, 64, 64)


def lock_glyph():
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([S(14), S(28), S(50), S(56)], radius=S(6), fill=255)
    d.arc([S(20), S(8), S(44), S(40)], 180, 360, fill=255, width=int(S(5.5)))
    d.rectangle([S(20), S(23), S(25.5), S(30)], fill=255)
    d.rectangle([S(38.5), S(23), S(44), S(30)], fill=255)
    disc(d, 32, 40, 4.5, 0)
    d.rectangle([S(30.5), S(41), S(33.5), S(49)], fill=0)
    return finish(m, 64, 64)


def clock_glyph():
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    disc(d, 32, 32, 27)
    disc(d, 32, 32, 21.5, 0)
    thick_line(d, [(32, 18), (32, 32), (42, 38)], 5.0)
    return finish(m, 64, 64)


def coin_glyph():
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    disc(d, 32, 32, 27)
    disc(d, 32, 32, 21.5, 0)
    disc(d, 32, 32, 17)
    # a star stamped in the middle
    d.polygon([(S(x), S(y)) for x, y in star_points(32, 33, 11, 4.6)], fill=0)
    return finish(m, 64, 64)


def trophy_glyph():
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.pieslice([S(16), S(-8), S(48), S(40)], 0, 180, fill=255)
    d.rectangle([S(16), S(8), S(48), S(17)], fill=255)
    for cx in (14, 50):  # handles
        d.arc([S(cx - 8), S(10), S(cx + 8), S(28)], 0, 360, fill=255, width=int(S(4)))
    d.rectangle([S(29), S(38), S(35), S(48)], fill=255)
    d.rounded_rectangle([S(19), S(47), S(45), S(55)], radius=S(2.5), fill=255)
    return finish(m, 64, 64)


def note_glyph():
    """(round 9) a page with three lines: a customer note."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([S(11), S(5), S(53), S(59)], radius=S(7), fill=255)
    d.rounded_rectangle([S(17), S(11), S(47), S(53)], radius=S(3), fill=0)
    for y, x1 in ((21, 42), (31, 42), (41, 35)):
        d.rounded_rectangle([S(22), S(y - 2.2), S(x1), S(y + 2.2)], radius=S(2), fill=255)
    return finish(m, 64, 64)


def gift_glyph():
    """(round 9) a present: lid, box, the ribbon as a gap, a bow."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([S(7), S(20), S(57), S(30)], radius=S(3), fill=255)
    d.rounded_rectangle([S(11), S(33), S(53), S(59)], radius=S(3), fill=255)
    d.rectangle([S(28.5), S(20), S(35.5), S(59)], fill=0)
    for cx in (23, 41):
        d.ellipse([S(cx - 8), S(8), S(cx + 8), S(20)], fill=255)
        d.ellipse([S(cx - 4), S(11.5), S(cx + 4), S(16.5)], fill=0)
    d.rectangle([S(29), S(11), S(35), S(20)], fill=255)
    return finish(m, 64, 64)


def shimmer():
    """128x64 soft diagonal band of light (white; the card sweeps it across)."""
    img = Image.new("RGBA", (128, 64), (255, 255, 255, 0))
    a = Image.new("L", (128, 64), 0)
    px = a.load()
    for y in range(64):
        for x in range(128):
            # distance from a slanted centre line
            u = (x - 64) - (y - 32) * 0.6
            v = max(0.0, 1.0 - abs(u) / 30.0)
            px[x, y] = int(255 * v ** 2.2 * 0.9)
    img.putalpha(a)
    return img


def border_glow():
    """64x64 rounded-rectangle outline glow for 9-slicing (soft inside and out)."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([S(10), S(10), S(54), S(54)], radius=S(12), outline=255, width=int(S(3)))
    return finish(m, 64, 64, blur=2.2)


# ---------------------------------------------------------------------------
# The phone: the handset round the window (bezel, side keys, status bar glyphs)
# ---------------------------------------------------------------------------

def _rrect_sdf(xs, ys, cx, cy, hw, hh, r):
    """Signed distance (px) to a rounded rectangle (negative inside) and its outward normal."""
    import numpy as np
    px, py = xs - cx, ys - cy
    qx, qy = np.abs(px) - (hw - r), np.abs(py) - (hh - r)
    mx, my = np.maximum(qx, 0), np.maximum(qy, 0)
    outside = np.hypot(mx, my)
    d = outside + np.minimum(np.maximum(qx, qy), 0) - r
    # normal: from the nearest point of the inner (r-shrunk) rectangle
    nx = np.where(outside > 1e-6, mx / np.maximum(outside, 1e-6), np.where(qx > qy, 1.0, 0.0))
    ny = np.where(outside > 1e-6, my / np.maximum(outside, 1e-6), np.where(qx > qy, 0.0, 1.0))
    return d, nx * np.sign(px + 1e-9), ny * np.sign(py + 1e-9)


def phone():
    """256x256 handset bezel for 9-slicing (2 px per unit on screen; corners 0..0.4375 = 56
    units): outer radius 50, an 8-unit ring (a violet-titanium band lit from the top left, a
    dark groove, the black glass border) round a clear screen with radius 42. Colour art."""
    import numpy as np
    n = 256
    k = 2.0
    ys, xs = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    c = n / 2.0
    d_out, nx, ny = _rrect_sdf(xs, ys, c, c, c, c, 50 * k)
    ring = 8 * k
    d_in, _, _ = _rrect_sdf(xs, ys, c, c, c - ring, c - ring, 42 * k)
    a_out = np.clip(0.5 - d_out, 0, 1)
    a_in = np.clip(0.5 - d_in, 0, 1)
    alpha = a_out * (1 - a_in)
    # light from the top left (image y points down)
    lx, ly = -0.32, -0.95
    ln = math.hypot(lx, ly)
    lit = np.clip(0.5 + 0.5 * (nx * lx / ln + ny * ly / ln), 0, 1)
    t = -d_out  # px in from the outer edge
    dark = np.array(hexrgb("15121f"), dtype=np.float64)
    mid = np.array(hexrgb("4a4272"), dtype=np.float64)
    light = np.array(hexrgb("c9c0ee"), dtype=np.float64)
    glass = np.array(hexrgb("07060c"), dtype=np.float64)
    groove = np.array(hexrgb("020204"), dtype=np.float64)
    edge = np.array(hexrgb("2a2644"), dtype=np.float64)

    def lerp(a, b, f):
        return a + (b - a) * f[..., None]

    # the metal band: 0..5 px, a rounded cylinder (bright in its middle), lit by the normal
    band = np.clip(t / 5.0, 0, 1)
    bulge = np.sin(np.pi * band) ** 0.7
    shade = lit ** 1.6
    metal = lerp(dark, mid, np.clip(0.25 + 0.75 * shade, 0, 1))
    metal = lerp(metal, light, np.clip(bulge * shade * 0.85, 0, 1))
    # a crisp specular line right on the outer edge (top brightest)
    spec = np.clip(1.0 - np.abs(t - 0.9) / 0.9, 0, 1) * (0.35 + 0.65 * shade)
    metal = lerp(metal, light, spec * 0.8)
    col = np.where((t < 5.0)[..., None], metal, glass)
    # the groove between metal and glass
    g = np.clip(1.0 - np.abs(t - 5.6) / 0.9, 0, 1)
    col = lerp(col, groove, g)
    # a faint lit line where the glass meets the screen
    e = np.clip(1.0 - np.abs(d_in - 1.0) / 1.2, 0, 1) * (0.55 + 0.45 * lit)
    col = lerp(col, edge, e)
    rgba = np.dstack([np.clip(np.round(col), 0, 255), np.round(alpha * 255)]).astype(np.uint8)
    img = Image.fromarray(rgba, "RGBA")
    return bleed(img)


def screen_bg():
    """512x1024: the phone's screen at 1.4x (504x898 used = 360x641 on screen: status bar,
    window and home strip): night gradient #141228 to #0B0B16, corner radius 43 (a touch
    more than the bezel's 42, so nothing shows outside the handset's rounded corners).
    The addon shows it with SetTexCoord(0, 504/512, 0, 898/1024)."""
    W_, H_, k = 504, 898, 1.4
    shape = Image.new("L", (W_ * 4, H_ * 4), 0)
    ImageDraw.Draw(shape).rounded_rectangle([0, 0, W_ * 4 - 1, H_ * 4 - 1], radius=int(43 * k * 4), fill=255)
    shape = shape.resize((W_, H_), Image.LANCZOS)
    body = Image.new("RGB", (W_, H_))
    bp = body.load()
    for y in range(H_):
        t = min(1.0, y / (H_ * 0.55))
        t = t * t * (3 - 2 * t)
        col = mix(NIGHT_TOP, NIGHT, t)
        for x in range(W_):
            bp[x, y] = col
    canvas_ = Image.new("RGBA", (512, 1024), NIGHT + (0,))
    piece = body.convert("RGBA")
    piece.putalpha(shape)
    canvas_.paste(piece, (0, 0))
    return bleed(canvas_)


def phone_key():
    """16x64 side key (volume, power): a small rounded bar shaded like a cylinder. Colour art."""
    W_, H_ = 16, 64
    m = canvas(W_, H_)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S(W_) - 1, S(H_) - 1], radius=S(6), fill=255)
    shape = m.resize((W_, H_), Image.LANCZOS)
    img = Image.new("RGBA", (W_, H_))
    px = img.load()
    dark, mid, light = hexrgb("17141f"), hexrgb("4a4272"), hexrgb("bdb4e4")
    for x in range(W_):
        u = (x + 0.5) / W_
        hl = max(0.0, 1.0 - abs(u - 0.38) / 0.3)
        col = mix(mix(dark, mid, math.sin(math.pi * u) ** 0.6), light, hl * 0.7)
        for y in range(H_):
            v = (y + 0.5) / H_
            fade = 1.0 - 0.25 * v
            px[x, y] = tuple(int(ch * fade) for ch in col) + (255,)
    img.putalpha(shape)
    return bleed(img)


def signal_bars():
    """64x32: four signal bars, one per 16 px column (the addon crops to the lit ones)."""
    m = canvas(64, 32)
    d = ImageDraw.Draw(m)
    for i, h in enumerate((11, 16, 22, 28)):
        x0 = i * 16 + 2.5
        d.rounded_rectangle([S(x0), S(30 - h), S(x0 + 11) - 1, S(30) - 1], radius=S(3), fill=255)
    return finish(m, 64, 32)


def battery_glyph():
    """64x32 battery outline with its nub; battery_fill is the charge (crop it to a level)."""
    m = canvas(64, 32)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([S(1), S(3), S(56) - 1, S(29) - 1], radius=S(8), fill=255)
    d.rounded_rectangle([S(3.6), S(5.6), S(53.4) - 1, S(26.4) - 1], radius=S(5.6), fill=0)
    d.rounded_rectangle([S(57.5), S(11), S(62.5) - 1, S(21) - 1], radius=S(2.5), fill=255)
    return finish(m, 64, 32)


def battery_fill():
    m = canvas(64, 32)
    ImageDraw.Draw(m).rounded_rectangle([S(6), S(8.2), S(51) - 1, S(23.8) - 1], radius=S(3.6), fill=255)
    return finish(m, 64, 32)


def fold_glyph():
    """64x32: two 32x32 cells. Left: "unfold" (one tall rounded rect + an arrow). Right: "fold"
    (two rects side by side). Outlines, white on clear, tinted in game."""
    m = canvas(64, 32)
    d = ImageDraw.Draw(m)
    w = 2.6
    # cell 1: the tall rect (x 5..19) and an arrow pointing right
    d.rounded_rectangle([S(5), S(4), S(19), S(28)], radius=S(3.5), fill=255)
    d.rounded_rectangle([S(5 + w), S(4 + w), S(19 - w), S(28 - w)], radius=S(1.4), fill=0)
    thick_line(d, [(22, 16), (29, 16)], 2.4)
    thick_line(d, [(26, 12.5), (29.5, 16), (26, 19.5)], 2.4)
    # cell 2: two rects (x 35..47 and 49..61)
    for x0, x1 in ((35, 47), (49, 61)):
        d.rounded_rectangle([S(x0), S(6), S(x1), S(26)], radius=S(3), fill=255)
        d.rounded_rectangle([S(x0 + w), S(6 + w), S(x1 - w), S(26 - w)], radius=S(1.2), fill=0)
    return finish(m, 64, 32)


def dash_line():
    """32x8 white: a 16 px dash and a 16 px gap, for REPEAT-tiled Lines (the flight map)."""
    m = canvas(32, 8)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S(16) - 1, S(8) - 1], radius=S(3), fill=255)
    return finish(m, 32, 8)


def shield_glyph():
    """64x64 shield with an exclamation mark cut out (the PvP warning chip)."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    # right side curves down to the point, left mirrors it
    right = [(54, 11), (54, 30), (51, 38), (45, 46), (38, 53), (32, 59)]
    left = [(64 - x, y) for x, y in reversed(right)]
    body = [(32, 4)] + right + left
    d.polygon([(S(x), S(y)) for x, y in body], fill=255)
    d.rounded_rectangle([S(29.2), S(17), S(34.8), S(37)], radius=S(2.8), fill=0)
    disc(d, 32, 44, 3.3, 0)
    return finish(m, 64, 64)


K = 64 / 24.0  # the 24 grid, drawn at 64 px: a 2 px stroke is 5.33 px


def g24(pts):
    return [(x * K, y * K) for x, y in pts]


def line24(d, pts, w=2.0):
    thick_line(d, g24(pts), w * K)


def circle24(d, cx, cy, r, w=2.0):
    pts = [(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in range(0, 361, 6)]
    line24(d, pts, w)


def arc24(cx, cy, r, a0, a1, step=5):
    out, a = [], a0
    while a < a1:
        out.append((cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))))
        a += step
    out.append((cx + r * math.cos(math.radians(a1)), cy + r * math.sin(math.radians(a1))))
    return out


def wheel_glyph():
    """64x64 steering wheel (design round 1): a rim, a hub, three spokes (left, right, down)."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    circle24(d, 12, 12, 9.5)
    disc(d, 12 * K, 12 * K, 2.6 * K)
    line24(d, [(2.8, 10.5), (9.6, 12)])
    line24(d, [(21.2, 10.5), (14.4, 12)])
    line24(d, [(12, 14.5), (12, 21.4)])
    return finish(m, 64, 64)


def question_glyph():
    """64x64 question mark in a ring (design round 1)."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    circle24(d, 12, 12, 9.5)
    hook = arc24(12, 9.6, 3.3, 180, 360 + 40)
    hook += [(13.4, 13.0), (12, 14.4)]
    line24(d, hook)
    disc(d, 12 * K, 17.2 * K, 1.35 * K)
    return finish(m, 64, 64)


def bug_glyph():
    """64x64 bug (design round 1): a body, a head, three legs a side, two feelers."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.ellipse([S(7.4 * K), S(8.6 * K), S(16.6 * K), S(21.4 * K)], fill=255)
    disc(d, 12 * K, 6.4 * K, 2.7 * K)
    d.line([(S(12 * K), S(9 * K)), (S(12 * K), S(21 * K))], fill=0, width=int(S(1.0 * K)))
    for sx in (-1, 1):
        line24(d, [(12 + sx * 6, 11.5), (12 + sx * 9.6, 9.5)])
        line24(d, [(12 + sx * 6.6, 14.5), (12 + sx * 10.4, 14.5)])
        line24(d, [(12 + sx * 6, 17.6), (12 + sx * 9.6, 20.0)])
        line24(d, [(12 + sx * 1.2, 4.2), (12 + sx * 3.6, 1.8)], 1.6)
    return finish(m, 64, 64)


def speaker_glyph():
    """64x64 speaker with two sound waves (design round 1)."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.polygon([(S(x * K), S(y * K)) for x, y in [(2.5, 9), (7, 9), (12.5, 4.5), (12.5, 19.5), (7, 15), (2.5, 15)]], fill=255)
    line24(d, arc24(12.5, 12, 5, -48, 48))
    line24(d, arc24(12.5, 12, 9, -48, 48))
    return finish(m, 64, 64)


def phone_glyph():
    """64x64 phone, seen from the front (design round 1): an outline, a speaker slit, a home bar."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([S(5.5 * K), S(1.2 * K), S(18.5 * K), S(22.8 * K)], radius=S(3.2 * K), fill=255)
    d.rounded_rectangle([S(7.5 * K), S(3.2 * K), S(16.5 * K), S(20.8 * K)], radius=S(1.6 * K), fill=0)
    line24(d, [(10.2, 19.4), (13.8, 19.4)], 1.6)
    return finish(m, 64, 64)


def click_glyph():
    """64x64 mouse pointer with three short click lines at its tip (a portal click; the tab of 2.5 to 2.9): drawn on
    the 24 grid with the same 2-unit stroke as the steering wheel, so the tab glyphs match."""
    m = canvas(64, 64)
    d = ImageDraw.Draw(m)
    tx, ty = 8.4, 8.4  # the pointer's tip
    head = [(tx, ty), (tx + 12.8, ty + 4.8), (tx + 6.8, ty + 6.8), (tx + 4.8, ty + 12.8)]
    line24(d, head + [head[0]])
    line24(d, [(tx + 6.8, ty + 6.8), (21.2, 21.2)])  # the tail
    line24(d, [(tx, ty - 3.4), (tx, 2.6)])  # up
    line24(d, [(tx - 3.4, ty), (2.6, ty)])  # left
    line24(d, [(tx - 2.6, ty - 2.6), (tx - 4.3, ty - 4.3)])  # between them
    return finish(m, 64, 64)


def chevron_glyph():
    """64x64 chevron pointing right (design round 1)."""
    m = canvas(64, 64)
    line24(ImageDraw.Draw(m), [(8.5, 4.5), (16, 12), (8.5, 19.5)], 2.4)
    return finish(m, 64, 64)



# ---------------------------------------------------------------------------
# The flat "phone" emblems (2.6.0, the maintainer's approved mock-up): a flat shape with one soft
# diagonal gradient, a thin light edge along the top and ONE white glyph. No gems, wings, sparkles,
# painted metal or text. The glyphs are the mock-up's own SVG paths on a 24 grid (fills: even-odd;
# strokes: round caps and joins). Sizes in the builders are the mock-up's CSS px, scaled to each
# texture; everything is drawn SS times larger and box-filtered down (premultiplied), then bled.
# ---------------------------------------------------------------------------

_SVG_TOKEN = re.compile(r"[MmLlHhVvCcSsAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")


def _arc_points(x1, y1, rx, ry, phi, large, sweep, x2, y2):
    """An SVG arc in endpoint form, as the points after (x1, y1) (SVG 1.1 appendix F.6.5)."""
    if rx == 0 or ry == 0 or (x1 == x2 and y1 == y2):
        return [(x2, y2)]
    rx, ry = abs(rx), abs(ry)
    p = math.radians(phi)
    cp, sp = math.cos(p), math.sin(p)
    dx, dy = (x1 - x2) / 2.0, (y1 - y2) / 2.0
    x1p, y1p = cp * dx + sp * dy, -sp * dx + cp * dy
    lam = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
    if lam > 1:
        rx, ry = rx * math.sqrt(lam), ry * math.sqrt(lam)
    num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
    den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
    co = math.sqrt(max(0.0, num / den)) if den else 0.0
    if large == sweep:
        co = -co
    cxp, cyp = co * rx * y1p / ry, -co * ry * x1p / rx
    cx = cp * cxp - sp * cyp + (x1 + x2) / 2.0
    cy = sp * cxp + cp * cyp + (y1 + y2) / 2.0
    ux, uy = (x1p - cxp) / rx, (y1p - cyp) / ry
    vx, vy = (-x1p - cxp) / rx, (-y1p - cyp) / ry
    t1 = math.atan2(uy, ux)
    dt = math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
    if not sweep and dt > 0:
        dt -= 2 * math.pi
    elif sweep and dt < 0:
        dt += 2 * math.pi
    steps = max(4, int(abs(dt) / (2 * math.pi) * 96) + 1)
    out = []
    for i in range(1, steps + 1):
        t = t1 + dt * i / steps
        ex, ey = rx * math.cos(t), ry * math.sin(t)
        out.append((cp * ex - sp * ey + cx, sp * ex + cp * ey + cy))
    out[-1] = (x2, y2)
    return out


def svg_subpaths(d):
    """An SVG path (M L H V C S A Z, absolute and relative) as [(points, closed)] on its own grid."""
    toks = _SVG_TOKEN.findall(d or "")
    subs, pts = [], []
    x = y = sx = sy = 0.0
    cmd, i = None, 0
    c2 = None  # the last cubic's second control point (S reflects it)

    def num():
        nonlocal i
        i += 1
        return float(toks[i - 1])

    def flush(closed):
        nonlocal pts
        if len(pts) > 1:
            subs.append((pts, closed))
        pts = []

    while i < len(toks):
        if toks[i].isalpha():
            cmd = toks[i]
            i += 1
            if cmd in "Zz":
                flush(True)
                x, y = sx, sy
                continue
        rel, c = cmd.islower(), cmd.upper()
        ox, oy = (x, y) if rel else (0.0, 0.0)
        if c == "M":
            flush(False)
            x, y = num() + ox, num() + oy
            sx, sy = x, y
            pts = [(x, y)]
            cmd = "l" if rel else "L"  # pairs after a moveto are linetos
            continue
        if not pts:
            pts = [(x, y)]
        last_c2, c2 = c2, None
        if c == "L":
            x, y = num() + ox, num() + oy
            pts.append((x, y))
        elif c == "H":
            x = num() + ox
            pts.append((x, y))
        elif c == "V":
            y = num() + oy
            pts.append((x, y))
        elif c in "CS":
            if c == "C":
                x1, y1 = num() + ox, num() + oy
            else:
                x1, y1 = (2 * x - last_c2[0], 2 * y - last_c2[1]) if last_c2 else (x, y)
            x2, y2 = num() + ox, num() + oy
            ex, ey = num() + ox, num() + oy
            c2 = (x2, y2)
            for k in range(1, 25):
                u = k / 24.0
                v = 1 - u
                pts.append((v * v * v * x + 3 * v * v * u * x1 + 3 * v * u * u * x2 + u * u * u * ex,
                            v * v * v * y + 3 * v * v * u * y1 + 3 * v * u * u * y2 + u * u * u * ey))
            x, y = ex, ey
        elif c == "A":
            rx, ry, phi = num(), num(), num()
            large, sweep = num() != 0, num() != 0
            ex, ey = num() + ox, num() + oy
            pts.extend(_arc_points(x, y, rx, ry, phi, large, sweep, ex, ey))
            x, y = ex, ey
        else:
            raise ValueError("svg command %r is not supported" % cmd)
    flush(False)
    return subs


def _place(pts, box, rot):
    """24-grid points into canvas px: box = (x0, y0, side); rot: degrees about the grid's centre."""
    x0, y0, side = box
    k = side / 24.0
    ca, sa = math.cos(math.radians(rot)), math.sin(math.radians(rot))
    out = []
    for px, py in pts:
        if rot:
            px, py = px - 12, py - 12
            px, py = 12 + px * ca - py * sa, 12 + px * sa + py * ca
        out.append((x0 + px * k, y0 + py * k))
    return out


def glyph_mask(size, fill_d="", stroke_d="", box=None, stroke=2.0, rot=0.0):
    """The white glyph as an L mask of size x size (canvas px): fill_d even-odd filled, stroke_d
    stroked stroke grid units wide with round caps and joins, the 24 grid laid on box."""
    import numpy as np
    acc = np.zeros((size, size), dtype=bool)
    for pts, _ in svg_subpaths(fill_d):
        if len(pts) < 3:
            continue
        m = Image.new("L", (size, size), 0)
        ImageDraw.Draw(m).polygon(_place(pts, box, rot), fill=255)
        acc ^= np.asarray(m) > 127
    out = Image.fromarray((acc * 255).astype(np.uint8), "L")
    if stroke_d:
        d = ImageDraw.Draw(out)
        w = stroke * box[2] / 24.0
        for pts, closed in svg_subpaths(stroke_d):
            p = _place(pts, box, rot)
            if closed:
                p = p + [p[0], p[1]]
            d.line(p, fill=255, width=max(1, int(round(w))), joint="curve")
            for qx, qy in (p[0], p[-1]):
                d.ellipse([qx - w / 2.0, qy - w / 2.0, qx + w / 2.0, qy + w / 2.0], fill=255)
    return out


INTER_BOLD = os.path.join(OUT, "fonts", "Inter-Bold.ttf")


def number_mask(size, text, cx, cy, font_px):
    """White Inter Bold digits centred on (cx, cy) (cap height centred), the mock-up's -0.02em tracking."""
    font = ImageFont.truetype(INTER_BOLD, max(1, int(round(font_px))))
    track = -0.02 * font_px
    widths = [font.getlength(ch) for ch in text]
    total = sum(widths) + track * (len(text) - 1)
    cap = -font.getbbox("0", anchor="ls")[1]
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    x = cx - total / 2.0
    for ch, w in zip(text, widths):
        d.text((x, cy + cap / 2.0), ch, font=font, fill=255, anchor="ls")
        x += w + track
    return m


def _cov(img):
    import numpy as np
    return np.asarray(img, dtype=np.float64) / 255.0


def _rgb(h):
    import numpy as np
    return np.array(hexrgb(h.lstrip("#")), dtype=np.float64) / 255.0


def css_gradient(size, box, deg, stops):
    """CSS linear-gradient(deg, stops) laid over box = (x0, y0, w, h) on a size x size canvas:
    (size, size, 3) floats 0..1 (outside the box: its end colours). stops: [(t, "#rrggbb")]."""
    import numpy as np
    x0, y0, w, h = box
    a = math.radians(deg)
    dx, dy = math.sin(a), -math.cos(a)
    span = abs(w * dx) + abs(h * dy)
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float64)
    t = np.clip(((xs + 0.5 - x0 - w / 2.0) * dx + (ys + 0.5 - y0 - h / 2.0) * dy) / span + 0.5, 0, 1)
    out = np.zeros((size, size, 3))
    cols = [(s, _rgb(c)) for s, c in stops]
    out[:] = cols[0][1]
    for (s0, c0), (s1, c1) in zip(cols, cols[1:]):
        f = np.clip((t - s0) / max(1e-9, s1 - s0), 0, 1)[..., None]
        out = np.where((t >= s0)[..., None], c0 * (1 - f) + c1 * f, out)
    return out


def _shift(m, dy):
    """m moved dy px down (up when negative), clear where it moved from."""
    import numpy as np
    out = np.zeros_like(m)
    if dy > 0:
        out[dy:] = m[:-dy]
    elif dy < 0:
        out[:dy] = m[-dy:]
    else:
        out[:] = m
    return out


class Paint:
    """A premultiplied float canvas, SS x the texture size; .image() box-filters it down."""

    def __init__(self, px):
        import numpy as np
        self.px, self.size = px, px * SS
        self.rgb = np.zeros((self.size, self.size, 3))
        self.a = np.zeros((self.size, self.size))

    def over(self, cov, rgb, alpha=1.0):
        a = cov * alpha
        self.rgb = rgb * a[..., None] + self.rgb * (1 - a)[..., None]
        self.a = a + self.a * (1 - a)

    def image(self, white=False):
        """Straight RGBA at the texture size. white: RGB is white everywhere (a tintable glyph);
        else clear pixels take the nearest colour (bleed), so filtering never pulls in a fringe."""
        import numpy as np
        px = self.px
        a = self.a.reshape(px, SS, px, SS).mean(axis=(1, 3))
        c = self.rgb.reshape(px, SS, px, SS, 3).mean(axis=(1, 3))
        rgb = np.where(a[..., None] > 1e-6, c / np.maximum(a, 1e-6)[..., None], 0)
        if white:
            rgb[:] = 1.0
        arr = np.dstack([np.clip(rgb, 0, 1) * 255, a * 255])
        img = Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), "RGBA")
        return img if white else bleed(img)


WHITE_F = (1.0, 1.0, 1.0)
BLACK_F = (0.0, 0.0, 0.0)

# The mock-up's glyphs (24 grid). G: filled, even-odd; S: stroked.
PG = {
    "bolt": "M13.5 2L4.5 13.5h6.2L9.8 22l9.2-12h-6.3z",
    "star": "M12 2.6l2.9 5.9 6.5.9-4.7 4.6 1.1 6.5L12 17.4l-5.8 3.1 1.1-6.5-4.7-4.6 6.5-.9z",
    "flame": "M12 2.2c.8 3.4 5.6 5.7 5.6 11.2a5.6 5.6 0 0 1-11.2 0c0-2.6 1.2-4.4 2.6-5.6.1 2 .9 3.2 2 3.7-.5-3.2.2-6.4 1-9.3z",
    "moon": "M20.5 14.6A8.6 8.6 0 1 1 9.4 3.5a7 7 0 0 0 11.1 11.1z",
    "crystal": "M7 3h10l4.5 6L12 21.5 2.5 9z M8.2 9h7.6L12 17z",
    "skull": "M12 2.5a8 8 0 0 0-8 8c0 2.6 1.2 4.4 3 5.5v3a1 1 0 0 0 1 1h8a1 1 0 0 0 1-1v-3c1.8-1.1 3-2.9 3-5.5a8 8 0 0 0-8-8z M8.8 9.2a1.8 1.8 0 1 0 0 3.6 1.8 1.8 0 0 0 0-3.6z M15.2 9.2a1.8 1.8 0 1 0 0 3.6 1.8 1.8 0 0 0 0-3.6z M11 14.5h2l-1 2z",
    "car": "M5 11l1.6-4.1A2 2 0 0 1 8.5 5.5h7a2 2 0 0 1 1.9 1.4L19 11a2 2 0 0 1 1 1.7V17a1 1 0 0 1-1 1h-1.3v1.4a1.1 1.1 0 0 1-2.2 0V18h-7v1.4a1.1 1.1 0 0 1-2.2 0V18H5a1 1 0 0 1-1-1v-4.3A2 2 0 0 1 5 11z M7.2 11h9.6l-1.1-3.1a.9.9 0 0 0-.8-.6H9.1a.9.9 0 0 0-.8.6z M7.6 13a1.3 1.3 0 1 0 0 2.6 1.3 1.3 0 0 0 0-2.6z M16.4 13a1.3 1.3 0 1 0 0 2.6 1.3 1.3 0 0 0 0-2.6z",
    "pin": "M12 2a7 7 0 0 0-7 7c0 5.2 7 13 7 13s7-7.8 7-13a7 7 0 0 0-7-7z M12 6.3a2.7 2.7 0 1 0 0 5.4 2.7 2.7 0 0 0 0-5.4z",
    "heart": "M12 20.5s-7.5-4.6-7.5-10.4A4.2 4.2 0 0 1 12 7.4a4.2 4.2 0 0 1 7.5 2.7c0 5.8-7.5 10.4-7.5 10.4z",
    # the driver titles (rungs 1-5, then the founder's crest)
    "learner": "M4.5 4.5h15v15h-15z M9.3 7.5v9h6.2v-2.3h-3.7V7.5z",
    "cabbie": "M7.5 4.5h9a1 1 0 0 1 1 .8l1.6 8.2H4.9l1.6-8.2a1 1 0 0 1 1-.8z M9.6 7.2v4h1.6v-4z M12.8 7.2v4h1.6v-4z M4 15h4v2.2H4z M12 15h4v2.2h-4z M8 17.2h4v2.3H8z M16 17.2h4v2.3h-4z",
    "chauffeur": "M3.5 9.2C3.5 6.6 8 4.8 13 4.8s8.5 1.6 8.5 3.6L19.2 12H5.8z M5.8 12.8h13.4v3H5.8z M11.2 13.1a1.2 1.2 0 1 0 2.4 0v2.4a1.2 1.2 0 1 0-2.4 0z M5.8 16.4h7.6l-3.2 3c-2.6.4-5.6-.6-6.6-2.2z",
    "founder": "M4 18h16v2.2H4z M4.2 16.2L3 7.5l5.2 3.7L12 5l3.8 6.2L21 7.5l-1.2 8.7z",
    # (2.9.2) the 11 v2 top-ladder driver ranks (rungs 6..16, title_emblems_top.tga)
    "night_shift": "M18.6 15.2A7.8 7.8 0 1 1 8.8 4.2a6.4 6.4 0 0 0 9.8 11z M17.2 4.6L18.1 7.1L20.6 8L18.1 8.9L17.2 11.4L16.3 8.9L13.8 8L16.3 7.1z",
    "surge_pricing": "M12.2 2.2L4.0 13.6H10.2L9.2 21.8L17.8 10.2H11.6z M19.0 3.6L22.2 7.8H20.1V13.0H17.9V7.8H15.8z",
    "five_stars": (
        "M12.0 2.0L13.3 5.8L17.3 5.8L14.1 8.1L15.3 11.9L12.0 9.6L8.7 11.9L9.9 8.1L6.7 5.8L10.7 5.8z "
        "M4.6 7.4L5.5 9.8L8.0 9.8L6.0 11.3L6.8 13.7L4.6 12.2L2.4 13.7L3.2 11.3L1.2 9.8L3.7 9.8z "
        "M19.4 7.4L20.3 9.8L22.8 9.8L20.8 11.3L21.6 13.7L19.4 12.2L17.2 13.7L18.0 11.3L16.0 9.8L18.5 9.8z "
        "M7.4 14.0L8.3 16.4L10.8 16.4L8.8 17.9L9.6 20.3L7.4 18.8L5.2 20.3L6.0 17.9L4.0 16.4L6.5 16.4z "
        "M16.6 14.0L17.5 16.4L20.0 16.4L18.0 17.9L18.8 20.3L16.6 18.8L14.4 20.3L15.2 17.9L13.2 16.4L15.7 16.4z"
    ),
    "rift_captain": "M12 2L14.8 9.2L22 12L14.8 14.8L12 22L9.2 14.8L2 12L9.2 9.2z M12 8.6A3.4 3.4 0 1 0 12 15.4A3.4 3.4 0 1 0 12 8.6z",
    "shard_baron": "M12 2.2L18.8 9.2L15.4 21.2L12 22L8.6 21.2L5.2 9.2z M12 6.6L8.8 10.2L12 17.6L15.2 10.2z",
    "portal_tycoon": "M12 4.2L15.6 12L12 19.8L8.4 12z M12 8.4L10.3 12L12 15.6L13.7 12z M2 8.5L7.6 10.4L6.8 13.6L3.4 14.8L5.1 11.7L2 10.6z M22 8.5L16.4 10.4L17.2 13.6L20.6 14.8L18.9 11.7L22 10.6z",
    "closet_captain": "M4.5 19.4V10.6A7.5 7.5 0 0 1 19.5 10.6V19.4H16.2V10.8A4.2 4.2 0 0 0 7.8 10.8V19.4z M3.6 19.2H20.4V21.3H3.6z M12 9.6L14.7 13.6L12 17.6L9.3 13.6z",
    "grand_summoner": "M12 1.8L14.4 7.8L20.4 5.4L18 11.4L22.2 12L18 12.6L20.4 18.6L14.4 16.2L12 22.2L9.6 16.2L3.6 18.6L6 12.6L1.8 12L6 11.4L3.6 5.4L9.6 7.8z M12 7.5L9.2 12L12 16.5L14.8 12z",
    "rift_lord": "M12 2.4L14.4 8.2L20.5 7L16.2 11.6L20.2 17L14.2 15.6L12 21.6L9.8 15.6L3.8 17L7.8 11.6L3.5 7L9.6 8.2z M12 8.6A3.4 3.4 0 1 0 12 15.4A3.4 3.4 0 1 0 12 8.6z M12 10.1L13.5 12L12 13.9L10.5 12z",
    "astral_cablord": "M6.2 8.8L5 3.6L9.2 6.4L12 2.4L14.8 6.4L19 3.6L17.8 8.8z M4.8 13.2L6.6 10h10.8L19.2 13.2A1.8 1.8 0 0 1 20.4 15V18.4A1 1 0 0 1 19.4 19.4H18V20.8A1.1 1.1 0 0 1 15.8 20.8V19.4H8.2V20.8A1.1 1.1 0 0 1 6 20.8V19.4H4.6A1 1 0 0 1 3.6 18.4V15A1.8 1.8 0 0 1 4.8 13.2z M7.6 13.4H16.4L15.4 11.3H8.6z M7.4 15.1A1.2 1.2 0 1 0 7.4 17.5A1.2 1.2 0 1 0 7.4 15.1z M16.6 15.1A1.2 1.2 0 1 0 16.6 17.5A1.2 1.2 0 1 0 16.6 15.1z",
    "owns_fleet": "M3.8 12.6L2.4 5.2L7.4 8.6L12 2.8L16.6 8.6L21.6 5.2L20.2 12.6z M4.2 13.6H19.8V15.8H4.2z M12 16.4L14.6 19.2L12 22L9.4 19.2z M6.2 17L8.2 19.1L6.2 21.2L4.2 19.1z M17.8 17L19.8 19.1L17.8 21.2L15.8 19.1z",
}
PS = {
    "hourglass": "M7 3h10 M7 21h10 M8 3c0 5 8 5 8 9s-8 4-8 9 M16 3c0 5-8 5-8 9s8 4 8 9",
    "calendar": "M5.5 5h13a1.5 1.5 0 0 1 1.5 1.5v12a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18.5v-12A1.5 1.5 0 0 1 5.5 5z M4 10h16 M8.5 3v4 M15.5 3v4 M9 14.5l2 2 4-4",
    "clock": "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z M12 7v5l3.5 2",
    "knowledge": "M3 6.5l6-2.5 6 2.5 6-2.5v13.5l-6 2.5-6-2.5-6 2.5z M9 4v13.5 M15 6.5V20",
    "portal": "M12 12.6a.9.9 0 1 1 .9-.9 2.6 2.6 0 0 1-2.6 2.6 4.4 4.4 0 0 1-4.4-4.4A6.2 6.2 0 0 1 12.1 3.7a8 8 0 0 1 8 8 9.4 9.4 0 0 1-2 5.8",
    "chevron1": "M7 14.5l5-4 5 4",
    "chevron2": "M7 11l5-4 5 4 M7 16.5l5-4 5 4",
    "chevron3": "M7 8.5l5-4 5 4 M7 13l5-4 5 4 M7 17.5l5-4 5 4",
}

PHONE_BADGES = {  # W.BADGES id -> tile colours (top-left, bottom-right)
    "bolt": ("#4fb3ff", "#2364e0"), "star": ("#c58cff", "#7a3ce0"), "flame": ("#ffae4a", "#f2552c"),
    "moon": ("#8f8cff", "#3f34c9"), "crystal": ("#ff8ad8", "#d0339c"), "skull": ("#7ee08a", "#249c4a"),
}
PHONE_TITLES = {  # FX.TITLE_IDS -> ring (3 stops), face (2 stops), glyph
    "learner": (("#ffd9d6", "#ff6b63", "#a8231c"), ("#ff5a52", "#c0161c"), "learner", ""),
    "cabbie": (("#fff3c4", "#f9c53e", "#c98a0b"), ("#ffd25a", "#e39a12"), "cabbie", ""),
    "black_cab": (("#e3e1ea", "#9a97a8", "#4e4b5c"), ("#3a3747", "#14121c"), "car", ""),
    "chauffeur": (("#ecdcff", "#b48cff", "#6c3cc9"), ("#8a55e6", "#4a1fa3"), "chauffeur", ""),
    "knowledge": (("#fff6d6", "#f9c53e", "#a86d00"), ("#e9b73a", "#9a6200"), "", "knowledge"),
    "founder": (("#ffe9a8", "#cd7df5", "#5b2bb5"), ("#7b3fe0", "#2b1470"), "founder", ""),
}
# (2.9.2) 11 progressively richer v2 driver titles (rungs 6..16, packed into 1024x512 fx/title_emblems_top.tga).
# Rungs 6..8 are distinctly non-gold; gold begins at rung 9 (Rift Captain, 5,000+) and climbs in richness to 99,999.
PHONE_TOP_ORDER = (
    "night_shift", "surge_pricing", "five_stars",
    "rift_captain", "shard_baron", "portal_tycoon", "closet_captain",
    "grand_summoner", "rift_lord", "astral_cablord", "owns_fleet",
)
PHONE_TOP_TITLES = {
    # --- Non-gold tiers (rungs 6..8: 2,000 .. 4,000) ---
    "night_shift": {
        "ring": ("#dce6ff", "#7b90f2", "#323d8c"),
        "face": ("#2b3688", "#10143c"),
        "glyph": "night_shift",
        "collar": None,
        "trim": None,
        "studs": 0,
        "shine_col": "#eef2ff",
        "shine_alpha": 0.26,
        "facets": 0,
        "scallop": 0,
        "glints": (),
        "label": "Night Shift (2,000)",
    },
    "surge_pricing": {
        "ring": ("#d6fcff", "#2ad2e8", "#0c677a"),
        "face": ("#116c82", "#072d3d"),
        "glyph": "surge_pricing",
        "collar": ("#b2f7ff", "#178da3"),
        "trim": None,
        "studs": 0,
        "shine_col": "#e8feff",
        "shine_alpha": 0.30,
        "facets": 0,
        "scallop": 0,
        "glints": (),
        "label": "Surge Pricing (3,000)",
    },
    "five_stars": {
        "ring": ("#f2deff", "#aa66f8", "#4f1fa0"),
        "face": ("#662cc4", "#270d5a"),
        "glyph": "five_stars",
        "collar": ("#e8d1ff", "#7a3de0"),
        "trim": "#dab8ff",
        "studs": 4,
        "shine_col": "#f7ecff",
        "shine_alpha": 0.34,
        "facets": 4,
        "scallop": 0,
        "glints": (),
        "label": "Five Stars (4,000)",
    },
    # --- Gold tiers begin at rung 9 (5,000 .. 99,999) ---
    "rift_captain": {
        "ring": ("#fff5cc", "#f5ba2c", "#995f06"),
        "face": ("#136c68", "#063030"),
        "glyph": "rift_captain",
        "collar": ("#ffe694", "#9c6008"),
        "trim": "#ffd970",
        "studs": 0,
        "shine_col": "#fff8dc",
        "shine_alpha": 0.38,
        "facets": 4,
        "scallop": 0,
        "glints": (),
        "face_glow": ("#5ef2e2", 0.16),
        "label": "Rift Captain (5,000)",
    },
    "shard_baron": {
        "ring": ("#fff6d1", "#f8be28", "#995c00"),
        "face": ("#5c24b8", "#230b52"),
        "glyph": "shard_baron",
        "collar": ("#ffe899", "#965800"),
        "trim": "#ffe080",
        "studs": 4,
        "shine_col": "#fff9de",
        "shine_alpha": 0.42,
        "facets": 4,
        "scallop": 0,
        "glints": ((0.27, -0.27, 4, 6),),
        "face_glow": ("#b892ff", 0.18),
        "label": "Shard Baron (10,000)",
    },
    "portal_tycoon": {
        "ring": ("#fff8d6", "#fbc530", "#995a00"),
        "face": ("#2b38b8", "#0e1556"),
        "glyph": "portal_tycoon",
        "collar": ("#ffea9e", "#9a5b00"),
        "trim": "#ffe48c",
        "studs": 6,
        "shine_col": "#fffbe3",
        "shine_alpha": 0.46,
        "facets": 6,
        "scallop": 0,
        "glints": ((0.27, -0.27, 4, 6),),
        "face_glow": ("#7eb8ff", 0.20),
        "label": "Portal Tycoon (20,000)",
    },
    "closet_captain": {
        "ring": ("#fff9db", "#fcc935", "#945400"),
        "face": ("#8f1f4d", "#38081f"),
        "glyph": "closet_captain",
        "collar": ("#ffeda6", "#965500"),
        "trim": "#ffe894",
        "studs": 8,
        "shine_col": "#fffce8",
        "shine_alpha": 0.50,
        "facets": 8,
        "scallop": 0,
        "glints": ((0.28, -0.27, 3, 5), (-0.26, 0.25, 6, 8)),
        "face_glow": ("#ff82b8", 0.20),
        "label": "Closet Captain (30,000)",
    },
    "grand_summoner": {
        "ring": ("#fffbe0", "#fcd34d", "#925200"),
        "face": ("#b86e0c", "#522700"),
        "glyph": "grand_summoner",
        "collar": ("#fff2b2", "#9e5c00"),
        "trim": "#fff0a8",
        "studs": 8,
        "shine_col": "#ffffff",
        "shine_alpha": 0.54,
        "facets": 8,
        "scallop": 8,
        "glints": ((0.28, -0.27, 3, 5), (-0.26, 0.26, 6, 8)),
        "face_vignette": 0.22,
        "face_glow": ("#fff0a8", 0.22),
        "label": "Grand Summoner (40,000)",
    },
    "rift_lord": {
        "ring": ("#fffde6", "#fde047", "#965400"),
        "face": ("#db8c10", "#693100"),
        "glyph": "rift_lord",
        "collar": ("#fff6c2", "#945000"),
        "trim": "#fff4b8",
        "studs": 10,
        "shine_col": "#ffffff",
        "shine_alpha": 0.58,
        "facets": 10,
        "scallop": 10,
        "glints": ((0.29, -0.27, 3, 5), (-0.27, 0.27, 6, 8)),
        "face_vignette": 0.26,
        "face_glow": ("#fff2b0", 0.26),
        "label": "Lord of the Rift (50,000)",
    },
    "astral_cablord": {
        "ring": ("#ffffff", "#fde65a", "#9a5a00"),
        "face": ("#242070", "#0a082b"),
        "glyph": "astral_cablord",
        "collar": ("#fff9d1", "#8c4a00"),
        "trim": "#fff7c4",
        "double_trim": True,
        "studs": 12,
        "stars": True,
        "shine_col": "#ffffff",
        "shine_alpha": 0.62,
        "facets": 12,
        "scallop": 12,
        "glints": ((0.29, -0.27, 2, 4), (-0.27, 0.27, 5, 7), (0.0, -0.36, 7, 9)),
        "face_glow": ("#fde047", 0.22),
        "label": "Astral Cablord (75,000)",
    },
    "owns_fleet": {
        "ring": ("#ffffff", "#ffeb66", "#a35f00"),
        "face": ("#f7b320", "#7a3900"),
        "glyph": "owns_fleet",
        "collar": ("#fffce0", "#8a4800"),
        "trim": "#fffad6",
        "double_trim": True,
        "diamond_studs": True,
        "halo": True,
        "rays": True,
        "studs": 16,
        "shine_col": "#ffffff",
        "shine_alpha": 0.68,
        "facets": 16,
        "scallop": 16,
        "glints": ((0.29, -0.27, 2, 4), (-0.28, 0.26, 4, 6), (0.0, -0.37, 6, 8), (0.28, 0.27, 7, 9)),
        "face_vignette": 0.30,
        "face_glow": ("#ffffff", 0.30),
        "label": "Owns the Fleet (99,999)",
    },
}
PHONE_TIERS = {  # rider levels: ring, face, chevrons
    "bronze": (("#ffd9b8", "#d08a52", "#7e4a22"), ("#c47a42", "#7a4219"), "chevron1"),
    "silver": (("#ffffff", "#c9cbd6", "#7c7f8f"), ("#aeb2c2", "#646879"), "chevron2"),
    "gold": (("#fff6d0", "#f9c53e", "#a86d00"), ("#f0b92e", "#a46a00"), "chevron3"),
}
PHONE_ORBS = {"rider": ("#b07cff", "#5b2bc0"), "driver": ("#4fe0c8", "#0f8a83")}
MS_TILES = {  # milestone families; lock: not earned yet
    "ride": ("#8f7bff", "#4c35d6"), "place": ("#3fd6c6", "#11867c"), "time": ("#ffb35c", "#e0651d"),
    "extra": ("#ff7eb6", "#c8327a"), "night": ("#5a6bd8", "#1d245f"), "lock": ("#4a4562", "#2b2740"),
}
# milestone glyphs: (fill, stroke) or a number
MS_GLYPHS = {
    "car": (PG["car"], ""), "pin": (PG["pin"], ""), "heart": (PG["heart"], ""), "moon": (PG["moon"], ""),
    "hourglass": ("", PS["hourglass"]), "clock": ("", PS["clock"]), "calendar": ("", PS["calendar"]),
    "5": "5", "10": "10", "25": "25", "50": "50", "100": "100",
    # 2.6.0: the ride streaks (the badges' flame) and the Clicker medals (the emblem's portal swirl)
    "flame": (PG["flame"], ""), "portal": ("", PS["portal"]),
}

BADGE_SIDE = 56   # of a 64 px cell: the tile (the old 3D badges filled about 50)
MEDAL_SIDE = 56   # of a 64 px cell: the title medal's ring (the old emblems about 42)


def paint_tile(P, side, colours, shape="square", hl=1.5 / 84.0, hl_alpha=0.45):
    """A flat tile centred on P: rounded square (radius 26%) or circle, a 160-degree gradient, the light top edge."""
    size = P.size
    sd = side * SS
    x0 = (size - sd) / 2.0
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    if shape == "circle":
        d.ellipse([x0, x0, x0 + sd, x0 + sd], fill=255)
    else:
        d.rounded_rectangle([x0, x0, x0 + sd, x0 + sd], radius=sd * 22 / 84.0, fill=255)
    cov = _cov(m)
    P.over(cov, css_gradient(size, (x0, x0, sd, sd), 160, [(0, colours[0]), (1, colours[1])]))
    P.over(cov * (1 - _shift(cov, max(1, int(round(hl * sd))))), WHITE_F, hl_alpha)
    return x0, sd


def paint_glyph(P, centre_side, frac, fill_d="", stroke_d="", stroke=2.0, rot=0.0):
    gs = frac * centre_side * SS
    g0 = (P.size - gs) / 2.0
    P.over(_cov(glyph_mask(P.size, fill_d, stroke_d, (g0, g0, gs), stroke, rot)), WHITE_F)


# Small sizes (job check: nothing muddy at 14 px): the glyphs are a little bigger and bolder than the
# mock-up's (medal glyph 50/104 not 44, face 84 not 82; chevrons 2.8 wide not 2.4; the swirl 56/96 and
# 2.6 wide not 50 and 2.2; badge glyph 50/84 not 46), so they still read at chat size.
MEDAL_FACE, MEDAL_GLYPH, BADGE_GLYPH = 84 / 104.0, 50 / 104.0, 50 / 84.0
ORB_GLYPH, ORB_STROKE, CHEVRON_STROKE = 56 / 96.0, 2.6, 2.8


def paint_medal(P, side, ring, face, fill_d="", stroke_d="", stroke=2.0, face_hl=0.35):
    """The round medal: a metal ring (150-degree, three stops), a flat face (MEDAL_FACE) with a light
    top edge and a soft shade inside its bottom edge, one white glyph (MEDAL_GLYPH)."""
    size = P.size
    sd = side * SS
    u = sd / 104.0
    x0 = (size - sd) / 2.0
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).ellipse([x0, x0, x0 + sd, x0 + sd], fill=255)
    P.over(_cov(m), css_gradient(size, (x0, x0, sd, sd), 150, [(0, ring[0]), (0.5, ring[1]), (1, ring[2])]))
    fd = MEDAL_FACE * sd
    f0 = (size - fd) / 2.0
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).ellipse([f0, f0, f0 + fd, f0 + fd], fill=255)
    cov = _cov(m)
    P.over(cov, css_gradient(size, (f0, f0, fd, fd), 160, [(0, face[0]), (1, face[1])]))
    P.over(cov * (1 - _shift(cov, max(1, int(round(2 * u))))), WHITE_F, face_hl)
    shade = Image.fromarray(((1 - _shift(cov, -int(round(3 * u)))) * 255).astype("uint8"), "L")
    shade = _cov(shade.filter(ImageFilter.GaussianBlur(3 * u)))
    P.over(cov * shade, BLACK_F, 0.25)
    paint_glyph(P, side, MEDAL_GLYPH, fill_d, stroke_d, stroke)


def phone_badge(bid, px=64):
    """A driver badge (W.BADGES id): the app-icon tile, its glyph (BADGE_GLYPH of the tile)."""
    P = Paint(px)
    paint_tile(P, BADGE_SIDE * px / 64.0, PHONE_BADGES[bid])
    paint_glyph(P, BADGE_SIDE * px / 64.0, BADGE_GLYPH, PG[bid])
    return P.image()


def phone_title(tid, px=64):
    ring, face, fill_key, stroke_key = PHONE_TITLES[tid]
    P = Paint(px)
    paint_medal(P, MEDAL_SIDE * px / 64.0, ring, face, PG.get(fill_key, ""), PS.get(stroke_key, ""), 2.2)
    return P.image()


def phone_tier(tier, px=128):
    """A rider level's medal (Media/tier_bronze, _silver, _gold): the metal medal, 1-3 chevrons."""
    ring, face, chev = PHONE_TIERS[tier]
    P = Paint(px)
    paint_medal(P, px - 4, ring, face, "", PS[chev], stroke=CHEVRON_STROKE, face_hl=0.4)
    return P.image()


def ms_tile(family, px=64):
    """A milestone's round tile (Media/ms_tile_<family>; the white glyph is its own texture on top)."""
    P = Paint(px)
    paint_tile(P, px - 2, MS_TILES[family], "circle", 1.5 / 76.0, 0.4)
    return P.image()


def ms_glyph(key, px=64):
    """A milestone's white glyph (Media/ms_<key>), laid out for a tile the size of the texture:
    a picture fills 38/76 of it, a number is Inter Bold at 26/76."""
    P = Paint(px)
    side = px - 2
    g = MS_GLYPHS[key]
    if isinstance(g, str):
        P.over(_cov(number_mask(P.size, g, P.size / 2.0, P.size / 2.0, 26 / 76.0 * side * SS)), WHITE_F)
    else:
        paint_glyph(P, side, 38 / 76.0, g[0], g[1])
    return P.image(white=True)


def _sheet(cells, cols, rows, cell):
    """Cells (RGBA images of cell px, transparent edges) row by row into one sheet."""
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (0, 0, 0, 0))
    for i, img in enumerate(cells):
        sheet.paste(img, ((i % cols) * cell, (i // cols) * cell))
    return bleed(sheet)


def badge_sheet():
    """Media/fx/badges.tga: 512x512, 8x8 cells of 64, ten frames per badge (FX.BadgeFirst order:
    bolt, star, flame, moon, crystal, skull). The tiles are flat: the ten frames are the same."""
    cells = []
    for bid in ("bolt", "star", "flame", "moon", "crystal", "skull"):
        cells += [phone_badge(bid)] * 10
    return _sheet(cells, 8, 8, 64)


def title_sheet():
    """Media/fx/title_emblems.tga: 512x512, 8x8 cells of 64 (2 px clear gutter), ten frames per
    title (FX.TitleFirst order). Flat medals: the ten frames are the same."""
    cells = []
    for tid in ("learner", "cabbie", "black_cab", "chauffeur", "knowledge", "founder"):
        cells += [phone_title(tid)] * 10
    return _sheet(cells, 8, 8, 64)


def _star_glint(size, cx, cy, arm):
    """A crisp four-point star glint mask on a size x size canvas."""
    import numpy as np
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float64)
    dx = np.abs(xs + 0.5 - cx)
    dy = np.abs(ys + 0.5 - cy)
    r = np.hypot(dx, dy)
    core = np.clip(1.0 - r / max(1.0, arm * 0.42), 0.0, 1.0) ** 1.6
    h_arm = np.clip(1.0 - dx / max(1.0, arm), 0.0, 1.0) * np.clip(1.0 - dy / max(1.0, arm * 0.16), 0.0, 1.0)
    v_arm = np.clip(1.0 - dy / max(1.0, arm), 0.0, 1.0) * np.clip(1.0 - dx / max(1.0, arm * 0.16), 0.0, 1.0)
    return np.clip(core + 0.85 * np.maximum(h_arm, v_arm), 0.0, 1.0)


def phone_top_title(tid, frame=0, px=64, spec=None):
    """(2.9.2) One frame (0..9) of a v2 top-ladder driver badge (rungs 6..16). Frame 0 is the clean still
    frame shown under Reduce motion; frames 1..9 sweep a subtle diagonal sheen (and bezel glints on
    the gold tiers) clipped cleanly inside the medal."""
    import numpy as np
    spec = spec or PHONE_TOP_TITLES[tid]
    P = Paint(px)
    size = P.size
    side = (MEDAL_SIDE - (2 if spec.get("halo") else 0)) * px / 64.0
    sd = side * SS
    u = sd / 104.0
    cx = cy = size / 2.0
    x0 = (size - sd) / 2.0

    # Outer bezel (plain circle, or scalloped sunburst medallion on the high gold tiers)
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float64)
    dx = xs + 0.5 - cx
    dy = ys + 0.5 - cy
    dist = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    outer_r = sd / 2.0
    if spec.get("halo"):
        halo_r = outer_r * 1.09
        halo_cov = np.clip(1.0 - np.maximum(0.0, dist - outer_r * 0.90) / max(1.0, halo_r - outer_r * 0.90), 0.0, 1.0) ** 1.6
        P.over(halo_cov, _rgb("#ffe885"), 0.34)
    if spec["scallop"] > 0:
        n_sc = spec["scallop"]
        amp = 0.048 if n_sc >= 12 else 0.045
        r_edge = outer_r * ((1.0 - amp) + amp * np.cos(n_sc * ang))
        outer_cov = np.clip((r_edge - dist) / max(1.0, 1.1 * u) + 0.5, 0.0, 1.0)
    else:
        m = Image.new("L", (size, size), 0)
        ImageDraw.Draw(m).ellipse([x0, x0, x0 + sd, x0 + sd], fill=255)
        outer_cov = _cov(m)
    ring = spec["ring"]
    P.over(outer_cov, css_gradient(size, (x0, x0, sd, sd), 145, [(0, ring[0]), (0.5, ring[1]), (1, ring[2])]))
    # Crisp top rim highlight on the outer bezel
    P.over(outer_cov * (1 - _shift(outer_cov, max(1, int(round(1.8 * u))))), WHITE_F, 0.42)

    # Optional bezel facet ticks & sculpted rim studs (progressive richness across gold tiers)
    face_r = (MEDAL_FACE * sd) / 2.0
    if spec["facets"] > 0:
        nf = spec["facets"]
        in_ring = np.clip((dist - face_r) / max(1.0, u), 0.0, 1.0) * outer_cov
        wave = np.maximum(0.0, np.cos(nf * ang - 0.35)) ** 6
        P.over(in_ring * wave, WHITE_F, 0.24)
    n_studs = spec.get("studs", 0)
    if n_studs > 0:
        sr = (outer_r * (0.93 if spec["scallop"] > 0 else 0.96) + face_r) * 0.5
        dot_r = max(1.3, (2.1 if n_studs <= 8 else (1.7 if n_studs <= 12 else 1.45)) * u)
        st_m = Image.new("L", (size, size), 0)
        sd_draw = ImageDraw.Draw(st_m)
        for i in range(n_studs):
            a_st = i * 2.0 * math.pi / n_studs - math.pi / 2.0
            sx = cx + math.cos(a_st) * sr
            sy = cy + math.sin(a_st) * sr
            if spec.get("diamond_studs"):
                sd_draw.polygon([(sx, sy - dot_r * 1.15), (sx + dot_r * 0.9, sy), (sx, sy + dot_r * 1.15), (sx - dot_r * 0.9, sy)], fill=255)
            else:
                sd_draw.ellipse([sx - dot_r, sy - dot_r, sx + dot_r, sy + dot_r], fill=255)
        P.over(_cov(st_m), _rgb("#fffbe0"), 0.88)

    # Optional inner collar ring
    collar = spec["collar"]
    if collar:
        cd = (MEDAL_FACE + 0.045) * sd
        c0 = (size - cd) / 2.0
        mc = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mc).ellipse([c0, c0, c0 + cd, c0 + cd], fill=255)
        P.over(_cov(mc), css_gradient(size, (c0, c0, cd, cd), 155, [(0, collar[0]), (1, collar[1])]))

    # Inner flat face with top edge highlight and soft bottom shade
    fd = MEDAL_FACE * sd
    f0 = (size - fd) / 2.0
    mf = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mf).ellipse([f0, f0, f0 + fd, f0 + fd], fill=255)
    face_cov = _cov(mf)
    face = spec["face"]
    P.over(face_cov, css_gradient(size, (f0, f0, fd, fd), 160, [(0, face[0]), (1, face[1])]))
    # Optional sunburst rays, warm center contrast, luminosity & astral starfield so white glyphs pop at 14 px
    if spec.get("rays"):
        ray_wave = np.maximum(0.0, np.cos(12.0 * ang)) ** 5
        r_fade = np.clip(1.0 - dist / max(1.0, fd * 0.54), 0.0, 1.0)
        P.over(face_cov * ray_wave * (0.25 + 0.75 * r_fade), _rgb("#fff7cc"), 0.22)
    vig_a = spec.get("face_vignette", 0.0)
    if vig_a > 0.0:
        r_norm = np.clip(dist / max(1.0, fd * 0.5), 0.0, 1.0)
        vig = np.clip(1.0 - r_norm * 1.15, 0.0, 1.0) ** 1.5
        P.over(face_cov * vig, (0.36, 0.14, 0.0), vig_a)
    fg = spec.get("face_glow")
    if fg:
        glow_d = np.hypot(xs + 0.5 - cx, ys + 0.5 - (cy - fd * 0.16)) / max(1.0, fd * 0.58)
        glow_cov = np.clip(1.0 - glow_d, 0.0, 1.0) ** 1.8 * face_cov
        P.over(glow_cov, _rgb(fg[0]), fg[1])
    if spec.get("stars"):
        st_dots = Image.new("L", (size, size), 0)
        st_dr = ImageDraw.Draw(st_dots)
        for sx_f, sy_f, sr_f in ((-0.32, -0.24, 1.7), (0.31, -0.20, 1.5), (-0.28, 0.26, 1.4), (0.30, 0.24, 1.8), (0.04, -0.34, 1.4), (-0.06, 0.34, 1.3)):
            stx, sty = cx + sx_f * fd, cy + sy_f * fd
            rr = max(1.2, sr_f * u)
            st_dr.ellipse([stx - rr, sty - rr, stx + rr, sty + rr], fill=255)
        P.over(face_cov * _cov(st_dots), _rgb("#fff8cc"), 0.85)
    P.over(face_cov * (1 - _shift(face_cov, max(1, int(round(2 * u))))), WHITE_F, 0.38)
    shade = Image.fromarray(((1 - _shift(face_cov, -int(round(3 * u)))) * 255).astype("uint8"), "L")
    shade = _cov(shade.filter(ImageFilter.GaussianBlur(3 * u)))
    P.over(face_cov * shade, BLACK_F, 0.26)
    if spec.get("trim"):
        tr_m = Image.new("L", (size, size), 0)
        td = fd * 0.90
        t0 = (size - td) / 2.0
        ImageDraw.Draw(tr_m).ellipse([t0, t0, t0 + td, t0 + td], outline=255, width=max(1, int(round(1.5 * u))))
        P.over(_cov(tr_m), _rgb(spec["trim"]), 0.70)
        if spec.get("double_trim"):
            tr2 = Image.new("L", (size, size), 0)
            td2 = fd * 0.80
            t02 = (size - td2) / 2.0
            ImageDraw.Draw(tr2).ellipse([t02, t02, t02 + td2, t02 + td2], outline=255, width=max(1, int(round(1.1 * u))))
            P.over(_cov(tr2), _rgb(spec["trim"]), 0.45)

    # Crisp white glyph with subtle drop shadow for 14 px readability
    gs = (52 / 104.0) * side * SS
    g0 = (size - gs) / 2.0
    gmask = _cov(glyph_mask(size, PG[spec["glyph"]], "", (g0, g0, gs), 2.2, 0.0))
    P.over(face_cov * _shift(gmask, max(1, int(round(1.6 * u)))), BLACK_F, 0.30)
    P.over(gmask, WHITE_F, 1.0)

    # Animated subtle shine sweep on frames 1..9 (frame 0 stays clean and crisp for Reduce motion)
    if frame > 0:
        if 1 <= frame <= 8:
            t = (frame - 1) / 7.0
            pos = -1.15 + 2.30 * t
            diag = (dx * 0.72 + dy * 0.69) / max(1.0, outer_r)
            band = np.exp(-((diag - pos) / 0.26) ** 2)
            env = math.sin(math.pi * t) ** 0.55
            P.over(outer_cov * band, _rgb(spec["shine_col"]), spec["shine_alpha"] * (0.35 + 0.65 * env))
        for gx, gy, f0_g, f1_g in spec["glints"]:
            if f0_g <= frame <= f1_g:
                gt = (frame - f0_g) / max(1.0, float(f1_g - f0_g))
                ga = math.sin(math.pi * gt) if f1_g > f0_g else 1.0
                ga = 0.45 + 0.55 * ga
                gl = _star_glint(size, cx + gx * sd, cy + gy * sd, 16 * u)
                P.over(outer_cov * gl, WHITE_F, 0.85 * ga)

    return P.image()


def title_top_sheet():
    """Media/fx/title_emblems_top.tga: 1024x512, 16x8 cells of 64 (2 px+ clear gutter, 110 of 128 slots),
    ten frames per top-ladder driver title (rungs 6..16, PHONE_TOP_ORDER): frame 0 still, frames 1..9 shine."""
    cells = []
    for tid in PHONE_TOP_ORDER:
        for f in range(10):
            cells.append(phone_top_title(tid, f, 64))
    return _sheet(cells, 16, 8, 64)


def top_titles_preview(path):
    """(2.9.2) Preview PNG of all 11 v2 top-ladder driver badges at in-game sizes (64, 26, 20, 14 px)
    plus the full 10-frame (0..9) flipbook shine strip on dark card (#17142B) and mid world ground (#6B745A)."""
    inter = os.path.join(OUT, "fonts", "Inter-Regular.ttf")
    font = ImageFont.truetype(inter, 14)
    small = ImageFont.truetype(inter, 12)
    head = ImageFont.truetype(INTER_BOLD, 19)
    sizes = [64, 26, 20, 14]
    grounds = [
        ("Dark card (#17142B)", (0x17, 0x14, 0x2B)),
        ("Mid world ground (#6B745A)", (0x6B, 0x74, 0x5A)),
    ]
    all_frames = {t: [phone_top_title(t, f, 64) for f in range(10)] for t in PHONE_TOP_ORDER}
    pad = 24
    label_w = 265
    size_cols = [88, 72, 66, 62]
    strip_px = 34
    strip_gap = 4
    strip_w = 10 * (strip_px + strip_gap) + 12
    W_ = pad * 2 + label_w + sum(size_cols) + strip_w
    row_h = 70
    div_h = 24
    sec_h = 34 + len(PHONE_TOP_ORDER) * row_h + div_h + 12
    H_ = pad * 2 + 58 + len(grounds) * sec_h
    out = Image.new("RGBA", (W_, H_), (0x0E, 0x0C, 0x1D, 255))
    d = ImageDraw.Draw(out)
    d.text((pad, pad), "Wuber 2.9.2 Top Ranks V2 (11 Tiers) — Frame 0 (Reduce motion) + 10-Frame Shine Strip", font=head, fill=(249, 197, 62))
    d.text((pad, pad + 26), "Sheet: Wuber/Media/fx/title_emblems_top.tga (1024x512, 16x8 cells of 64px, 110 frames; Gold begins at Rung 9 / 5,000+)", font=small, fill=(195, 188, 224))
    y = pad + 58
    for gname, ground in grounds:
        d.rectangle([0, y, W_, y + sec_h - 6], fill=ground + (255,))
        d.text((pad, y + 8), gname, font=font, fill=(242, 238, 255))
        cx = pad + label_w
        for s, cw in zip(sizes, size_cols):
            d.text((cx, y + 8), "%d px" % s, font=font, fill=(242, 238, 255))
            cx += cw
        d.text((cx, y + 8), "Frames 0..9 (shine sweep)", font=font, fill=(242, 238, 255))
        ry = y + 34
        for idx, tid in enumerate(PHONE_TOP_ORDER):
            rung = 6 + idx
            if rung == 9:
                d.line([(pad, ry + 10), (W_ - pad, ry + 10)], fill=(249, 197, 62, 190), width=1)
                d.rectangle([pad + 4, ry + 2, pad + 290, ry + 20], fill=ground + (255,))
                d.text((pad + 8, ry + 4), "GOLD TIERS BEGIN HERE (Rung 9 — 5,000+)", font=small, fill=(249, 197, 62))
                ry += div_h
            txt_col = (249, 197, 62) if rung >= 9 else (235, 230, 252)
            d.text((pad, ry + 25), "%d. %s" % (rung, PHONE_TOP_TITLES[tid]["label"]), font=font, fill=txt_col)
            frames = all_frames[tid]
            cx = pad + label_w
            for s, cw in zip(sizes, size_cols):
                im = _game_size(frames[0], s)
                out.alpha_composite(im, (cx, ry + (64 - s) // 2 + 3))
                cx += cw
            sx = cx
            for fi, fim in enumerate(frames):
                sm = _game_size(fim, strip_px)
                sy = ry + (64 - strip_px) // 2 + 3
                if fi == 0:
                    d.rectangle([sx - 2, sy - 2, sx + strip_px + 1, sy + strip_px + 1], outline=(249, 197, 62, 220), width=1)
                out.alpha_composite(sm, (sx, sy))
                sx += strip_px + strip_gap
            ry += row_h
        y += sec_h
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    out.save(path)
    return path


def phone_orb(kind, rot=0.0, px=128):
    """The over-head emblem (the Orb): a clean disc (96) with a white ring edge (3 outside) and the
    portal swirl stroke (ORB_GLYPH, ORB_STROKE wide), turned rot degrees."""
    P = Paint(px)
    size = P.size
    u = (px * 100 / 128.0) / 102.0 * SS   # the ring's outer edge: 100 px of the 128 cell
    dd = 96 * u
    x0 = (size - dd) / 2.0
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).ellipse([x0 - 3 * u, x0 - 3 * u, x0 + dd + 3 * u, x0 + dd + 3 * u], fill=255)
    P.over(_cov(m), WHITE_F, 0.9)
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).ellipse([x0, x0, x0 + dd, x0 + dd], fill=255)
    cov = _cov(m)
    a, b = PHONE_ORBS[kind]
    P.over(cov, css_gradient(size, (x0, x0, dd, dd), 160, [(0, a), (1, b)]))
    P.over(cov * (1 - _shift(cov, max(1, int(round(2 * u))))), WHITE_F, 0.45)
    gs = ORB_GLYPH * dd
    g0 = (size - gs) / 2.0
    P.over(_cov(glyph_mask(size, "", PS["portal"], (g0, g0, gs), ORB_STROKE, rot)), WHITE_F)
    return P.image()


def orb_atlas(kind):
    """Media/fx/emblem.tga (riders, violet) or emblem_teal.tga (drivers): 1024x512, 8x4 cells of 128,
    32 frames: the swirl's whole turn (one seamless loop; see FX.Emblem ATLAS), the disc and its light edge still."""
    return _sheet([phone_orb(kind, i * 360.0 / 32) for i in range(32)], 8, 4, 128)


PHONE_TEXTURES = (
    [("badge_" + b, (lambda b=b: phone_badge(b))) for b in PHONE_BADGES]
    + [("fx/badges", badge_sheet), ("fx/title_emblems", title_sheet), ("fx/title_emblems_top", title_top_sheet),
       ("fx/emblem", lambda: orb_atlas("rider")), ("fx/emblem_teal", lambda: orb_atlas("driver"))]
    + [("tier_" + t, (lambda t=t: phone_tier(t))) for t in PHONE_TIERS]
    + [("ms_tile_" + f, (lambda f=f: ms_tile(f))) for f in MS_TILES]
    + [("ms_" + k, (lambda k=k: ms_glyph(k))) for k in MS_GLYPHS]
)


def _game_size(img, px):
    """img drawn at px on screen, roughly as the game does it: halve (mipmaps) while it can, then bilinear."""
    while img.size[0] // 2 >= px:
        img = img.reduce(2)
    return img.resize((px, px), Image.BILINEAR)


def emblem_preview(path):
    """A PNG of every phone emblem at its in-game sizes (large, nameplate 26, list rows 20, chat 14),
    on the phone's dark card and on a mid world colour."""
    inter = os.path.join(OUT, "fonts", "Inter-Regular.ttf")
    font = ImageFont.truetype(inter, 15)
    head = ImageFont.truetype(INTER_BOLD, 20)
    sizes = [64, 26, 20, 14]
    rows = []
    rows.append(("Driver badges (Media/badge_<id>, fx/badges)", [phone_badge(b) for b in PHONE_BADGES]))
    rows.append(("Driver titles (fx/title_emblems)", [phone_title(t) for t in PHONE_TITLES]))
    rows.append(("Rider levels (Media/tier_bronze, _silver, _gold)", [phone_tier(t) for t in PHONE_TIERS]))
    rows.append(("Over-head emblem (fx/emblem, fx/emblem_teal; frames 0 and 8)",
                 [phone_orb("rider"), phone_orb("rider", 90), phone_orb("driver"), phone_orb("driver", 90)]))
    fam = {"car": "ride", "5": "ride", "10": "ride", "25": "ride", "50": "ride", "100": "ride", "pin": "place",
           "hourglass": "time", "clock": "time", "heart": "extra", "calendar": "extra", "moon": "night"}
    tiles = {f: ms_tile(f) for f in MS_TILES}
    earned, locked = [], []
    for k in MS_GLYPHS:
        g = ms_glyph(k)
        earned.append(Image.alpha_composite(tiles[fam[k]], g))
        locked.append(Image.alpha_composite(tiles["lock"], g))
    rows.append(("Milestones, earned (Media/ms_tile_<family> + ms_<glyph>)", earned))
    rows.append(("Milestones, not earned yet (ms_tile_lock)", locked))
    grounds = [(0x17, 0x14, 0x2B), (0x6B, 0x74, 0x5A)]
    pad, gap = 24, 10
    widths = [len(items) * (s + gap) for _, items in rows for s in sizes]
    col_w = [max(len(items) for _, items in rows) * (s + gap) + 30 for s in sizes]
    W_ = pad * 2 + sum(col_w)
    row_h = 64 + 44
    H_ = pad * 2 + 40 + len(rows) * row_h * len(grounds)
    out = Image.new("RGBA", (W_, H_), (0x0E, 0x0C, 0x1D, 255))
    d = ImageDraw.Draw(out)
    x = pad
    for s, cw in zip(sizes, col_w):
        d.text((x, pad), "large (64)" if s == 64 else "%d px" % s, font=head, fill=(242, 238, 255))
        x += cw
    y = pad + 40
    for gi, ground in enumerate(grounds):
        for title, items in rows:
            d.rectangle([0, y, W_, y + row_h - 4], fill=ground + (255,))
            d.text((pad, y + 6), title + ("" if gi == 0 else "  (on a world colour)"), font=font, fill=(217, 210, 245))
            x = pad
            for s, cw in zip(sizes, col_w):
                xx = x
                for img in items:
                    small = _game_size(img, s)
                    out.alpha_composite(small, (xx, y + 30 + (64 - s) // 2))
                    xx += s + gap
                x += cw
            y += row_h
    out.convert("RGB").save(path)
    return path


# ---------------------------------------------------------------------------
# 2.6.0 flat effects (the maintainer's approved preview of 5 Dec 2026): the portal mark, the arrival burst
# (and, through tools/make_fx.py --gold, its gold twin), the milestone pop, the coin strip in parts.tga and the
# paid flash. Shapes, colours, gradient stops and timings are the preview's own SVG and CSS keyframes; each
# sheet plays the preview's whole loop over its frames (frame i at i / (frames - 1) of the loop).
#     python tools/make_media.py portal fx/arrival fx/milestone fx/paid fx/parts
#     python tools/make_fx.py --gold                      # then the gold twin of the new arrival
#     python tools/make_media.py --flatfx-preview tools/flat_effects_preview.png
# ---------------------------------------------------------------------------

FX_UNIT = 0.70  # px of a 128 cell per unit of the preview's 150 grid: the furthest flying bit (about 85 units
                # out) stays inside the cell
FX_VIOLET = ("#A974F5", "#6A35D9")
FX_PINK = ("#9A86FF", "#5B47E6")
FX_GREEN = ("#5BD98E", "#22A35A")
FX_GOLD = ("#FFE07A", "#E2A416")
FX_GOLDRIM = ("#F5C842", "#B9800C")
# the preview's portal spiral (100 grid), as drawn in the approved preview: its arms trail an anticlockwise turn,
# and the map pins turn it anticlockwise, one turn every 4 s (Wuber/UI/Map/Pins.lua; the maintainer, 5 Dec ~17:20,
# after the animated previews: the mark really spins, the preview's way, not the mirrored drawing of #517).
FX_SPIRAL = "M50 50 m0 -4 a4 4 0 1 1 -4 4 a8 8 0 0 1 8 -8 a12 12 0 0 1 12 12 a16 16 0 0 1 -16 16 a20 20 0 0 1 -20 -20 a24 24 0 0 1 24 -24"
FX_STAR = "M50 26 L56 44 L74 50 L56 56 L50 74 L44 56 L26 50 L44 44 Z"
FX_MS_STAR = "M75 52 L81.5 67 L97.5 68.5 L85.5 79 L89 95 L75 86.5 L61 95 L64.5 79 L52.5 68.5 L68.5 67 Z"


def _mat(a=1.0, b=0.0, c=0.0, d=1.0, e=0.0, f=0.0):
    """SVG matrix(a, b, c, d, e, f) as 3x3."""
    import numpy as np
    return np.array([[a, c, e], [b, d, f], [0.0, 0.0, 1.0]])


def _tr(x, y):
    return _mat(e=x, f=y)


def _sc(sx, sy=None):
    return _mat(a=sx, d=sx if sy is None else sy)


def _rot(deg):
    r = math.radians(deg)
    return _mat(math.cos(r), math.sin(r), -math.sin(r), math.cos(r))


def _about(cx, cy, m):
    return _tr(cx, cy) @ m @ _tr(-cx, -cy)


def _xy(m, pts):
    return [(m[0, 0] * x + m[0, 1] * y + m[0, 2], m[1, 0] * x + m[1, 1] * y + m[1, 2]) for x, y in pts]


def _scale_of(m):
    return math.sqrt(abs(m[0, 0] * m[1, 1] - m[0, 1] * m[1, 0]))


def _circle_pts(cx, cy, r, n=240):
    return [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def _rrect_pts(x, y, w, h, rx, n=24):
    rx = min(rx, w / 2.0, h / 2.0)
    pts = []
    for cx, cy, a0 in ((x + w - rx, y + rx, -90), (x + w - rx, y + h - rx, 0), (x + rx, y + h - rx, 90), (x + rx, y + rx, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90.0 * i / n)
            pts.append((cx + rx * math.cos(a), cy + rx * math.sin(a)))
    return pts


def _poly_cov(P, pts):
    m = Image.new("L", (P.size, P.size), 0)
    if len(pts) >= 3:
        ImageDraw.Draw(m).polygon(pts, fill=255)
    return _cov(m)


def _stroke_cov(P, pts, w, closed=False, joins=False):
    """A polyline (canvas px) stroked w px wide, round caps (and round joins at every vertex if joins)."""
    m = Image.new("L", (P.size, P.size), 0)
    if len(pts) < 2 or w <= 0:
        return _cov(m)
    if closed:
        pts = list(pts) + [pts[0], pts[1]]
    d = ImageDraw.Draw(m)
    d.line(pts, fill=255, width=max(1, int(round(w))), joint="curve")
    for qx, qy in (pts if joins else (pts[0], pts[-1])):
        d.ellipse([qx - w / 2.0, qy - w / 2.0, qx + w / 2.0, qy + w / 2.0], fill=255)
    return _cov(m)


def _cut(pts, length):
    """The first length (same units as pts) of a polyline."""
    if length <= 0:
        return []
    out, left = [pts[0]], length
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        seg = math.hypot(x1 - x0, y1 - y0)
        if seg >= left:
            f = left / seg if seg else 0
            out.append((x0 + (x1 - x0) * f, y0 + (y1 - y0) * f))
            return out
        out.append((x1, y1))
        left -= seg
    return out


_GRID = {}


def _vgrad(P, m, box, stops):
    """objectBoundingBox linearGradient x1=0 y1=0 x2=0 y2=1 of a shape whose local bbox is box = (x0, y0, w, h),
    drawn through m (local -> canvas px): (size, size, 3) floats."""
    import numpy as np
    if P.size not in _GRID:
        ys, xs = np.mgrid[0:P.size, 0:P.size].astype(np.float64)
        _GRID[P.size] = (xs + 0.5, ys + 0.5)
    xs, ys = _GRID[P.size]
    inv = np.linalg.inv(m)
    ly = inv[1, 0] * xs + inv[1, 1] * ys + inv[1, 2]
    t = np.clip((ly - box[1]) / box[3], 0, 1)[..., None]
    c0, c1 = _rgb(stops[0]), _rgb(stops[1])
    return c0 * (1 - t) + c1 * t


def _merge(P, Q, alpha):
    """Q (a group drawn on its own) over P at the group's opacity, as SVG does."""
    a = Q.a * alpha
    P.rgb = Q.rgb * alpha + P.rgb * (1 - a)[..., None]
    P.a = a + P.a * (1 - a)


def _bezier(x1, y1, x2, y2):
    """A CSS cubic-bezier timing function."""
    def f(x):
        if x <= 0 or x >= 1:
            return min(1.0, max(0.0, x))
        lo, hi = 0.0, 1.0
        for _ in range(50):
            t = (lo + hi) / 2
            bx = 3 * (1 - t) ** 2 * t * x1 + 3 * (1 - t) * t * t * x2 + t ** 3
            if bx < x:
                lo = t
            else:
                hi = t
        t = (lo + hi) / 2
        return 3 * (1 - t) ** 2 * t * y1 + 3 * (1 - t) * t * t * y2 + t ** 3
    return f


EASE_OUT = _bezier(0.0, 0.0, 0.58, 1.0)
MS_EASE = _bezier(0.2, 0.8, 0.3, 1.0)


def _linear(x):
    return x


def _kf(keys, prop, base, t, ease):
    """CSS keyframes: keys = [(offsets, {prop: value})]; a property missing from 0% or 100% runs from or to
    its own value (base), and keyframes without it are skipped, as browsers do. Values: numbers or tuples."""
    pts = sorted((o, v[prop]) for offs, v in keys for o in offs if prop in v)
    if not pts or pts[0][0] > 0:
        pts.insert(0, (0.0, base))
    if pts[-1][0] < 1:
        pts.append((1.0, base))
    for (o0, v0), (o1, v1) in zip(pts, pts[1:]):
        if o0 <= t <= o1:
            f = ease((t - o0) / (o1 - o0)) if o1 > o0 else 1.0
            if isinstance(v0, tuple):
                return tuple(a + (b - a) * f for a, b in zip(v0, v1))
            return v0 + (v1 - v0) * f
    return pts[-1][1]


def _anim(keys, t, ease, base):
    """Every property of keys at t (base: the element's own values; a keyframe that sets the transform sets
    all of tx, ty, s, rot, missing ones meaning none)."""
    return {p: _kf(keys, p, b, t, ease) for p, b in base.items()}


TRANSFORM0 = {"tx": 0.0, "ty": 0.0, "s": 1.0, "rot": 0.0, "op": 1.0}


def _tf(**kw):
    out = {"tx": 0.0, "ty": 0.0, "ty2": 0.0, "s": 1.0, "rot": 0.0}
    out.update(kw)
    return out


# the preview's @keyframes (percent / 100)
ARR_RING = [((0, .15), {"r": 30.0, "op": 0.0, "sw": 6.0}), ((.18,), {"op": 1.0}), ((.55,), {"r": 76.0, "op": 0.0, "sw": 1.0}), ((1,), {"op": 0.0})]
ARR_DISC = [((0,), _tf(s=0.0)), ((.12,), _tf(s=1.15)), ((.20,), _tf()), ((.70,), _tf()), ((.85, 1), dict(_tf(s=0.0), op=0.0))]
ARR_RAY = [((0, .16), dict(_tf(s=0.2), op=0.0)), ((.20,), {"op": 1.0}), ((.50,), dict(_tf(tx=1.0, ty=1.0), op=0.0)), ((1,), {"op": 0.0})]
ARR_CHECK = [((0, .30), {"off": 40.0, "op": 0.0}), ((.32,), {"op": 1.0}), ((.48, .70), {"off": 0.0, "op": 1.0}), ((.85, 1), {"op": 0.0})]
ARR_SWIRL = [((0, .30), {"op": 1.0}), ((.36, 1), {"op": 0.0})]
MS_TILE = [((0,), _tf(s=0.0, rot=-12.0)), ((.14,), _tf(s=1.18, rot=4.0)), ((.24,), _tf()), ((.80,), _tf()), ((.92, 1), dict(_tf(s=0.0), op=0.0))]
MS_BIT = [((0, .14), dict(_tf(), op=0.0)), ((.18,), {"op": 1.0}), ((.55,), dict(_tf(tx=1.0, ty=1.0, rot=1.0), op=0.0)), ((1,), {"op": 0.0})]
PD_TILE = [((0,), _tf(s=0.0)), ((.14,), _tf(s=1.15)), ((.24,), _tf()), ((.75,), _tf()), ((.90, 1), dict(_tf(s=0.0), op=0.0))]
PD_COIN = [((0, .12), dict(_tf(s=0.3), op=0.0)), ((.18,), {"op": 1.0}), ((.50,), dict(_tf(tx=1.0, ty=1.0), op=1.0)),
           ((.62, 1), dict(_tf(tx=1.0, ty=1.0, ty2=1.0, s=0.8), op=0.0))]


def _flight(keys, t, ease, dx, dy, drot=0.0, extra_dy=0.0):
    """A flying bit's keyframes, whose translate (and rotate) end values are the element's own CSS variables:
    the tables hold 1.0 where the variable goes."""
    v = _anim(keys, t, ease, dict(TRANSFORM0, ty2=0.0))
    return v["tx"] * dx, v["ty"] * dy + v["ty2"] * extra_dy, v["s"], v["rot"] * drot, v["op"]


def _fx_view(cell=128, unit=FX_UNIT, centre=75.0):
    """The preview's grid (centre at 75) -> canvas px of a supersampled cell."""
    return _tr(cell * SS / 2.0, cell * SS / 2.0) @ _sc(unit * SS) @ _tr(-centre, -centre)


def _fill_circle(P, m, cx, cy, r, colour, alpha=1.0):
    cov = _poly_cov(P, _xy(m, _circle_pts(cx, cy, r)))
    rgb = _vgrad(P, m, (cx - r, cy - r, 2 * r, 2 * r), colour) if isinstance(colour, tuple) else _rgb(colour)
    P.over(cov, rgb, alpha)


def _ring(P, m, cx, cy, r, sw, colour="#ffffff", alpha=1.0):
    import numpy as np
    outer = _poly_cov(P, _xy(m, _circle_pts(cx, cy, r + sw / 2.0)))
    inner = _poly_cov(P, _xy(m, _circle_pts(cx, cy, r - sw / 2.0))) if r - sw / 2.0 > 0 else 0
    P.over(np.clip(outer - inner, 0, 1), _rgb(colour), alpha)


def _stroke(P, m, d_or_pts, width, colour="#ffffff", alpha=1.0, upto=None, joins=False):
    pts = d_or_pts if isinstance(d_or_pts, list) else svg_subpaths(d_or_pts)[0][0]
    if upto is not None:
        pts = _cut(pts, upto)
    if len(pts) < 2:
        return
    P.over(_stroke_cov(P, _xy(m, pts), width * _scale_of(m), joins=joins), _rgb(colour), alpha)


def _spiral_pts():
    return svg_subpaths(FX_SPIRAL)[0][0]


def portal_mark(px=256, stroke=9.0, disc=FX_VIOLET):
    """Media/portal.tga: the violet disc (r 46 of 100, #A974F5 -> #6A35D9), its white rim (r 44, 2 wide, 0.9 as
    the preview's CSS draws it) and the white two-turn spiral (round caps, the preview's 32 px weight so it still
    reads at 18-20 px), the preview's own (not mirrored): it trails the anticlockwise turn the map pins give it.
    disc: the disc's two colours, top to bottom (Media/portal_gold.tga gives GOLD_DISC; nothing else differs)."""
    P = Paint(px)
    m = _sc(px * SS / 100.0)
    _fill_circle(P, m, 50, 50, 46, disc)
    _ring(P, m, 50, 50, 44, 2.0, alpha=0.9)
    _stroke(P, m, _spiral_pts(), stroke)
    return P.image()


def _burst_ring(P, m, t, ease=EASE_OUT):
    v = _anim(ARR_RING, t, ease, {"r": 30.0, "op": 1.0, "sw": 1.0})
    if v["op"] > 0.002:
        _ring(P, m, 75, 75, v["r"], v["sw"], alpha=v["op"])


def _rect_bit(P, m, x, y, w, h, rx, colour, tx, ty, s, rot, op):
    cx, cy = x + w / 2.0, y + h / 2.0
    mm = m @ _tr(cx + tx, cy + ty) @ _rot(rot) @ _sc(s) @ _tr(-cx, -cy)
    P.over(_poly_cov(P, _xy(mm, _rrect_pts(x, y, w, h, rx))), _rgb(colour), op)


def _dot_bit(P, m, cx, cy, r, colour, tx, ty, s, op):
    P.over(_poly_cov(P, _xy(m, _circle_pts(cx + tx, cy + ty, r * s, 96))), _rgb(colour), op)


ARR_RAYS = [  # rect x, y, w, h, colour, --x, --y
    (72, 18, 6, 16, "#F9C53E", 0, -26), (72, 116, 6, 16, "#CD7DF5", 0, 26),
    (18, 72, 16, 6, "#CD7DF5", -26, 0), (116, 72, 16, 6, "#F9C53E", 26, 0)]
ARR_DOTS = [(36, 36, "#ffffff", -18, -18), (114, 36, "#F9C53E", 18, -18), (36, 114, "#F9C53E", -18, 18), (114, 114, "#ffffff", 18, 18)]


def arrival_frame(t, cell=128):
    """One frame of the arrival at t (0..1 of the preview's 2.4 s loop): the white ring burst, four rounded rays
    and four dots flying out, the violet disc popping in (overshoot) with its rim, the swirl, then the white tick
    drawing itself, and all closing."""
    P = Paint(cell)
    m = _fx_view(cell)
    _burst_ring(P, m, t)
    for x, y, w, h, col, dx, dy in ARR_RAYS:
        tx, ty, s, _, op = _flight(ARR_RAY, t, EASE_OUT, dx, dy)
        if op > 0.002:
            _rect_bit(P, m, x, y, w, h, 3, col, tx, ty, s, 0, op)
    for cx, cy, col, dx, dy in ARR_DOTS:
        tx, ty, s, _, op = _flight(ARR_RAY, t, EASE_OUT, dx, dy)
        if op > 0.002:
            _dot_bit(P, m, cx, cy, 4, col, tx, ty, s, op)
    d = _anim(ARR_DISC, t, EASE_OUT, TRANSFORM0)
    if d["s"] > 0.002 and d["op"] > 0.002:
        Q = Paint(cell)
        md = m @ _about(75, 75, _sc(d["s"]))
        _fill_circle(Q, md, 75, 75, 34, FX_VIOLET)
        _ring(Q, md, 75, 75, 32.5, 1.5, alpha=0.9)
        sw = _anim(ARR_SWIRL, t, _linear, {"op": 1.0})["op"]
        if sw > 0.002:
            _stroke(Q, md @ _tr(37.5, 37.5) @ _sc(0.75), _spiral_pts(), 8.0, alpha=sw)
        ck = _anim(ARR_CHECK, t, EASE_OUT, {"off": 0.0, "op": 1.0})
        if ck["op"] > 0.002:
            _stroke(Q, md, "M61 76 L71 86 L90 65", 7.0, alpha=ck["op"], upto=40.0 - ck["off"], joins=True)
        _merge(P, Q, d["op"])
    return P.image()


MS_BITS = [  # kind, x/cx, y/cy, colour, --x, --y, --r
    ("rect", 70, 30, "#F9C53E", -6, -30, 120), ("rect", 112, 56, "#EC4F9A", 28, -14, 200),
    ("dot", 114, 102, "#2BC7B4", 26, 20, 0), ("rect", 68, 114, "#A974F5", 4, 30, 160),
    ("dot", 34, 96, "#F9C53E", -28, 16, 0), ("rect", 28, 52, "#2BC7B4", -26, -18, 240)]


def milestone_frame(t, cell=128, tile=FX_PINK, bits=None):
    """One frame of the milestone pop at t (0..1 of the preview's 2.6 s loop): the round tile (#9A86FF ->
    #5B47E6, white star) springs in with a tilt, a white ring bursts, six flat confetti bits fly out.
    tile, bits: the tile's two colours and the six bits' colours (the gold pop, Media/fx/milestone_gold.tga)."""
    P = Paint(cell)
    m = _fx_view(cell)
    _burst_ring(P, m, t)
    for n, (kind, x, y, col, dx, dy, dr) in enumerate(MS_BITS):
        if bits:
            col = bits[n]
        tx, ty, s, rot, op = _flight(MS_BIT, t, EASE_OUT, dx, dy, dr)
        if op <= 0.002:
            continue
        if kind == "rect":
            _rect_bit(P, m, x, y, 10, 5, 2.5, col, tx, ty, s, rot, op)
        else:
            _dot_bit(P, m, x, y, 4, col, tx, ty, s, op)
    v = _anim(MS_TILE, t, MS_EASE, TRANSFORM0)
    if v["s"] > 0.002 and v["op"] > 0.002:
        Q = Paint(cell)
        mt = m @ _about(75, 75, _rot(v["rot"]) @ _sc(v["s"]))
        _fill_circle(Q, mt, 75, 75, 34, tile)
        star = svg_subpaths(FX_MS_STAR)[0][0]
        Q.over(_poly_cov(Q, _xy(mt, star)), WHITE_F)
        Q.over(_stroke_cov(Q, _xy(mt, star), 3.0 * _scale_of(mt), closed=True, joins=True), WHITE_F)
        _merge(P, Q, v["op"])
    return P.image()


def _coin(P, m):
    """The preview's coin (100 grid, centre 50): gold rim (r 46), gold face (r 38), white four-point star
    (0.92), the light top edge (an arc, white 0.35, 3 wide)."""
    _fill_circle(P, m, 50, 50, 46, FX_GOLDRIM)
    _fill_circle(P, m, 50, 50, 38, FX_GOLD)
    P.over(_poly_cov(P, _xy(m, svg_subpaths(FX_STAR)[0][0])), WHITE_F, 0.92)
    _stroke(P, m, "M14 40 a38 38 0 0 1 72 0", 3.0, alpha=0.35)


PD_COINS = [(-40, -36), (0, -52), (40, -36)]


def paid_frame(t, cell=128):
    """One frame of the paid flash at t (0..1 of the preview's 2.4 s loop): the white ring pulse, three flat
    coins popping up and dropping away behind the green tile (#5BD98E -> #22A35A) with its white tick."""
    P = Paint(cell)
    m = _fx_view(cell)
    _burst_ring(P, m, t)
    for dx, dy in PD_COINS:
        tx, ty, s, _, op = _flight(PD_COIN, t, EASE_OUT, dx, dy, extra_dy=18.0)
        if op <= 0.002:
            continue
        Q = Paint(cell)
        _coin(Q, m @ _tr(75 + tx, 75 + ty) @ _sc(s) @ _tr(-75, -75) @ _tr(64, 64) @ _sc(0.22))
        _merge(P, Q, op)
    v = _anim(PD_TILE, t, EASE_OUT, TRANSFORM0)
    if v["s"] > 0.002 and v["op"] > 0.002:
        Q = Paint(cell)
        mt = m @ _about(75, 75, _sc(v["s"]))
        Q.over(_poly_cov(Q, _xy(mt, _rrect_pts(45, 45, 60, 60, 16))), _vgrad(Q, mt, (45, 45, 60, 60), FX_GREEN))
        _stroke(Q, mt, "M60 76 L70 86 L91 64", 8.0, joins=True)
        _merge(P, Q, v["op"])
    return P.image()


def _oneshot(frame, frames, cols, rows, cell=128):
    return _sheet([frame(i / float(frames - 1), cell) for i in range(frames)], cols, rows, cell)


def arrival_sheet():
    """Media/fx/arrival.tga: 1024x512, 8x4 cells of 128, 32 frames (BOOKS.arrival, 20 fps), straight alpha on clear
    ground for BLEND (flat art: ADD would wash it white over bright ground)."""
    return _oneshot(arrival_frame, 32, 8, 4)


def milestone_sheet():
    """Media/fx/milestone.tga: 512x512, 4x4 cells of 128, 16 frames (BOOKS.milestone, 20 fps), straight alpha on
    clear ground for BLEND."""
    return _oneshot(milestone_frame, 16, 4, 4)


def paid_sheet():
    """Media/fx/paid.tga (new): 512x512, 4x4 cells of 128, 16 frames (BOOKS.paid, 20 fps), straight alpha on clear
    ground for BLEND."""
    return _oneshot(paid_frame, 16, 4, 4)


COIN_WIDTHS = [1.0, 0.54, 0.08, 0.54, 1.0, 0.54, 0.08, 0.54]  # the preview's flip: scaleX 1 -> .08 -> 1, linear


def coin_frames(px=64, r=30.0):
    """The coin's 8 frames (64 px, the coin r px): the flat coin narrowed by width (COIN_WIDTHS) about its centre."""
    import numpy as np
    P = Paint(px)
    _coin(P, _tr(px * SS / 2.0, px * SS / 2.0) @ _sc(r * SS / 46.0) @ _tr(-50, -50))
    size = P.size
    xs = np.arange(size) + 0.5
    out = []
    for w in COIN_WIDTHS:
        Q = Paint(px)
        src = (xs - size / 2.0) / w + size / 2.0 - 0.5
        i0 = np.floor(src).astype(int)
        f = src - i0
        ok_ = (i0 >= 0) & (i0 < size - 1)
        i0c = np.clip(i0, 0, size - 2)
        Q.a = np.where(ok_, P.a[:, i0c] * (1 - f) + P.a[:, i0c + 1] * f, 0)
        Q.rgb = np.where(ok_[None, :, None], P.rgb[:, i0c] * (1 - f)[None, :, None] + P.rgb[:, i0c + 1] * f[None, :, None], 0)
        out.append(Q.image())
    return out


def parts_with_coin():
    """Media/fx/parts.tga with the flat coin in rows 192-255 (8 frames of 64, SHEETS.coins); rows 0-191 (glow,
    ring, flare, star, spark, mote, streak, twinkle) are copied byte for byte from the sheet on disk."""
    path = os.path.join(OUT, "fx", "parts.tga")
    sheet = Image.open(path)
    sheet.load()
    sheet = sheet.convert("RGBA")
    assert sheet.size == (512, 256), sheet.size
    strip = Image.new("RGBA", (512, 64), (0, 0, 0, 0))
    for i, img in enumerate(coin_frames()):
        strip.paste(img, (i * 64, 0))
    sheet.paste(strip, (0, 192))
    return sheet


FLATFX_TEXTURES = [("fx/arrival", arrival_sheet), ("fx/milestone", milestone_sheet), ("fx/paid", paid_sheet),
                   ("fx/parts", parts_with_coin)]


def _cells(path, cell, cols, idx, y0=0):
    sheet = Image.open(path)
    sheet.load()
    sheet = sheet.convert("RGBA")
    return [sheet.crop(((i % cols) * cell, y0 + (i // cols) * cell, (i % cols + 1) * cell, y0 + (i // cols + 1) * cell)) for i in idx]


def flatfx_preview(path):
    """A PNG of every flat effect at its in-game sizes, read back from the written files: the portal mark at 64,
    32, 20 and 18 px; frames of the arrival (and gold) at 260 px, the milestone at 220 and the paid flash at 130
    (the effects' sizes in Effects.lua, BLEND on the night card and on a world colour); the coin's 8 frames at
    48 and 22 px (the shower's and the paid burst's coins)."""
    inter = os.path.join(OUT, "fonts", "Inter-Regular.ttf")
    font = ImageFont.truetype(inter, 16)
    head = ImageFont.truetype(INTER_BOLD, 22)
    fx = os.path.join(OUT, "fx")
    grounds = [(0x17, 0x14, 0x2B), (0x6B, 0x74, 0x5A)]
    rows = [
        ("Arrival (fx/arrival, BLEND, 260 px): frames 2, 4, 6, 9, 13, 18, 24", 260,
         _cells(os.path.join(fx, "arrival.tga"), 128, 8, [2, 4, 6, 9, 13, 18, 24]), True),
        ("Arrival, founder gold (fx/arrival_gold, BLEND, 260 px)", 260,
         _cells(os.path.join(fx, "arrival_gold.tga"), 128, 8, [2, 4, 6, 9, 13, 18, 24]), True),
        ("Milestone pop (fx/milestone, BLEND, 220 px): frames 1-7, 10, 13", 220,
         _cells(os.path.join(fx, "milestone.tga"), 128, 4, [1, 2, 3, 4, 5, 7, 10, 13]), True),
        ("Paid flash (fx/paid, new, BLEND, 130 px): frames 1-11, 13", 130,
         _cells(os.path.join(fx, "paid.tga"), 128, 4, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13]), True),
        ("Coin (fx/parts rows 192-255): its 8 frames at 48 px, then at 22 px", 48,
         _cells(os.path.join(fx, "parts.tga"), 64, 8, range(8), 192), False),
    ]
    portal_img = Image.open(os.path.join(OUT, "portal.tga"))
    portal_img.load()
    portal_img = portal_img.convert("RGBA")
    pad, gap = 24, 12
    W_ = max(pad * 2 + len(items) * (size + gap) for _, size, items, _ in rows) + 40
    blocks = []
    y = pad + 40
    for ground in grounds:
        blocks.append(("Portal mark (Media/portal.tga; the map pins turn it anticlockwise, 4 s a turn) at 64, 32, 20, 18 px",
                       ground, y, 64 + 46))
        y += 64 + 46
        for title, size, items, single in rows:
            h = size + 46 + (30 if title.startswith("Coin") else 0)
            blocks.append((title, ground, y, h))
            y += h
    H_ = y + pad
    out = Image.new("RGB", (W_, H_), (0x0E, 0x0C, 0x1D))
    d = ImageDraw.Draw(out)
    d.text((pad, pad), "Wuber 2.6.0 flat effects, at their in-game sizes (top: the night card; below: a world colour)",
           font=head, fill=(242, 238, 255))
    bi = 0
    for ground in grounds:
        title, _, y, h = blocks[bi]
        bi += 1
        d.rectangle([0, y, W_, y + h - 4], fill=ground)
        d.text((pad, y + 6), title, font=font, fill=(217, 210, 245))
        x = pad
        for s in (64, 32, 20, 18):
            small = _game_size(portal_img, s)
            out.paste(small, (x, y + 32 + (64 - s) // 2), small)
            x += s + gap * 2
        for title, size, items, single in rows:
            _, _, y, h = blocks[bi]
            bi += 1
            d.rectangle([0, y, W_, y + h - 4], fill=ground)
            d.text((pad, y + 6), title, font=font, fill=(217, 210, 245))
            x = pad
            sizes = (size,) if single else (size, 22)
            yy = y + 32
            for s in sizes:
                x = pad
                for img in items:
                    big = img.resize((s, s), Image.BILINEAR) if s > img.size[0] else _game_size(img, s)
                    out.paste(big, (x, yy), big)  # BLEND: straight alpha over the ground
                    x += s + gap
                yy += s + 8
    out.save(path)
    return path


# ---------------------------------------------------------------------------
# The soul shard (2.6.0): Media/soulshard.tga, the maintainer's design C, a still picture in colour
# ---------------------------------------------------------------------------

SHARD_BOX = 16  # the design's own box: 16 x 16 units, x to the right, y down (already flipped)
SHARD_OUTLINE = [(7, 1), (3, 4), (4, 10), (9, 15), (13, 12), (12, 6)]
SHARD_FACETS = [  # painted in this order
    ([(7, 1), (12, 6), (8, 8)], "ff86f1"),
    ([(7, 1), (3, 4), (4, 10), (8, 8)], "d62fc4"),
    ([(12, 6), (13, 12), (9, 15), (8, 8)], "6e0f6a"),
    ([(8, 8), (4, 10), (9, 15)], "a3189a"),
]


def soulshard(px=64):
    """Media/soulshard.tga: the soul shard, design C (a glow, the outline, four facets, a highlight), drawn from the
    16-unit design at px/16 pixels a unit (supersampled), transparent outside. Colour art, not a tintable white glyph."""
    ss = 8
    n = px * ss
    u = n / float(SHARD_BOX)
    def pt(p):
        return (p[0] * u, p[1] * u)
    def layer():
        return Image.new("RGBA", (n, n), (0, 0, 0, 0))
    out = layer()
    # 1. glow: a circle at (8, 8), radius 8, #ff4fe6 at 55% in the middle, easing to 0% at the edge of the box.
    # r is measured exactly (0 in the middle, 1 at radius 8 units): Image.radial_gradient reaches only ~181/255 at
    # the inscribed circle, so the old ramp stopped at ~16% there and the disc mask cut it into a hard-edged disc.
    # The alpha holds full strength out to r = 0.45 (behind the crystal) and then falls with a smoothstep, so it
    # reaches 0 with no step and no kink: a haze, not a disc. Straight alpha; the RGB stays #ff4fe6 throughout.
    import numpy as np
    yy, xx = np.mgrid[0:n, 0:n]
    r = np.hypot(xx + 0.5 - n / 2.0, yy + 0.5 - n / 2.0) / (n / 2.0)
    t = np.clip((r - 0.45) / 0.55, 0.0, 1.0)
    glow_a = Image.fromarray(np.round(255 * 0.55 * (1 - t * t * (3 - 2 * t))).astype(np.uint8), "L")
    glow = Image.new("RGBA", (n, n), hexrgb("ff4fe6") + (0,))
    glow.putalpha(glow_a)
    out = Image.alpha_composite(out, glow)
    # 2. outline: the polygon, no fill, #1a0418, 1.2 wide, round joins
    ol = layer()
    d = ImageDraw.Draw(ol)
    pts = [pt(p) for p in SHARD_OUTLINE]
    w = 1.2 * u
    ink = hexrgb("1a0418") + (255,)
    d.line(pts + [pts[0]], fill=ink, width=int(round(w)))
    for x, y in pts:  # the round joins
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=ink)
    out = Image.alpha_composite(out, ol)
    # 3. facets
    for poly, colour in SHARD_FACETS:
        fl = layer()
        ImageDraw.Draw(fl).polygon([pt(p) for p in poly], fill=hexrgb(colour) + (255,))
        out = Image.alpha_composite(out, fl)
    # 4. highlight: (7.4, 2.6) to (10, 5.6), #ffe6fb, 1 wide, round caps
    hl = layer()
    d = ImageDraw.Draw(hl)
    a, b = pt((7.4, 2.6)), pt((10, 5.6))
    w = 1.0 * u
    white = hexrgb("ffe6fb") + (255,)
    d.line([a, b], fill=white, width=int(round(w)))
    for x, y in (a, b):
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=white)
    out = Image.alpha_composite(out, hl)
    return bleed(out.reduce(ss))


# ---------------------------------------------------------------------------
# The gold crown (a special rank): the founder's crown again, in gold, with a warm glint that sweeps across as it turns
# ---------------------------------------------------------------------------
# The founder's crown (Media/fx/crown.tga) is a Blender Cycles render (tools/fx/crown_blend.py, packed by
# tools/make_fx.py), not flat art. The gold one is the same model, the same turn and the same camera rendered with a
# gold skin (crown_blend.py's "gold" variant) and packed here on the founder's grid: 512 x 256, 8 x 4 cells of 64
# with a 2 px clear gutter, 32 frames = one 72 degree turn (five-fold symmetry: the loop has no seam), drawn with
# BLEND (straight alpha). Frame 0, the rest frame and the tooltip icon, carries no glint.
#
#     python tools/make_media.py --crown-gold [--big] [--rerender] [--frames DIR] [--preview PNG]
CROWN_GOLD = {"name": "crown_gold", "cell": 64, "content": 60, "cols": 8, "rows": 4, "frames": 32, "res": 240, "samples": 40}
# The celebration's big crown (--big): the same 32 frames at 96 px a cell, ten across, in a 1024 x 512 sheet (the
# last 64 columns and the rows under the fourth stay clear), so the crown is still crisp at a fifth of the screen.
CROWN_GOLD_BIG = {"name": "crown_gold_big", "cell": 96, "content": 92, "cols": 10, "rows": 4, "w": 1024, "h": 512, "frames": 32,
                  "res": 496, "samples": 48}
CROWN_GOLD_HALO = (1.0, 0.76, 0.28)    # the soft halo round it (the founder's is violet)
CROWN_GOLD_GLINT = (1.0, 0.94, 0.72)   # the light that sweeps across
CROWN_GOLD_SWEEP = (0.16, 0.78)        # the part of the loop the glint crosses in (it is gone again before the loop ends)


def crown_gold_work(c=None):
    import tempfile
    return os.path.join(tempfile.gettempdir(), "wuber-fx", (c or CROWN_GOLD)["name"])


def _fblur(a, sigma):
    """A Gaussian blur of a float array, (h, w) or (h, w, n)."""
    import numpy as np
    r = int(math.ceil(3 * sigma))
    taps = np.exp(-0.5 * (np.arange(-r, r + 1) / float(sigma)) ** 2)
    taps /= taps.sum()
    out = a.astype(np.float64)
    for axis in (0, 1):  # separable; beyond the edge is clear
        pad = [(0, 0)] * out.ndim
        pad[axis] = (r, r)
        p = np.pad(out, pad)
        n = out.shape[axis]
        acc = np.zeros_like(out)
        for j, w in enumerate(taps):
            acc += w * np.take(p, range(j, j + n), axis=axis)
        out = acc
    return out


def crown_gold_glint(index, frames=32, content=60):
    """The glint's strength 0..1 over a content x content cell for frame index: a band of light leaning like "/",
    with a bright core and a soft skirt, that enters from the left and leaves on the right inside CROWN_GOLD_SWEEP.
    Outside the sweep (frame 0 too) it is zero everywhere."""
    import numpy as np
    u = (index % frames) / float(frames)
    u0, u1 = CROWN_GOLD_SWEEP
    if not u0 < u < u1:
        return np.zeros((content, content))
    s = (u - u0) / (u1 - u0)
    ys, xs = np.mgrid[0:content, 0:content].astype(np.float64)
    q = (xs + 0.5) / content - 0.38 * ((ys + 0.5) / content - 0.5)
    c = -0.30 + 1.60 * s
    band = np.exp(-((q - c) / 0.085) ** 2) + 0.55 * np.exp(-((q - c) / 0.20) ** 2)
    return np.clip(band * math.sin(math.pi * s) ** 0.6, 0, 1)


def crown_gold_frame(path, index, frames=32, content=60):
    """One Blender frame -> a game cell's content: scaled down (premultiplied), the glint laid on the metal (brightest
    where it already shines), and behind it a soft gold halo and the bloom of its own highlights. Straight alpha."""
    import numpy as np
    src = np.asarray(Image.open(path).convert("RGBA"), dtype=np.float64) / 255.0
    src[..., :3] *= src[..., 3:4]
    P = np.dstack([np.asarray(Image.fromarray(src[..., i].astype(np.float32), "F").resize((content, content), Image.LANCZOS),
                              dtype=np.float64) for i in range(4)])
    P = np.clip(P, 0, 1)
    a = P[..., 3]
    col = np.clip(P[..., :3] / np.maximum(a, 1e-3)[..., None], 0, 1)
    weights = np.array([0.30, 0.55, 0.15])
    lum = col @ weights
    k = crown_gold_glint(index, frames, content) * (0.30 + 0.70 * np.clip(lum, 0, 1) ** 1.4) * 0.62
    col = np.clip(col + (np.asarray(CROWN_GOLD_GLINT) - col) * k[..., None] + 0.10 * k[..., None], 0, 1)
    lum = col @ weights
    P = np.dstack([col * a[..., None], a])
    z = content / 60.0  # the halo and bloom keep their look at any cell size
    bright = np.clip(lum - 0.62, 0, None)[..., None] * col * a[..., None]
    g = 0.9 * _fblur(bright, 1.2 * z) + 0.7 * _fblur(bright, 3.0 * z)
    g += _fblur(a, 2.6 * z)[..., None] * np.asarray(CROWN_GOLD_HALO) * 0.36
    ga = np.clip(g.max(axis=2), 0, 0.85)
    G = np.dstack([np.clip(g / np.maximum(ga, 1e-3)[..., None], 0, 1) * ga[..., None], ga])
    out = np.clip(P + G * (1 - a[..., None]), 0, 1)
    oa = out[..., 3]
    rgb = np.where(oa[..., None] > 1e-4, out[..., :3] / np.maximum(oa, 1e-4)[..., None], 0)
    arr = np.dstack([np.clip(rgb, 0, 1) * 255, oa * 255])
    return Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), "RGBA")


def crown_gold_sheet(work=None, c=None):
    """Media/fx/crown_gold.tga from the Blender frames f00.png .. f31.png in work (crown_gold_render makes them); with
    c = CROWN_GOLD_BIG the celebration's big crown, Media/fx/crown_gold_big.tga. Clear pixels next to the art take its
    colour (bleed: no fringe when the game filters); the rest of the clear is one gold, which the file's run-length
    packing folds away."""
    import numpy as np
    c = c or CROWN_GOLD
    work = work or crown_gold_work(c)
    sheet = Image.new("RGBA", (c.get("w", c["cols"] * c["cell"]), c.get("h", c["rows"] * c["cell"])), (0, 0, 0, 0))
    pad = (c["cell"] - c["content"]) // 2
    for i in range(c["frames"]):
        fr = crown_gold_frame(os.path.join(work, "f%02d.png" % i), i, c["frames"], c["content"])
        sheet.paste(fr, ((i % c["cols"]) * c["cell"] + pad, (i // c["cols"]) * c["cell"] + pad))
    arr = np.asarray(bleed(sheet)).copy()
    reach = 2 * int(round(3 * c["content"] / 60.0)) + 1
    near = np.asarray(sheet.getchannel("A").point(lambda v: 255 if v else 0).filter(ImageFilter.MaxFilter(reach))) > 0
    arr[~near, :3] = (226, 164, 22)
    return Image.fromarray(arr, "RGBA")


def crown_gold_render(work=None, rerender=False, c=None):
    """Renders the gold crown's 32 frames with Blender (hidden, below-normal priority) unless they are there."""
    import subprocess
    c = c or CROWN_GOLD
    work = work or crown_gold_work(c)
    have = all(os.path.exists(os.path.join(work, "f%02d.png" % i)) for i in range(c["frames"]))
    if have and not rerender:
        return work
    cmd = [sys.executable, os.path.join(HERE, "fx", "run_blender.py"), "crown_blend.py", work,
           str(c["frames"]), str(c["res"]), str(c["samples"]), "gold"]
    if subprocess.run(cmd).returncode != 0:
        raise SystemExit("crown_blend.py failed: see blender.log in " + work)
    return work


def crown_gold_preview(path):
    """A picture for people: the founder's crown above, the gold one below, eight frames of the turn at twice the size."""
    c = CROWN_GOLD
    sheets = [Image.open(os.path.join(OUT, "fx", n + ".tga")).convert("RGBA") for n in ("crown", "crown_gold")]
    cell, big = c["cell"], c["cell"] * 2
    img = Image.new("RGBA", (8 * big + 16, 2 * big + 24), (11, 11, 22, 255))
    for r, sh in enumerate(sheets):
        for k in range(8):
            i = k * 4
            fr = sh.crop(((i % 8) * cell, (i // 8) * cell, (i % 8 + 1) * cell, (i // 8 + 1) * cell)).resize((big, big), Image.BILINEAR)
            img.alpha_composite(fr, (8 + k * big, 8 + r * (big + 8)))
    img.convert("RGB").save(path)
    return path


def crown_gold_main(args):
    """python tools/make_media.py --crown-gold [--big] [--rerender] [--frames DIR] [--preview PNG]"""
    import importlib.util
    c = CROWN_GOLD_BIG if "--big" in args else CROWN_GOLD
    work = args[args.index("--frames") + 1] if "--frames" in args else None
    work = crown_gold_render(work, "--rerender" in args, c)
    img = crown_gold_sheet(work, c)
    path = os.path.join(OUT, "fx", c["name"] + ".tga")
    write_tga(img, path)
    line = check("fx/" + c["name"], img)
    spec = importlib.util.spec_from_file_location("tga_rle", os.path.join(HERE, "art", "tga_rle.py"))
    rle = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(rle)
    before, after, _ = rle.compress_file(path)  # lossless, checked by decoding it again
    print(line)
    print("packed: %d -> %d bytes" % (before, after))
    if "--preview" in args:
        print(crown_gold_preview(args[args.index("--preview") + 1]))
    return 0


# ---------------------------------------------------------------------------
# The gold marks (a special rank): the flat marks Wuber draws for that rank, again in the gold crown's gold
# ---------------------------------------------------------------------------
# The same flat phone shapes as everyone's (the portal mark, the milestone pop, the badge tiles, the title medals),
# with gold where the colour was: nothing is redrawn, moved or resized, so each gold mark sits exactly where the
# usual one does. The golds are the coin's and the gold rider medal's, deepened a step so the one white glyph still
# reads at 14 px, and they sit beside the gold crown (Media/fx/crown_gold.tga) without a jump in hue.
#
#     python tools/make_media.py --gold-marks [--preview PNG]
#
#   Media/portal_gold.tga        128 x 128: the portal mark on a gold disc (a gold-rank driver's map pin)
#   Media/fx/milestone_gold.tga  512 x 512, 4 x 4 cells of 128, 16 frames: the milestone pop with a gold tile and gold,
#                                cream and white confetti (the grid and timing of Media/fx/milestone.tga)
#   Media/fx/marks_gold.tga      512 x 128, 8 x 2 cells of 64, flat stills (one frame each):
#                                cells 0-5 the six driver badges on gold tiles (FX.BADGE_IDS order), cell 6 the
#                                milestone's round tile in gold (the pop card's tile), cell 7 clear,
#                                cells 8-12 the five rank medals in gold (FX.TITLE_IDS order without the founder's,
#                                who keeps the violet crest), cells 13-15 clear
#   Media/fx/title_emblems_top_gold.tga  1024 x 512: the eleven top rank medals in gold, on the grid and with the ten
#                                frames of Media/fx/title_emblems_top.tga
GOLD_DISC = ("#FFCF52", "#C17F08")                # a round face, top to bottom: the pin's disc, the pop's tile
GOLD_TILE = ("#FFCE4F", "#BD7B08")                # a tile, top-left to bottom-right
GOLD_RING = ("#FFF6D0", "#F9C53E", "#A86D00")     # a medal's rim (the gold rider medal's)
GOLD_FACE = ("#F3B92F", "#A56B00")                # a medal's face
GOLD_BITS = ["#F9C53E", "#FFFFFF", "#FFE9A8", "#E2A416", "#FFF6DC", "#FFB833"]  # the pop's six confetti bits
GOLD_BADGE_CELLS = ("bolt", "star", "flame", "moon", "crystal", "skull")        # cells 0-5
GOLD_TILE_CELL = 6
GOLD_TITLE_CELLS = ("learner", "cabbie", "black_cab", "chauffeur", "knowledge")  # cells 8-12
GOLD_TITLE_FIRST = 8
GOLD_PIN_PX = 128                                 # Media/portal.tga's shipped size (drawn at 256, then right-sized)


def portal_gold():
    """Media/portal_gold.tga: the portal mark with a gold disc; the white rim and spiral are the violet mark's own."""
    return portal_mark(disc=GOLD_DISC)


def milestone_gold_sheet():
    """Media/fx/milestone_gold.tga: the milestone pop's 16 frames with the gold tile and gold confetti."""
    return _oneshot(lambda t, cell: milestone_frame(t, cell, GOLD_DISC, GOLD_BITS), 16, 4, 4)


def gold_badge(bid, px=64):
    """A driver badge on a gold tile: phone_badge's tile and glyph, the tile's colours gold."""
    P = Paint(px)
    paint_tile(P, BADGE_SIDE * px / 64.0, GOLD_TILE)
    paint_glyph(P, BADGE_SIDE * px / 64.0, BADGE_GLYPH, PG[bid])
    return P.image()


def gold_title(tid, px=64):
    """A rank medal in gold: phone_title's ring, face and glyph, the ring and the face gold."""
    _, _, fill_key, stroke_key = PHONE_TITLES[tid]
    P = Paint(px)
    paint_medal(P, MEDAL_SIDE * px / 64.0, GOLD_RING, GOLD_FACE, PG.get(fill_key, ""), PS.get(stroke_key, ""), 2.2)
    return P.image()


def gold_ms_tile(px=64):
    """The milestone's round tile in gold (ms_tile's shape; the white glyph is laid over it by the addon)."""
    P = Paint(px)
    paint_tile(P, px - 2, GOLD_TILE, "circle", 1.5 / 76.0, 0.4)
    return P.image()


def gold_top_title(tid, frame=0, px=64):
    """A top rank's medal (rungs 6..16) in gold: phone_top_title's own shape, glyph and shine, the ring and the face gold."""
    spec = dict(PHONE_TOP_TITLES[tid], ring=GOLD_RING, face=GOLD_FACE, shine_col="#ffffff")
    if spec["collar"]:
        spec["collar"] = ("#FFF2B8", "#9A5F00")
    if spec["trim"]:
        spec["trim"] = "#FFF0B0"
    if spec.get("face_glow"):
        spec["face_glow"] = ("#FFF2B0", spec["face_glow"][1])
    return phone_top_title(tid, frame, px, spec)


def title_top_gold_sheet():
    """Media/fx/title_emblems_top_gold.tga: the grid and frames of Media/fx/title_emblems_top.tga, every medal in gold."""
    return _sheet([gold_top_title(tid, f) for tid in PHONE_TOP_ORDER for f in range(10)], 16, 8, 64)


def marks_gold_sheet():
    """Media/fx/marks_gold.tga: 512 x 128, 8 x 2 cells of 64 (the layout is in the block comment above)."""
    clear = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    cells = [clear] * 16
    for i, bid in enumerate(GOLD_BADGE_CELLS):
        cells[i] = gold_badge(bid)
    cells[GOLD_TILE_CELL] = gold_ms_tile()
    for i, tid in enumerate(GOLD_TITLE_CELLS):
        cells[GOLD_TITLE_FIRST + i] = gold_title(tid)
    return _sheet(cells, 8, 2, 64)


GOLD_TEXTURES = [("portal_gold", portal_gold), ("fx/milestone_gold", milestone_gold_sheet), ("fx/marks_gold", marks_gold_sheet),
                 ("fx/title_emblems_top_gold", title_top_gold_sheet)]


def gold_marks_preview(path):
    """A picture for people, read back from the written files: each usual mark above its gold one at the sizes the
    game draws them, on the phone's dark card and on a mid world colour."""
    inter = os.path.join(OUT, "fonts", "Inter-Regular.ttf")
    font = ImageFont.truetype(inter, 15)
    def load(name):
        im = Image.open(os.path.join(OUT, name + ".tga"))
        im.load()
        return im.convert("RGBA")
    marks = load("fx/marks_gold")
    def mark(i):
        return marks.crop(((i % 8) * 64, (i // 8) * 64, (i % 8 + 1) * 64, (i // 8 + 1) * 64))
    glyph = load("ms_car") if os.path.exists(os.path.join(OUT, "ms_car.tga")) else ms_glyph("car")
    rows = [
        ("Map pin mark: usual, gold (64, 32, 20, 18 px)", [load("portal"), load("portal_gold")], (64, 32, 20, 18)),
        ("Driver badges: usual", [phone_badge(b) for b in GOLD_BADGE_CELLS], (64, 26, 20, 14)),
        ("Driver badges: gold", [mark(i) for i in range(6)], (64, 26, 20, 14)),
        ("Rank medals: usual", [phone_title(t) for t in GOLD_TITLE_CELLS], (64, 30, 18, 14)),
        ("Rank medals: gold", [mark(GOLD_TITLE_FIRST + i) for i in range(5)], (64, 30, 18, 14)),
        ("Milestone tile with its glyph: usual, gold", [Image.alpha_composite(ms_tile("ride"), glyph),
                                                       Image.alpha_composite(mark(GOLD_TILE_CELL), glyph)], (64, 44, 26)),
        ("Milestone pop: usual (frames 2, 4, 6, 9)", _cells(os.path.join(OUT, "fx", "milestone.tga"), 128, 4, [2, 4, 6, 9]), (180,)),
        ("Milestone pop: gold (frames 2, 4, 6, 9)", _cells(os.path.join(OUT, "fx", "milestone_gold.tga"), 128, 4, [2, 4, 6, 9]), (180,)),
    ]
    grounds = [(0x17, 0x14, 0x2B), (0x6B, 0x74, 0x5A)]
    pad, gap = 20, 10
    half = pad * 2 + max(sum(len(items) * (s + gap) + 16 for s in sizes) for _, items, sizes in rows)
    heights = [max(sizes) + 40 for _, _, sizes in rows]
    out = Image.new("RGBA", (half * 2, pad * 2 + sum(heights)), (0x0E, 0x0C, 0x1D, 255))
    d = ImageDraw.Draw(out)
    for gi, ground in enumerate(grounds):
        y = pad
        d.rectangle([gi * half, 0, (gi + 1) * half - 1, out.size[1]], fill=ground + (255,))
        for (title, items, sizes), h in zip(rows, heights):
            d.text((gi * half + pad, y), title, font=font, fill=(235, 230, 250))
            x = gi * half + pad
            for s in sizes:
                for img in items:
                    small = img.resize((s, s), Image.BILINEAR) if s > img.size[0] else _game_size(img, s)
                    out.alpha_composite(small, (x, y + 24 + (max(sizes) - s) // 2))
                    x += s + gap
                x += 16
            y += h
    out.convert("RGB").save(path)
    return path


def gold_marks_main(args):
    """python tools/make_media.py --gold-marks [--preview PNG]: writes, checks and packs the gold files."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("tga_rle", os.path.join(HERE, "art", "tga_rle.py"))
    rle = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(rle)
    spec = importlib.util.spec_from_file_location("pack_icons", os.path.join(HERE, "art", "pack_icons.py"))
    icons = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(icons)
    from pathlib import Path
    for name, fn in GOLD_TEXTURES:
        img = fn().convert("RGBA")
        path = os.path.join(OUT, name + ".tga")
        write_tga(img, path)
        line = check(name, img)
        if name == "portal_gold":
            # the shipped Media/portal.tga is the 256 px drawing right-sized to 128 (tools/art/pack_icons.py): the gold
            # mark goes through the same step, so the two are the same size and softness on a pin
            small = icons.resize_premul(icons.tga_to_rgba(Path(path)), GOLD_PIN_PX, GOLD_PIN_PX)
            Path(path).write_bytes(icons.rgba_to_tga(small))
            print("%s  right-sized to %d px and packed: %d bytes" % (line, GOLD_PIN_PX, os.path.getsize(path)))
            continue
        before, after, _ = rle.compress_file(path)  # lossless, checked by decoding it again
        print("%s  packed: %d -> %d bytes" % (line, before, after))
    if "--preview" in args:
        print(gold_marks_preview(args[args.index("--preview") + 1]))
    return 0


# ---------------------------------------------------------------------------
# 2.8.1 BALLER MODE textures: Silver Badge (flat badge style) & Gold Aviator Shades (shades ONLY + sparkle)
# ---------------------------------------------------------------------------
#
#     python tools/make_media.py --baller
#
#   Media/badge_baller_silver.tga  64 x 64: flat silver rounded-square badge tile with a crisp white
#                                  aviator-shades glyph (for riders who use BALLER MODE).
#   Media/fx/baller_shades.tga     512 x 256: 8x4 = 32-frame (64x64 each) 3D rotating gold aviator sunglasses
#                                  sprite sheet (full 360-deg Y-axis yaw rotation, frame 0 = front-facing;
#                                  3D perspective foreshortening, gold double-bridge, rims & side temples,
#                                  dark amber-gold reflective lenses, sweeping specular glint, soft sparkle;
#                                  over-head nameplate mark; shades ONLY, no coin, no diamond, no crown).
BALLER_SILVER_TILE = ("#E9ECF4", "#6B7082")   # silver badge tile, top-left to bottom-right
BALLER_SILVER_RIM = "#FFFFFF"
BALLER_GOLD_FRAME = ("#FFF6D0", "#F9C53E", "#A86D00")  # gold aviator metal rim (matches GOLD_RING)
BALLER_LENS = ("#2B2317", "#120E08", "#3D2B0D")        # dark smoked amber-tinted aviator glass

# Classic aviator silhouette on the 24x24 grid (even-odd fill): brow bar, nose bridge, two teardrop lenses
# For the small flat silver badge glyph, bold & unmistakable even at 14 px.
BALLER_SHADES_GLYPH = (
    "M1.2 7.6h21.6a0.95 0.95 0 0 1 0 1.9h-1.2l-0.4 1.2"
    "c-0.6 3.6-2.5 6.0-5.4 6.0c-2.0 0-3.1-1.3-3.8-3.3"
    "c-0.7 2.0-1.8 3.3-3.8 3.3c-2.9 0-4.8-2.4-5.4-6.0l-0.4-1.2H1.2a0.95 0.95 0 0 1 0-1.9z"
    "M8.9 9.6c0.9 0 1.3 0.5 1.3 1.4c0 1.6-0.5 3.6-2.0 3.6c-1.8 0-3.0-1.5-3.2-3.6c-0.1-0.9 0.4-1.4 1.3-1.4z"
    "M17.7 9.6c0.9 0 1.4 0.5 1.3 1.4c-0.2 2.1-1.4 3.6-3.2 3.6c-1.5 0-2.0-2.0-2.0-3.6c0-0.9 0.4-1.4 1.3-1.4z"
)


def _baller_teardrop(cx, cy, mirror=False, scale=1.0):
    """Smooth aviator teardrop lens polygon in 128x128 coordinates, centred near (cx, cy)."""
    pts = [
        (-22, -13), (-16, -15), (-4, -15), (10, -14), (20, -11), (22, -4),
        (20, 6), (14, 15), (4, 21), (-7, 21), (-15, 16), (-20, 7),
        (-22, -4),
    ]
    n = len(pts)
    out = []
    for i in range(n):
        p0 = pts[(i - 1) % n]
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        p3 = pts[(i + 2) % n]
        for k in range(8):
            t = k / 8.0
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2
                       + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
                       + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            if mirror:
                x = -x
            out.append((cx + x * scale, cy + y * scale))
    return out


def baller_silver_badge(px=64):
    """Media/badge_baller_silver.tga: 64x64 flat silver rounded-square badge with a crisp white shades glyph."""
    P = Paint(px)
    side = BADGE_SIDE * px / 64.0
    paint_tile(P, side, BALLER_SILVER_TILE)
    size = P.size
    sd = side * SS
    x0 = (size - sd) / 2.0
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle(
        [x0 + 1.2 * SS, x0 + 1.2 * SS, x0 + sd - 1.2 * SS, x0 + sd - 1.2 * SS],
        radius=sd * 20.5 / 84.0, outline=255, width=max(1, int(round(1.6 * SS))),
    )
    P.over(_cov(m), _rgb(BALLER_SILVER_RIM), 0.35)
    gs = 0.80 * side * SS
    g0 = (size - gs) / 2.0
    P.over(_cov(glyph_mask(size, BALLER_SHADES_GLYPH, "", (g0, g0 + 0.6 * SS, gs), 2.0, 0.0)), WHITE_F)
    return P.image()


BALLER_SHADES_COLS = 8
BALLER_SHADES_ROWS = 4
BALLER_SHADES_CELL = 64
BALLER_SHADES_CONTENT = 60
BALLER_SHADES_FRAMES = BALLER_SHADES_COLS * BALLER_SHADES_ROWS

# Material IDs for the 3D Z-buffered Gold Aviator Shades G-buffer
_B3D_MAT_NONE = 0
_B3D_MAT_GOLD = 1       # 24k mirror-polished gold rims, double-bridge, hinges, temples
_B3D_MAT_GOLD_BRUSH = 2 # warm satin/brushed 24k gold accents & nose pads
_B3D_MAT_LENS = 3       # curved obsidian-to-amber-gold mirrored aviator glass
_B3D_MAT_SLEEVE = 4     # glossy dark obsidian-tortoise acetate ear hooks


def _b3d_wrap_z(x):
    """Subtle aviator wraparound curvature along the front frame."""
    return 0.30 - 0.16 * (x * x)


def _b3d_teardrop_contour(n_seg=64):
    """Smooth iconic luxury aviator teardrop contour for the RIGHT lens (local x, y)."""
    ctrl = [
        (-0.27, 0.22), (-0.11, 0.255), (0.11, 0.245), (0.28, 0.205),
        (0.365, 0.105), (0.375, -0.055), (0.305, -0.225), (0.155, -0.345),
        (-0.045, -0.355), (-0.215, -0.240), (-0.305, -0.075), (-0.320, 0.095),
    ]
    n = len(ctrl)
    dense = []
    sub = 12
    for i in range(n):
        p0 = ctrl[(i - 1) % n]
        p1 = ctrl[i]
        p2 = ctrl[(i + 1) % n]
        p3 = ctrl[(i + 2) % n]
        for k in range(sub):
            t = k / float(sub)
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t
                       + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2
                       + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t
                       + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
                       + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            dense.append((x, y))
    # Resample to uniform arc length around the closed loop
    arc = [0.0]
    m = len(dense)
    for i in range(m):
        x0, y0 = dense[i]
        x1, y1 = dense[(i + 1) % m]
        arc.append(arc[-1] + math.hypot(x1 - x0, y1 - y0))
    total = arc[-1]
    out = []
    idx = 0
    for j in range(n_seg):
        target = total * j / float(n_seg)
        while idx + 1 < m and arc[idx + 1] < target:
            idx += 1
        d0, d1 = arc[idx], arc[idx + 1]
        u = (target - d0) / max(1e-9, d1 - d0)
        x0, y0 = dense[idx]
        x1, y1 = dense[(idx + 1) % m]
        out.append((x0 + (x1 - x0) * u, y0 + (y1 - y0) * u))
    return out


def _b3d_build_shades_mesh():
    """Build a watertight 3D triangle mesh for the luxury 24k Gold Aviator Shades.
    Returns dict with numpy arrays: V (M,3), N (M,3), UV (M,2), F (K,3), MAT (K,), TWOSIDED (K,)."""
    import numpy as np

    verts = []
    norms = []
    uvs = []
    faces = []
    mats = []
    twosided = []

    def add_vert(p, n, uv=(0.0, 0.0)):
        nl = math.sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2])
        if nl > 1e-9:
            n = (n[0] / nl, n[1] / nl, n[2] / nl)
        else:
            n = (0.0, 0.0, 1.0)
        idx = len(verts)
        verts.append(p)
        norms.append(n)
        uvs.append(uv)
        return idx

    def add_tri(a, b, c, mat, ts=False):
        faces.append((a, b, c))
        mats.append(mat)
        twosided.append(ts)

    def add_quad(a, b, c, d, mat, ts=False):
        add_tri(a, b, c, mat, ts)
        add_tri(a, c, d, mat, ts)

    def add_tube(spine, radii, mat_per_seg, n_sides=10, cap_start=True, cap_end=True):
        """Sweep an elliptical/beveled cross-section along a 3D spine with smooth normals."""
        m = len(spine)
        # Parallel-transport frames along the spine
        rings = []
        prev_u = None
        for i in range(m):
            if i == 0:
                tx = spine[1][0] - spine[0][0]
                ty = spine[1][1] - spine[0][1]
                tz = spine[1][2] - spine[0][2]
            elif i == m - 1:
                tx = spine[m - 1][0] - spine[m - 2][0]
                ty = spine[m - 1][1] - spine[m - 2][1]
                tz = spine[m - 1][2] - spine[m - 2][2]
            else:
                tx = spine[i + 1][0] - spine[i - 1][0]
                ty = spine[i + 1][1] - spine[i - 1][1]
                tz = spine[i + 1][2] - spine[i - 1][2]
            tl = max(1e-9, math.sqrt(tx * tx + ty * ty + tz * tz))
            t = (tx / tl, ty / tl, tz / tl)
            if prev_u is None:
                up = (0.0, 1.0, 0.0) if abs(t[1]) < 0.85 else (1.0, 0.0, 0.0)
                ux = up[1] * t[2] - up[2] * t[1]
                uy = up[2] * t[0] - up[0] * t[2]
                uz = up[0] * t[1] - up[1] * t[0]
            else:
                # Project prev_u orthogonal to t
                dot = prev_u[0] * t[0] + prev_u[1] * t[1] + prev_u[2] * t[2]
                ux = prev_u[0] - dot * t[0]
                uy = prev_u[1] - dot * t[1]
                uz = prev_u[2] - dot * t[2]
            ul = max(1e-9, math.sqrt(ux * ux + uy * uy + uz * uz))
            u = (ux / ul, uy / ul, uz / ul)
            prev_u = u
            v = (t[1] * u[2] - t[2] * u[1],
                 t[2] * u[0] - t[0] * u[2],
                 t[0] * u[1] - t[1] * u[0])
            rx, ry = radii[i] if isinstance(radii[i], tuple) else (radii[i], radii[i])
            px, py, pz = spine[i]
            ring = []
            for k in range(n_sides):
                ang = 2.0 * math.pi * k / float(n_sides)
                ca, sa = math.cos(ang), math.sin(ang)
                # Slightly squircle cross-section for crisp luxury metallic bevels
                sc = math.copysign(abs(ca) ** 0.85, ca)
                ss_ = math.copysign(abs(sa) ** 0.85, sa)
                vx = px + (u[0] * sc * rx + v[0] * ss_ * ry)
                vy = py + (u[1] * sc * rx + v[1] * ss_ * ry)
                vz = pz + (u[2] * sc * rx + v[2] * ss_ * ry)
                nx = u[0] * ca / max(1e-6, rx) + v[0] * sa / max(1e-6, ry)
                ny = u[1] * ca / max(1e-6, rx) + v[1] * sa / max(1e-6, ry)
                nz = u[2] * ca / max(1e-6, rx) + v[2] * sa / max(1e-6, ry)
                ring.append(add_vert((vx, vy, vz), (nx, ny, nz), (i / max(1.0, m - 1.0), k / float(n_sides))))
            rings.append((ring, t))

        for i in range(m - 1):
            r0 = rings[i][0]
            r1 = rings[i + 1][0]
            mat = mat_per_seg[i] if isinstance(mat_per_seg, list) else mat_per_seg
            for k in range(n_sides):
                k2 = (k + 1) % n_sides
                add_quad(r0[k], r0[k2], r1[k2], r1[k], mat, ts=False)

        if cap_start:
            r0, t0 = rings[0]
            mat0 = mat_per_seg[0] if isinstance(mat_per_seg, list) else mat_per_seg
            c0 = add_vert(spine[0], (-t0[0], -t0[1], -t0[2]))
            for k in range(n_sides):
                add_tri(c0, r0[(k + 1) % n_sides], r0[k], mat0, ts=False)
        if cap_end:
            rm, tm = rings[-1]
            matm = mat_per_seg[-1] if isinstance(mat_per_seg, list) else mat_per_seg
            cm = add_vert(spine[-1], tm)
            for k in range(n_sides):
                add_tri(cm, rm[k], rm[(k + 1) % n_sides], matm, ts=False)

    # 1. Twin Beveled 24k Gold Rims + Curved 3D Mirrored Teardrop Lenses
    base_contour = _b3d_teardrop_contour(n_seg=64)
    n_c = len(base_contour)

    # 10-point chamfered luxury rim cross-section: (dr_outward, dz_forward, nr_outward, nz_forward)
    rim_prof = [
        (-0.006,  0.036, -0.70,  0.71),
        ( 0.004,  0.046, -0.20,  0.98),
        ( 0.030,  0.046,  0.22,  0.97),
        ( 0.044,  0.032,  0.78,  0.63),
        ( 0.048,  0.008,  0.99,  0.14),
        ( 0.048, -0.028,  0.99, -0.14),
        ( 0.042, -0.048,  0.74, -0.67),
        ( 0.026, -0.056,  0.18, -0.98),
        ( 0.004, -0.056, -0.22, -0.97),
        (-0.006, -0.042, -0.75, -0.66),
    ]
    n_p = len(rim_prof)

    for sgn in (-1, 1):
        cx_l = sgn * 0.445
        cy_l = -0.015
        # Build contour in world XY with consistent CCW winding
        c_pts = [(cx_l + sgn * lx, cy_l + ly) for (lx, ly) in base_contour]
        if sgn < 0:
            c_pts = list(reversed(c_pts))

        # Outward unit normals in XY for each contour vertex
        out_n = []
        for i in range(n_c):
            p_prev = c_pts[(i - 1) % n_c]
            p_next = c_pts[(i + 1) % n_c]
            dx = p_next[0] - p_prev[0]
            dy = p_next[1] - p_prev[1]
            dl = max(1e-9, math.hypot(dx, dy))
            # Check orientation: c_pts is CW or CCW; ensure normal points away from (cx_l, cy_l)
            nx0, ny0 = dy / dl, -dx / dl
            if nx0 * (c_pts[i][0] - cx_l) + ny0 * (c_pts[i][1] - cy_l) < 0:
                nx0, ny0 = -nx0, -ny0
            out_n.append((nx0, ny0))

        # Sweep beveled rim mesh
        rim_rings = []
        for i in range(n_c):
            x0, y0 = c_pts[i]
            ox, oy = out_n[i]
            z0 = _b3d_wrap_z(x0)
            # Local wraparound surface normal tilt in XZ: dz/dx = -0.32 * x
            slope = -0.32 * x0
            wl = math.hypot(1.0, slope)
            fnx, fnz = -slope / wl, 1.0 / wl
            ring = []
            for j in range(n_p):
                dr, dz, nr, nz = rim_prof[j]
                px = x0 + ox * dr
                py = y0 + oy * dr
                pz = z0 + dz
                # Combine outward bevel normal + wraparound front/back normal
                vnx = ox * nr + fnx * nz
                vny = oy * nr
                vnz = fnz * nz
                ring.append(add_vert((px, py, pz), (vnx, vny, vnz), (i / float(n_c), j / float(n_p))))
            rim_rings.append(ring)

        for i in range(n_c):
            r0 = rim_rings[i]
            r1 = rim_rings[(i + 1) % n_c]
            for j in range(n_p):
                j2 = (j + 1) % n_p
                add_quad(r0[j], r1[j], r1[j2], r0[j2], _B3D_MAT_GOLD, ts=True)

        # Curved 3D dome lens (4 concentric rings from center to rim)
        n_rings = 5
        zc_dome = 0.036
        zc_base = -0.006
        slope_c = -0.32 * cx_l
        wlc = math.hypot(1.0, slope_c)
        center_v = add_vert(
            (cx_l, cy_l, _b3d_wrap_z(cx_l) + zc_base + zc_dome),
            (-slope_c / wlc, 0.0, 1.0 / wlc),
            (0.0, 0.0),
        )
        lens_rings = []
        for ri in range(1, n_rings + 1):
            frac = ri / float(n_rings)
            ring = []
            for i in range(n_c):
                x0, y0 = c_pts[i]
                px = cx_l + (x0 - cx_l) * frac
                py = cy_l + (y0 - cy_l) * frac
                dome = zc_dome * (1.0 - frac * frac)
                pz = _b3d_wrap_z(px) + zc_base + dome
                # Analytical dome + wraparound normal
                rx_u = (x0 - cx_l) / 0.36
                ry_u = (y0 - cy_l) / 0.35
                gnx = 0.32 * px + 0.24 * frac * rx_u
                gny = 0.24 * frac * ry_u
                gnz = 1.0
                # UV stores normalized local lens coordinates (-1..+1), same horizontal orientation on both lenses
                uv = (frac * rx_u, frac * ry_u)
                ring.append(add_vert((px, py, pz), (gnx, gny, gnz), uv))
            lens_rings.append(ring)

        # Inner fan
        r0 = lens_rings[0]
        for i in range(n_c):
            add_tri(center_v, r0[i], r0[(i + 1) % n_c], _B3D_MAT_LENS, ts=True)
        # Concentric rings
        for ri in range(n_rings - 1):
            ra = lens_rings[ri]
            rb = lens_rings[ri + 1]
            for i in range(n_c):
                i2 = (i + 1) % n_c
                add_quad(ra[i], rb[i], rb[i2], ra[i2], _B3D_MAT_LENS, ts=True)

    # 2. Sculpted 24k Gold Double-Bridge
    # Top brow bar spanning sleekly across both upper rims
    brow_spine = []
    brow_radii = []
    for i in range(17):
        u = -1.0 + 2.0 * i / 16.0
        x = u * 0.68
        y = 0.290 + 0.018 * (1.0 - u * u)
        z = _b3d_wrap_z(x) + 0.008
        # Slight luxury thickening in the center of the brow bar
        c_boost = 1.0 + 0.16 * math.exp(-((u / 0.28) ** 2))
        brow_spine.append((x, y, z))
        brow_radii.append((0.032 * c_boost, 0.028 * c_boost))
    add_tube(brow_spine, brow_radii, _B3D_MAT_GOLD, n_sides=10)

    # Lower arched nose bridge
    bridge_spine = []
    bridge_radii = []
    for i in range(11):
        u = -1.0 + 2.0 * i / 10.0
        x = u * 0.17
        y = 0.125 + 0.062 * math.cos(u * math.pi * 0.5)
        z = _b3d_wrap_z(x) + 0.004
        bridge_spine.append((x, y, z))
        bridge_radii.append((0.026, 0.022))
    add_tube(bridge_spine, bridge_radii, _B3D_MAT_GOLD, n_sides=10)

    # 3. Delicate Gold Nose Pad Arms & Champagne-Gold Nose Pads
    for sgn in (-1, 1):
        nx0 = sgn * 0.145
        nz0 = _b3d_wrap_z(nx0) - 0.025
        pad_arm = [
            (nx0, 0.01, nz0),
            (sgn * 0.115, -0.025, nz0 - 0.065),
            (sgn * 0.095, -0.065, nz0 - 0.115),
        ]
        add_tube(pad_arm, [(0.013, 0.013)] * 3, _B3D_MAT_GOLD_BRUSH, n_sides=6)
        # Sculpted elliptical nose pad
        pad_spine = [
            (sgn * 0.092, -0.025, nz0 - 0.125),
            (sgn * 0.090, -0.065, nz0 - 0.130),
            (sgn * 0.092, -0.105, nz0 - 0.122),
        ]
        add_tube(pad_spine, [(0.018, 0.028), (0.022, 0.034), (0.016, 0.024)],
                 _B3D_MAT_GOLD_BRUSH, n_sides=8)

    # 4. Sculpted Gold Hinge Lugs & 3D Side Temples (Arms) with Curved Ear Hooks
    for sgn in (-1, 1):
        # Sleek gold hinge end-piece connecting outer rim to temple arm
        hx0 = sgn * 0.77
        hx1 = sgn * 0.87
        hy = 0.155
        hz0 = _b3d_wrap_z(hx0) - 0.005
        hz1 = _b3d_wrap_z(0.84) - 0.035
        hinge_spine = [
            (hx0, hy, hz0),
            (sgn * 0.83, hy, 0.5 * (hz0 + hz1)),
            (hx1, hy, hz1),
        ]
        add_tube(hinge_spine, [(0.038, 0.034), (0.042, 0.036), (0.038, 0.032)],
                 _B3D_MAT_GOLD, n_sides=8)

        # Temple arm extending back along -Z and curving down into glossy ear hooks
        n_t = 22
        t_spine = []
        t_radii = []
        t_mats = []
        for i in range(n_t):
            u = i / float(n_t - 1)
            # Subtle outward bow then gentle inward hug at ear tip
            x = hx1 + sgn * (0.024 * math.sin(u * math.pi * 0.75) - 0.032 * max(0.0, (u - 0.72) / 0.28) ** 1.4)
            z = hz1 - u * 1.02
            if u < 0.68:
                y = hy - 0.015 * u
                ry_r = 0.036 * (1.0 - 0.30 * (u / 0.68))
                rx_r = 0.022 * (1.0 - 0.20 * (u / 0.68))
            else:
                et = (u - 0.68) / 0.32
                y = hy - 0.010 - 0.28 * (et ** 1.65)
                # Sleek tapered acetate ear sleeve
                ry_r = 0.032 * (1.0 - 0.25 * et)
                rx_r = 0.022 * (1.0 - 0.20 * et)
            t_spine.append((x, y, z))
            t_radii.append((rx_r, ry_r))
            if i < n_t - 1:
                # Gold temple shaft -> glossy dark obsidian-tortoise sleeve -> gold end cap
                if u < 0.66:
                    t_mats.append(_B3D_MAT_GOLD)
                elif u < 0.94:
                    t_mats.append(_B3D_MAT_SLEEVE)
                else:
                    t_mats.append(_B3D_MAT_GOLD)
        add_tube(t_spine, t_radii, t_mats, n_sides=10)

    return {
        "V": np.asarray(verts, dtype=np.float64),
        "N": np.asarray(norms, dtype=np.float64),
        "UV": np.asarray(uvs, dtype=np.float64),
        "F": np.asarray(faces, dtype=np.int32),
        "MAT": np.asarray(mats, dtype=np.int32),
        "TWOSIDED": np.asarray(twosided, dtype=bool),
    }


_B3D_SHADES_MESH_CACHE = None


def _b3d_get_shades_mesh():
    global _B3D_SHADES_MESH_CACHE
    if _B3D_SHADES_MESH_CACHE is None:
        _B3D_SHADES_MESH_CACHE = _b3d_build_shades_mesh()
    return _B3D_SHADES_MESH_CACHE


def _b3d_add_star_glint(canvas_arr, sx, sy, radius, strength, tint=(1.0, 0.95, 0.72)):
    """Add a razor-sharp 4-point diamond-gold star glint onto a float RGBA (H, W, 4) premul buffer."""
    import numpy as np
    if strength <= 0.02 or radius <= 1.0:
        return
    h, w, _ = canvas_arr.shape
    pad = int(math.ceil(radius * 1.4))
    x0 = max(0, int(math.floor(sx - pad)))
    x1 = min(w, int(math.ceil(sx + pad)) + 1)
    y0 = max(0, int(math.floor(sy - pad)))
    y1 = min(h, int(math.ceil(sy + pad)) + 1)
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float64)
    dx = (xx + 0.5 - sx) / radius
    dy = (yy + 0.5 - sy) / radius
    r = np.hypot(dx, dy)
    # Crisp needle-thin 4-point diamond spikes + subtle 45-deg micro-rays + incandescent core
    spike_h = np.exp(-((dy / 0.065) ** 2)) * np.exp(-((dx / 0.92) ** 2))
    spike_v = np.exp(-((dx / 0.065) ** 2)) * np.exp(-((dy / 0.92) ** 2))
    d1 = (dx + dy) * 0.7071
    d2 = (dx - dy) * 0.7071
    micro = 0.42 * (np.exp(-((d1 / 0.08) ** 2)) * np.exp(-((d2 / 0.42) ** 2))
                    + np.exp(-((d2 / 0.08) ** 2)) * np.exp(-((d1 / 0.42) ** 2)))
    core = np.exp(-((r / 0.16) ** 2))
    aura = 0.34 * np.exp(-((r / 0.55) ** 2))

    white_k = np.clip((core * 1.25 + (spike_h + spike_v) * 0.75) * strength, 0.0, 1.0)
    gold_k = np.clip((aura + (spike_h + spike_v) * 0.55 + micro) * strength, 0.0, 1.0)
    col = (gold_k[..., None] * np.asarray(tint, dtype=np.float64)
           + white_k[..., None] * np.array([1.0, 1.0, 0.98]))
    # Screen-like additive blend into premultiplied buffer
    a_add = np.clip(np.maximum(white_k, gold_k * 0.85), 0.0, 1.0)
    sub = canvas_arr[y0:y1, x0:x1]
    sub[..., :3] = np.clip(sub[..., :3] + col * (1.0 - 0.35 * sub[..., :3]), 0.0, 1.0)
    sub[..., 3] = np.clip(sub[..., 3] + a_add * (1.0 - sub[..., 3]), 0.0, 1.0)


def _baller_shades_frame(frame_idx, content_px=BALLER_SHADES_CONTENT):
    """Render one frame of the 3D rotating 24k Gold Aviator Shades with true Z-buffering & PBR shading."""
    import numpy as np

    mesh = _b3d_get_shades_mesh()
    ss = 4
    S = content_px * ss  # 240x240 supersampled G-buffer
    cx = S * 0.50
    cy = S * 0.525
    scale = S * 0.390
    cam_d = 3.85
    pivot_z = -0.18

    yaw = (2.0 * math.pi * frame_idx) / BALLER_SHADES_FRAMES
    pitch = math.radians(-7.5)
    cyaw, syaw = math.cos(yaw), math.sin(yaw)
    cpit, spit = math.cos(pitch), math.sin(pitch)

    # Rotation matrices: Ry(yaw) then Rx(pitch)
    Ry = np.array([[cyaw, 0.0, syaw],
                   [0.0,  1.0, 0.0],
                   [-syaw, 0.0, cyaw]], dtype=np.float64)
    Rx = np.array([[1.0, 0.0, 0.0],
                   [0.0, cpit, -spit],
                   [0.0, spit,  cpit]], dtype=np.float64)
    Rmat = Rx @ Ry

    # Transform vertices & normals in one vectorized step
    V0 = mesh["V"].copy()
    V0[:, 2] -= pivot_z
    Vt = V0 @ Rmat.T
    Nt = mesh["N"] @ Rmat.T
    # Renormalize normals
    nl = np.maximum(1e-9, np.linalg.norm(Nt, axis=1, keepdims=True))
    Nt /= nl

    persp = cam_d / np.maximum(0.8, cam_d - Vt[:, 2])
    sx_all = cx + Vt[:, 0] * scale * persp
    sy_all = cy - Vt[:, 1] * scale * persp
    sz_all = Vt[:, 2]

    # Allocate 240x240 G-buffer
    zbuf = np.full((S, S), -1e9, dtype=np.float64)
    nbuf = np.zeros((S, S, 3), dtype=np.float64)
    uvbuf = np.zeros((S, S, 2), dtype=np.float64)
    mbuf = np.zeros((S, S), dtype=np.int32)

    F = mesh["F"]
    MAT = mesh["MAT"]
    TS = mesh["TWOSIDED"]
    UV = mesh["UV"]

    # Rasterize all triangles into G-buffer (tight bbox barycentric test)
    x0s = sx_all[F[:, 0]]; y0s = sy_all[F[:, 0]]; z0s = sz_all[F[:, 0]]
    x1s = sx_all[F[:, 1]]; y1s = sy_all[F[:, 1]]; z1s = sz_all[F[:, 1]]
    x2s = sx_all[F[:, 2]]; y2s = sy_all[F[:, 2]]; z2s = sz_all[F[:, 2]]
    areas = (x1s - x0s) * (y2s - y0s) - (y1s - y0s) * (x2s - x0s)

    for ti in range(len(F)):
        area = areas[ti]
        if abs(area) < 1e-4:
            continue
        if (not TS[ti]) and area > 0.0:
            # Screen Y is down, so front-facing CCW in world space has area < 0
            continue
        x0, y0, z0 = x0s[ti], y0s[ti], z0s[ti]
        x1, y1, z1 = x1s[ti], y1s[ti], z1s[ti]
        x2, y2, z2 = x2s[ti], y2s[ti], z2s[ti]

        bx0 = max(0, int(math.floor(min(x0, x1, x2))))
        bx1 = min(S - 1, int(math.ceil(max(x0, x1, x2))))
        by0 = max(0, int(math.floor(min(y0, y1, y2))))
        by1 = min(S - 1, int(math.ceil(max(y0, y1, y2))))
        if bx1 < bx0 or by1 < by0:
            continue

        px = np.arange(bx0, bx1 + 1, dtype=np.float64)[None, :] + 0.5
        py = np.arange(by0, by1 + 1, dtype=np.float64)[:, None] + 0.5
        inv_a = 1.0 / area
        w0 = ((x1 - px) * (y2 - py) - (y1 - py) * (x2 - px)) * inv_a
        w1 = ((x2 - px) * (y0 - py) - (y2 - py) * (x0 - px)) * inv_a
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        if not inside.any():
            continue

        z_int = w0 * z0 + w1 * z1 + w2 * z2
        z_slice = zbuf[by0:by1 + 1, bx0:bx1 + 1]
        hit = inside & (z_int > z_slice)
        if not hit.any():
            continue

        z_slice[hit] = z_int[hit]
        i0, i1, i2 = F[ti]
        n0, n1, n2 = Nt[i0], Nt[i1], Nt[i2]
        n_int = (w0[..., None] * n0 + w1[..., None] * n1 + w2[..., None] * n2)
        nbuf[by0:by1 + 1, bx0:bx1 + 1][hit] = n_int[hit]
        u0, u1, u2 = UV[i0], UV[i1], UV[i2]
        uv_int = w0[..., None] * u0 + w1[..., None] * u1 + w2[..., None] * u2
        uvbuf[by0:by1 + 1, bx0:bx1 + 1][hit] = uv_int[hit]
        mbuf[by0:by1 + 1, bx0:bx1 + 1][hit] = MAT[ti]

    # --- Vectorized Physically-Inspired 24k Gold & Mirrored Lens Shading ---
    rgba = np.zeros((S, S, 4), dtype=np.float64)
    hit_any = mbuf > 0
    if hit_any.any():
        N = nbuf[hit_any]
        nlen = np.maximum(1e-9, np.linalg.norm(N, axis=1, keepdims=True))
        N = N / nlen
        mat_p = mbuf[hit_any]
        uv_p = uvbuf[hit_any]

        # View vector points toward camera (+Z)
        ndv_raw = N[:, 2]
        # Flip normal for back-facing two-sided surfaces (except keep sign for lens front/back check)
        front_lens = ndv_raw >= 0.0
        Nf = np.where(ndv_raw[:, None] < 0.0, -N, N)
        ndv = np.clip(Nf[:, 2], 0.0, 1.0)
        fresnel = (1.0 - ndv) ** 2.6

        # Reflection vector R = 2*(N.V)*N - V
        Rx_ = 2.0 * ndv * Nf[:, 0]
        Ry_ = 2.0 * ndv * Nf[:, 1]
        Rz_ = 2.0 * ndv * Nf[:, 2] - 1.0

        # Studio key lights
        L1 = np.array([-0.42, 0.65, 0.63]); L1 /= np.linalg.norm(L1)
        L2 = np.array([ 0.68, 0.28, 0.68]); L2 /= np.linalg.norm(L2)
        L3 = np.array([ 0.05, -0.78, 0.62]); L3 /= np.linalg.norm(L3)

        H1 = L1 + np.array([0.0, 0.0, 1.0]); H1 /= np.linalg.norm(H1)
        H2 = L2 + np.array([0.0, 0.0, 1.0]); H2 /= np.linalg.norm(H2)

        ndl1 = np.clip(Nf @ L1, 0.0, 1.0)
        ndl2 = np.clip(Nf @ L2, 0.0, 1.0)
        ndl3 = np.clip(Nf @ L3, 0.0, 1.0)
        ndh1 = np.clip(Nf @ H1, 0.0, 1.0)
        ndh2 = np.clip(Nf @ H2, 0.0, 1.0)

        col = np.zeros((len(mat_p), 3), dtype=np.float64)

        # 1) 24k Mirror-Polished Gold & Brushed Gold
        is_gold = (mat_p == _B3D_MAT_GOLD) | (mat_p == _B3D_MAT_GOLD_BRUSH)
        if is_gold.any():
            ry = Ry_[is_gold]
            rx = Rx_[is_gold]
            brushed = mat_p[is_gold] == _B3D_MAT_GOLD_BRUSH
            # High-contrast metallic environment map: bright upper studio softbox,
            # crisp dark mahogany-bronze horizon band, warm golden lower bounce
            env_t = np.where(
                ry > 0.14,
                0.58 + 0.42 * np.clip((ry - 0.14) / 0.55, 0.0, 1.0),
                np.where(
                    ry > -0.18,
                    0.12 + 0.22 * np.abs((ry + 0.02) / 0.16),
                    0.34 + 0.36 * np.clip((-ry - 0.18) / 0.65, 0.0, 1.0),
                ),
            )
            # Subtle brushed horizontal sheen modulation + rotating specular streak
            env_t = np.clip(env_t + 0.14 * np.cos(rx * 3.8 + yaw * 1.5), 0.05, 1.0)
            diffuse = 0.28 * ndl1[is_gold] + 0.16 * ndl2[is_gold] + 0.10 * ndl3[is_gold]
            t = np.clip(0.68 * env_t + diffuse + 0.18 * fresnel[is_gold], 0.0, 1.0)
            t = np.where(brushed, 0.28 + 0.55 * t, t)

            # 4-stop rich 24k gold ramp: deep bronze -> warm gold -> radiant 24k -> champagne white-gold
            c_bronze = np.array([0.21, 0.085, 0.005])
            c_amber  = np.array([0.82, 0.48, 0.03])
            c_gold   = np.array([0.99, 0.77, 0.16])
            c_pale   = np.array([1.00, 0.96, 0.72])

            gc = np.zeros((t.shape[0], 3), dtype=np.float64)
            m1 = t < 0.35
            m2 = (t >= 0.35) & (t < 0.72)
            m3 = t >= 0.72
            if m1.any():
                u = (t[m1] / 0.35)[:, None]
                gc[m1] = c_bronze * (1.0 - u) + c_amber * u
            if m2.any():
                u = ((t[m2] - 0.35) / 0.37)[:, None]
                gc[m2] = c_amber * (1.0 - u) + c_gold * u
            if m3.any():
                u = ((t[m3] - 0.72) / 0.28)[:, None]
                gc[m3] = c_gold * (1.0 - u) + c_pale * u

            # Crisp white-gold specular highlights
            sp1 = (ndh1[is_gold] ** 42) * np.where(brushed, 0.45, 1.10)
            sp2 = (ndh2[is_gold] ** 26) * np.where(brushed, 0.25, 0.62)
            sp_broad = (ndh1[is_gold] ** 8) * 0.20
            gc += sp1[:, None] * np.array([1.00, 0.98, 0.88])
            gc += sp2[:, None] * np.array([1.00, 0.88, 0.55])
            gc += sp_broad[:, None] * np.array([1.00, 0.82, 0.28])
            col[is_gold] = np.clip(gc, 0.0, 1.0)

        # 2) Deep Obsidian-to-Amber-Gold Mirrored Aviator Lenses
        is_lens = mat_p == _B3D_MAT_LENS
        if is_lens.any():
            lu = uv_p[is_lens, 0]
            lv = uv_p[is_lens, 1]
            r_uv = np.hypot(lu, lv)
            is_f = front_lens[is_lens]
            ry = Ry_[is_lens]
            rx = Rx_[is_lens]

            # Deep obsidian top-mid -> rich burnished amber-gold lower mirror
            v_grad = np.clip(0.50 - 0.52 * lv, 0.0, 1.0)
            base_top = np.array([0.020, 0.016, 0.018])
            base_mid = np.array([0.045, 0.028, 0.010])
            base_bot = np.array([0.320, 0.165, 0.018])
            lc = np.where(
                v_grad[:, None] < 0.56,
                base_top * (1.0 - v_grad[:, None] / 0.56) + base_mid * (v_grad[:, None] / 0.56),
                base_mid * (1.0 - (v_grad[:, None] - 0.56) / 0.44) + base_bot * ((v_grad[:, None] - 0.56) / 0.44),
            )

            # Dramatic parallel diagonal horizon/sky mirror reflection on curved glass
            hor_coord = ry * 0.88 - rx * 0.46 + 0.14 * math.sin(yaw)
            # Crisp sunset-gold horizon band
            hor_band = np.exp(-(((hor_coord + 0.04) / 0.12) ** 2))
            sky_glow = np.clip((hor_coord - 0.14) / 0.72, 0.0, 1.0)
            # Sweeping parallel diagonal specular lens flare tied to rotation angle
            sweep_c = 0.68 * math.sin(yaw * 2.0 + 0.30)
            diag_flare = (lu * 0.65 - lv * 0.58) - sweep_c
            flare1 = np.exp(-((diag_flare / 0.12) ** 2))
            flare2 = np.exp(-(((diag_flare - 0.24) / 0.052) ** 2))
            # Sharp specular catch on curved dome
            glass_spec = (ndh1[is_lens] ** 56) * 0.78 + (ndh2[is_lens] ** 36) * 0.30
            # Subtle warm inner gold bounce where the lens meets the 24k gold rim
            inner_glow = np.clip((r_uv - 0.72) / 0.30, 0.0, 1.0) ** 2.1
            fr_l = fresnel[is_lens]

            # Front mirrored glass vs rear smoked anti-reflective glass
            front_col = (
                lc
                + sky_glow[:, None] * np.array([0.12, 0.10, 0.16]) * (0.35 + 0.65 * fr_l[:, None])
                + hor_band[:, None] * np.array([0.88, 0.54, 0.12]) * (0.34 + 0.46 * fr_l[:, None])
                + flare1[:, None] * np.array([1.00, 0.88, 0.48]) * 0.52
                + flare2[:, None] * np.array([1.00, 0.96, 0.78]) * 0.44
                + glass_spec[:, None] * np.array([1.00, 0.96, 0.82])
                + inner_glow[:, None] * np.array([0.72, 0.45, 0.08]) * 0.48
            )
            back_col = (
                lc * 0.62
                + hor_band[:, None] * np.array([0.40, 0.24, 0.06]) * 0.36
                + flare1[:, None] * np.array([0.78, 0.62, 0.32]) * 0.26
                + glass_spec[:, None] * np.array([0.92, 0.84, 0.62]) * 0.42
                + inner_glow[:, None] * np.array([0.52, 0.32, 0.05]) * 0.36
            )
            col[is_lens] = np.clip(np.where(is_f[:, None], front_col, back_col), 0.0, 1.0)

        # 3) Glossy Dark Obsidian-Tortoise Acetate Ear Sleeves
        is_sl = mat_p == _B3D_MAT_SLEEVE
        if is_sl.any():
            sl_base = (np.array([0.10, 0.055, 0.020])
                       + (0.24 * ndl1[is_sl] + 0.14 * ndl2[is_sl])[:, None] * np.array([0.34, 0.18, 0.06]))
            sl_spec = ((ndh1[is_sl] ** 36) * 0.72 + (ndh2[is_sl] ** 24) * 0.32)[:, None] * np.array([1.0, 0.90, 0.68])
            col[is_sl] = np.clip(sl_base + sl_spec + 0.14 * fresnel[is_sl][:, None] * np.array([0.45, 0.28, 0.10]), 0.0, 1.0)

        rgba[hit_any, :3] = col
        rgba[hit_any, 3] = 1.0

    # --- Premultiplied Lanczos downsample 240x240 -> 60x60 ---
    P = np.dstack([
        np.asarray(Image.fromarray(rgba[..., i].astype(np.float32), "F").resize((content_px, content_px), Image.LANCZOS),
                   dtype=np.float64)
        for i in range(4)
    ])
    P = np.clip(P, 0.0, 1.0)
    a = P[..., 3]
    rgb = np.clip(P[..., :3] / np.maximum(a, 1e-4)[..., None], 0.0, 1.0)
    lum = rgb @ np.array([0.30, 0.55, 0.15])

    # --- Subtle crown_gold-style warm 24k gold bloom + soft halo ---
    bright = np.clip(lum - 0.64, 0.0, None)[..., None] * rgb * a[..., None]
    g = 0.85 * _fblur(bright, 1.1) + 0.60 * _fblur(bright, 2.6)
    g += _fblur(a, 2.2)[..., None] * np.array([1.0, 0.76, 0.26]) * 0.26
    ga = np.clip(g.max(axis=2), 0.0, 0.78)
    G = np.dstack([np.clip(g / np.maximum(ga, 1e-4)[..., None], 0.0, 1.0) * ga[..., None], ga])
    out = np.clip(P + G * (1.0 - a[..., None]), 0.0, 1.0)

    # --- Sharp Animated 4-Point Diamond-Gold Star Glints ---
    def proj_content(p):
        v = np.array([p[0], p[1], p[2] - pivot_z], dtype=np.float64) @ Rmat.T
        pr = cam_d / max(0.8, cam_d - v[2])
        return (content_px * 0.50 + v[0] * (content_px * 0.390) * pr,
                content_px * 0.525 - v[1] * (content_px * 0.390) * pr)

    # Primary diamond glint on outer upper gold rim corner catching key light
    sp1 = max(0.0, math.cos(yaw * 2.0 - 0.20)) ** 1.6
    if sp1 > 0.15:
        facing = (np.array([0.0, 0.0, 1.0]) @ Rmat.T)[2] >= 0.0
        a1 = (0.76, 0.20, _b3d_wrap_z(0.76) + 0.04) if facing else (-0.76, 0.20, _b3d_wrap_z(-0.76) - 0.05)
        gx, gy = proj_content(a1)
        _b3d_add_star_glint(out, gx, gy, radius=4.2 + 2.6 * sp1, strength=0.92 * sp1)

    # Secondary crisp diamond twinkle on opposite brow corner / temple hinge at half-phase
    sp2 = max(0.0, math.cos(yaw * 2.0 - math.pi + 0.45)) ** 2.2
    if sp2 > 0.20:
        facing = (np.array([0.0, 0.0, 1.0]) @ Rmat.T)[2] >= 0.0
        a2 = (-0.64, 0.25, _b3d_wrap_z(-0.64) + 0.04) if facing else (0.64, 0.25, _b3d_wrap_z(0.64) - 0.05)
        gx2, gy2 = proj_content(a2)
        _b3d_add_star_glint(out, gx2, gy2, radius=3.4 + 2.2 * sp2, strength=0.80 * sp2)

    # Unpremultiply to straight RGBA
    oa = out[..., 3]
    out_rgb = np.where(oa[..., None] > 1e-4, out[..., :3] / np.maximum(oa, 1e-4)[..., None], 0.0)
    arr = np.dstack([np.clip(out_rgb, 0.0, 1.0) * 255.0, np.clip(oa, 0.0, 1.0) * 255.0])
    return Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), "RGBA")


def baller_shades():
    """Media/fx/baller_shades.tga: 512x256 8x4 32-frame 3D rotating 24k gold aviator sunglasses sheet."""
    import numpy as np
    cols, rows, cell = BALLER_SHADES_COLS, BALLER_SHADES_ROWS, BALLER_SHADES_CELL
    pad = (cell - BALLER_SHADES_CONTENT) // 2
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (0, 0, 0, 0))
    for i in range(BALLER_SHADES_FRAMES):
        fr = _baller_shades_frame(i, content_px=BALLER_SHADES_CONTENT)
        sheet.paste(fr, ((i % cols) * cell + pad, (i // cols) * cell + pad))
    # Bleed edge RGB into clear pixels (like crown_gold_sheet) so bilinear filtering never pulls a dark fringe
    arr = np.asarray(bleed(sheet)).copy()
    near = np.asarray(sheet.getchannel("A").point(lambda v: 255 if v else 0).filter(ImageFilter.MaxFilter(7))) > 0
    arr[~near, :3] = (226, 164, 22)
    return Image.fromarray(arr, "RGBA")


BALLER_TEXTURES = [
    ("badge_baller_silver", baller_silver_badge),
    ("fx/baller_shades", baller_shades),
]


def baller_main():
    """python tools/make_media.py --baller: writes and checks the two BALLER MODE textures."""
    for name, fn in BALLER_TEXTURES:
        img = fn().convert("RGBA")
        path = os.path.join(OUT, name + ".tga")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        write_tga(img, path)
        print(check(name, img))
    return 0


# ---------------------------------------------------------------------------
# 2.9.0 GLOW UP: the screens' small atlas, Media/fx/glow_ui.tga (W.GLOW.TEX), 256 x 64
#
#     python tools/make_media.py --glowup
#
# The over-head art (five gold stars, beam, aura, sparks, the SUPERNOVA sheet, starburst, tier-up burst)
# is the painted sheets in Media/fx/glow_up/ (W.GLOW.ART; FX.Nameplates GL.SHEETS). This atlas holds only the flat
# pictures the screens draw; the gold taxi roof light is gone (the maintainer, 19 Dec 2026): every tier is five stars.
# The cells (atlas pixels x, y, w, h; FX.GLOW_CELLS in Wuber/FX/Moments.lua holds the same numbers, and
# FX.GlowBadge / FX.GlowSign are the only callers' way in):
#   sign_off 0,0,64,32   sign_lit 64,0,64,32   sign_baller 128,0,64,32   the rider's sign: five stars in a gentle arc
#                        (off: dark, only inside windows; lit: gold; baller: white-gold, SUPERNOVA too)
#   badge1..4 0,32 / 32,32 / 64,32 / 96,32, 32 x 32 each: the five stars as a little crown, plus the beam from tier 2,
#                        the amber arc from tier 3, white-gold stars and a violet spark from tier 4
#   chevron 192,0,32,16  the pay card's small up arrow (white: tinted in code)
# Flat look: solid fills, one dark outline, a light top edge; drawn SS x larger and scaled down.
# ---------------------------------------------------------------------------

GLOW_CELLS = {
    "sign_off": (0, 0, 64, 32), "sign_lit": (64, 0, 64, 32), "sign_baller": (128, 0, 64, 32),
    "badge1": (0, 32, 32, 32), "badge2": (32, 32, 32, 32), "badge3": (64, 32, 32, 32), "badge4": (96, 32, 32, 32),
    "chevron": (192, 0, 32, 16),
}
GLOW_INK = (0x2A, 0x20, 0x12, 255)          # the outline (a dark brown-black)
GLOW_BODY = {
    "off": ((0x6A, 0x6A, 0x72), (0x3C, 0x3C, 0x44)),
    "lit": ((0xFF, 0xE6, 0x8A), (0xE8, 0xA8, 0x24)),
    "baller": ((0xFF, 0xFF, 0xFF), (0xFF, 0xE2, 0x98)),
}  # top, bottom
GLOW_GOLD = (0xF9, 0xC5, 0x3E)
GLOW_AMBER = (0xFF, 0x9F, 0x2E)
GLOW_VIOLET = (0xA9, 0x74, 0xF5)


def _g_big(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def _g_pts(pts):
    return [(S(x), S(y)) for x, y in pts]


def _g_fill(img, mask, top, bottom, y0, y1):
    """Paints mask (L, img's size) on img with a vertical gradient from top (at y0) to bottom (at y1), cell px."""
    w, h = img.size
    grad = Image.new("RGBA", (w, h))
    gd = ImageDraw.Draw(grad)
    for y in range(h):
        t = min(1.0, max(0.0, (y / float(SS) - y0) / float(max(0.01, y1 - y0))))
        gd.line([(0, y), (w, y)], fill=tuple(int(round(top[i] + (bottom[i] - top[i]) * t)) for i in range(3)) + (255,))
    img.alpha_composite(Image.composite(grad, Image.new("RGBA", (w, h), (0, 0, 0, 0)), mask))


def _g_shape(img, pts):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).polygon(_g_pts(pts), fill=255)
    return m


def _g_down(big, w, h, colour=True):
    small = big.resize((w, h), Image.LANCZOS)
    if not colour:
        out = Image.new("RGBA", (w, h), (255, 255, 255, 0))
        out.putalpha(small.getchannel("A"))
        return out
    return small


def _g_dot(d, cx, cy, r, fill, ink=GLOW_INK, ow=0.6):
    disc(d, cx, cy, r + ow, ink)
    disc(d, cx, cy, r, fill)


def _g_star(img, cx, cy, r, state, ow=1.0):
    """One five-pointed star on img (an SS canvas), centred on cx, cy (cell px), outer radius r: the dark outline, the
    body in the state's gradient, a light top edge."""
    top, bottom = GLOW_BODY[state]
    om = _g_shape(img, star_points(cx, cy, r + ow, (r + ow) * 0.46))
    img.alpha_composite(Image.composite(Image.new("RGBA", img.size, GLOW_INK), Image.new("RGBA", img.size, (0, 0, 0, 0)), om))
    _g_fill(img, _g_shape(img, star_points(cx, cy, r, r * 0.46)), top, bottom, cy - r, cy + r * 0.8)
    d = ImageDraw.Draw(img)
    d.line([S(cx - r * 0.16), S(cy - r * 0.62), S(cx), S(cy - r * 0.9)], fill=(255, 255, 255, 170), width=max(1, int(S(r * 0.12))))


def _g_five(img, cx, cy, span, r, lift, state, ow=1.0):
    """Five stars across span (cell px) centred on cx; the middle one lift px higher (a gentle arc)."""
    for i in range(5):
        k = (i - 2) / 2.0
        _g_star(img, cx + k * span / 2.0, cy - lift * (1 - k * k), r, state, ow)


def glow_sign(state):
    img = _g_big(64, 32)
    _g_five(img, 32, 19, 50, 6.4, 5, state, ow=1.1)
    return bleed(_g_down(img, 64, 32))


def glow_badge(tier):
    img = _g_big(32, 32)
    d = ImageDraw.Draw(img)
    if tier >= 2:  # the beam into the sky
        d.rectangle([S(14.6), S(0.5), S(17.4), S(13)], fill=GLOW_GOLD + (200,))
    if tier >= 3:  # the amber arc under the crown
        d.arc([S(3.5), S(9), S(28.5), S(31)], 20, 160, fill=GLOW_INK, width=int(S(3.0)))
        d.arc([S(4.1), S(9.6), S(27.9), S(30.4)], 22, 158, fill=GLOW_AMBER + (255,), width=int(S(1.8)))
    _g_five(img, 16, 19, 21, 3.6, 6, "baller" if tier >= 4 else "lit", ow=0.8)
    if tier >= 4:  # a violet spark on each side
        for x in (3.2, 28.8):
            d.polygon(_g_pts(star_points(x, 8, 2.8, 0.9, n=4, rot=-90)), fill=GLOW_VIOLET + (255,))
    return bleed(_g_down(img, 32, 32))


def glow_chevron():
    img = _g_big(32, 16)
    thick_line(ImageDraw.Draw(img), [(5, 12.5), (16, 3.5), (27, 12.5)], 3.6, (255, 255, 255, 255))
    return _g_down(img, 32, 16, colour=False)


def glow_ui_atlas():
    """Media/fx/glow_ui.tga: the screens' GLOW UP pictures in one 256 x 64 atlas (cells: GLOW_CELLS)."""
    art = {
        "sign_off": glow_sign("off"), "sign_lit": glow_sign("lit"), "sign_baller": glow_sign("baller"),
        "badge1": glow_badge(1), "badge2": glow_badge(2), "badge3": glow_badge(3), "badge4": glow_badge(4),
        "chevron": glow_chevron(),
    }
    sheet = Image.new("RGBA", (256, 64), (255, 255, 255, 0))
    for name, (x, y, w, h) in GLOW_CELLS.items():
        cell = art[name]
        assert cell.size == (w, h), (name, cell.size)
        sheet.paste(cell, (x, y))
    return sheet


GLOW_TEXTURES = [("fx/glow_ui", glow_ui_atlas)]


def glowup_main(argv):
    """python tools/make_media.py --glowup [--preview PNG]: writes and checks Media/fx/glow_ui.tga (and a 4x PNG for
    people, on a dark and a light half)."""
    for name, fn in GLOW_TEXTURES:
        img = fn().convert("RGBA")
        path = os.path.join(OUT, name + ".tga")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        write_tga(img, path)
        print(check(name, img))
        if argv[:1] == ["--preview"] and len(argv) > 1:
            big = img.resize((img.size[0] * 2, img.size[1] * 2), Image.NEAREST)
            bg = Image.new("RGBA", (big.size[0], big.size[1] * 2), (0x1B, 0x1B, 0x1F, 255))
            bg.paste((0xEE, 0xEE, 0xF2, 255), (0, big.size[1], big.size[0], big.size[1] * 2))
            bg.alpha_composite(big, (0, 0))
            bg.alpha_composite(big, (0, big.size[1]))
            bg.save(argv[1])
            print("preview:", argv[1])
    return 0


TEXTURES = [
    ("rounded", rounded),
    ("rounded_edge", rounded_edge),  # 2.6.0: the flat cards' 1 px edge
    ("pill", pill),
    ("shadow", shadow),
    ("circle", circle),
    ("ring", lambda: ring(64, 5.0)),
    ("pulse", lambda: ring(128, 3.0, blur=0.4)),
    ("glow", glow),
    ("pin", pin),
    ("summon", summon),
    ("ride", ride),
    ("check", check_mark),
    ("star", lambda: star(True)),
    ("star_outline", lambda: star(False)),
    ("radar", radar),
    ("fade", fade),
    ("gradient", gradient),
    ("icon", icon),
    ("minimap", minimap),
    ("portal", portal_mark),  # 2.6.0: the flat portal mark (portal() is the old art)
    ("badge", badge),
    ("header", header),
    ("wordmark", wordmark),
    ("pill_outline", pill_outline),
    ("radar_vm", radar_vm),
    ("hgrad", hgrad),
    ("winbg", winbg),
    ("close", close_glyph),
    ("back", back_glyph),
    ("search", search_glyph),
    ("arc", arc),
    ("gear", gear_glyph),
    ("heart", lambda: heart(True)),
    ("heart_outline", lambda: heart(False)),
    ("bell", bell_glyph),
    ("chat", chat_glyph),
    ("crown", crown_glyph),
    ("lock", lock_glyph),
    ("clock", clock_glyph),
    ("coin", coin_glyph),
    ("trophy", trophy_glyph),
    ("shimmer", shimmer),
    ("edge", border_glow),
    ("phone", phone),
    ("screen", screen_bg),
    ("phonekey", phone_key),
    ("signal", signal_bars),
    ("battery", battery_glyph),
    ("battery_fill", battery_fill),
    ("fold", fold_glyph),
    ("dash", dash_line),
    ("shield", shield_glyph),
    ("note", note_glyph),  # round 9: customer notes
    ("gift", gift_glyph),  # round 9: the Gifted stamp
    ("wheel", wheel_glyph),  # design round 1: the pictures
    ("question", question_glyph),
    ("bug", bug_glyph),
    ("speaker", speaker_glyph),
    ("phone_glyph", phone_glyph),
    ("chevron", chevron_glyph),
    ("click", click_glyph),  # a portal click
    ("soulshard", soulshard),  # 2.6.0: the soul shard picture, design C (still; the turning sheet is Media/fx/soulshard)
] + PHONE_TEXTURES + FLATFX_TEXTURES + GOLD_TEXTURES + BALLER_TEXTURES + GLOW_TEXTURES  # 2.6.0: the flat phone emblems and the flat effects; the gold marks; 2.8.1: BALLER MODE


def fonts():
    """Copies Poppins (SIL Open Font License 1.1) into Media/fonts with its licence."""
    dest = os.path.join(OUT, "fonts")
    os.makedirs(dest, exist_ok=True)
    have = [n for n in POPPINS if os.path.exists(os.path.join(POPPINS_DIR, n))]
    licence = next((p for p in OFL_SOURCES if os.path.exists(p)), None)
    if len(have) != len(POPPINS) or not licence:
        print("note: Poppins or the OFL text not found; the addon falls back to Arial Narrow")
        return []
    import shutil
    for n in have:
        shutil.copyfile(os.path.join(POPPINS_DIR, n), os.path.join(dest, n))
    with open(licence, encoding="utf-8") as f:
        text = f.read()
    with open(os.path.join(dest, "OFL.txt"), "w", encoding="utf-8") as f:
        f.write("Poppins fonts (Poppins-Regular.ttf, Poppins-Medium.ttf, Poppins-Bold.ttf)\n")
        f.write("Copyright 2020 The Poppins Project Authors (https://github.com/itfoundry/Poppins)\n\n")
        f.write("This Font Software is licensed under the SIL Open Font License, Version 1.1.\n")
        f.write("This license is copied below, and is also available with a FAQ at:\n")
        f.write("https://openfontlicense.org\n\n\n")
        f.write(text)
    for n in have:
        ImageFont.truetype(os.path.join(dest, n), 12)  # loads: not damaged
    return have


def main():
    """python3 tools/make_media.py [name ...]: every texture (and the fonts), or only those named."""
    os.makedirs(OUT, exist_ok=True)
    if sys.argv[1:2] == ["--emblem-preview"]:
        print(emblem_preview(sys.argv[2]))
        return 0
    if sys.argv[1:2] == ["--top-titles-preview"]:
        print(top_titles_preview(sys.argv[2]))
        return 0
    if sys.argv[1:2] == ["--flatfx-preview"]:
        print(flatfx_preview(sys.argv[2]))
        return 0
    if sys.argv[1:2] == ["--crown-gold"]:
        return crown_gold_main(sys.argv[2:])
    if sys.argv[1:2] == ["--gold-marks"]:
        return gold_marks_main(sys.argv[2:])
    if sys.argv[1:2] == ["--baller"]:
        return baller_main()
    if sys.argv[1:2] == ["--skins"]:
        import make_skin_media
        return make_skin_media.main(sys.argv[2:])
    if sys.argv[1:2] == ["--glowup"]:
        return glowup_main(sys.argv[2:])
    only = set(sys.argv[1:])
    if not only:
        print("fonts:", ", ".join(fonts()) or "none")
    report = []
    for name, fn in TEXTURES:
        if only and name not in only:
            continue
        img = fn().convert("RGBA")
        os.makedirs(os.path.dirname(os.path.join(OUT, name + ".tga")), exist_ok=True)
        write_tga(img, os.path.join(OUT, name + ".tga"))
        report.append(check(name, img))
    print("\n".join(report))
    print("%d textures written to %s" % (len(report), os.path.normpath(OUT)))


if __name__ == "__main__":
    sys.exit(main())
