"""Tests for tools/discord-release-message.py and tools/release-body.py, fed the real 2.5.2 and 2.5.3 release notes.
    python tools/test_discord_release_message.py
"""
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


D = load("discord_release_message", "discord-release-message.py")
B = load("release_body", "release-body.py")
VERSIONS = ("2.5.2", "2.5.3")
HEADING_THEN_CUT = re.compile(r"^(\*\*[^*\n]+\*\*|#+ .*)\s*\n+\s*(\u2026|\.\.\.)", re.M)


def notes(ver):
    with open(os.path.join(ROOT, "docs", "release-notes-%s.md" % ver), encoding="utf-8") as f:
        return f.read()


def url(ver):
    return "https://github.com/WuberAddon/wuber/releases/tag/v" + ver


class Post(unittest.TestCase):
    def check_post(self, text, ver):
        self.assertNotIn("CurseForge", text)
        self.assertNotIn("Paste", text)
        self.assertIsNone(HEADING_THEN_CUT.search(text), "a heading followed by a cut mark")
        self.assertNotIn("\u2026", text)
        self.assertLess(len(text), 2000)
        self.assertTrue(text.endswith("<%s>" % url(ver)), text[-120:])
        self.assertTrue(text.startswith("**Wuber %s is out**" % ver))

    def test_the_whole_notes_file_as_the_release_body(self):
        # 2.5.3 went out with the whole file (paste instructions included) as the GitHub release body
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                self.check_post(D.build("Wuber " + ver, url(ver), notes(ver)), ver)

    def test_only_the_player_part_as_the_release_body(self):
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                self.check_post(D.build("Wuber " + ver, url(ver), B.player_part(notes(ver))), ver)

    def test_windows_line_endings(self):
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                self.check_post(D.build("Wuber " + ver, url(ver), notes(ver).replace("\n", "\r\n")), ver)

    def test_short_shape_like_the_hand_made_2_5_3_post(self):
        text = D.build("Wuber 2.5.3", url("2.5.3"), notes("2.5.3"))
        self.assertIn("\n\n\u26a0\ufe0f **Exit the game completely and start it again once.**", text)
        self.assertIn("**New**\n\u2022 **\"I need clickers\" and \"I can click\"**\n", text)
        self.assertIn("**Fixed**\n\u2022 **Block a rider who left before the summon**\n", text)
        self.assertIn("**Changed**\n\u2022 **Clickers tab icon**\n", text)
        self.assertNotIn("(everyone)", text)
        self.assertNotIn("Translations", text)
        self.assertNotIn("Share drivers with my guild", text, "Important is one line: its first point only")
        self.assertLess(len(text), 1000)

    def test_too_long_cuts_at_a_section_boundary(self):
        long_ = "# Wuber 9.9.9\n\nA big one.\n\n"
        for s in range(12):
            long_ += "### Section %d\n\n" % s + "".join("* **Point %d of section %d with a long lead-in to fill the post up:** text.\n" % (b, s) for b in range(6)) + "\n"
        text = D.build("Wuber 9.9.9", url("9.9.9"), long_)
        self.assertLessEqual(len(text), D.LIMIT)
        self.assertTrue(text.endswith("<%s>" % url("9.9.9")))
        self.assertIsNone(HEADING_THEN_CUT.search(text))
        blocks = text.split("\n\n")
        for block in blocks[1:-1]:
            lines = block.split("\n")
            self.assertGreater(len(lines), 1, "a heading with no bullet: " + block)
            self.assertEqual(len(lines), 7, "a section was cut in the middle: " + block)
        self.assertNotIn("Section 11", text)

    def test_notes_without_instructions_keep_their_first_section(self):
        body = "Intro line.\n\n---\n\n### Fixed\n\n* **A fix (riders):** detail.\n"
        text = D.build("Wuber 1.0.0", url("1.0.0"), body)
        self.assertIn("**Fixed**\n\u2022 **A fix**", text)
        self.assertIn("Intro line.", text)

    def test_cli_writes_the_webhook_payload(self):
        d = tempfile.mkdtemp()
        rel, msg = os.path.join(d, "release.json"), os.path.join(d, "message.json")
        with open(rel, "w", encoding="utf-8") as f:
            json.dump({"name": "Wuber 2.5.3", "tagName": "v2.5.3", "body": notes("2.5.3"), "url": url("2.5.3")}, f)
        r = subprocess.run([sys.executable, os.path.join(HERE, "discord-release-message.py"), rel, msg], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        with open(msg, encoding="utf-8") as f:
            payload = json.load(f)
        self.assertEqual(payload["allowed_mentions"], {"parse": []})
        self.check_post(payload["content"], "2.5.3")


class Body(unittest.TestCase):
    def test_player_part_drops_the_paste_instructions(self):
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                body = B.player_part(notes(ver))
                self.assertTrue(body.startswith("# Wuber %s\n" % ver), body[:80])
                self.assertNotIn("CurseForge changelog box", body)
                self.assertNotIn("Paste everything", body)
                self.assertIn("### Important", body)

    def test_no_rule_line_keeps_everything(self):
        self.assertEqual(B.player_part("Just notes.\n"), "Just notes.\n")

    def test_cli_by_version_and_to_a_file(self):
        r = subprocess.run([sys.executable, os.path.join(HERE, "release-body.py"), "2.5.3"], capture_output=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        out = r.stdout.decode("utf-8").replace("\r\n", "\n")
        self.assertEqual(out, B.player_part(notes("2.5.3")))
        f = os.path.join(tempfile.mkdtemp(), "body.md")
        r = subprocess.run([sys.executable, os.path.join(HERE, "release-body.py"), "--file",
                            os.path.join(ROOT, "docs", "release-notes-2.5.2.md"), "--out", f], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        with open(f, encoding="utf-8") as fh:
            self.assertNotIn("Paste everything", fh.read())

    def test_cli_errors(self):
        py = [sys.executable, os.path.join(HERE, "release-body.py")]
        self.assertEqual(subprocess.run(py, capture_output=True).returncode, 2)
        self.assertEqual(subprocess.run(py + ["0.0.1"], capture_output=True).returncode, 1)


if __name__ == "__main__":
    unittest.main()
