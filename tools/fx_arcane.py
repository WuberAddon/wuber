#!/usr/bin/env python3
"""The arcane effect pack: nine Blender-rendered effects for Wuber, encoded as 32-bit TGA sheets
in Wuber/Media/fx (art only: nothing in the addon loads them yet). Round 2 renders every final frame at
384 px or more (552 px for the summon circle), uses a tighter glow and a light unsharp pass on the light
effects, and adds the rune stamp.

    python tools/make_fx.py --arcane                  # render what is missing, encode every sheet
    python tools/make_fx.py --arcane=summon,rift      # only those items
    python tools/make_fx.py --arcane --rerender       # render the Blender frames again first
    python tools/fx_arcane.py --look DIR KIND [gain]  # a quick-look PNG of test frames in DIR

The older sheets are never touched by these flags. Frames are rendered by tools/fx/*_arcane_blend.py
through tools/fx/run_blender.py (Cycles on the GPU, below-normal priority, hidden). The render
cache lives in WUBER_FX_WORK (default: <temp>/fxr_arcane), never in the project.

Sheets (cell sizes include the 2 px transparent gutter; frames row-major):
    summon.tga        1024x512  10x5 cells of 96: frames 0-23 build-up, 24-39 the 16-frame idle loop, ADD
    rift.tga           512x256  8x4 cells of 64, 32 frames (open, hold, seal), ADD
    soulshard.tga      512x256  8x4 cells of 64, 32-frame seamless turn, BLEND
    tether.tga         512x512  16 rows of 32: 4 looks (arcane, calm, storm, pulse) x 4 frames, row = look * 4 + frame;
                                each row: start cap 64x32 | middle strip 384x32 | end cap 64x32, ADD
    wisps.tga          512x128  8x2 cells of 64, 16-frame seamless loop, ADD
    hourglass.tga      512x256  8x4 cells of 64, 24 frames (sand runs, then the flip), BLEND
    titles.tga         512x512  8x8 cells of 64, 6 emblems x 10 frames (row-major, like badges.tga), BLEND
    constellation.tga  512x128  8x2 cells of 64, 16-frame seamless loop, ADD
    stamp.tga          512x256  8x4 cells of 64, 24 frames (drop, impact and shock rings, hold, break-up), ADD
"""
import math
import os
import sys
import tempfile
import time

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "fx"))
import make_fx as M  # noqa: E402
import run_blender  # noqa: E402

OUT = M.OUT
WORK = os.environ.get("WUBER_FX_WORK") or os.path.join(tempfile.gettempdir(), "fxr_arcane")
GUTTER = M.GUTTER
NIGHT = np.array(M.NIGHT)
TITLE_ORDER = ["learner", "cabbie", "blackcab", "chauffeur", "knowledge", "founder"]


def load_light(path, gain):
    return np.asarray(np.load(path), dtype=np.float64) * gain


BLOOM = ((0.012, 0.55), (0.04, 0.35), (0.1, 0.22))   # round-1 glow
TIGHT = ((0.008, 0.40), (0.028, 0.20), (0.07, 0.07))  # round 2: a tighter glow, so ADD art does not wash out on light ground


def light_frame(E, content, bloom=True, fade=True, wrap_x=False, weights=BLOOM, sharpen=0.0):
    """Linear light (any size, square or not) -> game-ready straight RGBA of content size (h, w).
    sharpen > 0: a light unsharp pass on the downscaled premultiplied frame (round-2 sheets)."""
    h, w = E.shape[:2]
    if bloom:
        px = max(h, w) if h == w else 2 * min(h, w)  # strips: glow sized to the row, not its length
        if wrap_x:
            out = E.copy()
            for s, wt in weights:
                sig = max(0.6, s * px)
                out += wt * np.dstack([M.ndimage.gaussian_filter(E[..., c], sig, mode=("constant", "wrap")) for c in range(3)])
            E = out
        else:
            E = M.bloom(E, px, weights)
    if fade:
        E = M.edge_fade(E) if h == w else E
    elif h != w:
        # long strips: fade to nothing towards the top and bottom edges, so the glow has no box
        yy = np.abs((np.arange(h) + 0.5) / h * 2 - 1)
        E = E * (1 - M.smoothstep(0.62, 0.97, yy))[:, None, None]
    rgba = M.emission_to_rgba(E)
    P = rgba.copy()
    P[..., :3] *= P[..., 3:4]
    ch, cw = content if isinstance(content, tuple) else (content, content)
    out = []
    for c in range(4):
        im = Image.fromarray(P[..., c].astype(np.float32), "F")
        out.append(np.asarray(im.resize((cw, ch), Image.LANCZOS)))
    P = np.clip(np.dstack(out), 0, None)
    if sharpen:
        P = unsharp(P, sharpen, wrap_x)
    return M.straight_from_premult(P)


def unsharp(P, amount, wrap_x=False):
    """A light unsharp mask on premultiplied RGBA (radius about 0.8 px); alpha never below 0."""
    mode = ("nearest", "wrap") if wrap_x else "nearest"
    out = P.copy()
    for c in range(4):
        b = M.ndimage.gaussian_filter(P[..., c], 0.8, mode=mode)
        out[..., c] = P[..., c] + amount * (P[..., c] - b)
    out = np.clip(out, 0, None)
    out[..., 3] = np.clip(out[..., 3], 0, 1)
    out[..., :3] = np.minimum(out[..., :3], out[..., 3:4])
    return out


def object_frame(path, content, glow, halo=0.5, glints=2):
    return M.object_frame(path, content, np.asarray(glow), halo=halo, glints=glints)


def title_finish(fr, f, n):
    """Round-2 title polish on a straight RGBA frame: a gentle diagonal glint sweep across the metal
    (frames 1-6 of the loop) and a tiny four-point sparkle that pulses on the brightest upper-right
    highlight (frames 5-9). Both are zero at the loop's ends, so the 10-frame loop stays seamless."""
    c = fr.shape[0]
    rgb, a = fr[..., :3].copy(), fr[..., 3].copy()
    yy, xx = np.mgrid[0:c, 0:c]
    x = (xx + 0.5) / c * 2 - 1
    y = 1 - (yy + 0.5) / c * 2
    u = (f - 1) / 5.0
    if 0 <= u <= 1:
        pos = -1.5 + 3.0 * u
        band = np.exp(-((0.75 * x + 0.66 * y) - pos) ** 2 / (2 * 0.10 ** 2))
        k = 0.55 * band * M.smoothstep(0.55, 0.95, a) * np.sin(math.pi * u) ** 0.5
        rgb = rgb + (1 - rgb) * k[..., None]
    pulse = math.sin(math.pi * (f - 5) / 4.0) ** 2 if 5 <= f <= 9 else 0.0
    if pulse > 0.01:
        lum = (rgb[..., 0] * 0.3 + rgb[..., 1] * 0.55 + rgb[..., 2] * 0.15) * (a > 0.8) * (x > 0.05) * (y > 0.05)
        py, px_ = np.unravel_index(np.argmax(lum), lum.shape)
        E = np.zeros((c, c, 3))
        M.splat(E, c, (px_ + 0.5) / c * 2 - 1, 1 - (py + 0.5) / c * 2, 0.11, np.array([1.0, 0.98, 0.92]), 1.0 * pulse,
                shape="star", ang=0.0)
        ea = np.clip(E.max(axis=2), 0, 1)
        P = rgb * a[..., None]
        P = P + np.clip(E, 0, 1) * (1 - P)
        a = np.maximum(a, ea)
        rgb = np.where(a[..., None] > 1e-4, P / np.maximum(a[..., None], 1e-4), rgb)
    return M.straight_from_premult(np.dstack([np.clip(rgb, 0, 1) * a[..., None], a]))


def pack_grid(frames, cols, rows, cw, ch=None):
    """frames: straight RGBA of (ch-4, cw-4); a sheet of cols x rows cells with transparent gutters."""
    ch = ch or cw
    sheet = np.zeros((rows * ch, cols * cw, 4))
    for i, fr in enumerate(frames):
        cx, cy = (i % cols) * cw, (i // cols) * ch
        block = np.zeros((ch, cw, 4))
        block[GUTTER:GUTTER + fr.shape[0], GUTTER:GUTTER + fr.shape[1]] = fr
        block[..., :3] = M.dilate_rgb(block[..., :3], block[..., 3], steps=GUTTER + 2)
        sheet[cy:cy + ch, cx:cx + cw] = block
    return sheet


def pow2_size(cols, rows, cw, ch):
    def up(v):
        p = 1
        while p < v:
            p *= 2
        return p
    return up(cols * cw), up(rows * ch)


def place(sheet_small, W, H):
    out = np.zeros((H, W, 4))
    h, w = sheet_small.shape[:2]
    out[:h, :w] = sheet_small
    return out


def over_night(rgba, mode):
    return M.over_night(rgba, mode)


def look(d, kind, gain=1.0):
    """Quick look: every frame in d (npy light or png object) on the night colour, 2x, one strip."""
    names = sorted(n for n in os.listdir(d) if n.endswith(".npy") or (n.endswith(".png") and n.startswith("f")))
    tiles = []
    for n in names:
        p = os.path.join(d, n)
        if n.endswith(".npy"):
            E = load_light(p, gain)
            fr = light_frame(E, (E.shape[0], E.shape[1]))
            rgb = over_night(fr, "ADD")
        else:
            fr = object_frame(p, Image.open(p).size[0], M.BRIGHT)
            rgb = over_night(fr, "BLEND")
        tiles.append(Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)))
    W_ = sum(t.size[0] for t in tiles) + 10 * (len(tiles) + 1)
    H_ = max(t.size[1] for t in tiles) + 20
    img = Image.new("RGB", (W_, H_), tuple(int(c * 255) for c in NIGHT))
    x = 10
    for t, n in zip(tiles, names):
        img.paste(t, (x, 16))
        ImageDraw.Draw(img).text((x, 2), n, fill=(220, 220, 235))
        x += t.size[0] + 10
    path = os.path.join(d, "look_%s.png" % kind)
    img.save(path)
    return path


# ---------------------------------------------------------------------------
# The eight items: render (if missing), encode, check
# ---------------------------------------------------------------------------

# name: (script, args for the final render, frames, a file that proves the render is complete)
RENDERS = {
    "summon": ("summon_arcane_blend.py", (40, 552, 384), "f39.npy"),
    "rift": ("rift_arcane_blend.py", (32, 384, 256), "f31.npy"),
    "soulshard": ("soulshard_arcane_blend.py", (32, 384, 512), "f31.png"),
    "tether": ("tether_arcane_blend.py", (4, 6, 192), "e303.npy"),
    "wisps": ("wisps_arcane_blend.py", (16, 384, 256), "f15.npy"),
    "hourglass": ("hourglass_arcane_blend.py", (24, 384, 512), "f23.png"),
    "titles": ("titles_arcane_blend.py", (10, 384, 384), os.path.join("founder", "f09.png")),
    "constellation": ("constellation_arcane_blend.py", (16, 384, 256), "f15.npy"),
    "stamp": ("stamp_arcane_blend.py", (24, 384, 256), "f23.npy"),
}
ITEMS = list(RENDERS)
TETHER_LOOKS, TETHER_FRAMES = 4, 4
TETHER_NAMES = ["arcane", "calm", "storm", "pulse"]
TITLE_GLOW = {"learner": (0.2, 0.8, 0.4), "cabbie": (0.3, 0.55, 1.0), "blackcab": (0.6, 0.25, 1.0),
              "chauffeur": (1.0, 0.2, 0.3), "knowledge": (1.0, 0.85, 0.5), "founder": (1.0, 0.75, 0.3)}


def ensure_render(name, rerender=False):
    script, args, proof = RENDERS[name]
    d = os.path.join(WORK, name)
    if rerender or not os.path.exists(os.path.join(d, proof)):
        t = time.time()
        code = run_blender.run(script, d, *args)
        if code != 0:
            raise SystemExit("%s: Blender failed (exit %s), see %s" % (name, code, os.path.join(d, "blender.log")))
        print("  %s rendered in %.1f min" % (name, (time.time() - t) / 60), flush=True)
    return d


def npy(d, n):
    return os.path.join(d, n)


def light_frames(d, n, content, gain=1.0, prefix="f", r2=False):
    """r2: the round-2 finish (tighter glow and a light unsharp pass)."""
    kw = dict(weights=TIGHT, sharpen=0.35) if r2 else {}
    return [light_frame(load_light(npy(d, "%s%02d.npy" % (prefix, i)), gain), content, **kw) for i in range(n)]


def encode(name, d):
    """Returns (sheet RGBA float, mode, layout) for one item."""
    if name == "summon":
        fr = light_frames(d, 40, 92, r2=True)
        return place(pack_grid(fr, 10, 5, 96), 1024, 512), "ADD", dict(cols=10, cell=96, frames=40)
    if name == "rift":
        return pack_grid(light_frames(d, 32, 60, 1.0, r2=True), 8, 4, 64), "ADD", dict(cols=8, cell=64, frames=32)
    if name == "wisps":
        return pack_grid(light_frames(d, 16, 60, 1.0, r2=True), 8, 2, 64), "ADD", dict(cols=8, cell=64, frames=16)
    if name == "constellation":
        return pack_grid(light_frames(d, 16, 60, 1.0, r2=True), 8, 2, 64), "ADD", dict(cols=8, cell=64, frames=16)
    if name == "stamp":
        return pack_grid(light_frames(d, 24, 60, 1.0, r2=True), 8, 4, 64), "ADD", dict(cols=8, cell=64, frames=24)
    if name == "soulshard":
        fr = [object_frame(os.path.join(d, "f%02d.png" % i), 60, M.BRIGHT, 0.6, 2) for i in range(32)]
        return pack_grid(fr, 8, 4, 64), "BLEND", dict(cols=8, cell=64, frames=32)
    if name == "hourglass":
        fr = [object_frame(os.path.join(d, "f%02d.png" % i), 60, np.array([0.2, 0.88, 0.8]) * 0.6 + M.GOLD * 0.4, 0.45, 2)
              for i in range(24)]
        return pack_grid(fr, 8, 4, 64), "BLEND", dict(cols=8, cell=64, frames=24)
    if name == "titles":
        fr = []
        for t in TITLE_ORDER:
            fr += [title_finish(object_frame(os.path.join(d, t, "f%02d.png" % i), 60, TITLE_GLOW[t], 0.35, 1), i, 10)
                   for i in range(10)]
        return pack_grid(fr, 8, 8, 64), "BLEND", dict(cols=8, cell=64, frames=60)
    if name == "tether":
        # round 2: four looks (arcane, calm, storm, pulse) x 4 frames; row = look * 4 + frame
        sheet = np.zeros((512, 512, 4))
        for v in range(TETHER_LOOKS):
            for f in range(TETHER_FRAMES):
                row = v * TETHER_FRAMES + f
                parts = [("s", 0, 64, False), ("m", 64, 384, True), ("e", 448, 64, False)]
                for p, x0, w, wrap in parts:
                    E = load_light(npy(d, "%s%d%02d.npy" % (p, v, f)), 1.0)
                    fr = light_frame(E, (28, w - 4), bloom=True, fade=False, wrap_x=wrap, weights=TIGHT, sharpen=0.25)
                    sheet[row * 32:(row + 1) * 32, x0:x0 + w] = pack_grid([fr], 1, 1, w, 32)
        return sheet, "ADD", dict(rows=16, row=32, parts=(64, 384, 64), frames=16)
    raise KeyError(name)


def frames_of(name, sheet, lay):
    """The game-ready frames of a sheet, for previews."""
    out = []
    if name == "tether":
        for f in range(lay["rows"]):
            out.append(sheet[f * 32:(f + 1) * 32])
        return out
    c, cols = lay["cell"], lay["cols"]
    for i in range(lay["frames"]):
        out.append(sheet[(i // cols) * c:(i // cols + 1) * c, (i % cols) * c:(i % cols + 1) * c])
    return out


def to_rgb(fr, mode, scale):
    rgb = over_night(fr, mode)
    im = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8))
    return im.resize((im.size[0] * scale, im.size[1] * scale), Image.LANCZOS)


def tether_strip(fr):
    """start cap + two middle strips + end cap, joined as the game would draw them (gutters cut off)."""
    g = GUTTER
    s, m, e = fr[g:32 - g, g:64 - g], fr[g:32 - g, 64 + g:448 - g], fr[g:32 - g, 448 + g:512 - g]
    return np.concatenate([s, m, m, e], axis=1)


def gif(name, frames, mode, scale, loops=1, hold=0):
    ims = [to_rgb(f, mode, scale) for f in frames] * loops
    ims += [ims[-1]] * hold
    p = os.path.join(HERE, "fx_arcane_%s.gif" % name)
    ims[0].save(p, save_all=True, append_images=ims[1:], duration=50, loop=0, optimize=True)
    return p


def tether_looks(fr):
    """The four tether looks stacked (cap | strip | strip | cap), one GIF frame per sheet frame."""
    out = []
    for f in range(TETHER_FRAMES):
        rows = [tether_strip(fr[v * TETHER_FRAMES + f]) for v in range(TETHER_LOOKS)]
        pad = np.zeros((4,) + rows[0].shape[1:])
        out.append(np.concatenate(sum(([r, pad] for r in rows), [])[:-1], axis=0))
    return out


def previews(results):
    paths = []
    for name, (sheet, mode, lay) in results.items():
        fr = frames_of(name, sheet, lay)
        if name == "tether":
            paths.append(gif(name, tether_looks(fr) * 3, mode, 1, 1))
        elif name == "summon":
            paths.append(gif(name, fr[:24] + fr[24:] * 2, mode, 2, 1, 0))
        elif name == "titles":
            rows = []
            for i in range(10):
                rows.append(np.concatenate([fr[t * 10 + i] for t in range(6)], axis=1))
            paths.append(gif(name, rows * 2, mode, 2, 1))
        else:
            reps = 2 if lay["frames"] < 30 else 1
            paths.append(gif(name, fr * reps, mode, 3, 1, 6 if name in ("rift", "stamp") else 0))
    paths.append(contact_r2(results))
    return paths


BEFORE_REF = "45afdcd"   # the round-1 commit whose sheets are the "before" rows
BGS = {"night": NIGHT, "grey": np.array([0.72, 0.72, 0.74]), "green": np.array([0.16, 0.42, 0.18])}


def before_sheet(name):
    """The round-1 sheet from git (None for pieces new in round 2)."""
    import subprocess
    try:
        data = subprocess.run(["git", "-C", HERE, "show", "%s:Wuber/Media/fx/%s.tga" % (BEFORE_REF, name)],
                              capture_output=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return None
    tmp = os.path.join(WORK, "before_%s.tga" % name)
    with open(tmp, "wb") as fh:
        fh.write(data)
    return M.read_tga_rgba(tmp)


def on(fr, mode, bg, scale=2):
    rgb = M.over_night(fr, mode, np.zeros(fr.shape[:2] + (3,)) + BGS[bg])
    im = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8))
    return im.resize((im.size[0] * scale, im.size[1] * scale), Image.LANCZOS)


def pick(name, fr, lay):
    if name == "titles":
        return [fr[t * 10 + 2] for t in range(6)] + [fr[45], fr[57]]
    n = lay["frames"]
    return [fr[int(round(k * (n - 1) / 7))] for k in range(8)]


def contact_r2(results):
    """tools/fx_arcane_contact_r2.png: per piece a BEFORE row (round 1) and an AFTER row (round 2) on the
    night colour, then the same after frames 1:1 on night, light grey and green (ADD must not wash out)."""
    blocks = []
    for name, (sheet, mode, lay) in results.items():
        fr = frames_of(name, sheet, lay)
        old = before_sheet(name)
        rows = []
        if name == "tether":
            if old is not None:
                ofr = [old[f * 32:(f + 1) * 32] for f in range(8)]
                rows.append(("before (round 1, one look)", [on(tether_strip(ofr[0])[:, :460], mode, "night")]))
            rows.append(("after: arcane, calm, storm, pulse", [on(tether_strip(fr[v * TETHER_FRAMES])[:, :460], mode, "night")
                                                              for v in range(TETHER_LOOKS)]))
            rows.append(("after 1:1 on night / grey / green", [on(tether_strip(fr[v * TETHER_FRAMES])[:, :300], mode, bg, 1)
                                                               for v in (0, 2) for bg in ("night", "grey", "green")]))
        else:
            if old is not None:
                olay = dict(lay)
                rows.append(("before (round 1)", [on(f, mode, "night") for f in pick(name, frames_of(name, old, olay), olay)]))
            else:
                rows.append(("new in round 2", []))
            sel = pick(name, fr, lay)
            rows.append(("after (round 2)", [on(f, mode, "night") for f in sel]))
            rows.append(("after 1:1 on night / grey / green", [on(f, mode, bg, 1) for f in sel[2:6] for bg in ("night", "grey", "green")]))
        blocks.append(("%s.tga (%s, %d frames)" % (name, mode, lay["frames"]), rows))
    W_ = max(sum(i.size[0] + 6 for i in ims) for _, rows in blocks for _, ims in rows) + 190
    H_ = 40 + sum(22 + sum((max([i.size[1] for i in ims] or [12]) + 8) for _, ims in rows) for _, rows in blocks)
    img = Image.new("RGB", (W_, H_), (24, 24, 34))
    d = ImageDraw.Draw(img)
    d.text((10, 10), "Wuber arcane fx pack, round 2 (art only, not wired): before and after per piece; 2x on the night colour, then 1:1 on night, grey and green",
           fill=(240, 236, 255))
    y = 34
    for title, rows in blocks:
        d.text((10, y), title, fill=(235, 215, 140))
        y += 18
        for label, ims in rows:
            d.text((14, y + 4), label, fill=(190, 185, 215))
            x = 185
            for im in ims:
                img.paste(im, (x, y))
                x += im.size[0] + 6
            y += max([i.size[1] for i in ims] or [12]) + 8
        y += 4
    p = os.path.join(HERE, "fx_arcane_contact_r2.png")
    img.save(p, optimize=True)
    return p


def main(flag="--arcane", rerender=False):
    want = ITEMS if "=" not in flag else [x for x in flag.split("=", 1)[1].split(",") if x]
    for w in want:
        if w not in RENDERS:
            raise SystemExit("unknown arcane item %r (have: %s)" % (w, ", ".join(ITEMS)))
    os.makedirs(OUT, exist_ok=True)
    results, total = {}, 0
    for name in want:
        print(name, flush=True)
        d = ensure_render(name, rerender)
        sheet, mode, lay = encode(name, d)
        path = os.path.join(OUT, name + ".tga")
        M.write_tga(M.to_image(sheet), path)
        M.check_tga(path)
        total += os.path.getsize(path)
        print("  %-14s %4dx%-4d %7.1f KB %s" % (name, sheet.shape[1], sheet.shape[0], os.path.getsize(path) / 1024, mode), flush=True)
        results[name] = (M.read_tga_rgba(path), mode, lay)
    print("arcane media: %.2f MB" % (total / 1024 / 1024))
    if set(want) == set(ITEMS):
        for p in previews(results):
            print("preview:", p, "%.2f MB" % (os.path.getsize(p) / 1024 / 1024))
    return results


if __name__ == "__main__":
    if len(sys.argv) >= 4 and sys.argv[1] == "--look":
        print(look(sys.argv[2], sys.argv[3], float(sys.argv[4]) if len(sys.argv) > 4 else 1.0))
    else:
        main(next((a for a in sys.argv if a.startswith("--arcane")), "--arcane"), "--rerender" in sys.argv)
