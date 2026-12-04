"""Tests for tools/art/crest.py.  python -m unittest tools.art.test_crest  (or python tools/art/test_crest.py)"""
import os
import sys
import tempfile
import unittest

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import crest as C  # noqa: E402


def read_tga(path):
    with open(path, "rb") as f:
        data = f.read()
    w = int.from_bytes(data[12:14], "little")
    h = int.from_bytes(data[14:16], "little")
    return data, w, h


def alpha_at(data, w, h, x, y):
    """alpha of pixel (x, y), y from the top (the file's rows run bottom-up)"""
    row = h - 1 - y
    return data[18 + (row * w + x) * 4 + 3]


class Crest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        # a synthetic square "logo": dark sky everywhere (the crest keeps dark parts opaque), a bright block in the middle
        img = Image.new("RGB", (256, 256), (8, 8, 20))
        for y in range(96, 160):
            for x in range(96, 160):
                img.putpixel((x, y), (250, 200, 60))
        self.src = os.path.join(self.tmp.name, "logo.png")
        img.save(self.src)

    def tearDown(self):
        self.tmp.cleanup()

    def test_tga_128_round(self):
        out = os.path.join(self.tmp.name, "crest.tga")
        self.assertEqual(C.main(["crest.py", self.src, "128", out, "--box", "0:0:256"]), 0)
        data, w, h = read_tga(out)
        self.assertEqual((w, h), (128, 128))
        self.assertEqual(data[2], 2, "uncompressed true-colour")
        self.assertEqual(data[16], 32, "32 bits a pixel")
        self.assertEqual(data[17] & 0x0F, 8, "8 alpha bits")
        self.assertEqual(len(data), 128 * 128 * 4 + 18, "size = w*h*4+18")
        for x, y in ((0, 0), (127, 0), (0, 127), (127, 127)):
            self.assertEqual(alpha_at(data, w, h, x, y), 0, "corner (%d,%d) clear" % (x, y))
        self.assertEqual(alpha_at(data, w, h, 64, 64), 255, "centre opaque")
        self.assertEqual(alpha_at(data, w, h, 64, 20), 255, "the dark sky inside the circle stays opaque")
        rim = [alpha_at(data, w, h, x, 64) for x in range(0, 4)]
        self.assertTrue(any(0 < a < 255 for a in rim), "a soft edge at the rim: %r" % rim)
        for p in C.PREVIEWS:
            prev = os.path.join(self.tmp.name, "crest-%d.png" % p)
            self.assertTrue(os.path.exists(prev), prev)
            self.assertEqual(Image.open(prev).size, (p, p))

    def test_box_outside_refused(self):
        with self.assertRaises(ValueError):
            C.crest(Image.open(self.src), 128, (200, 0, 100))

    def test_size_power_of_two(self):
        out = os.path.join(self.tmp.name, "x.tga")
        self.assertEqual(C.main(["crest.py", self.src, "100", out]), 2)
        self.assertFalse(os.path.exists(out))


if __name__ == "__main__":
    unittest.main()
