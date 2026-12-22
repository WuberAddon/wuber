#!/usr/bin/env python3
"""Tests of the gallery (tools/gallery.py) and of what it asks of the picture tool (tools/living-shots.py). Run: python tools/test_gallery.py
The drawing tests need Pillow and the last one lua5.1; without them they are skipped."""
import json
import os
import re
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gallery  # noqa: E402

try:
    import PIL  # noqa: F401
    SHOTS = gallery.renderer()
except ImportError:
    SHOTS = None
needs_pillow = unittest.skipIf(SHOTS is None, "needs Pillow")


def runs(*argv):
    return [(name, " ".join(args), draws, judges) for name, args, draws, judges in gallery.runs_for(gallery.options(list(argv)))]


class Runs(unittest.TestCase):
    def test_a_screen_is_drawn_and_judged_in_english_and_every_language(self):
        got = runs("trips.")
        self.assertTrue(all("--screen trips." in args for _, args, _, _ in got))
        self.assertTrue(any("--config 1920x1080@1" in args and d and j for _, args, d, j in got), got)
        self.assertTrue(any("--locales all --no-margin" in args and d and not j for _, args, d, j in got), got)
        self.assertTrue(any("--locales all" in args and "--no-margin" not in args and j for _, args, d, j in got), got)

    def test_quick_is_english_only(self):
        self.assertEqual(len(runs("trips.", "--quick")), 1)

    def test_all_covers_every_axis(self):
        text = " | ".join(args for _, args, _, _ in runs("--all"))
        for flag in ("--themes all", "--looks all", "--sizes", "--locales all"):
            self.assertIn(flag, text)

    def test_what_is_asked_for_is_passed_on(self):
        self.assertIn("--themes fel --looks all", runs("--themes", "fel", "--looks", "all")[0][1])
        self.assertIn("--files Wuber/UI/Rider/Trips.lua", runs("--files", "Wuber/UI/Rider/Trips.lua")[0][1])
        self.assertTrue(all("--themes fel" in args for _, args, _, _ in runs("--themes", "fel", "--languages", "deDE")))

    def test_pictures_only_judges_nothing(self):
        self.assertFalse(any(j and not d for _, _, d, j in runs("trips.", "--no-check")))


class Page(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)

    def rows(self, *lines):
        with open(os.path.join(self.dir, "pictures.tsv"), "w", encoding="utf-8") as fh:
            fh.write("\n".join("\t".join(line) for line in lines) + "\n")
        return gallery.read_rows(self.dir)

    def test_the_page_holds_every_picture_with_its_own_problems(self):
        pics, probs = self.rows(
            ("PICTURE", "1920x1080@1", "", "trips.empty/folded", "", "", "p1.json"),
            ("PICTURE", "1920x1080@1", "deDE", "trips.empty/folded", "", "", "p2.json"),
            ("PROBLEM", "1920x1080@1", "deDE", "trips.empty/folded", "", "", "", "fails", "cut", 'label "</script>"', "4 past"),
            ("PROBLEM", "1920x1080@1", "", "trips.empty/folded", "", "", "", "allowed", "windows", "Minimap", "over"))
        for p in pics:
            p.update(png=gallery.picture_name(p), w=10, h=10)
        self.assertEqual(len({p["png"] for p in pics}), 2)
        with open(gallery.write_page(self.dir, pics, probs, 3), encoding="utf-8") as fh:
            text = fh.read()
        self.assertEqual(text.count("</script>"), 2, "the words of a problem cannot end the page's data")
        rows = json.loads(re.search(r'id="data">(.*?)</script>', text, re.S).group(1))
        self.assertEqual([r["lang"] for r in rows], ["enUS", "deDE"])
        self.assertEqual([len(r["problems"]) for r in rows], [0, 1], "an allowed one is no problem; the other is on its own picture")
        self.assertNotIn("{{", text)

    def test_two_runs_never_share_a_folder(self):
        first, second = gallery.options(["trips.empty"]).out, gallery.options(["trips.many"]).out
        self.assertNotEqual(first, second)
        self.assertEqual(gallery.options(["trips.empty", "--out", self.dir]).out, self.dir)
        held = gallery.hold(self.dir)
        self.assertIsNotNone(held)
        self.assertIsNone(gallery.hold(self.dir), "a second run is told to wait")
        self.assertEqual(gallery.main(["trips.empty", "--quick", "--no-pictures", "--out", self.dir]) if gallery.LUA else 2, 2)
        held.close()
        again = gallery.hold(self.dir)
        self.assertIsNotNone(again, "free again once the first has ended")
        again.close()

    def test_only_its_own_folders_are_cleared(self):
        mine = os.path.join(self.dir, "keep.txt")
        open(mine, "w").close()
        old = os.path.join(self.dir, gallery.PICTURES)
        os.makedirs(old)
        open(os.path.join(old, "old.png"), "w").close()
        gallery.clean(self.dir)
        self.assertTrue(os.path.isfile(mine))
        self.assertEqual(os.listdir(old), [])


@needs_pillow
class Drawing(unittest.TestCase):
    def draw(self, *items, **more):
        SHOTS.SCALE = 1
        img, _ = SHOTS.render(dict({"crop": [0, 0, 100, 100], "items": list(items)}, **more), "t", (0, 0, 0))
        return img

    @staticmethod
    def box(z, box, colour, **more):
        return dict({"k": "tex", "z": z, "a": 1, "box": box, "path": "color", "color": colour}, **more)

    def test_the_one_on_top_covers_the_other(self):
        img = self.draw(self.box(2, [20, 20, 80, 80], [0, 1, 0]), self.box(1, [0, 0, 100, 100], [1, 0, 0]))
        self.assertEqual(img.getpixel((50, 50)), (0, 255, 0))
        self.assertEqual(img.getpixel((5, 5)), (255, 0, 0))

    def test_a_scroll_view_cuts_what_is_in_it(self):
        img = self.draw(self.box(1, [0, 0, 100, 100], [1, 0, 0], clip=[0, 50, 100, 100]))
        self.assertEqual(img.getpixel((50, 10)), (255, 0, 0))
        self.assertEqual(img.getpixel((50, 90)), (0, 0, 0))

    def test_a_line_keeps_its_colours(self):
        line = {"text": "MMM MMM", "box": [5, 40, 95, 60], "runs": [{"t": "MMM ", "c": [1, 0, 0]}, {"t": "MMM"}]}
        img = self.draw({"k": "text", "z": 1, "a": 1, "text": "MMM MMM", "size": 14, "color": [0, 0, 1, 1], "rect": [5, 40, 95, 60],
                         "box": [5, 40, 95, 60], "lines": [line]})
        left, right = img.crop((0, 0, 45, 100)).getcolors(9999), img.crop((55, 0, 100, 100)).getcolors(9999)
        self.assertTrue(any(c[0] > 150 and c[2] < 60 for _, c in left), "red words on the left")
        self.assertTrue(any(c[2] > 150 and c[0] < 60 for _, c in right), "blue words on the right")

    def words(self, colour=(1, 1, 1, 1), a=1, over=()):
        card = self.box([1], [0, 0, 100, 100], [0.2, 0.1, 0.4])
        text = {"k": "text", "z": [2], "a": a, "text": "Your gift", "size": 14, "color": list(colour), "rect": [5, 40, 95, 60], "box": [15, 42, 85, 58],
                "lines": [{"text": "Your gift", "box": [15, 42, 85, 58]}], "must": "Your gift"}
        SHOTS.SCALE = 2
        return [why for _, why in SHOTS.unreadable({"crop": [0, 0, 100, 100], "items": [card, text] + list(over)})]

    def test_words_nobody_can_read_are_told(self):
        self.assertEqual(self.words(), [], "white words on a dark card")
        self.assertEqual(self.words((0.65, 0.6, 0.75, 1)), [], "grey ones")
        self.assertIn("hardly differ", self.words((0.2, 0.1, 0.4, 1))[0], "in the card's own colour")
        self.assertIn("hardly differ", self.words(a=0.08)[0], "nearly see-through")
        self.assertIn("drawn over", self.words(over=[self.box([3], [0, 0, 100, 100], [0.2, 0.1, 0.4])])[0], "a fill over them")
        self.assertIn("drawn over", self.words(over=[self.box([3], [42, 42, 58, 58], [1, 0.8, 0.1])])[0], "an icon across the middle")
        self.assertEqual(self.words(over=[self.box([3], [0, 0, 14, 100], [1, 0.8, 0.1])]), [], "an icon beside them")

    def test_the_games_own_art_shows_as_a_block(self):
        item = {"k": "tex", "z": 1, "a": 1, "box": [20, 20, 80, 80], "path": "Interface\\Icons\\NoSuch"}
        self.assertNotEqual(self.draw(item, blocks=True).getpixel((50, 50)), (0, 0, 0))
        self.assertEqual(self.draw(item).getpixel((50, 50)), (0, 0, 0), "older scenes are drawn as before")


@needs_pillow
@unittest.skipIf(gallery.LUA is None, "needs lua5.1")
class OneCommand(unittest.TestCase):
    def test_the_program_is_named_by_its_full_path(self):
        self.assertTrue(os.path.isabs(gallery.LUA), "a bare name (WUBER_LUA=lua5.1) does not start on every system: " + gallery.LUA)

    def test_a_builder_draws_one_screen(self):
        out = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, out)
        self.assertEqual(gallery.main(["trips.empty", "=trips", "=wuberhour_list", "--quick", "--out", out, "--zoom", "1"]), 0)
        names = sorted(os.listdir(os.path.join(out, gallery.PICTURES)))
        self.assertIn("trips.empty-folded__enUS.png", names)
        self.assertIn("trips.empty-unfolded__enUS.png", names)
        self.assertIn("trips-folded__enUS.png", names, "a screen of the photo tour")
        self.assertTrue(any(n.startswith("wuberhour_list-") for n in names), "one of the late-font scenes: %s" % names)
        self.assertTrue(os.path.isfile(os.path.join(out, "index.html")))
        self.assertEqual(sorted(os.listdir(out)), [".busy", gallery.PICTURES, "index.html"], "the drawing lists are not left behind")
        self.assertEqual(gallery.main(["nosuchscreen.", "--quick", "--out", out]), 2, "a name that matches nothing is no pass")


if __name__ == "__main__":
    unittest.main()
