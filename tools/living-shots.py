#!/usr/bin/env python3
"""Draws the scene files that tests/fx/living_readability_test.lua writes (WUBER_SHOTS_DIR) into PNGs.

A flat picture of the fake game's draw order: colour fills, the real skin art (tint, alpha, ADD or BLEND,
texture window, turn) and the texts, back to front. Not the game's renderer: no real fonts or rounded art.

  python tools/living-shots.py <scene dir> <out dir>
"""
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SCALE = 2
FONTS = ["segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"]
_cache = {}
_fonts = {}


def art(path):
    p = path.replace("\\", "/")
    marker = "AddOns/Wuber/"
    i = p.find(marker)
    if i < 0:
        return None
    rel = p[i + len(marker):]
    for cand in (rel, rel + ".tga", rel + ".png"):
        full = os.path.join(ROOT, "Wuber", cand)
        if os.path.isfile(full):
            if full not in _cache:
                _cache[full] = Image.open(full).convert("RGBA")
            return _cache[full]
    return None


def font(size):
    size = max(8, int(size))
    if size not in _fonts:
        f = None
        for cand in FONTS:
            try:
                f = ImageFont.truetype(cand, size)
                break
            except OSError:
                pass
        _fonts[size] = f or ImageFont.load_default()
    return _fonts[size]


def render(scene):
    cl, cb, cr, ct = scene["crop"]
    w, h = int((cr - cl) * SCALE), int((ct - cb) * SCALE)
    canvas = Image.new("RGBA", (w, h), (24, 26, 32, 255))

    def px(box):
        l, b, r, t = box
        return int((l - cl) * SCALE), int((ct - t) * SCALE), int((r - cl) * SCALE), int((ct - b) * SCALE)

    for it in sorted(scene["items"], key=lambda i: i["z"]):
        x0, y0, x1, y1 = px(it["box"])
        bw, bh = x1 - x0, y1 - y0
        if bw <= 0 or bh <= 0:
            continue
        a = max(0.0, min(1.0, it["a"]))
        if it["k"] == "tex":
            vx = it.get("vertex") or [1, 1, 1, 1]
            if it["path"] == "color" and it.get("color"):
                c = it["color"]
                layer = Image.new("RGBA", (bw, bh), (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), 255))
                gr = it.get("grad")
                if gr:
                    rd = ImageDraw.Draw(layer)
                    for yy in range(bh):
                        k = 1 - yy / max(1, bh - 1)
                        rd.line([(0, yy), (bw, yy)], fill=tuple(int(c[i] * (gr[0][i] + (gr[1][i] - gr[0][i]) * k) * 255) for i in range(3)) + (255,))
                alpha = a
            else:
                src = art(it["path"])
                if src is None:
                    continue
                co = it.get("coord")
                if co and len(co) >= 4:
                    if len(co) == 8:
                        xs, ys = co[0::2], co[1::2]
                        co = [min(xs), max(xs), min(ys), max(ys)]
                    sw, sh = src.size
                    src = src.crop((int(co[0] * sw), int(co[2] * sh), max(int(co[1] * sw), int(co[0] * sw) + 1), max(int(co[3] * sh), int(co[2] * sh) + 1)))
                layer = src.resize((bw, bh))
                tint = Image.new("RGBA", layer.size, (int(vx[0] * 255), int(vx[1] * 255), int(vx[2] * 255), 255))
                layer = ImageChops.multiply(layer, tint)
                gr = it.get("grad")
                if gr:
                    # a vertical gradient (SetGradient): bottom colour gr[0] to top colour gr[1]
                    ramp = Image.new("RGBA", layer.size)
                    rd = ImageDraw.Draw(ramp)
                    for yy in range(bh):
                        k = 1 - yy / max(1, bh - 1)
                        rd.line([(0, yy), (bw, yy)], fill=tuple(int((gr[0][i] + (gr[1][i] - gr[0][i]) * k) * 255) for i in range(3)) + (255,))
                    layer = ImageChops.multiply(layer, ramp)
                alpha = a
                if it.get("rot"):
                    layer = layer.rotate(-it["rot"] * 57.29578, expand=False)
            lay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
            lay.paste(layer, (x0, y0))
            la = lay.getchannel("A").point(lambda v: int(v * alpha))
            if it.get("blend") == "MOD":
                # multiply: the canvas times the art, as far as the art's alpha reaches
                mul = ImageChops.multiply(canvas.convert("RGB"), Image.merge("RGB", lay.split()[:3]))
                canvas = Image.merge("RGBA", (*Image.composite(mul, canvas.convert("RGB"), la).split(), canvas.getchannel("A")))
            elif it.get("blend") == "ADD":
                add = Image.merge("RGB", [ch.point(lambda v: v) for ch in lay.split()[:3]])
                mask = la
                glow = Image.composite(add, Image.new("RGB", canvas.size, (0, 0, 0)), mask)
                base = canvas.convert("RGB")
                canvas = Image.merge("RGBA", (*ImageChops.add(base, glow).split(), canvas.getchannel("A")))
            else:
                lay.putalpha(la)
                canvas = Image.alpha_composite(canvas, lay)
        else:
            c = it.get("color") or [1, 1, 1, 1]
            d = ImageDraw.Draw(canvas)
            f = font((it.get("size") or 12) * SCALE)
            fill = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), int(255 * a))
            lay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
            ImageDraw.Draw(lay).text(((x0 + x1) / 2, (y0 + y1) / 2), it["text"], font=f, fill=fill, anchor="mm")
            canvas = Image.alpha_composite(canvas, lay)
    return canvas.convert("RGB")


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    n = 0
    for name in sorted(os.listdir(src)):
        if name.endswith(".json"):
            with open(os.path.join(src, name), "r", encoding="utf-8") as fh:
                scene = json.load(fh)
            render(scene).save(os.path.join(out, name[:-5] + ".png"))
            n += 1
    print("wrote %d pictures to %s" % (n, out))


if __name__ == "__main__":
    main()
