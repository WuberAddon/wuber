"""Tests for tools/art/contact.py.  python -m unittest tools.art.test_contact  (skipped without ffmpeg)"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import contact as K  # noqa: E402


class FilterLine(unittest.TestCase):
    def test_filter_matches_the_plan(self):
        f = K.contact_filter(2, 160, 8, 2)
        self.assertTrue(f.startswith("fps=2,crop="))
        self.assertIn("scale=160:160", f)
        self.assertTrue(f.endswith("tile=8x2"))

    def test_missing_clip(self):
        if not shutil.which("ffmpeg"):
            self.skipTest("ffmpeg is not on PATH")
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(K.main([os.path.join(d, "none.mp4"), os.path.join(d, "o.png")]), 2)


@unittest.skipUnless(shutil.which("ffmpeg"), "ffmpeg is not on PATH")
class ContactSheet(unittest.TestCase):
    def test_sheet_size_and_tiles(self):
        from PIL import Image
        with tempfile.TemporaryDirectory() as d:
            clip = os.path.join(d, "clip.mp4")
            # 8 s, 16:9, 24 fps, like a Flow clip; the picture changes each second (a test pattern counter)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "testsrc=size=320x180:rate=24:duration=8",
                            "-c:v", "mpeg4", "-q:v", "3", "-pix_fmt", "yuv420p", clip], check=True)
            out = os.path.join(d, "contact.png")
            self.assertEqual(K.main([clip, out]), 0)
            with Image.open(out) as im:
                self.assertEqual(im.size, (8 * 160, 2 * 160))
                first = im.crop((0, 0, 160, 160)).convert("L")
                last = im.crop((7 * 160, 160, 8 * 160, 320)).convert("L")
                self.assertNotEqual(list(first.getdata()), list(last.getdata()), "the tiles come from different times")
            small = os.path.join(d, "small.png")
            self.assertEqual(K.main([clip, small, "--fps", "1", "--size", "32", "--cols", "4", "--rows", "2"]), 0)
            with Image.open(small) as im:
                self.assertEqual(im.size, (128, 64))


class SkipsWithoutFfmpeg(unittest.TestCase):
    def test_clean_skip(self):
        env = dict(os.environ)
        env["PATH"] = tempfile.gettempdir()  # a folder with no ffmpeg in it
        res = subprocess.run([sys.executable, "-m", "unittest", "-v", "test_contact.ContactSheet"], cwd=HERE, env=env,
                             capture_output=True, text=True)
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn("skipped", res.stderr)
        self.assertIn("ffmpeg is not on PATH", res.stderr)


if __name__ == "__main__":
    unittest.main()
