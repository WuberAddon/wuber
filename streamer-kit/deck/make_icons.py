r"""Makes the key icons for the Wuber Streamer Kit in the Wuber look.
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)
Look: Night #0B0B16 background, thin Iron hi #3B3B4F outline, Gold #F9C53E icon and word, Red #FF5C7A only on the STOP key.
Violet is never used. Output: icons\72\NAME.png, icons\144\NAME.png and icons\contact-sheet.png. Run: python make_icons.py
Needs Pillow (python -m pip install pillow). The words use Windows' Segoe UI Bold (falling back to Arial Bold).
The icons are plain pictures: you can also draw your own in any editor and use the same file names."""
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
OUT = HERE / "icons"
NIGHT, GOLD, RED = "#0B0B16", "#F9C53E", "#FF5C7A"
IRON_HI, MUTED, TEXT, PANEL = "#3B3B4F", "#A7A4BA", "#ECEBF3", "#14141F"
S = 576  # drawing size; shrunk to 144 and 72
FONTS = Path(os.environ.get("WINDIR", "")) / "Fonts"
FONT = next((str(p) for p in (FONTS / "segoeuib.ttf", FONTS / "arialbd.ttf") if p.exists()), None)


def font(px):
    return ImageFont.truetype(FONT, int(px)) if FONT else ImageFont.load_default()


class G:
    """100-unit drawing box placed in the upper middle of the key."""

    def __init__(self, d, colour):
        self.d, self.c = d, colour
        self.k = S * 0.50 / 100
        self.x0, self.y0 = S * 0.25, S * 0.09
        self.w = max(2, int(7 * self.k))

    def p(self, x, y):
        return (self.x0 + x * self.k, self.y0 + y * self.k)

    def box(self, a, b, c, d):
        return [*self.p(a, b), *self.p(c, d)]

    def poly(self, pts, fill=None):
        self.d.polygon([self.p(*q) for q in pts], fill=fill or self.c)

    def line(self, a, b, c, d, w=None):
        self.d.line([*self.p(a, b), *self.p(c, d)], fill=self.c, width=w or self.w)

    def rect(self, a, b, c, d, r=0, fill=None, outline=None, w=None):
        self.d.rounded_rectangle(self.box(a, b, c, d), radius=r * self.k, fill=fill, outline=outline, width=w or self.w)

    def oval(self, a, b, c, d, fill=None, outline=None, w=None):
        self.d.ellipse(self.box(a, b, c, d), fill=fill, outline=outline, width=w or self.w)

    def arc(self, a, b, c, d, s, e, w=None):
        self.d.arc(self.box(a, b, c, d), s, e, fill=self.c, width=w or self.w)

    def text(self, x, y, s, px):
        f = font(px * self.k)
        self.d.text(self.p(x, y), s, font=f, fill=self.c, anchor="mm")


def bubble(g, filled):
    g.rect(8, 14, 92, 68, r=12, fill=g.c if filled else None, outline=g.c)
    g.poly([(24, 66), (24, 90), (48, 66)])


def glyph_golive(g): g.poly([(26, 10), (26, 90), (90, 50)])
def glyph_stop(g): g.rect(20, 20, 80, 80, r=8, fill=g.c)


def glyph_live(g):
    g.oval(38, 38, 62, 62, fill=g.c)
    g.arc(22, 22, 78, 78, 300, 60)
    g.arc(22, 22, 78, 78, 120, 240)
    g.arc(6, 6, 94, 94, 310, 50)
    g.arc(6, 6, 94, 94, 130, 230)


def glyph_afk(g):
    g.oval(14, 10, 86, 90, fill=g.c)
    g.d.ellipse(g.box(36, 2, 112, 78), fill=NIGHT)


def glyph_back(g):
    g.rect(36, 40, 92, 60, fill=g.c)
    g.poly([(44, 12), (6, 50), (44, 88)])


def glyph_privacy(g):
    g.rect(20, 46, 80, 92, r=8, fill=g.c)
    g.arc(30, 8, 70, 66, 180, 360, w=int(9 * g.k))
    g.oval(44, 62, 56, 74, fill=NIGHT)


def glyph_soon(g):
    g.oval(8, 8, 92, 92, outline=g.c)
    g.line(50, 50, 50, 22)
    g.line(50, 50, 70, 62)


def glyph_clip(g):
    g.rect(8, 12, 92, 36, r=4, fill=g.c)
    g.rect(12, 36, 88, 88, r=4, outline=g.c)
    for x in (24, 46, 68):
        g.poly([(x, 12), (x + 12, 12), (x + 4, 36), (x - 8, 36)], fill=NIGHT)


def glyph_mic(g):
    g.rect(34, 6, 66, 58, r=16, fill=g.c)
    g.arc(20, 26, 80, 78, 0, 180)
    g.line(50, 78, 50, 94)
    g.line(32, 94, 68, 94)


def glyph_speaker(g):
    g.poly([(6, 38), (28, 38), (52, 16), (52, 84), (28, 62), (6, 62)])
    g.arc(46, 32, 78, 68, -55, 55)
    g.arc(46, 16, 94, 84, -55, 55)


def glyph_note(g):
    g.oval(10, 62, 42, 88, fill=g.c)
    g.oval(56, 52, 88, 78, fill=g.c)
    g.line(40, 76, 40, 18)
    g.line(86, 66, 86, 10)
    g.poly([(40, 14), (88, 4), (88, 22), (40, 32)])


def glyph_hide(g):
    bubble(g, False)
    g.line(10, 92, 90, 8, w=int(10 * g.k))


def glyph_pop(g):
    bubble(g, True)
    g.d.line([*g.p(50, 24), *g.p(50, 44)], fill=NIGHT, width=g.w)
    g.oval(46, 50, 54, 58, fill=NIGHT)


def glyph_unhide(g):
    bubble(g, False)
    g.line(36, 28, 64, 52)
    g.line(64, 28, 36, 52)


def glyph_rec(g):
    g.oval(10, 10, 90, 90, outline=g.c)
    g.oval(30, 30, 70, 70, fill=g.c)


def glyph_buffer(g):
    g.arc(12, 12, 88, 88, 20, 320)
    g.poly([(66, 4), (96, 30), (62, 40)])


def glyph_mark(g):
    g.line(24, 8, 24, 94, w=int(9 * g.k))
    g.poly([(24, 10), (88, 28), (24, 52)])


# name -> (word, glyph, kind)   kind: "" normal, "red" STOP
KEYS = {
    "golive": ("START", glyph_golive, ""), "stoplive": ("STOP", glyph_stop, "red"),
    "live": ("LIVE", glyph_live, ""), "afk": ("AFK", glyph_afk, ""), "back": ("BACK", glyph_back, ""),
    "privacy": ("PRIVACY", glyph_privacy, ""), "soon": ("SOON", glyph_soon, ""), "clip": ("CLIP", glyph_clip, ""),
    "mic": ("MIC", glyph_mic, ""), "gamesnd": ("GAME", glyph_speaker, ""), "music": ("MUSIC", glyph_note, ""),
    "hidechat": ("HIDE", glyph_hide, ""), "chatpop": ("POP", glyph_pop, ""), "chatoff": ("UNHIDE", glyph_unhide, ""),
    "rec": ("REC", glyph_rec, ""), "buffer": ("BUFFER", glyph_buffer, ""), "mark": ("MARK", glyph_mark, ""),
}


def fit_word(d, word, maxw, start):
    px = start
    while px > 12:
        f = font(px)
        if d.textlength(word, font=f) <= maxw:
            return f
        px -= 4
    return font(12)


def make(name):
    word, fn, kind = KEYS[name]
    im = Image.new("RGB", (S, S), NIGHT)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([6, 6, S - 7, S - 7], radius=S * 0.12, outline=IRON_HI, width=7)
    colour = RED if kind == "red" else GOLD
    fn(G(d, colour))
    f = fit_word(d, word, S * 0.80, S * 0.19)
    d.text((S / 2, S * 0.83), word, font=f, fill=colour, anchor="mm")
    return im


def main():
    for size in (72, 144):
        (OUT / str(size)).mkdir(parents=True, exist_ok=True)
    names = list(KEYS)
    for n in names:
        im = make(n)
        for size in (72, 144):
            im.resize((size, size), Image.LANCZOS).save(OUT / str(size) / (n + ".png"))
    # contact sheet: 9 columns, captions are the file names
    cols, cell, gap, cap = 9, 144, 22, 30
    rows = math.ceil(len(names) / cols)
    W = cols * (cell + gap) + gap
    H = 70 + rows * (cell + cap + gap)
    sheet = Image.new("RGB", (W, H), "#08080f")
    d = ImageDraw.Draw(sheet)
    d.text((gap, 20), "Stream Deck key icons: Wuber look (Night, Gold, Red for STOP only)", font=font(24), fill=TEXT)
    for i, n in enumerate(names):
        r, c = divmod(i, cols)
        x, y = gap + c * (cell + gap), 70 + r * (cell + cap + gap)
        sheet.paste(Image.open(OUT / "144" / (n + ".png")), (x, y))
        d.text((x + cell / 2, y + cell + 14), n, font=font(16), fill=MUTED, anchor="mm")
    sheet.save(OUT / "contact-sheet.png")
    print("made %d icons x 2 sizes + contact-sheet.png in %s (font: %s)" % (len(names), OUT, FONT))


if __name__ == "__main__":
    main()
