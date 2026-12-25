"""The gold marks (a special rank) that tools/make_media.py --gold-marks writes: Wuber/Media/portal_gold.tga (the map pin's
portal mark on a gold disc), Wuber/Media/fx/milestone_gold.tga (the milestone pop in gold) and Wuber/Media/fx/marks_gold.tga
(the six driver badges, the milestone tile and the five rank medals in gold). Each is the usual mark again, the same
shape in the same place, with gold where its colour was; the usual marks themselves are untouched.
  python tools/test_make_media_gold_marks.py   (needs Pillow and numpy)"""
import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
MEDIA = os.path.join(ROOT, "Wuber", "Media")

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

FILES = {"portal_gold": (128, 128), "fx/milestone_gold": (512, 512), "fx/marks_gold": (512, 128), "fx/title_emblems_top_gold": (1024, 512)}


def pixels(name):
    with Image.open(os.path.join(MEDIA, name + ".tga")) as im:
        return np.asarray(im.convert("RGBA")).astype(float)


def drawn(img):
    return np.asarray(img.convert("RGBA")).astype(float)


def cell(arr, i, size=64, cols=8):
    return arr[(i // cols) * size:(i // cols + 1) * size, (i % cols) * size:(i % cols + 1) * size]


def coloured(arr):
    """The solid pixels that are not the white glyph, rim or ring."""
    px = arr[arr[..., 3] > 200][:, :3]
    return px[px.min(axis=1) < 200]


def is_gold(px):
    r, g, b = px.mean(axis=0)
    warm = float(((px[:, 0] >= px[:, 1]) & (px[:, 1] >= px[:, 2])).mean())
    violet = float((px[:, 2] > px[:, 1] * 1.15).mean())
    return r > 200 and 140 < g < 215 and b < 130 and warm > 0.98 and violet < 0.01


@unittest.skipIf(MM is None, "Pillow or numpy is not installed")
class GoldMarks(unittest.TestCase):
    def test_files_are_packed_32_bit_and_the_sizes_the_addon_reads(self):
        for name, size in FILES.items():
            with open(os.path.join(MEDIA, name + ".tga"), "rb") as f:
                data = f.read()
            self.assertEqual(data[2], 10, name + " is run-length packed like the other shipped art")
            self.assertEqual(data[16], 32, name + " is 32-bit")
            _, px, w, h, _ = RLE.decode_tga_raw(data)
            self.assertEqual((w, h), size, name)
            self.assertEqual(len(px), w * h * 4, name + " decodes whole")

    def test_the_gold_pin_mark_is_the_usual_mark_on_a_gold_disc(self):
        usual, gold = pixels("portal"), pixels("portal_gold")
        self.assertEqual(usual.shape, gold.shape, "the same size as the mark on every other pin")
        self.assertLessEqual(np.abs(usual[..., 3] - gold[..., 3]).max(), 1, "the same outline, pixel for pixel")
        white = (usual[..., :3].min(axis=2) > 235) & (usual[..., 3] > 250)
        self.assertGreater(white.sum(), 500, "the usual mark has its white spiral")
        self.assertGreater(gold[white][:, :3].min(), 225, "the spiral is where it was, and still white")
        self.assertTrue(is_gold(coloured(gold)), "the disc is gold: %s" % coloured(gold).mean(axis=0).round())
        self.assertFalse(is_gold(coloured(usual)), "the check tells gold from the usual violet")

    def test_the_gold_pop_is_the_usual_pop_frame_by_frame(self):
        usual, gold = pixels("fx/milestone"), pixels("fx/milestone_gold")
        self.assertEqual(usual.shape, gold.shape)
        self.assertLessEqual(np.abs(usual[..., 3] - gold[..., 3]).max(), 1, "every frame has the same shapes in the same places")
        px = gold[gold[..., 3] > 60][:, :3]
        self.assertLess(float((px[:, 2] > px[:, 1] * 1.08).mean()), 0.005, "no violet, pink or teal is left in it")
        tile = cell(gold, 5, 128, 4)[40:88, 40:88]
        self.assertTrue(is_gold(coloured(tile) if len(coloured(tile)) else tile.reshape(-1, 4)[:, :3]), "the tile is gold")

    def test_the_usual_art_is_untouched(self):
        for name, fn in (("fx/milestone", MM.milestone_sheet), ("fx/badges", MM.badge_sheet), ("fx/title_emblems", MM.title_sheet)):
            a, b = drawn(fn()), pixels(name)
            seen = b[..., 3] > 0
            self.assertEqual(np.abs(a - b)[seen].max(), 0, name + " is still drawn exactly as shipped")

    def test_gold_badges_sit_where_the_usual_badges_do(self):
        marks, badges = pixels("fx/marks_gold"), pixels("fx/badges")
        for i, bid in enumerate(MM.GOLD_BADGE_CELLS):
            gold, usual = cell(marks, i), cell(badges, i * 10)
            self.assertLessEqual(np.abs(gold[..., 3] - usual[..., 3]).max(), 1, bid + ": the same tile, pixel for pixel")
            glyph = (usual[..., :3].min(axis=2) > 235) & (usual[..., 3] > 250)
            self.assertGreater(glyph.sum(), 100, bid + " has its glyph")
            self.assertGreater(gold[glyph][:, :3].min(), 225, bid + ": the white glyph is the usual badge's own")
            self.assertTrue(is_gold(coloured(gold)), bid + ": the tile is gold")
        different = [np.abs(cell(marks, i) - cell(marks, j)).max() > 100 for i in range(6) for j in range(i)]
        self.assertTrue(all(different), "the six gold badges still differ by their glyph")

    def test_gold_medals_sit_where_the_usual_medals_do(self):
        marks, titles = pixels("fx/marks_gold"), pixels("fx/title_emblems")
        for i, tid in enumerate(MM.GOLD_TITLE_CELLS):
            gold, usual = cell(marks, MM.GOLD_TITLE_FIRST + i), cell(titles, i * 10)
            self.assertLessEqual(np.abs(gold[..., 3] - usual[..., 3]).max(), 1, tid + ": the same medal, pixel for pixel")
            self.assertTrue(is_gold(coloured(gold)), tid + ": the ring and the face are gold")
        self.assertNotIn("founder", MM.GOLD_TITLE_CELLS, "the founder's crest has no gold twin")

    def test_gold_top_medals_sit_where_the_usual_ones_do(self):
        golds, tops = pixels("fx/title_emblems_top_gold"), pixels("fx/title_emblems_top")
        self.assertLessEqual(np.abs(golds[..., 3] - tops[..., 3]).max(), 1, "every frame has the usual medal's own shape")
        for i, tid in enumerate(MM.PHONE_TOP_ORDER):
            y, x = (i * 10 // 16) * 64, (i * 10 % 16) * 64
            self.assertTrue(is_gold(coloured(golds[y:y + 64, x:x + 64])), tid + ": the ring and the face are gold")

    def test_the_gold_tile_and_the_clear_cells(self):
        marks = pixels("fx/marks_gold")
        tile = cell(marks, MM.GOLD_TILE_CELL)
        self.assertLessEqual(np.abs(tile[..., 3] - drawn(MM.ms_tile("ride"))[..., 3]).max(), 1, "the milestone tile's own round shape")
        self.assertTrue(is_gold(coloured(tile)), "the milestone tile is gold")
        for i in (7, 13, 14, 15):
            self.assertEqual(cell(marks, i)[..., 3].max(), 0, "cell %d is clear" % i)
        for i in list(range(6)) + list(range(8, 13)):
            c = cell(marks, i)
            edge = np.ones(c.shape[:2], bool)
            edge[2:-2, 2:-2] = False
            self.assertEqual(c[..., 3][edge].max(), 0, "cell %d keeps a clear 2 px gutter" % i)
        # the tile fills its cell as the usual one fills its own (62 of 64 px): it is clear towards the skull badge and
        # the top, and its last column and row, a faint edge at most, face the clear cells 7 and 14
        self.assertEqual(tile[0, :, 3].max(), 0, "the tile's top row is clear")
        self.assertEqual(tile[:, 0, 3].max(), 0, "the tile's first column, next to the skull badge, is clear")
        self.assertLess(max(tile[-1, :, 3].max(), tile[:, -1, 3].max()), 48, "the tile's last row and column are a faint edge at most")

    def test_the_gold_is_the_gold_crowns(self):
        crown = coloured(pixels("fx/crown_gold")).mean(axis=0)
        for name in FILES:
            mark = coloured(pixels(name)).mean(axis=0)
            self.assertLess(np.abs(mark - crown).max(), 50, "%s sits beside the gold crown without a jump: %s against %s" % (name, mark.round(), crown.round()))


if __name__ == "__main__":
    unittest.main()
