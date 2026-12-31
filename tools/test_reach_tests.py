"""Tests for tools/reach-tests.lua: the older tests a change can break, found by the functions, saved keys and Lab files it touched.
The cases are the ones of 17 Dec 2026, made small: a changed local behind a public function, a parser reached through its caller, a new
saved key, a Lab file.
    python tools/test_reach_tests.py
"""
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LUA = os.environ.get("WUBER_LUA") or os.environ.get("LUA") or shutil.which("lua5.1") or "lua5.1"

FILES = {
    "tests/run.lua": 'local parts = { "upgrade/saved_vars", "deep/er/named_test" }\nlocal extra = T.dir .. "/by_path.lua"\nlocal NOT_AUTO = { upgrade = true, lib = true }\n',
    "Wuber/Drive/Log.lua": "local DR = {}\nlocal function hourKey(t)\n\treturn date('%H', t)\nend\n\nfunction DR.ShiftSummary()\n\treturn hourKey(1)\nend\n\n"
                           "function DR.Untouched()\n\treturn 1\nend\n",
    "Wuber/Drive/Places.lua": "local DR = {}\nlocal SELL = {\n\tcheap = true,\n}\nfunction DR.PublicWant(text)\n\treturn SELL[text]\nend\n",
    "Wuber/Drive/Chat.lua": "local DR = {}\nfunction DR.Careful(line)\n\treturn DR.PublicWant(line)\nend\n",
    "Wuber/Net/Base.lua": "local W = {}\nfunction W.Wait()\n\tW.db.oldKey = 1\nend\n",
    "lab/WuberLab/NetWatch.lua": "local x = 1\n",
    "tests/winners/shift_test.lua": 'test("shift", function() W.Drive.ShiftSummary() end)\n',
    "tests/winners/other_test.lua": 'test("other", function() W.Drive.Untouched() end)\n',
    "tests/v24/careful_test.lua": 'test("careful", function() DR.Careful("x") end)\n',
    "tests/lab/netwatch_test.lua": 'test("watch", function() load("lab/WuberLab/NetWatch.lua") end)\n',
    "tests/upgrade/saved_vars.lua": 'test("upgrade", function() end)\n',
    "Wuber/Drive/Card.lua": "local W = {}\nlocal function plan(n)\n\tif n == 0 then return W.L[\"Closed\"], W.L[\"Click here to start riding\"] end\n"
                            "\tlocal i = n + 1\n\treturn W.Lf(\"Raid summons stopped, %d left\", i)\nend\n\n"
                            "local function other()\n\treturn W.L[\"Nobody asked for this\"]\nend\n",
    # these two only click and read what the card says: no function of the card is named in them
    "tests/v300/click_test.lua": 'test("click", function() click(card) eq(card.title, "Raid summons stopped, 2 left") end)\n',
    "tests/v300/sub_test.lua": 'test("sub", function() eq(card.sub, "Click here to start riding") end)\n',
    "tests/v300/quiet_test.lua": 'test("quiet", function() eq(card.sub, "Nobody asked for this") end)\n',
    "tests/deep/er/named_test.lua": 'test("named", function() W.Drive.ShiftSummary() end)\n',
    "tests/by_path.lua": 'test("path", function() W.Drive.ShiftSummary() end)\n',
    "tests/lib/helper_test.lua": 'W.Drive.ShiftSummary()\n',
}


class Reach(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        for rel, text in FILES.items():
            self.put(rel, text)
        self.git("init", "-q")
        self.git("add", "-A")
        self.git("commit", "-qm", "base")

    def tearDown(self):
        shutil.rmtree(self.d, ignore_errors=True)

    def git(self, *a):
        r = subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t" + chr(64) + "t", "-c", "core.autocrlf=false", *a], cwd=self.d, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def put(self, rel, text):
        p = os.path.join(self.d, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)

    def change(self, rel, old, new):
        self.assertIn(old, FILES[rel])
        self.put(rel, FILES[rel].replace(old, new))

    def reach(self, *extra):
        with open(os.path.join(self.d, "diff.txt"), "w", encoding="utf-8", newline="\n") as f:
            f.write(self.git("diff", "-U0", "--", "Wuber", "lab"))
        with open(os.path.join(self.d, "tree.txt"), "w", newline="\n") as f:
            f.write(self.git("ls-files"))
        r = subprocess.run([LUA, os.path.join(ROOT, "tools", "reach-tests.lua"), "--diff=diff.txt", "--tree=tree.txt", *extra], cwd=self.d, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("reached: ", r.stdout)
        return dict(l[7:].split("\t", 1) for l in r.stdout.splitlines() if l.startswith("reach: "))

    def test_a_changed_local_picks_the_tests_of_the_functions_that_use_it(self):
        self.change("Wuber/Drive/Log.lua", "date('%H', t)", "date('%H', t) or 0")
        # and it knows every test file the runner loads: found in a folder, named with its folders, or named by its path
        self.assertEqual(sorted(self.reach()), ["by_path", "deep/er/named_test", "winners/shift_test"])

    def test_the_words_on_the_screen_find_a_test_that_only_clicks(self):
        self.change("Wuber/Drive/Card.lua", "n + 1", "n + 2")
        got = self.reach()
        self.assertEqual(sorted(got), ["v300/click_test", "v300/sub_test"])
        self.assertIn("words: Raid summons stopped", got["v300/click_test"])
        self.assertIn("Card.lua: plan", got["v300/sub_test"])

    def test_words_that_went_find_their_test(self):
        self.change("Wuber/Drive/Card.lua", "Nobody asked for this", "Somebody asked for this")
        self.assertIn("a line that went", self.reach()["v300/quiet_test"])

    def test_words_and_calls_have_a_budget_each(self):
        self.change("Wuber/Drive/Card.lua", "n + 1", "n + 2")
        self.put("Wuber/Drive/Log.lua", FILES["Wuber/Drive/Log.lua"].replace("date('%H', t)", "date('%H', t) or 0"))
        got = self.reach("--budget=2")  # (a test with no recorded time counts 2 s)
        self.assertEqual(sorted(w.split(":")[0] for w in got.values()), ["calls", "words"])

    def test_a_changed_file_table_reaches_the_caller_of_the_function_that_reads_it(self):
        self.change("Wuber/Drive/Places.lua", "cheap = true,", "cheap = true, dispo = true,")
        got = self.reach()
        self.assertEqual(sorted(got), ["v24/careful_test"])
        self.assertIn("Careful calls Places.lua: PublicWant", got["v24/careful_test"])

    def test_a_new_saved_key_runs_the_upgrade_tests_and_an_old_key_does_not(self):
        self.change("Wuber/Net/Base.lua", "W.db.oldKey = 1", "W.db.oldKey = 2")
        self.assertEqual(self.reach(), {})
        self.change("Wuber/Net/Base.lua", "W.db.oldKey = 1", "W.db.oldKey, W.db.freshKey = 1, 2")
        self.assertIn("new saved key freshKey", self.reach()["upgrade/saved_vars"])

    def test_a_key_that_is_only_compared_is_not_a_new_saved_key(self):
        self.change("Wuber/Net/Base.lua", "W.db.oldKey = 1", "if W.db.ghost == 1 then return end")
        self.assertEqual(self.reach(), {})

    def test_a_changed_lab_file_picks_the_tests_that_name_it(self):
        self.change("lab/WuberLab/NetWatch.lua", "1", "2")
        self.assertEqual(sorted(self.reach()), ["lab/netwatch_test"])

    def test_the_budget_and_the_parts_already_picked(self):
        self.change("Wuber/Drive/Log.lua", "date('%H', t)", "date('%H', t) or 0")
        self.assertEqual(self.reach("--budget=1"), {})
        self.assertEqual(self.reach("--have=winners/shift_test,by_path,deep/er/named_test"), {})


if __name__ == "__main__":
    unittest.main()
