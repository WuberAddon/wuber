#!/usr/bin/env python3
"""Draws the scene files that tests/fx/living_readability_test.lua and tests/theme/living_phone_shape_test.lua write
(WUBER_SHOTS_DIR) into PNGs, and checks the words it draws.

A flat picture of the fake game's draw order: colour fills, the real skin art (tint, alpha, ADD, BLEND or MOD,
texture window, turn) and the texts, back to front. Not the game's renderer: no rounded art.

Texts are drawn as the game lays them out: in the addon's own font file (Wuber/Media/fonts) at the label's size
times its scale, wrapped to the label's own box (rect) when it wraps, each line placed by the label's justify.
A scene item may instead carry its lines already placed ("lines": [{text, box}], e.g. a layout-check scene with
real font metrics); each line is then drawn at the width the layout measured. The gallery's scenes (tests/gallery/scene.lua)
also give each line's colours ("runs"), a text's shadow, the scroll view an item is cut to ("clip"), and ask for a grey
block where the game's own art would be ("blocks").

The check (19 Dec: the Drive welcome's line was drawn as one long line past both sides of the phone, and the
LEFT rows each started at a different x, because this tool drew every text as one centred line and nothing
looked): every drawn line must lie inside the scene's window ("win", else the crop), inside its own label's
box, and a LEFT (RIGHT) line must start (end) at its box's edge. Each failure is printed as "PROBLEM ..." and
the exit code is 1.

  python tools/living-shots.py <scene dir> <out dir>
  python tools/living-shots.py --selftest          the check on made-up scenes (seconds)
"""
import json
import math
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


def _grad_layer(size, it, base=None):
    """a gradient the size of the item: a ramp drawn one line long and stretched (every row or column is the same)"""
    gr = it["grad"]
    g0 = list(gr[0]) + [1.0] * (4 - len(gr[0]))
    g1 = list(gr[1]) + [1.0] * (4 - len(gr[1]))
    w, h = size
    across = it.get("gradDir") == "HORIZONTAL"
    n = w if across else h
    line = Image.new("RGBA", (n, 1) if across else (1, n))
    px = line.load()
    for i in range(n):
        k = i / max(1, n - 1)
        px[(i, 0) if across else (0, i)] = _grad_rgba(g0, g1, k if across else 1 - k, base)
    return line.resize(size, Image.NEAREST)


def _window(src, co, tile=None):
    """the part of the art a texture shows: its window, turned round when the window runs backwards; past the art's edge it is clear,
    or the art again where the texture repeats (tile = [across, down])"""
    if len(co) == 8:
        xs, ys = co[0::2], co[1::2]
        co = [min(xs), max(xs), min(ys), max(ys)]
    l, r, t, b = co[:4]
    flip_x, flip_y = l > r, t > b
    l, r, t, b = min(l, r), max(l, r), min(t, b), max(t, b)
    sw, sh = src.size
    if tile and (r > 1.001 or b > 1.001 or l < -0.001 or t < -0.001):
        # laid side by side as often as the window needs (at most 8 times each way)
        if tile[0]:
            l, r = l - math.floor(l), r - math.floor(l)
        if tile[1]:
            t, b = t - math.floor(t), b - math.floor(t)
        nx, ny = min(8, max(1, math.ceil(r - 0.001))) if tile[0] else 1, min(8, max(1, math.ceil(b - 0.001))) if tile[1] else 1
        tiled = Image.new("RGBA", (sw * nx, sh * ny))
        for i in range(nx):
            for j in range(ny):
                tiled.paste(src, (i * sw, j * sh))
        src = tiled
    x0, y0 = int(l * sw), int(t * sh)
    src = src.crop((x0, y0, max(int(r * sw), x0 + 1), max(int(b * sh), y0 + 1)))
    if flip_x:
        src = src.transpose(Image.FLIP_LEFT_RIGHT)
    if flip_y:
        src = src.transpose(Image.FLIP_TOP_BOTTOM)
    return src


def _blend(canvas, layer, x, y, alpha, mode, clip):
    """lays a layer (RGBA) on the canvas at x, y, cut to clip (x0, y0, x1, y1); only the part it covers is touched"""
    x0, y0 = max(0, x, clip[0]), max(0, y, clip[1])
    x1, y1 = min(canvas.size[0], x + layer.size[0], clip[2]), min(canvas.size[1], y + layer.size[1], clip[3])
    if x1 <= x0 or y1 <= y0:
        return
    if (x0 - x, y0 - y, x1 - x, y1 - y) != (0, 0) + layer.size:
        layer = layer.crop((x0 - x, y0 - y, x1 - x, y1 - y))
    la = layer.getchannel("A")
    if alpha < 1:
        la = la.point(lambda v: int(v * alpha))
    base = canvas.crop((x0, y0, x1, y1)).convert("RGB")
    rgb = layer.convert("RGB")
    if mode == "MOD":
        rgb = ImageChops.multiply(base, rgb)  # multiply: the canvas times the art, as far as the art's alpha reaches
    elif mode == "ADD":
        rgb = ImageChops.add(base, Image.composite(rgb, Image.new("RGB", rgb.size, (0, 0, 0)), la))
        la = None
    canvas.paste(rgb if la is None else Image.composite(rgb, base, la), (x0, y0))


def _tex_layer(it, bw, bh, blocks):
    vx = it.get("vertex") or [1, 1, 1, 1]
    if it["path"] == "color" and it.get("color"):
        c = it["color"]
        if it.get("grad"):
            return _grad_layer((bw, bh), it, c)
        return Image.new("RGBA", (bw, bh), (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), 255))
    src = art(it["path"])
    if src is None:
        # art of the game itself (an icon, a portrait): not on this PC, its place is shown
        if not blocks or "addons" in it["path"].lower():
            return None
        layer = Image.new("RGBA", (bw, bh), (128, 132, 146, 110))
        ImageDraw.Draw(layer).rectangle((0, 0, bw - 1, bh - 1), outline=(170, 174, 190, 200))
        return layer
    if it.get("coord") and len(it["coord"]) >= 4:
        src = _window(src, it["coord"], it.get("tile"))
    layer = src.resize((bw, bh))
    if it.get("grey"):
        layer = Image.merge("RGBA", [layer.convert("L")] * 3 + [layer.getchannel("A")])
    if any(v < 1 for v in vx[:3]):
        layer = ImageChops.multiply(layer, Image.new("RGBA", layer.size, tuple(int(v * 255) for v in vx[:3]) + (255,)))
    if it.get("grad"):
        layer = ImageChops.multiply(layer, _grad_layer(layer.size, it))
    if it.get("rot"):
        layer = layer.rotate(-it["rot"] * 57.29578, expand=False)
    return layer


def _line_layer(it, line, size, fill):
    """one line of words as a picture of its own: (layer, natural width in pixels); runs: its colours and inline pictures"""
    runs = line.get("runs") or [{"t": line["text"]}]
    parts, x = [], 0.0
    for r in runs:
        if r.get("pic"):
            m = re.match(r"\|T([^:|]*):?(-?[\d.]*):?(-?[\d.]*)", r["pic"])
            h = float(m.group(2) or 0) if m and m.group(2) not in ("", "-") else 0
            w = float(m.group(3) or 0) if m and m.group(3) not in ("", "-") else 0
            h = (h or it.get("size") or 12) * (it.get("scale") or 1) * SCALE
            w = w * (it.get("scale") or 1) * SCALE if w else h
            parts.append((x, w, h, m.group(1) if m else "", None))
        else:
            t = plain(r["t"])
            fnt = font(it.get("font"), size * SCALE, t)
            w, c = fnt.getlength(t), r.get("c")
            parts.append((x, w, fnt, t, (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), 255) if c else fill))
        x += w
    tall = int(size * SCALE * 2) + 8
    layer = Image.new("RGBA", (int(x) + 4, tall), (fill[0], fill[1], fill[2], 0))
    d = ImageDraw.Draw(layer)
    for at, w, f, t, c in parts:
        if c is None:
            pic = _tex_layer({"path": t}, max(1, int(w)), max(1, int(f)), True)
            if pic:
                layer.alpha_composite(pic, (int(at), max(0, int(tall / 2 - f / 2))))
        else:
            d.text((at, tall / 2), t, font=f, fill=c, anchor="lm")
    return layer, x


def render(scene, name="scene", back=(24, 26, 32)):
    cl, cb, cr, ct = scene["crop"]
    edge = scene.get("win") or [cl, cb, cr, ct]
    canvas = Image.new("RGB", (max(1, int((cr - cl) * SCALE)), max(1, int((ct - cb) * SCALE))), back)
    problems = []

    def px(box):
        l, b, r, t = box
        return int((l - cl) * SCALE), int((ct - t) * SCALE), int((r - cl) * SCALE), int((ct - b) * SCALE)

    for it in sorted(scene["items"], key=lambda i: i["z"]):
        x0, y0, x1, y1 = px(it.get("rect") or it["box"])
        bw, bh = x1 - x0, y1 - y0
        clip = px(it["clip"]) if it.get("clip") else (0, 0) + canvas.size
        a = max(0.0, min(1.0, it["a"]))
        if it["k"] == "tex":
            if bw <= 0 or bh <= 0 or x1 <= 0 or y1 <= 0 or x0 >= canvas.size[0] or y0 >= canvas.size[1]:
                continue
            layer = _tex_layer(it, bw, bh, scene.get("blocks"))
            if layer is not None:
                _blend(canvas, layer, x0, y0, a, it.get("blend"), clip)
            continue
        c = it.get("color") or [1, 1, 1, 1]
        fill = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), 255)
        lines, size = text_lines(it)
        for i, (s, box, measured) in enumerate(lines):
            if not s.strip():
                continue
            lx0, ly0, lx1, ly1 = px(box)
            line = it["lines"][i] if measured else {"text": s}
            layer, natural = _line_layer(it, line, size, fill)
            drawn = (box[0], box[1], box[0] + natural / SCALE, box[3])
            if measured and lx1 - lx0 > 2 and abs(natural - (lx1 - lx0)) > 0.03 * (lx1 - lx0):
                # the scene measured this line in the game's font (maybe not on this PC): drawn at that width
                layer = layer.resize((max(1, int(layer.size[0] * (lx1 - lx0) / max(1.0, natural))), layer.size[1]))
                drawn = box
            y = int((ly0 + ly1) / 2 - layer.size[1] / 2)
            if it.get("shadow"):
                sc = it.get("shadowColor") or [0, 0, 0, 1]
                dark = Image.new("RGBA", layer.size, (int(sc[0] * 255), int(sc[1] * 255), int(sc[2] * 255), 0))
                dark.putalpha(layer.getchannel("A"))
                _blend(canvas, dark, lx0 + round(it["shadow"][0] * SCALE), y - round(it["shadow"][1] * SCALE), a * (sc[3] if len(sc) > 3 else 1), None, clip)
            _blend(canvas, layer, lx0, y, a, None, clip)
            check_line(name, it, s, drawn, edge, problems)
    return canvas, problems


def _light(rgb):
    """how bright a colour is to the eye (0 to 1), as the web's contrast rule counts it"""
    out = 0.0
    for v, part in zip(rgb, (0.2126, 0.7152, 0.0722)):
        v /= 255.0
        out += part * (v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4)
    return out


CONTRAST = 2.0  # below this words are a stain, not words (the web asks 3 of large letters, 4.5 of small ones)
HIDDEN = 0.08  # the share of the letters that may lie under something else


def unreadable(scene):
    """the words a screen must show ("must", tests/gallery/stage.lua) that nobody can read in the picture: [(words, why)]
    Each is drawn three times over its own small place: as it is, without it, and with it on top of everything. Where it changes nothing
    though it would on top, something is drawn over it; where it changes little, it has nearly the colour of what is behind it."""
    out = []
    for it in scene["items"]:
        if not it.get("must"):
            continue
        l, b, r, t = it["box"]
        if it.get("clip"):
            l, b, r, t = max(l, it["clip"][0]), max(b, it["clip"][1]), min(r, it["clip"][2]), min(t, it["clip"][3])
        if r - l < 1 or t - b < 1:
            continue
        near = [o for o in scene["items"] if o["box"][0] < r and o["box"][2] > l and o["box"][1] < t and o["box"][3] > b]
        without = [o for o in near if o is not it]
        words = dict(it, shadow=None)

        def shot(items):
            raw = render(dict(scene, crop=[l, b, r, t], items=items))[0].tobytes()
            return [tuple(raw[i:i + 3]) for i in range(0, len(raw), 3)]

        last = max(o["z"] for o in near)
        behind, seen = shot(without), shot([words if o is it else o for o in near])
        top = shot(without + [dict(words, z=list(last) + [1], a=1)])
        ink = [i for i in range(len(behind)) if max(abs(x - y) for x, y in zip(top[i], behind[i])) >= 24]
        if ink:
            # (measured on the letters' full strokes, not on their soft edges)
            full = max(max(abs(x - y) for x, y in zip(top[i], behind[i])) for i in ink)
            ink = [i for i in ink if max(abs(x - y) for x, y in zip(top[i], behind[i])) >= 0.7 * full]
            lost = sum(1 for i in ink if seen[i] == behind[i])
            if lost > HIDDEN * len(ink):
                out.append((it["must"], "something is drawn over %d%% of these words" % round(100.0 * lost / len(ink))))
                continue
        ratios = sorted((max(p, q) + 0.05) / (min(p, q) + 0.05) for p, q in ((_light(seen[i]), _light(behind[i])) for i in ink))
        ratio = ratios[len(ratios) // 2] if ratios else 1.0
        if ratio < CONTRAST:
            out.append((it["must"], "these words hardly differ from what is behind them (contrast %.1f, at least %.0f)" % (ratio, CONTRAST)))
    return out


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
