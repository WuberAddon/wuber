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
    if i >= 0:  # (letters it lacks are drawn as its empty boxes, as in the game)
        full = os.path.join(ROOT, "Wuber", p[i + len("AddOns/Wuber/"):])
        if os.path.isfile(full):
            return full
    own = os.path.join(os.environ.get("WUBER_GAME_FONTS") or "", os.path.basename(p))
    if os.environ.get("WUBER_GAME_FONTS") and p and os.path.isfile(own):  # the game's own fonts (tools/fonts/game-fonts.py)
        return own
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


def _byte(v):
    return max(0, min(255, int(v * 255 + 0.5)))


def _grad_rgba(g0, g1, k, base=None):
    """a gradient stop between g0 and g1 (r, g, b, a), times the texture's own colour when base is given"""
    out = []
    for i in range(4):
        v = g0[i] + (g1[i] - g0[i]) * k
        if base is not None and i < 3:
            v = v * base[i]
        out.append(_byte(v))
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


def _way(art_size, box, at, co, rot=0):
    """how a pixel of a layer finds its place in the art, as PIL's six numbers. box: where the whole texture lies (left, top, right,
    bottom, in pixels of the picture); at: the layer's own upper left corner; co: the texture's window, 4 numbers or the 8 of a turned
    one; rot: turned to the left round the middle of its box, as the game does"""
    if co and len(co) >= 8:
        (ux, uy), (lx, ly), (rx, ry) = co[0:2], co[2:4], co[4:6]
    else:
        l, r, t, b = co[:4] if co and len(co) >= 4 else (0, 1, 0, 1)
        ux, uy, lx, ly, rx, ry = l, t, l, b, r, t
    w, h = max(1e-6, box[2] - box[0]), max(1e-6, box[3] - box[1])
    m = [(rx - ux) / w, (lx - ux) / h, (ry - uy) / w, (ly - uy) / h]
    x0, y0 = at[0] - box[0], at[1] - box[1]
    if rot:
        c, s = math.cos(rot), math.sin(rot)
        x0, y0 = (x0 - w / 2) * c - (y0 - h / 2) * s + w / 2, (x0 - w / 2) * s + (y0 - h / 2) * c + h / 2
        m = [m[0] * c + m[1] * s, m[1] * c - m[0] * s, m[2] * c + m[3] * s, m[3] * c - m[2] * s]
        u0 = ux + (rx - ux) / w * x0 + (lx - ux) / h * y0
        v0 = uy + (ry - uy) / w * x0 + (ly - uy) / h * y0
    else:
        u0, v0 = ux + m[0] * x0 + m[1] * y0, uy + m[2] * x0 + m[3] * y0
    sw, sh = art_size
    return m[0] * sw, m[1] * sw, u0 * sw, m[2] * sh, m[3] * sh, v0 * sh


def _sample(src, way, size, tile=None, black=False):
    """the art as the game's card reads it: between the four nearest pixels, never from a smaller copy. Past the art's edge its last pixel
    goes on, or the art again where the texture repeats (tile = [across, down]), or nothing (black, a mask's usual way)"""
    a, b, c, d, e, f = way
    w, h = size
    xs = [a * i + b * j + c for i in (0, w) for j in (0, h)]
    ys = [d * i + e * j + f for i in (0, w) for j in (0, h)]
    sw, sh = src.size
    if black:
        return src.transform(size, Image.AFFINE, way, Image.BILINEAR)
    more = []
    for low, high, n, again in ((min(xs), max(xs), sw, tile and tile[0]), (min(ys), max(ys), sh, tile and tile[1])):
        if again:
            back = math.floor(low / n) * n
            more.append((True, back, min(10, int(math.ceil((high - back) / n - 0.001)))))
        else:
            more.append((False, min(4096, max(0, int(math.ceil(-low - 0.001)))), min(4096, max(0, int(math.ceil(high - n - 0.001))))))
    for across, (again, p, q) in enumerate(more):
        n = src.size[across]
        if again:
            if q > 1 or p:
                out = Image.new(src.mode, (n * (q + 1), src.size[1]) if not across else (src.size[0], n * (q + 1)))
                for i in range(q + 1):
                    out.paste(src, (n * i, 0) if not across else (0, n * i))
                src = out
            shift = -p
        else:
            if p or q:
                w0, h0 = src.size
                if not across:
                    out = Image.new(src.mode, (p + w0 + q, h0))
                    out.paste(src.crop((0, 0, 1, h0)).resize((max(1, p), h0)), (0, 0))
                    out.paste(src.crop((w0 - 1, 0, w0, h0)).resize((max(1, q), h0)), (p + w0 if q else p + w0 - 1, 0))
                    out.paste(src, (p, 0))
                else:
                    out = Image.new(src.mode, (w0, p + h0 + q))
                    out.paste(src.crop((0, 0, w0, 1)).resize((w0, max(1, p))), (0, 0))
                    out.paste(src.crop((0, h0 - 1, w0, h0)).resize((w0, max(1, q))), (0, p + h0 if q else p + h0 - 1))
                    out.paste(src, (0, p))
                src = out
            shift = p
        if not across:
            c += shift
        else:
            f += shift
    return src.transform(size, Image.AFFINE, (a, b, c, d, e, f), Image.BILINEAR)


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
        la = la.point(lambda v: int(v * alpha + 0.5))
    base = canvas.crop((x0, y0, x1, y1)).convert("RGB")
    rgb = layer.convert("RGB")
    if mode == "MOD":
        rgb = ImageChops.multiply(base, rgb)  # multiply: the canvas times the art, as far as the art's alpha reaches
    elif mode == "ADD":
        rgb = ImageChops.add(base, Image.composite(rgb, Image.new("RGB", rgb.size, (0, 0, 0)), la))
        la = None
    canvas.paste(rgb if la is None else Image.composite(rgb, base, la), (x0, y0))


def _tex_layer(it, bw, bh, blocks, box=None):
    """a texture as a picture of its own, bw x bh pixels. box: where the whole texture lies from the layer's upper left corner
    (left, top, right, bottom; it need not be whole pixels); without it, it fills the layer"""
    vx = it.get("vertex") or [1, 1, 1, 1]
    box = box or (0, 0, bw, bh)
    if it["path"] == "color" and it.get("color"):
        c = it["color"]
        if it.get("grad"):
            layer = _grad_layer((bw, bh), it, c)
        else:
            layer = Image.new("RGBA", (bw, bh), (_byte(c[0]), _byte(c[1]), _byte(c[2]), 255))
    else:
        src = art(it["path"])
        if src is None:
            # art of the game itself (an icon, a portrait): not on this PC, its place is shown
            if not blocks or "addons" in it["path"].lower():
                return None
            layer = Image.new("RGBA", (bw, bh), (128, 132, 146, 110))
            ImageDraw.Draw(layer).rectangle((0, 0, bw - 1, bh - 1), outline=(170, 174, 190, 200))
        else:
            layer = _sample(src, _way(src.size, box, (0, 0), it.get("coord"), it.get("rot") or 0), (bw, bh), it.get("tile"))
            if it.get("grey"):
                layer = Image.merge("RGBA", [layer.convert("L")] * 3 + [layer.getchannel("A")])
            if any(v < 1 for v in vx[:3]):
                layer = ImageChops.multiply(layer, Image.new("RGBA", layer.size, tuple(_byte(v) for v in vx[:3]) + (255,)))
            if it.get("grad"):
                layer = ImageChops.multiply(layer, _grad_layer(layer.size, it))
    seen = []
    for m in it.get("masks") or ():
        if [m["path"], m["box"]] in seen:
            continue
        seen.append([m["path"], m["box"]])
        pic = art(m["path"])
        if pic is None or not m.get("at"):
            continue
        way = _way(pic.size, m["at"], (0, 0), m.get("coord"), m.get("rot") or 0)
        cut = _sample(pic.getchannel("A"), way, (bw, bh), None, m.get("wrap") != "CLAMP")
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), cut))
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


HAIR = 1e-3  # the fake game's sums are off by less than this, and which way must not decide where an edge between two pixels goes


def _whole(v):
    """the whole pixel an edge is drawn on"""
    return math.floor(v + 0.5 + HAIR)


def render(scene, name="scene", back=(24, 26, 32)):
    """back: a colour, or what stands behind the window: a function that gives the picture of a part of the screen (tests/gallery/backdrops.py)

    The screen's own pixels: a scene of the gallery says how many of them one unit takes ("px"). Then a pixel of the player's screen is
    SCALE / px pixels here, and every texture lies on whole ones of them, as the game lays it: a line one pixel thick is that thick on all
    four sides. A texture that asked not to be (its item says "free") lies where it is. Words are drawn as fine as the picture is."""
    cl, cb, cr, ct = scene["crop"]
    edge = scene.get("win") or [cl, cb, cr, ct]
    grid = SCALE / scene["px"] if scene.get("px") else 1.0
    k = SCALE / grid
    cell = int(round(grid)) if grid >= 1 and abs(grid - round(grid)) < 1e-6 else 1

    def at(v):
        return _whole(v * k) * grid

    ox, oy = math.floor(cl * k + 1e-3) * grid, math.ceil(ct * k - 1e-3) * grid
    size = max(1, int(math.ceil(cr * k - 1e-3) * grid - ox)), max(1, int(oy - math.floor(cb * k + 1e-3) * grid))
    if callable(back):
        canvas = back(size, (ox / SCALE, oy / SCALE), SCALE, scene.get("screen"))
    else:
        canvas = Image.new("RGB", size, back)
    problems = []

    def px(box):
        l, b, r, t = box
        return int(at(l) - ox), int(oy - at(t)), int(at(r) - ox), int(oy - at(b))

    def loose(box):
        l, b, r, t = box
        return l * SCALE - ox, oy - t * SCALE, r * SCALE - ox, oy - b * SCALE

    for it in sorted(scene["items"], key=lambda i: i["z"]):
        clip = px(it["clip"]) if it.get("clip") else (0, 0) + canvas.size
        a = max(0.0, min(1.0, it["a"]))
        if it["k"] == "tex":
            lies = [v / cell for v in (loose(it["box"]) if it.get("free") else px(it["box"]))]
            # the screen's pixels whose middle lies in it, on the picture and in its scroll view
            x0, y0 = max(clip[0] // cell, 0, math.ceil(lies[0] - 0.5)), max(clip[1] // cell, 0, math.ceil(lies[1] - 0.5))
            x1, y1 = (min(-(-c // cell), -(-n // cell), math.ceil(v - 0.5)) for c, n, v in zip(clip[2:], canvas.size, lies[2:]))
            if x1 <= x0 or y1 <= y0:
                continue
            for m in it.get("masks") or ():
                b = [v / cell for v in loose(m["box"])]
                m["at"] = (b[0] - x0, b[1] - y0, b[2] - x0, b[3] - y0)
            layer = _tex_layer(it, x1 - x0, y1 - y0, scene.get("blocks"), (lies[0] - x0, lies[1] - y0, lies[2] - x0, lies[3] - y0))
            if layer is not None:
                if cell > 1:  # what the screen shows, larger; nothing between two of its pixels is made up
                    layer = layer.resize((layer.size[0] * cell, layer.size[1] * cell), Image.NEAREST)
                _blend(canvas, layer, x0 * cell, y0 * cell, a, it.get("blend"), clip)
            continue
        c = it.get("color") or [1, 1, 1, 1]
        fill = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), 255)
        lines, size = text_lines(it)
        for i, (s, box, measured) in enumerate(lines):
            if not s.strip():
                continue
            lx0, ly0, lx1, ly1 = (int(math.floor(v + 0.5)) for v in loose(box))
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


def unreadable(scene, back=(24, 26, 32)):
    """the words a screen must show ("must", tests/gallery/stage.lua) that nobody can read in the picture: [(words, why)]
    Each is drawn three times over its own small place: as it is, without it, and with it on top of everything. Where it changes nothing
    though it would on top, something is drawn over it; where it changes little, it has nearly the colour of what is behind it.
    back: as render's, what stands behind the window (glass lets it through)"""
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
            raw = render(dict(scene, crop=[l, b, r, t], items=items), back=back)[0].tobytes()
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
