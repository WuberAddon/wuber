#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Two-digit (and pre-release) version handling across Wuber's release, upload, Discord and site tools.

    python -m pytest tools/test_version_two_digit.py
    python tools/test_version_two_digit.py
"""
import importlib.util
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def _load(name, filename):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, filename))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


MRZ = _load("mrz_v2d", "make_release_zip.py")
UH = _load("uh_v2d", "upload-hosts.py")
DIU = _load("diu_v2d", "discord-info-update.py")
DRM = _load("drm_v2d", "discord-release-message.py")
DRE = _load("dre_v2d", "discord-release-edit.py")
BS = _load("bs_v2d", "build-site.py")
RW = _load("rw_v2d", "release-warm.py")
RH = _load("rh_v2d", "release-holds.py")
RB = _load("rb_v2d", "release-body.py")
RTC = _load("rtc_v2d", "release-text-check.py")
PG = _load("pg_v2d", "pr-gate-check.py")

PAIRS = [
    ("2.9.10", "2.9.9"),
    ("2.10.0", "2.9.12"),
    ("3.0.0", "2.99.99"),
    ("2.9.10", "2.9.10-rc1"),
    ("2.9.10-rc1", "2.9.9"),
    ("2.9.10-rc10", "2.9.10-rc2"),
    ("2.9.10", "2.9.10-rc10"),
]
ORDERED = ["2.9.9", "2.9.10-rc1", "2.9.10-rc2", "2.9.10-rc10", "2.9.10", "2.9.12", "2.10.0", "2.99.99", "3.0.0"]


class TextCompareFails(unittest.TestCase):
    def test_plain_string_compare_is_broken(self):
        self.assertFalse("2.9.10" > "2.9.9", "text compare wrongly puts 2.9.9 above 2.9.10")
        self.assertFalse("2.10.0" > "2.9.12", "text compare wrongly puts 2.9.12 above 2.10.0")
        self.assertGreater("2.9.10-rc1", "2.9.10")
        self.assertFalse("2.9.10-rc10" > "2.9.10-rc2")
        self.assertEqual(sorted(["2.9.10", "2.9.9"])[-1], "2.9.9")
        self.assertEqual(sorted(["2.10.0", "2.9.12"])[-1], "2.9.12")
        self.assertNotEqual(sorted(ORDERED), ORDERED)


class MakeReleaseZipVersions(unittest.TestCase):
    def test_find_changelog_picks_newest_by_version(self):
        for newer, older in (("2.9.10", "2.9.9"), ("2.10.0", "2.9.12"), ("3.0.0", "2.99.99"), ("2.9.10", "2.9.10-rc1")):
            with self.subTest(newer=newer, older=older), tempfile.TemporaryDirectory() as d:
                rel = os.path.join(d, "release")
                os.makedirs(rel)
                for v in (older, newer):
                    with open(os.path.join(rel, "CHANGELOG-%s.md" % v), "w", encoding="utf-8") as f:
                        f.write("# Wuber %s\n" % v)
                picked = MRZ.find_changelog([d], None)
                self.assertEqual(os.path.basename(picked), "CHANGELOG-%s.md" % newer)

    def test_find_changelog_full_chain(self):
        with tempfile.TemporaryDirectory() as d:
            rel = os.path.join(d, "release")
            os.makedirs(rel)
            for v in ORDERED:
                with open(os.path.join(rel, "CHANGELOG-%s.md" % v), "w", encoding="utf-8") as f:
                    f.write("# Wuber %s\n" % v)
            picked = MRZ.find_changelog([d], None)
            self.assertEqual(os.path.basename(picked), "CHANGELOG-3.0.0.md")
            exact = MRZ.find_changelog([d], "2.9.10")
            self.assertEqual(os.path.basename(exact), "CHANGELOG-2.9.10.md")

    def test_find_changelog_prefers_semver_over_named_file(self):
        with tempfile.TemporaryDirectory() as d:
            rel = os.path.join(d, "release")
            os.makedirs(rel)
            for name in ("CHANGELOG-2.9.10.md", "CHANGELOG-notes.md"):
                with open(os.path.join(rel, name), "w", encoding="utf-8") as f:
                    f.write("notes\n")
            self.assertEqual(os.path.basename(MRZ.find_changelog([d], None)), "CHANGELOG-2.9.10.md")

    def test_stamp_text_two_digit_versions(self):
        toc = "## Interface: 16001\n## Version: 2.9.9-dev\nCore\\Base.lua\n"
        base = 'W.VERSION = "2.9.9-dev"\n'
        for v in ("2.9.10", "2.10.0", "3.0.0"):
            self.assertIn("## Version: %s\n" % v, MRZ.stamp_text("Wuber/Wuber.toc", toc, v))
            self.assertIn('W.VERSION = "%s"\n' % v, MRZ.stamp_text("Wuber/Core/Base.lua", base, v))


class UploadHostsVersions(unittest.TestCase):
    def test_vkey_ordering(self):
        for newer, older in PAIRS:
            with self.subTest(newer=newer, older=older):
                self.assertGreater(UH.vkey(newer), UH.vkey(older))
        self.assertEqual(sorted(reversed(ORDERED), key=UH.vkey), ORDERED)

    def test_pick_uses_vkey(self):
        with mock.patch.object(UH, "say"):
            self.assertEqual(UH.pick("9.9.9", ["2.9.9", "2.9.10-rc1", "2.9.10"], "Test"), "2.9.10")
            self.assertEqual(UH.pick("9.9.9", ["2.9.12", "2.10.0"], "Test"), "2.10.0")
            self.assertEqual(UH.pick("9.9.9", ["2.99.99", "3.0.0"], "Test"), "3.0.0")
            self.assertEqual(UH.pick("9.9.9", ["2.9.9", "2.9.10-rc1"], "Test"), "2.9.10-rc1")

    def test_check_zip_and_release_json_two_digit(self):
        for v in ("2.9.10", "2.10.0", "3.0.0"):
            with self.subTest(v=v), tempfile.TemporaryDirectory() as d:
                zp = os.path.join(d, "Wuber-%s.zip" % v)
                with zipfile.ZipFile(zp, "w") as z:
                    z.writestr("Wuber/Wuber.toc", "## Interface: 16001\n## Version: %s\nCore\\Base.lua\n" % v)
                    z.writestr("Wuber/Core/Base.lua", 'W.VERSION = "%s"\n' % v)
                    z.writestr("Wuber/LICENSE", "GPL\n")
                toc = UH.check_zip(zp, v)
                rj = UH.release_json(toc, os.path.basename(zp))
                self.assertEqual(rj["releases"][0]["version"], v)
                self.assertEqual(rj["releases"][0]["filename"], "Wuber-%s.zip" % v)


class DiscordInfoUpdateVersions(unittest.TestCase):
    def test_vtuple_ordering(self):
        for newer, older in PAIRS:
            with self.subTest(newer=newer, older=older):
                self.assertGreater(DIU.vtuple(newer), DIU.vtuple(older))
        self.assertEqual(sorted(reversed(ORDERED), key=DIU.vtuple), ORDERED)

    def test_set_version_upgrades_and_never_downgrades(self):
        for newer, older in PAIRS:
            with self.subTest(newer=newer, older=older):
                cur = "The current version is **Wuber %s**." % older
                self.assertEqual(DIU.set_version(cur, newer), "The current version is **Wuber %s**." % newer)
                top = "The current version is **Wuber %s**." % newer
                self.assertEqual(DIU.set_version(top, older), top)

    def test_set_version_preserves_trailing_period_after_prerelease(self):
        self.assertEqual(
            DIU.set_version("The current version is Wuber 2.9.10-rc1.", "2.9.10"),
            "The current version is Wuber 2.9.10.",
        )

    def test_version_of_accepts_two_digit_tags(self):
        for v in ("2.9.10", "2.10.0", "2.99.99", "3.0.0"):
            self.assertEqual(DIU.version_of({"tagName": "v" + v}), v)

    def test_replace_out_now_upgrades_and_never_downgrades(self):
        for newer, older in PAIRS:
            with self.subTest(newer=newer, older=older):
                text = "# Roadmap\n## Out now: %s\n- old\n\n## Planned\n- next" % older
                got = DIU.replace_out_now(text, newer, "Summary.", ["Item"])
                self.assertIn("## Out now: %s\n" % newer, got)
                self.assertNotIn("## Out now: %s\n" % older, got)
                text_new = "# Roadmap\n## Out now: %s\n- current\n\n## Planned\n- next" % newer
                self.assertEqual(DIU.replace_out_now(text_new, older, "Old.", ["Old"]), text_new)


class DiscordReleaseToolsVersions(unittest.TestCase):
    def test_release_message_and_internal_check(self):
        for v in ("2.9.10", "2.10.0", "3.0.0"):
            msg = DRM.build("Wuber " + v, "https://example.invalid/" + v, "# Wuber %s\n\nSummary.\n\n### New\n* **Feature:** Works." % v)
            self.assertIn("**Wuber %s is out**" % v, msg)
            self.assertTrue(DRM.is_internal("fixed after v" + v))
        self.assertTrue(DRM.is_internal("tested on v2.9.10-rc1"))

    def test_release_edit_find_post_distinguishes_versions(self):
        msgs = [
            {"id": "1", "webhook_id": "99", "content": "**Wuber 2.9.9 is out**"},
            {"id": "2", "webhook_id": "99", "content": "**Wuber 2.9.10-rc1 is out**"},
            {"id": "3", "webhook_id": "99", "content": "**Wuber 2.9.10 is out**"},
        ]
        self.assertEqual(DRE.find_post(msgs, "99", "Wuber 2.9.9")["id"], "1")
        self.assertEqual(DRE.find_post(msgs, "99", "Wuber 2.9.10-rc1")["id"], "2")
        self.assertEqual(DRE.find_post(msgs, "99", "Wuber 2.9.10")["id"], "3")


class BuildSiteVersions(unittest.TestCase):
    def test_vkey_ordering(self):
        for newer, older in PAIRS:
            with self.subTest(newer=newer, older=older):
                self.assertGreater(BS.vkey(newer), BS.vkey(older))
        self.assertEqual(sorted(reversed(ORDERED), key=BS.vkey), ORDERED)
        self.assertEqual(BS.vkey("V2.9.10"), BS.vkey("v2.9.10"))
        self.assertEqual(BS.vkey("2.9.10+build.1"), BS.vkey("2.9.10"))

    def test_release_notes_sorts_two_digit_tags_newest_first(self):
        tags = ["v2.9.9", "v2.9.10", "v2.9.12", "v2.10.0", "v2.99.99", "v3.0.0", "v2.9.10-rc1"]
        expected = ["3.0.0", "2.99.99", "2.10.0", "2.9.12", "2.9.10", "2.9.9"]
        with mock.patch.object(BS, "git", lambda *a: "\n".join(tags) + "\n"), \
                mock.patch.object(BS, "github_releases", dict):
            versions = [v for v, _, _ in BS.release_notes()]
        self.assertEqual(versions, expected)


class ReleaseWarmVersions(unittest.TestCase):
    def test_next_version_rolls_over_two_digits(self):
        self.assertEqual(RW.next_version("2.9.9"), ("2.9.10", "2.9.9"))
        self.assertEqual(RW.next_version("2.9.12"), ("2.9.13", "2.9.12"))
        self.assertEqual(RW.next_version("2.9.10-dev"), ("2.9.10", None))
        self.assertEqual(RW.next_version("2.10.0-dev"), ("2.10.0", None))
        self.assertEqual(RW.next_version("2.99.99"), ("2.99.100", "2.99.99"))


class ReleaseHoldsVersions(unittest.TestCase):
    def test_names_version_no_prefix_or_short_collision(self):
        self.assertTrue(RH.names_version("review-2.9.10.md", "Verdict: hold", "2.9.10"))
        self.assertTrue(RH.names_version("review-2910.md", "Verdict: hold", "2.9.10"))
        self.assertFalse(RH.names_version("review-2.9.10.md", "Verdict: hold", "2.9.1"))
        self.assertFalse(RH.names_version("review-2.9.100.md", "Verdict: hold", "2.9.10"))
        self.assertFalse(RH.names_version("review-2.9.10.md", "Verdict: hold", "2.9.9"))
        # Dotless short-form collision guard: 2.1.10 vs 2.11.0 (both "2110")
        self.assertFalse(RH.names_version("review-2110.md", "Hold for 2.11.0\nVerdict: hold", "2.1.10"))
        self.assertTrue(RH.names_version("review-2110.md", "Hold for 2.11.0\nVerdict: hold", "2.11.0"))


class ReleaseBodyAndBranchVersions(unittest.TestCase):
    def test_release_body_accepts_two_digit_version(self):
        for v in ("2.9.10", "2.10.0", "3.0.0"):
            err = io.StringIO()
            with mock.patch("sys.stderr", err):
                code = RB.main([v])
            # Exit 1 ("no file") proves the version regex accepted v rather than exit 2 ("bad usage").
            self.assertEqual(code, 1, err.getvalue())
            self.assertIn("no file", err.getvalue())
        with tempfile.TemporaryDirectory() as d:
            docs = os.path.join(d, "docs")
            os.makedirs(docs)
            with open(os.path.join(docs, "release-notes-2.9.10.md"), "w", encoding="utf-8") as f:
                f.write("Paste\n---\n# Wuber 2.9.10\n\nOk.\n")
            with mock.patch.object(RB, "ROOT", d):
                buf = io.StringIO()
                buf.reconfigure = lambda **kw: None
                with mock.patch.object(sys, "stdout", buf):
                    self.assertEqual(RB.main(["2.9.10"]), 0)
                self.assertIn("# Wuber 2.9.10", buf.getvalue())

    def test_release_branch_regex_accepts_two_digit_versions(self):
        for v in ("2.9.10", "2.10.0", "2.99.99", "3.0.0"):
            self.assertIsNotNone(RTC.BRANCH_OK.match("release/" + v))
            self.assertIsNotNone(PG.RELEASE_BRANCH.match("release/" + v))

    def test_workflows_accept_two_digit_tags(self):
        with open(os.path.join(ROOT, ".github", "workflows", "addon-hosts.yml"), encoding="utf-8") as f:
            yml = f.read()
        pats = re.findall(r'\[\[ "\$TAG" =~ (.+?) \]\]', yml)
        self.assertEqual(len(pats), 2)
        for p in pats:
            for v in ("v2.9.10", "v2.10.0", "v2.99.99", "v3.0.0"):
                self.assertRegex(v, p)


class ReleaseShPlanVersions(unittest.TestCase):
    def test_release_sh_plan_accepts_two_digit_versions(self):
        bash = shutil.which("bash")
        if os.name == "nt":
            pf = os.environ.get("ProgramFiles")
            if pf:
                git_bash = os.path.join(pf, "Git", "bin", "bash.exe")
                if os.path.isfile(git_bash):
                    bash = git_bash
        if not bash:
            self.skipTest("bash not available")
        for v in ("2.9.10", "2.10.0", "3.0.0"):
            r = subprocess.run([bash, os.path.join(HERE, "release.sh"), v, "--plan"],
                               capture_output=True, text=True, cwd=ROOT)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertIn("plan prepare %s on release/%s" % (v, v), r.stdout)


class ZipSmokeVersions(unittest.TestCase):
    def test_zip_smoke_lua_accepts_two_digit_and_prerelease_versions(self):
        lua = os.environ.get("WUBER_LUA") or shutil.which("lua5.1")
        if not lua or not (os.path.isfile(lua) or shutil.which(lua)):
            self.skipTest("lua5.1 not available")
        for v in ("2.9.10", "2.10.0", "3.0.0", "2.9.10-rc1"):
            with self.subTest(v=v), tempfile.TemporaryDirectory() as d:
                w = os.path.join(d, "Wuber")
                os.makedirs(os.path.join(w, "Core"))
                with open(os.path.join(w, "Wuber.toc"), "w", encoding="utf-8") as f:
                    f.write("## Interface: 16001\n## Version: %s\nCore\\Base.lua\n" % v)
                with open(os.path.join(w, "Core", "Base.lua"), "w", encoding="utf-8") as f:
                    f.write('W.VERSION = "%s"\n' % v)
                with open(os.path.join(w, "Bindings.xml"), "w", encoding="utf-8") as f:
                    f.write("<Bindings/>\n")
                r = subprocess.run([lua, os.path.join(HERE, "zip-smoke.lua"), d, v],
                                   capture_output=True, text=True, cwd=ROOT)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertIn("0 problems", r.stdout)


if __name__ == "__main__":
    unittest.main()
