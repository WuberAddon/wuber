"""Tests for tools/art/badge_split.py.  python -m unittest tools.art.test_badge_split  (or python tools/art/test_badge_split.py)
Synthetic pictures only: no real art, no network, no ffmpeg."""
import hashlib
import os
import sys
import tempfile
import unittest

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import re  # noqa: E402

import badge_split as B  # noqa: E402
import greenkey as G  # noqa: E402

COLOURS = [(200, 40, 40), (230, 200, 40), (240, 120, 20), (80, 80, 200), (60, 200, 220), (40, 30, 50)]
# x, y, w, h of six badges, left to right, not all the same size
BOXES = [(20, 30, 60, 60), (120, 20, 70, 80), (220, 40, 50, 50), (300, 25, 64, 70), (400, 30, 60, 60), (500, 35, 56, 56)]


def six_on_green(path):
    img = np.zeros((140, 600, 3), dtype=np.uint8)
    img[...] = (0, 255, 0)
    for (x, y, w, h), col in zip(BOXES, COLOURS):
        img[y:y + h, x:x + w] = col
    img[5:7, 95:97] = (0, 0, 0)  # a speck between two badges: not a badge
    Image.fromarray(img).save(path)
    return img


class BadgeSplit(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()

    def tearDown(self):
        self.tmp.cleanup()

    def test_six_boxes_in_order(self):
        img = six_on_green(os.path.join(self.tmp.name, "six.png"))
        self.assertEqual(B.find_boxes(img), BOXES)

    def test_stills(self):
        src = os.path.join(self.tmp.name, "six.png")
        six_on_green(src)
        out = os.path.join(self.tmp.name, "out")
        self.assertEqual(B.main(["stills", src, out]), 0)
        for bid, col in zip(B.BADGE_IDS, COLOURS):
            path = os.path.join(out, "badge_%s.tga" % bid)
            self.assertEqual(os.path.getsize(path), 18 + 64 * 64 * 4)
            px = G.read_tga(path)
            self.assertEqual(tuple(px[32, 32]), col + (255,), bid)
            self.assertEqual(px[1, 1, 3], 0, "the margin round " + bid + " is clear")

    def test_wrong_count_refused(self):
        img = np.zeros((100, 300, 3), dtype=np.uint8)
        img[...] = (0, 255, 0)
        img[20:60, 20:60] = (200, 0, 0)
        img[20:60, 120:160] = (0, 0, 200)
        src = os.path.join(self.tmp.name, "two.png")
        Image.fromarray(img).save(src)
        with self.assertRaises(B.BadgeError):
            B.find_boxes(img)
        self.assertEqual(B.main(["stills", src, os.path.join(self.tmp.name, "o")]), 2)

    def make_run(self, i):
        """A 10-frame flipbook sheet (8 columns of 64, 512 x 128): frame j is the colour (i * 40, j * 20, 7)."""
        sheet = np.zeros((128, 512, 4), dtype=np.uint8)
        for j in range(10):
            r, c = divmod(j, 8)
            sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = (i * 40, j * 20, 7, 255)
        path = os.path.join(self.tmp.name, "run%d.tga" % i)
        G.write_tga(Image.fromarray(sheet, "RGBA"), path)
        return path

    def test_sheet_runs_at_badge_first(self):
        runs = [self.make_run(i) for i in range(6)]
        out = os.path.join(self.tmp.name, "badges.tga")
        self.assertEqual(B.main(["sheet"] + runs + ["--out", out]), 0)
        self.assertEqual(os.path.getsize(out), 18 + 512 * 512 * 4)
        px = G.read_tga(out)
        for i, bid in enumerate(B.BADGE_IDS):
            for j in range(10):
                r, c = divmod(B.BADGE_FIRST[bid] + j, 8)
                cell = px[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64]
                self.assertTrue((cell == (i * 40, j * 20, 7, 255)).all(), "%s frame %d" % (bid, j))
        for k in range(60, 64):
            r, c = divmod(k, 8)
            self.assertTrue((px[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] == 0).all(), "frame %d stays clear" % k)

    def test_sheet_wants_six(self):
        runs = [self.make_run(i) for i in range(5)]
        self.assertEqual(B.main(["sheet"] + runs + ["--out", os.path.join(self.tmp.name, "b.tga")]), 2)

    def test_table_matches_effects_lua(self):
        lua = os.path.join(HERE, "..", "..", "Wuber", "FX", "Effects.lua")
        if not os.path.exists(lua):
            self.skipTest("Wuber/FX/Effects.lua not found")
        with open(lua, encoding="utf-8") as f:
            m = re.search(r"local BADGE_FIRST = \{([^}]*)\}", f.read())
        self.assertIsNotNone(m)
        table = {k: int(v) for k, v in re.findall(r"(\w+) = (\d+)", m.group(1))}
        self.assertEqual(table, B.BADGE_FIRST)


if __name__ == "__main__":
    unittest.main()
