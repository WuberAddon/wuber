"""Tests for tools/art/flipbook.py --green-key and --crop.  python -m unittest tools.art.test_flipbook_flags  (or python tools/art/test_flipbook_flags.py)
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
import flipbook as F  # noqa: E402
import greenkey as G  # noqa: E402

VIOLET = (60, 20, 90)
FRAMES = 12


def green_frames(folder):
    """160 x 120 frames on #00FF00: a violet square (60, 40, 40 x 40) that brightens, and a red bar at x 25-35."""
    os.makedirs(folder, exist_ok=True)
    for i in range(FRAMES):
        img = np.zeros((120, 160, 3), dtype=np.uint8)
        img[...] = (0, 255, 0)
        img[40:80, 60:100] = (60 + i, 20, 90 + i)
        img[50:70, 25:35] = (230, 0, 0)
        Image.fromarray(img).save(os.path.join(folder, "f%04d.png" % i))
    return folder


class FlipbookFlags(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.src = green_frames(os.path.join(cls.tmp.name, "src"))

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def run_tool(self, name, *extra):
        out = os.path.join(self.tmp.name, name + ".tga")
        argv = [self.src, "--frames", "8", "--cell", "32", "--cols", "4", "--blend", "0", "--out", out] + list(extra)
        return F.main(argv), out

    def cells(self, out):
        px = G.read_tga(out)
        self.assertEqual(px.shape[:2], (64, 128))
        return [px[r * 32:(r + 1) * 32, c * 32:(c + 1) * 32] for r in range(2) for c in range(4)]

    def no_spill(self, cell):
        g = cell[..., 1].astype(int)
        mx = np.maximum(cell[..., 0], cell[..., 2]).astype(int)
        self.assertFalse(((g > mx + 8) & (cell[..., 3] > 0)).any())

    def test_green_key_and_crop(self):
        rc, out = self.run_tool("gc", "--green-key", "--crop", "40:20:80:80")
        self.assertEqual(rc, 0)
        for cell in self.cells(out):
            self.assertEqual(cell[16, 16, 3], 255, "the violet square fills the middle")
            self.assertEqual(cell[1, 1, 3], 0, "green round it is clear")
            red = (cell[..., 0] > 150) & (cell[..., 2] < 60) & (cell[..., 3] > 0)
            self.assertFalse(red.any(), "the red bar lies outside the crop box")
            self.no_spill(cell)
        import json
        with open(os.path.join(self.tmp.name, "gc.json")) as f:
            rep = json.load(f)
        self.assertTrue(rep["green_key"])
        self.assertEqual(rep["crop"], [40, 20, 80, 80])
        self.assertIn('blend = "BLEND"', rep["sheets_line"])

    def test_without_crop_the_red_bar_shows(self):
        rc, out = self.run_tool("g", "--green-key")
        self.assertEqual(rc, 0)
        cell = self.cells(out)[0]
        red = (cell[..., 0] > 150) & (cell[..., 2] < 60) & (cell[..., 3] > 0)
        self.assertTrue(red.any(), "the centre square crop (x 20-140) holds the red bar")

    def test_crop_then_fit_pads_with_clear(self):
        rc, out = self.run_tool("gf", "--green-key", "--crop", "60:40:40:20", "--square", "fit")
        self.assertEqual(rc, 0)
        cell = self.cells(out)[0]
        self.assertEqual(cell[16, 16, 3], 255)
        self.assertEqual(cell[2, 16, 3], 0, "fit pads with green, keyed clear")

    def test_without_green_key_unchanged(self):
        rc, out = self.run_tool("plain")
        self.assertEqual(rc, 0)
        cell = self.cells(out)[0]
        self.assertTrue((cell[..., 3] == 255).all())
        self.assertEqual(tuple(cell[1, 1, :3]), (0, 255, 0))

    def test_refusals(self):
        self.assertEqual(self.run_tool("x1", "--crop", "100:0:100:100")[0], 2, "outside the source")
        self.assertEqual(self.run_tool("x2", "--crop", "1:2:3")[0], 2, "not x:y:w:h")
        self.assertEqual(self.run_tool("x3", "--crop", "0:0:0:5")[0], 2, "empty box")
        self.assertEqual(self.run_tool("x4", "--green-key", "--black-alpha")[0], 2)
        self.assertEqual(F.parse_crop("1:2:3:4"), (1, 2, 3, 4))


if __name__ == "__main__":
    unittest.main()
