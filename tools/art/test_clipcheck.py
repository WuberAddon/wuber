"""Tests for tools/art/clipcheck.py, on synthetic sheets.  python -m unittest tools.art.test_clipcheck"""
import contextlib
import io
import json
import os
import struct
import sys
import tempfile
import unittest

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import clipcheck as C  # noqa: E402

FAKE_EFFECTS = """local _, W = ...
local FX = {}
local SHEETS = {
	one = { file = "one", w = 256, h = 256, cell = 64, cols = 4, blend = "ADD" },
	spin = { file = "spin", w = 256, h = 128, cell = 64, cols = 4, blend = "BLEND" },
	strip = { file = "parts", w = 256, h = 128, cell = 32, cols = 8, y0 = 96, blend = "BLEND" },
}
local BOOKS = {
	one = { sheet = "one", first = 0, count = 16, fps = 20 },
	spin = { sheet = "spin", first = 0, count = 8, fps = 16, loop = true },
	strip = { sheet = "strip", first = 0, count = 8, fps = 16, loop = true },
}
local RUNS = { a = 0, b = 4 }
for id, first in pairs(RUNS) do
	BOOKS["run_" .. id] = { sheet = "spin", first = first, count = 4, fps = 12, loop = true }
end
BOOKS.later = { sheet = "one", first = 4, count = 8, fps = 20 }
function FX.SheetInfo(name) return SHEETS[name] end
CreateFrame("Frame")  -- never reached by the tool
"""


def tga_bytes(px, itype=2, bits=32, desc=0x08, extra=b""):
    """px: RGBA (h, w, 4) top row first; written bottom-up like tools/make_media.py."""
    h, w = px.shape[:2]
    hdr = struct.pack("<BBBHHBHHHHBB", 0, 0, itype, 0, 0, 0, 0, 0, w, h, bits, desc)
    return hdr + np.ascontiguousarray(px[::-1][..., [2, 1, 0, 3]]).tobytes() + extra


def disc(cell, phase, bright=1.0):
    """A bright dot that goes round a circle: phase 0..1 is one turn, so a sequence of them loops cleanly."""
    yy, xx = np.mgrid[0:cell, 0:cell].astype(np.float64)
    a = phase * 2 * np.pi
    cx, cy = cell / 2 + cell * 0.25 * np.cos(a), cell / 2 + cell * 0.25 * np.sin(a)
    v = np.clip(1.0 - np.hypot(xx - cx, yy - cy) / (cell * 0.2), 0, 1) * bright
    out = np.zeros((cell, cell, 4), dtype=np.uint8)
    out[..., 0] = 255
    out[..., 1] = 120
    out[..., 2] = 255
    out[..., 3] = np.rint(v * 255).astype(np.uint8)
    return out


def sheet(w, h, cell, cols, frames, y0=0):
    px = np.zeros((h, w, 4), dtype=np.uint8)
    for i, f in enumerate(frames):
        r, c = divmod(i, cols)
        px[y0 + r * cell:y0 + (r + 1) * cell, c * cell:(c + 1) * cell] = f
    return px


class ClipCheck(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.effects = cls.path("Effects.lua")
        with open(cls.effects, "w") as f:
            f.write(FAKE_EFFECTS)
        cls.has_lua = C.find_lua() is not None

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    @classmethod
    def path(cls, name):
        return os.path.join(cls.tmp.name, name)

    def put(self, name, data):
        p = self.path(name)
        with open(p, "wb") as f:
            f.write(data)
        return p

    def check(self, *argv):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            rc = C.main(list(argv))
        return rc, out.getvalue() + err.getvalue()

    def need_lua(self):
        if not self.has_lua:
            self.skipTest("no Lua 5.1 (lua5.1 or WUBER_LUA)")

    # ----- every file ------------------------------------------------------------------------------

    def oneshot_px(self, fade=True):
        frames = [disc(64, i / 16.0, bright=(1.0 - i / 15.0) if fade else 1.0) for i in range(16)]
        return sheet(256, 256, 64, 4, frames)

    def test_good_oneshot_from_args(self):
        p = self.put("good.tga", tga_bytes(self.oneshot_px()))
        rc, out = self.check(p, "--kind", "oneshot", "--frames", "16", "--cell", "64", "--cols", "4")
        self.assertEqual(rc, 0, out)
        for name in ("format", "bits", "alpha", "sides", "size", "grid", "ends dark"):
            self.assertIn("PASS " + name + ":", out)

    def test_compressed_refused(self):
        p = self.put("rle.tga", tga_bytes(self.oneshot_px(), itype=10))
        rc, out = self.check(p, "--kind", "still")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL format:", out)

    def test_24_bit_refused(self):
        px = self.oneshot_px()
        h, w = px.shape[:2]
        data = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 24, 0) + px[..., :3].tobytes()
        rc, out = self.check(self.put("rgb.tga", data), "--kind", "still")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL bits:", out)
        self.assertIn("FAIL alpha:", out)
        self.assertIn("FAIL size:", out)

    def test_alpha_bits_refused(self):
        rc, out = self.check(self.put("a0.tga", tga_bytes(self.oneshot_px(), desc=0x00)), "--kind", "still")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL alpha:", out)

    def test_not_pow2_refused(self):
        px = np.zeros((96, 128, 4), dtype=np.uint8)
        rc, out = self.check(self.put("np2.tga", tga_bytes(px)), "--kind", "still")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL sides:", out)

    def test_extra_bytes_refused(self):
        rc, out = self.check(self.put("foot.tga", tga_bytes(self.oneshot_px(), extra=b"TRUEVISION-XFILE.\0")), "--kind", "still")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL size:", out)
        self.assertIn("want 262162", out)

    # ----- one-shots and loops ----------------------------------------------------------------------

    def test_oneshot_not_dark_fails(self):
        p = self.put("bright.tga", tga_bytes(self.oneshot_px(fade=False)))
        rc, out = self.check(p, "--kind", "oneshot", "--frames", "16", "--cell", "64", "--cols", "4")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL ends dark:", out)

    def test_grid_too_small(self):
        p = self.put("grid.tga", tga_bytes(self.oneshot_px()))
        rc, out = self.check(p, "--kind", "oneshot", "--frames", "20", "--cell", "64", "--cols", "4")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL grid:", out)

    def test_sheet_kind_needs_grid(self):
        p = self.put("nogrid.tga", tga_bytes(self.oneshot_px()))
        rc, out = self.check(p, "--kind", "loop")
        self.assertEqual(rc, 2)
        self.assertIn("needs --book", out)

    def loop_px(self, clean=True):
        frames = [disc(64, i / 8.0 if clean else i / 16.0) for i in range(8)]
        return sheet(256, 128, 64, 4, frames)

    def test_loop_seam_from_sheet(self):
        p = self.put("loop.tga", tga_bytes(self.loop_px(True)))
        rc, out = self.check(p, "--kind", "loop", "--frames", "8", "--cell", "64", "--cols", "4")
        self.assertEqual(rc, 0, out)
        self.assertIn("worked out from the sheet", out)
        p = self.put("halfloop.tga", tga_bytes(self.loop_px(False)))
        rc, out = self.check(p, "--kind", "loop", "--frames", "8", "--cell", "64", "--cols", "4")
        self.assertEqual(rc, 1, out)
        self.assertIn("FAIL seam:", out)

    def test_loop_seam_from_flipbook_report(self):
        p = self.put("rep.tga", tga_bytes(self.loop_px(False)))  # the sheet alone would fail
        with open(self.path("rep.json"), "w") as f:
            json.dump({"seam_after": {"ratio": 1.2}}, f)
        rc, out = self.check(p, "--kind", "loop", "--frames", "8", "--cell", "64", "--cols", "4")
        self.assertEqual(rc, 0, out)
        self.assertIn("ratio 1.20 from rep.json", out)
        with open(self.path("bad.json"), "w") as f:
            json.dump({"seam_after": {"ratio": 1.7}}, f)
        rc, out = self.check(p, "--kind", "loop", "--frames", "8", "--cell", "64", "--cols", "4", "--report", self.path("bad.json"))
        self.assertEqual(rc, 1)
        self.assertIn("FAIL seam: ratio 1.70", out)

    # ----- stills ------------------------------------------------------------------------------------

    def still_px(self, corner_alpha=0):
        px = np.zeros((128, 128, 4), dtype=np.uint8)
        yy, xx = np.mgrid[0:128, 0:128]
        inside = np.hypot(xx - 64, yy - 64) < 50
        px[inside] = (200, 80, 255, 255)
        px[0, 127, 3] = corner_alpha
        return px

    def test_still_previews(self):
        p = self.put("mark.tga", tga_bytes(self.still_px()))
        out_dir = self.path("prev")
        rc, out = self.check(p, "--kind", "still", "--preview-dir", out_dir)
        self.assertEqual(rc, 0, out)
        from PIL import Image
        for s in (16, 40):
            q = os.path.join(out_dir, "mark_%d.png" % s)
            self.assertTrue(os.path.isfile(q), q)
            with Image.open(q) as im:
                self.assertEqual(im.size, (s, s))
                self.assertGreater(im.getpixel((s // 2, s // 2))[0], 120, "the mark shows in the middle")

    def test_previews_never_into_wuber(self):
        self.assertEqual(C.preview_dir_for(os.path.join("x", "Wuber", "Media", "a.tga"), None), tempfile.gettempdir())
        self.assertEqual(C.preview_dir_for(self.path("a.tga"), None), self.tmp.name)
        self.assertEqual(C.preview_dir_for(os.path.join("x", "Wuber", "a.tga"), "given"), "given")

    def test_corners(self):
        p = self.put("clear.tga", tga_bytes(self.still_px()))
        rc, out = self.check(p, "--kind", "still", "--corners", "--preview-dir", self.path("prev"))
        self.assertEqual(rc, 0, out)
        self.assertIn("PASS corners:", out)
        p = self.put("dirty.tga", tga_bytes(self.still_px(corner_alpha=9)))
        rc, out = self.check(p, "--kind", "still", "--corners", "--preview-dir", self.path("prev"))
        self.assertEqual(rc, 1)
        self.assertIn("FAIL corners: not clear: 127,0=9", out)

    # ----- the Effects.lua tables -------------------------------------------------------------------

    def test_tables_from_fake_effects(self):
        self.need_lua()
        t = C.read_tables(self.effects)
        self.assertEqual(t["sheets"]["one"]["w"], 256)
        self.assertEqual(t["sheets"]["strip"]["y0"], 96)
        self.assertEqual(t["books"]["spin"]["loop"], True)
        self.assertEqual(t["books"]["run_b"]["first"], 4, "books added by a loop are read too")
        self.assertEqual(t["books"]["later"]["count"], 8, "BOOKS.x = lines are read too")

    def test_book_checks(self):
        self.need_lua()
        p = self.put("one.tga", tga_bytes(self.oneshot_px()))
        rc, out = self.check(p, "--kind", "oneshot", "--book", "one", "--effects", self.effects, "--frames", "16")
        self.assertEqual(rc, 0, out)
        self.assertIn("PASS book count:", out)
        rc, out = self.check(p, "--kind", "oneshot", "--book", "one", "--effects", self.effects, "--frames", "12", "--cell", "32")
        self.assertEqual(rc, 1)
        self.assertIn("FAIL book count: given 12, Effects.lua has 16", out)
        self.assertIn("FAIL book cell: given 32, Effects.lua has 64", out)
        rc, out = self.check(p, "--kind", "oneshot", "--book", "spin", "--effects", self.effects)
        self.assertEqual(rc, 1)
        self.assertIn("FAIL sheet size: SHEETS.spin says 256 x 128, the file is 256 x 256", out)
        rc, out = self.check(p, "--kind", "oneshot", "--book", "nope", "--effects", self.effects)
        self.assertEqual(rc, 2)
        self.assertIn("no BOOKS entry named 'nope'", out)

    def test_book_with_y0(self):
        self.need_lua()
        frames = [disc(32, i / 8.0) for i in range(8)]
        px = sheet(256, 128, 32, 8, frames, y0=96)
        px[:96, :, :] = 255  # the rows above y0 belong to other art
        p = self.put("parts.tga", tga_bytes(px))
        rc, out = self.check(p, "--kind", "loop", "--book", "strip", "--effects", self.effects)
        self.assertEqual(rc, 0, out)
        self.assertIn("(from y 96)", out)

    def test_book_run_inside_sheet(self):
        self.need_lua()
        frames = [disc(64, (i % 4) / 4.0) for i in range(8)]
        p = self.put("spin.tga", tga_bytes(sheet(256, 128, 64, 4, frames)))
        rc, out = self.check(p, "--kind", "loop", "--book", "run_b", "--effects", self.effects)
        self.assertEqual(rc, 0, out)
        self.assertIn("frames 4 to 7", out)

    def test_bad_effects_file(self):
        self.need_lua()
        bad = self.put("Bad.lua", b"local SHEETS = 1\n")
        with self.assertRaises(C.CheckError):
            C.read_tables(bad)

    def test_real_effects_tables(self):
        self.need_lua()
        if not os.path.isfile(C.EFFECTS):
            self.skipTest("no Wuber/FX/Effects.lua here")
        t = C.read_tables()
        for name, book in t["books"].items():
            self.assertIn(book["sheet"], t["sheets"], "BOOKS.%s names a sheet SHEETS has" % name)
        self.assertIn("badge_bolt", t["books"], "the badge books made by the loop")


if __name__ == "__main__":
    unittest.main()
