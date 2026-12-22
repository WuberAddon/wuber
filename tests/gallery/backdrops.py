#!/usr/bin/env python3
"""What stands behind Wuber's window in a gallery picture: a scene like the game's, drawn here from sums (no picture of the game).

  night   hills under a moon, dark firs, a few lanterns
  snow    the same land by day under snow: the lightest world a see-through window can stand in front of
  dusk, black   plain, as the gallery drew before; black shows every edge

The same scene always looks the same, and lies still behind the window as the world does: a picture shows the part that is behind it.

  from backdrops import paint
  back = paint("snow")            # for tools/living-shots.py render(scene, name, back)
  python tests/gallery/backdrops.py snow out.png [width height]
"""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

PLAIN = {"dusk": (24, 26, 32), "black": (0, 0, 0)}
SCENES = ("night", "snow")
NAMES = SCENES + tuple(PLAIN)
WIDE, HIGH = 1500, 900  # the size it is drawn at; a picture takes the part it needs, at its own size

COLOURS = {
    "night": {"sky": ((8, 8, 34), (40, 38, 92)), "light": (236, 230, 255), "halo": (118, 108, 214), "ridge": ((74, 62, 116), (50, 44, 92), (38, 40, 74), (28, 32, 54), (16, 20, 34)),
              "rim": (120, 106, 170), "fir": ((34, 40, 56), (22, 28, 42), (10, 14, 22)), "mist": 26},
    "snow": {"sky": ((92, 146, 206), (164, 194, 222)), "light": (255, 253, 236), "halo": (246, 252, 255), "ridge": ((190, 204, 222), (160, 182, 210), (222, 230, 240), (232, 237, 244), (248, 249, 252)),
             "rim": (238, 243, 252), "fir": ((150, 176, 188), (112, 142, 156), (70, 98, 112)), "mist": 14},
}
LAMPS = ((0.053, 0.578, 0.9), (0.166, 0.711, 1.3), (0.373, 0.622, 1.0), (0.407, 0.636, 0.7), (0.547, 0.889, 1.6), (0.673, 0.767, 1.4), (0.887, 0.667, 1.0), (0.28, 0.922, 1.2), (0.80, 0.911, 1.6))


def _ridge(rnd, base, swing):
    """the upper edge of a line of hills, one height a pixel"""
    waves = [(swing / (n + 1), rnd.uniform(0.6, 1.5) * (n + 1) * 2 * math.pi / WIDE, rnd.uniform(0, 6.3)) for n in range(6)]
    return [base + sum(a * math.sin(x * f + p) for a, f, p in waves) for x in range(WIDE + 1)]


def _fir(draw, x, foot, tall, colour):
    wide = tall * 0.17
    draw.rectangle((x - tall * 0.02, foot - tall * 0.12, x + tall * 0.02, foot), fill=colour)
    for i in range(5):  # five skirts, each lower one wider
        top, low = foot - tall * (1 - 0.17 * i), foot - tall * (0.72 - 0.165 * i)
        half = wide * (0.36 + 0.16 * i)
        draw.polygon(((x, top), (x - half, low), (x + half, low)), fill=colour)


def _soft(size, seed, cells, strength):
    """clouds of light and dark round 128, for mist"""
    rnd = random.Random(seed)
    out = Image.new("L", size, 128)
    for n, share in ((cells, 1.0), (cells * 2, 0.5), (cells * 4, 0.28)):
        small = Image.new("L", (n * 5 // 3, n))
        small.putdata([128 + int(rnd.uniform(-1, 1) * strength * share) for _ in range(small.size[0] * small.size[1])])
        out = Image.blend(out, small.resize(size, Image.BICUBIC), share / (1 + share))
    return out


def _glow(canvas, x, y, reach, colour, strength):
    r = int(reach)
    dot = Image.radial_gradient("L").resize((2 * r, 2 * r), Image.BICUBIC).point(lambda v: int(max(0.0, 1 - v / 181.0) ** 2.2 * 255 * strength))
    canvas.paste(Image.new("RGB", dot.size, colour), (int(x - r), int(y - r)), dot)


def draw(name):
    """the whole scene, WIDE x HIGH"""
    c, rnd = COLOURS[name], random.Random(7)
    img = Image.new("RGB", (WIDE, HIGH))
    d = ImageDraw.Draw(img)
    for y in range(HIGH):
        k = min(1.0, y / (HIGH * 0.42))
        d.line((0, y, WIDE, y), fill=tuple(int(a + (b - a) * k) for a, b in zip(*c["sky"])))
    moon = (WIDE * 0.753, HIGH * 0.167)
    _glow(img, moon[0], moon[1], 330, c["halo"], 0.95)
    if name == "night":
        for _ in range(130):
            x, y, v = rnd.randrange(WIDE), rnd.randrange(int(HIGH * 0.3)), rnd.randrange(70, 190)
            img.putpixel((x, y), (v, v, min(255, v + 30)))
    ImageDraw.Draw(img).ellipse((moon[0] - 45, moon[1] - 45, moon[0] + 45, moon[1] + 45), fill=c["light"])
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    for i, (base, swing) in enumerate(((0.32, 34), (0.53, 40), (0.61, 36), (0.71, 30), (0.82, 26))):
        top = _ridge(rnd, HIGH * base, swing)
        cut = Image.new("L", (WIDE, HIGH), 0)
        ImageDraw.Draw(cut).polygon([(0, HIGH)] + list(enumerate(top)) + [(WIDE, HIGH)], fill=255)
        hill = Image.new("RGB", (WIDE, HIGH), c["ridge"][i])
        # its upper edge catches the light, and mist lies in the valley before the next one
        rim = ImageDraw.Draw(hill)
        for n in range(26, 0, -1):
            k = 0.55 * (1 - n / 26.0) if i < 4 else 0.25 * (1 - n / 26.0)
            rim.line([(x, y + n - 1) for x, y in enumerate(top)], fill=tuple(int(a + (b - a) * k) for a, b in zip(c["ridge"][i], c["rim"])), width=2)
        img.paste(hill, (0, 0), cut)
        if i >= 2:
            d = ImageDraw.Draw(img)
            for _ in range((22, 20, 17)[i - 2]):
                x, tall = rnd.randrange(WIDE), (46, 100, 230)[i - 2] * rnd.uniform(0.7, 1.15)
                _fir(d, x, top[x] + tall * rnd.uniform(0.2, 0.5), tall, c["fir"][i - 2])
    img = img.filter(ImageFilter.GaussianBlur(0.7))
    if name == "night":
        for x, y, size in LAMPS:
            _glow(img, x * WIDE, y * HIGH, 62 * size, (226, 160, 92), 0.75)
            _glow(img, x * WIDE, y * HIGH, 13 * size, (255, 236, 160), 1.0)
    mist = _soft((WIDE, HIGH), 3, 9, 100)
    k = c["mist"] / 100.0
    lift = mist.point(lambda v: int(max(0, v - 128) * 2 * k))
    drop = mist.point(lambda v: int(max(0, 128 - v) * 2 * k))
    img.paste(Image.new("RGB", img.size, (255, 255, 255) if name == "snow" else (120, 110, 160)), (0, 0), lift)
    img.paste(Image.new("RGB", img.size, (120, 136, 164) if name == "snow" else (0, 0, 10)), (0, 0), drop)
    return img


_drawn = {}


def paint(name):
    """-> a colour, or a function(size, corner, scale, screen) that gives the part of the scene behind a picture: size in pixels, its upper left
    corner in the game's units (from the lower left of the screen), pixels in one unit, the screen's size in units"""
    if name in PLAIN:
        return PLAIN[name]
    if name not in SCENES:
        raise ValueError("no backdrop called %s (%s)" % (name, ", ".join(NAMES)))

    def part(size, corner, scale, screen):
        if name not in _drawn:
            _drawn[name] = draw(name)
        img = _drawn[name]
        wide, high = screen or (1365.33, 768)
        k = max(wide / WIDE, high / HIGH) * scale  # it fills the screen; what is too much goes at both sides
        x0 = (corner[0] - (wide - WIDE * k / scale) / 2) * scale / k
        y0 = ((high - corner[1]) - (high - HIGH * k / scale) / 2) * scale / k
        return img.transform(size, Image.AFFINE, (1 / k, 0, x0, 0, 1 / k, y0), Image.BICUBIC)

    return part


if __name__ == "__main__":
    pic = draw(sys.argv[1]) if sys.argv[1] in SCENES else Image.new("RGB", (WIDE, HIGH), PLAIN[sys.argv[1]])
    if len(sys.argv) > 4:
        pic = pic.resize((int(sys.argv[3]), int(sys.argv[4])), Image.BICUBIC)
    pic.save(sys.argv[2])
