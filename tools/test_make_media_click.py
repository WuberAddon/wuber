"""tools/make_media.py rebuilds Wuber/Media/click.tga (the glyph of a portal click) byte for byte.
  python tools/test_make_media_click.py   (needs Pillow)"""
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
except ImportError:  # no Pillow
    MM = None
    RLE = None


@unittest.skipIf(MM is None, "Pillow is not installed")
class ClickGlyph(unittest.TestCase):
    def test_registered(self):
        self.assertIn("click", dict(MM.TEXTURES))

    def test_rebuilds_byte_for_byte(self):
        fn = dict(MM.TEXTURES)["click"]
        with tempfile.TemporaryDirectory() as d:
            out = os.path.join(d, "click.tga")
            MM.write_tga(fn().convert("RGBA"), out)
            with open(out, "rb") as f:
                _, fresh_px, fw, fh, _ = RLE.decode_tga_raw(f.read())
        with open(os.path.join(ROOT, "Wuber", "Media", "click.tga"), "rb") as f:
            _, shipped_px, sw, sh, _ = RLE.decode_tga_raw(f.read())
        self.assertEqual((fw, fh), (sw, sh))
        self.assertEqual(fresh_px, shipped_px, "Wuber/Media/click.tga is not what make_media.py draws: run python tools/make_media.py click")


if __name__ == "__main__":
    unittest.main()
