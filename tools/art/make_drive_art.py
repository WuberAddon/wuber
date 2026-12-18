"""You Drive, You Decide (2.8.0): one small picture per setup page, from the painted pictures.
    python tools/art/make_drive_art.py                 writes Wuber/Media/drive/<page>.tga and checks each one
    python tools/art/make_drive_art.py --src DIR       makes the small sources in tools/art/drive-src/ again from the
                                                       1024 x 1024 paintings in DIR first (NN-<words>.png, PAGES)
    python tools/art/make_drive_art.py --sheet out.png also a look sheet: every picture at 72 px (the slot) on dark

Source: tools/art/drive-src/<page>.jpg, 256 x 256 copies of the paintings. Made from each:
    Media/drive/<page>.tga   128 x 128, rounded corners (shown at 72 px in the setup's picture slot, UI.Driver.Decide)
Drawn large and scaled down (Lanczos), as tools/art/make_eats_art.py does."""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import make_media  # noqa: E402  (write_tga, OUT)

SRC = os.path.join(HERE, "drive-src")
OUT = os.path.join(make_media.OUT, "drive")
SIZE = 128
SRC_SIZE = 256

# the setup's page id (UI.Driver.Decide) -> the number its painting's file name starts with ("05-....png")
PAGES = [("start", "01"), ("reply", "02"), ("portals", "03"), ("invite", "04"), ("price", "05"), ("leavers", "06"),
         ("window", "07"), ("ready", "08"), ("clickers-what", "09"), ("clickers-where", "10"), ("clickers-none", "11")]


def painting(folder, number):
    names = [n for n in os.listdir(folder) if n.startswith(number + "-") and n.endswith(".png") and "-128" not in n]
    if len(names) != 1:
        raise SystemExit("no single painting %s-*.png in %s: %s" % (number, folder, names))
    return os.path.join(folder, names[0])


def small_sources(folder):
    os.makedirs(SRC, exist_ok=True)
    for page, number in PAGES:
        im = Image.open(painting(folder, number)).convert("RGB")
        im.resize((SRC_SIZE, SRC_SIZE), Image.LANCZOS).save(os.path.join(SRC, page + ".jpg"), quality=90)


def picture(page, size=SIZE, radius=0.16):
    src = Image.open(os.path.join(SRC, page + ".jpg")).convert("RGBA")
    big = size * 4
    im = src.resize((big, big), Image.LANCZOS)
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=int(big * radius), fill=255)
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out.resize((size, size), Image.LANCZOS)


def check(path, img):
    back = Image.open(path)
    back.load()
    if back.size != img.size or back.mode != "RGBA":
        raise SystemExit("bad texture %s: %s %s" % (path, back.size, back.mode))


def build():
    os.makedirs(OUT, exist_ok=True)
    done = []
    for page, _ in PAGES:
        img = picture(page)
        path = os.path.join(OUT, page + ".tga")
        make_media.write_tga(img, path)
        check(path, img)
        done.append(page)
    return done


def sheet(path):
    im = Image.new("RGBA", (len(PAGES) * 82 + 10, 92), (20, 18, 40, 255))
    for i, (page, _) in enumerate(PAGES):
        im.alpha_composite(picture(page).resize((72, 72), Image.LANCZOS), (10 + i * 82, 10))
    im.save(path)


if __name__ == "__main__":
    if "--src" in sys.argv:
        small_sources(sys.argv[sys.argv.index("--src") + 1])
    for page in build():
        print("wrote Media/drive/%s.tga %dx%d" % (page, SIZE, SIZE))
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
