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


def _wrap_lines(draw, text, f, max_w):
    lines = []
    for para in text.split("\n"):
        words = para.split(" ")
        if not words:
            lines.append("")
            continue
        cur = words[0]
        for w in words[1:]:
            cand = cur + " " + w
            if draw.textlength(cand, font=f) <= max_w:
                cur = cand
            else:
                lines.append(cur)
                cur = w
        lines.append(cur)
    return lines


def _grad_rgba(g0, g1, k, base=None):
    out = []
    for i in range(4):
        v = g0[i] + (g1[i] - g0[i]) * k
        if base is not None and i < 3:
            v = v * base[i]
        out.append(max(0, min(255, int(v * 255))))
    return tuple(out)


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
                    g0 = gr[0] if len(gr[0]) >= 4 else list(gr[0]) + [1.0]
                    g1 = gr[1] if len(gr[1]) >= 4 else list(gr[1]) + [1.0]
                    rd = ImageDraw.Draw(layer)
                    if it.get("gradDir") == "HORIZONTAL":
                        for xx in range(bw):
                            k = xx / max(1, bw - 1)
                            rd.line([(xx, 0), (xx, bh)], fill=_grad_rgba(g0, g1, k, c))
                    else:
                        for yy in range(bh):
                            k = 1 - yy / max(1, bh - 1)
                            rd.line([(0, yy), (bw, yy)], fill=_grad_rgba(g0, g1, k, c))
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
                    g0 = gr[0] if len(gr[0]) >= 4 else list(gr[0]) + [1.0]
                    g1 = gr[1] if len(gr[1]) >= 4 else list(gr[1]) + [1.0]
                    ramp = Image.new("RGBA", layer.size)
                    rd = ImageDraw.Draw(ramp)
                    if it.get("gradDir") == "HORIZONTAL":
                        for xx in range(bw):
                            k = xx / max(1, bw - 1)
                            rd.line([(xx, 0), (xx, bh)], fill=_grad_rgba(g0, g1, k))
                    else:
                        for yy in range(bh):
                            k = 1 - yy / max(1, bh - 1)
                            rd.line([(0, yy), (bw, yy)], fill=_grad_rgba(g0, g1, k))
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
            fsize = (it.get("size") or 12) * SCALE
            f = font(fsize)
            fill = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), int(255 * a))
            lay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
            dl = ImageDraw.Draw(lay)
            fb = it.get("frameBox")
            if fb:
                fx0, fy0, fx1, fy1 = px(fb)
            else:
                fx0, fy0, fx1, fy1 = x0, y0, x1, y1
            jh = (it.get("justifyH") or "CENTER").upper()
            if jh == "LEFT":
                tx, ha = fx0, "l"
            elif jh == "RIGHT":
                tx, ha = fx1, "r"
            else:
                tx, ha = (fx0 + fx1) / 2, "m"
            text = it["text"]
            fw = fx1 - fx0
            if it.get("wordWrap") and fw > 0:
                lines = _wrap_lines(dl, text, f, fw)
            else:
                lines = text.split("\n")
            jv = (it.get("justifyV") or "MIDDLE").upper()
            line_h = max(1, int(fsize * 1.24))
            total_h = line_h * max(1, len(lines))
            if len(lines) <= 1 and jv == "MIDDLE":
                dl.text((tx, (fy0 + fy1) / 2), lines[0] if lines else "", font=f, fill=fill, anchor=ha + "m")
            else:
                if jv == "TOP":
                    start_y = fy0
                elif jv == "BOTTOM":
                    start_y = max(fy0, fy1 - total_h)
                else:
                    start_y = fy0 + max(0.0, (fy1 - fy0 - total_h) / 2.0)
                for idx, line in enumerate(lines):
                    dl.text((tx, start_y + idx * line_h), line, font=f, fill=fill, anchor=ha + "a")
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
