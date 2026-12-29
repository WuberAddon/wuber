"""Wuber Eats: the Eats tab's glyph, Wuber/Media/eats_tab.tga (64 x 64, white, tinted by UI.Window as the other tabs').
    python tools/art/make_eats_tab.py

A covered dish: the dome with its knob and one light line, on a tray. Drawn 8 times as large and scaled down."""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import make_media  # noqa: E402  (write_tga, check, OUT)

K = 8


def draw():
    m = Image.new("L", (64 * K, 64 * K), 0)
    d = ImageDraw.Draw(m)

    def box(*v):
        return [x * K for x in v]

    d.ellipse(box(28, 9, 36, 17), fill=255)                          # the knob
    d.pieslice(box(9, 16, 55, 62), 180, 360, fill=255)               # the dome
    d.rounded_rectangle(box(4, 43, 60, 50), radius=3.5 * K, fill=255)  # the tray
    d.rectangle(box(0, 39, 64, 43), fill=0)                          # the gap between them
    d.arc(box(16, 23, 48, 55), 195, 250, fill=0, width=int(3.2 * K))  # the light on the dome
    m = m.resize((64, 64), Image.LANCZOS)
    img = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    img.putalpha(m)
    return img


if __name__ == "__main__":
    glyph = draw()
    make_media.write_tga(glyph, os.path.join(make_media.OUT, "eats_tab.tga"))
    make_media.check("eats_tab", glyph)
    print("eats_tab.tga written")
