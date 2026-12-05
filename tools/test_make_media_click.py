"""tools/make_media.py rebuilds Wuber/Media/click.tga (the Clickers tab glyph) byte for byte.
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
except ImportError:  # no Pillow
    MM = None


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
                fresh = f.read()
        with open(os.path.join(ROOT, "Wuber", "Media", "click.tga"), "rb") as f:
            shipped = f.read()
        self.assertEqual(fresh, shipped, "Wuber/Media/click.tga is not what make_media.py draws: run python tools/make_media.py click")


if __name__ == "__main__":
    unittest.main()
