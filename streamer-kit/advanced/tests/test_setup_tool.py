"""START HERE (setup/wuber-kit.ps1) against a made-up OBS settings folder. Stdlib unittest, Windows PowerShell only.
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)

Run from the kit folder:  python -m unittest discover -s advanced/tests -v
Nothing here touches a real OBS, a real microphone or the network: every run gets its own temporary folders,
the microphone list is made up (WUBER_KIT_TEST_MICS) and the page is only asked on 127.0.0.1."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
import urllib.error
import urllib.request

ADV = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.dirname(ADV)
sys.path.insert(0, os.path.join(ADV, "tools"))
sys.path.insert(0, os.path.join(ADV, "obs"))
import build_collection as bc  # noqa: E402
import check_collection as cc  # noqa: E402

POWERSHELL = shutil.which("powershell")
MIC = "wuber-kit-pick-your-microphone"
MICS = [{"id": "{0.0.1.00000000}.{11111111-1111-1111-1111-111111111111}", "name": "Microphone (Test USB Mic)"},
        {"id": "{0.0.1.00000000}.{22222222-2222-2222-2222-222222222222}", "name": "Headset (Test Buds Hands-Free)"}]
USER_INI = ("[General]\r\nFirstRun=true\r\n\r\n[BasicWindow]\r\nPreviewEnabled=true\r\nExtraBrowserDocks=[]\r\n\r\n"
            "[Basic]\r\nProfile=Main profile\r\nProfileDir=Main_profile\r\nSceneCollection=Old one\r\nSceneCollectionFile=Old_one.json\r\nConfigOnNewProfile=true\r\n")
OLD = {"name": "Old one", "current_scene": "Scene", "sources": [
    {"name": "Scene", "id": "scene", "uuid": "a", "settings": {"items": []}},
    {"name": "Screen", "id": "monitor_capture", "uuid": "b", "settings": {"monitor": 0}}]}


def read(path):
    with open(path, "rb") as fh:
        return fh.read()


def load(path):
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


@unittest.skipUnless(sys.platform == "win32" and POWERSHELL, "needs Windows PowerShell")
class SetupTool(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="wuber kit test (it's) ")
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.kit = self.copy_kit("Wuber Streamer Kit (my copy)")
        self.obs = os.path.join(self.tmp, "app data", "obs-studio")
        self.rec = os.path.join(self.tmp, "my videos")
        os.makedirs(self.rec)
        self.make_obs(1920, 1080)
        self.procs = []
        self.addCleanup(self.stop_all)

    # ---- helpers
    def copy_kit(self, name):
        kit = os.path.join(self.tmp, name)
        for part in ("setup", "overlay"):
            shutil.copytree(os.path.join(KIT, part), os.path.join(kit, part), ignore=shutil.ignore_patterns("masks-config.js"))
        logo = os.path.join(kit, "overlay", "wuber-logo.png")
        if not os.path.isfile(logo):          # in the repository the logo is added when the zip is built
            with open(logo, "wb") as fh:
                fh.write(b"\x89PNG\r\n\x1a\n")
        return kit

    def make_obs(self, cw, ch, main="user.ini", text=USER_INI):
        prof = os.path.join(self.obs, "basic", "profiles", "Main_profile")
        os.makedirs(prof, exist_ok=True)
        os.makedirs(os.path.join(self.obs, "basic", "scenes"), exist_ok=True)
        with open(os.path.join(self.obs, main), "wb") as fh:
            fh.write(text.encode("utf-8"))
        with open(os.path.join(prof, "basic.ini"), "wb") as fh:
            fh.write(("[General]\nName=Main profile\n\n[Output]\nMode=Simple\n\n[SimpleOutput]\nFilePath=%s\n\n[Video]\nBaseCX=%d\nBaseCY=%d\nOutputCX=1280\nOutputCY=720\n"
                      % (self.rec.replace("\\", "\\\\"), cw, ch)).encode("utf-8"))
        with open(os.path.join(self.obs, "basic", "scenes", "Old_one.json"), "w", encoding="utf-8") as fh:
            json.dump(OLD, fh)

    def scene(self, name):
        return os.path.join(self.obs, "basic", "scenes", name)

    def env(self):
        e = dict(os.environ)
        e["WUBER_KIT_TEST_MICS"] = json.dumps(MICS)
        e["WUBER_KIT_SHOTS"] = os.path.join(self.tmp, "shots")
        return e

    def run_tool(self, *args, kit=None, obs_process="no-such-program-wuber"):
        cmd = [POWERSHELL, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(kit or self.kit, "setup", "wuber-kit.ps1"),
               "-ObsConfig", self.obs, "-ObsProcess", obs_process] + list(args)
        r = subprocess.run(cmd, capture_output=True, text=True, env=self.env(), timeout=120)
        return r.returncode, r.stdout + r.stderr

    def setup_ok(self, **kw):
        code, out = self.run_tool("-Do", "setup", "-NoWait", **kw)
        self.assertEqual(code, 0, out)
        return out

    def serve(self, obs_process="no-such-program-wuber"):
        addr = os.path.join(self.tmp, "address-%d.txt" % len(self.procs))
        p = subprocess.Popen([POWERSHELL, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(self.kit, "setup", "wuber-kit.ps1"),
                              "-Do", "serve", "-NoBrowser", "-AddressFile", addr, "-IdleMinutes", "2", "-ObsConfig", self.obs, "-ObsProcess", obs_process],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=self.env())
        self.procs.append(p)
        for _ in range(150):
            if os.path.isfile(addr) and os.path.getsize(addr):
                break
            time.sleep(0.1)
        with open(addr, encoding="utf-8") as fh:
            url = fh.read().strip()
        self.assertRegex(url, r"^http://127\.0\.0\.1:\d+/[0-9a-f]{32}/setup/start-here\.html$")
        return url.rsplit("/setup/", 1)[0] + "/"

    def stop_all(self):
        for p in self.procs:
            p.terminate()          # this one process, by its own handle
            try:
                p.wait(10)
            except subprocess.TimeoutExpired:
                p.kill()

    def ask(self, url, data=None, headers=None):
        req = urllib.request.Request(url, data=None if data is None else json.dumps(data).encode("utf-8"), headers=headers or {})
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                return r.status, r.read(), dict(r.headers)
        except urllib.error.HTTPError as e:
            return e.code, e.read(), dict(e.headers)

    def state(self, base):
        code, body, _ = self.ask(base + "api/state")
        self.assertEqual(code, 200)
        st = json.loads(body.decode("utf-8"))
        return st, {i["id"]: i["state"] for i in st["items"]}

    # ---- the collection it writes
    def test_same_collection_as_the_python_builder(self):
        overlay = self.kit.replace("\\", "/") + "/overlay"

        def tidy(col):
            names = {s["uuid"]: s["name"] for s in col["sources"]}
            for s in col["sources"]:
                s["uuid"] = s["name"]
                for it in s["settings"].get("items", []) if s["id"] == "scene" else []:
                    it["source_uuid"] = names[it["source_uuid"]]
            return col

        def same(a, b, where):
            if isinstance(a, dict):
                self.assertIsInstance(b, dict, where)
                self.assertEqual(sorted(a), sorted(b), where)
                for k in a:
                    same(a[k], b[k], where + "/" + k)
            elif isinstance(a, list):
                self.assertIsInstance(b, list, where)
                self.assertEqual(len(a), len(b), where)
                for i, (x, y) in enumerate(zip(a, b)):
                    same(x, y, where + "/" + str(i))
            elif isinstance(a, bool) or isinstance(b, bool) or a is None or isinstance(a, str):
                self.assertEqual(a, b, where)
            else:
                self.assertAlmostEqual(float(a), float(b), 6, where)

        old = bc.OVERLAY
        self.addCleanup(setattr, bc, "OVERLAY", old)
        bc.OVERLAY = overlay
        for cw, ch in ((1920, 1080), (2560, 1440), (3840, 2160), (3440, 1440), (1280, 720), (1920, 1200)):
            out = os.path.join(self.tmp, "built-%dx%d.json" % (cw, ch))
            code, text = self.run_tool("-Do", "build", "-Canvas", "%dx%d" % (cw, ch), "-Out", out)
            self.assertEqual(code, 0, text)
            same(tidy(bc.build(cw, ch, "Wuber stream")), tidy(load(out)), "%dx%d" % (cw, ch))

    def test_fresh_setup_on_three_canvases(self):
        for cw, ch in ((1920, 1080), (2560, 1440), (3840, 2160)):
            with self.subTest(canvas="%dx%d" % (cw, ch)):
                shutil.rmtree(self.obs)
                shutil.rmtree(os.path.join(self.kit, "backups"), True)
                self.make_obs(cw, ch)
                ini, old, prof = read(os.path.join(self.obs, "user.ini")), read(self.scene("Old_one.json")), read(os.path.join(self.obs, "basic", "profiles", "Main_profile", "basic.ini"))
                out = self.setup_ok()
                self.assertIn("%d x %d" % (cw, ch), out)
                col = load(self.scene("Wuber_stream.json"))
                self.assertEqual((col["name"], col["resolution"]), ("Wuber stream", {"x": cw, "y": ch}))
                overlay = self.kit.replace("\\", "/") + "/overlay"
                self.assertEqual(cc.check_collection(col, overlay), [])
                by = {s["name"]: s for s in col["sources"]}
                for s in col["sources"]:
                    if s["id"] == "browser_source":      # the real folder, spaces, brackets and all, is filled in
                        self.assertTrue(s["settings"]["local_file"].startswith(overlay + "/"), s["settings"]["local_file"])
                        self.assertTrue(os.path.isfile(s["settings"]["local_file"]), s["settings"]["local_file"])
                for page in ("Privacy masks", "Privacy masks - PANIC", "Wuber bottom bar"):
                    self.assertEqual((by[page]["settings"]["width"], by[page]["settings"]["height"]), (cw, ch), page)
                self.assertEqual(by["Mic/Aux"]["settings"]["device_id"], MIC)      # no microphone until one is picked
                self.assertNotIn("DesktopAudioDevice1", col)
                self.assertNotIn("AuxAudioDevice1", col)
                # OBS's own files: two lines of user.ini changed, nothing else anywhere
                new = read(os.path.join(self.obs, "user.ini")).decode("utf-8")
                want = ini.decode("utf-8").replace("SceneCollection=Old one", "SceneCollection=Wuber stream").replace("SceneCollectionFile=Old_one.json", "SceneCollectionFile=Wuber_stream.json")
                self.assertEqual(new, want)
                self.assertEqual(read(self.scene("Old_one.json")), old)
                self.assertEqual(read(os.path.join(self.obs, "basic", "profiles", "Main_profile", "basic.ini")), prof)
                self.assertEqual(sorted(os.listdir(os.path.join(self.obs, "basic", "scenes"))), ["Old_one.json", "Wuber_stream.json"])
                kept = [os.path.join(d, f) for d, _, fs in os.walk(os.path.join(self.kit, "backups")) for f in fs]
                self.assertEqual([os.path.basename(k) for k in kept], ["user.ini"])
                self.assertEqual(read(kept[0]), ini)

    def test_refuses_while_obs_is_open(self):
        ini = read(os.path.join(self.obs, "user.ini"))
        code, out = self.run_tool("-Do", "setup", "-NoWait", obs_process="powershell")     # a program that is certainly running
        self.assertEqual(code, 3, out)
        self.assertIn("Close OBS", out)
        self.assertEqual(os.listdir(os.path.join(self.obs, "basic", "scenes")), ["Old_one.json"])
        self.assertEqual(read(os.path.join(self.obs, "user.ini")), ini)

    def test_a_collection_with_the_same_name_is_never_replaced(self):
        mine = {"name": "Wuber stream", "current_scene": "S", "sources": [{"name": "S", "id": "scene", "uuid": "a", "settings": {"items": []}}]}
        with open(self.scene("Wuber_stream.json"), "w", encoding="utf-8") as fh:
            json.dump(mine, fh)
        before = read(self.scene("Wuber_stream.json"))
        out = self.setup_ok()
        self.assertIn('"Wuber stream 2"', out)
        self.assertEqual(read(self.scene("Wuber_stream.json")), before)
        self.assertEqual(load(self.scene("Wuber_stream_2.json"))["name"], "Wuber stream 2")
        self.assertIn("SceneCollection=Wuber stream 2\r\nSceneCollectionFile=Wuber_stream_2.json", read(os.path.join(self.obs, "user.ini")).decode("utf-8"))

    def test_a_second_run_changes_nothing(self):
        self.setup_ok()
        first, ini = read(self.scene("Wuber_stream.json")), read(os.path.join(self.obs, "user.ini"))
        out = self.setup_ok()
        self.assertIn("already has", out)
        self.assertEqual(read(self.scene("Wuber_stream.json")), first)
        self.assertEqual(read(os.path.join(self.obs, "user.ini")), ini)
        self.assertEqual(sorted(os.listdir(os.path.join(self.obs, "basic", "scenes"))), ["Old_one.json", "Wuber_stream.json"])

    def test_a_moved_kit_folder_is_put_right(self):
        self.setup_ok()
        moved = os.path.join(self.tmp, "moved here")
        os.rename(self.kit, moved)
        out = self.setup_ok(kit=moved)
        self.assertIn("moved the kit folder", out)
        col = load(self.scene("Wuber_stream.json"))
        overlay = moved.replace("\\", "/") + "/overlay"
        self.assertEqual(cc.check_collection(col, overlay), [])
        self.assertEqual(sorted(os.listdir(os.path.join(self.obs, "basic", "scenes"))), ["Old_one.json", "Wuber_stream.json"])
        self.assertTrue([f for d, _, fs in os.walk(os.path.join(moved, "backups")) for f in fs if f == "Wuber_stream.json"])

    def test_no_obs_and_a_broken_kit_stop_with_plain_words(self):
        empty = os.path.join(self.tmp, "nothing here")
        os.makedirs(empty)
        saved, self.obs = self.obs, empty
        code, out = self.run_tool("-Do", "setup", "-NoWait")
        self.obs = saved
        self.assertEqual(code, 2, out)
        self.assertIn("obsproject.com", out)
        os.remove(os.path.join(self.kit, "overlay", "wuber-logo.png"))
        code, out = self.run_tool("-Do", "setup", "-NoWait")
        self.assertEqual(code, 4, out)
        self.assertIn("Extract All", out)
        self.assertEqual(os.listdir(os.path.join(self.obs, "basic", "scenes")), ["Old_one.json"])

    def test_older_obs_keeps_the_choice_in_global_ini(self):
        os.remove(os.path.join(self.obs, "user.ini"))
        self.make_obs(1920, 1080, main="global.ini", text="[General]\nLastVersion=1\n\n[Basic]\nProfile=Main profile\nProfileDir=Main_profile\nSceneCollection=Old one\nSceneCollectionFile=Old_one\n")
        self.setup_ok()
        self.assertIn("SceneCollection=Wuber stream\nSceneCollectionFile=Wuber_stream\n", read(os.path.join(self.obs, "global.ini")).decode("utf-8"))

    # ---- the rules it checks
    def test_safety_rules_agree_with_the_python_check(self):
        base = bc.build(1920, 1080, "Wuber stream")
        cases = [("clean", None, None)]
        for bad_id, settings in [
            ("window_capture", {"window": "Home - Google Chrome:Chrome_WidgetWin_1:chrome.exe"}), ("monitor_capture", {"monitor": 0}), ("display_capture", {}),
            ("game_capture", {"capture_mode": "window", "window": "Tab:Chrome_WidgetWin_1:firefox.exe"}), ("game_capture", {"capture_mode": "any_fullscreen"}),
            ("browser_source", {"url": "https://www.youtube.com/", "is_local_file": False}), ("wasapi_process_output_capture", {"window": "x:y:brave.exe"}),
            ("vlc_source", {"playlist": [{"value": "https://example.com/a.mp4"}]}), ("ffmpeg_source", {"input": "https://example.com/a.mp4", "is_local_file": False}),
            ("wasapi_output_capture", {}), ("text_gdiplus_v3", {"read_from_file": True, "file": "folder/chat.txt"}),
        ]:
            cases.append((bad_id + " " + json.dumps(settings), {"name": "BAD", "id": bad_id, "uuid": "u", "settings": settings}, None))
        cases += [("desktop audio key", None, "DesktopAudioDevice1"), ("settings microphone key", None, "AuxAudioDevice1")]
        for label, source, key in cases:
            col = json.loads(json.dumps(base))
            if source:
                col["sources"].append(source)
            if key:
                col[key] = {"name": "x", "id": "wasapi_input_capture", "settings": {"device_id": "default"}}
            path = os.path.join(self.tmp, "case.json")
            with open(path, "w", encoding="utf-8") as fh:
                json.dump(col, fh)
            code, out = self.run_tool("-Do", "safety", "-File", path)
            self.assertEqual(code, 1 if cc.check_collection(col) else 0, label + ": " + out)
            self.assertEqual(code, 0 if label == "clean" else 1, label)

    # ---- the page and the checklist
    def test_page_checklist_microphone_and_masks(self):
        self.setup_ok()
        base = self.serve()
        st, by = self.state(base)
        self.assertEqual((by["setup"], by["active"], by["safe"], by["mic"], by["masks"]), ("ok", "ok", "ok", "todo", "todo"))
        self.assertEqual(st["left"], 2)
        self.assertEqual([(m["name"], m["phone"], m["picked"]) for m in st["mics"]],
                         [("Microphone (Test USB Mic)", False, False), ("Headset (Test Buds Hands-Free)", True, False)])
        # the files of the page, and only those
        code, body, head = self.ask(base + "setup/start-here.html")
        self.assertEqual(code, 200)
        self.assertIn("connect-src 'self'", head.get("Content-Security-Policy", ""))
        for good in ("setup/start-here.js", "setup/draw-masks.html", "setup/kit.css", "overlay/masks-editor.js", "overlay/wuber-logo.png"):
            self.assertEqual(self.ask(base + good)[0], 200, good)
        for bad in ("setup/wuber-kit.ps1", "setup/..%2F..%2FREADME.md", "setup/../../x", "setup/..%5C..%5CREADME.md", "advanced/obs/build_collection.py", "backups/x", "overlay/masks-config.js", "api/nothing"):
            self.assertEqual(self.ask(base + bad)[0], 404, bad)
        port = re.match(r"(http://127\.0\.0\.1:\d+)/", base).group(1)
        self.assertEqual(self.ask(port + "/setup/start-here.html")[0], 404)                  # no address without the secret part
        self.assertEqual(self.ask(port + "/" + "0" * 32 + "/api/state")[0], 404)
        # writes are refused unless they come from the page itself
        hdr = {"Content-Type": "application/json", "X-Wuber-Kit": "1"}
        self.assertEqual(self.ask(base + "api/mic", {"id": MICS[0]["id"]}, {"Content-Type": "application/json"})[0], 403)
        self.assertEqual(self.ask(base + "api/mic", {"id": MICS[0]["id"]}, dict(hdr, Origin="https://example.com"))[0], 403)
        self.assertEqual(load(self.scene("Wuber_stream.json"))["sources"][-1]["settings"]["device_id"], MIC)
        # the microphone: only one from the list, and only that one value changes in the collection
        before = load(self.scene("Wuber_stream.json"))
        code, body, _ = self.ask(base + "api/mic", {"id": "default"}, hdr)
        self.assertFalse(json.loads(body)["ok"])
        code, body, _ = self.ask(base + "api/mic", {"id": MICS[0]["id"]}, hdr)
        self.assertTrue(json.loads(body)["ok"], body)
        after = load(self.scene("Wuber_stream.json"))
        self.assertEqual(after["sources"][-1]["settings"]["device_id"], MICS[0]["id"])
        after["sources"][-1]["settings"]["device_id"] = MIC
        self.assertEqual(after, before)
        self.assertEqual(cc.check_collection(after, self.kit.replace("\\", "/") + "/overlay"), [])
        # the masks: saved straight into the overlay folder, as names and whole numbers
        target = os.path.join(self.kit, "overlay", "masks-config.js")
        for wrong in ({"game": [2688, 2160], "boxes": []}, {"game": [2688, 2160], "boxes": [{"name": "Chat", "x": 2600, "y": 0, "w": 200, "h": 50}]},
                      {"game": [10, 10], "boxes": [{"name": "Chat", "x": 0, "y": 0, "w": 5, "h": 5}]}):
            self.assertFalse(json.loads(self.ask(base + "api/masks", wrong, hdr)[1])["ok"], wrong)
            self.assertFalse(os.path.exists(target))
        boxes = {"game": [2688, 2160], "boxes": [{"name": "Chat", "x": 0, "y": 1512, "w": 1210, "h": 648},
                                                 {"name": "</script><b>\"x\\", "x": 10.4, "y": 20.6, "w": 30.2, "h": 40.5}]}
        code, body, _ = self.ask(base + "api/masks", boxes, hdr)
        self.assertTrue(json.loads(body)["ok"], body)
        text = read(target).decode("utf-8")
        m = re.search(r"window\.WUBER_MASKS = (\{.*\});", text, re.S)
        self.assertEqual(json.loads(m.group(1)), {"game": [2688, 2160], "boxes": [{"name": "Chat", "x": 0, "y": 1512, "w": 1210, "h": 648},
                                                                                   {"name": "/scriptbx", "x": 10, "y": 20, "w": 31, "h": 41}]})
        self.assertEqual(self.ask(base + "overlay/masks-config.js")[0], 200)
        # saving again keeps a copy of the old boxes
        boxes["boxes"] = boxes["boxes"][:1]
        self.assertTrue(json.loads(self.ask(base + "api/masks", boxes, hdr)[1])["ok"])
        self.assertTrue([f for d, _, fs in os.walk(os.path.join(self.kit, "backups")) for f in fs if f == "masks-config.js"])
        st, by = self.state(base)
        self.assertEqual((by["mic"], by["masks"], by["shape"], st["left"]), ("ok", "ok", "warn", 0))      # 2688x2160 is not the canvas's shape
        self.assertEqual(by["recording"], "wait")
        with open(os.path.join(self.rec, "2026-12-16 10-00-00.mkv"), "wb") as fh:
            fh.write(b"x")
        self.assertEqual(self.state(base)[1]["recording"], "ok")
        # the newest game screenshot, from the game's folder
        self.assertEqual(self.ask(base + "api/shot")[0], 404)
        os.makedirs(os.path.join(self.tmp, "shots"))
        with open(os.path.join(self.tmp, "shots", "WoWScrnShot_121626_100000.jpg"), "wb") as fh:
            fh.write(b"\xff\xd8picture")
        code, body, head = self.ask(base + "api/shot")
        self.assertEqual((code, body, head.get("Content-Type")), (200, b"\xff\xd8picture", "image/jpeg"))
        self.assertTrue(self.state(base)[0]["shot"]["found"])

    def test_checklist_tells_what_is_wrong(self):
        self.setup_ok()
        path = self.scene("Wuber_stream.json")
        col = load(path)
        col["sources"].append({"name": "My screen", "id": "monitor_capture", "uuid": "z", "settings": {"monitor": 0}})
        col["sources"][-2]["settings"]["device_id"] = "default"
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(col, fh)
        ini = os.path.join(self.obs, "user.ini")
        with open(ini, "wb") as fh:
            fh.write(USER_INI.encode("utf-8"))
        with open(os.path.join(self.kit, "overlay", "masks-config.js"), "w", encoding="utf-8") as fh:
            fh.write("window.WUBER_MASKS = {\"game\":[1920,1080],\"boxes\":[")
        code, out = self.run_tool("-Do", "check", "-Json")
        self.assertEqual(code, 1, out)
        st = json.loads(out[out.index("{"):])
        by = {i["id"]: i for i in st["items"]}
        self.assertEqual((by["active"]["state"], by["safe"]["state"], by["mic"]["state"], by["masks"]["state"]), ("todo", "bad", "warn", "bad"))
        self.assertIn("Old one", by["active"]["title"])
        self.assertIn("monitor_capture", by["safe"]["detail"])
        # the page refuses to change the microphone while OBS is open
        base = self.serve(obs_process="powershell")
        code, body, _ = self.ask(base + "api/mic", {"id": MICS[0]["id"]}, {"Content-Type": "application/json", "X-Wuber-Kit": "1"})
        self.assertFalse(json.loads(body)["ok"])
        self.assertIn("Close OBS", json.loads(body)["message"])
        self.assertTrue(self.state(base)[0]["obsOpen"])

    def test_game_picture_line_reads_obs_log(self):
        self.setup_ok()
        logs = os.path.join(self.obs, "logs")
        os.makedirs(logs)
        tag = "02:00:00.000: [game-capture: 'Wow game capture'] "

        def game(lines):
            with open(os.path.join(logs, "2026-12-16 02-00-00.txt"), "w", encoding="utf-8") as fh:
                fh.write("02:00:00.000: other line\n" + "".join(tag + l + "\n" for l in lines))
            code, out = self.run_tool("-Do", "check", "-Json", obs_process="powershell")
            return {i["id"]: i["state"] for i in json.loads(out[out.index("{"):])["items"]}["game"]

        self.assertEqual(game([]), "wait")
        self.assertEqual(game(["attempting to hook process: Wow.exe"]), "warn")
        self.assertEqual(game(["attempting to hook process: Wow.exe", "shared texture capture successful"]), "ok")
        self.assertEqual(game(["attempting to hook process: Wow.exe", "shared texture capture successful", "capture stopped"]), "wait")


class Words(unittest.TestCase):
    """What a streamer reads: plain public text, no outside addresses in the scripts, and a launcher that survives a zip."""

    def text(self, *parts):
        with open(os.path.join(KIT, *parts), encoding="utf-8") as fh:
            return fh.read()

    def test_public_text_rules(self):
        for parts in (("setup", "start-here.html"), ("setup", "start-here.js"), ("setup", "draw-masks.html"), ("setup", "draw-masks.js"), ("setup", "wuber-kit.ps1"), ("START HERE.cmd",)):
            t = self.text(*parts)
            self.assertIsNone(re.search(r"(?<!hands-)(?<!hands )\bfree\b|\bvip\b|\breward|\bprize", t, re.I), parts)
            self.assertIsNone(re.search(r"(?<![A-Za-z])[A-Z]:\\|\bPR ?#?\d+|\bjob \d+", t), parts)
            self.assertTrue(all(ord(c) < 128 for c in t), parts)       # Windows PowerShell 5.1 and cmd read plain ASCII safely

    def test_pages_reach_only_the_helper(self):
        for name in ("start-here.js", "draw-masks.js"):
            js = re.sub(r"^\s*//.*$", "", self.text("setup", name), flags=re.M)
            self.assertIsNone(re.search(r"XMLHttpRequest|sendBeacon|WebSocket|EventSource|RTCPeerConnection|localStorage|sessionStorage|indexedDB|https?://", js), name)
            self.assertTrue(all(re.match(r'fetch\("\.\./api/(state|mic|masks)"', c) for c in re.findall(r"fetch\([^,)]*", js)), name)
        links = set(re.findall(r'href="(https?://[^"]+)"', self.text("setup", "start-here.html")))
        self.assertEqual(links, {"https://www.curseforge.com/wow/addons/wuber", "https://wuber.io/"})
        self.assertIn("Use the Wuber logo however you like", self.text("setup", "start-here.html"))

    def test_launcher(self):
        cmd = self.text("START HERE.cmd")
        self.assertIn('if not exist "%~dp0setup\\wuber-kit.ps1"', cmd)           # double-clicked inside the zip: say so
        self.assertIn("Extract All", cmd)
        self.assertIn('powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup\\wuber-kit.ps1"', cmd)
        with open(os.path.join(KIT, "START HERE.cmd"), "rb") as fh:
            raw = fh.read()
        self.assertNotIn(b"\n", raw.replace(b"\r\n", b""))                       # cmd wants CRLF line ends
        ps = self.text("setup", "wuber-kit.ps1")
        self.assertIn("http://127.0.0.1:", ps)                                   # this PC only
        self.assertNotIn("http://+", ps)
        self.assertNotIn("0.0.0.0", ps)
        self.assertIsNone(re.search(r"Stop-Process|Remove-Item|Invoke-WebRequest|Invoke-RestMethod|DownloadString|Net\.WebClient", ps))


if __name__ == "__main__":
    unittest.main()
