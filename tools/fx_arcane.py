#!/usr/bin/env python3
"""The arcane effect pack, part 2: three Blender-rendered effects for Wuber, encoded as 32-bit TGA sheets
in Wuber/Media/fx (art only: nothing in the addon loads them yet). Round 2 renders every final frame at
384 px or more (552 px for the summon circle), uses a tighter glow and a light unsharp pass on the light
effects. Part 1 (rift, wisps, title emblems, tether, hourglass, portal key) is make_fx.py --arcane.

    python tools/make_fx.py --arcane2                 # render what is missing, encode every sheet
    python tools/make_fx.py --arcane2=summon          # only those items
    python tools/make_fx.py --arcane2 --rerender      # render the Blender frames again first
    python tools/fx_arcane.py --look DIR KIND [gain]  # a quick-look PNG of test frames in DIR

The older sheets are never touched by these flags. Frames are rendered by tools/fx/*_arcane_blend.py
through tools/fx/run_blender.py (Cycles on the GPU, below-normal priority, hidden). The render
cache lives in WUBER_FX_WORK (default: <temp>/fxr_arcane), never in the project.

Sheets (cell sizes include the 2 px transparent gutter; frames row-major):
    summon.tga        1024x512  10x5 cells of 96: frames 0-23 build-up, 24-39 the 16-frame idle loop, ADD
    soulshard.tga      512x256  8x4 cells of 64, 32-frame seamless turn, BLEND
    (constellation.tga was removed in 2.6.0; its pack step below stays as history)
"""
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
# The three items: render (if missing), encode, check
# ---------------------------------------------------------------------------

# name: (script, args for the final render, frames, a file that proves the render is complete)
RENDERS = {
    "summon": ("summon_arcane_blend.py", (40, 552, 384), "f39.npy"),
    "soulshard": ("soulshard_arcane_blend.py", (32, 384, 512), "f31.png"),
    # (2.6.0) the constellation ring left the addon; its render and pack code stay as history
}
ITEMS = list(RENDERS)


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
    if name == "constellation":
        return pack_grid(light_frames(d, 16, 60, 1.0, r2=True), 8, 2, 64), "ADD", dict(cols=8, cell=64, frames=16)
    if name == "soulshard":
        fr = [object_frame(os.path.join(d, "f%02d.png" % i), 60, M.BRIGHT, 0.6, 2) for i in range(32)]
        return pack_grid(fr, 8, 4, 64), "BLEND", dict(cols=8, cell=64, frames=32)
    raise KeyError(name)


def frames_of(name, sheet, lay):
    """The game-ready frames of a sheet, for previews."""
    out = []
    c, cols = lay["cell"], lay["cols"]
    for i in range(lay["frames"]):
        out.append(sheet[(i // cols) * c:(i // cols + 1) * c, (i % cols) * c:(i % cols + 1) * c])
    return out


def to_rgb(fr, mode, scale):
    rgb = over_night(fr, mode)
    im = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8))
    return im.resize((im.size[0] * scale, im.size[1] * scale), Image.LANCZOS)


def gif(name, frames, mode, scale, loops=1, hold=0):
    ims = [to_rgb(f, mode, scale) for f in frames] * loops
    ims += [ims[-1]] * hold
    p = os.path.join(HERE, "fx_arcane_%s.gif" % name)
    ims[0].save(p, save_all=True, append_images=ims[1:], duration=50, loop=0, optimize=True)
    return p


def previews(results):
    paths = []
    for name, (sheet, mode, lay) in results.items():
        fr = frames_of(name, sheet, lay)
        if name == "summon":
            paths.append(gif(name, fr[:24] + fr[24:] * 2, mode, 2, 1, 0))
        else:
            reps = 2 if lay["frames"] < 30 else 1
            paths.append(gif(name, fr * reps, mode, 3, 1, 0))
    return paths


def main(flag="--arcane2", rerender=False):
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
        main(next((a for a in sys.argv if a.startswith("--arcane2")), "--arcane2"), "--rerender" in sys.argv)
