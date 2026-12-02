#!/usr/bin/env python3
"""Composite one or more Blender RGBA renders over Wuber's #0B0B16 night background
for accurate visual review (both full-res preview and game cell size).

Usage:
    python tools/fx/preview_night.py <mode:ADD|BLEND> <cell_px> <out.png> <in1.png> [in2.png ...]
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

NIGHT = np.array([0x0B, 0x0B, 0x16], dtype=np.float64) / 255.0
BRIGHT = np.array([0xCD, 0x7D, 0xF5], dtype=np.float64) / 255.0


def blur(arr, sigma):
    return np.dstack([ndimage.gaussian_filter(arr[..., c], sigma, mode="constant") for c in range(arr.shape[2])])


def composite_add(rgba, edge_fade=True):
    """Turn a Blender transparent RGBA emission render into an ADD-blended preview over night."""
    rgb = rgba[..., :3] * rgba[..., 3:4]
    h, w = rgb.shape[:2]
    # Soft multi-scale bloom so additive glow feels truly magical
    glow = rgb + 0.45 * blur(rgb, max(1.0, w * 0.015)) + 0.30 * blur(rgb, max(2.0, w * 0.045))
    if edge_fade:
        yy, xx = np.mgrid[0:h, 0:w]
        u = (xx + 0.5) / w * 2.0 - 1.0
        v = (yy + 0.5) / h * 2.0 - 1.0
        r = np.hypot(u, v)
        t = np.clip((r - 0.84) / 0.15, 0.0, 1.0)
        fade = 1.0 - (t * t * (3.0 - 2.0 * t))
        glow *= fade[..., None]
    tone = 1.0 - np.exp(-np.maximum(glow * 1.35, 0.0))
    return np.clip(NIGHT + tone, 0.0, 1.0)


def composite_blend(rgba, halo_col=BRIGHT):
    """Turn a Blender RGBA object render into a BLEND-blended preview over night with soft halo."""
    a = np.clip(rgba[..., 3], 0.0, 1.0)
    p = rgba[..., :3] * a[..., None]
    w = rgba.shape[1]
    lum = p[..., 0] * 0.3 + p[..., 1] * 0.55 + p[..., 2] * 0.15
    bright = np.clip(lum - 0.62, 0.0, None)[..., None] * rgba[..., :3]
    g = 0.8 * blur(bright, max(1.0, w * 0.012)) + 0.55 * blur(bright, max(2.0, w * 0.032))
    sil = ndimage.gaussian_filter(a, max(1.5, w * 0.028))
    g += sil[..., None] * halo_col * 0.32
    ga = np.clip(g.max(axis=2), 0.0, 0.80)
    g_rgb = np.where(ga[..., None] > 1e-4, np.clip(g / np.maximum(ga[..., None], 1e-4), 0.0, 1.0) * ga[..., None], 0.0)
    out_p = np.clip(p + g_rgb * (1.0 - a[..., None]), 0.0, 1.0)
    out_a = np.clip(a + ga * (1.0 - a), 0.0, 1.0)
    return np.clip(NIGHT * (1.0 - out_a[..., None]) + out_p, 0.0, 1.0)


def main():
    if len(sys.argv) < 5:
        print(__doc__)
        sys.exit(2)
    mode = sys.argv[1].upper()
    cell_px = int(sys.argv[2])
    out_path = sys.argv[3]
    inputs = sys.argv[4:]
    edge_fade = mode == "ADD"
    if mode == "ADD_STRIP":
        mode = "ADD"
        edge_fade = False

    tiles = []
    for p in inputs:
        im = Image.open(p).convert("RGBA")
        arr = np.asarray(im, dtype=np.float64) / 255.0
        comp = composite_add(arr, edge_fade=edge_fade) if mode == "ADD" else composite_blend(arr)
        full_im = Image.fromarray((comp * 255.0 + 0.5).astype(np.uint8), "RGB")
        # Also show downsampled to exact game cell size (nearest-up to half width) so readability is verified!
        content = max(16, cell_px - 4)
        small = full_im.resize((content, content), Image.LANCZOS)
        tiles.append((os.path.basename(p), full_im, small))

    tw = max(t[1].width for t in tiles)
    th = max(t[1].height for t in tiles)
    pad = 12
    row_h = max(th, cell_px + 28) + 24
    W = len(tiles) * (tw + pad) + pad
    H = row_h + cell_px + 34
    canvas = Image.new("RGB", (W, H), (11, 11, 22))
    draw = ImageDraw.Draw(canvas)
    for i, (name, full_im, small) in enumerate(tiles):
        x = pad + i * (tw + pad)
        draw.text((x, 4), f"{name} ({mode}, full)", fill=(235, 228, 255))
        canvas.paste(full_im, (x, 20))
        y2 = 24 + th + 6
        draw.text((x, y2), f"game cell ({small.width}x{small.height})", fill=(170, 165, 205))
        canvas.paste(small, (x, y2 + 16))
        # Also 2x zoomed cell right beside it
        z2 = small.resize((small.width * 2, small.height * 2), Image.NEAREST)
        if x + small.width + 10 + z2.width <= x + tw:
            canvas.paste(z2, (x + small.width + 10, y2 + 16))
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    canvas.save(out_path, optimize=True)
    print("preview saved:", out_path)


if __name__ == "__main__":
    main()
