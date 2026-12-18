"""Wuber 2.8.0 pictures: the painted card pictures in Wuber/Media, one per line of a picks file.
    python tools/art/make_280_art.py                         rebuild from the small sources in tools/art/src-280/
    python tools/art/make_280_art.py --from <art folder>     take the pictures named in the picks file (new sources first)
    python tools/art/make_280_art.py --picks <file>          another picks file (default tools/art/picks-280.txt)
    python tools/art/make_280_art.py --sheet out.png         also a look sheet: each picture at 32, 56, 64 and 128 px

Each line of the picks file is "<texture name> = <picture>"; swapping a picture to another take is one changed line.
Each texture is 128 x 128 with rounded corners, as Media/eats_gnome (tools/art/make_eats_art.py): the cards show them at
56-64 px. The source kept in the project is the picture at 256 x 256 (JPEG), so a rebuild needs no art folder."""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import make_media  # noqa: E402  (write_tga, check, OUT)

SRC = os.path.join(HERE, "src-280")
PICKS = os.path.join(HERE, "picks-280.txt")
SIZE = 128
KEEP = 256


def read_picks(path):
    out = []
    with open(path, encoding="utf-8") as fh:
        for raw in fh:
            line = raw.split("#", 1)[0].strip()
            if not line:
                continue
            name, _, pic = line.partition("=")
            name, pic = name.strip(), pic.strip()
            if not name or not pic:
                raise SystemExit("picks: bad line: %r" % raw)
            out.append((name, pic))
    return out


def card_picture(src, size=SIZE, radius=0.18):
    """The picture, square, rounded corners, on clear (as make_eats_art.card_picture)."""
    big = size * 4
    im = src.convert("RGBA").resize((big, big), Image.LANCZOS)
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=int(big * radius), fill=255)
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out.resize((size, size), Image.LANCZOS)


def source(name, pic, art):
    keep = os.path.join(SRC, name + ".jpg")
    if art:
        im = Image.open(os.path.join(art, pic)).convert("RGB")
        w, h = im.size
        s = min(w, h)
        im = im.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s))
        os.makedirs(SRC, exist_ok=True)
        im.resize((KEEP, KEEP), Image.LANCZOS).save(keep, quality=92)
    return Image.open(keep)


def build(picks, art=None):
    made = []
    for name, pic in picks:
        img = card_picture(source(name, pic, art))
        make_media.write_tga(img, os.path.join(make_media.OUT, name + ".tga"))
        make_media.check(name, img)
        made.append((name, img))
    return made


def sheet(made, path):
    sizes = (32, 56, 64, 128)
    cell = sum(sizes) + 10 * (len(sizes) + 1)
    im = Image.new("RGBA", (cell * 2, 148 * len(made) + 10), (0, 0, 0, 255))
    for i, (_, img) in enumerate(made):
        for j, bg in enumerate(((20, 18, 40, 255), (232, 222, 196, 255))):
            row = Image.new("RGBA", (cell - 10, 138), bg)
            x = 10
            for s in sizes:
                row.alpha_composite(img.resize((s, s), Image.LANCZOS), (x, 5))
                x += s + 10
            im.alpha_composite(row, (j * cell + 5, 10 + i * 148))
    im.save(path)


if __name__ == "__main__":
    args = sys.argv[1:]

    def opt(flag):
        return args[args.index(flag) + 1] if flag in args else None

    made = build(read_picks(opt("--picks") or PICKS), opt("--from"))
    for name, img in made:
        print("wrote Media/%s.tga %dx%d" % (name, img.size[0], img.size[1]))
    if opt("--sheet"):
        sheet(made, opt("--sheet"))
