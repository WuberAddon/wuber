"""Away videos in the kit: the OBS source, where it sits, the folder, the page, and the script that adds it to a collection somebody already uses.
Windows PowerShell, no OBS, no picture. SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)"""
import contextlib
import copy
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_music as m  # noqa: E402
import test_setup_tool as t  # noqa: E402
import add_away_videos as av  # noqa: E402
import prepare_videos as pv  # noqa: E402

AWAY = ["Wuber - Auto away", "Wuber - Be right back"]


def where(col, name="Away videos"):
    return {s["name"]: [i["name"] for i in s["settings"]["items"]] for s in col["sources"]
            if s["id"] == "scene" and any(i["name"] == name for i in s["settings"]["items"])}


class Videos(unittest.TestCase):
    setUp = t.SetupTool.setUp
    copy_kit = t.SetupTool.copy_kit
    make_obs = t.SetupTool.make_obs
    scene = t.SetupTool.scene
    env = t.SetupTool.env
    run_tool = t.SetupTool.run_tool
    setup_ok = t.SetupTool.setup_ok
    serve = t.SetupTool.serve
    stop_all = t.SetupTool.stop_all
    ask = t.SetupTool.ask
    state = t.SetupTool.state
    items = m.Music.items

    def listed(self):
        text = t.read(os.path.join(self.kit, "overlay", "videos-list.js")).decode("utf-8")
        self.assertTrue(text.startswith("window.WUBER_VIDEOS = "), text)
        return json.loads(text.split("=", 1)[1].strip().rstrip(";"))["videos"]

    def test_the_source_is_in_the_two_away_scenes_only_and_under_the_banner(self):
        self.setup_ok()
        col = t.load(self.scene("Wuber_stream.json"))
        src = [s for s in col["sources"] if s["name"] == "Away videos"]
        self.assertEqual(len(src), 1)
        st = src[0]["settings"]
        self.assertTrue(st["shutdown"], "closed in every other scene")
        self.assertTrue(st["reroute_audio"], "its sound goes through OBS")
        self.assertTrue(st["local_file"].endswith("/overlay/videos.html"))
        self.assertLessEqual(st["width"], 1920)
        self.assertEqual(src[0]["volume"], [s for s in col["sources"] if s["name"] == "Music"][0]["volume"])
        scenes = where(col)
        self.assertEqual(sorted(scenes), AWAY)
        for names in scenes.values():
            self.assertEqual(names, ["Night away", "Away videos", "Back soon banner", "Wuber panel", "Music", "Wuber bottom bar"])
        self.assertEqual(t.cc.check_collection(col, self.kit.replace("\\", "/") + "/overlay"), [])

    def test_only_video_files_of_the_videos_folder(self):
        videos = os.path.join(self.kit, "videos")
        self.setup_ok()
        self.assertEqual(self.listed(), [])
        self.base = self.serve()
        self.assertNotIn("videos", self.items()[0], "an empty folder says nothing")
        m.touch(os.path.join(videos, "Wuber", "It's [one] #1.mp4"))
        m.touch(os.path.join(videos, "b.WEBM"))
        for other in ("notes.txt", "song.mp3", "half.mp4.part", os.path.join("_to_delete", "old.mp4")):
            m.touch(os.path.join(videos, other))
        m.touch(os.path.join(self.kit, "outside.mp4"))
        item = self.items()[0]["videos"]
        self.assertEqual((item["state"], item["title"]), ("ok", "Away videos: 2"))
        self.assertEqual(self.listed(), ["b.WEBM", "Wuber/It's [one] #1.mp4"])
        for bad in ("videos/b.WEBM", "overlay/../videos/b.WEBM"):
            self.assertEqual(self.ask(self.base + bad)[0], 404, bad)

    def test_the_page_reaches_nothing(self):
        page = t.read(os.path.join(t.KIT, "overlay", "videos.html")).decode("utf-8")
        music = t.read(os.path.join(t.KIT, "overlay", "music.html")).decode("utf-8")
        csp = [line for line in music.splitlines() if "Content-Security-Policy" in line][0]
        self.assertIn(csp, page)
        for name in ("videos.html", "videos-core.js"):
            text = t.read(os.path.join(t.KIT, "overlay", name)).decode("utf-8")
            self.assertNotRegex(text, r"https?://|fetch\(|XMLHttpRequest|WebSocket", name)

    @unittest.skipUnless(shutil.which("node"), "needs node")
    def test_the_rules_and_the_page(self):
        r = subprocess.run(["node", os.path.join(t.ADV, "tests", "test_videos_core.js")], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


class AddToACollection(unittest.TestCase):
    """add_away_videos.py on a collection from before the away videos."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="wuber-videos-")
        self.addCleanup(shutil.rmtree, self.tmp, True)
        t.bc.OVERLAY = os.path.join(t.KIT, "overlay").replace("\\", "/")
        self.new = t.bc.build(3840, 2160, "Wuber stream")
        self.old = av.remove(self.new)[0]
        self.old["sources"][0]["settings"]["items"].insert(0, {"name": "My own thing", "id": 41, "visible": False})
        self.old["my own key"] = {"0.1": 0.30000000000000004, "name": "\u00e9"}
        self.path = os.path.join(self.tmp, "Wuber_stream.json")
        with open(self.path, "w", encoding="utf-8") as fh:
            json.dump(self.old, fh)

    def go(self, *args, obs=False):
        out = io.StringIO()
        with mock.patch.object(av, "obs_runs", lambda: obs), contextlib.redirect_stdout(out):
            code = av.main([self.path] + list(args))
        return code, out.getvalue()

    def test_it_adds_one_source_to_two_scenes_and_nothing_else(self):
        before = t.read(self.path)
        code, out = self.go()
        self.assertEqual(code, 0, out)
        col = t.load(self.path)
        self.assertEqual(sorted(where(col)), AWAY)
        for names in where(col).values():
            self.assertEqual(names.index("Away videos") + 1, names.index("Back soon banner"))
        for s in col["sources"]:
            if s["id"] == "scene":
                ids = [i["id"] for i in s["settings"]["items"]]
                self.assertEqual(len(ids), len(set(ids)))
                if s["name"] in av.SCENES:
                    self.assertGreaterEqual(s["settings"]["id_counter"], max(ids))
        # the same source as the builder makes
        mine, theirs = [[s for s in c["sources"] if s["name"] == "Away videos"][0] for c in (col, self.new)]
        self.assertEqual((mine["settings"], mine["volume"], mine["muted"], mine["mixers"]), (theirs["settings"], theirs["volume"], theirs["muted"], theirs["mixers"]))
        # everything else is as it was
        back = av.remove(col)[0]
        for a, b in zip(back["sources"], self.old["sources"]):
            if a["name"] in av.SCENES:
                a["settings"]["id_counter"] = b["settings"]["id_counter"]
        self.assertEqual(back, self.old)
        kept = [f for f in os.listdir(self.tmp) if "before-away-videos" in f]
        self.assertEqual(len(kept), 1)
        self.assertEqual(t.read(os.path.join(self.tmp, kept[0])), before)

    def test_dry_a_second_time_and_remove(self):
        before = t.read(self.path)
        code, out = self.go("--dry")
        self.assertEqual((code, t.read(self.path), os.listdir(self.tmp)), (0, before, ["Wuber_stream.json"]))
        self.assertEqual(out.count("would do: "), 3, out)
        self.go()
        after = t.read(self.path)
        code, out = self.go()
        self.assertEqual((code, t.read(self.path)), (0, after))
        self.assertIn("Nothing to do", out)
        self.assertEqual(self.go("--remove")[0], 0)
        self.assertEqual(where(t.load(self.path)), {})

    def test_it_refuses(self):
        before = t.read(self.path)
        for args in ((), ("--dry",), ("--remove",)):
            code, out = self.go(*args, obs=True)
            self.assertEqual(code, 1)
            self.assertIn("OBS is running", out)
        self.assertEqual(self.go("--overlay", self.tmp)[0], 1)                    # no videos.html there
        for spoil in (lambda c: c["sources"].remove([s for s in c["sources"] if s["name"] == "Wuber - Auto away"][0]),
                      lambda c: [s for s in c["sources"] if s["name"] == "Wuber - Auto away"][0]["settings"]["items"].pop()):
            bad = copy.deepcopy(self.old)
            spoil(bad)
            with self.assertRaises(av.Refused):
                av.add(bad)
        self.assertEqual((t.read(self.path), os.listdir(self.tmp)), (before, ["Wuber_stream.json"]))


class Prepare(unittest.TestCase):
    """prepare_videos.py: what it asks ffmpeg for."""

    def test_big_files_get_smaller_and_small_ones_keep_their_picture(self):
        big = {"width": 2560, "height": 1440, "codec_name": "h264", "pix_fmt": "yuv420p"}
        small = dict(big, width=1920, height=1080)
        cmd = pv.command("in.mp4", "out", big, -20.0, -14.5, "h264_nvenc")
        self.assertIn("h264_nvenc", cmd)
        self.assertTrue([c for c in cmd if c.startswith("scale=1920:1080")])
        self.assertTrue([c for c in cmd if c.startswith("volume=5.50dB")])
        self.assertIn("copy", pv.command("in.mp4", "out", small, -20.0, -14.5, "h264_nvenc"))
        self.assertIn("libx264", pv.command("in.mp4", "out", dict(small, codec_name="hevc"), None, -14.5, "libx264"))
        for level in (None, -70.0):
            self.assertNotIn("0:a:0", pv.command("in.mp4", "out", big, level, -14.5, "h264_nvenc"), "a silent sound track is left out")
        for c in (cmd, pv.command("in.mp4", "out", small, None, -14.5, "libx264")):
            self.assertEqual(c[c.index("-map_metadata") + 1], "-1")
            self.assertIn("-n", c, "never replaces a file")


if __name__ == "__main__":
    unittest.main()
