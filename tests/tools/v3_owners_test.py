#!/usr/bin/env python3
"""Tests of tools/v3/owners.py (who may change what in version 3) and tools/v3/merge_lists.py (merging lists entry by entry).

    python tests/tools/v3_owners_test.py        (from the repo root; standard library and git only, a few seconds)
"""
import io
import os
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "v3"))
import join as J  # noqa: E402
import merge_lists as M  # noqa: E402
import owners as O  # noqa: E402

RULES = """
part trips
  does   Trips
  owns   Wuber/UI/Trips.lua
part slots
  does   Buttons that ask
  turn   claude/300-slots-request
  owns   Wuber/UI/Secure.lua
  note   Wuber/** : Ask the slots builder.
part kit
  does   Kit
  owns   Wuber/UI/Kit.lua
  owns   tests/v3_foundation/kit_*
part foundation
  does   Shared
  branches claude/300-s2-*
  owns   Wuber/UI/**
part engine
  does   Engine
  owns   tests/net/**
part safety
  does   Safety
  lists  tests/safety-tests.txt
part joiner
  does   Joins
  owns   **
  owns   tests/run.lua
merged
  Wuber/Locales/*.lua   language
generated
  ARCHITECTURE.md   lua5.1 tools/map.lua --write
old-tests
  tests/**
shared
  kit foundation
  UI.ShowDrive
loans
  Wuber/UI/Window.lua  claude/300-trips-list  wants a wider list
"""


def rules(extra="", listed="r56/* 109\nui/pay_test 3  # paying\n"):
    return O.Rules(RULES + extra, lambda f: listed)


def judge(branch, *changed, retired=""):
    problems, facts = O.judge(rules(), branch, [c if isinstance(c, tuple) else ("M", c, "100644") for c in changed], retired)
    return [(p, what) for p, what, _ in problems]


class Owner(unittest.TestCase):
    def test_the_real_file_is_in_order(self):
        self.assertEqual(O.self_check(ROOT), [])

    def test_the_more_exact_line_wins(self):
        r = rules()
        self.assertEqual(r.wrong, [])
        for path, who in {
            "Wuber/UI/Trips.lua": "trips", "Wuber/UI/New.lua": "foundation", "Wuber/Core/Base.lua": "joiner", "Wuber/ui/trips.lua": "joiner",
            "tests/v3_trips/a_test.lua": "trips", "tests/v3_foundation/kit_a_test.lua": "kit", "tests/v3_foundation/a_test.lua": "foundation",
            "tests/v3_typo/a_test.lua": None, "tests/gallery/screens/trips.lua": "trips", "tests/gallery/screens/trips_wide.lua": "trips",
            "tests/gallery/screens/tripsx.lua": "old-tests", "tests/ui/bug_test.lua": "old-tests", "tests/run.lua": "joiner",
            "tests/net/a_test.lua": "engine", "tests/r56/a_test.lua": "safety", "tests/ui/pay_test.lua": "safety",
            "Wuber/Locales/deDE.lua": "merged", "ARCHITECTURE.md": "generated", "site/index.html": "joiner"}.items():
            self.assertEqual(r.owner(path), who, path)

    def test_the_name_of_a_branch_says_its_part(self):
        r = rules()
        for b, part in {"claude/300-trips": "trips", "claude/300-trips-list": "trips", "claude/300-tripsy": None, "claude/300-s2-kit": "foundation",
                        "claude/300-kit-a": "kit", "claude/299-trips": None, "trips": None, "claude/300-": None}.items():
            self.assertEqual(r.part_of(b), part, b)

    def test_a_line_it_does_not_understand_is_a_fault(self):
        for bad in ("  owns Wuber/x.lua\n", "part Trips\n", "part trips\n  does twice\n", "part x1\n  own Wuber/a.lua\n", "part x1\n  owns Wuber/UI/Kit.lua\n",
                    "loans\n  a.lua claude/300-trips\n", "loans\n  a.lua somebody why\n"):
            self.assertTrue(rules("\n" + bad).wrong, bad)


class Judge(unittest.TestCase):
    def test_own_files_and_shared_lists_pass(self):
        self.assertEqual(judge("claude/300-trips", "Wuber/UI/Trips.lua", "Wuber/Locales/deDE.lua", "tests/ui/trips_test.lua",
                               ("A", "tests/v3_trips/a_test.lua", "100644"), ("A", "tests/gallery/screens/trips.lua", "100644")), [])

    def test_somebody_elses_file_fails_and_names_the_owner(self):
        for path, who in {"Wuber/UI/Kit.lua": "kit", "Wuber/UI/New.lua": "foundation", "tests/net/a_test.lua": "engine", "tests/r56/a_test.lua": "safety",
                          "tests/v3_kit/a_test.lua": "kit", "tests/v3_typo/a_test.lua": "joiner", "tests/run.lua": "joiner", "tools/x.py": "joiner"}.items():
            for letter in "MAD":
                (p, what), = judge("claude/300-trips", (letter, path, "100644"))
                self.assertEqual(p, path)
                self.assertIn("belongs to %s (" % who, what)

    def test_the_message_says_who_and_what_to_do(self):
        problems, facts = O.judge(rules(), "claude/300-trips", [("M", "Wuber/UI/Secure.lua", "100644")])
        text = O.report("claude/300-trips", facts["part"], problems)
        self.assertIn('branch claude/300-trips (part "trips") changes 1 file it may not', text)
        self.assertIn("Wuber/UI/Secure.lua belongs to slots (Buttons that ask)", text)
        self.assertIn("Ask the slots builder.", text)

    def test_generated_files_links_and_deleted_lists_fail(self):
        self.assertIn("written by a tool", judge("claude/300-trips", "ARCHITECTURE.md")[0][1])
        self.assertIn("link", judge("claude/300-trips", ("A", "tests/v3_trips/x", "120000"))[0][1])
        self.assertIn("list every part uses", judge("claude/300-trips", ("D", "Wuber/Locales/deDE.lua", "000000"))[0][1])

    def test_an_old_test_goes_only_with_a_reason_and_none_is_added_there(self):
        gone = ("D", "tests/ui/bug_test.lua", "000000")
        self.assertIn("deleted without a word", judge("claude/300-trips", gone)[0][1])
        self.assertIn("deleted without a word", judge("claude/300-trips", gone, retired="tests/ui/bug_test.lua old\n# tests/ui/bug_test.lua is old now\n")[0][1])
        self.assertEqual(judge("claude/300-trips", gone, retired="tests/ui/bug_test.lua  tests/v3_trips/bug_test.lua catches it\n"), [])
        self.assertIn("new test in an old folder", judge("claude/300-trips", ("A", "tests/ui/new_test.lua", "100644"))[0][1])

    def test_what_an_old_test_looks_at(self):
        x = O.Reach(rules(), {
            "Wuber/UI/Trips.lua": "-- Module: UI.Rider.Trips\n-- API: UI.BuildTrips, UI.Both,\n--   UI.ShowDrive\n-- Uses: UI.Kit, D.NotMine\nlocal x\n-- API: UI.TooLate\n",
            "Wuber/UI/Secure.lua": "-- Module: UI.Secure\n-- API: UI.Ask, UI.Both\n",
            "Wuber/UI/Kit.lua": "-- Module: UI.Kit\n-- API: UI.state\n"})
        for text, want in {"W.UI.BuildTrips()": {"trips"}, 'W.Mod("UI.Rider.Trips").x': {"trips"}, 'read("../Wuber/UI/Trips.lua")': {"trips"},
                           "UI.Ask() UI.BuildTrips()": {"trips", "slots"}, "UI.Both() UI.state UI.ShowDrive()": set(), 'W.Mod("UI.Kit")': set(),
                           "UI.BuildTripsAll() UI.TooLate() D.NotMine()": set()}.items():
            self.assertEqual(x.of(text), want, text)

    def test_an_old_test_that_looks_at_another_part_stays(self):
        gone, line = [("D", "tests/ui/bug_test.lua", "000000")], "tests/ui/bug_test.lua  the page is new\n"
        for looks, want in ((set(), 0), ({"trips"}, 0), ({"trips", "slots"}, 1), ({"engine"}, 1)):
            problems, _ = O.judge(rules(), "claude/300-trips", gone, line, {"tests/ui/bug_test.lua": looks})
            self.assertEqual(len(problems), want, looks)
        self.assertIn("looks at other parts too: slots", O.judge(rules(), "claude/300-trips", gone, line, {"tests/ui/bug_test.lua": {"trips", "slots"}})[0][0][1])

    def test_one_slot_branch_at_a_time(self):
        self.assertEqual(judge("claude/300-slots-request", "Wuber/UI/Secure.lua"), [])
        self.assertIn("one branch at a time", judge("claude/300-slots-pay", "Wuber/UI/Secure.lua")[0][1])

    def test_a_lent_file_is_only_the_borrowers(self):
        self.assertEqual(judge("claude/300-trips-list", "Wuber/UI/Window.lua"), [])
        self.assertIn("belongs to foundation", judge("claude/300-trips", "Wuber/UI/Fold.lua")[0][1])
        self.assertIn("lent to claude/300-trips-list", judge("claude/300-trips", "Wuber/UI/Window.lua")[0][1])
        self.assertIn("lent to claude/300-trips-list", judge("claude/300-foundation", "Wuber/UI/Window.lua")[0][1])

    def test_a_branch_of_no_part_fails_even_with_no_file(self):
        self.assertIn("no part of version 3", judge("claude/300-nobody")[0][1])

    def test_the_joiner_may_change_everything(self):
        self.assertEqual(judge("claude/300-joiner-main", "Wuber/UI/Kit.lua", "ARCHITECTURE.md", "tests/net/a_test.lua", "Wuber/UI/Window.lua"), [])


class Repo(unittest.TestCase):
    """check, in a small repository"""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(ignore_cleanup_errors=True) if sys.version_info >= (3, 10) else tempfile.TemporaryDirectory()
        self.d = self.tmp.name
        self.git("init", "-q", "-b", "claude/300-base")
        for k, v in (("user.name", "t"), ("user.email", "t@t"), ("core.autocrlf", "false"), ("commit.gpgsign", "false")):
            self.git("config", k, v)
        self.put(O.RULES, RULES)
        self.put("Wuber/UI/Trips.lua", "1\n")
        self.put("Wuber/UI/Kit.lua", "1\n")
        self.commit("base")

    def tearDown(self):
        self.tmp.cleanup()

    def git(self, *a):
        return O.git(self.d, *a)

    def put(self, path, text):
        p = os.path.join(self.d, path)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)

    def commit(self, msg):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", msg)

    def check(self, *a):
        out, old = io.StringIO(), sys.stdout
        sys.stdout = out
        try:
            code = O.main(["check", "--repo", self.d] + list(a))
        finally:
            sys.stdout = old
        return code, out.getvalue()

    def test_uncommitted_and_new_files_count(self):
        self.git("checkout", "-q", "-b", "claude/300-trips")
        self.put("Wuber/UI/Trips.lua", "2\n")
        self.assertEqual(self.check()[0], 0)
        self.put("Wuber/UI/New.lua", "2\n")
        code, text = self.check()
        self.assertEqual(code, 1)
        self.assertIn("Wuber/UI/New.lua belongs to foundation", text)

    def test_a_branch_can_not_give_itself_a_file(self):
        self.git("checkout", "-q", "-b", "claude/300-trips")
        self.put(O.RULES, RULES.replace("  owns   Wuber/UI/Trips.lua\n", "  owns   Wuber/UI/Trips.lua\n  owns   tools/v3/**\n").replace("Wuber/UI/Kit.lua", "Wuber/UI/Trips2.lua"))
        self.put("Wuber/UI/Kit.lua", "2\n")
        self.commit("mine now")
        code, text = self.check()
        self.assertEqual(code, 1)
        self.assertIn("Wuber/UI/Kit.lua belongs to kit", text)
        self.assertIn(O.RULES + " belongs to joiner", text)

    def test_what_the_base_brought_in_is_not_held_against_the_branch_but_undoing_it_is(self):
        self.git("checkout", "-q", "-b", "claude/300-trips")
        self.put("Wuber/UI/Trips.lua", "2\n")
        self.commit("trips")
        self.git("checkout", "-q", "claude/300-base")
        self.put("Wuber/UI/Kit.lua", "2\n")
        self.commit("kit")
        self.git("checkout", "-q", "claude/300-trips")
        self.git("merge", "-q", "claude/300-base")
        self.assertEqual(self.check()[0], 0)
        self.put("Wuber/UI/Kit.lua", "1\n")
        self.commit("back")
        self.assertEqual(self.check()[0], 1)

    def test_deleting_an_old_test_asks_the_base_what_it_looks_at(self):
        self.put("Wuber/UI/Secure.lua", "-- Module: UI.Secure\n-- API: UI.Ask\n")
        self.put("tests/ui/a_test.lua", "UI.Ask()\n")
        self.put("tests/ui/b_test.lua", "nothing\n")
        self.commit("tests")
        self.git("checkout", "-q", "-b", "claude/300-trips")
        self.put("tests/v3_trips/retired.txt", "tests/ui/a_test.lua  not needed now\ntests/ui/b_test.lua  not needed now\n")
        os.remove(os.path.join(self.d, "tests/ui/b_test.lua"))
        self.assertEqual(self.check()[0], 0)
        self.put("tests/ui/a_test.lua", "nothing\n")
        self.commit("first it is made empty")
        os.remove(os.path.join(self.d, "tests/ui/a_test.lua"))
        for _ in "ab":  # not committed, then committed
            code, text = self.check(*(["--branch", "claude/300-trips"] if _ == "b" else []))
            self.assertEqual(code, 1, text)
            self.assertIn("tests/ui/a_test.lua is an old test that looks at other parts too: slots", text)
            if _ == "a":
                self.commit("gone")

    def test_other_branches_are_left_alone(self):
        for b in ("main", "claude/299-x", "release/2.9.6"):
            self.git("checkout", "-q", "-B", b, "claude/300-base")
            self.put("Wuber/UI/Kit.lua", b)
            code, text = self.check()
            self.assertEqual(code, 0)
            self.assertIn("nothing to judge", text)

    def test_what_it_can_not_find_out_is_not_a_pass(self):
        self.git("checkout", "-q", "-b", "claude/300-trips")
        self.git("branch", "-D", "claude/300-base")
        self.assertEqual(self.check()[0], 2)

    def test_hosted_judges_the_merge_commit_by_the_bases_rules(self):
        self.git("checkout", "-q", "-b", "claude/300-trips")
        self.put("Wuber/UI/Kit.lua", "2\n")
        self.put(O.RULES, RULES.replace("Wuber/UI/Kit.lua", "Wuber/UI/Trips2.lua"))
        self.commit("kit")
        self.git("checkout", "-q", "--detach", "claude/300-base")
        self.git("merge", "-q", "--no-ff", "-m", "m", "claude/300-trips")
        keep = dict(os.environ)
        try:
            os.environ.update(HEAD_REF="claude/300-trips", BASE_REF="claude/300-base")
            self.assertEqual(self.check("--hosted")[0], 1)
            os.environ["BASE_REF"] = "main"
            self.assertEqual(self.check("--hosted")[0], 0)
            os.environ["BASE_REF"] = "claude/300-base"
            self.git("checkout", "-q", "--detach", "claude/300-trips")  # not a merge commit: it can not know
            self.assertEqual(self.check("--hosted")[0], 2)
            os.environ["HEAD_REF"] = "somebody/else"
            self.git("checkout", "-q", "--detach", "claude/300-base")
            self.git("merge", "-q", "--no-ff", "-m", "m", "claude/300-trips")
            self.assertEqual(self.check("--hosted")[0], 1)
        finally:
            os.environ.clear()
            os.environ.update(keep)


    def bash(self, script, **env):
        r = subprocess.run([J.find_bash(), "-c", script], cwd=self.d, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=dict(os.environ, **env))
        return r.returncode, r.stdout.decode("utf-8", "replace")

    def real(self, *paths):
        for p in paths:
            with open(os.path.join(ROOT, p), encoding="utf-8") as fh:
                self.put(p, fh.read())

    def test_the_local_gate_asks_it_first(self):
        self.real("tools/pr-checks.sh", "tools/v3/owners.py")
        self.commit("tools")
        said = "pr-checks: FAIL: files this branch may not change"
        for branch, path, want in (("claude/300-trips", "Wuber/UI/Kit.lua", True), ("claude/300-kit", "Wuber/UI/Kit.lua", False),
                                   ("claude/299-kit", "Wuber/UI/Trips.lua", False)):
            self.git("checkout", "-q", "-b", branch, "claude/300-base")
            self.put(path, branch)
            code, text = self.bash("PYTHON='%s' WUBER_LUA=false bash tools/pr-checks.sh . --base claude/300-base 2>&1 | head -c 20000"
                                   % sys.executable.replace("\\", "/"))
            self.assertEqual(said in text, want, text)
            self.assertEqual("belongs to kit" in text, want, text)
            self.git("checkout", "-q", "-f", "claude/300-base")

    def test_the_hosted_step_runs_it_with_the_bases_copy(self):
        with open(os.path.join(ROOT, ".github", "workflows", "ci.yml"), encoding="utf-8") as fh:
            quick = fh.read().split("\n  quick:\n")[1].split("\n  quick-changed:\n")[0]
        step = quick.split("- name: May this version 3 branch change these files?\n")[1].split("\n      - name:")[0]
        self.assertIn("github.base_ref == 'claude/300-base'", step)
        self.assertNotIn("continue-on-error", step)
        script = "set -e\n" + "\n".join(l.strip() for l in step.split("run: |\n")[1].split("\n"))
        self.real("tools/v3/owners.py")
        self.commit("tools")
        for path, want in (("Wuber/UI/Trips.lua", 0), ("Wuber/UI/Kit.lua", 1)):
            self.git("checkout", "-q", "-B", "claude/300-trips", "claude/300-base")
            self.put(path, "2\n")
            self.put("tools/v3/owners.py", "import sys\nsys.exit(0)\n") if want else None  # (a branch that makes the check say yes)
            self.commit("work")
            self.git("checkout", "-q", "--detach", "claude/300-base")
            self.git("merge", "-q", "--no-ff", "-m", "m", "claude/300-trips")
            with tempfile.TemporaryDirectory() as temp:
                code, text = self.bash(script, RUNNER_TEMP=temp.replace("\\", "/"), HEAD_REF="claude/300-trips", BASE_REF="claude/300-base")
            self.assertEqual(code, want, text)


PACK = '''-- Module: Locales.deDE
W.LocalePacks.deDE = function(L)

-- UI/Trips.lua
L["A"] = "a"
L["B"] = "b"

-- No longer in the code
-- L["Old"] = "alt"
end
'''


class Lists(unittest.TestCase):
    def m(self, base, ours, theirs, way="language"):
        return M.merge(base, ours, theirs, M.way(way))

    def test_words_added_at_the_same_spot(self):
        o = PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\nL["Mine"] = "m"\n')
        t = PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\n-- UI/New.lua\nL["Yours %s"] = "d \\"%s\\""\nL["Z"] = "z"\n')
        want = PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\n-- UI/New.lua\nL["Yours %s"] = "d \\"%s\\""\nL["Z"] = "z"\nL["Mine"] = "m"\n')
        self.assertEqual(self.m(PACK, o, t), want)

    def test_changed_deleted_and_switched_off(self):
        o = PACK.replace('L["A"] = "a"', 'L["A"] = "a2"')
        t = PACK.replace('L["B"] = "b"\n', "").replace('-- L["Old"] = "alt"\n', '-- L["Old"] = "alt"\n-- L["B"] = "b"\n')
        want = o.replace('L["B"] = "b"\n', "").replace('-- L["Old"] = "alt"\n', '-- L["Old"] = "alt"\n-- L["B"] = "b"\n')
        self.assertEqual(self.m(PACK, o, t), want)
        self.assertEqual(self.m(PACK, PACK, t), t)
        self.assertEqual(self.m(PACK, o, PACK), o)

    def test_the_same_word_two_ways_is_a_clash(self):
        o, t = PACK.replace('"a"', '"a2"'), PACK.replace('"a"', '"a3"')
        self.assertRaises(M.Clash, self.m, PACK, o, t)
        self.assertRaises(M.Clash, self.m, PACK, o, PACK.replace('L["A"] = "a"\n', ""))
        both = [PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\nL["N"] = "%s"\n' % x) for x in "12"]
        self.assertRaises(M.Clash, self.m, PACK, *both)
        self.assertEqual(self.m(PACK, both[0], both[0]), both[0])

    def test_lines_that_are_no_entry_are_never_lost(self):
        code = PACK.replace("function(L)\n", "function(L)\nlocal x = 1\n")
        for a, b in ((code, PACK.replace('L["A"]', 'L["A2"]')), (PACK.replace('L["A"]', 'L["A2"]'), code)):
            got = self.m(PACK, a, b)
            self.assertIn("local x = 1\n", got)
            self.assertIn('L["A2"]', got)
        self.assertRaises(M.Clash, self.m, PACK, code, PACK.replace("function(L)\n", "function(L)\nlocal y = 1\n"))

    def test_columns_and_whole_lines(self):
        b = "# list\n1\ta.lua\n2\tb.lua\n3\tc.lua\n"
        self.assertEqual(self.m(b, b.replace("2\tb", "1\tb"), b.replace("3\tc.lua\n", ""), "column-2"), "# list\n1\ta.lua\n1\tb.lua\n")
        self.assertRaises(M.Clash, self.m, b, b.replace("2\tb", "1\tb"), b.replace("2\tb", "0\tb"), "column-2")
        self.assertEqual(self.m("read A\nread C\n", "read A\nread B\nread C\n", "read A\nread B2\nread C\n", "whole-line"), "read A\nread B2\nread B\nread C\n")

    def test_rows_of_a_lua_table(self):
        b = 'local L = {\n\t-- one\n\t{ kind = "a", screen = "x", reason = "r" },\n\t{ kind = "b", known = "k" },\n}\nreturn L\n'
        o = b.replace('\t{ kind = "b"', '\t{ kind = "o", reason = "mine" },\n\t{ kind = "b"')
        t = b.replace('\t{ kind = "b"', '\t-- theirs\n\t{ kind = "t", reason = "theirs" },\n\t{ kind = "b"')
        got = self.m(b, o, t, "lua-row")
        for want in ('"mine"', '\t-- theirs\n\t{ kind = "t"', 'known = "k"'):
            self.assertEqual(got.count(want), 1, got)
        self.assertRaises(M.Clash, self.m, b, b.replace('"r"', '"r2"'), b.replace('"r"', '"r3"'), "lua-row")
        for name in ("allow.lua", "allow_languages.lua"):
            with open(os.path.join(ROOT, "tests", "layout", name), encoding="utf-8", newline="") as fh:
                text = fh.read()
            f = M.File(text, M.way("lua-row"))
            self.assertGreater(len(f.entries), 3)
            gone = text.replace(f.entries[f.order[1]][0] + "\n", "")
            self.assertEqual(M.merge(text, text, gone, M.way("lua-row")), gone)

    def test_every_real_language_file_is_read_whole(self):
        key = M.way("language")
        folder = os.path.join(ROOT, "Wuber", "Locales")
        for name in sorted(os.listdir(folder)):
            with open(os.path.join(folder, name), encoding="utf-8", newline="") as fh:
                text = fh.read()
            f = M.File(text, key)
            self.assertGreater(len(f.entries), 4000, name)
            self.assertEqual([l for l in f.rest if l.startswith(("L[", "-- L["))], [], name)
            some = f.entries[f.order[100]][0]
            changed = text.replace(some + "\n", "")
            self.assertEqual(M.merge(text, text, changed, key), changed, name)


if __name__ == "__main__":
    unittest.main()
