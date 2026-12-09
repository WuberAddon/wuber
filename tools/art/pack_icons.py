#!/usr/bin/env python3
"""Pack small static Media icons into Wuber/Media/icons.tga (512x512, 2 px padding)
and right-size oversized static textures (portal.tga 256->128, radar.tga 256->64).

Usage:
    python tools/art/pack_icons.py --apply
    python tools/art/pack_icons.py --check
"""
import argparse
import os
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tga_rle import decode_tga_raw, rle_encode_scanlines

ATLAS_W = 512
ATLAS_H = 512
PAD = 2

# 45 icons of 64x64 (radar is resized 256->64), 5 icons of 32x32, 1 icon of 64x32 = 51 icons.
ICONS_64 = [
    "bell", "bug", "chat", "check", "click", "clock", "coin", "crown",
    "gear", "gift", "heart", "heart_outline", "lock", "minimap",
    "ms_5", "ms_10", "ms_25", "ms_50", "ms_100",
    "ms_calendar", "ms_car", "ms_clock", "ms_flame", "ms_heart",
    "ms_hourglass", "ms_moon", "ms_pin", "ms_portal",
    "ms_tile_extra", "ms_tile_lock", "ms_tile_night", "ms_tile_place",
    "ms_tile_ride", "ms_tile_time",
    "note", "phone_glyph", "question", "radar", "ride",
    "shield", "soulshard", "speaker", "summon", "trophy", "wheel",
]
ICONS_32 = ["back", "close", "search", "star", "star_outline"]
ICONS_64x32 = ["battery"]
ALL_ICONS = sorted(ICONS_64 + ICONS_32 + ICONS_64x32)


def tga_to_rgba(path: Path) -> np.ndarray:
    """Read a 32-bit BGRA TGA into a top-down (H, W, 4) uint8 RGBA numpy array."""
    _, pixels, w, h, desc = decode_tga_raw(path.read_bytes())
    arr = np.frombuffer(pixels, dtype=np.uint8).reshape((h, w, 4))
    # BGRA -> RGBA
    rgba = arr[:, :, [2, 1, 0, 3]].copy()
    if not (desc & 0x20):
        rgba = rgba[::-1, :, :]
    return rgba


def rgba_to_tga(rgba: np.ndarray) -> bytes:
    """Encode a top-down (H, W, 4) uint8 RGBA array as bottom-to-top RLE 32-bit TGA (desc=8)."""
    h, w, _ = rgba.shape
    bottom_up = rgba[::-1, :, :]
    bgra = bottom_up[:, :, [2, 1, 0, 3]].tobytes()
    rle = rle_encode_scanlines(bgra, w, h)
    hdr = struct.pack("<BBBHHBHHHHBB", 0, 0, 10, 0, 0, 0, 0, 0, w, h, 32, 8)
    raw_cand = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8) + bgra
    rle_cand = hdr + rle
    return rle_cand if len(rle_cand) < len(raw_cand) else raw_cand


def resize_premul(rgba: np.ndarray, new_w: int, new_h: int) -> np.ndarray:
    """Resize RGBA using premultiplied alpha + Lanczos so transparent edges never bleed dark."""
    f = rgba.astype(np.float32) / 255.0
    a = f[:, :, 3:4]
    rgb_pre = f[:, :, :3] * a
    pre = np.concatenate([rgb_pre, a], axis=2)
    pil_pre = Image.fromarray((np.clip(pre, 0, 1) * 255.0 + 0.5).astype(np.uint8), "RGBA")
    resized = pil_pre.resize((new_w, new_h), Image.Resampling.LANCZOS)
    rf = np.asarray(resized, dtype=np.float32) / 255.0
    ra = rf[:, :, 3:4]
    rgb = np.where(ra > 1e-4, rf[:, :, :3] / np.maximum(ra, 1e-4), 0.0)
    out = np.concatenate([np.clip(rgb, 0, 1), np.clip(ra, 0, 1)], axis=2)
    return (out * 255.0 + 0.5).astype(np.uint8)


def compute_layout():
    """Deterministic shelf packing in 512x512 with 2 px padding around every icon."""
    placements = {}
    # Rows 0..5: 7 per row of 68x68 (64+4) -> 42 icons, y=0..408
    # Row 6: first 4 of 68x68 at x=0..272, y=408..476 -> 46 icons total
    for idx, name in enumerate(ICONS_64):
        col = idx % 7
        row = idx // 7
        cx = col * (64 + 2 * PAD)
        cy = row * (64 + 2 * PAD)
        placements[name] = (cx + PAD, cy + PAD, 64, 64)

    # Row 6 right side: 5 icons of 32x32 in 36x36 cells at x=272..452, y=408..444
    for i, name in enumerate(ICONS_32):
        cx = 4 * (64 + 2 * PAD) + i * (32 + 2 * PAD)
        cy = 6 * (64 + 2 * PAD)
        placements[name] = (cx + PAD, cy + PAD, 32, 32)

    # Under 32x32 row: battery (64x32) in 68x36 cell at x=272..340, y=444..480
    cx = 4 * (64 + 2 * PAD)
    cy = 6 * (64 + 2 * PAD) + (32 + 2 * PAD)
    placements["battery"] = (cx + PAD, cy + PAD, 64, 32)

    assert len(placements) == len(ALL_ICONS)
    return placements


def apply(media_dir: Path):
    placements = compute_layout()
    atlas = np.zeros((ATLAS_H, ATLAS_W, 4), dtype=np.uint8)

    for name in ALL_ICONS:
        x, y, w, h = placements[name]
        src_path = media_dir / f"{name}.tga"
        rgba = tga_to_rgba(src_path)
        if name == "radar" and rgba.shape[:2] != (64, 64):
            rgba = resize_premul(rgba, 64, 64)
        assert rgba.shape == (h, w, 4), f"{name}: got {rgba.shape}, expected {(h, w, 4)}"
        atlas[y:y + h, x:x + w, :] = rgba

    # Verify 2 px border around every icon is completely transparent
    for name, (x, y, w, h) in placements.items():
        top = atlas[y - PAD:y, x - PAD:x + w + PAD]
        bot = atlas[y + h:y + h + PAD, x - PAD:x + w + PAD]
        left = atlas[y:y + h, x - PAD:x]
        right = atlas[y:y + h, x + w:x + w + PAD]
        for border in (top, bot, left, right):
            assert np.all(border == 0), f"Non-zero border around {name}"

    icons_path = media_dir / "icons.tga"
    icons_path.write_bytes(rgba_to_tga(atlas))
    print(f"Wrote {icons_path} ({icons_path.stat().st_size} bytes)")

    # Right-size portal.tga (256x256 -> 128x128)
    portal_path = media_dir / "portal.tga"
    portal_rgba = tga_to_rgba(portal_path)
    if portal_rgba.shape[:2] == (256, 256):
        portal_128 = resize_premul(portal_rgba, 128, 128)
        portal_path.write_bytes(rgba_to_tga(portal_128))
        print(f"Resized {portal_path} 256x256 -> 128x128 ({portal_path.stat().st_size} bytes)")

    # Remove packed individual icon files
    removed = 0
    for name in ALL_ICONS:
        p = media_dir / f"{name}.tga"
        if p.exists():
            p.unlink()
            removed += 1
    print(f"Removed {removed} packed icon TGA files")

    # Print Lua ATLAS table
    print("\n-- Lua T.ATLAS:")
    for name in ALL_ICONS:
        x, y, w, h = placements[name]
        print(f'\t{name} = {{ {x} / {ATLAS_W}, {x + w} / {ATLAS_W}, {y} / {ATLAS_H}, {y + h} / {ATLAS_H} }},')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--media", default="Wuber/Media")
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--print-lua", action="store_true")
    args = ap.parse_args()
    if args.print_lua:
        placements = compute_layout()
        for name in ALL_ICONS:
            x, y, w, h = placements[name]
            print(f'\t{name} = {{ {x} / {ATLAS_W}, {x + w} / {ATLAS_W}, {y} / {ATLAS_H}, {y + h} / {ATLAS_H} }},')
        return
    if args.apply:
        apply(Path(args.media))


if __name__ == "__main__":
    main()
