"""The gold crown sheets (a special rank) that tools/make_media.py --crown-gold packs: Wuber/Media/fx/crown_gold.tga on the
founder crown's grid (512 x 256, 8 x 4 cells of 64, 32 frames), and crown_gold_big.tga, the celebration's crown (1024 x 512,
ten cells of 96 across). The gold one is the founder's crown again (the same outline, frame by frame), gold where the
founder's is violet, with a glint that crosses it left to right once a loop and is gone at the rest frame.
  python tools/test_make_media_crown_gold.py   (needs Pillow and numpy)"""
import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
FX = os.path.join(ROOT, "Wuber", "Media", "fx")

try:
    spec = importlib.util.spec_from_file_location("make_media", os.path.join(HERE, "make_media.py"))
    MM = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(MM)
    spec_rle = importlib.util.spec_from_file_location("tga_rle", os.path.join(HERE, "art", "tga_rle.py"))
    RLE = importlib.util.module_from_spec(spec_rle)
    spec_rle.loader.exec_module(RLE)
    import numpy as np
    from PIL import Image
except ImportError:  # no Pillow or numpy
    MM = None
    RLE = None


def sheet(name):
    with Image.open(os.path.join(FX, name + ".tga")) as im:
        return np.asarray(im.convert("RGBA")).astype(float)


def cells(arr, cell, cols, count=32):
    return [arr[(i // cols) * cell:(i // cols + 1) * cell, (i % cols) * cell:(i % cols + 1) * cell] for i in range(count)]


def solid(arr):
    return arr[arr[..., 3] > 200]


def have_frames(c):
    work = MM.crown_gold_work(c)
    return all(os.path.exists(os.path.join(work, "f%02d.png" % i)) for i in range(c["frames"]))


@unittest.skipIf(MM is None, "Pillow or numpy is not installed")
class CrownGold(unittest.TestCase):
    def test_file_is_a_packed_32_bit_sheet_the_size_of_the_founders(self):
        for name, size in (("crown_gold", (512, 256)), ("crown_gold_big", (1024, 512))):
            with open(os.path.join(FX, name + ".tga"), "rb") as f:
                data = f.read()
            self.assertEqual(data[2], 10, name + " is run-length packed like the other shipped sheets")
            self.assertEqual(data[16], 32, name + " is 32-bit")
            _, pixels, w, h, _ = RLE.decode_tga_raw(data)
            self.assertEqual((w, h), size)
            self.assertEqual(len(pixels), w * h * 4, name + " decodes whole")
        self.assertEqual(sheet("crown").shape, sheet("crown_gold").shape)

    def test_every_cell_holds_a_crown_inside_a_clear_gutter(self):
        for name, cell, cols in (("crown_gold", 64, 8), ("crown_gold_big", 96, 10)):
            for i, c in enumerate(cells(sheet(name), cell, cols)):
                self.assertEqual(c[..., 3].max(), 255, "%s frame %d has a crown" % (name, i))
                edge = np.ones(c.shape[:2], bool)
                edge[2:-2, 2:-2] = False
                self.assertEqual(c[..., 3][edge].max(), 0, "%s frame %d keeps its 2 px gutter clear" % (name, i))

    def test_the_big_sheet_is_clear_outside_its_32_cells(self):
        big = sheet("crown_gold_big")
        self.assertEqual(big[:, 960:, 3].max(), 0, "the last 64 columns")
        self.assertEqual(big[384:, :, 3].max(), 0, "under the fourth row")

    def test_gold_where_the_founders_is_violet(self):
        def share_violet(arr):
            px = solid(arr)
            return float((px[:, 2] > px[:, 1] * 1.15).mean())

        def share_warm(arr):
            px = solid(arr)
            return float(((px[:, 0] >= px[:, 1]) & (px[:, 1] >= px[:, 2])).mean())

        self.assertGreater(share_violet(sheet("crown")), 0.3, "the founder's crown is violet: the two differ at a glance")
        for name in ("crown_gold", "crown_gold_big"):
            arr = sheet(name)
            self.assertLess(share_violet(arr), 0.01, name + " has no violet")
            self.assertGreater(share_warm(arr), 0.98, name + " is gold all over (red over green over blue)")
            r, g, b = solid(arr)[:, :3].mean(axis=0)
            self.assertTrue(r > 200 and 150 < g < 215 and b < 130, "%s is a rich gold, not lemon or white: %d %d %d" % (name, r, g, b))

    def test_the_same_crown_frame_by_frame(self):
        def overlap(a, b):
            x, y = a[..., 3] > 200, b[..., 3] > 200
            return float((x & y).sum()) / float((x | y).sum())

        founder, gold = cells(sheet("crown"), 64, 8), cells(sheet("crown_gold"), 64, 8)
        for i in range(32):
            self.assertGreater(overlap(founder[i], gold[i]), 0.95, "frame %d has the founder crown's outline" % i)
        self.assertLess(overlap(founder[0], gold[16]), 0.9, "the check tells one frame of the turn from another")

    def test_the_loop_has_no_seam(self):
        gold = cells(sheet("crown_gold"), 64, 8)
        steps = [float(np.abs(gold[i] - gold[(i + 1) % 32]).mean()) for i in range(32)]
        self.assertLess(steps[31], 1.5 * max(steps[:31]), "the last frame runs into the first like any other step")

    def test_the_glint_crosses_left_to_right_and_is_gone_at_rest(self):
        self.assertEqual(MM.crown_gold_glint(0).max(), 0, "the rest frame (the tooltip icon) carries no glint")
        last, lit = -1.0, 0
        for i in range(32):
            k = MM.crown_gold_glint(i)
            self.assertEqual(k.shape, (60, 60))
            self.assertTrue(0 <= k.min() and k.max() <= 1)
            u = i / 32.0
            if not MM.CROWN_GOLD_SWEEP[0] < u < MM.CROWN_GOLD_SWEEP[1]:
                self.assertEqual(k.max(), 0, "frame %d is outside the sweep" % i)
                continue
            lit += 1
            x = float((k.sum(axis=0) * np.arange(60)).sum() / k.sum())
            self.assertGreater(x, last, "frame %d: the light keeps moving right" % i)
            last = x
        self.assertGreaterEqual(lit, 16, "the sweep takes a second or more at 16 frames a second")
        self.assertEqual(MM.crown_gold_glint(40).tolist(), MM.crown_gold_glint(8).tolist(), "the next loop sweeps the same")
        self.assertEqual(MM.crown_gold_glint(8, 32, 92).shape, (92, 92))

    def test_rebuilds_from_its_blender_frames(self):
        """Only where the Blender frames are on this PC (python tools/make_media.py --crown-gold [--big] renders them)."""
        ran = 0
        for c in (MM.CROWN_GOLD, MM.CROWN_GOLD_BIG):
            if not have_frames(c):
                continue
            ran += 1
            fresh = np.asarray(MM.crown_gold_sheet(None, c))
            shipped = sheet(c["name"]).astype(np.uint8)
            self.assertEqual(fresh.shape, shipped.shape)
            self.assertTrue((fresh == shipped).all(), "Wuber/Media/fx/%s.tga is not what make_media.py packs" % c["name"])
        if not ran:
            self.skipTest("no Blender frames here")


if __name__ == "__main__":
    unittest.main()
