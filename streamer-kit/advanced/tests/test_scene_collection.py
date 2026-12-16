"""Scene collection checks (stdlib unittest). Run from the kit folder:  python -m unittest discover -s advanced/tests -v
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)
The hard rule: no Browser Source or Window Capture of any web browser, no Display Capture, in any scene."""
import copy
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest

ADV = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the kit's advanced folder
KIT = os.path.dirname(ADV)
sys.path.insert(0, os.path.join(ADV, "tools"))
import check_collection as cc  # noqa: E402

FILES = ["Wuber-stream-1080p.json", "Wuber-stream-4k.json"]
PLACEHOLDER = "WUBER_KIT_FOLDER/overlay"


def load(n):
    with open(os.path.join(ADV, "obs", n), encoding="utf-8") as f:
        return json.load(f)


class Collection(unittest.TestCase):
    def test_rebuild_matches_the_shipped_file(self):
        with tempfile.TemporaryDirectory() as t:
            out = os.path.join(t, "x.json")
            subprocess.run([sys.executable, os.path.join(ADV, "obs", "build_collection.py"), "--canvas", "3840x2160",
                            "--name", "Wuber stream 4K", "--out", out], check=True, capture_output=True)
            with open(out, encoding="utf-8") as fh:
                fresh = json.load(fh)
        shipped = load("Wuber-stream-4k.json")
        self.assertEqual([(s["name"], s["id"]) for s in fresh["sources"]], [(s["name"], s["id"]) for s in shipped["sources"]])

    def test_links_resolve(self):
        for fn in FILES:
            col = load(fn)
            uu = {s["uuid"] for s in col["sources"]}
            names = {s["name"] for s in col["sources"]}
            for s in col["sources"]:
                if s["id"] == "scene":
                    for it in s["settings"]["items"]:
                        self.assertIn(it["source_uuid"], uu, fn + ": " + s["name"])
                        self.assertIn(it["name"], names)
            for n in col["scene_order"]:
                self.assertIn(n["name"], names)

    def test_hard_rules_hold(self):
        for fn in FILES:
            self.assertEqual(cc.check_collection(load(fn), PLACEHOLDER), [], fn)

    def test_no_browser_or_display_capture_anywhere(self):
        for fn in FILES:
            for s in load(fn)["sources"]:
                self.assertNotIn(s["id"], cc.FORBIDDEN_IDS, s["name"])

    def test_check_catches_bad_sources(self):
        base = load("Wuber-stream-4k.json")
        for bad_id, settings in [
            ("window_capture", {"window": "Home - Google Chrome:Chrome_WidgetWin_1:chrome.exe"}),
            ("window_capture", {"window": "x:y:msedge.exe"}),
            ("monitor_capture", {"monitor": 0}),
            ("display_capture", {}),
            ("game_capture", {"capture_mode": "window", "window": "Tab:Chrome_WidgetWin_1:firefox.exe"}),
            ("game_capture", {"capture_mode": "any_fullscreen"}),
            ("browser_source", {"url": "https://www.youtube.com/", "is_local_file": False}),
            ("browser_source", {"is_local_file": True, "local_file": "elsewhere/page.html"}),
            ("wasapi_process_output_capture", {"window": "x:y:brave.exe"}),
            ("vlc_source", {"playlist": [{"value": "https://example.com/a.mp4"}]}),
            ("ffmpeg_source", {"input": "https://example.com/a.mp4", "is_local_file": False}),
        ]:
            col = copy.deepcopy(base)
            col["sources"].append({"name": "BAD", "id": bad_id, "uuid": "u", "settings": settings})
            self.assertTrue(cc.check_collection(col, PLACEHOLDER), bad_id + " " + json.dumps(settings))

    def test_chat_box_source_fails(self):
        for bad in (
            {"id": "browser_source", "name": "Chat box", "settings": {"is_local_file": True, "local_file": PLACEHOLDER + "/panel.html"}},
            {"id": "browser_source", "name": "Extra card", "settings": {"is_local_file": True, "local_file": PLACEHOLDER + "/chat-box.html"}},
            {"id": "browser_source", "name": "Feed", "settings": {"url": "https://socialstream.ninja/dock.html"}},
            {"id": "text_gdiplus_v3", "name": "Lines", "settings": {"read_from_file": True, "file": "folder/chat.txt"}},
        ):
            col = load("Wuber-stream-4k.json")
            col["sources"].append(dict(bad, uuid="u"))
            found = cc.check_collection(col, PLACEHOLDER)
            self.assertTrue([p for p in found if "chat box is not allowed" in p], bad["name"] + " " + str(found))

    def test_desktop_audio_fails(self):
        col = load("Wuber-stream-4k.json")
        col["sources"].append({"name": "Speakers", "id": "wasapi_output_capture", "uuid": "u", "settings": {}})
        self.assertTrue([p for p in cc.check_collection(col, PLACEHOLDER) if "Desktop Audio" in p])
        for key in ("DesktopAudioDevice1", "DesktopAudioDevice2"):
            col = load("Wuber-stream-4k.json")
            col[key] = {"name": "Desktop Audio", "id": "wasapi_output_capture", "settings": {"device_id": "default"}}
            self.assertTrue([p for p in cc.check_collection(col, PLACEHOLDER) if "Desktop Audio" in p], key)

    def test_a_microphone_in_obs_settings_fails(self):
        # OBS's own Settings, Audio microphone is on air in every scene, also Be right back
        col = load("Wuber-stream-4k.json")
        col["AuxAudioDevice1"] = {"name": "Mic/Aux", "id": "wasapi_input_capture", "settings": {"device_id": "default"}}
        self.assertTrue([p for p in cc.check_collection(col, PLACEHOLDER) if "every scene" in p])

    def test_no_microphone_until_one_is_picked(self):
        # never "Windows default": it may be a headset in phone quality
        for fn in FILES:
            by = {s["name"]: s for s in load(fn)["sources"]}
            self.assertEqual(by["Mic/Aux"]["settings"]["device_id"], "wuber-kit-pick-your-microphone", fn)

    def test_auto_protect_uses_its_own_scene(self):
        with open(os.path.join(KIT, "autoprotect", "autoprotect-lists.json"), encoding="utf-8") as fh:
            lists = json.load(fh)
        with open(os.path.join(KIT, "guides", "AUTO-PROTECT.md"), encoding="utf-8") as fh:
            guide = fh.read()
        self.assertEqual((lists["afk_scene"], lists["live_scene"]), ("Wuber - Auto away", "Wuber - Live"))
        self.assertIn('current scene is "Wuber - Live"', guide)
        self.assertIn('current scene is "Wuber - Auto away"', guide)
        self.assertNotIn("mute** \"Mic/Aux\"", guide)
        for fn in FILES:
            self.assertIn("Wuber - Auto away", [s["name"] for s in load(fn)["scene_order"]], fn)

    def test_command_line_exit_codes(self):
        tool = os.path.join(ADV, "tools", "check_collection.py")
        good = os.path.join(ADV, "obs", "Wuber-stream-4k.json")
        r = subprocess.run([sys.executable, tool, good], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        with tempfile.TemporaryDirectory() as t:
            bad = os.path.join(t, "bad.json")
            col = load("Wuber-stream-4k.json")
            col["sources"].append({"name": "BAD", "id": "display_capture", "uuid": "u", "settings": {}})
            with open(bad, "w", encoding="utf-8") as fh:
                json.dump(col, fh)
            r = subprocess.run([sys.executable, tool, bad], capture_output=True, text=True)
            self.assertEqual(r.returncode, 1, r.stdout)
        r = subprocess.run([sys.executable, tool], capture_output=True, text=True)
        self.assertEqual(r.returncode, 2)

    def test_only_local_pages_in_browser_sources(self):
        for fn in FILES:
            for s in load(fn)["sources"]:
                if s["id"] == "browser_source":
                    st = s["settings"]
                    self.assertTrue(st["is_local_file"])
                    self.assertTrue(st["local_file"].startswith(PLACEHOLDER + "/"))
                    self.assertTrue(os.path.isfile(os.path.join(KIT, "overlay", os.path.basename(st["local_file"]))), st["local_file"])
                    self.assertFalse(st.get("url"))

    def test_afk_scene_has_no_game_and_no_mic(self):
        for fn in FILES:
            col = load(fn)
            by = {s["name"]: s for s in col["sources"]}
            for away in ("Wuber - Be right back", "Wuber - Auto away"):
                inside = {it["name"] for it in by[away]["settings"]["items"]}
                self.assertIn("Wuber panel", inside)
                self.assertIn("Back soon banner", inside)
                for forbidden in ("Wow game capture", "Game audio", "Mic/Aux", "Wuber - Masks", "Wuber - Live"):
                    self.assertNotIn(forbidden, inside)
            priv = {it["name"] for it in by["Wuber - Privacy screen"]["settings"]["items"]}
            for forbidden in ("Wow game capture", "Game audio", "Mic/Aux", "Wuber - Masks", "Wuber - Live"):
                self.assertNotIn(forbidden, priv)

    def test_audio_lives_inside_live_scene_only(self):
        for fn in FILES:
            col = load(fn)
            self.assertNotIn("DesktopAudioDevice1", col)
            self.assertNotIn("AuxAudioDevice1", col)
            where = {}
            for s in col["sources"]:
                if s["id"] == "scene":
                    for it in s["settings"]["items"]:
                        where.setdefault(it["name"], set()).add(s["name"])
            self.assertEqual(where["Game audio"], {"Wuber - Live"})
            self.assertEqual(where["Mic/Aux"], {"Wuber - Live"})

    def test_no_personal_or_stream_keys_in_the_collections(self):
        for fn in FILES:
            with open(os.path.join(ADV, "obs", fn), encoding="utf-8") as fh:
                text = fh.read().lower()
            for word in ("stream_key", "streamkey", "password", "oauth", "rtmp://", "device_id\": \"{"):
                self.assertNotIn(word, text, fn + ": " + word)

    def test_bottom_bar_is_on_top_and_the_panel_clears_it(self):
        for fn, k in (("Wuber-stream-1080p.json", 1), ("Wuber-stream-4k.json", 2)):
            col = load(fn)
            by = {s["name"]: s for s in col["sources"]}
            cw, ch = col["resolution"]["x"], col["resolution"]["y"]
            st = by["Wuber bottom bar"]["settings"]
            self.assertEqual((st["width"], st["height"]), (cw, ch))
            for sc in ("Wuber - Live", "Wuber - Starting soon", "Wuber - Be right back", "Wuber - Auto away"):
                items = by[sc]["settings"]["items"]
                top = items[-1]                      # OBS draws the last item on top
                self.assertEqual((top["name"], top["visible"]), ("Wuber bottom bar", True), fn + ": " + sc)
                self.assertEqual((top["bounds"]["x"], top["bounds"]["y"]), (float(cw), float(ch)))
                panel = [i for i in items if i["name"] == "Wuber panel"][0]
                self.assertLessEqual(panel["pos"]["y"] + panel["bounds"]["y"], ch - 48 * k, fn + ": " + sc)

    def test_bottom_bar_lines_are_public_text(self):
        with open(os.path.join(KIT, "overlay", "bottom-bar-lines.txt"), encoding="utf-8") as fh:
            lines = [s for s in (l.strip() for l in fh) if s and s[0] not in "#@"]
        self.assertGreaterEqual(len(lines), 5)
        for line in lines:
            self.assertIsNone(re.search(r"\bfree\b|\bvip\b|reward|viewer|\bchat\b|[A-Za-z]:\\|\\", line, re.I), line)
        # in the repository (not in the unzipped kit) the release-text rules apply to them too
        tool = os.path.join(os.path.dirname(KIT), "tools", "release-text-check.py")
        if os.path.isfile(tool):
            with tempfile.TemporaryDirectory() as t:
                out = os.path.join(t, "lines.md")
                with open(out, "w", encoding="utf-8") as fh:
                    fh.write("\n".join(lines) + "\n")
                r = subprocess.run([sys.executable, tool, "--files", out], capture_output=True, text=True)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_masks_scale_with_the_canvas(self):
        for fn, cw in (("Wuber-stream-1080p.json", 1920), ("Wuber-stream-4k.json", 3840)):
            col = load(fn)
            self.assertEqual(col["resolution"]["x"], cw)
            by = {s["name"]: s for s in col["sources"]}
            for sc in ("Wuber - Live", "Wuber - Masks"):
                for it in by[sc]["settings"]["items"]:
                    if it["name"] in ("Wow game capture", "Wuber - Masks", "Privacy masks", "Privacy masks - PANIC"):
                        self.assertEqual(it["bounds_type"], 2, it["name"])
                        self.assertEqual(it["bounds"]["x"], float(cw), it["name"])
            # the mask pages are canvas sized: masks.html finds the game picture itself, so there is no size to type
            for page in ("Privacy masks", "Privacy masks - PANIC"):
                m = by[page]["settings"]
                self.assertEqual((m["width"], m["height"]), (col["resolution"]["x"], col["resolution"]["y"]), fn + ": " + page)

    def test_panel_scaled_for_4k(self):
        by = {s["name"]: s for s in load("Wuber-stream-4k.json")["sources"]}
        self.assertEqual((by["Wuber panel"]["settings"]["width"], by["Wuber panel"]["settings"]["height"]), (1280, 400))
        self.assertIn("zoom: 2", by["Wuber panel"]["settings"]["css"])


if __name__ == "__main__":
    unittest.main()
