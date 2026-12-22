#!/usr/bin/env python3
"""Tests of tools/v3/join.py, the joiner's tool, in small throwaway repositories: what goes in, what stays out, and that a "no"
(or a stop in the middle) leaves everything as it was.

    python tests/tools/v3_join_test.py        (from the repo root; standard library, git, bash and Lua 5.1; about a minute)

The small repository has the real tools/v3 and merge drivers, and a tiny tests/run.lua, quick check and scrub check that stand in for
the real ones. tools/v3/rehearsal.py does the same with the real ones in a clone.
"""
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "v3"))
import join as J  # noqa: E402

BASE = "claude/300-base"
OWNERS = """
part trips
  does   Trips
  owns   Wuber/UI/Trips.lua
part done
  does   Done
  owns   Wuber/UI/Done.lua
part slots
  does   Buttons that ask
  turn   claude/300-slots-request
  owns   Wuber/UI/Secure.lua
  proof  tests/attacks/*_test.lua
part foundation
  does   Shared
  owns   Wuber/UI/**
  owns   tests/lib/**
part joiner
  does   Joins
  owns   **
merged
  Wuber/Locales/*.lua         language
  tests/fixtures/test-times.txt  test-times
generated
  ARCHITECTURE.md             lua5.1 tools/map.lua --write
old-tests
  tests/**
loans
  Wuber/UI/Window.lua  claude/300-trips-list  wants a wider list
"""
# --files= / --names= as the real one has them: a part is a Lua file that gets test(name, fn)
RUN = r"""
local arg1, only, parts = arg[1] or "", nil, {}
if arg1:match("^%-%-names=") then
	only = {}
	for l in io.lines(arg1:sub(9)) do only[(l:gsub("\r", ""))] = true end
	parts = { "ui/trips_test", "ui/done_test" }
else
	for p in arg1:gsub("^%-%-files=", ""):gmatch("[^,]+") do parts[#parts + 1] = p end
end
local passed, failed = 0, 0
local function test(name, fn)
	if only and not only[name] then return end
	local ok, err = pcall(fn)
	if ok then passed = passed + 1 print("PASS  " .. name) else failed = failed + 1 print("FAIL  " .. name .. "\n      " .. tostring(err)) end
end
for _, p in ipairs(parts) do assert(loadfile("tests/" .. p .. ".lua"))(test) end
print(("\n%d passed, %d failed, 0 pending"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
"""
QUICK = r"""#!/bin/bash
mkdir -p tests/out/quick-check; rm -f tests/out/quick-check/*.out
while [ $# -gt 0 ]; do [ "$1" = --since ] && since="$2"; shift; done
[ -f slow.txt ] && { echo slow > tests/out/slow-started; echo leftover > left-behind.txt; echo x >> Wuber/UI/Done.lua; sleep 60; }
parts=""
for f in $(git diff --name-only "$since" HEAD); do
  case "$f" in
    Wuber/UI/*.lua) b=$(basename "$f" .lua); [ -f "tests/ui/${b,,}_test.lua" ] && parts="$parts,ui/${b,,}_test" ;;
    tests/lib/*) parts="$parts,ui/trips_test,ui/done_test" ;;
  esac
done
n=0
if [ -n "$parts" ]; then
  "$WUBER_LUA" tests/run.lua --files="${parts#,}" > tests/out/quick-check/p.out 2>&1 || { echo "--- tests/out/quick-check/p.out"; grep -v ^PASS tests/out/quick-check/p.out; echo "quick-check: FAIL: test parts p"; exit 1; }
  n=$(grep -c ^PASS tests/out/quick-check/p.out)
fi
echo "quick-check: PASS ($n tests, 1 changed files, 0.1 s)"
"""
SCRUB = """import os, sys
for d, _, fs in os.walk(sys.argv[1]):
    for f in fs:
        if b"SEC" + b"RET" in open(os.path.join(d, f), "rb").read():
            print("hit: " + f); sys.exit(1)
"""
PACK = 'W.LocalePacks.deDE = function(L)\nL["A"] = "a"\nL["B"] = "b"\nend\n'
TRIPS = 'test("trips shows one", function() local f = assert(io.open("Wuber/UI/Trips.lua")):read("*a") assert(f:find("one"), "no one") end)\n'
DONE = 'test("done says thanks", function() local f = assert(io.open("Wuber/UI/Done.lua")):read("*a") assert(f:find("thanks"), "no thanks") end)\n'


def read(*path):
    with open(os.path.join(*path), encoding="utf-8") as fh:
        return fh.read()


class Join(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="v3-join-test-")
        self.d = os.path.join(self.tmp, "repo")
        os.makedirs(self.d)
        self.git("init", "-q", "-b", BASE)
        for k, v in (("user.name", "t"), ("user.email", "t@t"), ("core.autocrlf", "false"), ("commit.gpgsign", "false")):
            self.git("config", k, v)
        for f in ("join.py", "owners.py", "merge_lists.py"):
            self.put("tools/v3/" + f, read(ROOT, "tools/v3", f))
        for f in ("run.sh", "merge_driver.py"):
            self.put("tools/merge-drivers/" + f, read(ROOT, "tools/merge-drivers", f))
        for path, text in {
                "tools/v3/owners.txt": OWNERS, "tests/run.lua": "local test\n" + RUN, "tools/quick-check.sh": QUICK, "scrub-check.py": SCRUB,
                ".gitignore": "tests/out/\n__pycache__/\n", "ARCHITECTURE.md": "map 1\n", "Wuber/Locales/deDE.lua": PACK,
                "tools/map.lua": 'local f = assert(io.open("ARCHITECTURE.md", "wb")) f:write("map new\\n") f:close()\n',
                "tests/fixtures/test-times.txt": "0.1\ta\n0.2\tb\n",
                "Wuber/UI/Trips.lua": "one\n", "Wuber/UI/Done.lua": "thanks\n", "Wuber/UI/Secure.lua": "ask\n", "Wuber/UI/Window.lua": "w\n",
                "tests/ui/trips_test.lua": "local test = ...\n" + TRIPS, "tests/ui/done_test.lua": "local test = ...\n" + DONE,
                "tests/attacks/ask_test.lua": 'local test = ...\ntest("attack: ask", function() assert(io.open("Wuber/UI/Secure.lua"):read("*a"):find("ask")) end)\n',
                "tests/lib/x.lua": "\n", "old.txt": "1\n"}.items():
            self.put(path, text)
        self.commit("base")
        self.base0 = self.rev(BASE)

    def tearDown(self):
        subprocess.run(["git", "-C", self.d, "worktree", "prune"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        shutil.rmtree(self.tmp, ignore_errors=True)

    def git(self, *a, d=None):
        return J.owners.git(d or self.d, *a)

    def rev(self, name):
        return self.git("rev-parse", name).strip()

    def put(self, path, text):
        p = os.path.join(self.d, path)
        os.makedirs(os.path.dirname(p) or ".", exist_ok=True)
        with open(p, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)

    def commit(self, msg):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", msg)

    def branch(self, name, files, start=None):
        """a branch from the first base commit with these files; ends on the base again"""
        self.git("checkout", "-q", "-b", name, start or self.base0)
        for path, text in files.items():
            if text is None:
                os.remove(os.path.join(self.d, path))
            else:
                self.put(path, text)
        self.commit(name)
        self.git("checkout", "-q", BASE)

    def run_join(self, *a):
        r = subprocess.run([sys.executable, "tools/v3/join.py"] + list(a), cwd=self.d, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        return r.returncode, r.stdout.decode("utf-8", "replace")

    def clean_everywhere(self, tried=True):
        self.assertEqual(self.git("status", "--porcelain").strip(), "")
        self.assertEqual(self.git("symbolic-ref", "--short", "HEAD").strip(), BASE)
        wt = os.path.join(self.tmp, "repo-wt", "v3-join")
        if os.path.isdir(wt):
            self.assertEqual(self.git("status", "--porcelain", d=wt).strip(), "")
            self.assertEqual(self.git("ls-files", "--others", "--exclude-standard", d=wt).strip(), "")
            if tried:
                self.assertEqual(self.git("rev-parse", "HEAD", d=wt), self.git("rev-parse", BASE))

    def yes(self, branch, *a):
        code, text = self.run_join("join", branch, *a)
        self.assertEqual(code, 0, text)
        self.assertTrue(text.strip().split("\n")[-1].startswith("JOIN: YES: "), text)
        self.assertEqual(self.git("merge-base", "--is-ancestor", branch, BASE), "")
        self.clean_everywhere()
        return text

    def no(self, branch, *a, code=1):
        before = self.git("for-each-ref"), self.git("stash", "list")
        got, text = self.run_join("join", branch, *a)
        self.assertEqual(got, code, text)
        self.assertIn("JOIN: NO", text.strip().split("\n")[-1])
        self.assertEqual((self.git("for-each-ref"), self.git("stash", "list")), before)
        self.clean_everywhere(tried=code == 1)
        return text

    def test_a_good_branch_goes_in_with_its_tests(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one two\n", "tests/v3_trips/a_test.lua": 'local test = ...\ntest("new", function() end)\n'})
        text = self.yes("claude/300-trips")
        self.assertIn("2 tests passed", text)
        self.assertIn('Join claude/300-trips (part "trips")', self.git("log", "-1", "--format=%B", BASE))
        self.assertEqual(len(self.git("log", "-1", "--format=%P", BASE).split()), 2)
        self.assertEqual(read(self.d, "Wuber/UI/Trips.lua"), "one two\n")  # the checked-out base moved too
        self.assertIn("already", self.run_join("join", "claude/300-trips")[1])

    def test_words_in_the_same_spot_go_in_one_after_the_other(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n", "Wuber/Locales/deDE.lua": PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\nL["T"] = "t"\n')})
        self.branch("claude/300-done", {"Wuber/UI/Done.lua": "thanks 2\n", "Wuber/Locales/deDE.lua": PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\nL["D"] = "d"\n')})
        self.yes("claude/300-trips")
        self.assertIn("entry by entry: Wuber/Locales/deDE.lua", self.yes("claude/300-done"))
        text = self.git("show", BASE + ":Wuber/Locales/deDE.lua")
        self.assertTrue('L["T"] = "t"' in text and 'L["D"] = "d"' in text and "<<<" not in text, text)

    def test_the_same_word_two_ways_stays_out_and_says_where(self):
        for name, n in (("trips", "1"), ("done", "2")):
            self.branch("claude/300-" + name, {"Wuber/UI/%s.lua" % name.capitalize(): "one thanks\n", "Wuber/Locales/deDE.lua": PACK.replace('"a"', '"a%s"' % n)})
        self.yes("claude/300-trips")
        text = self.no("claude/300-done")
        self.assertIn("Wuber/Locales/deDE.lua (every part writes in it: the same entry was changed in two ways)", text)
        self.assertIn("changed there last by", text)

    def test_two_branches_in_one_old_test(self):
        self.branch("claude/300-trips", {"tests/ui/done_test.lua": "local test = ...\n-- trips\n" + DONE})
        self.branch("claude/300-done", {"tests/ui/done_test.lua": "local test = ...\n-- done\n" + DONE})
        self.assertIn("old test changed: tests/ui/done_test.lua", self.yes("claude/300-trips"))
        self.assertIn("tests/ui/done_test.lua (a test from before version 3)", self.no("claude/300-done"))

    def test_a_file_of_somebody_else_stays_out(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one\n\n", "Wuber/UI/Secure.lua": "ask twice\n"})
        self.assertIn("Wuber/UI/Secure.lua belongs to slots (Buttons that ask)", self.no("claude/300-trips"))

    def test_rules_changed_on_the_branch_do_not_count(self):
        self.branch("claude/300-trips", {"tools/v3/owners.txt": OWNERS.replace("Wuber/UI/Trips.lua", "**")})
        self.assertIn("tools/v3/owners.txt belongs to joiner", self.no("claude/300-trips"))

    def test_a_red_test_on_the_branch_stays_out(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "zero\n"})
        text = self.no("claude/300-trips")
        self.assertIn("trips shows one", text)
        self.assertNotIn("without the branch too", text)

    def test_two_good_branches_that_break_each_other(self):
        self.branch("claude/300-done", {"Wuber/UI/Done.lua": "thanks a lot\n", "tests/v3_done/a_test.lua":
                    'local test = ...\ntest("done counts on trips", function() assert(io.open("Wuber/UI/Trips.lua"):read("*a") == "one\\n") end)\n'})
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one more\n"})
        self.yes("claude/300-trips")
        self.assertIn("done counts on trips", self.no("claude/300-done"))

    def test_a_base_that_is_red_already_is_named(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n"})
        self.put("tests/ui/trips_test.lua", "local test = ...\n" + TRIPS + 'test("always red", function() error("x") end)\n')
        self.commit("red")
        text = self.no("claude/300-trips")
        self.assertIn("red already", text)
        self.assertIn("always red", text.split("red already")[1])

    def test_a_test_file_that_breaks_off_is_a_no(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n", "tests/v3_trips/a_test.lua": "error('at load')\n"})
        self.assertIn("stopped in the middle", self.no("claude/300-trips"))

    def test_changed_addon_code_that_no_test_touches_is_a_no(self):
        self.branch("claude/300-trips-list", {"Wuber/UI/Window.lua": "w2\n"})
        self.assertIn("not one test ran", self.no("claude/300-trips-list"))

    def test_the_proof_of_the_slot_line_always_runs_and_its_turn_ends(self):
        self.branch("claude/300-slots-request", {"Wuber/UI/Secure.lua": "tell\n"})
        self.branch("claude/300-slots-pay", {"Wuber/UI/Secure.lua": "ask 3\n"})
        self.assertIn("attack: ask", self.no("claude/300-slots-request"))
        self.assertIn("one branch at a time", self.no("claude/300-slots-pay"))
        self.git("checkout", "-q", "claude/300-slots-request")
        self.put("Wuber/UI/Secure.lua", "ask 2\n")
        self.commit("mended")
        self.git("checkout", "-q", BASE)
        self.assertIn("its turn is over", self.yes("claude/300-slots-request"))
        self.assertIn("  turn   nobody\n", self.git("show", BASE + ":tools/v3/owners.txt"))

    def test_a_slot_branch_does_not_go_in_without_its_proof(self):
        os.remove(os.path.join(self.d, "tests/attacks/ask_test.lua"))
        self.commit("no attacks here")
        self.branch("claude/300-slots-request", {"Wuber/UI/Secure.lua": "ask 2\n", "tests/v3_slots/a_test.lua": 'local test = ...\ntest("a", function() end)\n'}, start=BASE)
        self.assertIn("none of the proof tests of part slots are there (tests/attacks/*_test.lua)", self.no("claude/300-slots-request"))

    def test_the_safety_tests_run_whenever_the_addon_changed(self):
        self.put("tests/safety-tests.txt", "# asking\nsafe/* 1\nattacks/ask_test 1\ngone/* 0\n")
        self.put("tests/safe/pay_test.lua", 'local test = ...\ntest("safe: thanks stays", function() assert(io.open("Wuber/UI/Done.lua"):read("*a") == "thanks\\n") end)\n')
        self.commit("safety")
        self.branch("claude/300-done", {"Wuber/UI/Done.lua": "thanks 2\n"})
        self.assertIn("safe: thanks stays", self.no("claude/300-done"))
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n"})
        self.assertIn("3 tests passed", self.yes("claude/300-trips"))

    def test_a_loan_ends_with_the_join(self):
        self.branch("claude/300-trips-list", {"Wuber/UI/Window.lua": "w2\n", "tests/v3_trips/w_test.lua": 'local test = ...\ntest("w", function() end)\n'})
        self.assertIn("Wuber/UI/Window.lua goes back to foundation", self.yes("claude/300-trips-list"))
        self.assertEqual(self.git("show", BASE + ":tools/v3/owners.txt"), OWNERS.replace("  Wuber/UI/Window.lua  claude/300-trips-list  wants a wider list\n", ""))

    def test_the_test_machinery_needs_the_whole_suite_somewhere_else(self):
        self.branch("claude/300-foundation-lib", {"tests/lib/x.lua": "-- 2\n"})
        self.assertIn("--suite-green", self.no("claude/300-foundation-lib"))
        self.yes("claude/300-foundation-lib", "--suite-green", "hosted run 5")
        self.assertIn("Whole suite: hosted run 5", self.git("log", "-1", "--format=%B", BASE))

    def test_a_helper_runs_the_tests_that_name_it_and_one_nobody_names_needs_the_whole_suite(self):
        self.put("tests/ui/words.txt", "yes")
        self.put("tests/run.lua", "-- fixtures/test-times.txt, list.txt\nlocal test\n" + RUN)
        self.put("tests/more/list.txt", "1\ta\n")
        self.put("tools/v3/owners.txt", OWNERS.replace("generated\n", "  tests/more/list.txt  column-2\ngenerated\n"))
        self.put("tests/more/uses_test.lua", 'local test = ...\ntest("words say yes", function() assert(io.open("tests/ui/words.txt"):read("*a") == "yes") end)\n')
        self.commit("helper")
        self.branch("claude/300-trips-a", {"tests/ui/words.txt": "no"}, start=BASE)
        self.assertIn("words say yes", self.no("claude/300-trips-a"))
        self.branch("claude/300-joiner-b", {"tests/loose.lua": "x = 1\n"}, start=BASE)
        self.assertIn("no test names (tests/loose.lua)", self.no("claude/300-joiner-b"))
        self.yes("claude/300-joiner-b", "--suite-green", "hosted run 6")
        self.branch("claude/300-trips-c", {"tests/more/list.txt": "1\ta\n1\tb\n"}, start=BASE)  # a shared list never needs it
        self.yes("claude/300-trips-c")

    def test_what_the_quick_check_left_out_is_said(self):
        self.put("tools/quick-check.sh", QUICK + 'echo "note: older tests the change reaches: 9 test files, 4 left out by the budget of $QC_REACH_SECS s"; echo "quick-check: PASS (1 tests, 1 s)"\n')
        self.commit("quick")
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n"})
        text = self.yes("claude/300-trips")
        self.assertIn("1 tests passed, 4 older test files left to the hosted checks", text.strip().split("\n")[-1])
        self.assertIn("budget of 600 s", text)

    def test_what_may_not_be_public_stays_out(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one SECRET\n"})
        self.assertIn("scrub check", self.no("claude/300-trips"))

    def test_not_tried(self):
        self.git("branch", "claude/other")
        self.assertIn("not a version 3 work branch", self.no("claude/other", code=2))
        self.assertIn("there is no branch", self.no("claude/300-trips", code=2))
        self.assertIn("not a version 3 work branch", self.no(BASE, code=2))
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n"})
        self.put("old.txt", "2\n")
        code, text = self.run_join("join", "claude/300-trips")
        self.assertEqual(code, 2, text)
        self.assertIn("uncommitted changes", text)
        self.assertEqual(read(self.d, "old.txt"), "2\n")

    def test_unfinished_work_in_the_builders_worktree_is_a_no(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n"})
        wt = os.path.join(self.tmp, "builder")
        self.git("worktree", "add", "-q", wt, "claude/300-trips")
        with open(os.path.join(wt, "new.lua"), "w") as fh:
            fh.write("x")
        self.assertIn("not committed", self.no("claude/300-trips"))

    def test_stopped_in_the_middle_leaves_everything_as_it_was(self):
        self.branch("claude/300-joiner-slow", {"slow.txt": "1\n", "Wuber/UI/Trips.lua": "one 2\n"})
        kw = {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP} if os.name == "nt" else {}
        p = subprocess.Popen([sys.executable, "tools/v3/join.py", "join", "claude/300-joiner-slow"], cwd=self.d,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, **kw)
        started = os.path.join(self.tmp, "repo-wt", "v3-join", "tests", "out", "slow-started")
        end = time.time() + 60
        while not os.path.exists(started) and time.time() < end:
            time.sleep(0.2)
        self.assertTrue(os.path.exists(started))
        self.assertIn("another join is running", self.run_join("join", "claude/300-joiner-slow")[1])
        if os.name == "nt":
            p.kill()  # (no gentle stop for a process of another console: the hard way, as when the PC goes down)
        else:
            p.send_signal(signal.SIGTERM)
        out = p.communicate()[0].decode("utf-8", "replace")
        self.assertEqual(self.rev(BASE), self.base0)
        if os.name != "nt":
            self.assertIn("JOIN: NO: stopped", out)
            self.clean_everywhere()
        # and the next join finds its way, whatever the last one left
        self.branch("claude/300-done", {"Wuber/UI/Done.lua": "thanks 2\n"})
        self.yes("claude/300-done")
        self.assertNotIn("slow.txt", self.git("ls-tree", "-r", "--name-only", BASE))

    def test_a_base_that_was_moved_meanwhile_is_left_alone(self):
        # (a quick check during which somebody else commits on the base)
        self.put("old.txt", "other\n")
        self.git("checkout", "-q", "--detach")
        self.commit("other")
        self.git("branch", "other")
        self.git("checkout", "-q", BASE)
        self.branch("claude/300-joiner-x", {"tools/quick-check.sh": QUICK.replace("n=0\n", 'n=0; git update-ref refs/heads/claude/300-base refs/heads/other\n')})
        self.git("checkout", "-q", "--detach")
        code, text = self.run_join("join", "claude/300-joiner-x", "--suite-green", "x")
        self.assertEqual(code, 1, text)
        self.assertIn("moved while the tests ran", text)
        self.assertEqual(self.rev(BASE), self.rev("other"))

    def test_a_base_nobody_has_checked_out(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n"})
        self.git("checkout", "-q", "--detach")
        code, text = self.run_join("join", "claude/300-trips")
        self.assertEqual(code, 0, text)
        self.assertEqual(self.git("show", BASE + ":Wuber/UI/Trips.lua"), "one 2\n")

    def test_origin_ahead_and_origin_apart(self):
        o = os.path.join(self.tmp, "origin.git")
        self.git("init", "-q", "--bare", o)
        self.git("remote", "add", "origin", o)
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n"})
        self.put("old.txt", "2\n")
        self.commit("somebody pushed")
        self.git("push", "-q", "origin", BASE)
        self.git("reset", "-q", "--hard", self.base0)
        self.yes("claude/300-trips")
        self.assertEqual(self.git("show", BASE + ":old.txt"), "2\n")
        self.assertIn("different ways", self._apart())

    def _apart(self):
        self.git("reset", "-q", "--hard", self.base0)
        self.put("old.txt", "3\n")
        self.commit("here only")
        self.branch("claude/300-done", {"Wuber/UI/Done.lua": "thanks 2\n"})
        return self.no("claude/300-done", code=2)

    def test_sync_takes_the_base_in_with_its_lists(self):
        self.branch("claude/300-trips", {"Wuber/UI/Trips.lua": "one 2\n", "Wuber/Locales/deDE.lua": PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\nL["T"] = "t"\n'),
                                         "tests/fixtures/test-times.txt": "0.1\ta\n0.2\tb\n0.3\tt\n"})
        self.branch("claude/300-done", {"Wuber/UI/Done.lua": "thanks 2\n", "Wuber/Locales/deDE.lua": PACK.replace('L["B"] = "b"\n', 'L["B"] = "b"\nL["D"] = "d"\n'),
                                        "tests/fixtures/test-times.txt": "0.1\ta\n0.2\tb\n0.3\td\n"})
        self.yes("claude/300-trips")
        self.assertEqual(self.run_join("sync")[0], 2)  # the base itself
        self.git("checkout", "-q", "claude/300-done")
        code, text = self.run_join("sync")
        self.assertEqual(code, 0, text)
        self.assertEqual(self.git("status", "--porcelain").strip(), "")
        pack = read(self.d, "Wuber/Locales/deDE.lua")
        self.assertTrue('L["T"]' in pack and 'L["D"]' in pack)
        self.assertEqual(sorted(l.split("\t")[1] for l in read(self.d, "tests/fixtures/test-times.txt").split("\n") if l), ["a", "b", "d", "t"])
        self.assertIn("nothing new", self.run_join("sync")[1])
        self.git("checkout", "-q", BASE)
        self.yes("claude/300-done")
        self.assertEqual(self.git("config", "--local", "--get-regexp", "^core.attributesfile|^user.name").strip(), "user.name t")

    def test_sync_leaves_a_real_clash_to_the_builder(self):
        for name, n in (("trips", "1"), ("done", "2")):
            self.branch("claude/300-" + name, {"Wuber/UI/%s.lua" % name.capitalize(): "one thanks\n", "Wuber/Locales/deDE.lua": PACK.replace('"a"', '"a%s"' % n)})
        self.yes("claude/300-trips")
        self.git("checkout", "-q", "claude/300-done")
        code, text = self.run_join("sync")
        self.assertEqual(code, 1, text)
        self.assertIn("Wuber/Locales/deDE.lua", text)
        self.assertIn("<<<<<<<", read(self.d, "Wuber/Locales/deDE.lua"))

    def test_generated_files_are_written_on_the_base_only(self):
        code, text = self.run_join("generated")
        self.assertEqual(code, 0, text)
        self.assertEqual(self.git("show", BASE + ":ARCHITECTURE.md"), "map new\n")
        self.assertIn("as they should be", self.run_join("generated")[1])
        self.git("checkout", "-q", "-b", "claude/300-trips")
        self.assertEqual(self.run_join("generated")[0], 2)

    def test_two_sides_of_a_generated_file_do_not_clash(self):
        self.branch("claude/300-joiner-main", {"ARCHITECTURE.md": "map main\n", "old.txt": "2\n"})
        self.run_join("generated")
        self.yes("claude/300-joiner-main")
        self.assertEqual(self.git("show", BASE + ":ARCHITECTURE.md"), "map new\n")


if __name__ == "__main__":
    unittest.main()
