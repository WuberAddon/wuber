#!/usr/bin/env python3
"""Draws the scene files that tests/fx/living_readability_test.lua and tests/theme/living_phone_shape_test.lua write
(WUBER_SHOTS_DIR) into PNGs, and checks the words it draws.

A flat picture of the fake game's draw order: colour fills, the real skin art (tint, alpha, ADD, BLEND or MOD,
texture window, turn) and the texts, back to front. Not the game's renderer: no rounded art.

Texts are drawn as the game lays them out: in the addon's own font file (Wuber/Media/fonts) at the label's size
times its scale, wrapped to the label's own box (rect) when it wraps, each line placed by the label's justify.
A scene item may instead carry its lines already placed ("lines": [{text, box}], e.g. a layout-check scene with
real font metrics); each line is then drawn at the width the layout measured.

The check (19 Dec: the Drive welcome's line was drawn as one long line past both sides of the phone, and the
LEFT rows each started at a different x, because this tool drew every text as one centred line and nothing
looked): every drawn line must lie inside the scene's window ("win", else the crop), inside its own label's
box, and a LEFT (RIGHT) line must start (end) at its box's edge. Each failure is printed as "PROBLEM ..." and
the exit code is 1.

  python tools/living-shots.py <scene dir> <out dir>
  python tools/living-shots.py --selftest          the check on made-up scenes (seconds)
"""
import json
import os
import re
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SCALE = 2
SLOP = 1.5  # scene units a line may pass an edge by (rounding)
WINFONTS = os.path.join(os.environ.get("WINDIR") or os.environ.get("SystemRoot") or "", "Fonts")
FALLBACK = ["segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"]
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


def font_file(path, text):
    """the font a label draws in: the addon's own file, else a system font that has the script's letters"""
    p = (path or "").replace("\\", "/")
    wide = any(ord(ch) > 0x2FFF for ch in text)
    i = p.find("AddOns/Wuber/")
    if i >= 0 and not wide:
        full = os.path.join(ROOT, "Wuber", p[i + len("AddOns/Wuber/"):])
        if os.path.isfile(full):
            return full
    names = []
    if "ARIALN" in p.upper():
        names.append("ARIALN.TTF")
    if any(0xAC00 <= ord(ch) <= 0xD7A3 for ch in text):
        names.append("malgun.ttf")
    elif wide:
        names.append("msyh.ttc")
    names += FALLBACK
    for n in names:
        full = os.path.join(WINFONTS, n)
        if os.path.isfile(full):
            return full
    return names[-1]


def font(path, size, text):
    f = font_file(path, text)
    size = max(6, int(round(size)))
    if (f, size) not in _fonts:
        try:
            _fonts[(f, size)] = ImageFont.truetype(f, size)
        except OSError:
            _fonts[(f, size)] = ImageFont.load_default()
    return _fonts[(f, size)]


def plain(text):
    text = re.sub(r"\|c[0-9a-fA-F]{8}", "", text or "")
    text = re.sub(r"\|T.*?\|t", "  ", text)
    return text.replace("|r", "")


def wrap(fnt, text, width):
    """the game's word wrap: words (or, in text without spaces, characters) onto lines no wider than width"""
    out = []
    for para in text.split("\n"):
        spaced = " " in para
        units = para.split(" ") if spaced else list(para)
        cur = ""
        for u in units:
            t = (cur + (" " if spaced else "") + u) if cur else u
            if cur and fnt.getlength(t) > width:
                out.append(cur)
                cur = u
            else:
                cur = t
        out.append(cur)
    return out


def text_lines(it):
    """the lines a text item draws: [(words, (l, b, r, t) in scene units, measured)]; measured = placed by the scene"""
    size = (it.get("size") or 12) * (it.get("scale") or 1)
    if it.get("lines"):
        return [(ln["text"], tuple(ln["box"]), True) for ln in it["lines"]], size
    text = plain(it["text"])
    rect = it.get("rect")
    l, b, r, t = rect or it["box"]
    fnt = font(it.get("font"), size * SCALE, text)
    lines = wrap(fnt, text, (r - l) * SCALE + 0.5) if rect and it.get("wrap") else text.split("\n")
    lh = size * 1.32
    jh, jv = it.get("justify") or "CENTER", it.get("justifyV") or "MIDDLE"
    block = lh * len(lines)
    top = t if jv == "TOP" else (b + block if jv == "BOTTOM" else (b + t + block) / 2)
    out = []
    for i, s in enumerate(lines):
        w = fnt.getlength(s) / SCALE
        x = l if jh == "LEFT" else (r - w if jh == "RIGHT" else (l + r - w) / 2)
        y = top - i * lh
        out.append((s, (x, y - lh, x + w, y), False))
    return out, size


def check_line(name, it, s, drawn, edge, problems):
    if (it.get("a") or 0) <= 0.05 or not s.strip():
        return
    short = s.strip()[:60]
    if edge and (drawn[0] < edge[0] - SLOP or drawn[2] > edge[2] + SLOP):
        problems.append("%s: a line drawn past the window (x %.0f..%.0f, window %.0f..%.0f): %s" % (name, drawn[0], drawn[2], edge[0], edge[2], short))
    rect = it.get("rect")
    # only a label with a width of its own (it wraps there) or lines the scene placed: a label sized to its words has
    # the fake game's rough width as its box, so its own box says nothing about where the game draws it
    if not rect or not (it.get("wrap") or it.get("lines")):
        return
    if drawn[0] < rect[0] - SLOP or drawn[2] > rect[2] + SLOP:
        problems.append("%s: a line runs past its own label's box (x %.0f..%.0f, box %.0f..%.0f): %s" % (name, drawn[0], drawn[2], rect[0], rect[2], short))
    j = it.get("justify") or "CENTER"
    if j == "LEFT" and abs(drawn[0] - rect[0]) > SLOP:
        problems.append("%s: a LEFT line starts %.1f off its box's left edge: %s" % (name, drawn[0] - rect[0], short))
    if j == "RIGHT" and abs(drawn[2] - rect[2]) > SLOP:
        problems.append("%s: a RIGHT line ends %.1f off its box's right edge: %s" % (name, drawn[2] - rect[2], short))


def _grad_rgba(g0, g1, k, base=None):
    """a gradient stop between g0 and g1 (r, g, b, a), times the texture's own colour when base is given"""
    out = []
    for i in range(4):
        v = g0[i] + (g1[i] - g0[i]) * k
        if base is not None and i < 3:
            v = v * base[i]
        out.append(max(0, min(255, int(v * 255))))
    return tuple(out)


def render(scene, name="scene"):
    cl, cb, cr, ct = scene["crop"]
    edge = scene.get("win") or [cl, cb, cr, ct]
    w, h = int((cr - cl) * SCALE), int((ct - cb) * SCALE)
    canvas = Image.new("RGBA", (w, h), (24, 26, 32, 255))
    problems = []

    def px(box):
        l, b, r, t = box
        return int((l - cl) * SCALE), int((ct - t) * SCALE), int((r - cl) * SCALE), int((ct - b) * SCALE)

    for it in sorted(scene["items"], key=lambda i: i["z"]):
        x0, y0, x1, y1 = px(it.get("rect") or it["box"])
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
                glow = Image.composite(add, Image.new("RGB", canvas.size, (0, 0, 0)), la)
                base = canvas.convert("RGB")
                canvas = Image.merge("RGBA", (*ImageChops.add(base, glow).split(), canvas.getchannel("A")))
            else:
                lay.putalpha(la)
                canvas = Image.alpha_composite(canvas, lay)
        else:
            c = it.get("color") or [1, 1, 1, 1]
            fill = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), int(255 * a))
            lay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
            lines, size = text_lines(it)
            for s, box, measured in lines:
                if not s.strip():
                    continue
                lx0, ly0, lx1, ly1 = px(box)
                fnt = font(it.get("font"), size * SCALE, s)
                natural = fnt.getlength(s)
                if measured and lx1 - lx0 > 2 and abs(natural - (lx1 - lx0)) > 0.03 * (lx1 - lx0):
                    # the scene measured this line in the game's font (maybe not on this PC): drawn at that width
                    tmp = Image.new("RGBA", (int(natural) + 4, max(1, ly1 - ly0) + 8), (0, 0, 0, 0))
                    ImageDraw.Draw(tmp).text((0, tmp.size[1] / 2), s, font=fnt, fill=fill, anchor="lm")
                    tmp = tmp.resize((max(1, lx1 - lx0), tmp.size[1]))
                    lay.alpha_composite(tmp, (max(0, lx0), max(0, int((ly0 + ly1) / 2 - tmp.size[1] / 2))))
                    drawn = box
                else:
                    ImageDraw.Draw(lay).text((lx0, (ly0 + ly1) / 2), s, font=fnt, fill=fill, anchor="lm")
                    drawn = (box[0], box[1], box[0] + natural / SCALE, box[3])
                check_line(name, it, s, drawn, edge, problems)
            canvas = Image.alpha_composite(canvas, lay)
    return canvas.convert("RGB"), problems


def selftest():
    """the check on made-up scenes: the 19 Dec picture fails, the same words wrapped in their box pass"""
    words = "Any class can run it: a Warlock friend or your own Warlock casts, you invite riders, set the price and press one big button."
    base = {"crop": [0, 0, 420, 300], "win": [20, 10, 400, 290]}
    old = dict(base, items=[{"k": "text", "z": [1], "a": 1, "text": words, "size": 12, "box": [10, 200, 410, 216]}])
    new = dict(base, items=[{"k": "text", "z": [1], "a": 1, "text": words, "size": 12, "box": [10, 200, 410, 216],
                             "rect": [46, 160, 374, 216], "justify": "CENTER", "justifyV": "TOP", "wrap": True}])
    rows = dict(base, items=[{"k": "text", "z": [1], "a": 1, "text": "Riders pay", "size": 12, "box": [60, 100, 300, 116],
                              "lines": [{"text": "Riders pay", "box": [80, 100, 140, 116]}], "rect": [60, 100, 300, 116], "justify": "LEFT"}])
    fails = []
    if not render(old, "old")[1]:
        fails.append("one long line past the window was not caught")
    if render(new, "new")[1]:
        fails.append("the wrapped line failed: " + "; ".join(render(new, "new")[1]))
    if not any("LEFT line" in p for p in render(rows, "rows")[1]):
        fails.append("a LEFT row off its box's left edge was not caught")
    for f in fails:
        print("SELFTEST FAIL " + f)
    print("selftest: %s" % ("FAIL" if fails else "PASS"))
    return 1 if fails else 0


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except (AttributeError, ValueError):
        pass
    if len(sys.argv) > 1 and sys.argv[1] == "--selftest":
        sys.exit(selftest())
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    n, bad = 0, []
    for name in sorted(os.listdir(src)):
        if name.endswith(".json"):
            with open(os.path.join(src, name), "r", encoding="utf-8") as fh:
                scene = json.load(fh)
            img, problems = render(scene, name[:-5])
            img.save(os.path.join(out, name[:-5] + ".png"))
            bad += problems
            n += 1
    for p in bad:
        print("PROBLEM " + p)
    print("wrote %d pictures to %s, %d problems" % (n, out, len(bad)))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
