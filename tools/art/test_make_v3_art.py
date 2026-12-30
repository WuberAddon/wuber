#!/usr/bin/env python3
"""The shared pictures of version 3: python tools/art/test_make_v3_art.py (about 20 seconds). No game, no network."""
import importlib.util
import os
import re
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))


def load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


try:
    import numpy as np
    import scipy  # noqa: F401
    from PIL import Image
    A = load("make_v3_art")
except ImportError:
    A = None
RLE = load("tga_rle")


def alpha_on_disk(name):
    with Image.open(os.path.join(A.OUT, name + ".tga")) as im:
        return np.asarray(im.convert("RGBA")).astype(int)


@unittest.skipIf(A is None, "needs Pillow, numpy and scipy")
class V3Art(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pictures = A.pictures()
        cls.table = A.lua_table()

    def places(self, kind):
        text = re.search(r'\t%s = "([^"]*)"' % re.escape(kind), self.table).group(1)
        return {int(n): tuple(int(v) for v in rest.split(",")) for n, rest in (p.split("=") for p in text.split())}

    def test_the_folder_holds_what_the_script_draws(self):
        names = {f[:-4] for f in os.listdir(A.OUT)}
        self.assertEqual(names, set(self.pictures))
        for name, draw in self.pictures.items():
            alpha, rgb = draw()
            got = alpha_on_disk(name)
            # other versions of the picture libraries may round a step differently
            self.assertLessEqual(np.abs(got[..., 3] - np.clip(alpha, 0, 1) * 255).max(), 2.5, name)
            if rgb is None:
                self.assertTrue((got[..., :3] == 255).all(), name + " must be white: the game gives it its colour")
            else:
                self.assertTrue(name.endswith("_own"), name)

    def test_the_game_can_read_every_file(self):
        for name in self.pictures:
            with open(os.path.join(A.OUT, name + ".tga"), "rb") as f:
                raw = f.read()
            head, pixels, w, h, _ = RLE.decode_tga_raw(raw)
            self.assertEqual((raw[2], raw[16], raw[17]), (10, 32, 8), name)
            self.assertLessEqual(max(w, h), 1024, name)
            self.assertEqual((w & (w - 1), h & (h - 1)), (0, 0), name)
            self.assertEqual(len(pixels), w * h * 4, name)

    def test_every_corner_and_line_is_exact_and_stands_free(self):
        want = [("corner", "corner", r, A.corner(r)) for r in A.CORNER]
        for t, radii in A.EDGE.items():
            want += [("edge%d" % t, "edge" if t < 3 else "edge_thick", r, A.edge(r, t)) for r in radii]
        want += [("lip", "edge", r, A.lip(r)) for r in A.LIP]
        sheets, places = {}, {}
        for kind, name, r, shape in want:
            sheet = sheets.setdefault(name, alpha_on_disk(name)[..., 3])
            x, y = places.setdefault(kind, self.places(kind))[r]
            n = shape.shape[0]
            self.assertLessEqual(np.abs(sheet[y:y + n, x:x + n] - shape * 255).max(), 1, "%s %d" % (kind, r))
            # one empty pixel all round, so nothing of a neighbour is picked up
            frame = sheet[y - 1:y + n + 1, x - 1:x + n + 1].copy()
            frame[1:-1, 1:-1] = 0
            self.assertEqual(frame.max(), 0, "%s %d" % (kind, r))

    def test_four_corners_make_a_whole_disc(self):
        for r in (6, 13, 34, 77, 128):
            q = A.corner(r)[:r, :r]
            whole = np.block([[q, q[:, ::-1]], [q[::-1], q[::-1, ::-1]]])
            self.assertLess(np.abs(whole - A.disc(2 * r)).max(), 1e-9)
            for t in (1, 2, 3, 4):
                line = A.edge(r, t)[:r, :r]
                self.assertAlmostEqual(line[r - 1].sum(), t, delta=0.1)    # as thick where it meets the straight run

    def test_masks_reach_their_rim_and_moving_layers_repeat(self):
        for frac, size in A.HOLES:
            h = A.hole(frac, size)
            self.assertEqual((h[0].min(), h[size // 2, size // 2]), (1, 0))
        for name in self.pictures:
            if name.startswith("layer_") or name == "grain":
                a = alpha_on_disk(name)[..., 3]
                inside = max(np.abs(np.diff(a, axis=0)).max(), np.abs(np.diff(a, axis=1)).max())
                seam = max(np.abs(a[0] - a[-1]).max(), np.abs(a[:, 0] - a[:, -1]).max())
                self.assertLessEqual(seam, inside + 2, name)

    def test_turning_pictures_are_empty_at_the_rim(self):
        for name in self.pictures:
            if re.match(r"(runes|swirl|streak|dust|sweep|wave|glow|fall|spark|discglow)", name):
                a = alpha_on_disk(name)[..., 3]
                self.assertLessEqual(max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max()), 3, name)

    def test_the_table_names_every_file_and_sheet(self):
        for name in re.findall(r'\{ "(layer_\w+)"', self.table):
            self.assertIn(name, self.pictures)
        self.assertEqual(len(re.findall(r'\{ "layer_', self.table)), 27)
        for ladder, sizes in A.LADDER.items():
            self.assertTrue(re.search(r"\t%s = \{ %d, %d," % (ladder, sizes[0], A.pow2(sizes[0])), self.table), ladder)

    def test_the_addon_has_this_very_table(self):
        with open(os.path.join(HERE, "..", "..", "Wuber", "Theme", "Tokens.lua"), encoding="utf-8") as f:
            self.assertIn("\nT.ART = " + self.table, f.read(), "paste what --lua writes, whole")


if __name__ == "__main__":
    unittest.main()
