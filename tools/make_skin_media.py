#!/usr/bin/env python3
"""Procedural flat phone-style skin textures for Wuber Living Themes.

All textures are original geometric shapes generated with PIL + numpy:
  - 32-bit uncompressed RGBA TGA, bottom-up rows, power-of-2 dimensions.
  - White RGB (255,255,255) masks tint cleanly in Lua via SetVertexColor.
  - Full-colour RGBA material textures (mat_*.tga) and coin_burst_sheet.tga
    render distinct panel materials and big-moment FX directly.
  - Zero Blizzard art, zero external art.
  - Crisp at UI scales 0.64 and 1.15.

Usage:
    python tools/make_skin_media.py
    python tools/make_skin_media.py --preview docs/skin_media_preview.png
    python tools/make_skin_media.py mat_arcane_plasma mat_fel_flames
"""
import math
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Wuber", "Media", "skins")
SS = 4  # supersampling factor for crisp anti-aliased flat phone shapes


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


def white_rgba(alpha_arr):
    """Build a pure white RGBA Image from a float [0..1] or uint8 HxW alpha array."""
    if alpha_arr.dtype != np.uint8:
        a = np.clip(np.round(alpha_arr * 255.0), 0, 255).astype(np.uint8)
    else:
        a = alpha_arr
    h, w = a.shape
    rgb = np.full((h, w, 3), 255, dtype=np.uint8)
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def rgba_image(rgb_arr, alpha_arr):
    """Build a colour RGBA Image from float [0..1] RGB (HxWx3) and alpha (HxW)."""
    rgb = np.clip(np.round(rgb_arr * 255.0), 0, 255).astype(np.uint8)
    a = np.clip(np.round(alpha_arr * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def lerp_rgb(c0, c1, t):
    """Linearly interpolate between two RGB tuples (0..1) using float array t."""
    t_exp = np.clip(t, 0.0, 1.0)[..., None]
    a = np.array(c0, dtype=np.float64)[None, None, :]
    b = np.array(c1, dtype=np.float64)[None, None, :]
    return a * (1.0 - t_exp) + b * t_exp


def blend_over(dst_rgb, src_rgb, src_a):
    """Alpha-composite src_rgb with weight src_a over dst_rgb (all float 0..1)."""
    w = np.clip(src_a, 0.0, 1.0)[..., None]
    return dst_rgb * (1.0 - w) + src_rgb * w


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def verify_tga(name, img, out_dir=OUT):
    path = os.path.join(out_dir, name + ".tga")
    back = Image.open(path)
    back.load()
    assert back.format == "TGA", name
    assert back.mode == "RGBA", (name, back.mode)
    assert back.size == img.size, (name, back.size, img.size)
    assert pow2(back.size[0]) and pow2(back.size[1]), (name, back.size)
    with open(path, "rb") as f:
        head = f.read(18)
    assert head[2] == 2 and head[16] == 32, (name, "not uncompressed 32-bit TGA")
    diff = ImageChops.difference(back.convert("RGBA"), img.convert("RGBA")).getbbox()
    assert diff is None, (name, "pixels differ after reload", diff)
    lo, hi = back.getchannel("A").getextrema()
    assert hi > 0, (name, "empty alpha channel")
    return "%-22s %4dx%-4d alpha %3d..%3d  %7d bytes" % (
        name, back.size[0], back.size[1], lo, hi, os.path.getsize(path)
    )


def _fbm_periodic(size, freqs=(2, 4, 8, 16), seed=42):
    """Smooth seamless periodic noise via summed random-phase harmonics."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size].astype(np.float64) / float(size)
    tau = 2.0 * math.pi
    acc = np.zeros((size, size), dtype=np.float64)
    weight_sum = 0.0
    for idx, f in enumerate(freqs):
        w = 1.0 / (1.85 ** idx)
        p1, p2, p3, p4 = rng.uniform(0.0, tau, 4)
        layer = (
            np.sin(tau * f * x + p1) * np.cos(tau * f * y + p2)
            + 0.6 * np.sin(tau * f * (x + y) + p3)
            + 0.4 * np.cos(tau * f * (x - y) + p4)
        ) / 2.0
        acc += layer * w
        weight_sum += w
    n = acc / max(weight_sum, 1e-6)
    return 0.5 + 0.5 * np.clip(n, -1.0, 1.0)


def _dist_to_segment(px, py, x0, y0, x1, y1):
    """Vectorized Euclidean distance from grid (px, py) to line segment."""
    dx, dy = x1 - x0, y1 - y0
    denom = dx * dx + dy * dy
    if denom < 1e-9:
        return np.hypot(px - x0, py - y0)
    t = np.clip(((px - x0) * dx + (py - y0) * dy) / denom, 0.0, 1.0)
    return np.hypot(px - (x0 + t * dx), py - (y0 + t * dy))


# ---------------------------------------------------------------------------
# 1. Panel / Card Borders & Subtle Texture Overlays (White Tintable Masks)
# ---------------------------------------------------------------------------

def skin_border_glow():
    """128x128 9-slice rounded-rect border: crisp dual-rim hairline + strong outer glow.
    Corners are 0..0.25 and 0.75..1.0 (32 px each)."""
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    half = n * 0.5
    bx, by = 46.0, 46.0
    r = 14.0
    qx = np.abs(x - half) - (bx - r)
    qy = np.abs(y - half) - (by - r)
    outside = np.hypot(np.maximum(qx, 0.0), np.maximum(qy, 0.0))
    inside = np.minimum(np.maximum(qx, qy), 0.0)
    sd = outside + inside - r

    # Crisp 1.8px bright flat hairline right on the edge
    hairline = np.exp(-(sd / 1.25) ** 2) * 0.98
    # Stronger outer neon bloom
    outer_glow = np.where(sd >= 0.0, np.exp(-sd / 6.8) * 0.68, np.exp(sd / 4.4) * 0.36)
    # Crisp inner bevel highlight rim
    inner_rim = np.exp(-((sd + 2.4) / 1.15) ** 2) * 0.52
    # Subtle corner emphasis so rounded corners gleam cleanly
    corner_bias = smoothstep(26.0, 48.0, np.abs(x - half)) * smoothstep(26.0, 48.0, np.abs(y - half))
    corner_boost = 1.0 + 0.25 * corner_bias

    alpha = np.clip((np.maximum(hairline, outer_glow) + inner_rim * 0.42) * corner_boost, 0.0, 1.0)
    edge_fade = (
        smoothstep(0.0, 3.0, x) * smoothstep(0.0, 3.0, n - x)
        * smoothstep(0.0, 3.0, y) * smoothstep(0.0, 3.0, n - y)
    )
    return white_rgba(alpha * edge_fade)


def skin_grain():
    """128x128 seamlessly tileable ultra-subtle flat phone diagonal micro-grain."""
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    tau = 2.0 * math.pi
    stripes_a = 0.5 + 0.5 * np.sin(tau * (x * 8.0 + y * 8.0) / n)
    stripes_b = 0.5 + 0.5 * np.sin(tau * (x * 16.0 - y * 16.0) / n)
    grid_x = 0.5 + 0.5 * np.cos(tau * x * 16.0 / n)
    grid_y = 0.5 + 0.5 * np.cos(tau * y * 16.0 / n)
    micro_dot = (grid_x * grid_y) ** 4
    rng = np.random.default_rng(2026)
    noise = rng.uniform(0.0, 1.0, (n, n))
    val = 0.04 + 0.08 * stripes_a + 0.05 * stripes_b + 0.07 * micro_dot + 0.04 * noise
    return white_rgba(np.clip(val, 0.0, 1.0))


def skin_card_sheen():
    """128x128 top-edge specular gradient wash for elevated flat phone cards."""
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    ty = y / n
    tx = (x - n * 0.5) / (n * 0.5)
    top_line = np.exp(-((ty * n - 1.2) / 1.1) ** 2) * 0.88
    wash = ((1.0 - smoothstep(0.0, 0.62, ty)) ** 2.2) * 0.34
    cx_lift = 0.72 + 0.28 * (1.0 - np.clip(tx * tx, 0.0, 1.0))
    side_fade = smoothstep(0.0, 8.0, x) * smoothstep(0.0, 8.0, n - x)
    alpha = np.clip((top_line + wash) * cx_lift * side_fade, 0.0, 1.0)
    return white_rgba(alpha)


def glow_halo():
    """128x128 smooth radial glow halo (bright core + silky outer bloom)."""
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    r = np.hypot(x - n * 0.5, y - n * 0.5) / (n * 0.5)
    core = np.exp(-(r / 0.28) ** 2) * 0.75
    bloom = (np.clip(1.0 - r, 0.0, 1.0) ** 2.4) * 0.65
    rim_fade = 1.0 - smoothstep(0.86, 1.0, r)
    alpha = np.clip((core + bloom) * rim_fade, 0.0, 1.0)
    return white_rgba(alpha)


def cta_border_sweep():
    """128x64 3-slice pill outline glow for big Request / Go Open CTA button.
    Left/right caps are 0..0.25 and 0.75..1.0 (32 px each)."""
    w, h = 128, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float64) + 0.5
    cy = h * 0.5
    r = 21.0
    cx = np.clip(x, 32.0, 96.0)
    sd = np.hypot(x - cx, y - cy) - r
    # Razor crisp pill rim + richer dual-layer bloom + upper specular lip
    crisp = np.exp(-(sd / 1.35) ** 2) * 1.0
    halo = np.where(sd >= 0.0, np.exp(-sd / 5.4) * 0.68, np.exp(sd / 3.4) * 0.36)
    inner_lip = np.exp(-((sd + 2.2) / 1.1) ** 2) * 0.48
    top_lift = 0.85 + 0.22 * (1.0 - smoothstep(0.0, h * 0.65, y))
    edge_fade = (
        smoothstep(0.0, 2.5, x) * smoothstep(0.0, 2.5, w - x)
        * smoothstep(0.0, 2.5, y) * smoothstep(0.0, 2.5, h - y)
    )
    alpha = np.clip((np.maximum(crisp, halo) + inner_lip * 0.4) * top_lift * edge_fade, 0.0, 1.0)
    return white_rgba(alpha)


# ---------------------------------------------------------------------------
# 2. Liquid Fill Masks & Shimmer Sweep (White Tintable Masks)
# ---------------------------------------------------------------------------

def liquid_wave_mask():
    """256x64 horizontally seamless tileable bold wavy meniscus crest + foam band."""
    w, h = 256, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float64) + 0.5
    tau = 2.0 * math.pi
    u = x / w
    # Lively multi-harmonic seamless wave (tiles cleanly u=0..1)
    wave = (
        23.0
        + 8.5 * np.sin(tau * u * 2.0)
        + 3.6 * np.sin(tau * u * 4.0 + 1.05)
        + 1.6 * np.cos(tau * u * 6.0 - 0.7)
    )
    d = y - wave
    body = smoothstep(-1.5, 1.3, d)
    # Bright glossy double-crest highlight line
    crest = np.exp(-((d - 1.4) / 2.4) ** 2) * 0.72
    sub_foam = np.exp(-((d - 6.0) / 3.0) ** 2) * 0.28
    # Tiny crisp periodic specular bubbles just under the meniscus
    bubble_phase = 0.5 + 0.5 * np.sin(tau * u * 18.0 + 0.4)
    bubbles = np.exp(-((d - 9.5) / 2.6) ** 2) * (bubble_phase ** 6) * 0.35
    alpha = np.clip(body * 0.86 + (crest + sub_foam + bubbles) * body, 0.0, 1.0)
    return white_rgba(alpha)


def liquid_fill_body():
    """64x128 smooth vertical liquid fill gradient with bright top meniscus and caustics."""
    w, h = 64, 128
    y, x = np.mgrid[0:h, 0:w].astype(np.float64) + 0.5
    t = y / h
    tx = np.abs(x - w * 0.5) / (w * 0.5)
    top_gloss = np.exp(-(t / 0.08) ** 2) * 0.38
    mid_caustic = np.exp(-((t - 0.36 + 0.06 * np.sin(x * 0.19)) / 0.12) ** 2) * 0.14
    body = 0.90 - 0.26 * (t ** 1.30)
    side = 0.88 + 0.12 * (1.0 - tx * tx)
    alpha = np.clip((body + top_gloss + mid_caustic) * side, 0.0, 1.0)
    return white_rgba(alpha)


def shimmer_sweep():
    """256x64 soft diagonal dual-lobe specular sweep for gold text & CTA buttons."""
    w, h = 256, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float64) + 0.5
    u = (x - w * 0.5) - (y - h * 0.5) * 0.85
    wide = np.exp(-(u / 34.0) ** 2) * 0.62
    core = np.exp(-((u + 8.0) / 10.5) ** 2) * 0.88
    trail = np.exp(-((u - 22.0) / 7.5) ** 2) * 0.32
    alpha = np.clip(wide + core * 0.68 + trail, 0.0, 1.0)
    return white_rgba(alpha)


# ---------------------------------------------------------------------------
# 3. Portal Swirl Layers & Ready Shockwave Ring (White Tintable Masks)
# ---------------------------------------------------------------------------

def _arc_band(draw, cx, cy, r_mid, thickness, start_deg, end_deg, fill=255):
    """Draw a thick smooth circular arc with rounded end caps."""
    r_out = (r_mid + thickness * 0.5) * SS
    bbox = [cx * SS - r_out, cy * SS - r_out, cx * SS + r_out, cy * SS + r_out]
    draw.arc(bbox, start=start_deg, end=end_deg, fill=fill, width=max(1, int(round(thickness * SS))))
    cap_r = thickness * 0.5 * SS
    for ang in (start_deg, end_deg):
        rad = math.radians(ang)
        px = (cx + r_mid * math.cos(rad)) * SS
        py = (cy + r_mid * math.sin(rad)) * SS
        draw.ellipse([px - cap_r, py - cap_r, px + cap_r, py + cap_r], fill=fill)


def _tapered_spiral_arm(size, angle_offset, turns=0.46, r_start=18.0, r_end=108.0,
                        w_start=3.0, w_end=11.0, fade_tail=True):
    """Compute a smooth anti-aliased tapered logarithmic spiral arm mask (float HxW)."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float64) + 0.5
    c = size * 0.5
    best = np.zeros((size, size), dtype=np.float64)
    steps = 130
    for i in range(steps):
        t = i / float(steps - 1)
        r = r_start + (r_end - r_start) * (t ** 0.92)
        ang = angle_offset + t * turns * 2.0 * math.pi
        px = c + r * math.cos(ang)
        py = c + r * math.sin(ang)
        env = math.sin(math.pi * t) ** 0.62
        width = (w_start + (w_end - w_start) * t) * (0.35 + 0.65 * env)
        dist = np.hypot(x - px, y - py)
        spot = 1.0 - smoothstep(width * 0.52, width * 0.98, dist)
        if fade_tail:
            spot *= (0.32 + 0.68 * (t ** 0.65))
        best = np.maximum(best, spot)
    return best


def portal_swirl_outer():
    """256x256 outer portal orbital swirl: crisp geometric spiral arms + broken outer arc."""
    n = 256
    acc = np.zeros((n, n), dtype=np.float64)
    for k in range(3):
        off = k * (2.0 * math.pi / 3.0)
        acc = np.maximum(acc, _tapered_spiral_arm(
            n, off, turns=0.42, r_start=44.0, r_end=108.0, w_start=3.2, w_end=10.5
        ) * 0.88)

    m = Image.new("L", (n * SS, n * SS), 0)
    d = ImageDraw.Draw(m)
    for k in range(3):
        start = k * 120 + 18
        _arc_band(d, 128, 128, 114.0, 3.6, start, start + 64, fill=215)
        ang = math.radians(start + 82)
        px = (128 + 114.0 * math.cos(ang)) * SS
        py = (128 + 114.0 * math.sin(ang)) * SS
        rr = 3.2 * SS
        d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=255)
    ring_arr = np.asarray(m.resize((n, n), Image.LANCZOS), dtype=np.float64) / 255.0

    alpha = np.clip(np.maximum(acc, ring_arr), 0.0, 1.0)
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    r = np.hypot(x - 128.0, y - 128.0) / 128.0
    alpha *= 1.0 - smoothstep(0.92, 1.0, r)
    return white_rgba(alpha)


def portal_swirl_inner():
    """256x256 counter-rotating inner vortex ring: 3 curved crescents + delicate inner halo."""
    n = 256
    acc = np.zeros((n, n), dtype=np.float64)
    for k in range(3):
        off = k * (2.0 * math.pi / 3.0) + 0.55
        acc = np.maximum(acc, _tapered_spiral_arm(
            n, off, turns=-0.38, r_start=26.0, r_end=82.0, w_start=2.8, w_end=8.5
        ) * 0.92)

    m = Image.new("L", (n * SS, n * SS), 0)
    d = ImageDraw.Draw(m)
    for k in range(6):
        start = k * 60 + 8
        _arc_band(d, 128, 128, 86.0, 2.8, start, start + 34, fill=190)
    ring_arr = np.asarray(m.resize((n, n), Image.LANCZOS), dtype=np.float64) / 255.0

    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    rn = np.hypot(x - 128.0, y - 128.0) / 128.0
    inner_glow = np.exp(-((rn - 0.24) / 0.14) ** 2) * 0.30
    alpha = np.clip(np.maximum(acc, ring_arr) + inner_glow, 0.0, 1.0)
    alpha *= 1.0 - smoothstep(0.86, 0.98, rn)
    return white_rgba(alpha)


def portal_core_glow():
    """128x128 portal aperture core glow + thin crisp focus ring."""
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    r = np.hypot(x - 64.0, y - 64.0) / 64.0
    core = np.exp(-(r / 0.38) ** 2) * 0.85
    ring = np.exp(-((r - 0.58) / 0.032) ** 2) * 0.55
    bloom = (np.clip(1.0 - r, 0.0, 1.0) ** 2.6) * 0.45
    fade = 1.0 - smoothstep(0.86, 1.0, r)
    return white_rgba(np.clip((core + ring + bloom) * fade, 0.0, 1.0))


def ready_ring():
    """256x256 dramatic concentric double-flash shockwave ring with crisp tick glints."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    dx, dy = x - 128.0, y - 128.0
    r = np.hypot(dx, dy) / 128.0
    ang = np.arctan2(dy, dx)

    # Primary blazing outer shockwave
    outer_core = np.exp(-((r - 0.78) / 0.032) ** 2) * 1.0
    outer_halo = np.exp(-((r - 0.78) / 0.115) ** 2) * 0.52
    # Secondary crisp inner echo ring
    inner_core = np.exp(-((r - 0.56) / 0.022) ** 2) * 0.78
    inner_halo = np.exp(-((r - 0.56) / 0.068) ** 2) * 0.28
    # Subtle soft aperture wash between rings
    band = np.exp(-((r - 0.67) / 0.14) ** 2) * 0.16
    # Subtle radial flash rays at 4 cardinal points + 4 diagonals
    cardinal = (np.cos(ang * 4.0) ** 16) * np.exp(-((r - 0.78) / 0.14) ** 2) * 0.55
    diag = (np.cos((ang + math.pi / 4.0) * 4.0) ** 24) * np.exp(-((r - 0.78) / 0.09) ** 2) * 0.35

    alpha = np.clip(outer_core + outer_halo + inner_core + inner_halo + band + cardinal + diag, 0.0, 1.0)
    fade = 1.0 - smoothstep(0.92, 0.99, r)
    return white_rgba(alpha * fade)


# ---------------------------------------------------------------------------
# 4. Eight Distinct Panel Material Textures (256x256 Full-Colour RGBA)
# ---------------------------------------------------------------------------

def mat_arcane_plasma():
    """256x256 swirling arcane purple/magenta/cyan energy vortex + jagged lightning arcs."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    dx, dy = x - 128.0, y - 128.0
    r = np.hypot(dx, dy) / 128.0
    ang = np.arctan2(dy, dx)
    noise = _fbm_periodic(n, freqs=(2, 4, 8), seed=101)

    # Rich deep cosmic indigo base
    rgb = lerp_rgb((0.06, 0.03, 0.14), (0.18, 0.06, 0.34), np.clip(1.0 - r * 0.75, 0.0, 1.0))

    # 4 swirling spiral plasma arms
    spiral_a = 0.5 + 0.5 * np.sin(4.0 * ang - r * 9.5 + noise * 2.1)
    spiral_b = 0.5 + 0.5 * np.sin(2.0 * ang + r * 6.0 - noise * 1.5)
    arm_mask = (spiral_a ** 2.6) * (0.28 + 0.72 * np.exp(-((r - 0.45) / 0.46) ** 2))
    rgb = blend_over(rgb, lerp_rgb((0.46, 0.12, 0.88), (0.98, 0.24, 0.86), spiral_b), arm_mask * 0.85)

    # Electric cyan inner vortex core + hot white center
    core_cyan = np.exp(-(r / 0.34) ** 2) * 0.88
    rgb = blend_over(rgb, (0.22, 0.90, 1.0), core_cyan * 0.82)
    core_hot = np.exp(-(r / 0.14) ** 2) * 0.92
    rgb = blend_over(rgb, (1.0, 0.96, 1.0), core_hot)

    # Crisp flat geometric orbital rings
    m = Image.new("L", (n * SS, n * SS), 0)
    d = ImageDraw.Draw(m)
    for k in range(3):
        _arc_band(d, 128, 128, 96.0, 2.4, k * 120 + 12, k * 120 + 68, fill=190)
        _arc_band(d, 128, 128, 66.0, 1.8, k * 120 + 50, k * 120 + 102, fill=150)
    rings = np.asarray(m.resize((n, n), Image.LANCZOS), dtype=np.float64) / 255.0
    rgb = blend_over(rgb, (0.58, 0.94, 1.0), rings * 0.72)

    # Stylized jagged arcane lightning arcs radiating outward
    rng = np.random.default_rng(707)
    bolt = np.zeros((n, n), dtype=np.float64)
    for b in range(5):
        base_a = b * (2.0 * math.pi / 5.0) + 0.32
        px0, py0 = 128.0 + 16.0 * math.cos(base_a), 128.0 + 16.0 * math.sin(base_a)
        for seg in range(5):
            sr = 28.0 + seg * 20.0
            jitter = rng.uniform(-0.24, 0.24)
            px1 = 128.0 + sr * math.cos(base_a + jitter)
            py1 = 128.0 + sr * math.sin(base_a + jitter)
            dist = _dist_to_segment(x, y, px0, py0, px1, py1)
            bolt = np.maximum(bolt, np.exp(-(dist / 1.5) ** 2) * 0.95 + np.exp(-(dist / 5.2) ** 2) * 0.36)
            px0, py0 = px1, py1
    rgb = blend_over(rgb, (0.85, 0.96, 1.0), np.clip(bolt, 0.0, 1.0) * 0.88)

    # Subtle edge vignette alpha keeps edges lush
    alpha = np.full((n, n), 1.0, dtype=np.float64)
    return rgba_image(rgb, alpha)


def mat_fel_flames():
    """256x256 bright green fel flames licking up bottom & side edges over dark obsidian."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    u = x / n
    v = y / n  # 0 top, 1 bottom
    noise = _fbm_periodic(n, freqs=(3, 6, 12), seed=202)

    # Dark charred volcanic obsidian background with subtle toxic green underglow
    rgb = lerp_rgb((0.03, 0.05, 0.04), (0.05, 0.14, 0.06), smoothstep(0.35, 1.0, v))

    # Flame tongues rising from bottom and climbing up left/right edges
    edge_climb = np.exp(-((np.minimum(u, 1.0 - u)) / 0.18) ** 2) * 0.42
    wave_h = (
        0.34
        + 0.16 * np.sin(u * math.pi * 6.0 + 0.4)
        + 0.11 * np.cos(u * math.pi * 10.0 - 0.8)
        + 0.14 * (noise - 0.5)
        + edge_climb
    )
    flame_dist = v - (1.0 - wave_h)  # positive inside flames
    outer = smoothstep(-0.08, 0.10, flame_dist)
    mid = smoothstep(0.02, 0.18, flame_dist + 0.05 * np.sin(u * math.pi * 14.0))
    core = smoothstep(0.11, 0.28, flame_dist + 0.04 * np.cos(u * math.pi * 18.0 + 0.5))

    rgb = blend_over(rgb, (0.06, 0.56, 0.18), outer * 0.92)
    rgb = blend_over(rgb, (0.28, 0.94, 0.26), mid * 0.94)
    rgb = blend_over(rgb, (0.86, 1.0, 0.36), core * 0.95)

    # Bold flat licking flame silhouettes from PIL polygons for crisp phone-style read
    m_out = Image.new("L", (n * SS, n * SS), 0)
    m_in = Image.new("L", (n * SS, n * SS), 0)
    d_out = ImageDraw.Draw(m_out)
    d_in = ImageDraw.Draw(m_in)
    tongues = [
        (22, 118, 28, 260), (54, 152, 24, 260), (92, 134, 30, 260),
        (132, 162, 26, 260), (168, 128, 30, 260), (206, 148, 26, 260),
        (238, 108, 28, 260),
    ]
    for cx, tip_y, half_w, base_y in tongues:
        pts_o = [
            ((cx - half_w) * SS, base_y * SS),
            ((cx - half_w * 0.55) * SS, (tip_y + (base_y - tip_y) * 0.45) * SS),
            ((cx + (6 if cx % 4 == 0 else -5)) * SS, tip_y * SS),
            ((cx + half_w * 0.6) * SS, (tip_y + (base_y - tip_y) * 0.5) * SS),
            ((cx + half_w) * SS, base_y * SS),
        ]
        d_out.polygon(pts_o, fill=215)
        hw2 = half_w * 0.48
        tip2 = tip_y + (base_y - tip_y) * 0.32
        pts_i = [
            ((cx - hw2) * SS, base_y * SS),
            (cx * SS, tip2 * SS),
            ((cx + hw2) * SS, base_y * SS),
        ]
        d_in.polygon(pts_i, fill=235)
    o_arr = np.asarray(m_out.resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.4)), dtype=np.float64) / 255.0
    i_arr = np.asarray(m_in.resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8)), dtype=np.float64) / 255.0
    rgb = blend_over(rgb, (0.34, 1.0, 0.34), o_arr * 0.42)
    rgb = blend_over(rgb, (0.94, 1.0, 0.58), i_arr * 0.46)

    # Floating bright fel ember specks rising into the obsidian sky
    rng = np.random.default_rng(209)
    for _ in range(28):
        ex = rng.uniform(14.0, n - 14.0)
        ey = rng.uniform(18.0, 158.0)
        er = rng.uniform(1.4, 3.2)
        d_e = np.hypot(x - ex, y - ey)
        ember = np.exp(-(d_e / er) ** 2)
        rgb = blend_over(rgb, (0.76, 1.0, 0.38), ember * 0.92)

    return rgba_image(rgb, np.full((n, n), 1.0, dtype=np.float64))


def mat_liquid_gold():
    """256x256 molten gold surface with curved metallic wave sheen & honey crests."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    u = x / n
    v = y / n
    tau = 2.0 * math.pi
    noise = _fbm_periodic(n, freqs=(2, 4, 8), seed=303)

    # Sculpted molten gold contour waves
    w1 = np.sin(tau * (u * 1.5 + 0.14 * np.sin(tau * v * 2.0)) + noise * 1.8)
    w2 = np.cos(tau * (v * 3.0 - 0.18 * np.cos(tau * u * 2.0)) + noise * 1.4)
    height = 0.5 + 0.28 * w1 + 0.22 * w2

    # Rich burnished bronze -> warm molten gold -> bright specular honey highlight
    rgb = lerp_rgb((0.36, 0.19, 0.03), (0.86, 0.62, 0.12), smoothstep(0.10, 0.62, height))
    rgb = blend_over(rgb, (1.0, 0.90, 0.42), smoothstep(0.58, 0.92, height) * 0.85)
    rgb = blend_over(rgb, (1.0, 0.98, 0.82), smoothstep(0.84, 1.02, height) * 0.75)

    # Sweeping glossy diagonal studio sheen band
    diag = (u - 0.5) - (v - 0.5) * 0.72
    sheen_wide = np.exp(-(diag / 0.22) ** 2) * 0.42
    sheen_core = np.exp(-((diag + 0.05) / 0.065) ** 2) * 0.62
    rgb = blend_over(rgb, (1.0, 0.96, 0.76), np.clip(sheen_wide + sheen_core, 0.0, 1.0))

    # Crisp sloshing meniscus crest lines across the liquid face
    for cy, amp, freq, phase in [(0.26, 0.025, 2.0, 0.4), (0.58, 0.032, 2.5, 1.8), (0.82, 0.020, 3.0, 0.9)]:
        crest_y = cy + amp * np.sin(tau * u * freq + phase)
        line = np.exp(-((v - crest_y) / 0.011) ** 2)
        rgb = blend_over(rgb, (1.0, 0.97, 0.72), line * 0.72)

    # Subtle dark bronze bevel framing top/bottom for depth
    edge_shade = smoothstep(0.0, 0.14, v) * smoothstep(0.0, 0.14, 1.0 - v)
    rgb = blend_over((0.26, 0.13, 0.02), rgb, 0.74 + 0.26 * edge_shade)

    return rgba_image(rgb, np.full((n, n), 1.0, dtype=np.float64))


def mat_molten_cracks():
    """256x256 cracked dark volcanic rock plates with blazing orange-yellow lava veins."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    rng = np.random.default_rng(404)

    # 18 deterministic Voronoi basalt plate seeds
    num_pts = 18
    pts = np.column_stack([rng.uniform(12.0, n - 12.0, num_pts), rng.uniform(12.0, n - 12.0, num_pts)])
    # Compute wrapped-edge nearest & second-nearest distances for seamless cracks
    d1 = np.full((n, n), 1e9, dtype=np.float64)
    d2 = np.full((n, n), 1e9, dtype=np.float64)
    plate_id = np.zeros((n, n), dtype=np.int32)
    for idx in range(num_pts):
        sx, sy = pts[idx]
        dx = np.abs(x - sx)
        dx = np.minimum(dx, n - dx)
        dy = np.abs(y - sy)
        dy = np.minimum(dy, n - dy)
        dist = np.hypot(dx, dy)
        closer = dist < d1
        d2 = np.where(closer, d1, np.minimum(d2, dist))
        d1 = np.where(closer, dist, d1)
        plate_id = np.where(closer, idx, plate_id)

    # Slight jaggedness on crack lines using periodic noise
    noise = _fbm_periodic(n, freqs=(4, 8, 16), seed=409)
    edge_dist = (d2 - d1) + (noise - 0.5) * 4.6

    # Charcoal-slate volcanic rock facets with subtle per-plate shade variation
    plate_tint = (plate_id % 5) / 4.0
    rock_rgb = lerp_rgb((0.08, 0.07, 0.09), (0.17, 0.14, 0.15), plate_tint * 0.6 + noise * 0.4)
    # Slight warm rim on rock edges facing magma fissures
    heat_glow = np.exp(-(np.maximum(edge_dist, 0.0) / 14.0) ** 2) * 0.65
    rgb = blend_over(rock_rgb, (0.68, 0.12, 0.03), heat_glow)

    # Lava vein layers: deep crimson -> blazing orange -> incandescent yellow-white core
    outer_lava = 1.0 - smoothstep(1.8, 7.6, edge_dist)
    mid_lava = 1.0 - smoothstep(0.6, 4.2, edge_dist)
    core_lava = 1.0 - smoothstep(0.0, 1.9, edge_dist)

    rgb = blend_over(rgb, (0.92, 0.16, 0.02), outer_lava * 0.96)
    rgb = blend_over(rgb, (1.0, 0.56, 0.06), mid_lava * 0.98)
    rgb = blend_over(rgb, (1.0, 0.95, 0.54), core_lava * 1.0)

    # Extra bright glowing ember pockets at triple-junction nodes
    junction = np.exp(-(np.maximum(edge_dist, 0.0) / 3.8) ** 2) * (0.6 + 0.4 * noise)
    rgb = blend_over(rgb, (1.0, 0.99, 0.80), junction * 0.45)

    return rgba_image(rgb, np.full((n, n), 1.0, dtype=np.float64))


def mat_frost_corners():
    """256x256 translucent glacial ice with crisp crystalline frost creeping from corners."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    u, v = x / n, y / n
    noise = _fbm_periodic(n, freqs=(3, 6, 12), seed=505)

    # Glacial deep-blue transparent base fading gently toward icy perimeter
    dx = np.abs(u - 0.5) * 2.0
    dy = np.abs(v - 0.5) * 2.0
    corner_d = np.hypot(dx, dy) / math.sqrt(2.0)  # 0 center, 1 corners
    rgb = lerp_rgb((0.10, 0.24, 0.42), (0.34, 0.72, 0.94), smoothstep(0.28, 0.98, corner_d))

    # Draw crisp geometric ice crystal shards and branching fronds from all 4 corners
    m_fill = Image.new("L", (n * SS, n * SS), 0)
    m_edge = Image.new("L", (n * SS, n * SS), 0)
    df = ImageDraw.Draw(m_fill)
    de = ImageDraw.Draw(m_edge)
    corners = [(0, 0, 1, 1), (n, 0, -1, 1), (0, n, 1, -1), (n, n, -1, -1)]
    for cx, cy, sx, sy in corners:
        # Layered sharp faceted crystal wedges creeping inward
        shards = [
            [(0, 0), (112, 0), (66, 28), (18, 86), (0, 62)],
            [(0, 0), (68, 0), (84, 34), (40, 56), (0, 108)],
            [(0, 0), (44, 18), (94, 62), (62, 74), (16, 40)],
            [(0, 0), (132, 0), (104, 16), (48, 12)],
            [(0, 0), (0, 130), (16, 102), (12, 46)],
        ]
        for idx, poly in enumerate(shards):
            pts = [((cx + sx * px) * SS, (cy + sy * py) * SS) for px, py in poly]
            df.polygon(pts, fill=145 if idx < 3 else 185)
            de.line(pts + [pts[0]], fill=255, width=int(2.2 * SS))

        # Delicate crisp fern-like ice branches
        for ang_deg, length in [(20, 92), (45, 114), (70, 90)]:
            rad = math.radians(ang_deg)
            ex = cx + sx * length * math.cos(rad)
            ey = cy + sy * length * math.sin(rad)
            de.line([(cx * SS, cy * SS), (ex * SS, ey * SS)], fill=255, width=int(2.0 * SS))
            for frac in (0.38, 0.62, 0.82):
                bx = cx + sx * length * frac * math.cos(rad)
                by = cy + sy * length * frac * math.sin(rad)
                blen = length * (0.28 - 0.08 * frac)
                for side in (-1, 1):
                    brad = rad + side * math.radians(48)
                    tx = bx + sx * blen * math.cos(brad)
                    ty = by + sy * blen * math.sin(brad)
                    de.line([(bx * SS, by * SS), (tx * SS, ty * SS)], fill=235, width=int(1.6 * SS))

    fill_arr = np.asarray(m_fill.resize((n, n), Image.LANCZOS), dtype=np.float64) / 255.0
    edge_arr = np.asarray(m_edge.resize((n, n), Image.LANCZOS), dtype=np.float64) / 255.0
    edge_glow = np.asarray(
        m_edge.resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2.4)), dtype=np.float64
    ) / 255.0

    # Composite crisp glacial white-cyan facets over deep ice blue
    rgb = blend_over(rgb, (0.62, 0.90, 1.0), fill_arr * (0.65 + 0.35 * noise))
    rgb = blend_over(rgb, (0.86, 0.97, 1.0), edge_glow * 0.62)
    rgb = blend_over(rgb, (0.98, 1.0, 1.0), edge_arr * 0.95)

    # Translucent center so the frame reads as frosted glass with creeping edges
    alpha = np.clip(0.32 + 0.66 * smoothstep(0.24, 0.86, corner_d) + fill_arr * 0.38 + edge_arr * 0.45, 0.0, 1.0)
    return rgba_image(rgb, alpha)


def mat_shadow_smoke():
    """256x256 billowing dark-violet smoke tendrils curling across velvet indigo."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    u, v = x / n, y / n
    tau = 2.0 * math.pi
    n1 = _fbm_periodic(n, freqs=(2, 4, 8), seed=606)
    n2 = _fbm_periodic(n, freqs=(3, 6, 12), seed=611)

    # Velvety shadow void backdrop
    rgb = lerp_rgb((0.04, 0.02, 0.08), (0.14, 0.06, 0.26), smoothstep(0.15, 0.95, v))

    # Warped billowing curl plumes
    warp_x = u + 0.14 * np.sin(tau * v * 2.0 + n1 * 3.2)
    warp_y = v + 0.12 * np.cos(tau * u * 2.0 + n2 * 3.0)
    plume_a = 0.5 + 0.5 * np.sin(tau * (warp_x * 2.2 + warp_y * 1.6) + n1 * 2.5)
    plume_b = 0.5 + 0.5 * np.cos(tau * (warp_x * 1.8 - warp_y * 2.4) + n2 * 2.8)
    smoke = smoothstep(0.30, 0.86, plume_a * 0.6 + plume_b * 0.4)

    # Layered dark plum body + bright eerie lavender tendril rim highlights
    rgb = blend_over(rgb, (0.28, 0.12, 0.48), smoke * 0.88)
    rim = np.exp(-((smoke - 0.64) / 0.10) ** 2) * (0.45 + 0.55 * n2)
    rgb = blend_over(rgb, (0.64, 0.42, 0.96), rim * 0.78)
    hot_wisp = np.exp(-((smoke - 0.76) / 0.05) ** 2) * smoothstep(0.35, 0.90, n1)
    rgb = blend_over(rgb, (0.82, 0.68, 1.0), hot_wisp * 0.52)

    # Subtle framing darkness around outer perimeter for moody contrast
    vign = 1.0 - 0.22 * smoothstep(0.45, 0.98, np.hypot(u - 0.5, v - 0.5) * 1.6)
    rgb *= vign[..., None]
    return rgba_image(rgb, np.full((n, n), 1.0, dtype=np.float64))


def mat_midnight_neon():
    """256x256 dark cyber frame with double-tube cyan/magenta neon border & grid."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    half = n * 0.5
    u, v = x / n, y / n

    # Deep midnight cyber slate base
    rgb = lerp_rgb((0.03, 0.04, 0.10), (0.06, 0.04, 0.16), v)

    # Crisp subtle retro-cyber micro-grid fading toward centre
    gx = np.abs(np.sin(x * math.pi / 32.0))
    gy = np.abs(np.sin(y * math.pi / 32.0))
    grid_line = np.maximum(1.0 - smoothstep(0.0, 0.08, gx), 1.0 - smoothstep(0.0, 0.08, gy))
    grid_fade = smoothstep(0.20, 0.85, np.hypot(u - 0.5, v - 0.5) * 1.45)
    rgb = blend_over(rgb, (0.14, 0.42, 0.62), grid_line * (0.18 + 0.24 * grid_fade))

    # Signed distance for rounded-rect double neon tubes
    def _rr_sd(bx, by, r):
        qx = np.abs(x - half) - (bx - r)
        qy = np.abs(y - half) - (by - r)
        return np.hypot(np.maximum(qx, 0.0), np.maximum(qy, 0.0)) + np.minimum(np.maximum(qx, qy), 0.0) - r

    sd_outer = _rr_sd(112.0, 112.0, 26.0)
    sd_inner = _rr_sd(98.0, 98.0, 19.0)

    # Outer hot-magenta neon tube + soft bleed + bright white filament core
    mag_halo = np.exp(-np.abs(sd_outer) / 11.0) * 0.65
    mag_tube = np.exp(-(sd_outer / 2.8) ** 2) * 0.96
    mag_core = np.exp(-(sd_outer / 1.1) ** 2) * 0.92
    rgb = blend_over(rgb, (0.98, 0.16, 0.72), mag_halo)
    rgb = blend_over(rgb, (1.0, 0.36, 0.86), mag_tube)
    rgb = blend_over(rgb, (1.0, 0.88, 0.98), mag_core)

    # Inner electric-cyan neon tube + soft bleed + bright white filament core
    cyan_halo = np.exp(-np.abs(sd_inner) / 9.5) * 0.62
    cyan_tube = np.exp(-(sd_inner / 2.5) ** 2) * 0.96
    cyan_core = np.exp(-(sd_inner / 1.0) ** 2) * 0.95
    rgb = blend_over(rgb, (0.04, 0.84, 1.0), cyan_halo)
    rgb = blend_over(rgb, (0.28, 0.98, 1.0), cyan_tube)
    rgb = blend_over(rgb, (0.90, 1.0, 1.0), cyan_core)

    # Subtle horizontal scanline glow for crisp cyber-neon depth
    scan = 0.5 + 0.5 * np.sin(y * math.pi * 0.5)
    scan_glow = (scan ** 2) * 0.08
    rgb = blend_over(rgb, (0.18, 0.88, 1.0), scan_glow)

    # Corner power nodes for high-tech read
    for cx, cy in [(32, 32), (224, 32), (32, 224), (224, 224)]:
        nd = np.hypot(x - cx, y - cy)
        rgb = blend_over(rgb, (0.36, 1.0, 1.0), np.exp(-(nd / 5.5) ** 2) * 0.55)
        rgb = blend_over(rgb, (1.0, 1.0, 1.0), np.exp(-(nd / 2.0) ** 2) * 0.85)

    return rgba_image(rgb, np.full((n, n), 1.0, dtype=np.float64))


def mat_daylight_sun():
    """256x256 bright sunlit warm ivory/gold diagonal shine with clean studio rays."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    u, v = x / n, y / n

    # Clean warm sunlit ivory -> soft champagne cream gradient
    grad = np.clip(u * 0.45 + v * 0.55, 0.0, 1.0)
    rgb = lerp_rgb((1.0, 0.98, 0.92), (0.95, 0.88, 0.72), grad)

    # Soft warm golden sun-arc bloom in upper-left corner
    sun_d = np.hypot(u - 0.12, v - 0.08)
    sun_bloom = np.exp(-(sun_d / 0.48) ** 2) * 0.55
    rgb = blend_over(rgb, (1.0, 0.94, 0.68), sun_bloom)

    # Bold crisp diagonal golden light ribbons sweeping across
    diag = (u - 0.5) * 0.82 + (v - 0.5) * 0.58
    ribbon_a = np.exp(-((diag + 0.18) / 0.085) ** 2) * 0.52
    ribbon_b = np.exp(-((diag - 0.04) / 0.036) ** 2) * 0.62
    ribbon_c = np.exp(-((diag - 0.24) / 0.115) ** 2) * 0.28
    rgb = blend_over(rgb, (1.0, 0.86, 0.44), ribbon_a * 0.58)
    rgb = blend_over(rgb, (1.0, 1.0, 0.96), np.clip(ribbon_b * 0.82 + ribbon_c * 0.35, 0.0, 1.0))

    # Subtle warm gold top specular hairline + soft bottom warmth
    top_edge = np.exp(-(v / 0.018) ** 2) * 0.65
    rgb = blend_over(rgb, (1.0, 0.99, 0.94), top_edge)
    bottom_warm = smoothstep(0.76, 1.0, v) * 0.28
    rgb = blend_over(rgb, (0.86, 0.68, 0.32), bottom_warm)

    return rgba_image(rgb, np.full((n, n), 1.0, dtype=np.float64))


def border_runner():
    """256x64 white tintable running light segment for animated frame borders.
    Comet-like glowing beam that fades cleanly to 0 at left/right/top/bottom edges."""
    w, h = 256, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float64) + 0.5
    u = x / float(w)
    dy = (y - h * 0.5) / (h * 0.5)

    # Asymmetric comet envelope: long smooth tail left, crisp bright head right
    head_u = 0.72
    dist_left = np.maximum(head_u - u, 0.0)
    dist_right = np.maximum(u - head_u, 0.0)
    along = np.where(
        u <= head_u,
        np.exp(-(dist_left / 0.34) ** 1.35),
        np.exp(-(dist_right / 0.11) ** 1.6),
    )

    # Tight razor-crisp filament core + soft outer light bloom
    core_v = np.exp(-(dy / 0.11) ** 2) * 1.0
    mid_v = np.exp(-(dy / 0.28) ** 2) * 0.62
    halo_v = np.exp(-(dy / 0.62) ** 2) * 0.30

    # Extra bright leading node glint at head_u
    head_spot = np.exp(-(((u - head_u) / 0.055) ** 2 + (dy / 0.24) ** 2)) * 0.92
    # Subtle secondary trailing sparkle bead
    trail_bead = np.exp(-(((u - 0.44) / 0.04) ** 2 + (dy / 0.15) ** 2)) * 0.42

    edge_fade = (
        smoothstep(0.0, 10.0, x) * smoothstep(0.0, 10.0, w - x)
        * smoothstep(0.0, 6.0, y) * smoothstep(0.0, 6.0, h - y)
    )
    alpha = np.clip((along * np.maximum(core_v, mid_v) + along * halo_v * 0.55 + head_spot + trail_bead) * edge_fade, 0.0, 1.0)
    return white_rgba(alpha)


def expanding_ring():
    """256x256 white tintable crisp shockwave ring for ready double-flash."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float64) + 0.5
    dx, dy = x - 128.0, y - 128.0
    r = np.hypot(dx, dy) / 128.0
    ang = np.arctan2(dy, dx)

    # Razor-crisp outer shockwave crest + tight glowing trailing skirt
    crest = np.exp(-((r - 0.80) / 0.022) ** 2) * 1.0
    trail_skirt = np.where(r <= 0.80, np.exp(-(np.maximum(0.80 - r, 0.0) / 0.085) ** 1.4) * 0.46, 0.0)
    outer_bloom = np.where(r > 0.80, np.exp(-((r - 0.80) / 0.055) ** 2) * 0.52, 0.0)

    # Delicate inner harmonic echo ring
    echo = np.exp(-((r - 0.60) / 0.014) ** 2) * 0.64
    echo_halo = np.exp(-((r - 0.60) / 0.048) ** 2) * 0.20

    # Crisp 8-point subtle directional glint ticks on the primary ring
    ticks = (np.cos(ang * 4.0) ** 20) * np.exp(-((r - 0.80) / 0.085) ** 2) * 0.58
    fade = 1.0 - smoothstep(0.93, 0.995, r)
    alpha = np.clip((crest + trail_skirt + outer_bloom + echo + echo_halo + ticks) * fade, 0.0, 1.0)
    return white_rgba(alpha)


def mat_fel_fire():
    """Alias matching the requested mat_fel_fire.tga filename."""
    return mat_fel_flames()


def mat_molten_rock():
    """Alias matching the requested mat_molten_rock.tga filename."""
    return mat_molten_cracks()


def mat_frost_ice():
    """Alias matching the requested mat_frost_ice.tga filename."""
    return mat_frost_corners()


# ---------------------------------------------------------------------------
# 5. Particle Sprite Sheet (256x256, 4x4 grid, 64x64 cells, white tintable)
# ---------------------------------------------------------------------------

def _cell_canvas():
    return Image.new("L", (64 * SS, 64 * SS), 0)


def _cell_finish(mask, blur=0.0):
    small = mask.resize((64, 64), Image.LANCZOS)
    if blur > 0:
        small = small.filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(small, dtype=np.float64) / 255.0


def _disc(d, cx, cy, r, fill=255):
    d.ellipse([(cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS], fill=fill)


def _poly(d, pts, fill=255):
    d.polygon([(px * SS, py * SS) for px, py in pts], fill=fill)


def _cell_ember():
    """0: bold teardrop rising flame spark with richer glow halo."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    pts = []
    for i in range(48):
        t = 2.0 * math.pi * i / 48.0
        px = 32.0 + 14.5 * math.sin(t) * (0.86 - 0.36 * math.cos(t))
        py = 30.0 - 19.5 * math.cos(t)
        pts.append((px, py))
    _poly(d, pts, 255)
    core = _cell_finish(m, blur=0.0)
    halo = _cell_finish(m, blur=3.6) * 0.58
    return np.clip(np.maximum(core, halo), 0.0, 1.0)


def _cell_mote():
    """1: punchy glowing orb with bright core (Arcane Plasma)."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    r = np.hypot(x - 32.0, y - 32.0) / 25.0
    core = np.exp(-(r / 0.38) ** 2)
    halo = (np.clip(1.0 - r, 0.0, 1.0) ** 1.85) * 0.82
    fade = 1.0 - smoothstep(0.84, 1.0, r)
    return np.clip((core + halo) * fade, 0.0, 1.0)


def _cell_spark_4pt():
    """2: bold sharp 4-point diamond star glint (Midnight Neon / Ready Flash)."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    pts = []
    for i in range(8):
        r = 24.5 if i % 2 == 0 else 5.8
        a = math.radians(-90 + i * 45)
        pts.append((32.0 + r * math.cos(a), 32.0 + r * math.sin(a)))
    _poly(d, pts, 255)
    _disc(d, 32.0, 32.0, 5.2, 255)
    sharp = _cell_finish(m, blur=0.0)
    halo = _cell_finish(m, blur=2.6) * 0.48
    return np.clip(np.maximum(sharp, halo), 0.0, 1.0)


def _cell_spark_streak():
    """3: crisp bold diagonal energy streak."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    dx, dy = x - 32.0, y - 32.0
    ca, sa = math.cos(math.radians(-42)), math.sin(math.radians(-42))
    u = dx * ca - dy * sa
    v = dx * sa + dy * ca
    streak = np.exp(-((u / 20.5) ** 2 + (v / 4.4) ** 2))
    core = np.exp(-((u / 11.5) ** 2 + (v / 2.2) ** 2))
    fade = 1.0 - smoothstep(23.0, 28.0, np.hypot(dx, dy))
    return np.clip((streak * 0.80 + core * 0.85) * fade, 0.0, 1.0)


def _cell_snow():
    """4: crisp bold 6-point flat geometric snowflake."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    for k in range(6):
        ang = math.radians(k * 60 - 90)
        ca, sa = math.cos(ang), math.sin(ang)
        x1, y1 = 32.0 + 22.0 * ca, 32.0 + 22.0 * sa
        d.line([(32.0 * SS, 32.0 * SS), (x1 * SS, y1 * SS)], fill=255, width=int(3.6 * SS))
        _disc(d, x1, y1, 2.0, 255)
        bx, by = 32.0 + 13.0 * ca, 32.0 + 13.0 * sa
        for side in (-1, 1):
            ba = ang + side * math.radians(52)
            ex, ey = bx + 7.5 * math.cos(ba), by + 7.5 * math.sin(ba)
            d.line([(bx * SS, by * SS), (ex * SS, ey * SS)], fill=255, width=int(2.6 * SS))
            _disc(d, ex, ey, 1.5, 255)
    _disc(d, 32.0, 32.0, 4.6, 255)
    return _cell_finish(m, blur=0.0)


def _cell_snow_dot():
    """5: crisp soft frost pellet / ice mote."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    r = np.hypot(x - 32.0, y - 32.0) / 19.0
    pellet = 1.0 - smoothstep(0.45, 0.88, r)
    rim = np.exp(-((r - 0.56) / 0.16) ** 2) * 0.35
    return np.clip(pellet * 0.90 + rim, 0.0, 1.0)


def _cell_wisp():
    """6: bold curved smoky crescent wisp (Shadow)."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    _disc(d, 32.0, 32.0, 20.0, 255)
    _disc(d, 39.5, 26.5, 16.0, 0)
    core = _cell_finish(m, blur=1.0)
    soft = _cell_finish(m, blur=3.4) * 0.58
    return np.clip(np.maximum(core * 0.95, soft), 0.0, 1.0)


def _cell_dust_mote():
    """7: airy glowing ring-dot sun mote (Daylight Deluxe)."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    r = np.hypot(x - 32.0, y - 32.0) / 21.0
    ring = np.exp(-((r - 0.55) / 0.17) ** 2) * 0.78
    center = np.exp(-(r / 0.30) ** 2) * 0.72
    fade = 1.0 - smoothstep(0.86, 1.0, r)
    return np.clip((ring + center) * fade, 0.0, 1.0)


def _cell_coin():
    """8: crisp flat phone-style coin with inner rim and 4-point star cutout."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    _disc(d, 32.0, 32.0, 22.0, 255)
    _disc(d, 32.0, 32.0, 17.0, 0)
    _disc(d, 32.0, 32.0, 14.0, 255)
    pts = []
    for i in range(8):
        r = 8.8 if i % 2 == 0 else 3.2
        a = math.radians(-90 + i * 45)
        pts.append((32.0 + r * math.cos(a), 32.0 + r * math.sin(a)))
    _poly(d, pts, 0)
    return _cell_finish(m, blur=0.0)


def _cell_coin_tilt():
    """9: 3/4 tilted spinning coin ellipse."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    d.ellipse([(32 - 13.5) * SS, (32 - 22) * SS, (32 + 13.5) * SS, (32 + 22) * SS], fill=255)
    d.ellipse([(32 - 9.5) * SS, (32 - 16.8) * SS, (32 + 9.5) * SS, (32 + 16.8) * SS], fill=0)
    d.ellipse([(32 - 7.2) * SS, (32 - 13.5) * SS, (32 + 7.2) * SS, (32 + 13.5) * SS], fill=255)
    d.rounded_rectangle([(32 - 2.1) * SS, (32 - 6.4) * SS, (32 + 2.1) * SS, (32 + 6.4) * SS], radius=1.5 * SS, fill=0)
    return _cell_finish(m, blur=0.0)


def _cell_star_5pt():
    """10: crisp bold 5-point flat star."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    pts = []
    for i in range(10):
        r = 22.5 if i % 2 == 0 else 9.4
        a = math.radians(-90 + i * 36)
        pts.append((32.0 + r * math.cos(a), 33.5 + r * math.sin(a)))
    _poly(d, pts, 255)
    return _cell_finish(m, blur=0.0)


def _cell_diamond():
    """11: clean faceted kite diamond sparkle."""
    m = _cell_canvas()
    d = ImageDraw.Draw(m)
    _poly(d, [(32.0, 9.0), (48.0, 32.0), (32.0, 55.0), (16.0, 32.0)], 255)
    _poly(d, [(32.0, 19.0), (40.0, 32.0), (32.0, 45.0), (24.0, 32.0)], 190)
    sharp = _cell_finish(m, blur=0.0)
    halo = _cell_finish(m, blur=2.5) * 0.36
    return np.clip(np.maximum(sharp, halo), 0.0, 1.0)


def _cell_sunbeam():
    """12: soft diagonal light ray wedge (Daylight Deluxe)."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    ty = y / 64.0
    cx = 26.0 + ty * 12.0
    half_w = 4.4 + ty * 12.0
    across = np.exp(-((x - cx) / half_w) ** 2)
    along = smoothstep(0.08, 0.28, ty) * (1.0 - smoothstep(0.68, 0.94, ty))
    return np.clip(across * along * 0.88, 0.0, 1.0)


def _cell_bubble():
    """13: hollow soft highlight ring bubble (Liquid fills / Arcane)."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    r = np.hypot(x - 32.0, y - 32.0) / 20.0
    ring = np.exp(-((r - 0.82) / 0.14) ** 2) * 0.90
    fill = np.where(r < 0.82, 0.16, 0.0)
    hdist = np.hypot((x - 24.5) / 4.2, (y - 23.0) / 2.8)
    spec = np.exp(-(hdist ** 2)) * 0.95
    fade = 1.0 - smoothstep(0.95, 1.05, r)
    return np.clip((ring + fill + spec) * fade, 0.0, 1.0)


def _cell_ring_pulse():
    """14: crisp thin expanding shockwave ring (Ready Flash / Paid Burst)."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    r = np.hypot(x - 32.0, y - 32.0) / 25.0
    ring = np.exp(-((r - 0.78) / 0.095) ** 2) * 0.96
    halo = np.exp(-((r - 0.78) / 0.22) ** 2) * 0.36
    fade = 1.0 - smoothstep(0.92, 1.0, r)
    return np.clip((ring + halo) * fade, 0.0, 1.0)


def _cell_dot_soft():
    """15: ultra-clean soft anti-aliased dot (universal fallback)."""
    y, x = np.mgrid[0:64, 0:64].astype(np.float64) + 0.5
    r = np.hypot(x - 32.0, y - 32.0) / 19.0
    return np.clip(1.0 - smoothstep(0.22, 0.92, r), 0.0, 1.0)


PARTICLE_CELLS = [
    ("ember", _cell_ember),
    ("mote", _cell_mote),
    ("spark_4pt", _cell_spark_4pt),
    ("spark_streak", _cell_spark_streak),
    ("snow", _cell_snow),
    ("snow_dot", _cell_snow_dot),
    ("wisp", _cell_wisp),
    ("dust_mote", _cell_dust_mote),
    ("coin", _cell_coin),
    ("coin_tilt", _cell_coin_tilt),
    ("star_5pt", _cell_star_5pt),
    ("diamond", _cell_diamond),
    ("sunbeam", _cell_sunbeam),
    ("bubble", _cell_bubble),
    ("ring_pulse", _cell_ring_pulse),
    ("dot_soft", _cell_dot_soft),
]


def particles_sheet():
    """256x256 4x4 grid of 64x64 crisp white tintable particle sprites."""
    sheet = np.zeros((256, 256), dtype=np.float64)
    for idx, (_name, fn) in enumerate(PARTICLE_CELLS):
        col = idx % 4
        row = idx // 4
        cell = fn()
        cell[:2, :] = 0.0
        cell[-2:, :] = 0.0
        cell[:, :2] = 0.0
        cell[:, -2:] = 0.0
        sheet[row * 64:(row + 1) * 64, col * 64:(col + 1) * 64] = cell
    return white_rgba(sheet)


# ---------------------------------------------------------------------------
# 6. Paid Burst Coin Sprite Sheet (256x256, 4x4 grid, 64x64 cells, Full Gold RGBA)
# ---------------------------------------------------------------------------

def _draw_gold_coin_cell(squash_x, glint_pos=0.0, show_star=True, tilt_deg=0.0):
    """Render one crisp flat-phone spinning gold coin cell (64x64 RGBA)."""
    sz = 64 * SS
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = 32.0 * SS, 32.0 * SS
    ry = 22.0 * SS
    rx = max(4.2, 22.0 * abs(squash_x)) * SS
    thickness = (1.0 - abs(squash_x)) * 4.5 * SS

    # Dark bronze coin edge extrusion for convincing flat 3D spin
    edge_col = (148, 86, 12, 255)
    rim_col = (242, 184, 34, 255)
    face_col = (255, 214, 72, 255)
    inner_col = (196, 128, 16, 255)
    if thickness > 0.5:
        sign = 1.0 if squash_x >= 0 else -1.0
        d.ellipse([cx - rx + sign * thickness, cy - ry, cx + rx + sign * thickness, cy + ry], fill=edge_col)
        d.rectangle([cx - rx + min(0, sign * thickness), cy - ry, cx + rx + max(0, sign * thickness), cy + ry], fill=edge_col)

    # Outer crisp gold rim
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=rim_col, outline=(120, 68, 8, 255), width=max(1, int(1.4 * SS)))
    # Recessed inner bevel ring
    irx, iry = max(1.8 * SS, rx * 0.78), ry * 0.78
    d.ellipse([cx - irx, cy - iry, cx + irx, cy + iry], fill=inner_col)
    # Bright inner coin face
    frx, fry = max(1.2 * SS, rx * 0.68), ry * 0.68
    d.ellipse([cx - frx, cy - fry, cx + frx, cy + fry], fill=face_col)

    # Crisp 4-point star emblem on wider faces
    if show_star and abs(squash_x) > 0.36:
        pts = []
        for i in range(8):
            r = (9.5 if i % 2 == 0 else 3.4) * SS
            a = math.radians(-90 + i * 45)
            pts.append((cx + r * abs(squash_x) * math.cos(a), cy + r * math.sin(a)))
        d.polygon(pts, fill=(184, 114, 14, 255))

    # Crisp white-gold diagonal specular gleam stripe clipped to coin face
    if glint_pos != 0.0:
        arr = np.asarray(img, dtype=np.float64) / 255.0
        yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float64) + 0.5
        u = ((xx - cx) + (yy - cy) * 0.45) / (22.0 * SS)
        glint = np.exp(-((u - glint_pos) / 0.22) ** 2) * 0.85
        mask = arr[..., 3] > 0.5
        for c, val in enumerate((1.0, 0.99, 0.88)):
            arr[..., c] = np.where(mask, np.clip(arr[..., c] + glint * (val - arr[..., c]), 0.0, 1.0), arr[..., c])
        img = Image.fromarray(np.round(arr * 255.0).astype(np.uint8), "RGBA")

    if abs(tilt_deg) > 0.1:
        img = img.rotate(tilt_deg, resample=Image.BICUBIC, expand=False)
    small = img.resize((64, 64), Image.LANCZOS)
    return small


def _draw_gold_fx_cell(kind):
    """Render one crisp flat-phone gold burst sparkle cell (64x64 RGBA)."""
    sz = 64 * SS
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = 32.0 * SS, 32.0 * SS
    gold = (255, 206, 56, 255)
    hot = (255, 248, 204, 255)
    amber = (242, 148, 24, 255)

    if kind == "star4":
        pts = [(cx + (23 if i % 2 == 0 else 5.5) * SS * math.cos(math.radians(-90 + i * 45)),
                cy + (23 if i % 2 == 0 else 5.5) * SS * math.sin(math.radians(-90 + i * 45))) for i in range(8)]
        d.polygon(pts, fill=gold)
        pts_i = [(cx + (13 if i % 2 == 0 else 3.2) * SS * math.cos(math.radians(-90 + i * 45)),
                  cy + (13 if i % 2 == 0 else 3.2) * SS * math.sin(math.radians(-90 + i * 45))) for i in range(8)]
        d.polygon(pts_i, fill=hot)
    elif kind == "cross":
        d.rectangle([cx - 2.6 * SS, cy - 23 * SS, cx + 2.6 * SS, cy + 23 * SS], fill=gold)
        d.rectangle([cx - 23 * SS, cy - 2.6 * SS, cx + 23 * SS, cy + 2.6 * SS], fill=gold)
        d.ellipse([cx - 7.5 * SS, cy - 7.5 * SS, cx + 7.5 * SS, cy + 7.5 * SS], fill=hot)
    elif kind == "droplet":
        pts = []
        for i in range(40):
            t = 2.0 * math.pi * i / 40.0
            px = 32.0 + 12.0 * math.sin(t) * (0.85 - 0.38 * math.cos(t))
            py = 31.0 - 18.0 * math.cos(t)
            pts.append((px * SS, py * SS))
        d.polygon(pts, fill=gold)
        d.ellipse([cx - 5.5 * SS, (cy + 3.0 * SS), cx + 5.5 * SS, (cy + 14.0 * SS)], fill=hot)
    elif kind == "ring":
        d.ellipse([cx - 21 * SS, cy - 21 * SS, cx + 21 * SS, cy + 21 * SS], outline=gold, width=int(4.2 * SS))
        d.ellipse([cx - 14 * SS, cy - 14 * SS, cx + 14 * SS, cy + 14 * SS], outline=hot, width=int(2.0 * SS))
    elif kind == "cluster":
        for ox, oy, rr, col in [(-10, -8, 6.2, hot), (11, -5, 4.8, gold), (0, 10, 5.5, amber), (-6, 8, 3.0, hot), (9, 12, 3.4, gold)]:
            d.ellipse([(32 + ox - rr) * SS, (32 + oy - rr) * SS, (32 + ox + rr) * SS, (32 + oy + rr) * SS], fill=col)
    elif kind == "crescent":
        d.ellipse([cx - 19 * SS, cy - 19 * SS, cx + 19 * SS, cy + 19 * SS], fill=gold)
        d.ellipse([cx - 11 * SS, cy - 22 * SS, cx + 23 * SS, cy + 12 * SS], fill=(0, 0, 0, 0))
    elif kind == "streak":
        d.polygon([(12 * SS, 48 * SS), (46 * SS, 14 * SS), (52 * SS, 20 * SS), (18 * SS, 54 * SS)], fill=gold)
        d.polygon([(18 * SS, 44 * SS), (44 * SS, 18 * SS), (47 * SS, 21 * SS), (21 * SS, 47 * SS)], fill=hot)
    else:  # flash dot
        d.ellipse([cx - 15 * SS, cy - 15 * SS, cx + 15 * SS, cy + 15 * SS], fill=amber)
        d.ellipse([cx - 10 * SS, cy - 10 * SS, cx + 10 * SS, cy + 10 * SS], fill=gold)
        d.ellipse([cx - 5.5 * SS, cy - 5.5 * SS, cx + 5.5 * SS, cy + 5.5 * SS], fill=hot)

    small = img.resize((64, 64), Image.LANCZOS)
    return small


def coin_burst_sheet():
    """256x256 4x4 grid of 64x64 rich flat-phone spinning gold coins & burst sparkles."""
    sheet = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    coin_frames = [
        (1.00, -0.35, True, 0.0),
        (0.84, 0.15, True, -6.0),
        (0.56, 0.45, True, -10.0),
        (0.22, 0.00, False, -4.0),
        (-0.22, 0.00, False, 4.0),
        (-0.56, -0.45, True, 10.0),
        (-0.84, -0.15, True, 6.0),
        (0.92, 0.35, True, 14.0),
    ]
    fx_kinds = ["star4", "cross", "droplet", "ring", "cluster", "crescent", "streak", "flash"]
    cells = [_draw_gold_coin_cell(*cfg) for cfg in coin_frames] + [_draw_gold_fx_cell(k) for k in fx_kinds]

    for idx, cell in enumerate(cells):
        arr = np.asarray(cell, dtype=np.uint8).copy()
        # Enforce 2px clear padding so bilinear sampling never bleeds across cells
        arr[:2, :, 3] = 0
        arr[-2:, :, 3] = 0
        arr[:, :2, 3] = 0
        arr[:, -2:, 3] = 0
        col = idx % 4
        row = idx // 4
        sheet.paste(Image.fromarray(arr, "RGBA"), (col * 64, row * 64))
    return sheet


# ---------------------------------------------------------------------------
# Registry & Preview Contact Sheet
# ---------------------------------------------------------------------------

SKIN_TEXTURES = [
    # Upgraded borders, masks & FX
    ("skin_border_glow", skin_border_glow),
    ("skin_grain", skin_grain),
    ("skin_card_sheen", skin_card_sheen),
    ("glow_halo", glow_halo),
    ("cta_border_sweep", cta_border_sweep),
    ("liquid_wave_mask", liquid_wave_mask),
    ("liquid_fill_body", liquid_fill_body),
    ("shimmer_sweep", shimmer_sweep),
    ("portal_swirl_outer", portal_swirl_outer),
    ("portal_swirl_inner", portal_swirl_inner),
    ("portal_core_glow", portal_core_glow),
    ("ready_ring", ready_ring),
    ("particles_sheet", particles_sheet),
    ("coin_burst_sheet", coin_burst_sheet),
    # 8 distinct full-colour panel material textures
    ("mat_arcane_plasma", mat_arcane_plasma),
    ("mat_fel_flames", mat_fel_flames),
    ("mat_liquid_gold", mat_liquid_gold),
    ("mat_molten_cracks", mat_molten_cracks),
    ("mat_frost_corners", mat_frost_corners),
    ("mat_shadow_smoke", mat_shadow_smoke),
    ("mat_midnight_neon", mat_midnight_neon),
    ("mat_daylight_sun", mat_daylight_sun),
    # Requested v2 material aliases + border runner & expanding shockwave ring
    ("mat_fel_fire", mat_fel_fire),
    ("mat_molten_rock", mat_molten_rock),
    ("mat_frost_ice", mat_frost_ice),
    ("border_runner", border_runner),
    ("expanding_ring", expanding_ring),
]


def _tint_if_white(img, rgb):
    """Tint pure-white mask textures for preview clarity; leave colour TGAs untouched."""
    arr = np.asarray(img.convert("RGBA"), dtype=np.float64)
    # Check if texture is pure white mask (all visible pixels have R=G=B=255)
    vis = arr[..., 3] > 8
    if not np.any(vis):
        return img
    min_c = float(np.min(arr[vis][:, :3]))
    if min_c < 250.0:
        return img
    out = np.empty_like(arr)
    out[..., 0] = rgb[0]
    out[..., 1] = rgb[1]
    out[..., 2] = rgb[2]
    out[..., 3] = arr[..., 3]
    return Image.fromarray(np.clip(np.round(out), 0, 255).astype(np.uint8), "RGBA")


def build_preview(out_path):
    """Render a crisp dark-surface contact sheet of every generated skin texture."""
    cols = 4
    rows = (len(SKIN_TEXTURES) + cols - 1) // cols
    col_w, row_h = 264, 224
    pad = 24
    canvas = Image.new("RGBA", (pad * 2 + cols * col_w, pad * 2 + rows * row_h), (14, 15, 24, 255))
    draw = ImageDraw.Draw(canvas)
    tints = [
        (168, 92, 255),
        (76, 232, 108),
        (246, 198, 68),
        (255, 118, 48),
        (96, 206, 255),
        (146, 118, 224),
        (245, 238, 222),
        (0, 238, 255),
    ]
    for i, (name, fn) in enumerate(SKIN_TEXTURES):
        img = fn()
        tinted = _tint_if_white(img, tints[i % len(tints)])
        box_x = pad + (i % cols) * col_w
        box_y = pad + (i // cols) * row_h
        draw.rounded_rectangle([box_x, box_y, box_x + col_w - 16, box_y + row_h - 16],
                               radius=12, fill=(24, 25, 38, 255), outline=(54, 58, 86, 255))
        max_w, max_h = col_w - 40, row_h - 62
        scale = min(max_w / tinted.width, max_h / tinted.height)
        dw = max(1, int(round(tinted.width * scale)))
        dh = max(1, int(round(tinted.height * scale)))
        res = tinted.resize((dw, dh), Image.LANCZOS)
        px = box_x + (col_w - 16 - dw) // 2
        py = box_y + 14 + (max_h - dh) // 2
        canvas.alpha_composite(res, (px, py))
        draw.text((box_x + 12, box_y + row_h - 40), "%s (%dx%d)" % (name, img.width, img.height),
                  fill=(215, 220, 240, 255))

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    canvas.convert("RGB").save(out_path, "PNG")
    return out_path


def generate_all(only=None, out_dir=OUT):
    os.makedirs(out_dir, exist_ok=True)
    report = []
    for name, fn in SKIN_TEXTURES:
        if only and name not in only:
            continue
        img = fn().convert("RGBA")
        path = os.path.join(out_dir, name + ".tga")
        write_tga(img, path)
        report.append(verify_tga(name, img, out_dir=out_dir))
    return report


def main(argv=None):
    args = list(sys.argv[1:] if argv is None else argv)
    if args[:1] == ["--preview"]:
        dest = args[1] if len(args) > 1 else os.path.join(HERE, "..", "docs", "skin_media_preview.png")
        path = build_preview(dest)
        print("preview saved:", os.path.normpath(path))
        return 0
    only = set(args) if args else None
    report = generate_all(only=only)
    print("\n".join(report))
    print("%d skin textures written to %s" % (len(report), os.path.normpath(OUT)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
