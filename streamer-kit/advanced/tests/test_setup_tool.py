"""START HERE (setup/wuber-kit.ps1) against a made-up OBS settings folder. Stdlib unittest, Windows PowerShell only.
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)

Run from the kit folder:  python -m unittest discover -s advanced/tests -v
Nothing here touches a real OBS, a real microphone or the network: every run gets its own temporary folders,
the microphone list is made up (WUBER_KIT_TEST_MICS) and the page is only asked on 127.0.0.1."""
import base64
import hashlib
import json
import os
import re
import socket
import struct
import threading
import zlib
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


# ---- a made-up OBS WebSocket server (obs-websocket protocol 5, stdlib only) for the login cover watcher
def make_png(w, h, marker, s):
    """A w x h picture of a dark game; with marker=True, Wuber's magenta and green blocks (16 game pixels each) at the top left."""
    dark, a, b = bytes((30, 40, 50)), bytes((255, 0, 255)), bytes((0, 255, 0))
    na, nb, mh = int(round(16 * s)), int(round(32 * s)) - int(round(16 * s)), int(round(16 * s))
    top = b"\x00" + (a * na + b * nb + dark * (w - na - nb) if marker else dark * w)
    rest = b"\x00" + dark * w
    raw = top * mh + rest * (h - mh)

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


class FakeObs:
    GW, GH = 1920, 1080

    def __init__(self, password):
        self.password = password
        self.marker = False
        self.sets = []          # (monotonic time, cover enabled)
        self.beats = []         # (monotonic time, seen)
        self.shots = 0
        self.closed = False
        self.srv = socket.socket()
        self.srv.bind(("127.0.0.1", 0))
        self.srv.listen(5)
        self.port = self.srv.getsockname()[1]
        self.conns = []
        threading.Thread(target=self.accept, daemon=True).start()

    def close(self):
        self.closed = True
        for c in [self.srv] + self.conns:
            try:
                c.close()
            except OSError:
                pass

    def accept(self):
        while not self.closed:
            try:
                c, _ = self.srv.accept()
            except OSError:
                return
            self.conns.append(c)
            threading.Thread(target=self.serve, args=(c,), daemon=True).start()

    @staticmethod
    def recvn(c, n):
        out = b""
        while len(out) < n:
            part = c.recv(n - len(out))
            if not part:
                raise OSError("gone")
            out += part
        return out

    def read(self, c):
        h = self.recvn(c, 2)
        op, ln = h[0] & 15, h[1] & 127
        if ln == 126:
            ln = struct.unpack(">H", self.recvn(c, 2))[0]
        elif ln == 127:
            ln = struct.unpack(">Q", self.recvn(c, 8))[0]
        mask = self.recvn(c, 4) if h[1] & 128 else None
        data = self.recvn(c, ln)
        if mask:
            data = bytes(x ^ mask[i % 4] for i, x in enumerate(data))
        return op, data

    @staticmethod
    def send(c, payload, op=1):
        n = len(payload)
        head = bytes([128 | op]) + (bytes([n]) if n < 126 else (bytes([126]) + struct.pack(">H", n) if n < 65536 else bytes([127]) + struct.pack(">Q", n)))
        c.sendall(head + payload)

    def serve(self, c):
        try:
            req = b""
            while b"\r\n\r\n" not in req:
                req += c.recv(4096)
            key = re.search(rb"Sec-WebSocket-Key:\s*(\S+)", req, re.I).group(1)
            acc = base64.b64encode(hashlib.sha1(key + b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest())
            c.sendall(b"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + acc
                      + b"\r\nSec-WebSocket-Protocol: obswebsocket.json\r\n\r\n")
            salt, challenge = "c2FsdHNhbHQ=", "Y2hhbGxlbmdl"
            self.send(c, json.dumps({"op": 0, "d": {"rpcVersion": 1, "authentication": {"salt": salt, "challenge": challenge}}}).encode())
            secret = base64.b64encode(hashlib.sha256((self.password + salt).encode()).digest()).decode()
            want = base64.b64encode(hashlib.sha256((secret + challenge).encode()).digest()).decode()
            while not self.closed:
                op, data = self.read(c)
                if op == 8:
                    return
                m = json.loads(data.decode())
                if m["op"] == 1:
                    if m["d"].get("authentication") != want:
                        self.send(c, struct.pack(">H", 4009) + b"Authentication failed.", op=8)
                        return
                    self.send(c, json.dumps({"op": 2, "d": {"negotiatedRpcVersion": 1}}).encode())
                    continue
                d = m["d"]
                t, q, out = d["requestType"], d.get("requestData") or {}, None
                if t == "GetSceneItemId":
                    out = {"sceneItemId": {("Wuber - Live", "Wuber - Login cover"): 3, ("Wuber - Game feed", "Wow game capture"): 1}[(q["sceneName"], q["sourceName"])]}
                elif t == "GetSceneItemTransform":
                    out = {"sceneItemTransform": {"sourceWidth": float(self.GW), "sourceHeight": float(self.GH)}}
                elif t == "GetSourceScreenshot":
                    iw = int(q["imageWidth"])
                    ih = int(round(iw * self.GH / self.GW))
                    self.shots += 1
                    out = {"imageData": "data:image/png;base64," + base64.b64encode(make_png(iw, ih, self.marker, iw / self.GW)).decode()}
                elif t == "SetSceneItemEnabled":
                    self.sets.append((time.monotonic(), q["sceneItemEnabled"]))
                elif t == "CallVendorRequest":
                    self.beats.append((time.monotonic(), q["requestData"]["event_data"]["seen"]))
                self.send(c, json.dumps({"op": 7, "d": {"requestType": t, "requestId": d["requestId"],
                                                        "requestStatus": {"result": True, "code": 100}, "responseData": out}}).encode())
        except (OSError, ValueError, KeyError):
            pass
        finally:
            try:
                c.close()
            except OSError:
                pass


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
                for f in s.get("filters", []):
                    f["uuid"] = f["name"]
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

    def test_runs_with_obs_open_when_nothing_needs_writing(self):
        # the everyday case: the kit is set up, OBS is already open, START HERE is double-clicked to run the login cover
        self.setup_ok()
        scenes = {f: read(self.scene(f)) for f in os.listdir(os.path.join(self.obs, "basic", "scenes"))}
        ini, ws = read(os.path.join(self.obs, "user.ini")), read(self.ws_config())
        code, out = self.run_tool("-Do", "setup", "-NoWait", obs_process="powershell")     # a program that is certainly running
        self.assertEqual(code, 0, out)
        self.assertIn("Nothing to change", out)
        self.assertNotIn("Close OBS", out)
        self.assertEqual({f: read(self.scene(f)) for f in os.listdir(os.path.join(self.obs, "basic", "scenes"))}, scenes)   # nothing written
        self.assertEqual((read(os.path.join(self.obs, "user.ini")), read(self.ws_config())), (ini, ws))
        # something to write (the WebSocket server switched off): it still refuses while OBS is open
        cfg = load(self.ws_config())
        cfg["server_enabled"] = False
        with open(self.ws_config(), "w", encoding="utf-8") as fh:
            json.dump(cfg, fh)
        code, out = self.run_tool("-Do", "setup", "-NoWait", obs_process="powershell")
        self.assertEqual(code, 3, out)
        self.assertIn("Close OBS", out)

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

    # ---- the login cover
    def ws_config(self):
        return os.path.join(self.obs, "plugin_config", "obs-websocket", "config.json")

    def test_websocket_server_is_switched_on_once_and_a_streamers_own_is_kept(self):
        out = self.setup_ok()
        self.assertIn("Switched on OBS's WebSocket server", out)
        cfg = load(self.ws_config())
        self.assertEqual((cfg["server_enabled"], cfg["auth_required"], cfg["server_port"]), (True, True, 4455))
        self.assertRegex(cfg["server_password"], r"^[A-Za-z0-9]{32}$")
        first = read(self.ws_config())
        out = self.setup_ok()
        self.assertIn("WebSocket server is on", out)
        self.assertEqual(read(self.ws_config()), first)               # a second run changes nothing
        # a server the streamer switched on with their own port and password: left exactly as it is
        own = json.dumps({"server_enabled": True, "server_port": 4466, "auth_required": True, "server_password": "their own"}).encode()
        with open(self.ws_config(), "wb") as fh:
            fh.write(own)
        self.setup_ok()
        self.assertEqual(read(self.ws_config()), own)
        # switched off, with a port of their own: on, the port kept, a copy of the old file in the kit's backups
        with open(self.ws_config(), "w", encoding="utf-8") as fh:
            json.dump({"server_enabled": False, "server_port": 4477, "auth_required": False, "server_password": "", "alerts_enabled": True}, fh)
        self.setup_ok()
        cfg = load(self.ws_config())
        self.assertEqual((cfg["server_enabled"], cfg["auth_required"], cfg["server_port"], cfg["alerts_enabled"]), (True, True, 4477, False))
        self.assertTrue(cfg["server_password"])
        self.assertTrue([f for d, _, fs in os.walk(os.path.join(self.kit, "backups")) for f in fs if f == "config.json"])
        # switched off, with a password of their own (a Stream Deck, say): on, and the words say their password was kept
        with open(self.ws_config(), "w", encoding="utf-8") as fh:
            json.dump({"server_enabled": False, "server_port": 4478, "auth_required": True, "server_password": "my-deck-password"}, fh)
        out = self.setup_ok()
        cfg = load(self.ws_config())
        self.assertEqual((cfg["server_enabled"], cfg["server_port"], cfg["server_password"]), (True, 4478, "my-deck-password"))
        self.assertIn("Your own port and password were kept", out)
        self.assertNotIn("random password", out)

    def test_the_login_cover_is_on_in_the_saved_file_and_sits_above_the_game(self):
        self.setup_ok()
        col = load(self.scene("Wuber_stream.json"))
        by = {s["name"]: s for s in col["sources"]}
        live = [i["name"] for i in by["Wuber - Live"]["settings"]["items"]]
        self.assertEqual(live[0], "Wuber - Game feed")
        # the cover and its backup page sit above the masks and the panel too, so viewers see one clean card while it is up
        self.assertEqual(live[:5], ["Wuber - Game feed", "Wuber - Masks", "Wuber panel", "Login cover backup", "Wuber - Login cover"])
        self.assertEqual(live[-1], "Wuber bottom bar")
        cover = [i for i in by["Wuber - Live"]["settings"]["items"] if i["name"] == "Wuber - Login cover"][0]
        self.assertTrue(cover["visible"], "the cover is ON when OBS opens: with nothing running the game is hidden")
        self.assertEqual([i["name"] for i in by["Wuber - Game feed"]["settings"]["items"]], ["Wow game capture"])
        flt = by["Wuber - Game feed"]["filters"]
        self.assertEqual([(f["id"], f["settings"]["delay_ms"], f["enabled"]) for f in flt], [("gpu_delay", bc.DELAY_MS, True)])
        self.assertTrue(200 <= bc.DELAY_MS <= 500)                     # OBS's Render Delay goes up to 500 ms
        self.assertEqual(by["Game audio"]["sync"], bc.DELAY_MS * 1000000)   # the sound waits as long as the picture
        # the game capture is in the game feed only; the cover holds no game, no sound, no microphone
        holders = [s["name"] for s in col["sources"] if s["id"] == "scene" and "Wow game capture" in [i["name"] for i in s["settings"]["items"]]]
        self.assertEqual(holders, ["Wuber - Game feed"])
        self.assertEqual([i["name"] for i in by["Wuber - Login cover"]["settings"]["items"]], ["Night cover", "Back in a moment text", "Wuber panel"])
        self.assertEqual(by["Login cover backup"]["settings"]["local_file"], self.kit.replace("\\", "/") + "/overlay/cover.html")

    def test_a_collection_with_the_cover_under_the_masks_is_put_right(self):
        # an earlier kit put the masks and the panel above the login cover: they showed through "Back in a moment"
        self.setup_ok()
        path = self.scene("Wuber_stream.json")
        col = load(path)
        live = [s for s in col["sources"] if s["name"] == "Wuber - Live"][0]
        was = [i["name"] for i in live["settings"]["items"]]
        by = {i["name"]: i for i in live["settings"]["items"]}
        old = ["Wuber - Game feed", "Login cover backup", "Wuber - Login cover", "Wuber - Masks", "Wuber panel"]
        live["settings"]["items"] = [by[n] for n in old] + [i for i in live["settings"]["items"] if i["name"] not in old]
        [s for s in col["sources"] if s["name"] == "Mic/Aux"][0]["settings"]["device_id"] = MICS[0]["id"]
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(col, fh)
        out = self.setup_ok()
        self.assertIn("the login cover now also hides the masks and the panel", out)
        col = load(path)
        items = [s for s in col["sources"] if s["name"] == "Wuber - Live"][0]["settings"]["items"]
        names = [i["name"] for i in items]
        self.assertEqual(names[:5], ["Wuber - Game feed", "Wuber - Masks", "Wuber panel", "Login cover backup", "Wuber - Login cover"])
        self.assertEqual(sorted(names), sorted(was))                                  # nothing added, nothing lost
        self.assertTrue([i for i in items if i["name"] == "Wuber - Login cover"][0]["visible"], "the cover stays ON in the saved file")
        self.assertEqual([s for s in col["sources"] if s["name"] == "Mic/Aux"][0]["settings"]["device_id"], MICS[0]["id"])
        self.assertTrue([f for d, _, fs in os.walk(os.path.join(self.kit, "backups")) for f in fs if f == "Wuber_stream.json"])
        code, safe = self.run_tool("-Do", "safety", "-File", path, "-Kit", self.kit)
        self.assertEqual(code, 0, safe)
        before = read(path)
        out = self.setup_ok()                                                          # a second run changes nothing
        self.assertEqual(read(path), before)
        self.assertIn("Nothing was changed", out)

    def test_an_obs_too_old_for_the_login_cover_says_what_to_do(self):
        with open(os.path.join(self.obs, "global.ini"), "w", encoding="utf-8") as fh:
            fh.write("[General]\nLastVersion=%d\n" % ((29 << 24) | (1 << 16) | 3))
        out = self.setup_ok()
        self.assertIn("Found OBS 29.1.3", out)
        self.assertIn("needs OBS 30.2 or newer", out)
        self.assertIn("Check For Updates", out)
        base = self.serve()
        cov = [i for i in self.state(base)[0]["items"] if i["id"] == "cover"][0]
        self.assertEqual((cov["state"], cov["title"]), ("bad", "Login cover: your OBS is too old"))
        self.assertIn("Back in a moment", cov["detail"])
        with open(os.path.join(self.obs, "global.ini"), "w", encoding="utf-8") as fh:
            fh.write("[General]\nLastVersion=%d\n" % ((33 << 24) | 3))
        out = self.setup_ok()
        self.assertIn("Found OBS 33.0.3", out)
        self.assertNotIn("30.2", out)

    def test_the_cover_line_waits_quietly_until_obs_is_first_opened(self):
        self.setup_ok()
        s = socket.socket()
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
        s.close()                                                                      # nothing listens there: OBS is closed
        cfg = load(self.ws_config())
        cfg["server_port"] = port
        with open(self.ws_config(), "w", encoding="utf-8") as fh:
            json.dump(cfg, fh)
        base = self.serve()
        time.sleep(2.5)
        cov = [i for i in self.state(base)[0]["items"] if i["id"] == "cover"][0]
        self.assertEqual((cov["state"], cov["title"]), ("wait", "Login cover: waiting for OBS"))
        self.assertIn("Back in a moment", cov["detail"])
        # OBS open but not answering: red, with the reason (a program that runs stands in for OBS)
        me = os.path.splitext(os.path.basename(sys.executable))[0]
        base = self.serve(obs_process=me)
        self.assertTrue(self.wait_for(lambda: [i for i in self.state(base)[0]["items"] if i["id"] == "cover"][0]["state"] == "bad", 6))
        cov = [i for i in self.state(base)[0]["items"] if i["id"] == "cover"][0]
        self.assertEqual(cov["title"], "Login cover: not working")

    def test_a_collection_from_an_older_kit_gets_the_cover_and_keeps_the_microphone(self):
        self.setup_ok()
        path = self.scene("Wuber_stream.json")
        col = load(path)
        gone = ("Wuber - Login cover", "Login cover backup", "Wuber - Game feed")
        game = [s for s in col["sources"] if s["name"] == "Wow game capture"][0]
        for s in col["sources"]:
            if s["name"] == "Wuber - Live":
                s["settings"]["items"] = [i for i in s["settings"]["items"] if i["name"] not in gone[:2]]
                s["settings"]["items"][0].update({"name": "Wow game capture", "source_uuid": game["uuid"]})
            if s["name"] == "Mic/Aux":
                s["settings"]["device_id"] = MICS[0]["id"]
        col["sources"] = [s for s in col["sources"] if s["name"] not in gone]
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(col, fh)
        out = self.setup_ok()
        self.assertIn("Added the login cover", out)
        new = load(path)
        by = {s["name"]: s for s in new["sources"]}
        self.assertIn("Wuber - Login cover", by)
        self.assertEqual(by["Mic/Aux"]["settings"]["device_id"], MICS[0]["id"])
        self.assertEqual(cc.check_collection(new, self.kit.replace("\\", "/") + "/overlay"), [])
        self.assertTrue([f for d, _, fs in os.walk(os.path.join(self.kit, "backups")) for f in fs if f == "Wuber_stream.json"])
        self.assertEqual(sorted(os.listdir(os.path.join(self.obs, "basic", "scenes"))), ["Old_one.json", "Wuber_stream.json"])

    def wait_for(self, what, seconds=5.0):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if what():
                return True
            time.sleep(0.02)
        return False

    def test_the_watcher_covers_the_game_unless_it_sees_the_marker(self):
        self.setup_ok()
        cfg = load(self.ws_config())
        fake = FakeObs(cfg["server_password"])
        self.addCleanup(fake.close)
        cfg["server_port"] = fake.port
        with open(self.ws_config(), "w", encoding="utf-8") as fh:
            json.dump(cfg, fh)
        base = self.serve()
        # no marker: the cover is (kept) on, the heartbeat says "not seen", and the page says the cover works and the game is covered
        self.assertTrue(self.wait_for(lambda: fake.sets and fake.beats), "the watcher reached the made-up OBS")
        self.assertTrue(all(on for _, on in fake.sets), fake.sets)
        self.assertFalse(any(seen for _, seen in fake.beats))
        st, by = self.state(base)
        cov = [i for i in st["items"] if i["id"] == "cover"][0]
        self.assertEqual((cov["state"], cov["title"]), ("ok", "Login cover: working (the game is covered now)"))
        # the marker shows: the cover comes off and the heartbeat says "seen"
        t_on, n0 = time.monotonic(), len(fake.beats)
        fake.marker = True
        self.assertTrue(self.wait_for(lambda: fake.sets[-1][1] is False and fake.beats[-1][1] is True), fake.sets[-3:])
        # ... but only once the marker has been seen for longer than the delay: older frames (a login screen) must leave it first
        off = [t for t, on in fake.sets if on is False][0]
        self.assertGreaterEqual(off - t_on, bc.DELAY_MS / 1000.0, "the cover came off %.0f ms after the marker came back" % ((off - t_on) * 1000))
        self.assertFalse(any(seen for t, seen in fake.beats[n0:] if t - t_on < bc.DELAY_MS / 1000.0), "no early 'seen' to the backup page")
        st, by = self.state(base)
        self.assertEqual([i["title"] for i in st["items"] if i["id"] == "cover"], ["Login cover: working"])
        # the marker goes (a loading screen, the login screen): the cover is back well inside the delay of the game picture
        for _ in range(5):
            time.sleep(0.3)
            fake.marker = False
            t0, n = time.monotonic(), len(fake.sets)
            self.assertTrue(self.wait_for(lambda: len(fake.sets) > n and fake.sets[-1][1] is True, 2), "cover back on")
            gap = fake.sets[n][0] - t0
            self.assertLess(gap, bc.DELAY_MS / 1000.0 - 0.1, "the cover is up %.0f ms after the marker went" % (gap * 1000))
            fake.marker = True
            self.assertTrue(self.wait_for(lambda: fake.sets[-1][1] is False, 2), "cover off again")
        self.assertGreater(fake.shots, 10)
        # OBS goes away: the heartbeat stops (the backup page covers) and the page turns red
        fake.marker = True
        fake.close()
        self.assertTrue(self.wait_for(lambda: [i for i in self.state(base)[0]["items"] if i["id"] == "cover"][0]["state"] == "bad", 6))
        cov = [i for i in self.state(base)[0]["items"] if i["id"] == "cover"][0]
        self.assertEqual(cov["title"], "Login cover: not working")
        self.assertIn("Back in a moment", cov["detail"])

    def test_the_watcher_says_so_when_obs_refuses_its_password(self):
        self.setup_ok()
        cfg = load(self.ws_config())
        fake = FakeObs("another password")
        self.addCleanup(fake.close)
        cfg["server_port"] = fake.port
        with open(self.ws_config(), "w", encoding="utf-8") as fh:
            json.dump(cfg, fh)
        base = self.serve()
        self.assertTrue(self.wait_for(lambda: "did not accept" in [i for i in self.state(base)[0]["items"] if i["id"] == "cover"][0]["detail"], 8))
        self.assertEqual(fake.sets, [])

    def test_backup_cover_page_covers_unless_the_heartbeat_says_seen(self):
        with open(os.path.join(KIT, "overlay", "cover.html"), encoding="utf-8") as fh:
            page = fh.read()
        self.assertIn('addEventListener("wuber-cover"', page)
        self.assertRegex(page, r"var LATE = (\d+);")
        late = int(re.search(r"var LATE = (\d+);", page).group(1))
        self.assertLess(late, bc.DELAY_MS, "the backup covers before a delayed frame can reach the stream")
        self.assertIn('#cover { position:absolute; left:0; top:0; width:100%; height:100%; background:var(--night);', page)
        self.assertNotRegex(re.sub(r"<!--[\s\S]*?-->", "", page), r"https?://|fetch\(|XMLHttpRequest|WebSocket\(")   # reaches nothing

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
        # no OBS open yet and never reached: the login cover waits in grey (the stream stays covered); red once OBS is open and does not
        # answer, or was reached and lost (test_the_cover_line_waits_quietly_until_obs_is_first_opened, test_the_watcher_*)
        self.assertEqual(by["cover"], "wait")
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
        self.assertEqual((by["mic"], by["masks"], by["shape"], st["left"]), ("ok", "ok", "warn", 0))      # 2688x2160 is not the canvas's shape; the login cover waits in grey (no OBS here)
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
            if parts[-1] == "start-here.html":      # the music step alone may say "free", about other people's music and its licence
                t, n = re.subn(r'<section class="step" id="step-music">.*?</section>', "", t, flags=re.S)
                self.assertEqual(n, 1)
            self.assertIsNone(re.search(r"(?<!hands-)(?<!hands )\bfree\b|\bvip\b|\breward|\bprize", t, re.I), parts)
            self.assertIsNone(re.search(r"(?<![A-Za-z])[A-Z]:\\|\bPR ?#?\d+|\bjob \d+", t), parts)
            self.assertTrue(all(ord(c) < 128 for c in t), parts)       # Windows PowerShell 5.1 and cmd read plain ASCII safely

    def test_start_here_says_what_was_tested(self):
        page = self.text("setup", "start-here.html")
        box = re.search(r'<section class="tested" id="tested">(.*?)</section>', page, re.S)
        self.assertIsNotNone(box)
        self.assertLess(box.start(), page.index('id="step-mic"'))                 # near the top, not folded away
        self.assertNotIn("<details", box.group(1))
        for words in ("What this kit has been tested with", "OBS 30.2 or newer", "Mac and Linux", "test recording", "discord.gg/FH6d3977nS"):
            self.assertIn(words, box.group(1))
        self.assertIn("## What this kit has been tested with", self.text("README.md"))

    def test_pages_reach_only_the_helper(self):
        for name in ("start-here.js", "draw-masks.js"):
            js = re.sub(r"^\s*//.*$", "", self.text("setup", name), flags=re.M)
            self.assertIsNone(re.search(r"XMLHttpRequest|sendBeacon|WebSocket|EventSource|RTCPeerConnection|localStorage|sessionStorage|indexedDB|https?://", js), name)
            self.assertTrue(all(re.match(r'fetch\("\.\./api/((state|mic|masks|tracks)"|track/" \+ n|" \+ path)', c) for c in re.findall(r"fetch\([^,)]*", js)), name)
            self.assertLessEqual(set(re.findall(r'\bpost\("([^"]+)"', js)), {"open-music", "licence"}, name)
        links = set(re.findall(r'href="(https?://[^"]+)"', self.text("setup", "start-here.html")))
        self.assertEqual(links, {"https://www.curseforge.com/wow/addons/wuber", "https://wuber.io/", "https://discord.gg/FH6d3977nS", "https://streambeats.com"})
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
