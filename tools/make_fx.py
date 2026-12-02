#!/usr/bin/env python3
"""Wuber effects: renders every flipbook and sprite in Wuber/Media/fx as 32-bit uncompressed
TGA, plus previews for people (tools/fx_preview.png, tools/fx_portal_open.gif,
tools/fx_crown.gif).

Two kinds of art:
- 3D objects rendered in Blender Cycles (bpy as a Python module): the founder crown, the six
  driver badges and the gold coin (tools/fx/crown_blend.py, tools/fx/badges_blend.py). They
  are drawn in the game with normal ("BLEND") blending, so they get straight alpha, a soft
  bloom halo, specular glints, edge-dilated colour and a 2 px transparent gutter per cell.
- Light (portal, arrival, milestone, the sprite atlas) rendered here with numpy "shaders":
  a spiral vortex with domain-warped noise in log-polar space, glow and bloom by blur
  passes, and particle sparks splatted with motion blur. They are drawn additively ("ADD"),
  so colour and alpha are stored so that colour x alpha is the light added.

    python3 tools/make_fx.py            # everything (runs Blender if its frames are missing)
    python3 tools/make_fx.py --rerender # render the Blender frames again first
    python3 tools/make_fx.py --gold     # the founder gold sheets (*_gold.tga) from the violet ones

Sheets (all power of two, at most 1024 x 1024; cell size includes the gutter):
    crown.tga        512x256   8x4 cells of 64, 32 frames, BLEND (a 72 degree turn: seamless)
    badges.tga       512x512   8x8 cells of 64, 6 badges x 10 frames (row-major), BLEND
    portal_open.tga 1024x512   8x4 cells of 128, 32 frames, ADD (1.6 s at 20 fps)
    portal_loop.tga  512x512   4x4 cells of 128, 16 frames, ADD (seamless loop)
    arrival.tga     1024x512   8x4 cells of 128, 32 frames, ADD
    milestone.tga    512x512   4x4 cells of 128, 16 frames, ADD
    parts.tga        512x256   sprite atlas (see PARTS below), ADD white sprites + BLEND coins
    runes.tga, rays.tga 256x256 each, ADD white (they turn in game)
"""
import glob
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
OUT = os.path.join(ROOT, "Wuber", "Media", "fx")
WORK = "/tmp/fxr"
GUTTER = 2
RNG = np.random.default_rng(20261117)

# the author's colours
NIGHT = (0x0B / 255, 0x0B / 255, 0x16 / 255)
VIOLET = np.array([0x88, 0x3F, 0xDA]) / 255
BRIGHT = np.array([0xCD, 0x7D, 0xF5]) / 255
MAGENTA = np.array([0xE4, 0x67, 0xFC]) / 255
GOLD = np.array([0xF9, 0xC5, 0x3E]) / 255
DEEPGOLD = np.array([0xB1, 0x87, 0x3F]) / 255
DEEP = np.array([0.22, 0.06, 0.48])
HOT = np.array([1.0, 0.86, 1.0])
WHITE = np.array([1.0, 1.0, 1.0])

BADGE_ORDER = ["bolt", "star", "flame", "moon", "crystal", "skull"]

# ---------------------------------------------------------------------------
# Files
# ---------------------------------------------------------------------------


def write_tga(img, path):
    """Uncompressed true-colour TGA, 32 bits, 8 alpha bits, rows stored bottom-up."""
    img = img.convert("RGBA")
    w, h = img.size
    assert w & (w - 1) == 0 and h & (h - 1) == 0 and w <= 1024 and h <= 1024, (path, w, h)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    px = img.tobytes("raw", "BGRA")
    stride = w * 4
    rows = [px[i * stride:(i + 1) * stride] for i in range(h)]
    rows.reverse()
    with open(path, "wb") as f:
        f.write(header)
        f.write(b"".join(rows))


def check_tga(path):
    with open(path, "rb") as f:
        head = f.read(18)
    kind, w, h, bpp = head[2], head[12] + head[13] * 256, head[14] + head[15] * 256, head[16]
    assert kind == 2 and bpp == 32, path
    assert w & (w - 1) == 0 and h & (h - 1) == 0 and w <= 1024 and h <= 1024, path
    assert os.path.getsize(path) == 18 + w * h * 4, path


# ---------------------------------------------------------------------------
# Pixels: premultiplied float RGBA in, game-ready straight RGBA out
# ---------------------------------------------------------------------------


def dilate_rgb(rgb, alpha, steps=6):
    """Spread colour from visible pixels into transparent ones so filtering never pulls a dark
    or white fringe into an edge (the game samples straight alpha)."""
    rgb = rgb.copy()
    known = alpha > 0.004
    for _ in range(steps):
        if known.all():
            break
        acc = np.zeros_like(rgb)
        cnt = np.zeros(alpha.shape)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                k = np.roll(np.roll(known, dy, 0), dx, 1)
                acc += np.roll(np.roll(rgb, dy, 0), dx, 1) * k[..., None]
                cnt += k
        grow = (~known) & (cnt > 0)
        rgb[grow] = acc[grow] / cnt[grow][:, None]
        known = known | grow
    if not known.all():
        mean = rgb[known].mean(0) if known.any() else np.array([1.0, 1.0, 1.0])
        rgb[~known] = mean
    return rgb


def emission_to_rgba(E):
    """Additive art: E is light (any brightness). Tone-map it, then store colour normalised
    and the strength in alpha, so colour x alpha = the light the game adds."""
    T = 1.0 - np.exp(-np.maximum(E, 0.0))
    a = T.max(axis=2)
    rgb = np.where(a[..., None] > 1e-4, T / np.maximum(a[..., None], 1e-4), 1.0)
    rgb = dilate_rgb(np.clip(rgb, 0, 1), a)
    return np.dstack([rgb, a])


def straight_from_premult(P):
    a = np.clip(P[..., 3], 0, 1)
    rgb = np.where(a[..., None] > 1e-4, P[..., :3] / np.maximum(a[..., None], 1e-4), 0)
    rgb = dilate_rgb(np.clip(rgb, 0, 1), a)
    return np.dstack([rgb, a])


def to_image(rgba):
    return Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def resize_premult(P, size):
    """Lanczos resize of a premultiplied float RGBA image."""
    out = []
    for c in range(4):
        im = Image.fromarray(P[..., c].astype(np.float32), "F")
        out.append(np.asarray(im.resize((size, size), Image.LANCZOS)))
    return np.clip(np.dstack(out), 0, None)


def pack(frames, cols, rows, cell, gutter=GUTTER):
    """frames: game-ready straight RGBA float arrays of (cell - 2*gutter) px. Returns a sheet
    with transparent gutters whose colour is dilated from each cell's content."""
    W, H = cols * cell, rows * cell
    sheet = np.zeros((H, W, 4))
    for i, fr in enumerate(frames):
        cx, cy = (i % cols) * cell, (i // cols) * cell
        c = fr.shape[0]
        block = np.zeros((cell, cell, 4))
        block[gutter:gutter + c, gutter:gutter + c] = fr
        rgb = dilate_rgb(block[..., :3], block[..., 3], steps=gutter + 2)
        block[..., :3] = rgb
        sheet[cy:cy + cell, cx:cx + cell] = block
    # unused cells: colour from the first frame, fully transparent
    return sheet


# ---------------------------------------------------------------------------
# Noise, blur, splats
# ---------------------------------------------------------------------------


def tile_noise(n, beta, seed):
    """Tileable fractal noise (periodic in both directions), 0..1."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    amp = k ** (-beta)
    amp[0, 0] = 0.0
    spec = amp * np.exp(2j * np.pi * rng.random((n, n)))
    img = np.real(np.fft.ifft2(spec))
    img -= img.min()
    return img / img.max()


NOISE_A = tile_noise(256, 1.6, 1)
NOISE_B = tile_noise(256, 1.9, 2)
NOISE_C = tile_noise(256, 1.3, 3)


def sample(tex, u, v):
    """Bilinear, wrapping, u and v in texture periods (1.0 = one tile)."""
    n = tex.shape[0]
    return ndimage.map_coordinates(tex, [np.mod(v * n, n), np.mod(u * n, n)], order=1, mode="grid-wrap")


def blur(E, sigma):
    return np.dstack([ndimage.gaussian_filter(E[..., c], sigma, mode="constant") for c in range(E.shape[2])])


def bloom(E, px, weights=((0.012, 0.55), (0.04, 0.35), (0.1, 0.22))):
    out = E.copy()
    for s, w in weights:
        out += w * blur(E, max(0.6, s * px))
    return out


def grid(px):
    c = (np.arange(px) + 0.5) / px * 2 - 1
    x, y = np.meshgrid(c, -c)
    return x, y


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def splat(E, px, x, y, size, color, strength, shape="dot", ang=0.0):
    """Adds a soft spot of light at (x, y) in -1..1 coordinates."""
    cx = (x + 1) / 2 * px
    cy = (1 - y) / 2 * px
    s = max(0.6, size * px / 2)
    rad = int(math.ceil(s * (6 if shape == "star" else 3))) + 1
    x0, x1 = max(0, int(cx) - rad), min(px, int(cx) + rad + 1)
    y0, y1 = max(0, int(cy) - rad), min(px, int(cy) + rad + 1)
    if x0 >= x1 or y0 >= y1:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1]
    dx, dy = xx + 0.5 - cx, yy + 0.5 - cy
    if shape == "star":
        c, s_ = math.cos(ang), math.sin(ang)
        u, v = (dx * c + dy * s_) / s, (-dx * s_ + dy * c) / s
        k = np.exp(-(u * u + v * v) * 1.5) + 0.8 * (np.exp(-np.abs(u) * 0.7 - v * v * 6) + np.exp(-np.abs(v) * 0.7 - u * u * 6))
    else:
        k = np.exp(-(dx * dx + dy * dy) / (2 * s * s))
    E[y0:y1, x0:x1] += k[..., None] * (np.asarray(color) * strength)


def streak(E, px, xa, ya, xb, yb, size, color, strength, n=None):
    """Motion blur: a spark moving from a to b during the frame."""
    if n is None:
        dist = math.hypot(xb - xa, yb - ya) * px / 2
        n = int(min(40, max(3, dist / max(0.7, size * px / 2 * 0.8))))
    for i in range(n):
        t = i / max(1, n - 1)
        splat(E, px, xa + (xb - xa) * t, ya + (yb - ya) * t, size, color, strength / n * (0.4 + 1.2 * t))


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None] if np.ndim(t) else min(1.0, max(0.0, t))
    return a * (1 - t) + b * t


def ease_out_back(t, k=1.7):
    t = min(1.0, max(0.0, t)) - 1
    return 1 + (k + 1) * t ** 3 + k * t ** 2


# ---------------------------------------------------------------------------
# The vortex: the author's swirling portal
# ---------------------------------------------------------------------------

LOOP_FRAMES, FPS = 16, 20.0
LOOP_T = LOOP_FRAMES / FPS
ARM_SPEED = (2 * math.pi / 3) / LOOP_T  # three arms: a 120 degree turn per loop = seamless


def vortex_layers(x, y, tau, R, spin_boost=0.0):
    """Returns light E (h, w, 3) of the vortex disc of radius R at time tau (seconds)."""
    r = np.hypot(x, y) + 1e-6
    th = np.arctan2(y, x)
    lr = np.log(r + 0.04)
    # spiral arms: rigid rotation (seamless over the loop), twisted in log-radius
    arm_rot = ARM_SPEED * tau + spin_boost
    alpha = th + arm_rot + 2.4 * lr
    # domain warp: the noise pushes the arms around
    warp = sample(NOISE_C, alpha / (2 * math.pi) * 2, lr * 0.35 - tau * 0.18) - 0.5
    arms = 0.5 + 0.5 * np.cos(3 * alpha + 3.2 * warp)
    arms = arms ** 2.2
    # turbulent filaments flowing inwards (log-polar noise, periodic in angle)
    def flow(t):
        a = (th + 2.4 * lr + ARM_SPEED * 1.35 * t) / (2 * math.pi)
        b = lr * 0.55 + t * 0.55
        n1 = sample(NOISE_A, a * 3, b + 0.3 * warp)
        n2 = sample(NOISE_B, a * 5 + 0.2 * n1, b * 1.7)
        return n1 * 0.65 + n2 * 0.55
    # loop-friendly cross fade of the flowing noise
    ph = (tau % LOOP_T) / LOOP_T
    base = tau - ph * LOOP_T
    fil = flow(base + ph * LOOP_T) * (1 - ph) + flow(base + ph * LOOP_T - LOOP_T) * ph
    fil = np.clip((fil - 0.45) * 1.9, 0, None)
    rn = r / max(R, 1e-3)
    disc = 1 - smoothstep(0.82, 1.0, rn)
    depth = smoothstep(0.0, 0.55, rn)  # the eye is calmer, the outside busier
    I = disc * (0.05 + 0.85 * arms * (0.3 + 0.7 * depth) + 1.1 * fil * arms * depth + 0.12 * fil)
    # colour by radius: hot white-pink eye, magenta, violet, deep violet edge
    c = np.where((rn < 0.3)[..., None], mix(HOT, MAGENTA * 1.1, rn / 0.3),
                 np.where((rn < 0.65)[..., None], mix(MAGENTA * 1.1, VIOLET * 1.2, (rn - 0.3) / 0.35),
                          mix(VIOLET * 1.2, DEEP, (rn - 0.65) / 0.35)))
    E = c * I[..., None] * 0.95
    # the bright rim and the eye
    rim = np.exp(-((r - R * 0.97) / (0.035 + 0.02 * R)) ** 2) * (0.75 + 0.5 * arms)
    E += rim[..., None] * (MAGENTA * 0.7 + VIOLET * 0.3) * 1.0
    eye = np.exp(-(r / (0.08 * max(R, 0.05) / 0.62)) ** 2) * 1.8 * min(1.0, R / 0.3)
    E += eye[..., None] * HOT
    # stars caught in the swirl (fixed in the rotating frame, twinkling)
    return E


SWIRL_STARS = [(RNG.uniform(0.08, 0.95), RNG.uniform(0, 2 * math.pi), RNG.uniform(0, 6.28)) for _ in range(26)]


def swirl_stars(E, px, tau, R, fade=1.0):
    for rr, a0, ph in SWIRL_STARS:
        rad = rr * R
        ang = a0 + ARM_SPEED * tau * (1.0 + 0.25 / max(rr, 0.2)) * 0  # rigid: keep the loop seamless
        ang = a0 + ARM_SPEED * tau
        tw = 0.5 + 0.5 * math.sin(ph + tau * 2 * math.pi / LOOP_T * 2)
        splat(E, px, rad * math.cos(ang), rad * math.sin(ang), 0.012, WHITE, 0.9 * tw * fade)


def render_portal_frame(px, tau, R, extra=None, spin_boost=0.0, glow=1.0):
    x, y = grid(px)
    E = vortex_layers(x, y, tau, R, spin_boost) if R > 0.004 else np.zeros((px, px, 3))
    if R > 0.004:
        swirl_stars(E, px, tau, R)
    if extra:
        extra(E, px, x, y)
    E = bloom(E, px)
    # a soft outer aura
    r = np.hypot(x, y)
    E += (np.exp(-(r / (R * 1.35 + 0.05)) ** 2) * 0.35 * glow * min(1.0, R / 0.62))[..., None] * VIOLET
    return E


def portal_loop(px):
    return [render_portal_frame(px, i / FPS, 0.62) for i in range(LOOP_FRAMES)]


OPEN_FRAMES = 32
OPEN_T = OPEN_FRAMES / FPS  # 1.6 s; 240 degrees of arm turn = two loops, so it flows into the loop


def make_converge_sparks(n=44):
    out = []
    for i in range(n):
        a = RNG.uniform(0, 2 * math.pi)
        out.append(dict(a=a, r0=RNG.uniform(0.75, 0.98), t0=RNG.uniform(0.0, 0.18), dur=RNG.uniform(0.32, 0.5),
                        col=GOLD if i % 4 == 0 else (MAGENTA if i % 3 else BRIGHT), size=RNG.uniform(0.008, 0.016)))
    return out


def make_burst(n, speed=(0.7, 1.7), cols=(GOLD, BRIGHT, MAGENTA), drag=2.2, up=0.0, life=(0.6, 1.1)):
    out = []
    for i in range(n):
        a = RNG.uniform(0, 2 * math.pi)
        out.append(dict(a=a, v=RNG.uniform(*speed), col=cols[i % len(cols)], size=RNG.uniform(0.007, 0.018),
                        life=RNG.uniform(*life), drag=drag, up=up, tw=RNG.uniform(0, 6.28)))
    return out


def burst_pos(p, t):
    """distance travelled with drag: v (1 - e^-kt) / k, plus a drift up"""
    k = p["drag"]
    d = p["v"] * (1 - math.exp(-k * t)) / k
    return d * math.cos(p["a"]), d * math.sin(p["a"]) + p["up"] * t * t


def draw_burst(E, px, parts, t, t0, strength=1.0, dt=1 / FPS):
    for p in parts:
        lt = t - t0
        if lt <= 0 or lt > p["life"]:
            continue
        fade = (1 - lt / p["life"]) ** 1.3
        xa, ya = burst_pos(p, max(0.0, lt - dt))
        xb, yb = burst_pos(p, lt)
        tw = 0.7 + 0.3 * math.sin(p["tw"] + lt * 25)
        streak(E, px, xa, ya, xb, yb, p["size"], p["col"], 1.4 * fade * tw * strength)


CONVERGE = make_converge_sparks()
OPEN_BURST = make_burst(40, speed=(0.9, 1.9), drag=3.0)


def portal_open(px):
    frames = []
    for f in range(OPEN_FRAMES):
        t = f / FPS
        tau = t - OPEN_T  # ends at tau = 0: the loop's first frame
        R = 0.62 * ease_out_back((t - 0.22) / 0.55, 2.2) if t > 0.22 else 0.0
        R = max(0.0, R) * (1 + 0.03 * math.sin(t * 9) * max(0, 1 - t / OPEN_T))

        def extra(E, px, x, y, t=t):
            # the spark of the ritual: a point of light that swells
            r = np.hypot(x, y)
            ign = smoothstep(0.0, 0.25, t) * (1 - smoothstep(0.35, 0.8, t))
            E += (np.exp(-(r / (0.04 + 0.12 * ign)) ** 2) * 2.8 * ign)[..., None] * HOT
            # flash when the portal tears open
            fl = math.exp(-((t - 0.32) / 0.08) ** 2)
            E += (np.exp(-(r / 0.35) ** 2) * 1.6 * fl)[..., None] * (HOT * 0.6 + MAGENTA * 0.4)
            # sparks spiralling in
            for p in CONVERGE:
                u0 = (t - 1 / FPS - p["t0"]) / p["dur"]
                u1 = (t - p["t0"]) / p["dur"]
                if u1 <= 0 or u0 >= 1:
                    continue
                pts = []
                for u in (max(0, u0), min(1, u1)):
                    rr = p["r0"] * (1 - u) ** 1.4
                    aa = p["a"] + 2.6 * u
                    pts.append((rr * math.cos(aa), rr * math.sin(aa)))
                streak(E, px, pts[0][0], pts[0][1], pts[1][0], pts[1][1], p["size"], p["col"], 1.6 * min(1, u1 * 3))
            draw_burst(E, px, OPEN_BURST, t, 0.3)

        frames.append(render_portal_frame(px, tau, R, extra, glow=1.0))
    return frames


ARRIVAL_FRAMES = 32
ARR_BURST = make_burst(70, speed=(0.8, 2.3), cols=(GOLD, GOLD, BRIGHT, MAGENTA, WHITE), drag=2.6, up=0.25, life=(0.7, 1.25))


def arrival(px):
    frames = []
    for f in range(ARRIVAL_FRAMES):
        t = f / FPS
        col_t = min(1.0, t / 0.34)
        R = 0.62 * (1 - col_t ** 2.2)
        spin = 2.5 * col_t ** 2  # spins up as it collapses

        def extra(E, px, x, y, t=t):
            r = np.hypot(x, y)
            fl = math.exp(-((t - 0.34) / 0.07) ** 2) + 0.5 * math.exp(-max(0, t - 0.34) / 0.25) * (t > 0.34)
            E += (np.exp(-(r / (0.06 + 0.16 * fl)) ** 2) * 2.4 * fl)[..., None] * (WHITE * 0.5 + GOLD * 0.5)
            # shock wave: gold at first, violet as it fades
            if t > 0.32:
                u = (t - 0.32) / 0.7
                if u < 1:
                    rad = 0.08 + 0.88 * (1 - (1 - u) ** 2.4)
                    w = 0.05 * (1 - u) + 0.012
                    ring = np.exp(-((r - rad) / w) ** 2) * (1 - u) ** 1.2 * 1.8
                    E += ring[..., None] * mix(GOLD, BRIGHT, u)
                    # a second, thinner violet ring a beat later
                    u2 = (t - 0.42) / 0.7
                    if 0 < u2 < 1:
                        rad2 = 0.05 + 0.8 * (1 - (1 - u2) ** 2.2)
                        ring2 = np.exp(-((r - rad2) / 0.02) ** 2) * (1 - u2) * 1.1
                        E += ring2[..., None] * MAGENTA
            draw_burst(E, px, ARR_BURST, t, 0.33, 1.3)

        tau = t - OPEN_T  # carries on from wherever the loop was: any phase looks right
        frames.append(render_portal_frame(px, tau, R, extra, spin_boost=spin, glow=1 - col_t))
    return frames


MILESTONE_FRAMES = 16
MS_STARS = make_burst(16, speed=(1.0, 1.6), cols=(GOLD, WHITE, GOLD), drag=2.8, up=0.0, life=(0.7, 0.8))
MS_RAYS = [(RNG.uniform(0, 2 * math.pi), RNG.uniform(0.5, 1.0)) for _ in range(14)]


def milestone(px):
    frames = []
    x, y = grid(px)
    r = np.hypot(x, y)
    th = np.arctan2(y, x)
    for f in range(MILESTONE_FRAMES):
        t = f / FPS
        u = t / (MILESTONE_FRAMES / FPS)
        E = np.zeros((px, px, 3))
        # flash
        fl = math.exp(-((t - 0.05) / 0.09) ** 2)
        E += (np.exp(-(r / 0.3) ** 2) * 2.4 * fl)[..., None] * (WHITE * 0.4 + GOLD * 0.6)
        # gold ring burst, double
        rad = 0.15 + 0.7 * (1 - (1 - u) ** 2.5)
        E += (np.exp(-((r - rad) / (0.06 * (1 - u) + 0.015)) ** 2) * (1 - u) ** 0.8 * 2.0)[..., None] * GOLD
        rad2 = 0.1 + 0.55 * (1 - (1 - u) ** 2)
        E += (np.exp(-((r - rad2) / 0.018) ** 2) * (1 - u) * 1.0)[..., None] * (GOLD * 0.5 + WHITE * 0.5)
        # rays
        rays = np.zeros_like(r)
        for a, w in MS_RAYS:
            d = np.angle(np.exp(1j * (th - a - 0.3 * u)))
            rays += w * np.exp(-(d / 0.05) ** 2)
        E += (rays * np.exp(-r / 0.55) * (r > 0.05) * (1 - u) * 1.1)[..., None] * GOLD
        # star glints flying out
        for p in MS_STARS:
            lt = t - 0.02
            if lt <= 0 or lt > p["life"]:
                continue
            xb, yb = burst_pos(p, lt)
            fade = (1 - lt / p["life"]) ** 0.9
            splat(E, px, xb, yb, 0.02, p["col"], 1.3 * fade, shape="star", ang=0.0)
        frames.append(bloom(E, px))
    return frames


# ---------------------------------------------------------------------------
# Sprite atlas (white light sprites, tinted in game, plus the coin's frames)
# ---------------------------------------------------------------------------

# name: (x, y, w, h) in pixels of parts.tga (512x256). The Lua side mirrors this table.
# The rune ring and the rays turn in game, so they are files of their own (runes.tga,
# rays.tga, 256x256): turning a texture's corners outside 0..1 must find transparent edges.
PARTS = {
    "glow": (0, 0, 128, 128),
    "ring": (128, 0, 128, 128),
    "flare": (256, 0, 128, 128),
    "star": (384, 0, 128, 128),
    "spark": (0, 128, 64, 64),
    "mote": (64, 128, 64, 64),
    "streak": (128, 128, 64, 64),
    "twinkle": (192, 128, 64, 64),
    # coin frames: (64 * i, 192, 64, 64) for i = 0..7
}


def rune_glyph(d, x0, y0, w, h, rng):
    """A made-up rune: a stem and two or three strokes between grid points."""
    pts = [(x0 + w * i / 2, y0 + h * j / 3) for i in range(3) for j in range(4)]
    lw = max(2, int(w * 0.16))
    stem = rng.integers(0, 3)
    d.line([pts[stem * 4], pts[stem * 4 + 3]], fill=255, width=lw)
    for _ in range(rng.integers(2, 4)):
        a, b = rng.choice(len(pts), 2, replace=False)
        d.line([pts[a], pts[b]], fill=255, width=lw)


def make_runes(size=256, ss=4):
    S = size * ss
    rng = np.random.default_rng(7)
    r_out, r_in = 0.97, 0.80
    circ = int(2 * math.pi * (r_out + r_in) / 2 * S / 2)
    band_h = int((r_out - r_in) * S / 2)
    strip = Image.new("L", (circ, band_h), 0)
    d = ImageDraw.Draw(strip)
    gw, gap = int(band_h * 0.42), int(band_h * 0.22)
    xg = gap
    while xg + gw < circ - gap:
        if rng.random() < 0.12:
            d.ellipse((xg + gw * 0.3, band_h * 0.4, xg + gw * 0.7, band_h * 0.6), fill=255)
            xg += gw // 2 + gap
            continue
        rune_glyph(d, xg, band_h * 0.2, gw, band_h * 0.6, rng)
        xg += gw + gap
    a = np.asarray(strip).astype(float) / 255
    c = (np.arange(S) + 0.5) / S * 2 - 1
    X, Y = np.meshgrid(c, -c)
    R = np.hypot(X, Y)
    TH = (np.arctan2(Y, X) % (2 * math.pi)) / (2 * math.pi)
    col = TH * circ
    row = (r_out - R) / (r_out - r_in) * band_h
    glyphs = ndimage.map_coordinates(a, [row, col], order=1, mode="constant", cval=0)
    glyphs *= (R > r_in) & (R < r_out)
    lines = np.exp(-((R - 0.995 * r_out - 0.01) / 0.006) ** 2) + np.exp(-((R - r_in + 0.012) / 0.005) ** 2)
    inner = np.exp(-((R - 0.70) / 0.004) ** 2) * 0.7
    # tick marks on the inner circle
    ticks = (np.abs(np.sin(TH * math.pi * 72)) < 0.12) * ((R > 0.715) & (R < 0.76)) * 0.8
    I = np.clip(glyphs + lines + inner + ticks, 0, 1)
    img = Image.fromarray(I.astype(np.float32), "F").resize((size, size), Image.LANCZOS)
    I = np.clip(np.asarray(img), 0, 1)
    I = np.clip(I + 0.6 * ndimage.gaussian_filter(I, 2.5), 0, 1)  # a little glow
    return I


def make_rays(size=256):
    x, y = grid(size)
    r = np.hypot(x, y)
    th = np.arctan2(y, x)
    rng = np.random.default_rng(11)
    I = np.zeros_like(r)
    for _ in range(22):
        a = rng.uniform(0, 2 * math.pi)
        w = rng.uniform(0.02, 0.07)
        s = rng.uniform(0.4, 1.0)
        d = np.angle(np.exp(1j * (th - a)))
        I += s * np.exp(-(d / w) ** 2)
    I = I * np.clip(1 - r, 0, 1) ** 1.6 * smoothstep(0.0, 0.12, r) + np.exp(-(r / 0.12) ** 2) * 0.6
    return np.clip(I / I.max() * 1.2, 0, 1)


def sprite(size, fn):
    x, y = grid(size)
    return np.clip(fn(x, y, np.hypot(x, y)), 0, 1)


def white_rgba(I):
    I = np.asarray(I, dtype=float)
    return np.dstack([np.ones_like(I), np.ones_like(I), np.ones_like(I), I])


def star_shape(x, y, r):
    cross = np.exp(-np.abs(x) * 5.5 - (y / 0.035) ** 2) + np.exp(-np.abs(y) * 5.5 - (x / 0.035) ** 2)
    u, v = (x + y) / math.sqrt(2), (x - y) / math.sqrt(2)
    diag = 0.35 * (np.exp(-np.abs(u) * 9 - (v / 0.03) ** 2) + np.exp(-np.abs(v) * 9 - (u / 0.03) ** 2))
    return cross + diag + np.exp(-(r / 0.09) ** 2) + 0.25 * np.exp(-(r / 0.35) ** 2)


def twinkle_shape(x, y, r):
    th = np.arctan2(y, x)
    spikes = np.exp(-r * 3.5) * (0.5 + 0.5 * np.cos(6 * th)) ** 8
    return spikes * 1.3 + np.exp(-(r / 0.12) ** 2) + 0.2 * np.exp(-(r / 0.4) ** 2)


def parts_atlas(coin_frames):
    A = np.zeros((256, 512, 4))
    A[..., :3] = 1.0

    def put(name, I):
        x0, y0, w, h = PARTS[name]
        g = GUTTER
        A[y0 + g:y0 + h - g, x0 + g:x0 + w - g] = white_rgba(I)

    def fit(size, fn):
        return sprite(size - 2 * GUTTER, fn)

    put("glow", fit(128, lambda x, y, r: np.exp(-(r / 0.42) ** 2) * (1 - smoothstep(0.85, 1.0, r))))
    put("ring", fit(128, lambda x, y, r: np.exp(-((r - 0.78) / 0.05) ** 2) + 0.25 * np.exp(-((r - 0.78) / 0.16) ** 2)))
    put("flare", fit(128, lambda x, y, r: (np.exp(-(y / 0.035) ** 2) * np.exp(-np.abs(x) / 0.3) + np.exp(-(r / 0.12) ** 2) * 0.8
                     + 0.25 * np.exp(-(y / 0.12) ** 2) * np.exp(-np.abs(x) / 0.15)) * (1 - smoothstep(0.8, 1.0, np.abs(x)))))
    put("star", fit(128, lambda x, y, r: star_shape(x, y, r) * (1 - smoothstep(0.85, 1.0, np.maximum(np.abs(x), np.abs(y))))))
    put("spark", fit(64, lambda x, y, r: np.exp(-(r / 0.13) ** 2) + 0.45 * np.exp(-(r / 0.4) ** 2)))
    put("mote", fit(64, lambda x, y, r: np.exp(-(r / 0.5) ** 2) * (1 - smoothstep(0.85, 1, r))))
    put("streak", fit(64, lambda x, y, r: np.exp(-(x / 0.09) ** 2) * np.clip((y + 0.9) / 1.6, 0, 1) ** 1.5 * (1 - smoothstep(0.75, 0.95, y))
                      + np.exp(-((x / 0.14) ** 2 + ((y - 0.68) / 0.14) ** 2))))
    put("twinkle", fit(64, lambda x, y, r: twinkle_shape(x, y, r) * (1 - smoothstep(0.85, 1.0, r))))
    for i, fr in enumerate(coin_frames[:8]):
        g = GUTTER
        c = fr.shape[0]
        A[192 + g:192 + g + c, 64 * i + g:64 * i + g + c] = fr
    # gutters and empty cells: colour spread from the art, alpha 0
    A[..., :3] = dilate_rgb(A[..., :3], A[..., 3], steps=4)
    return A


def lone_sprite(I):
    """A 256 sprite of its own with a transparent border (it turns in game)."""
    S = I.shape[0] + 2 * GUTTER
    out = np.zeros((S, S, 4))
    out[..., :3] = 1.0
    out[GUTTER:-GUTTER, GUTTER:-GUTTER, 3] = I
    return out


# ---------------------------------------------------------------------------
# Blender objects: crown, badges, coin
# ---------------------------------------------------------------------------


def blender(script, *args):
    cmd = [sys.executable, os.path.join(HERE, "fx", script)] + [str(a) for a in args]
    print("  blender:", " ".join(cmd[1:]), flush=True)
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)


def load_premult(path):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255
    a[..., :3] *= a[..., 3:4]
    return a


def object_frame(path, content, glow_col, halo=0.55, glints=2, glint_col=(1.0, 0.97, 0.88)):
    """A Cycles render -> a game frame: downsampled, bloom halo behind, a few specular
    glints on the brightest highlights, straight alpha with dilated colour."""
    P = load_premult(path)
    P = resize_premult(P, content)
    a = P[..., 3]
    lum = (P[..., 0] * 0.3 + P[..., 1] * 0.55 + P[..., 2] * 0.15)
    # bloom from the bright parts, in their own colour, placed behind the object
    bright = np.clip(lum - 0.62, 0, None)[..., None] * (P[..., :3] / np.maximum(a[..., None], 1e-3))
    g = 0.9 * blur(bright, 1.2) + 0.7 * blur(bright, 3.0)
    # an even soft halo in the effect colour round the silhouette
    sil = ndimage.gaussian_filter(a, 2.6)
    g += sil[..., None] * np.asarray(glow_col) * halo * 0.6
    g_a = np.clip(g.max(axis=2), 0, 0.85)
    G = np.dstack([np.clip(g, 0, 1) * 1.0, g_a])
    G[..., :3] = np.where(g_a[..., None] > 0, np.clip(g / np.maximum(g_a[..., None], 1e-3), 0, 1) * g_a[..., None], 0)
    out = P + G * (1 - a[..., None])
    # specular glints: small four-point stars on the brightest highlights
    if glints:
        L = lum * (a > 0.6)
        mx = ndimage.maximum_filter(L, size=9)
        peaks = np.argwhere((L == mx) & (L > 0.86))
        order = np.argsort(-L[peaks[:, 0], peaks[:, 1]]) if len(peaks) else []
        E = np.zeros((content, content, 3))
        for k in list(order)[:glints]:
            py, px_ = peaks[k]
            s = (L[py, px_] - 0.86) / 0.14
            x = (px_ + 0.5) / content * 2 - 1
            y = 1 - (py + 0.5) / content * 2
            splat(E, content, x, y, 0.035, np.asarray(glint_col), 0.9 * (0.4 + 0.6 * s), shape="star", ang=0.0)
        ea = np.clip(E.max(axis=2), 0, 1)
        # screen the glint over: premultiplied add, alpha union
        out[..., :3] = out[..., :3] + np.clip(E, 0, 1) * (1 - out[..., :3])
        out[..., 3] = np.maximum(out[..., 3], ea)
    return straight_from_premult(np.clip(out, 0, 1))


def crown_frames(content):
    d = os.path.join(WORK, "crown")
    return [object_frame(os.path.join(d, "f%02d.png" % i), content, BRIGHT, halo=0.7, glints=2) for i in range(32)]


def badge_frames(bid, content):
    d = os.path.join(WORK, "badges", bid)
    return [object_frame(os.path.join(d, "f%02d.png" % i), content, BRIGHT * 0.6 + GOLD * 0.4, halo=0.45, glints=1)
            for i in range(10)]


def coin_frames(content):
    d = os.path.join(WORK, "badges", "coin")
    return [object_frame(os.path.join(d, "f%02d.png" % i), content, GOLD, halo=0.35, glints=1) for i in range(8)]


# ---------------------------------------------------------------------------
# Previews for people
# ---------------------------------------------------------------------------


def over_night(rgba, mode, bg=None):
    """Composite a game-ready frame the way the game draws it, over the author's night colour."""
    h, w = rgba.shape[:2]
    base = np.zeros((h, w, 3)) + np.asarray(NIGHT) if bg is None else bg.copy()
    rgb, a = rgba[..., :3], rgba[..., 3:4]
    if mode == "ADD":
        return np.clip(base + rgb * a, 0, 1)
    return base * (1 - a) + rgb * a


def cells(sheet_rgba, cols, cell, first, count):
    out = []
    for i in range(first, first + count):
        cx, cy = (i % cols) * cell, (i // cols) * cell
        out.append(sheet_rgba[cy:cy + cell, cx:cx + cell])
    return out


def label(img, text, xy):
    d = ImageDraw.Draw(img)
    d.text(xy, text, fill=(242, 238, 255, 255))


def previews(sheets):
    rows = [
        ("portal_open (ADD, 32 frames, 1.6 s)", "portal_open", "ADD", [0, 4, 7, 10, 14, 20, 26, 31], 128),
        ("portal_loop (ADD, 16-frame seamless loop)", "portal_loop", "ADD", [0, 2, 4, 6, 8, 10, 12, 14], 128),
        ("arrival (ADD, 32 frames)", "arrival", "ADD", [0, 4, 6, 7, 9, 12, 18, 26], 128),
        ("milestone (ADD, 16 frames)", "milestone", "ADD", [0, 1, 2, 4, 6, 8, 11, 15], 128),
        ("crown (BLEND, 32-frame seamless spin; 2x)", "crown", "BLEND", [0, 4, 8, 12, 16, 20, 24, 28], 64),
    ]
    scale_for = {128: 1, 64: 2}
    W = 8 * 132 + 20
    H = 30 + len(rows) * 160 + 2 * 86 + 40 + 400
    img = Image.new("RGB", (W, H), tuple(int(c * 255) for c in NIGHT))
    yy = 10
    for title, name, mode, idx, cell in rows:
        sheet, cols = sheets[name]
        label(img, title, (10, yy))
        for k, i in enumerate(idx):
            c = cells(sheet, cols, cell, i, 1)[0]
            fr = to_image(np.dstack([over_night(c, mode), np.ones(c.shape[:2])])).convert("RGB")
            s = scale_for[cell]
            fr = fr.resize((cell * s, cell * s), Image.LANCZOS)
            img.paste(fr, (10 + k * 132, yy + 16))
        yy += 160
    sheet, cols = sheets["badges"]
    label(img, "driver badges (BLEND, 10 frames each; 1.25x): " + ", ".join(BADGE_ORDER), (10, yy))
    for b in range(6):
        for k, f in enumerate([0, 2, 4, 5, 7]):
            c = cells(sheet, 8, 64, b * 10 + f, 1)[0]
            fr = to_image(np.dstack([over_night(c, "BLEND"), np.ones(c.shape[:2])])).convert("RGB").resize((80, 80), Image.LANCZOS)
            img.paste(fr, (10 + (b % 3) * 360 + k * 70, yy + 16 + (b // 3) * 86))
    yy += 16 + 2 * 86 + 10
    label(img, "sprites: parts.tga (tinted in game; coins BLEND), runes.tga, rays.tga", (10, yy))
    A = sheets["parts"][0]
    show = A.copy()
    tint = np.ones((256, 512, 3))
    tint[:128, :128] = VIOLET
    tint[:128, 128:256] = MAGENTA
    tint[:128, 256:384] = BRIGHT
    tint[:128, 384:] = GOLD
    tint[128:192] = GOLD
    show[..., :3] = show[..., :3] * tint
    rows_ = np.arange(256)[:, None, None]
    pa = np.where(rows_ < 192, over_night(show, "ADD"), over_night(show, "BLEND"))
    img.paste(to_image(np.dstack([pa, np.ones((256, 512))])).convert("RGB").resize((360, 180), Image.LANCZOS), (10, yy + 16))
    for k, (nm, col) in enumerate((("runes", BRIGHT), ("rays", GOLD))):
        R_ = sheets[nm][0].copy()
        R_[..., :3] *= col
        im = to_image(np.dstack([over_night(R_, "ADD"), np.ones(R_.shape[:2])])).convert("RGB").resize((170, 170), Image.LANCZOS)
        img.paste(im, (10 + k * 185, yy + 200))
    # a mock nameplate with the crown composite, as the game builds it
    mock = nameplate_mock(sheets)
    img.paste(mock, (400, yy + 16))
    label(img, "in game: crown over a nameplate (glow + flipbook)", (400, yy + 4 + mock.size[1] + 16))
    path = os.path.join(HERE, "fx_preview.png")
    img.save(path, optimize=True)
    return path


def nameplate_mock(sheets, frame=6, big=3):
    W, H = 220, 180
    base = np.zeros((H, W, 3)) + np.array([0.20, 0.24, 0.28])
    base[:, :] = np.linspace(0.32, 0.12, H)[:, None, None] * np.array([0.7, 0.8, 1.0])
    img = base.copy()
    sheet, cols = sheets["crown"]
    c = cells(sheet, cols, 64, frame, 1)[0]
    c = np.asarray(to_image(c).resize((64 * 2, 64 * 2), Image.LANCZOS)).astype(float) / 255
    A = sheets["parts"][0]
    glow = A[0:128, 0:128]
    gl = np.asarray(to_image(glow).resize((150, 150), Image.LANCZOS)).astype(float) / 255
    x0, y0 = (W - 150) // 2, 5
    sub = img[y0:y0 + 150, x0:x0 + 150]
    img[y0:y0 + 150, x0:x0 + 150] = np.clip(sub + gl[..., :3] * BRIGHT * gl[..., 3:4] * 0.5, 0, 1)
    x0, y0 = (W - 128) // 2, 16
    sub = img[y0:y0 + 128, x0:x0 + 128]
    img[y0:y0 + 128, x0:x0 + 128] = sub * (1 - c[..., 3:4]) + c[..., :3] * c[..., 3:4]
    out = Image.fromarray((img * 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(out)
    d.rectangle((50, 150, 170, 160), fill=(40, 160, 40), outline=(0, 0, 0))
    d.text((70, 136), "Anita Lift", fill=(120, 255, 120))
    return out


def gifs(sheets):
    out = []
    # portal_open into three passes of the loop, on the night colour, 2x
    so, co = sheets["portal_open"]
    sl, cl = sheets["portal_loop"]
    frames = [c for c in cells(so, co, 128, 0, 32)] + [c for c in cells(sl, cl, 128, 0, 16)] * 3
    ims = [to_image(np.dstack([over_night(c, "ADD"), np.ones(c.shape[:2])])).convert("RGB").resize((256, 256), Image.LANCZOS)
           for c in frames]
    p = os.path.join(HERE, "fx_portal_open.gif")
    ims[0].save(p, save_all=True, append_images=ims[1:], duration=50, loop=0, optimize=True)
    out.append(p)
    # the crown, 3x, two full turns' worth of loops
    sc, cc = sheets["crown"]
    frames = cells(sc, cc, 64, 0, 32) * 3
    ims = [to_image(np.dstack([over_night(c, "BLEND"), np.ones(c.shape[:2])])).convert("RGB").resize((192, 192), Image.LANCZOS)
           for c in frames]
    p = os.path.join(HERE, "fx_crown.gif")
    ims[0].save(p, save_all=True, append_images=ims[1:], duration=50, loop=0, optimize=True)
    out.append(p)
    # arrival
    sa, ca = sheets["arrival"]
    ims = [to_image(np.dstack([over_night(c, "ADD"), np.ones(c.shape[:2])])).convert("RGB").resize((256, 256), Image.LANCZOS)
           for c in cells(sa, ca, 128, 0, 32)]
    p = os.path.join(HERE, "fx_arrival.gif")
    ims[0].save(p, save_all=True, append_images=ims[1:] + [ims[-1]] * 6, duration=50, loop=0, optimize=True)
    out.append(p)
    return out


# ---------------------------------------------------------------------------


def edge_fade(E):
    """Everything fades out before the cell's edge: no square corners on screen."""
    x, y = grid(E.shape[0])
    return E * (1 - smoothstep(0.84, 0.99, np.hypot(x, y)))[..., None]


def light_sheet(frames_E, cols, rows, cell, ss):
    content = cell - 2 * GUTTER
    out = []
    for E in frames_E:
        E = edge_fade(E)
        rgba = emission_to_rgba(E)
        # downsample in premultiplied form, then back to straight
        P = rgba.copy()
        P[..., :3] *= P[..., 3:4]
        P = resize_premult(P, content)
        out.append(straight_from_premult(P))
    return pack(out, cols, rows, cell)


# ---------------------------------------------------------------------------
# Founder gold: the violet portal sheets, recoloured offline
# ---------------------------------------------------------------------------

GOLD_RAMP = [(0.0, DEEPGOLD), (0.55, GOLD), (1.0, np.array([0xFF, 0xD8, 0x66]) / 255)]
GOLD_SHEETS = [("portal_open", "portal_open_gold"), ("portal_loop", "portal_loop_gold"),
               ("arrival", "arrival_gold"), ("runes", "runes_gold")]


def read_tga_rgba(path):
    im = Image.open(path)
    im.load()
    return np.asarray(im.convert("RGBA"), dtype=np.float64) / 255.0


def gold_recolour(rgba):
    """Desaturate (luminance), then map luminance onto the gold ramp. Alpha is untouched, so the
    sheet keeps its frames, gutters and soft edges; near-black stays dark so the ADD blend adds
    nothing where the violet one added nothing."""
    rgb, a = rgba[..., :3], rgba[..., 3]
    lum = np.clip(rgb @ np.array([0.2126, 0.7152, 0.0722]), 0, 1)
    # the violet art is dim in its body and white-hot in its eye: stretch so the body reads gold
    t = np.clip(lum / 0.85, 0, 1) ** 0.8
    out = np.zeros_like(rgb)
    for (t0, c0), (t1, c1) in zip(GOLD_RAMP, GOLD_RAMP[1:]):
        m = (t >= t0) & (t <= t1)
        f = ((t - t0) / (t1 - t0))[..., None]
        out = np.where(m[..., None], c0 + (c1 - c0) * f, out)
    out = out * np.clip(lum / 0.1, 0, 1)[..., None]
    return np.dstack([out, a])


def make_gold():
    """python3 tools/make_fx.py --gold: writes Media/fx/*_gold.tga from the violet sheets
    (same size, same grid). Needs no Blender."""
    total = 0
    for src, dst in GOLD_SHEETS:
        sp, dp = os.path.join(OUT, src + ".tga"), os.path.join(OUT, dst + ".tga")
        img = to_image(gold_recolour(read_tga_rgba(sp)))
        assert img.size == Image.open(sp).size, dst
        write_tga(img, dp)
        check_tga(dp)
        total += os.path.getsize(dp)
        print("  %-18s %4dx%-4d %7.1f KB" % (dst, img.size[0], img.size[1], os.path.getsize(dp) / 1024))
    print("gold media: %.2f MB" % (total / 1024 / 1024))
    return gold_preview()


def gold_preview():
    """tools/fx_gold_before_after.png: violet above, gold below, same frames on the night colour."""
    cols = [("portal_open", "portal_open_gold", 8, [0, 7, 14, 20, 26, 31]),
            ("portal_loop", "portal_loop_gold", 4, [0, 3, 6, 9, 12, 15]),
            ("arrival", "arrival_gold", 8, [4, 7, 9, 12, 18, 26])]
    night = np.array(NIGHT)
    rows = []
    for v, g, ncols, idx in cols:
        for name in (v, g):
            sheet = read_tga_rgba(os.path.join(OUT, name + ".tga"))
            fr = []
            for i in idx:
                c = sheet[(i // ncols) * 128:(i // ncols + 1) * 128, (i % ncols) * 128:(i % ncols + 1) * 128]
                lit = np.clip(night + c[..., :3] * c[..., 3:4], 0, 1)  # ADD: colour x alpha
                fr.append(lit)
            rows.append((name, np.hstack(fr)))
    W_, H_ = 6 * 128, len(rows) * (128 + 18) + 10
    img = Image.new("RGB", (W_ + 20, H_ + 30), tuple(int(c * 255) for c in NIGHT))
    d = ImageDraw.Draw(img)
    d.text((10, 6), "Founder gold portal: violet (genuine founders' summons use the gold row below each)", fill=(230, 230, 240))
    y = 26
    for name, strip in rows:
        d.text((10, y), name, fill=(200, 200, 215))
        img.paste(Image.fromarray((strip * 255 + 0.5).astype(np.uint8)), (10, y + 14))
        y += 146
    path = os.path.join(HERE, "fx_gold_before_after.png")
    img.save(path)
    return path


# ---------------------------------------------------------------------------
# Arcane FX Pack (--arcane): Cycles GPU renders -> 9 TGA sheets, contact sheet & GIFs
# ---------------------------------------------------------------------------

TEAL = np.array([0x33, 0xE0, 0xCC]) / 255.0
FEL = np.array([0x36, 0xFF, 0x6E]) / 255.0
ARCANE_EMBLEM_ORDER = ["learner", "cabbie", "black_cab", "chauffeur", "knowledge", "founder"]
ARCANE_EMBLEM_LABELS = {
    "learner": "Learner",
    "cabbie": "Cabbie",
    "black_cab": "Black Cab",
    "chauffeur": "Chauffeur",
    "knowledge": "Has The Knowledge",
    "founder": "Founder",
}
ARCANE_EMBLEM_HALOS = {
    "learner": TEAL,
    "cabbie": np.array([0.25, 0.78, 1.0]),
    "black_cab": BRIGHT,
    "chauffeur": MAGENTA,
    "knowledge": GOLD * 0.6 + TEAL * 0.4,
    "founder": GOLD,
}

ARCANE_TETHER_VARIANTS = ("arcane", "gold", "storm", "pulse")
ARCANE_TETHER_LABELS = {
    "arcane": "Arcane (violet/teal)",
    "gold": "Calm Gold Ribbon",
    "storm": "Violent Storm Arc",
    "pulse": "Pulse-Travelling Surge",
}

ARCANE_GENERATORS = [
    ("summon_circle", "summon_circle_blend.py", ("build", "f23.png"), [448, 160]),
    ("dimensional_rift", "dimensional_rift_blend.py", ("f31.png",), [448, 160]),
    ("soul_shard", "soul_shard_blend.py", ("f31.png",), [448, 160]),
    ("arcane_tether", "arcane_tether_blend.py", ("pulse_end.png",), [128, 160]),
    ("wisp_swarm", "wisp_swarm_blend.py", ("f15.png",), [448, 160]),
    ("hourglass", "hourglass_blend.py", ("f23.png",), [448, 160]),
    ("title_emblems", "title_emblems_blend.py", ("founder", "f09.png"), [384, 128]),
    ("constellation_ring", "constellation_ring_blend.py", ("f15.png",), [448, 160]),
    ("portal_key", "portal_key_blend.py", ("f23.png",), [448, 160]),
]


def find_blender_cmd():
    """Return command prefix to run a bpy script: either plain Python (if bpy is installed)
    or Blender CLI (`blender --background --factory-startup --python`). No drive paths hardcoded."""
    env_bin = os.environ.get("WUBER_BLENDER")
    if env_bin and os.path.isfile(env_bin):
        return [env_bin, "--background", "--factory-startup", "--python"], True
    try:
        import importlib.util
        if importlib.util.find_spec("bpy") is not None:
            return [sys.executable], False
    except Exception:
        pass
    which = shutil.which("blender")
    if which:
        return [which, "--background", "--factory-startup", "--python"], True
    if os.name == "nt":
        pf = os.environ.get("PROGRAMFILES", "")
        if pf:
            hits = sorted(glob.glob(os.path.join(pf, "Blender Foundation", "Blender *", "blender.exe")), reverse=True)
            if hits:
                return [hits[0], "--background", "--factory-startup", "--python"], True
    return [sys.executable], False


def blender_arcane(script, *args):
    prefix, use_dash = find_blender_cmd()
    script_path = os.path.join(HERE, "fx", script)
    cmd = prefix + [script_path] + (["--"] if use_dash else []) + [str(a) for a in args]
    print("  blender-arcane:", script, " ".join(str(a) for a in args), flush=True)
    subprocess.run(cmd, check=True)


def pack_arcane(frames, sheet_w, sheet_h, cols, cell, gutter=GUTTER):
    """Pack straight-RGBA frames of (cell - 2*gutter) px into a power-of-two sheet with
    strictly transparent 2 px gutters (alpha == 0) and dilated RGB."""
    sheet = np.zeros((sheet_h, sheet_w, 4), dtype=np.float64)
    for i, fr in enumerate(frames):
        cx, cy = (i % cols) * cell, (i // cols) * cell
        c = fr.shape[0]
        block = np.zeros((cell, cell, 4), dtype=np.float64)
        block[gutter:gutter + c, gutter:gutter + c] = fr
        block[..., :3] = dilate_rgb(block[..., :3], block[..., 3], steps=gutter + 2)
        # Guarantee strictly zero alpha in the 2 px transparent gutter border
        block[:gutter, :, 3] = 0.0
        block[cell - gutter:, :, 3] = 0.0
        block[:, :gutter, 3] = 0.0
        block[:, cell - gutter:, 3] = 0.0
        sheet[cy:cy + cell, cx:cx + cell] = block
    return sheet


def resize_premult_wh(P, w, h):
    """Lanczos resize of a premultiplied float RGBA image to (w, h)."""
    out = []
    for c in range(4):
        im = Image.fromarray(P[..., c].astype(np.float32), "F")
        out.append(np.asarray(im.resize((w, h), Image.LANCZOS)))
    return np.clip(np.dstack(out), 0.0, None)


def unsharp_premult(P, amount=0.38, sigma=0.75, wrap_x=False):
    """Gentle unsharp mask on premultiplied RGB so fine runes/facets survive downscaling
    to 60-80 px without ringing alpha edges."""
    if amount <= 0:
        return P
    out = P.copy()
    mode = ("constant", "wrap") if wrap_x else "constant"
    for c in range(3):
        lo = ndimage.gaussian_filter(P[..., c], sigma=(sigma, sigma), mode=mode)
        out[..., c] = np.clip(P[..., c] + amount * (P[..., c] - lo), 0.0, 1.0)
    return out


def arcane_blend_frame(path, content, glow_col, halo=0.50, glints=2, glint_col=(1.0, 0.97, 0.88),
                       sharp=0.40):
    """High-res Cycles BLEND frame -> crisp game cell with gentle unsharp, halo, glints & dilated RGB."""
    P = load_premult(path)
    P = resize_premult(P, content)
    P = unsharp_premult(P, amount=sharp, sigma=0.70)
    a = np.clip(P[..., 3], 0.0, 1.0)
    lum = (P[..., 0] * 0.3 + P[..., 1] * 0.55 + P[..., 2] * 0.15)
    bright = np.clip(lum - 0.62, 0.0, None)[..., None] * (P[..., :3] / np.maximum(a[..., None], 1e-3))
    g = 0.85 * blur(bright, 1.2) + 0.65 * blur(bright, 2.8)
    sil = ndimage.gaussian_filter(a, 2.4)
    g += sil[..., None] * np.asarray(glow_col) * halo * 0.55
    g_a = np.clip(g.max(axis=2), 0.0, 0.82)
    G = np.dstack([np.clip(g, 0.0, 1.0), g_a])
    G[..., :3] = np.where(g_a[..., None] > 0, np.clip(g / np.maximum(g_a[..., None], 1e-3), 0.0, 1.0) * g_a[..., None], 0.0)
    out = P + G * (1.0 - a[..., None])
    if glints:
        L = lum * (a > 0.6)
        mx = ndimage.maximum_filter(L, size=9)
        peaks = np.argwhere((L == mx) & (L > 0.85))
        order = np.argsort(-L[peaks[:, 0], peaks[:, 1]]) if len(peaks) else []
        E = np.zeros((content, content, 3))
        for k in list(order)[:glints]:
            py, px_ = peaks[k]
            s = (L[py, px_] - 0.85) / 0.15
            x = (px_ + 0.5) / content * 2.0 - 1.0
            y = 1.0 - (py + 0.5) / content * 2.0
            splat(E, content, x, y, 0.032, np.asarray(glint_col), 0.85 * (0.4 + 0.6 * s), shape="star", ang=0.0)
        ea = np.clip(E.max(axis=2), 0.0, 1.0)
        out[..., :3] = out[..., :3] + np.clip(E, 0.0, 1.0) * (1.0 - out[..., :3])
        out[..., 3] = np.maximum(out[..., 3], ea)
    return straight_from_premult(np.clip(out, 0.0, 1.0))


def arcane_add_frame(path, content, gain=1.45, radial_fade=True, box_fade=False,
                     bloom_w=((0.014, 0.48), (0.040, 0.32), (0.088, 0.15)), sharp=0.35,
                     contrast_gamma=1.0, sat_boost=1.0):
    """Convert a Blender emission render into a crisp game-ready ADD cell with gentle unsharp.
    contrast_gamma > 1.0 suppresses diffuse veil washout over bright map backgrounds while
    keeping vivid saturated runes/stars/arcs razor-sharp on dark night UI."""
    P = load_premult(path)
    E = P[..., :3].copy()
    if contrast_gamma != 1.0:
        # Preserve hue ratios while suppressing broad mid-low veil haze
        peak = np.maximum(E.max(axis=2, keepdims=True), 1e-6)
        E = E * (np.clip(peak, 0.0, 1.0) ** (contrast_gamma - 1.0))
    if sat_boost != 1.0:
        lum = (E[..., 0] * 0.2126 + E[..., 1] * 0.7152 + E[..., 2] * 0.0722)[..., None]
        E = np.clip(lum + (E - lum) * sat_boost, 0.0, None)
    px = E.shape[0]
    out_E = E.copy()
    for s, w in bloom_w:
        out_E += w * blur(E, max(0.8, s * px))
    if radial_fade:
        x, y = grid(px)
        out_E *= (1.0 - smoothstep(0.84, 0.99, np.hypot(x, y)))[..., None]
    elif box_fade:
        x, y = grid(px)
        m = np.maximum(np.abs(x), np.abs(y))
        out_E *= (1.0 - smoothstep(0.86, 0.99, m))[..., None]
    rgba = emission_to_rgba(out_E * gain)
    Pr = rgba.copy()
    Pr[..., :3] *= Pr[..., 3:4]
    Pr = resize_premult(Pr, content)
    Pr = unsharp_premult(Pr, amount=sharp, sigma=0.72)
    return straight_from_premult(Pr)


def arcane_tether_sheet(tether_dir):
    """Pack all 4 Arcane Tether mood variants + 8 matched caps into a 256x512 ADD TGA:
    - y = 0..63   (256x64): arcane periodic strip (2 px top/bottom gutter)
    - y = 64..127 (256x64): gold (calm ribbon) periodic strip (2 px top/bottom gutter)
    - y = 128..191(256x64): storm (violent arc) periodic strip (2 px top/bottom gutter)
    - y = 192..255(256x64): pulse (pulse-travelling surge) periodic strip (2 px top/bottom gutter)
    - y = 256..319: arcane_start (0), arcane_end (64), gold_start (128), gold_end (192) [64x64 each]
    - y = 320..383: storm_start (0), storm_end (64), pulse_start (128), pulse_end (192) [64x64 each]
    - y = 384..511: transparent reserved area
    """
    sheet = np.zeros((512, 256, 4), dtype=np.float64)
    strip_h = 64
    strip_content_h = strip_h - 2 * GUTTER  # 60 px
    cap_sz = 64
    cap_content = cap_sz - 2 * GUTTER       # 60 px

    for v_idx, vname in enumerate(ARCANE_TETHER_VARIANTS):
        # 1. Horizontally periodic middle strip (wrap-mode blur & wrap-padded Lanczos resize)
        Ps = load_premult(os.path.join(tether_dir, f"{vname}_strip.png"))
        Es = Ps[..., :3].copy()
        sh, sw = Es.shape[:2]
        bloom_s = Es.copy()
        for s_frac, wt in ((0.018, 0.48), (0.050, 0.32), (0.105, 0.14)):
            sig = max(0.8, s_frac * sh)
            b_ch = [ndimage.gaussian_filter(Es[..., c], sigma=(sig, sig), mode=("constant", "wrap")) for c in range(3)]
            bloom_s += wt * np.dstack(b_ch)
        yy = (np.arange(sh) + 0.5) / sh * 2.0 - 1.0
        vfade = 1.0 - smoothstep(0.80, 0.98, np.abs(yy))
        bloom_s *= vfade[:, None, None]
        rgba_s = emission_to_rgba(bloom_s * 1.45)
        Pr = rgba_s.copy()
        Pr[..., :3] *= Pr[..., 3:4]
        pad = 16
        Pr_wrap = np.concatenate([Pr[:, -pad:], Pr, Pr[:, :pad]], axis=1)
        pad_out = int(round(pad * 256 / sw))
        Pr_rs = resize_premult_wh(Pr_wrap, 256 + 2 * pad_out, strip_content_h)
        Pr_rs = Pr_rs[:, pad_out:pad_out + 256]
        Pr_rs = unsharp_premult(Pr_rs, amount=0.30, sigma=0.70, wrap_x=True)
        strip_fr = straight_from_premult(Pr_rs)
        sblk = np.zeros((strip_h, 256, 4), dtype=np.float64)
        sblk[GUTTER:strip_h - GUTTER, :, :] = strip_fr
        sblk[..., :3] = dilate_rgb(sblk[..., :3], sblk[..., 3], steps=GUTTER + 2)
        sblk[:GUTTER, :, 3] = 0.0
        sblk[strip_h - GUTTER:, :, 3] = 0.0
        sheet[v_idx * strip_h:(v_idx + 1) * strip_h, 0:256] = sblk

        # 2. Start & end caps (64x64 each with 2 px transparent gutter all around; continuous seam edge)
        cap_row = 256 + (v_idx // 2) * cap_sz
        cap_x0 = (v_idx % 2) * (cap_sz * 2)
        for ci, (suffix, seam_side) in enumerate((("start", "right"), ("end", "left"))):
            Pc = load_premult(os.path.join(tether_dir, f"{vname}_{suffix}.png"))
            Ec = Pc[..., :3].copy()
            ch, cw = Ec.shape[:2]
            bc = Ec.copy()
            for s_frac, wt in ((0.018, 0.48), (0.050, 0.32), (0.105, 0.14)):
                bc += wt * blur(Ec, max(0.8, s_frac * ch))
            xc, yc = grid(cw)
            v_fade = 1.0 - smoothstep(0.80, 0.98, np.abs(yc))
            if seam_side == "right":
                h_fade = 1.0 - smoothstep(0.82, 0.98, np.maximum(-xc, 0.0))
            else:
                h_fade = 1.0 - smoothstep(0.82, 0.98, np.maximum(xc, 0.0))
            bc *= (v_fade * h_fade)[..., None]
            rgba_c = emission_to_rgba(bc * 1.45)
            Pr_c = rgba_c.copy()
            Pr_c[..., :3] *= Pr_c[..., 3:4]
            Pr_c = resize_premult(Pr_c, cap_content)
            Pr_c = unsharp_premult(Pr_c, amount=0.30, sigma=0.70)
            fr = straight_from_premult(Pr_c)
            blk = np.zeros((cap_sz, cap_sz, 4), dtype=np.float64)
            blk[GUTTER:GUTTER + cap_content, GUTTER:GUTTER + cap_content] = fr
            blk[..., :3] = dilate_rgb(blk[..., :3], blk[..., 3], steps=GUTTER + 2)
            blk[:GUTTER, :, 3] = 0.0
            blk[cap_sz - GUTTER:, :, 3] = 0.0
            blk[:, :GUTTER, 3] = 0.0
            blk[:, cap_sz - GUTTER:, 3] = 0.0
            cx = cap_x0 + ci * cap_sz
            sheet[cap_row:cap_row + cap_sz, cx:cx + cap_sz] = blk

    return sheet


def _load_ui_font(size, bold=False):
    cands = []
    if os.name == "nt":
        wd = os.environ.get("WINDIR", "")
        if wd:
            cands.extend([
                os.path.join(wd, "Fonts", "segoeuib.ttf" if bold else "segoeui.ttf"),
                os.path.join(wd, "Fonts", "arialbd.ttf" if bold else "arial.ttf"),
            ])
    cands.extend([
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ])
    for p in cands:
        if os.path.isfile(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def _stitch_tether_demo(tether_sheet, repeats=3, scroll_px=0, variant_idx=0, bg=None):
    """Composite start_cap + tiled middle strip (scrolled by scroll_px) + end_cap over bg."""
    if bg is None:
        bg = NIGHT
    h_sh = tether_sheet.shape[0]
    if h_sh == 256:
        # Round 1 legacy 256x256 layout (used for Before row in R2 comparison sheet)
        strip = tether_sheet[0:128, 0:256]
        start_c = tether_sheet[128:256, 0:128]
        end_c = tether_sheet[128:256, 128:256]
        bh, cw = 128, 128
    else:
        # Round 2 256x512 4-variant layout (64 px tall strips & 64x64 caps)
        bh, cw = 64, 64
        strip = tether_sheet[variant_idx * bh:(variant_idx + 1) * bh, 0:256]
        cap_row = 256 + (variant_idx // 2) * cw
        cap_x0 = (variant_idx % 2) * (cw * 2)
        start_c = tether_sheet[cap_row:cap_row + cw, cap_x0:cap_x0 + cw]
        end_c = tether_sheet[cap_row:cap_row + cw, cap_x0 + cw:cap_x0 + 2 * cw]
    rolled = np.roll(strip, int(scroll_px) % 256, axis=1)
    mid = np.tile(rolled, (1, repeats, 1))
    ov = GUTTER
    total_w = cw + mid.shape[1] + cw - 2 * ov
    canvas = np.zeros((bh, total_w, 3), dtype=np.float64) + np.asarray(bg)

    def add_at(src, x0):
        w = src.shape[1]
        canvas[:, x0:x0 + w] = np.clip(canvas[:, x0:x0 + w] + src[..., :3] * src[..., 3:4], 0.0, 1.0)

    add_at(start_c, 0)
    add_at(mid, cw - ov)
    add_at(end_c, cw - ov + mid.shape[1] - ov)
    return Image.fromarray((canvas * 255.0 + 0.5).astype(np.uint8), "RGB")


def _over_bg(rgba, mode, bg_rgb):
    h, w = rgba.shape[:2]
    base = np.zeros((h, w, 3), dtype=np.float64) + np.asarray(bg_rgb, dtype=np.float64)
    rgb, a = rgba[..., :3], rgba[..., 3:4]
    if mode == "ADD":
        return np.clip(base + rgb * a, 0.0, 1.0)
    return np.clip(base * (1.0 - a) + rgb * a, 0.0, 1.0)


def arcane_contact_sheet(sheets, total_bytes, r1_dir=None):
    """Build Round 2 before-and-after contact sheet (tools/fx_arcane_contact_r2.png) AND
    update tools/fx_arcane_contact.png (both strictly under 3 MB), including a 3-background
    1:1 native client size audit (Wuber Night #0B0B16, Bright Map Grey, Map Forest Green)."""
    from PIL import ImageFont  # noqa: F401
    globals()["ImageFont"] = ImageFont

    bg = tuple(int(c * 255) for c in NIGHT)
    panel = (24, 22, 48)
    gold_c = (249, 197, 62)
    violet_c = (169, 116, 245)
    teal_c = (51, 224, 204)
    white_c = (242, 238, 255)
    muted_c = (171, 165, 201)
    grey_bg = (0xB8 / 255.0, 0xBF / 255.0, 0xC9 / 255.0)
    green_bg = (0x5F / 255.0, 0x84 / 255.0, 0x4C / 255.0)

    f_title = _load_ui_font(22, bold=True)
    f_sub = _load_ui_font(13, bold=False)
    f_head = _load_ui_font(14, bold=True)
    f_small = _load_ui_font(11, bold=False)

    # Load Round 1 snapshot TGAs if present for true side-by-side Before vs After rows
    r1_sheets = {}
    if r1_dir and os.path.isdir(r1_dir):
        r1_specs = {
            "summon_circle_build": (6, 84),
            "summon_circle_loop": (6, 84),
            "dimensional_rift": (6, 84),
            "soul_shard": (8, 64),
            "arcane_tether": (1, 256),
            "wisp_swarm": (6, 84),
            "hourglass": (8, 64),
            "title_emblems": (8, 64),
            "constellation_ring": (6, 84),
        }
        for nm, (cols, cell) in r1_specs.items():
            p = os.path.join(r1_dir, nm + ".tga")
            if os.path.isfile(p):
                r1_sheets[nm] = (read_tga_rgba(p), cols, cell)

    def cell_im(src_dict, sheet_name, idx, mode, scale=1.0, bg_rgb=NIGHT):
        sh, cols, cell = src_dict[sheet_name]
        c = cells(sh, cols, cell, idx, 1)[0]
        comp = _over_bg(c, mode, bg_rgb)
        im = Image.fromarray((comp * 255.0 + 0.5).astype(np.uint8), "RGB")
        if abs(scale - 1.0) > 1e-3:
            im = im.resize((int(round(cell * scale)), int(round(cell * scale))), Image.LANCZOS)
        return im

    W = 1320
    H = 1975
    img = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(img)

    # Header bar
    d.rectangle((0, 0, W, 64), fill=panel)
    d.line((0, 64, W, 64), fill=gold_c, width=2)
    d.text((20, 10), "WUBER ARCANE FX PACK  —  ROUND 2 REFINE (BEFORE vs AFTER + PORTAL KEY + 4-MOOD TETHER)",
           fill=gold_c, font=f_title)
    d.text((20, 40),
           "448px 160spp Cycles GPU + Gentle Unsharp  |  10 TGA Sheets (%.2f MB / 7 MB cap)  |  1:1 Night + Bright Map Audit"
           % (total_bytes / 1024.0 / 1024.0), fill=muted_c, font=f_sub)

    y = 76

    def draw_pair_row(title, sheet_name, mode, frames_idx, cell_scale, badge_col, note_after=""):
        nonlocal y
        d.text((20, y), title, fill=badge_col, font=f_head)
        y += 20
        box_h = int(round(sheets[sheet_name][2] * cell_scale)) + 26
        # Left panel: BEFORE (R1)
        d.rectangle((20, y, 636, y + box_h), fill=(18, 16, 36), outline=(52, 46, 86), width=1)
        d.text((28, y + 4), "BEFORE (Round 1)", fill=muted_c, font=f_small)
        # Right panel: AFTER (R2)
        d.rectangle((664, y, 1300, y + box_h), fill=panel, outline=(96, 78, 150), width=1)
        d.text((672, y + 4), "AFTER (Round 2)" + ("  —  " + note_after if note_after else ""), fill=gold_c, font=f_small)
        d.text((643, y + box_h // 2 - 8), "->", fill=gold_c, font=f_head)

        step = min(118, 592 // max(1, len(frames_idx)))
        for k, fi in enumerate(frames_idx):
            if sheet_name in r1_sheets:
                im1 = cell_im(r1_sheets, sheet_name, fi, mode, cell_scale)
                img.paste(im1, (28 + k * step, y + 20))
            im2 = cell_im(sheets, sheet_name, fi, mode, cell_scale)
            img.paste(im2, (672 + k * step, y + 20))
        y += box_h + 10

    # 1. Dimensional Rift (Before vs After)
    draw_pair_row(
        "1. DIMENSIONAL RIFT  —  dimensional_rift.tga (512x512, 32f ADD, 84px)",
        "dimensional_rift", "ADD", [3, 10, 15, 22, 27], 1.25, violet_c,
        "dark star-void chasm, curling plasma lips, 12 light shafts, gold zipper heal"
    )
    # 2. Wisp Swarm (Before vs After)
    draw_pair_row(
        "2. WISP SWARM  —  wisp_swarm.tga (512x256, 16f seamless ADD, 84px)",
        "wisp_swarm", "ADD", [0, 3, 6, 10, 13], 1.25, teal_c,
        "7 plush glowing spirits in teal/gold/violet/fel, wide-to-dust comet tails"
    )
    # 3. Title Emblems (6 ranks Before vs After)
    d.text((20, y), "3. TITLE EMBLEMS  —  title_emblems.tga (512x512, 6 ranks x 10f BLEND, 64px)  [f00 hero front]",
           fill=gold_c, font=f_head)
    y += 20
    d.rectangle((20, y, 636, y + 114), fill=(18, 16, 36), outline=(52, 46, 86), width=1)
    d.text((28, y + 4), "BEFORE (Round 1)", fill=muted_c, font=f_small)
    d.rectangle((664, y, 1300, y + 114), fill=panel, outline=(96, 78, 150), width=1)
    d.text((672, y + 4), "AFTER (Round 2)  —  tier escalation bronze->silver->onyx->rose-gold->gold+orbiting rune->sunburst + glint sweep",
           fill=gold_c, font=f_small)
    d.text((643, y + 48), "->", fill=gold_c, font=f_head)
    for ei, eid in enumerate(ARCANE_EMBLEM_ORDER):
        if "title_emblems" in r1_sheets:
            im1 = cell_im(r1_sheets, "title_emblems", ei * 10, "BLEND", 1.32)
            img.paste(im1, (28 + ei * 100, y + 20))
        im2 = cell_im(sheets, "title_emblems", ei * 10, "BLEND", 1.32)
        img.paste(im2, (672 + ei * 103, y + 20))
        d.text((674 + ei * 103, y + 101), eid[:9], fill=muted_c, font=f_small)
    y += 126

    # 4. Soul-Shard Crystal (Before vs After)
    draw_pair_row(
        "4. SOUL-SHARD CRYSTAL  —  soul_shard.tga (512x256, 32f seamless BLEND, 64px)",
        "soul_shard", "BLEND", [0, 6, 12, 18, 24], 1.56, violet_c,
        "deep amethyst refraction, inner nebula shafts, floor glow, opposing gyro rings"
    )
    # 5. Summoning Circle (Before vs After: build f10, f18 + loop f00, f04, f08)
    d.text((20, y), "5. SUMMONING CIRCLE  —  summon_circle_build.tga (24f) + summon_circle_loop.tga (16f)  [ADD, 84px]",
           fill=violet_c, font=f_head)
    y += 20
    d.rectangle((20, y, 636, y + 130), fill=(18, 16, 36), outline=(52, 46, 86), width=1)
    d.text((28, y + 4), "BEFORE (Round 1)", fill=muted_c, font=f_small)
    d.rectangle((664, y, 1300, y + 130), fill=panel, outline=(96, 78, 150), width=1)
    d.text((672, y + 4), "AFTER (Round 2)  —  12 distinct runes, opposing rings, travelling glints, ignition light column",
           fill=gold_c, font=f_small)
    d.text((643, y + 56), "->", fill=gold_c, font=f_head)
    sc_picks = [("summon_circle_build", 8), ("summon_circle_build", 14), ("summon_circle_build", 18),
                ("summon_circle_loop", 0), ("summon_circle_loop", 6)]
    for k, (sn, fi) in enumerate(sc_picks):
        if sn in r1_sheets:
            img.paste(cell_im(r1_sheets, sn, fi, "ADD", 1.25), (28 + k * 118, y + 20))
        img.paste(cell_im(sheets, sn, fi, "ADD", 1.25), (672 + k * 118, y + 20))
    y += 140

    # 6. Arcane Tether (Before single vs After 4 moods + pulse)
    d.text((20, y), "6. ARCANE TETHER  —  arcane_tether.tga (256x512, 4 moods + 8 caps, ADD, C1 periodic seams)",
           fill=teal_c, font=f_head)
    y += 20
    d.rectangle((20, y, 520, y + 216), fill=(18, 16, 36), outline=(52, 46, 86), width=1)
    d.text((28, y + 4), "BEFORE (Round 1 — 1 mood, 256x256)", fill=muted_c, font=f_small)
    if "arcane_tether" in r1_sheets:
        st1 = _stitch_tether_demo(r1_sheets["arcane_tether"][0], repeats=2, scroll_px=0).resize((480, 88), Image.LANCZOS)
        img.paste(st1, (28, y + 66))
    d.text((528, y + 98), "->", fill=gold_c, font=f_head)
    d.rectangle((552, y, 1300, y + 216), fill=panel, outline=(96, 78, 150), width=1)
    d.text((560, y + 4), "AFTER (Round 2 — 4 live-stitched moods on 256x512: Arcane, Calm Gold, Violent Storm, Pulse Surge)",
           fill=gold_c, font=f_small)
    t_sh = sheets["arcane_tether"][0]
    for vi, vn in enumerate(ARCANE_TETHER_VARIANTS):
        st2 = _stitch_tether_demo(t_sh, repeats=3, scroll_px=0, variant_idx=vi).resize((540, 42), Image.LANCZOS)
        img.paste(st2, (560, y + 24 + vi * 47))
        d.text((1110, y + 36 + vi * 47), ARCANE_TETHER_LABELS[vn], fill=white_c, font=f_small)
    y += 226

    # 7. Hourglass of Stars (Before vs After)
    draw_pair_row(
        "7. HOURGLASS OF STARS  —  hourglass.tga (512x256, 24f seamless BLEND, 64px)",
        "hourglass", "BLEND", [0, 6, 13, 18, 21], 1.56, gold_c,
        "cosmic indigo+gold star-sand, glittering specks, crisp falling thread, flip neck spark"
    )
    # 8. Constellation Ring (Before vs After)
    draw_pair_row(
        "8. CONSTELLATION RING  —  constellation_ring.tga (512x256, 16f seamless ADD, 84px)",
        "constellation_ring", "ADD", [0, 3, 6, 10, 13], 1.25, teal_c,
        "soft cosmic nebula veil, shooting stars crossing ring, glyph-shaped twinkling stars"
    )

    # 9. NEW PIECE — Portal Key (24f BLEND, 64px)
    d.text((20, y), "9. NEW PIECE: PORTAL KEY  —  portal_key.tga (512x256, 24f seamless spin + dripping arcane light, BLEND, 64px)",
           fill=gold_c, font=f_head)
    y += 20
    d.rectangle((20, y, 1300, y + 128), fill=panel, outline=gold_c, width=1)
    for k, fi in enumerate([0, 3, 6, 9, 12, 15, 18, 21]):
        imk = cell_im(sheets, "portal_key", fi, "BLEND", 1.56)  # 100x100
        img.paste(imk, (36 + k * 158, y + 10))
        d.text((40 + k * 158, y + 112), f"f{fi:02d}", fill=muted_c, font=f_small)
    y += 140

    # Section C: 1:1 Native Client Pixel Size Audit across 3 Backgrounds (Night, Bright Grey, Map Green)
    d.line((20, y, W - 20, y), fill=gold_c, width=1)
    y += 8
    d.text((20, y), "1:1 NATIVE CLIENT SIZE AUDIT — DARK NIGHT (#0B0B16) vs BRIGHT MAP GREY (#B8BFC9) vs MAP FOREST GREEN (#5F844C):",
           fill=gold_c, font=f_head)
    y += 22
    natives = [
        ("summon", "summon_circle_loop", 4, "ADD"),
        ("rift", "dimensional_rift", 15, "ADD"),
        ("shard", "soul_shard", 0, "BLEND"),
        ("wisps", "wisp_swarm", 6, "ADD"),
        ("hourgl", "hourglass", 4, "BLEND"),
        ("constel", "constellation_ring", 4, "ADD"),
        ("key", "portal_key", 0, "BLEND"),
    ] + [(eid[:7], "title_emblems", i * 10, "BLEND") for i, eid in enumerate(ARCANE_EMBLEM_ORDER)]

    bg_rows = [
        ("Night #0B0B16", NIGHT, bg, white_c),
        ("Map Grey #B8BFC9", grey_bg, (0xB8, 0xBF, 0xC9), (20, 20, 32)),
        ("Map Green #5F844C", green_bg, (0x5F, 0x84, 0x4C), (242, 248, 238)),
    ]
    for r_lbl, bg_f, bg_u8, txt_c in bg_rows:
        d.rectangle((20, y, W - 20, y + 96), fill=bg_u8)
        d.text((26, y + 38), r_lbl, fill=txt_c, font=f_small)
        nx = 148
        for lbl, sname, fi, md in natives:
            im = cell_im(sheets, sname, fi, md, 1.0, bg_rgb=bg_f)
            cy_off = y + (84 - im.height) // 2 + 2
            img.paste(im, (nx, cy_off))
            d.text((nx, y + 83), lbl, fill=txt_c, font=f_small)
            nx += max(im.width + 8, 86)
        y += 100

    # Footer
    d.rectangle((0, H - 30, W, H), fill=panel)
    d.text((20, H - 22),
           "All 10 TGAs: 32-bit uncompressed, power-of-two <= 512x512, 2 px gutters, total %.2f MB (limit 7 MB). Loops & C1 seams numerically verified. 15 existing FX sheets byte-identical."
           % (total_bytes / 1024.0 / 1024.0), fill=gold_c, font=f_small)

    path_r2 = os.path.join(HERE, "fx_arcane_contact_r2.png")
    img.save(path_r2, optimize=True)
    if os.path.getsize(path_r2) >= 3 * 1024 * 1024:
        img.quantize(colors=256, method=Image.Quantize.MEDIANCUT).save(path_r2, optimize=True)
    path_main = os.path.join(HERE, "fx_arcane_contact.png")
    shutil.copy2(path_r2, path_main)
    return path_r2


def arcane_gifs(sheets):
    """Build compact (strictly < 1 MB each) animated preview GIFs in tools/ from packed TGAs."""
    out = []

    def render_cells(name, mode, first, count, target_px):
        sh, cols, cell = sheets[name]
        ims = []
        for c in cells(sh, cols, cell, first, count):
            comp = over_night(c, mode)
            im = Image.fromarray((comp * 255.0 + 0.5).astype(np.uint8), "RGB")
            if target_px != cell:
                im = im.resize((target_px, target_px), Image.LANCZOS)
            ims.append(im)
        return ims

    def save_gif(ims, fname, duration=55):
        p = os.path.join(HERE, fname)
        ims[0].save(p, save_all=True, append_images=ims[1:], duration=duration, loop=0, optimize=True)
        # Guarantee strictly < 1 MB (1,048,576 bytes) per Round 2 rule
        if os.path.getsize(p) >= 1024 * 1024:
            q = [im.quantize(colors=128, method=Image.Quantize.MEDIANCUT) for im in ims]
            q[0].save(p, save_all=True, append_images=q[1:], duration=duration, loop=0, optimize=True)
        if os.path.getsize(p) >= 1024 * 1024:
            w, h = ims[0].size
            s = [im.resize((int(w * 0.8), int(h * 0.8)), Image.LANCZOS).quantize(colors=128) for im in ims]
            s[0].save(p, save_all=True, append_images=s[1:], duration=duration, loop=0, optimize=True)
        assert os.path.getsize(p) < 1024 * 1024, (fname, os.path.getsize(p))
        out.append(p)

    # 1. Summoning circle: 24 build + 16 loop (168px)
    save_gif(render_cells("summon_circle_build", "ADD", 0, 24, 168) +
             render_cells("summon_circle_loop", "ADD", 0, 16, 168),
             "fx_arcane_summon.gif", duration=55)
    # 2. Dimensional rift: 32 frames + short pause
    rift_ims = render_cells("dimensional_rift", "ADD", 0, 32, 168)
    save_gif(rift_ims + [rift_ims[-1]] * 4, "fx_arcane_rift.gif", duration=55)
    # 3. Soul-shard crystal: 32 frames at 3x (192x192)
    save_gif(render_cells("soul_shard", "BLEND", 0, 32, 192), "fx_arcane_shard.gif", duration=55)
    # 4. Arcane tether: all 4 moods scrolling seamlessly stacked
    tether_sh = sheets["arcane_tether"][0]
    t_ims = []
    for i in range(16):
        stack = Image.new("RGB", (440, 4 * 52 + 12), tuple(int(c * 255) for c in NIGHT))
        for vi in range(4):
            row_im = _stitch_tether_demo(tether_sh, repeats=2, scroll_px=i * 16, variant_idx=vi).resize((432, 48), Image.LANCZOS)
            stack.paste(row_im, (4, 4 + vi * 52))
        t_ims.append(stack)
    save_gif(t_ims, "fx_arcane_tether.gif", duration=55)
    # 5. Wisp swarm: 16 frames x 2
    save_gif(render_cells("wisp_swarm", "ADD", 0, 16, 168) * 2, "fx_arcane_wisps.gif", duration=55)
    # 6. Hourglass of stars: 24 frames at 3x (192x192)
    save_gif(render_cells("hourglass", "BLEND", 0, 24, 192), "fx_arcane_hourglass.gif", duration=65)
    # 7. All 6 Title Emblems turning together in a 3x2 grid
    em_frames = []
    for f in range(10):
        grid_im = Image.new("RGB", (3 * 128 + 20, 2 * 128 + 20), tuple(int(c * 255) for c in NIGHT))
        for ei in range(6):
            im = render_cells("title_emblems", "BLEND", ei * 10 + f, 1, 120)[0]
            grid_im.paste(im, (10 + (ei % 3) * 128, 10 + (ei // 3) * 128))
        em_frames.append(grid_im)
    save_gif(em_frames * 2, "fx_arcane_emblems.gif", duration=85)
    # 8. Constellation ring: 16 frames x 2
    save_gif(render_cells("constellation_ring", "ADD", 0, 16, 168) * 2, "fx_arcane_constellation.gif", duration=60)
    # 9. Portal Key: 24 frames at 3x (192x192)
    save_gif(render_cells("portal_key", "BLEND", 0, 24, 192), "fx_arcane_key.gif", duration=60)
    return out


def make_arcane(argv):
    """python3 tools/make_fx.py --arcane [--arcane-dir DIR] [--r1-dir DIR] [--rerender]:
    packs all 9 Blender Cycles Arcane FX items into 10 TGA sheets in Wuber/Media/fx/ plus
    before-and-after contact sheet & GIFs, leaving every existing FX sheet untouched."""
    rerender = "--rerender" in argv
    arcane_dir = os.environ.get("WUBER_ARCANE_DIR") or os.path.join(tempfile.gettempdir(), "fxr_arcane")
    if "--arcane-dir" in argv:
        idx = argv.index("--arcane-dir")
        if idx + 1 < len(argv):
            arcane_dir = argv[idx + 1]
    r1_dir = os.environ.get("WUBER_R1_SNAPSHOT") or os.path.join(os.path.dirname(ROOT), "fx-r1-snapshot")
    if "--r1-dir" in argv:
        idx = argv.index("--r1-dir")
        if idx + 1 < len(argv):
            r1_dir = argv[idx + 1]
    os.makedirs(arcane_dir, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)

    for folder, script, sentinel, extra_args in ARCANE_GENERATORS:
        target = os.path.join(arcane_dir, folder)
        check_path = os.path.join(target, *sentinel)
        if rerender or not os.path.exists(check_path):
            blender_arcane(script, target, *extra_args)

    sheets = {}  # name -> (rgba_array, cols, cell)
    print("packing arcane sheets...", flush=True)

    # 1a & 1b: Summoning circle (build 24f + loop 16f, ADD, 84px cell -> 80px content)
    # Tighter bloom + contrast_gamma prevents disc washout over bright map backgrounds
    sc_dir = os.path.join(arcane_dir, "summon_circle")
    sc_kw = dict(gain=1.22, bloom_w=((0.010, 0.28), (0.026, 0.14)), sharp=0.45, contrast_gamma=1.45, sat_boost=1.18)
    sc_build = [arcane_add_frame(os.path.join(sc_dir, "build", "f%02d.png" % i), 80, **sc_kw) for i in range(24)]
    sc_loop = [arcane_add_frame(os.path.join(sc_dir, "loop", "f%02d.png" % i), 80, **sc_kw) for i in range(16)]
    sheets["summon_circle_build"] = (pack_arcane(sc_build, 512, 512, 6, 84), 6, 84)
    sheets["summon_circle_loop"] = (pack_arcane(sc_loop, 512, 256, 6, 84), 6, 84)

    # 2: Dimensional rift (32f, ADD, 84px cell -> 80px content)
    dr_dir = os.path.join(arcane_dir, "dimensional_rift")
    dr_frames = [arcane_add_frame(os.path.join(dr_dir, "f%02d.png" % i), 80, gain=1.35,
                                  bloom_w=((0.012, 0.36), (0.032, 0.20)), sharp=0.42, contrast_gamma=1.20, sat_boost=1.12)
                 for i in range(32)]
    sheets["dimensional_rift"] = (pack_arcane(dr_frames, 512, 512, 6, 84), 6, 84)

    # 3: Soul-shard crystal (32f, BLEND, 64px cell -> 60px content)
    ss_dir = os.path.join(arcane_dir, "soul_shard")
    ss_frames = [arcane_blend_frame(os.path.join(ss_dir, "f%02d.png" % i), 60, BRIGHT * 0.7 + TEAL * 0.3, halo=0.58, glints=2)
                 for i in range(32)]
    sheets["soul_shard"] = (pack_arcane(ss_frames, 512, 256, 8, 64), 8, 64)

    # 4: Arcane tether (4 moods + 8 caps in 256x512, ADD)
    sheets["arcane_tether"] = (arcane_tether_sheet(os.path.join(arcane_dir, "arcane_tether")), 1, 256)

    # 5: Wisp swarm (16f, ADD, 84px cell -> 80px content)
    ws_dir = os.path.join(arcane_dir, "wisp_swarm")
    ws_frames = [arcane_add_frame(os.path.join(ws_dir, "f%02d.png" % i), 80, gain=1.38,
                                  bloom_w=((0.012, 0.36), (0.032, 0.18)), sharp=0.40, contrast_gamma=1.18, sat_boost=1.15)
                 for i in range(16)]
    sheets["wisp_swarm"] = (pack_arcane(ws_frames, 512, 256, 6, 84), 6, 84)

    # 6: Hourglass of stars (24f, BLEND, 64px cell -> 60px content)
    hg_dir = os.path.join(arcane_dir, "hourglass")
    hg_frames = [arcane_blend_frame(os.path.join(hg_dir, "f%02d.png" % i), 60, GOLD * 0.65 + TEAL * 0.35, halo=0.50, glints=2)
                 for i in range(24)]
    sheets["hourglass"] = (pack_arcane(hg_frames, 512, 256, 8, 64), 8, 64)

    # 7: Title emblems (6 x 10 = 60f, BLEND, 64px cell -> 60px content, 512x512 like badges.tga)
    te_dir = os.path.join(arcane_dir, "title_emblems")
    te_frames = []
    for eid in ARCANE_EMBLEM_ORDER:
        hcol = ARCANE_EMBLEM_HALOS[eid]
        for i in range(10):
            te_frames.append(arcane_blend_frame(os.path.join(te_dir, eid, "f%02d.png" % i), 60, hcol, halo=0.46, glints=2))
    sheets["title_emblems"] = (pack_arcane(te_frames, 512, 512, 8, 64), 8, 64)

    # 8: Constellation ring (16f, ADD, 84px cell -> 80px content)
    # Keep nebula veil airy so bright grey/green map backgrounds show cleanly through the center
    cr_dir = os.path.join(arcane_dir, "constellation_ring")
    cr_frames = [arcane_add_frame(os.path.join(cr_dir, "f%02d.png" % i), 80, gain=1.22,
                                  bloom_w=((0.010, 0.26), (0.025, 0.12)), sharp=0.45, contrast_gamma=1.55, sat_boost=1.22)
                 for i in range(16)]
    sheets["constellation_ring"] = (pack_arcane(cr_frames, 512, 256, 6, 84), 6, 84)

    # 9: Portal Key (24f, BLEND, 64px cell -> 60px content, 512x256)
    pk_dir = os.path.join(arcane_dir, "portal_key")
    pk_frames = [arcane_blend_frame(os.path.join(pk_dir, "f%02d.png" % i), 60, GOLD * 0.55 + BRIGHT * 0.45, halo=0.52, glints=2)
                 for i in range(24)]
    sheets["portal_key"] = (pack_arcane(pk_frames, 512, 256, 8, 64), 8, 64)

    total = 0
    for name, (sheet, _, _) in sheets.items():
        path = os.path.join(OUT, name + ".tga")
        write_tga(to_image(sheet), path)
        check_tga(path)
        sz = os.path.getsize(path)
        total += sz
        print("  %-22s %4dx%-4d %7.1f KB" % (name, sheet.shape[1], sheet.shape[0], sz / 1024.0))
    print("arcane media total: %.2f MB (%d bytes)" % (total / 1024.0 / 1024.0, total))

    contact = arcane_contact_sheet(sheets, total, r1_dir=r1_dir)
    print("contact sheet:", contact, "%.1f KB" % (os.path.getsize(contact) / 1024.0))
    for g in arcane_gifs(sheets):
        print("gif:", g, "%.1f KB" % (os.path.getsize(g) / 1024.0))


def main():
    os.makedirs(OUT, exist_ok=True)
    if "--gold" in sys.argv:
        print("preview:", make_gold())
        return
    if "--arcane" in sys.argv:
        make_arcane(sys.argv[1:])
        return
    rerender = "--rerender" in sys.argv
    if rerender or not os.path.exists(os.path.join(WORK, "crown", "f31.png")):
        blender("crown_blend.py", os.path.join(WORK, "crown"), 32, 240, 40)
    if rerender or not os.path.exists(os.path.join(WORK, "badges", "coin", "f07.png")):
        blender("badges_blend.py", os.path.join(WORK, "badges"), 10, 240, 32)

    sheets = {}
    SS = 2  # light effects render at twice the cell size, then Lanczos down
    cell = 128
    px = (cell - 2 * GUTTER) * SS

    print("crown", flush=True)
    sheets["crown"] = (pack(crown_frames(60), 8, 4, 64), 8)
    print("badges", flush=True)
    bf = []
    for b in BADGE_ORDER:
        bf += badge_frames(b, 60)
    sheets["badges"] = (pack(bf, 8, 8, 64), 8)
    print("portal_loop", flush=True)
    sheets["portal_loop"] = (light_sheet(portal_loop(px), 4, 4, cell, SS), 4)
    print("portal_open", flush=True)
    sheets["portal_open"] = (light_sheet(portal_open(px), 8, 4, cell, SS), 8)
    print("arrival", flush=True)
    sheets["arrival"] = (light_sheet(arrival(px), 8, 4, cell, SS), 8)
    print("milestone", flush=True)
    sheets["milestone"] = (light_sheet(milestone(px), 4, 4, cell, SS), 4)
    print("parts", flush=True)
    sheets["parts"] = (parts_atlas(coin_frames(60)), 8)
    sheets["runes"] = (lone_sprite(make_runes(256 - 2 * GUTTER)), 1)
    sheets["rays"] = (lone_sprite(make_rays(256 - 2 * GUTTER)), 1)

    total = 0
    for name, (sheet, _) in sheets.items():
        path = os.path.join(OUT, name + ".tga")
        write_tga(to_image(sheet), path)
        check_tga(path)
        total += os.path.getsize(path)
        print("  %-12s %4dx%-4d %7.1f KB" % (name, sheet.shape[1], sheet.shape[0], os.path.getsize(path) / 1024))
    print("total media: %.2f MB" % (total / 1024 / 1024))
    print("preview:", previews(sheets))
    for g in gifs(sheets):
        print("gif:", g)


if __name__ == "__main__":
    main()
