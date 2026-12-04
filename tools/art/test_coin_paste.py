"""Tests for tools/art/coin_paste.py.  python -m unittest tools.art.test_coin_paste  (or python tools/art/test_coin_paste.py)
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
import coin_paste as C  # noqa: E402
import greenkey as G  # noqa: E402


def sha(a):
    return hashlib.sha256(np.ascontiguousarray(a).tobytes()).hexdigest()


class CoinPaste(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        rng = np.random.default_rng(3)
        self.parts_px = rng.integers(0, 256, size=(256, 512, 4), dtype=np.uint8)
        self.strip_px = rng.integers(0, 256, size=(64, 512, 4), dtype=np.uint8)
        self.parts = os.path.join(self.tmp.name, "parts.tga")
        self.strip = os.path.join(self.tmp.name, "strip.tga")
        G.write_tga(Image.fromarray(self.parts_px, "RGBA"), self.parts)
        G.write_tga(Image.fromarray(self.strip_px, "RGBA"), self.strip)

    def tearDown(self):
        self.tmp.cleanup()

    def check(self, before_bytes, out):
        after = G.read_tga(out)
        self.assertEqual(sha(after[:192]), sha(self.parts_px[:192]), "rows 0-191 hash the same")
        self.assertTrue((after[192:] == self.strip_px).all(), "rows 192-255 are the strip")
        with open(out, "rb") as f:
            data = f.read()
        self.assertEqual(len(data), len(before_bytes))
        self.assertEqual(data[:18], before_bytes[:18], "header unchanged")
        return data

    def test_in_place_bottom_up(self):
        with open(self.parts, "rb") as f:
            before = f.read()
        self.assertEqual(C.main([self.strip, self.parts]), 0)
        data = self.check(before, self.parts)
        stride = 512 * 4
        # bottom-up: image rows 0-191 are the last 192 rows of the file, byte for byte
        self.assertEqual(data[18 + 64 * stride:], before[18 + 64 * stride:])

    def test_out_file_top_down(self):
        head = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 1, 32, 0x28])
        with open(self.parts, "wb") as f:
            f.write(head + self.parts_px[..., [2, 1, 0, 3]].tobytes())
        with open(self.parts, "rb") as f:
            before = f.read()
        out = os.path.join(self.tmp.name, "new.tga")
        self.assertEqual(C.main([self.strip, self.parts, "--out", out]), 0)
        data = self.check(before, out)
        self.assertEqual(data[:18 + 192 * 512 * 4], before[:18 + 192 * 512 * 4])
        with open(self.parts, "rb") as f:
            self.assertEqual(f.read(), before, "without in place, parts.tga is not touched")

    def test_wrong_sizes_refused(self):
        with open(self.parts, "rb") as f:
            before = f.read()
        small = os.path.join(self.tmp.name, "small.tga")
        G.write_tga(Image.new("RGBA", (256, 64)), small)
        self.assertEqual(C.main([small, self.parts]), 2)
        with open(self.parts, "rb") as f:
            self.assertEqual(f.read(), before)
        wrong = os.path.join(self.tmp.name, "wrong_parts.tga")
        G.write_tga(Image.new("RGBA", (512, 512)), wrong)
        self.assertEqual(C.main([self.strip, wrong]), 2)


if __name__ == "__main__":
    unittest.main()
