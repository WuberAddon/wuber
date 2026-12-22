#!/usr/bin/env python3
"""Tests of the gallery (tools/gallery.py) and of what it asks of the picture tool (tools/living-shots.py). Run: python tools/test_gallery.py
The drawing tests need Pillow, two of them lua5.1 and one numpy too; without them they are skipped."""
import json
import math
import os
import re
import shutil
import subprocess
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
try:
    import numpy as np
except ImportError:
    np = None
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

    def test_every_picture_is_drawn_over_the_night_and_over_the_snow(self):
        self.assertEqual(gallery.options(["trips."]).over, ["night", "snow"])
        self.assertEqual(gallery.options(["trips.", "--over", "black"]).over, ["black"])
        self.assertIn("--config 2560x1440@1", runs("trips.", "--quick", "--on", "2560x1440@1")[0][1])
        row = {"shot": "trips.empty/folded", "lang": "", "look": "", "theme": "", "cfg": gallery.WINDOW}
        self.assertEqual([gallery.picture_name(dict(row, over=o)) for o in ("night", "snow")], ["trips.empty-folded__enUS.png", "trips.empty-folded__enUS__snow.png"])

    def test_the_shared_parts_are_drawn_without_a_screen(self):
        got = runs("--parts", "sheet,rows", "--looks", "all", "--themes", "fel", "--languages", "deDE")
        self.assertEqual([args for _, args, _, _ in got], ["parts sheet,rows all fel deDE " + gallery.WINDOW])
        self.assertTrue(all(d and j for _, _, d, j in got), "drawn and judged")
        self.assertEqual([args for _, args, _, _ in runs("--parts")], ["parts all mix classic - " + gallery.WINDOW], "everything, in English")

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

    def test_words_lost_over_the_snow_are_told_there_only(self):
        pics, _ = self.rows(("PICTURE", "1920x1080@1", "", "trips.empty/folded", "", "", "p1.json"))
        two = [dict(pics[0], over=o, png=o + ".png", w=10, h=10) for o in ("night", "snow")]
        lost = dict(two[1], state="fails", kind="unreadable", what='"Trips"', detail="hardly differ")
        with open(gallery.write_page(self.dir, two, [lost], 3), encoding="utf-8") as fh:
            rows = json.loads(re.search(r'id="data">(.*?)</script>', fh.read(), re.S).group(1))
        self.assertEqual([(r["over"], len(r["problems"])) for r in rows], [("night", 0), ("snow", 1)])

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

    def test_glass_is_judged_over_what_is_behind_it(self):
        """white words on glass that lets most of the world through: readable over the night, gone over the snow"""
        backs = gallery.beside("backdrops", os.path.join(gallery.ROOT, "tests", "gallery", "backdrops.py"))
        glass = self.box([1], [600, 0, 800, 40], [0.95, 0.95, 1])
        glass["a"] = 0.1
        words = {"k": "text", "z": [2], "a": 1, "text": "Your gift", "size": 14, "color": [1, 1, 1, 1], "rect": [650, 5, 750, 25], "box": [660, 7, 740, 23],
                 "lines": [{"text": "Your gift", "box": [660, 7, 740, 23]}], "must": "Your gift"}
        scene = {"crop": [600, 0, 800, 40], "items": [glass, words], "screen": [1365.3, 768], "px": 1.40625}
        SHOTS.SCALE = 1.40625
        self.assertEqual(SHOTS.unreadable(scene, backs.paint("night")), [])
        self.assertIn("hardly differ", SHOTS.unreadable(scene, backs.paint("snow"))[0][1])
        light = {n: sum(SHOTS.render(dict(scene, items=[]), "t", backs.paint(n))[0].resize((1, 1)).getpixel((0, 0))) for n in backs.SCENES}
        self.assertLess(light["night"], 200)
        self.assertGreater(light["snow"], 600)

    def test_a_round_mask_cuts_and_a_turned_picture_turns_to_the_left(self):
        red = self.box(1, [20, 20, 80, 80], [1, 0, 0])
        media = "Interface\\AddOns\\Wuber\\Media\\"
        red["masks"] = [{"path": media + "v3\\disc_128", "box": [20, 20, 80, 80], "wrap": "BLACK"}]
        img = self.draw(red)
        self.assertEqual(img.getpixel((50, 50)), (255, 0, 0))
        self.assertEqual(img.getpixel((22, 22)), (0, 0, 0), "nothing in the corner")
        # the upper half of a fade is empty and its foot is solid: a quarter to the left the foot is on the right
        fade = {"k": "tex", "z": 1, "a": 1, "box": [20, 20, 80, 80], "path": media + "v3\\fade", "rot": math.pi / 2}
        img = self.draw(fade)
        self.assertGreater(img.getpixel((76, 50))[0], 200)
        self.assertLess(img.getpixel((24, 50))[0], 60)

    def test_the_games_own_art_shows_as_a_block(self):
        item = {"k": "tex", "z": 1, "a": 1, "box": [20, 20, 80, 80], "path": "Interface\\Icons\\NoSuch"}
        self.assertNotEqual(self.draw(item, blocks=True).getpixel((50, 50)), (0, 0, 0))
        self.assertEqual(self.draw(item).getpixel((50, 50)), (0, 0, 0), "older scenes are drawn as before")


def uneven(card, picture, size):
    """what is wrong with one card's thin line (tests/gallery/borders.lua: the line green, the fill red, on nothing), one picture pixel to a
    pixel of the player's screen; size: the pixels one unit takes"""
    out, high = [], picture.shape[0]
    left, foot, right, top = (int(math.floor(v * size + 0.5 + 1e-3)) for v in card["box"])
    part = picture[high - top - 3:high - foot + 3, left - 3:right + 3]
    line, fill = part[..., 1], part[..., 0]
    tall, wide = line.shape
    bend, thick = 3 + int(math.ceil(card["radius"] * size)), card["thick"]
    up, across = tall // 2, wide // 2
    low = tall - 2 * bend < 4  # round from top to foot: its left and right have no straight part
    sides = {"top": line[:up, bend:wide - bend].T, "foot": line[:up - 1:-1, bend:wide - bend].T, "left": line[bend:tall - bend, :across], "right": line[bend:tall - bend, :across - 1:-1]}
    if low:
        del sides["left"], sides["right"]
    for name, rows in sides.items():  # each row runs from outside the card inwards: 3 empty pixels, then the line, then the fill
        want = np.zeros(rows.shape[1])
        want[3:3 + thick] = 1
        if abs(rows - want).max() > 0.03:
            out.append("%s: %s, not %d whole pixels at the edge" % (name, np.round(rows[0][2:6], 2), thick))
    # from the bend to the straight side nothing jumps: the last row of the corner is that of the side
    for name, a, b in (("top", line[:up, bend - 1], line[:up, bend]), ("top right", line[:up, wide - bend], line[:up, wide - bend - 1]),
                       ("foot", line[up:, bend - 1], line[up:, bend]), ("foot right", line[up:, wide - bend], line[up:, wide - bend - 1]),
                       ("left", line[bend - 1, :across], line[bend, :across]), ("left low", line[tall - bend, :across], line[tall - bend - 1, :across]),
                       ("right", line[bend - 1, across:], line[bend, across:]), ("right low", line[tall - bend, across:], line[tall - bend - 1, across:])):
        if abs(a - b).max() > 0.05 and not (low and name[:4] in ("left", "righ")):
            out.append("%s: a step of %.2f beside the bend" % (name, abs(a - b).max()))
    # round the four bends: from the middle of each outwards the line is crossed once, everywhere as thick, and no fill shows outside of it
    r = bend - 3
    ys, xs = np.mgrid[0:tall, 0:wide]
    for cy, cx, down, over in ((bend, bend, -1, -1), (bend, wide - bend, -1, 1), (tall - bend, bend, 1, -1), (tall - bend, wide - bend, 1, 1)):
        here = ((ys + 0.5 - cy) * down > 0) & ((xs + 0.5 - cx) * over > 0)
        far = np.hypot(ys + 0.5 - cy, xs + 0.5 - cx)
        if (fill[here & (far > r + 0.8)] > 0.1).any():
            out.append("fill outside the line")
        turn = np.degrees(np.arctan2(abs(ys + 0.5 - cy), abs(xs + 0.5 - cx)))
        full = thick * math.pi / 2 * (r - thick / 2)
        if abs(line[here].sum() / full - 1) > 0.05:
            out.append("a bend holds %.2f of its line" % (line[here].sum() / full))
        for low in range(0, 90, 15):
            some = line[here & (turn >= low) & (turn < low + 15)].sum() / (full / 6)
            if not 0.6 < some < 1.4:
                out.append("a gap in the bend at %d degrees: %.2f" % (low, some))
    return out


@needs_pillow
@unittest.skipIf(gallery.LUA is None or np is None, "needs lua5.1 and numpy")
class Borders(unittest.TestCase):
    def test_a_thin_line_meets_its_corners_on_every_card(self):
        """every card kind, eight scales, three screens, four looks, on whole and on broken pixels: the same thickness on all four sides, no step,
        no gap. A card may stand exactly between two pixels, where rounding can go either way: both are looked at"""
        folder = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, folder)
        done = subprocess.run([gallery.LUA, "tests/gallery/borders.lua", folder.replace("\\", "/")], cwd=gallery.ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertEqual(done.returncode, 0, done.stdout.decode("utf-8", "replace"))
        self.addCleanup(setattr, SHOTS, "HAIR", SHOTS.HAIR)
        seen, bad = 0, []
        for name in sorted(os.listdir(folder)):
            with open(os.path.join(folder, name), encoding="utf-8") as fh:
                scene = json.load(fh)
            SHOTS.SCALE = scene["px"]
            for SHOTS.HAIR in (1e-3, 0, -1e-3) if scene["size"] == 1080 else (1e-3,):
                picture = np.asarray(SHOTS.render(scene, name, (0, 0, 0))[0]) / 255.0
                for card in scene["cards"]:
                    # (where its edges went is read from the drawing itself: rounded as it was)
                    card = dict(card, thick=max(1, min(4, int(scene["px"] * scene["scale"] + 0.5))), box=[v + (SHOTS.HAIR - 1e-3) / scene["px"] for v in card["box"]])
                    seen += 1
                    bad += ["%s %s, scale %s, %s: %s" % (scene["look"], card["kind"], scene["scale"], scene["size"], x) for x in uneven(card, picture, scene["px"])]
        self.assertEqual(bad[:5], [], "%d faults" % len(bad))
        self.assertGreater(seen, 1700)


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
        self.assertIn("trips.empty-unfolded__enUS__snow.png", names)
        self.assertIn("trips-folded__enUS.png", names, "a screen of the photo tour")
        self.assertTrue(any(n.startswith("wuberhour_list-") for n in names), "one of the late-font scenes: %s" % names)
        self.assertTrue(os.path.isfile(os.path.join(out, "index.html")))
        self.assertEqual(sorted(os.listdir(out)), [".busy", gallery.PICTURES, "index.html"], "the drawing lists are not left behind")
        self.assertEqual(gallery.main(["nosuchscreen.", "--quick", "--out", out]), 2, "a name that matches nothing is no pass")


if __name__ == "__main__":
    unittest.main()
