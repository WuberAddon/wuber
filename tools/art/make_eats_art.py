"""Wuber Eats (2.8.0): the gnome courier's textures in Wuber/Media, from the approved painting.
    python tools/art/make_eats_art.py           writes the three TGAs and checks each one (tools/make_media.py's check)
    python tools/art/make_eats_art.py --sheet out.png   also a look sheet: every size, real pixels, on dark and light

Source: tools/art/eats-gnome-source.jpg, a 560 x 560 crop of the approved painting (the gnome with the water flask and the
bread; the painting's own background). Made from it:
    Media/eats_gnome.tga      128 x 128  the card picture (64-128 px on screen), rounded corners
    Media/eats_head.tga        64 x 64   the painted head in a gold ring (32-64 px on screen)
    Media/eats_head_flat.tga   32 x 32   the same head drawn flat (16-24 px on screen): the painted head does not read at
                                         16 px (a brown-pink blob), so the small sizes get plain shapes in the same colours
                                         (gold ring, violet disc, teal hair, gold goggles, big ears, a grin)
Each is drawn large and scaled down (Lanczos), so the edges are smooth."""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import make_media  # noqa: E402  (write_tga, check, OUT)

SOURCE = os.path.join(HERE, "eats-gnome-source.jpg")
HEAD_BOX = (105, 20, 405, 320)   # the head in the source crop (ears, hat and chin)
BODY_BOX = (20, 10, 560, 550)    # the gnome with the flask and the bread

GOLD = (249, 197, 62, 255)
GOLD_D = (176, 120, 30, 255)
VIOLET = (106, 53, 217, 255)
VIOLET_L = (169, 116, 245, 70)
SKIN = (240, 170, 130, 255)
SKIN_D = (205, 125, 95, 255)
TEAL = (40, 205, 200, 255)
CAP = (122, 78, 190, 255)
CAP_D = (86, 50, 150, 255)
LENS = (196, 160, 255, 255)
WHITE = (255, 255, 255, 255)
DARK = (40, 20, 30, 255)


def source():
    return Image.open(SOURCE).convert("RGBA")


def painted_head(size, src=None):
    """The painted head inside a gold ring, on clear."""
    src = src or source()
    big = size * 8
    head = src.crop(HEAD_BOX).resize((big, big), Image.LANCZOS)
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    ring = int(big * (0.09 if size <= 16 else 0.07))
    ImageDraw.Draw(out).ellipse((0, 0, big - 1, big - 1), fill=GOLD)
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).ellipse((ring, ring, big - 1 - ring, big - 1 - ring), fill=255)
    out.paste(head, (0, 0), mask)
    return out.resize((size, size), Image.LANCZOS)


def card_picture(size, src=None, radius=0.18):
    """The gnome with the flask and the bread, rounded corners, on clear."""
    src = src or source()
    big = size * 4
    im = src.crop(BODY_BOX).resize((big, big), Image.LANCZOS)
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=int(big * radius), fill=255)
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out.resize((size, size), Image.LANCZOS)


def flat_head(size):
    """The same head in plain shapes, drawn on a 512 grid."""
    s = 512
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 0, s - 1, s - 1), fill=GOLD)
    d.ellipse((34, 34, s - 35, s - 35), fill=VIOLET)
    d.ellipse((60, 40, s - 60, s - 150), fill=VIOLET_L)
    d.polygon([(150, 270), (20, 205), (160, 330)], fill=SKIN)  # ears
    d.polygon([(362, 270), (492, 205), (352, 330)], fill=SKIN)
    d.polygon([(140, 275), (60, 225), (150, 312)], fill=SKIN_D)
    d.polygon([(372, 275), (452, 225), (362, 312)], fill=SKIN_D)
    d.ellipse((128, 160, 384, 440), fill=SKIN)  # face
    d.pieslice((120, 70, 392, 330), 180, 360, fill=CAP)  # cap
    d.polygon([(130, 200), (70, 150), (150, 120)], fill=CAP_D)
    for x0, h in ((200, 60), (240, 20), (285, 35), (320, 75)):  # teal hair
        d.polygon([(x0 - 30, 150), (x0 + 10, h), (x0 + 35, 150)], fill=TEAL)
    d.rectangle((126, 178, 386, 222), fill=GOLD_D)  # goggles
    for lx in (205, 307):
        d.ellipse((lx - 52, 150, lx + 52, 254), fill=GOLD)
        d.ellipse((lx - 34, 168, lx + 34, 236), fill=LENS)
    d.ellipse((184, 266, 226, 308), fill=DARK)  # eyes
    d.ellipse((286, 266, 328, 308), fill=DARK)
    d.ellipse((232, 296, 284, 344), fill=SKIN_D)  # nose
    d.chord((180, 318, 332, 420), 0, 180, fill=DARK)  # grin
    d.chord((196, 322, 316, 380), 0, 180, fill=WHITE)
    return im.resize((size, size), Image.LANCZOS)


SIGN_SOURCE = os.path.join(ROOT, "site", "assets", "img", "eats-banner-1280.webp")
SIGN_AT = (580, 120)             # where SIGN's corner points are counted from
RAILS = [((112, 80, 178, 107), (174, 80, 334, 107)), ((490, 80, 530, 107), (326, 80, 494, 107)),
         ((204, 338, 226, 368), (222, 338, 340, 368)), ((444, 338, 464, 368), (332, 338, 448, 368))]
SIGN = [(88, 83), (110, 87), (200, 90), (300, 91), (470, 91), (548, 89), (576, 84), (587, 103), (612, 123), (612, 150),
        (617, 172), (624, 173), (657, 200), (624, 230), (617, 232), (613, 250), (613, 279), (594, 288), (578, 319), (560, 312),
        (492, 307), (483, 325), (470, 361), (330, 361), (198, 361), (185, 325), (175, 307), (110, 311), (89, 319), (75, 293),
        (51, 280), (51, 250), (46, 231), (42, 230), (9, 200), (42, 172), (48, 172), (52, 150), (60, 128), (46, 116), (70, 116), (78, 102)]


def sign():
    """The painted "Wuber Eats" sign of the website's banner, cut out along its frame: 240 wide in the middle of 256 x 128."""
    im = Image.open(SIGN_SOURCE).convert("RGBA").crop((SIGN_AT[0], SIGN_AT[1], SIGN_AT[0] + 670, SIGN_AT[1] + 430))
    # the scrolls and jewels over and under the frame stand outside the cut: their stumps, sliced off flat, looked like torn bits.
    # A clean stretch of the same rail goes over them, top and bottom (from, to: left, top, right, bottom)
    for a, b in RAILS:
        bit = im.crop(a).resize((b[2] - b[0], b[3] - b[1]), Image.LANCZOS)
        soft = Image.new("L", bit.size, 255)
        for i in range(5):
            shade = 255 * (i + 1) // 6
            d = ImageDraw.Draw(soft)
            d.line((i, 0, i, bit.height), fill=shade)
            d.line((bit.width - 1 - i, 0, bit.width - 1 - i, bit.height), fill=shade)
        im.paste(bit, b[:2], soft)
    mask = Image.new("L", (im.width * 8, im.height * 8), 0)
    ImageDraw.Draw(mask).polygon([(x * 8, y * 8) for x, y in SIGN], fill=255)
    im.putalpha(mask.resize(im.size, Image.LANCZOS))
    im = im.crop((9, 83, 657, 362)).resize((240, 104), Image.LANCZOS)
    out = Image.new("RGBA", (256, 128), (0, 0, 0, 0))
    out.paste(im, (8, 12))
    return out


TEXTURES = [("eats_sign", lambda src: sign()),
            ("eats_gnome", lambda src: card_picture(128, src)),
            ("eats_head", lambda src: painted_head(64, src)),
            ("eats_head_flat", lambda src: flat_head(32))]


def build():
    src = source()
    out = []
    for name, make in TEXTURES:
        img = make(src)
        make_media.write_tga(img, os.path.join(make_media.OUT, name + ".tga"))
        make_media.check(name, img)
        out.append((name, img.size))
    return out


def sheet(path):
    src = source()
    rows = [(20, 18, 40, 255), (232, 222, 196, 255)]
    im = Image.new("RGBA", (560, 300), (0, 0, 0, 255))
    y = 10
    for bg in rows:
        row = Image.new("RGBA", (540, 140), bg)
        x = 10
        for s in (16, 24):
            row.alpha_composite(flat_head(s), (x, 10))
            x += s + 10
        for s in (32, 64):
            row.alpha_composite(painted_head(s, src), (x, 10))
            x += s + 10
        for s in (64, 128):
            row.alpha_composite(card_picture(s, src), (x, 10))
            x += s + 10
        im.alpha_composite(row, (10, y))
        y += 145
    im.save(path)


if __name__ == "__main__":
    for name, size in build():
        print("wrote Media/%s.tga %dx%d" % (name, size[0], size[1]))
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
