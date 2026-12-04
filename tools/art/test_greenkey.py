"""Tests for tools/art/greenkey.py.  python -m unittest tools.art.test_greenkey  (or python tools/art/test_greenkey.py)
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
import greenkey as G  # noqa: E402

VIOLET = (60, 20, 90)


def disc_on_green(size=256, radius=80, outline=8):
    """A dark violet disc with a black outline on #00FF00, plus a little noise on the green."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float64)
    r = np.sqrt((xx - size / 2.0) ** 2 + (yy - size / 2.0) ** 2)
    rng = np.random.default_rng(7)
    img = np.zeros((size, size, 3), dtype=np.float64)
    img[...] = (0, 255, 0)
    img += rng.integers(-12, 13, size=img.shape)
    img[r < radius + outline] = (0, 0, 0)
    img[r < radius] = VIOLET
    return np.clip(img, 0, 255).astype(np.uint8), r


class GreenKey(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()

    def tearDown(self):
        self.tmp.cleanup()

    def check_key(self, rgba, r, radius, outline):
        a = rgba[..., 3].astype(int)
        self.assertTrue((a[r < radius - 3] == 255).all(), "disc opaque")
        ring = (r > radius + 2) & (r < radius + outline - 2)
        self.assertTrue((a[ring] == 255).all(), "black outline opaque (dark stays solid)")
        self.assertTrue((a[r > radius + outline + 3] == 0).all(), "background clear")
        seen = a > 0
        g = rgba[..., 1].astype(int)
        mx = np.maximum(rgba[..., 0], rgba[..., 2]).astype(int)
        self.assertFalse(((g > mx + 8) & seen).any(), "no green spill on any visible pixel")
        edge = seen & G.grow(a < 255, 2)
        self.assertTrue(edge.any(), "there is an edge to check")

    def test_key_full_size(self):
        img, r = disc_on_green()
        self.check_key(G.key_rgba(img), r, 80, 8)

    def test_soft_edge(self):
        img, r = disc_on_green()
        half = np.asarray(Image.fromarray(img).resize((128, 128), Image.LANCZOS))
        a = G.key_rgba(half)[..., 3]
        self.assertTrue(((a > 0) & (a < 255)).any(), "a resized edge gets in-between alpha, not a hard cut")

    def test_still_tga(self):
        img, _ = disc_on_green()
        src = os.path.join(self.tmp.name, "in.png")
        Image.fromarray(img).save(src)
        out = os.path.join(self.tmp.name, "out.tga")
        self.assertEqual(G.main([src, "128", out]), 0)
        self.assertEqual(os.path.getsize(out), 18 + 128 * 128 * 4)
        with open(out, "rb") as f:
            head = f.read(18)
        self.assertEqual((head[2], head[16], head[17] & 0x0F), (2, 32, 8))
        px = G.read_tga(out)
        yy, xx = np.mgrid[0:128, 0:128].astype(np.float64)
        r = np.sqrt((xx - 64.0) ** 2 + (yy - 64.0) ** 2) * 2.0  # back in 256 px units
        self.check_key(px, r, 80, 8)
        self.assertEqual(tuple(px[64, 64, :3]), VIOLET)

    def test_not_square_is_padded_not_cut(self):
        img = np.zeros((64, 128, 3), dtype=np.uint8)
        img[...] = (0, 255, 0)
        img[:, :8] = VIOLET  # at the far left edge: a cut would lose it
        src = os.path.join(self.tmp.name, "wide.png")
        Image.fromarray(img).save(src)
        out = os.path.join(self.tmp.name, "wide.tga")
        self.assertEqual(G.main([src, "128", out]), 0)
        px = G.read_tga(out)
        self.assertEqual(px[64, 2, 3], 255)
        self.assertEqual(px[2, 64, 3], 0, "the padding is green, so clear")

    def test_bad_size(self):
        self.assertEqual(G.main(["a.png", "100", "b.tga"]), 2)

    def test_read_tga_top_down(self):
        rgba = np.arange(4 * 2 * 4, dtype=np.uint8).reshape(2, 4, 4)
        path = os.path.join(self.tmp.name, "td.tga")
        head = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 2, 0, 32, 0x28])
        with open(path, "wb") as f:
            f.write(head + rgba[..., [2, 1, 0, 3]].tobytes())
        self.assertTrue((G.read_tga(path) == rgba).all())
        G.write_tga(Image.fromarray(rgba, "RGBA"), path)
        self.assertTrue((G.read_tga(path) == rgba).all())


if __name__ == "__main__":
    unittest.main()
