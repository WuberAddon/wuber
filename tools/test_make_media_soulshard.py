"""tools/make_media.py rebuilds Wuber/Media/soulshard.tga (the soul shard picture, design C) byte for byte, and the picture is
what the design says: 64 x 64, clear outside its glow, the four facets in their colours, the dark outline round them.
  python tools/test_make_media_soulshard.py   (needs Pillow and numpy)"""
import importlib.util
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

try:
    spec = importlib.util.spec_from_file_location("make_media", os.path.join(HERE, "make_media.py"))
    MM = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(MM)
    spec_rle = importlib.util.spec_from_file_location("tga_rle", os.path.join(HERE, "art", "tga_rle.py"))
    RLE = importlib.util.module_from_spec(spec_rle)
    spec_rle.loader.exec_module(RLE)
    from PIL import Image
except ImportError:  # no Pillow or numpy
    MM = None
    RLE = None

SHIPPED = os.path.join(ROOT, "Wuber", "Media", "soulshard.tga")


def px(img, x, y):
    """The pixel at design units (x, y) of the 16 x 16 box, the picture being 64 px (4 px a unit)."""
    return img.getpixel((int(x * 4), int(y * 4)))


def near(a, rgb, tol=4):
    return all(abs(a[i] - rgb[i]) <= tol for i in range(3))


@unittest.skipIf(MM is None, "Pillow is not installed")
class SoulShard(unittest.TestCase):
    def test_registered(self):
        self.assertIn("soulshard", dict(MM.TEXTURES))

    def test_rebuilds_byte_for_byte(self):
        fn = dict(MM.TEXTURES)["soulshard"]
        with tempfile.TemporaryDirectory() as d:
            out = os.path.join(d, "soulshard.tga")
            MM.write_tga(fn().convert("RGBA"), out)
            with open(out, "rb") as f:
                _, fresh_px, fw, fh, _ = RLE.decode_tga_raw(f.read())
        with open(SHIPPED, "rb") as f:
            _, shipped_px, sw, sh, _ = RLE.decode_tga_raw(f.read())
        self.assertEqual((fw, fh), (sw, sh))
        self.assertEqual(fresh_px, shipped_px, "Wuber/Media/soulshard.tga is not what make_media.py draws: run python tools/make_media.py soulshard")

    def test_the_design(self):
        img = Image.open(SHIPPED).convert("RGBA")
        self.assertEqual(img.size, (64, 64))
        for corner in ((0, 0), (63, 0), (0, 63), (63, 63)):
            self.assertEqual(img.getpixel(corner)[3], 0, "transparent outside the glow: %s" % (corner,))
        # the four facets, in the design's colours (points well inside each, clear of the outline and the highlight)
        for (x, y), rgb in (((11.0, 6.2), (0xff, 0x86, 0xf1)), ((5.5, 6.0), (0xd6, 0x2f, 0xc4)),
                            ((11.0, 10.0), (0x6e, 0x0f, 0x6a)), ((7.0, 11.5), (0xa3, 0x18, 0x9a))):
            p = px(img, x, y)
            self.assertEqual(p[3], 255, "facet at (%s, %s) is solid" % (x, y))
            self.assertTrue(near(p, rgb), "facet at (%s, %s) is %s, wanted %s" % (x, y, p[:3], rgb))
        # the highlight line down the top-right of the shard
        self.assertTrue(near(px(img, 8.7, 4.1), (0xff, 0xe6, 0xfb), 6), "highlight: %s" % (px(img, 8.7, 4.1),))
        # the outline: dark, just outside the polygon's edge half-way between (4, 10) and (9, 15) (the facets cover its inner half)
        edge = px(img, 6.2, 12.8)
        self.assertEqual(edge[3] > 200 and edge[0] < 0x60, True, "outline is dark: %s" % (edge,))
        # the glow: pink and see-through between the shard and the circle's edge, strongest nearest the middle, gone at the rim
        glow_in, glow_out = px(img, 2.0, 8.0), px(img, 0.3, 8.0)
        self.assertTrue(0 < glow_in[3] < 140, "glow alpha inside: %s" % (glow_in,))
        self.assertTrue(glow_out[3] < glow_in[3], "the glow fades towards the rim: %s then %s" % (glow_in[3], glow_out[3]))
        self.assertTrue(near(glow_in, (0xff, 0x4f, 0xe6), 6), "glow colour: %s" % (glow_in[:3],))


if __name__ == "__main__":
    unittest.main()
