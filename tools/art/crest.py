#!/usr/bin/env python3
"""Cuts the crest (the gold shield and the portal, no wordmark) out of the Wuber logo as a round game texture.

    python tools/art/crest.py <in.png> <size> <out.tga> [--box x:y:w]
    python tools/art/crest.py brand/Wuberlogo-square-512.png 128 Wuber/Media/crest.tga

--box is the square taken from the picture: its top-left corner (x, y) and its width w, in the picture's pixels
(default DEFAULT_BOX, picked from the previews for brand/Wuberlogo-square-512.png). The square is resized to
size x size; alpha comes from a circle mask with a 2 px soft edge, so the corners are clear and the logo's own dark
sky inside the circle stays opaque (drawn with the normal BLEND; not through still.py, which would make the dark
parts see-through). Beside the TGA it writes three preview pngs at 62, 74 and 132 px (<out>-62.png ...) over a
mid-grey, to judge the crop at the sizes the addon draws. The TGA is written like tools/make_media.py writes them
(uncompressed, 32 bits, 8 alpha bits, rows bottom-up): file size = size * size * 4 + 18.
"""
import os
import struct
import sys

from PIL import Image

DEFAULT_BOX = (100, 26, 312)  # x, y, w on the 512 px logo: the shield's W, the portal and the runes, the wordmark left out
EDGE = 2.0  # px of soft edge at the circle's rim, in output pixels
PREVIEWS = (62, 74, 132)


def write_tga(img, path):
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


def circle_alpha(size, edge=EDGE):
    """size x size alpha: 255 inside a circle of radius size/2, 0 outside, a linear ramp edge px wide at the rim."""
    r = size / 2.0
    c = (size - 1) / 2.0
    data = []
    for y in range(size):
        for x in range(size):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            a = (r - d) / edge  # 1 at edge px inside the rim, 0 at the rim
            data.append(int(round(max(0.0, min(1.0, a)) * 255)))
    m = Image.new("L", (size, size))
    m.putdata(data)
    return m


def crest(img, size, box=DEFAULT_BOX):
    x, y, w = box
    img = img.convert("RGB")
    if x < 0 or y < 0 or w < 1 or x + w > img.size[0] or y + w > img.size[1]:
        raise ValueError("box %d:%d:%d is outside the %d x %d picture" % (x, y, w, img.size[0], img.size[1]))
    sq = img.crop((x, y, x + w, y + w)).resize((size, size), Image.LANCZOS)
    out = sq.convert("RGBA")
    out.putalpha(circle_alpha(size))
    return out


def previews(rgba, out_tga):
    base = os.path.splitext(out_tga)[0]
    paths = []
    for p in PREVIEWS:
        small = rgba.resize((p, p), Image.LANCZOS)
        bg = Image.new("RGBA", (p, p), (96, 96, 104, 255))
        bg.alpha_composite(small)
        path = "%s-%d.png" % (base, p)
        bg.convert("RGB").save(path)
        paths.append(path)
    return paths


def parse_box(text):
    parts = text.split(":")
    if len(parts) != 3:
        raise ValueError("--box wants x:y:w")
    return tuple(int(v) for v in parts)


def main(argv):
    args = list(argv[1:])
    box = DEFAULT_BOX
    if "--box" in args:
        i = args.index("--box")
        if i + 1 >= len(args):
            print("--box wants x:y:w")
            return 2
        box = parse_box(args[i + 1])
        del args[i:i + 2]
    if len(args) != 3:
        print(__doc__)
        return 2
    size = int(args[1])
    if size < 1 or size & (size - 1):
        print("size must be a power of two")
        return 2
    rgba = crest(Image.open(args[0]), size, box)
    write_tga(rgba, args[2])
    shots = previews(rgba, args[2])
    print("%s: %d x %d, box %d:%d:%d, file %d bytes (%d x %d x 4 + 18); previews %s" % (
        args[2], size, size, box[0], box[1], box[2], os.path.getsize(args[2]), size, size, ", ".join(shots)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
