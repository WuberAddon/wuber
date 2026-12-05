"""Tests for tools/upload-hosts.py (no network: the one HTTP function is replaced).  python tools/test_upload_hosts.py"""
import importlib.util
import io
import json
import os
import shutil
import tempfile
import unittest
import zipfile
from contextlib import redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("upload_hosts", os.path.join(HERE, "upload-hosts.py"))
UH = importlib.util.module_from_spec(spec)
spec.loader.exec_module(UH)

TOC = "## Interface: 16001\n## Title: Wuber\n## Version: 2.5.3\n## X-Curse-Project-ID: 1813140\n\nCore\\Base.lua\n"
CF_VERSIONS = [{"id": 15000, "gameVersionTypeID": 88568, "name": "1.60.1"},
               {"id": 14000, "gameVersionTypeID": 517, "name": "12.1.7"}]
WAGO_GAME = {"patches": {"retail": ["12.1.7"], "forever": ["1.60.1"], "classic": ["1.15.9"]}}
WOWI_COMPAT = [{"id": "12.1.7", "name": "Midnight Patch", "game": "Retail", "interface": "120107"},
               {"id": "1.60.1", "name": "WoW Forever", "game": "Forever", "interface": "16001"}]


class FakeSites:
    def __init__(self, cf=CF_VERSIONS, wago=WAGO_GAME, wowi=WOWI_COMPAT, post_status=None):
        self.calls = []
        self.data = {"cf": cf, "wago": wago, "wowi": wowi}
        self.post_status = post_status or {}

    def __call__(self, method, url, headers=None, body=None, timeout=120):
        self.calls.append((method, url, dict(headers or {}), body))
        if method == "GET":
            key = "cf" if "curseforge" in url else "wago" if "wago" in url else "wowi"
            return 200, json.dumps(self.data[key]).encode()
        for site, code in self.post_status.items():
            if site in url:
                return code, b'{"error":"refused"}'
        return (202 if "wowinterface" in url else 200), b"{}"

    def posts(self):
        return [c for c in self.calls if c[0] == "POST"]


class UploadHosts(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.zip = os.path.join(self.d, "Wuber-2.5.3.zip")
        self.make_zip()
        self.changelog = os.path.join(self.d, "notes.md")
        with open(self.changelog, "w", encoding="utf-8") as f:
            f.write("# Wuber 2.5.3\n\n- A fix.\n")
        self.real_request = UH.request
        self.sites = FakeSites()
        UH.request = self.sites

    def tearDown(self):
        UH.request = self.real_request
        shutil.rmtree(self.d, ignore_errors=True)

    def make_zip(self, toc=TOC, extra=(), licence=True):
        with zipfile.ZipFile(self.zip, "w") as z:
            z.writestr("Wuber/Wuber.toc", toc)
            z.writestr("Wuber/Core/Base.lua", "-- code\n")
            if licence:
                z.writestr("Wuber/LICENSE", "GPL\n")
            for name in extra:
                z.writestr(name, "x")

    def run_main(self, *args, env=None):
        out = io.StringIO()
        with redirect_stdout(out):
            code = UH.main(["--zip", self.zip, "--version", "2.5.3", "--changelog", self.changelog] + list(args), env or {})
        return code, out.getvalue()

    # the zip checks: nothing is sent when one fails
    def test_zip_with_lab_or_tests_is_refused(self):
        for bad in ("lab/WuberLab/WuberLab.toc", "Wuber/tests/x_test.lua", "Wuber/tools/x.py", "site/index.html"):
            self.make_zip(extra=[bad])
            code, out = self.run_main(env={"CF_API_KEY": "t"})
            self.assertEqual(code, 1, bad)
            self.assertIn("REFUSED", out)
            self.assertEqual(self.sites.calls, [], bad)

    def test_wrong_version_is_refused(self):
        self.make_zip(toc=TOC.replace("2.5.3", "2.5.2"))
        code, out = self.run_main(env={"CF_API_KEY": "t"})
        self.assertEqual(code, 1)
        self.assertIn("not 2.5.3", out)
        self.assertEqual(self.sites.calls, [])

    def test_missing_licence_is_refused(self):
        self.make_zip(licence=False)
        code, out = self.run_main(env={"CF_API_KEY": "t"})
        self.assertEqual(code, 1)
        self.assertIn("LICENSE", out)

    # switched off until set up
    def test_no_secrets_skips_every_site_and_passes(self):
        code, out = self.run_main(env={})
        self.assertEqual(code, 0)
        self.assertEqual(self.sites.posts(), [])
        self.assertIn("CurseForge: skipped (the secret CF_API_KEY is not set)", out)
        self.assertIn("Wago Addons: skipped (no ## X-Wago-ID", out)
        self.assertIn("WoWInterface: skipped (no ## X-WoWI-ID", out)

    def test_token_without_project_id_skips(self):
        code, out = self.run_main(env={"WAGO_API_TOKEN": "w"})
        self.assertEqual(code, 0)
        self.assertEqual(self.sites.posts(), [])
        self.assertIn("Wago Addons: skipped (no ## X-Wago-ID", out)

    # the uploads
    def test_curseforge_upload_sends_forever_version_and_changelog(self):
        code, out = self.run_main("--hosts", "curseforge", env={"CF_API_KEY": "secret-cf"})
        self.assertEqual(code, 0, out)
        (method, url, headers, body), = self.sites.posts()
        self.assertEqual(url, "https://wow.curseforge.com/api/projects/1813140/upload-file")
        self.assertEqual(headers["X-Api-Token"], "secret-cf")
        self.assertIn(b'"gameVersions": [15000]', body)
        self.assertIn(b'"releaseType": "release"', body)
        self.assertIn(b'"changelogType": "markdown"', body)
        self.assertIn(b"A fix.", body)
        self.assertIn(b'filename="Wuber-2.5.3.zip"', body)
        with open(self.zip, "rb") as f:
            self.assertIn(f.read(), body)  # the zip itself, byte for byte
        self.assertNotIn("secret-cf", out)

    def test_wago_and_wowi_use_ids_from_env_and_forever_patch(self):
        env = {"WAGO_API_TOKEN": "w", "WOWI_API_TOKEN": "i", "WAGO_PROJECT_ID": "abc123XY", "WOWI_ADDON_ID": "26999"}
        code, out = self.run_main("--hosts", "wago,wowi", env=env)
        self.assertEqual(code, 0, out)
        wago, wowi = self.sites.posts()
        self.assertEqual(wago[1], "https://addons.wago.io/api/projects/abc123XY/version")
        self.assertEqual(wago[2]["Authorization"], "Bearer w")
        self.assertIn(b'"supported_forever_patches": ["1.60.1"]', wago[3])
        self.assertIn(b'"stability": "stable"', wago[3])
        self.assertEqual(wowi[1], "https://api.wowinterface.com/addons/update")
        self.assertEqual(wowi[2]["x-api-token"], "i")
        self.assertIn(b'name="compatible"\r\n\r\n1.60.1\r\n', wowi[3])
        self.assertIn(b'name="id"\r\n\r\n26999\r\n', wowi[3])

    def test_toc_id_wins_over_env(self):
        self.make_zip(toc=TOC + "## X-Wago-ID: fromTOC1\n")
        self.run_main("--hosts", "wago", env={"WAGO_API_TOKEN": "w", "WAGO_PROJECT_ID": "fromEnv1"})
        self.assertIn("/projects/fromTOC1/version", self.sites.posts()[0][1])

    def test_beta_goes_to_beta_channels_and_skips_wowi(self):
        env = {"CF_API_KEY": "c", "WAGO_API_TOKEN": "w", "WOWI_API_TOKEN": "i", "WAGO_PROJECT_ID": "abc", "WOWI_ADDON_ID": "1"}
        code, out = self.run_main("--beta", env=env)
        self.assertEqual(code, 0, out)
        cf, wago = self.sites.posts()
        self.assertIn(b'"releaseType": "beta"', cf[3])
        self.assertIn(b'"stability": "beta"', wago[3])
        self.assertIn("WoWInterface: skipped (a pre-release", out)

    def test_dry_run_sends_nothing(self):
        env = {"CF_API_KEY": "c", "WAGO_PROJECT_ID": "abc", "WOWI_ADDON_ID": "1"}
        code, out = self.run_main("--dry-run", env=env)
        self.assertEqual(code, 0, out)
        self.assertEqual(self.sites.posts(), [])
        self.assertEqual(out.count("DRY RUN"), 3)  # Wago and WoWInterface look-ups need no token

    def test_a_refused_upload_fails_but_the_others_still_go(self):
        self.sites.post_status = {"curseforge": 403}
        env = {"CF_API_KEY": "c", "WAGO_API_TOKEN": "w", "WAGO_PROJECT_ID": "abc"}
        code, out = self.run_main(env=env)
        self.assertEqual(code, 1)
        self.assertIn("CurseForge: FAILED, HTTP 403", out)
        self.assertIn("Wago Addons: uploaded", out)

    def test_unknown_version_falls_back_to_newest_of_same_game(self):
        self.sites.data["cf"] = [{"id": 1, "gameVersionTypeID": 88568, "name": "1.60.0"},
                                 {"id": 2, "gameVersionTypeID": 517, "name": "12.1.7"}]
        code, out = self.run_main("--hosts", "curseforge", env={"CF_API_KEY": "c"})
        self.assertEqual(code, 0, out)
        self.assertIn("WARNING", out)
        self.assertIn(b'"gameVersions": [1]', self.sites.posts()[0][3])

    def test_odd_project_id_is_refused(self):
        code, out = self.run_main("--hosts", "wago", env={"WAGO_API_TOKEN": "w", "WAGO_PROJECT_ID": "a/../b"})
        self.assertEqual(code, 1)
        self.assertEqual(self.sites.posts(), [])

    def test_bad_host_name_is_usage_error(self):
        code, _ = self.run_main("--hosts", "curseforge,tukui", env={})
        self.assertEqual(code, 2)

    def test_release_json_for_wowup(self):
        out_json = os.path.join(self.d, "release.json")
        with redirect_stdout(io.StringIO()):
            code = UH.main(["--zip", self.zip, "--version", "2.5.3", "--release-json", out_json], {})
        self.assertEqual(code, 0)
        with open(out_json, encoding="utf-8") as f:
            data = json.load(f)
        self.assertEqual(data["releases"][0]["filename"], "Wuber-2.5.3.zip")
        self.assertEqual(data["releases"][0]["metadata"], [{"flavor": "forever", "interface": 16001}])
        self.assertEqual(self.sites.calls, [])

    def test_release_notes_header_is_not_sent(self):
        with open(self.changelog, "w", encoding="utf-8") as f:
            f.write("# Release notes 2.5.3 (CurseForge changelog box)\n\nPaste everything below the line into the box.\n\n---\n\n# Wuber 2.5.3\n\n- A fix.\n")
        code, out = self.run_main("--hosts", "curseforge", env={"CF_API_KEY": "c"})
        self.assertEqual(code, 0, out)
        body = self.sites.posts()[0][3]
        self.assertIn(b'"changelog": "# Wuber 2.5.3\\n\\n- A fix."', body)
        self.assertNotIn(b"Paste everything", body)

    def test_game_version_and_flavour(self):
        self.assertEqual(UH.game_version(16001), "1.60.1")
        self.assertEqual(UH.game_version(120107), "12.1.7")
        self.assertEqual(UH.flavour(16001), "forever")
        self.assertEqual(UH.flavour(11507), "classic")
        self.assertEqual(UH.flavour(120107), "retail")


if __name__ == "__main__":
    unittest.main()
