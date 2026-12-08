#!/usr/bin/env python3
"""Lossless TGA (32-bit BGRA) RLE compressor and pixel-exact decoder/comparer.

Usage:
    python tools/art/tga_rle.py --compress-dir Wuber/Media
    python tools/art/tga_rle.py --compare <before_dir> <after_dir>
"""
import argparse
import glob
import os
import struct
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")


def decode_tga_raw(data: bytes):
    """Decode an uncompressed (type 2) or RLE (type 10) 32-bit TGA into (hdr18, pixels_bgra, w, h)."""
    if len(data) < 18:
        raise ValueError("TGA too short")
    id_len, cmap, img_type = data[0], data[1], data[2]
    if cmap != 0:
        raise ValueError(f"Unsupported color map type {cmap}")
    w, h, bpp, desc = struct.unpack("<HHBB", data[12:18])
    if bpp != 32:
        raise ValueError(f"Unsupported bpp {bpp} (want 32)")
    off = 18 + id_len
    px_bytes = w * h * 4
    if img_type == 2:
        pixels = data[off:off + px_bytes]
        if len(pixels) != px_bytes:
            raise ValueError(f"Truncated uncompressed TGA: {len(pixels)} != {px_bytes}")
        return data[:18], pixels, w, h, desc
    if img_type == 10:
        out = bytearray()
        pos = off
        n = len(data)
        while len(out) < px_bytes and pos < n:
            pkt = data[pos]
            pos += 1
            count = (pkt & 0x7F) + 1
            if pkt & 0x80:
                if pos + 4 > n:
                    raise ValueError("Truncated RLE run packet")
                px = data[pos:pos + 4]
                pos += 4
                out.extend(px * count)
            else:
                need = count * 4
                if pos + need > n:
                    raise ValueError("Truncated RLE raw packet")
                out.extend(data[pos:pos + need])
                pos += need
        if len(out) != px_bytes:
            raise ValueError(f"Decoded RLE size {len(out)} != {px_bytes}")
        return data[:18], bytes(out), w, h, desc
    raise ValueError(f"Unsupported TGA image type {img_type}")


def rle_encode_scanlines(pixels: bytes, w: int, h: int) -> bytes:
    """Encode 32-bit BGRA pixel buffer using TGA RLE without crossing scanline boundaries."""
    out = bytearray()
    stride = w * 4
    for y in range(h):
        row = pixels[y * stride:(y + 1) * stride]
        i = 0
        while i < w:
            p0 = row[i * 4:(i + 1) * 4]
            run = 1
            while i + run < w and run < 128 and row[(i + run) * 4:(i + run + 1) * 4] == p0:
                run += 1
            if run >= 2:
                out.append(0x80 | (run - 1))
                out.extend(p0)
                i += run
            else:
                raw_start = i
                i += 1
                while i < w and (i - raw_start) < 128:
                    if i + 2 < w and row[i * 4:(i + 1) * 4] == row[(i + 1) * 4:(i + 2) * 4] == row[(i + 2) * 4:(i + 3) * 4]:
                        break
                    i += 1
                count = i - raw_start
                out.append(count - 1)
                out.extend(row[raw_start * 4:i * 4])
    return bytes(out)


def compress_file(path: str) -> tuple[int, int, int]:
    """Losslessly RLE-compress one TGA in place if smaller. Returns (before, after, img_type)."""
    with open(path, "rb") as f:
        raw = f.read()
    hdr, pixels, w, h, _ = decode_tga_raw(raw)
    rle_body = rle_encode_scanlines(pixels, w, h)
    rle_hdr = bytearray(hdr)
    rle_hdr[0] = 0
    rle_hdr[2] = 10
    candidate = bytes(rle_hdr) + rle_body

    # Verify round-trip pixel equality before writing
    _, decoded, dw, dh, _ = decode_tga_raw(candidate)
    if (dw, dh) != (w, h) or decoded != pixels:
        raise RuntimeError(f"Round-trip pixel mismatch for {path}")

    if len(candidate) < len(raw):
        with open(path, "wb") as f:
            f.write(candidate)
        return len(raw), len(candidate), 10
    return len(raw), len(raw), hdr[2]


def compress_dir(root: str) -> int:
    tgas = sorted(glob.glob(os.path.join(root, "**", "*.tga"), recursive=True))
    before_total = 0
    after_total = 0
    compressed_count = 0
    kept_uncompressed = []
    for p in tgas:
        b, a, kind = compress_file(p)
        before_total += b
        after_total += a
        if kind == 10:
            compressed_count += 1
        else:
            kept_uncompressed.append(os.path.relpath(p, root))
    saved = before_total - after_total
    pct = (saved / before_total * 100.0) if before_total else 0.0
    print(f"TGAs: {len(tgas)} total, {compressed_count} RLE-compressed, {len(kept_uncompressed)} kept uncompressed ({', '.join(kept_uncompressed) or 'none'})")
    print(f"Before: {before_total:,} bytes ({before_total / 1048576:.2f} MB)")
    print(f"After:  {after_total:,} bytes ({after_total / 1048576:.2f} MB)")
    print(f"Saved:  {saved:,} bytes ({pct:.1f}%)")
    return 0


def compare_dirs(dir_a: str, dir_b: str) -> int:
    files_a = sorted(os.path.relpath(p, dir_a) for p in glob.glob(os.path.join(dir_a, "**", "*.tga"), recursive=True))
    files_b = sorted(os.path.relpath(p, dir_b) for p in glob.glob(os.path.join(dir_b, "**", "*.tga"), recursive=True))
    if files_a != files_b:
        only_a = set(files_a) - set(files_b)
        only_b = set(files_b) - set(files_a)
        print(f"FAIL: file list mismatch: only_a={sorted(only_a)} only_b={sorted(only_b)}")
        return 1

    diffs = 0
    total_pixels = 0
    for rel in files_a:
        with open(os.path.join(dir_a, rel), "rb") as fa:
            _, px_a, wa, ha, da = decode_tga_raw(fa.read())
        with open(os.path.join(dir_b, rel), "rb") as fb:
            _, px_b, wb, hb, db = decode_tga_raw(fb.read())
        if (wa, ha, da) != (wb, hb, db) or px_a != px_b:
            print(f"DIFF: {rel} ({wa}x{ha} desc={da:#x} vs {wb}x{hb} desc={db:#x})")
            diffs += 1
        total_pixels += wa * ha

    print(f"Compared {len(files_a)} TGAs ({total_pixels:,} pixels): {diffs} differences")
    return 1 if diffs else 0


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Lossless TGA RLE compressor and pixel-exact comparer.")
    ap.add_argument("--compress-dir", help="recompress all .tga files under this directory in place")
    ap.add_argument("--compare", nargs=2, metavar=("BEFORE_DIR", "AFTER_DIR"), help="decode and compare all .tga pixels")
    args = ap.parse_args(argv)
    if args.compress_dir:
        return compress_dir(args.compress_dir)
    if args.compare:
        return compare_dirs(args.compare[0], args.compare[1])
    ap.print_help()
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
