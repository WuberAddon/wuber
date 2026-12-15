"""Tests for tools/release-warm.py.  python tools/test_release_warm.py"""
import importlib.util
import io
import os
import shutil
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("release_warm", os.path.join(HERE, "release-warm.py"))
RW = importlib.util.module_from_spec(spec)
spec.loader.exec_module(RW)

TOC = "## Interface: 16001\n## Title: Wuber\n## Version: %s\n\nCore\\Base.lua\n"


class Repo:
    """A made-up checkout in a temporary folder: Wuber/Wuber.toc and release/changes/."""

    def __init__(self, version="2.4.9"):
        self.root = tempfile.mkdtemp(prefix="release-warm-test-")
        os.makedirs(os.path.join(self.root, "Wuber"))
        os.makedirs(os.path.join(self.root, "release", "changes"))
        RW.write(os.path.join(self.root, "Wuber", "Wuber.toc"), TOC % version)

    def change(self, name, text):
        RW.write(os.path.join(self.root, "release", "changes", name), text)

    def run(self, *args):
        buf = io.StringIO()
        with redirect_stdout(buf):
            code = RW.main(list(args), root=self.root)
        return code, buf.getvalue()

    def read(self, *parts):
        return RW.read(os.path.join(self.root, *parts))

    def close(self):
        shutil.rmtree(self.root, ignore_errors=True)


class Parse(unittest.TestCase):
    def test_fields(self):
        e, p = RW.parse_change("12.md", "For: Drivers\nChangelog: A fix.\nPlayer text: The fix.\nRestart: yes\n")
        self.assertEqual(p, [])
        self.assertEqual((e["for"], e["changelog"], e["player"], e["restart"], e["number"]),
                         ("drivers", "A fix. (#12)", "The fix.", True, 12))

    def test_number_not_added_twice(self):
        e, _ = RW.parse_change("12.md", "Changelog: A fix. (#12)\nPlayer text: none\n")
        self.assertEqual(e["changelog"], "A fix. (#12)")
        self.assertEqual(e["player"], "")
        e, _ = RW.parse_change("12.md", "Changelog: A fix (#123).\nPlayer text: none\n")
        self.assertEqual(e["changelog"], "A fix (#123). (#12)")

    def test_named_file_has_no_number(self):
        e, p = RW.parse_change("crew-line.md", "Changelog: A fix.\nPlayer text: none\n")
        self.assertEqual(p, [])
        self.assertIsNone(e["number"])
        self.assertEqual(e["changelog"], "A fix.")
        self.assertEqual(e["for"], "everyone")

    def test_problems(self):
        for text, word in (("Player text: x\n", "no Changelog"), ("Changelog: x\n", "no Player text"),
                           ("For: pilots\nChangelog: x\nPlayer text: x\n", "For: pilots"),
                           ("Changelog: x\nChangelog: y\nPlayer text: x\n", "given twice"),
                           ("Changelog: x\nPlayer text: x\nRestart: maybe\n", "Restart"),
                           ("Changelog: x\nPlayer text: x\nfree text here\n", "not a field line")):
            _, p = RW.parse_change("1.md", text)
            self.assertTrue(any(word in x for x in p), (text, p))

    def test_comments_are_skipped(self):
        _, p = RW.parse_change("1.md", "# a note\n<!-- x -->\nChangelog: x\nPlayer text: none\n")
        self.assertEqual(p, [])


class Versions(unittest.TestCase):
    def test_next(self):
        self.assertEqual(RW.next_version("2.4.9"), ("2.4.10", "2.4.9"))
        self.assertEqual(RW.next_version("2.5.0-dev"), ("2.5.0", None))
        with self.assertRaises(SystemExit):
            RW.next_version("two")


class Build(unittest.TestCase):
    def setUp(self):
        self.repo = Repo()

    def tearDown(self):
        self.repo.close()

    def test_order_sections_and_restart(self):
        r = self.repo
        r.change("9.md", "For: riders\nChangelog: Nine.\nPlayer text: Nine for players.\n")
        r.change("10.md", "For: riders\nChangelog: Ten.\nPlayer text: none\nRestart: yes\n")
        r.change("new-thing.md", "For: drivers\nChangelog: New.\nPlayer text: New for players.\n")
        r.change("README.md", "anything at all")
        code, out = r.run("--no-map")
        self.assertEqual(code, 0, out)
        cl = r.read("release", "DRAFT-CHANGELOG-2.4.10.md")
        self.assertIn("since Wuber 2.4.9", cl)
        self.assertIn("A %s is not enough" % RW.RELOAD, cl)
        self.assertLess(cl.index("## For drivers"), cl.index("## For riders"))
        self.assertLess(cl.index("- Ten. (#10)"), cl.index("- Nine. (#9)"))
        pt = r.read("release", "DRAFT-PLAYER-TEXT-2.4.10.md")
        self.assertIn("* Nine for players.", pt)
        self.assertTrue(pt.rstrip().endswith("(https://www.curseforge.com/wow/addons/wuber)"), "the player text ends with the CurseForge link")
        self.assertNotIn("Ten", pt)
        self.assertIn("Full game restart needed", pt)
        self.assertIn("map: skipped", out)

    def test_bad_file_writes_nothing(self):
        r = self.repo
        r.change("Bad Name.md", "Changelog: x\nPlayer text: none\n")
        code, out = r.run("--no-map")
        self.assertEqual(code, 1)
        self.assertFalse(os.path.exists(os.path.join(r.root, "release", "DRAFT-CHANGELOG-2.4.10.md")))
        code, out = r.run("--check")
        self.assertEqual(code, 1)
        self.assertIn("1 problems", out)

    def test_no_changes_and_version_option_and_out(self):
        r = self.repo
        out_dir = os.path.join(r.root, "elsewhere")
        code, out = r.run("--version", "2.5.0", "--out", out_dir, "--no-map")
        self.assertEqual(code, 0, out)
        cl = RW.read(os.path.join(out_dir, "DRAFT-CHANGELOG-2.5.0.md"))
        self.assertIn("No changes yet", cl)
        self.assertIn("since Wuber 2.4.9", cl)
        self.assertFalse(os.path.exists(os.path.join(r.root, "release", "DRAFT-CHANGELOG-2.5.0.md")))
        self.assertEqual(r.run("--version", "2.5")[0], 2)
        self.assertEqual(r.run("--nonsense")[0], 2)

    def test_dev_toc(self):
        r = Repo("2.5.0-dev")
        try:
            code, out = r.run("--no-map")
            self.assertEqual(code, 0, out)
            self.assertIn("since the last release", r.read("release", "DRAFT-CHANGELOG-2.5.0.md"))
        finally:
            r.close()

    def test_map_without_lua_is_a_problem(self):
        r = self.repo
        code, out = r.run("--lua", os.path.join(r.root, "no-such-lua.exe"), "--out", os.path.join(r.root, "o"))
        self.assertEqual(code, 1)
        self.assertIn("map:", out)


class RealChangeFiles(unittest.TestCase):
    def test_the_repository_change_files_pass(self):
        entries, problems = RW.load_changes(os.path.dirname(HERE))
        self.assertEqual(problems, [])


if __name__ == "__main__":
    unittest.main()
