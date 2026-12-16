"""Music in the kit: the OBS source, its levels, the folder, and what the helper's page may ask. Windows PowerShell, no OBS, no sound.
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)"""
import json
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_setup_tool as t  # noqa: E402

HEAD = {"Content-Type": "application/json", "X-Wuber-Kit": "1"}
WITH_MUSIC = ["Wuber - Live", "Wuber - Starting soon", "Wuber - Be right back", "Wuber - Auto away", "Wuber - Privacy screen"]


def touch(path, data=b"RIFFxxxx"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(data)


class Music(unittest.TestCase):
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

    def listed(self):
        text = t.read(os.path.join(self.kit, "overlay", "music-list.js")).decode("utf-8")
        self.assertTrue(text.startswith("window.WUBER_MUSIC = "), text)
        return json.loads(text.split("=", 1)[1].strip().rstrip(";"))["tracks"]

    def items(self):
        st, _ = self.state(self.base)
        return {i["id"]: i for i in st["items"]}, st

    def test_the_music_source_its_scenes_and_levels(self):
        self.setup_ok()
        col = t.load(self.scene("Wuber_stream.json"))
        by = {s["name"]: s for s in col["sources"]}
        music = by["Music"]
        self.assertEqual(music["id"], "browser_source")
        self.assertTrue(music["settings"]["reroute_audio"], "Control audio via OBS")
        self.assertFalse(music["settings"]["shutdown"])
        self.assertTrue(music["settings"]["is_local_file"])
        self.assertTrue(music["settings"]["local_file"].endswith("/overlay/music.html"))
        self.assertFalse(music["muted"])
        inside = sorted(s["name"] for s in col["sources"] if s["id"] == "scene"
                        for i in s["settings"]["items"] if i["name"] == "Music" and i["visible"])
        self.assertEqual(inside, sorted(WITH_MUSIC))
        for s in col["sources"]:
            if s["id"] == "scene":
                ids = [i["id"] for i in s["settings"]["items"]]
                self.assertEqual(len(ids), len(set(ids)), s["name"])
                self.assertGreaterEqual(s["settings"]["id_counter"], max(ids), s["name"])
        self.assertAlmostEqual(by["Game audio"]["volume"], 0.398)
        self.assertAlmostEqual(music["volume"], 0.355)
        # in Live the player takes it down again (music-core.js QUIET), so it is well under the game
        self.assertLess(music["volume"] * 0.4, by["Game audio"]["volume"] / 2)
        ids = {s["id"] for s in col["sources"]}
        self.assertFalse(ids & t.cc.DESKTOP_AUDIO_IDS)
        self.assertFalse([k for k in col if k.startswith(("DesktopAudioDevice", "AuxAudioDevice"))])
        self.assertEqual(t.cc.check_collection(col, self.kit.replace("\\", "/") + "/overlay"), [])

    def test_an_empty_folder_is_fine(self):
        self.setup_ok()
        self.assertEqual(self.listed(), [])
        self.assertTrue(os.path.isfile(os.path.join(self.kit, "music", "LICENCES.txt")))
        self.base = self.serve()
        items, st = self.items()
        self.assertEqual((items["music"]["state"], items["music"]["title"], st["tracks"]), ("warn", "Music: none", 0))
        code, body, _ = self.ask(self.base + "api/tracks")
        self.assertEqual((code, json.loads(body.decode("utf-8"))["tracks"]), (200, []))
        self.assertEqual(self.ask(self.base + "api/track/0")[0], 404)

    def test_only_audio_files_of_the_music_folder(self):
        music = os.path.join(self.kit, "music")
        touch(os.path.join(music, "Lofi", "1. It's [here] #1", "a b.wav"), b"first")
        touch(os.path.join(music, "b.MP3"), b"second")
        for other in ("notes.txt", "cover.jpg", "run.exe", os.path.join("_to_delete", "old.mp3")):
            touch(os.path.join(music, other))
        touch(os.path.join(self.kit, "outside.mp3"))
        licences = os.path.join(music, "LICENCES.txt")
        touch(licences, b"My own list, no newline at the end")
        self.setup_ok()
        self.assertEqual(self.listed(), ["b.MP3", "Lofi/1. It's [here] #1/a b.wav"])
        self.assertEqual(t.read(licences), b"My own list, no newline at the end", "an existing list is never rewritten")
        self.base = self.serve()
        items, st = self.items()
        self.assertEqual((items["music"]["state"], items["music"]["title"], st["tracks"]), ("ok", "Music: 2 tracks", 2))
        code, body, head = self.ask(self.base + "api/track/1")
        self.assertEqual((code, body, head["Content-Type"]), (200, b"first", "audio/wav"))
        self.assertIn("media-src 'self' blob:", head["Content-Security-Policy"])
        for bad in ("api/track/2", "api/track/../outside.mp3", "api/track/..%2Foutside.mp3", "music/b.MP3"):
            self.assertEqual(self.ask(self.base + bad)[0], 404, bad)

    def test_the_licence_list_and_the_folder_button(self):
        self.setup_ok()
        self.base = self.serve()
        row = {"track": "Lofi/One\r\nfake | row", "source": "StreamBeats", "licence": "StreamBeats Sync_Use License"}
        code, body, _ = self.ask(self.base + "api/licence", row, HEAD)
        self.assertTrue(json.loads(body.decode("utf-8"))["ok"], body)
        lines = t.read(os.path.join(self.kit, "music", "LICENCES.txt")).decode("utf-8").splitlines()
        self.assertEqual(lines[-1], "Lofi/One  fake   row | StreamBeats | StreamBeats Sync_Use License")
        code, body, _ = self.ask(self.base + "api/licence", {"track": "x"}, HEAD)
        self.assertFalse(json.loads(body.decode("utf-8"))["ok"])
        self.assertEqual(self.ask(self.base + "api/licence", row)[0], 403)
        self.assertEqual(self.ask(self.base + "api/open-music", {}, {"Content-Type": "application/json"})[0], 403)
        code, body, _ = self.ask(self.base + "api/open-music", {}, HEAD)
        self.assertTrue(json.loads(body.decode("utf-8"))["ok"], body)

    def test_the_player_page_reaches_nothing(self):
        page = t.read(os.path.join(t.KIT, "overlay", "music.html")).decode("utf-8")
        self.assertIn("connect-src 'none'", page)
        for name in ("music.html", "music-core.js"):
            text = t.read(os.path.join(t.KIT, "overlay", name)).decode("utf-8")
            self.assertNotRegex(text, r"https?://|fetch\(|XMLHttpRequest|WebSocket", name)


if __name__ == "__main__":
    unittest.main()
