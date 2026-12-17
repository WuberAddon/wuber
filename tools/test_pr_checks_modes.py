"""Tests for the gate modes of tools/pr-checks.sh (--plan runs nothing) and the lines it prints.  python tools/test_pr_checks_modes.py"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SH = os.path.join(HERE, "pr-checks.sh")
LUA = shutil.which("lua5.1") or shutil.which("lua") or os.environ.get("WUBER_LUA") or os.environ.get("LUA")


def git(cwd, *a):
    subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=" + "t" + chr(64) + "localhost"] + list(a), cwd=cwd, check=True,
                   capture_output=True)


def put(root, rel, text="x\n"):
    p = os.path.join(root, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", newline="\n") as f:
        f.write(text)


@unittest.skipUnless(LUA, "needs lua5.1")
class Modes(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        r = cls.tmp
        for n in ("pr-checks.sh", "cpu-friendly.sh", "pr-scope.lua"):
            shutil.copy(os.path.join(HERE, n), _mk(r, n))
        put(r, "tests/run.lua", "local NOT_AUTO = {\n}\n")
        put(r, "tests/ui/old_test.lua")
        put(r, "Wuber/Core/Base.lua")
        put(r, "README.md")
        git(r, "init", "-q", "-b", "main")
        git(r, "add", "-A")
        git(r, "commit", "-qm", "base")
        git(r, "checkout", "-qb", "work")

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def reset(self):
        git(self.tmp, "reset", "-q", "--hard", "main")
        git(self.tmp, "clean", "-qfd", "-e", "tools")

    def plan(self, *extra):
        env = dict(os.environ, LUA=LUA)
        r = subprocess.run(["bash", "tools/pr-checks.sh", ".", "--base", "main", "--plan"] + list(extra), cwd=self.tmp,
                           capture_output=True, text=True, env=env)
        return r.returncode, r.stdout

    def commit(self, rel):
        put(self.tmp, rel, "changed\n")
        git(self.tmp, "add", "-A")
        git(self.tmp, "commit", "-qm", "c")

    def test_the_default_is_the_light_gate_no_layout_no_languages_no_whole_suite(self):
        for rel in ("Wuber/Core/Base.lua", "tests/ui/old_test.lua", "tools/quick-check.sh", "AGENTS.md"):
            self.reset()
            self.commit(rel)
            code, out = self.plan()
            self.assertEqual(code, 0, rel + out)
            self.assertIn("plan mode=light suite=", out, rel)
            self.assertIn("layout=none", out, rel)
            self.assertIn("plan languages=skip", out, rel)
            self.assertNotIn("suite=whole", out, rel)

    def test_layout_none_stays_light_and_asking_for_more_leaves_it(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        self.assertIn("plan mode=light", self.plan("--layout", "none")[1])
        for extra in (("--layout", "auto"), ("--layout", "full"), ("--layout", "quick"), ("--mode", "fast"), ("--mode", "full"),
                      ("--suite",), ("--wide",)):
            self.assertNotIn("mode=light", self.plan(*extra)[1], extra)

    def test_mode_fast_is_the_old_fast_gate_with_changed_file_tests_and_changed_screens(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        code, out = self.plan("--mode", "fast")
        self.assertEqual(code, 0, out)
        self.assertIn("plan mode=fast suite=changed-files layout=changed", out)

    def test_mode_full_keeps_the_light_full_gate_with_the_whole_layout_check(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        self.assertIn("plan mode=full suite=changed-files layout=full", self.plan("--mode", "full")[1])

    def test_mode_fast_on_changed_code_is_the_fast_gate_not_refused(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        code, out = self.plan("--mode", "fast")
        self.assertEqual(code, 0, out)
        self.assertIn("plan mode=fast suite=changed-files", out)

    def test_suite_flag_restores_the_whole_suite(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        for flag in ("--suite", "--full-suite"):
            code, out = self.plan(flag)
            self.assertEqual(code, 0, out)
            self.assertIn("plan mode=full suite=whole", out)

    def test_transcript_run_means_whole_suite(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        code, out = self.plan("--baseline", "x.txt")
        self.assertIn("suite=whole", out)

    def test_tests_only_is_small_and_fast_on_request(self):
        self.reset()
        self.commit("tests/ui/new_test.lua")
        code, out = self.plan()
        self.assertIn("plan mode=small suite=none layout=none", out)
        self.assertIn("plan mode=fast suite=new-tests layout=none", self.plan("--mode", "fast")[1])

    def test_docs_and_plain_tools_are_small(self):
        self.reset()
        self.commit("docs/guide.md")
        self.commit("tools/helper.py")
        self.assertIn("plan mode=small suite=none layout=none", self.plan()[1])

    def test_a_small_change_with_a_test_file_runs_the_click_ratchet_and_docs_do_not(self):
        env = dict(os.environ, LUA=LUA, PYTHON=sys.executable.replace("\\", "/"))
        env.pop("WUBER_PRIVATE_PATTERNS", None)
        for rel, want in (("tests/ui/new_test.lua", 1), ("docs/guide.md", 0)):
            self.reset()
            put(self.tmp, "tools/click-ratchet.lua", 'print("tests/ui/new_test.lua: 1 direct click") os.exit(1)\n')
            put(self.tmp, "scrub-check.py", "")
            git(self.tmp, "add", "-A")
            git(self.tmp, "commit", "-qm", "stubs")
            git(self.tmp, "branch", "-f", "stubs")
            self.commit(rel)
            r = subprocess.run(["bash", "tools/pr-checks.sh", ".", "--base", "stubs"], cwd=self.tmp, capture_output=True, text=True, env=env)
            self.assertEqual(r.returncode, want, rel + r.stdout + r.stderr)
            self.assertIn("mode=small", r.stdout)
            self.assertEqual("ratchet=FAIL" in r.stdout, want == 1, r.stdout)

    def test_gate_machinery_is_never_small(self):
        for rel in ("tools/quick-check.sh", "tools/check.lua", "AGENTS.md", "Wuber/Core/Base.lua"):
            self.reset()
            self.commit(rel)
            self.assertNotIn("mode=small", self.plan()[1], rel)
            code, out = self.plan("--mode", "small")
            self.assertEqual(code, 2, rel + out)
            self.assertIn("REFUSED --mode small", out)

    def test_small_plus_mode_full_is_full(self):
        self.reset()
        self.commit("docs/guide.md")
        self.assertIn("plan mode=full", self.plan("--mode", "full")[1])

    def test_layout_runs_when_wuber_changed_and_is_asked_for(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        self.assertIn("layout=changed", self.plan("--layout", "auto")[1])
        self.assertIn("layout=full", self.plan("--suite")[1])

    def test_edited_test_is_the_light_gate_with_changed_file_tests(self):
        self.reset()
        self.commit("tests/ui/old_test.lua")
        self.assertIn("plan mode=light suite=changed-files layout=none", self.plan()[1])

    def test_wide_flag_means_whole_suite_at_16(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        code, out = self.plan("--wide")
        self.assertEqual(code, 0, out)
        self.assertIn("plan mode=full suite=whole layout=full wide=16", out)
        self.assertIn("wide=8", self.plan("--wide", "--shards", "8")[1])

    def test_wide_shard_count_is_kept_between_1_and_16(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        self.assertIn("wide=16", self.plan("--wide", "--shards", "40")[1])

    def test_only_the_wide_flag_means_wide(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        for extra in ((), ("--shards", "8"), ("--suite",), ("--suite", "--shards", "4"), ("--suite", "--shards", "16"),
                      ("--full-suite", "--shards", "12")):
            code, out = self.plan(*extra)
            self.assertEqual(code, 0, out)
            self.assertNotIn("wide=", out)
        self.assertIn("plan mode=full suite=whole layout=full\n", self.plan("--suite", "--shards", "16")[1])

    def test_suite_with_16_shards_while_the_game_runs_still_uses_2(self):
        self.reset()
        self.commit("tools/x.sh")
        fake = os.path.join(self.tmp, "fakelua.sh")
        with open(fake, "w", newline="\n") as f:
            f.write('#!/bin/bash\nif [ "$1" = tools/pr-scope.lua ]; then exec "%s" "$@"; fi\n'
                    'echo "$*" >> "%s"\necho "5 passed, 0 failed, 0 pending, 0 skipped"\nexit 0\n'
                    % (LUA.replace("\\", "/"), os.path.join(self.tmp, "calls.txt").replace("\\", "/")))
        put(self.tmp, "tools/suite-par.sh", 'for i in $(seq 1 "$2"); do "$WUBER_LUA" tests/run.lua --shard "$i/$2"; done\n'
            'echo "5 passed, 0 failed, 0 pending, 0 skipped"\n')
        env = dict(os.environ, LUA=LUA, WUBER_LUA=fake.replace("\\", "/"), WUBER_WOW_RUNNING="1", WUBER_CORES="32")
        env.pop("WUBER_SUITE_LOCK", None)
        try:
            r = subprocess.run(["bash", "tools/pr-checks.sh", ".", "--base", "main", "--suite", "--shards", "16", "--layout", "none"],
                               cwd=self.tmp, capture_output=True, text=True, env=env)
        finally:
            os.remove(os.path.join(self.tmp, "tools", "suite-par.sh"))  # untracked in tools/, which reset() keeps
        self.assertNotIn("REFUSED", r.stdout)
        self.assertNotIn("wide suite", r.stdout)
        self.assertIn("Wow.exe running: at most 2 shards", r.stdout)
        with open(os.path.join(self.tmp, "calls.txt")) as f:
            calls = f.read()
        os.remove(os.path.join(self.tmp, "calls.txt"))
        self.assertIn("--shard 2/2", calls)
        self.assertNotIn("--shard 3/", calls)

    def test_wide_on_a_tests_only_branch_is_the_full_gate(self):
        self.reset()
        self.commit("tests/ui/new_test.lua")
        self.assertIn("plan mode=full suite=whole", self.plan("--wide")[1])

    def test_wide_needs_the_suite_lock(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        env = dict(os.environ, LUA=LUA)
        env.pop("WUBER_SUITE_LOCK", None)
        r = subprocess.run(["bash", "tools/pr-checks.sh", ".", "--base", "main", "--wide"], cwd=self.tmp, capture_output=True, text=True, env=env)
        self.assertEqual(r.returncode, 2, r.stdout)
        self.assertIn("REFUSED wide mode (16 shards): set WUBER_SUITE_LOCK", r.stdout)


@unittest.skipUnless(LUA, "needs lua5.1")
class NoPlain(unittest.TestCase):
    """The gate runs for real with a fake quick-check.sh that records its arguments (and a fake Lua and suite)."""
    setUpClass = classmethod(Modes.setUpClass.__func__)
    tearDownClass = classmethod(Modes.tearDownClass.__func__)
    reset = Modes.reset
    commit = Modes.commit

    def gate(self, changed, *extra, **over):
        # the guard file is there but is not one of the branch's changes (an untracked tests/surface* file would be)
        put(self.tmp, ".git/info/exclude", "tests/surface-guard.lua\nscrub-check.py\n")
        put(self.tmp, "scrub-check.py", "")  # a scrub check that finds nothing
        self.reset()
        self.commit(changed)
        calls = os.path.join(self.tmp, "tools", "qc-calls.txt")
        fake = os.path.join(self.tmp, "tools", "fakelua.sh")
        put(self.tmp, "tools/fakelua.sh", '#!/bin/bash\n[ "$1" = tools/pr-scope.lua ] && exec "%s" "$@"\nexit 0\n' % LUA.replace("\\", "/"))
        put(self.tmp, "tools/quick-check.sh", 'echo "$* QC_JOBS=$QC_JOBS" >> tools/qc-calls.txt\n')
        put(self.tmp, "tools/suite-par.sh", 'echo "5 passed, 0 failed, 0 pending, 0 skipped"\n')
        put(self.tmp, "tests/surface-guard.lua")
        env = dict(os.environ, LUA=LUA, WUBER_LUA=fake.replace("\\", "/"), WUBER_WOW_RUNNING="0", WUBER_SUITE_LOCK="1",
                   WUBER_CORES="16", WUBER_SUITE_BUSY="0")
        env.update(over)
        env.pop("QC_SURFACE", None)
        env.pop("WUBER_PRIVATE_PATTERNS", None)
        try:
            r = subprocess.run(["bash", "tools/pr-checks.sh", ".", "--base", "main", "--layout", "none"] + list(extra),
                               cwd=self.tmp, capture_output=True, text=True, env=env)
            ran = ""
            if os.path.exists(calls):
                with open(calls) as f:
                    ran = f.read()
        finally:
            # untracked in tools/, which reset() keeps
            for p in (calls, fake, os.path.join(self.tmp, "tools", "quick-check.sh"), os.path.join(self.tmp, "tools", "suite-par.sh")):
                if os.path.exists(p):
                    os.remove(p)
        self.assertNotIn("REFUSED", r.stdout)
        return ran, r.stdout

    def test_light_gate_runs_the_changed_file_tests_by_the_shard_rules_and_its_pass_line_is_accepted(self):
        ran, out = self.gate("Wuber/Core/Base.lua")
        self.assertIn("--no-map", ran, out)
        self.assertIn("QC_JOBS=8", ran, out)
        self.assertIn("QC_JOBS=4", self.gate("Wuber/Core/Base.lua", WUBER_SUITE_BUSY="1")[0])
        self.assertIn("QC_JOBS=2", self.gate("Wuber/Core/Base.lua", WUBER_WOW_RUNNING="1")[0])
        self.assertIn("pr-checks: PASS (light gate)", out)
        last = out.strip().splitlines()[-1]
        self.assertTrue(last.startswith("pr-checks: mode=light "), out)
        self.assertIn("layout=- languages=-", last)
        self.assertIn("=> PASS", last)
        g = _gate_check()
        self.assertTrue(g.LIGHT_LINE.search(last), last)

    def test_mode_fast_still_uses_the_coverage_map(self):
        ran, out = self.gate("Wuber/Core/Base.lua", "--mode", "fast")
        self.assertIn("--since", ran, out)
        self.assertNotIn("--no-map", ran, out)
        self.assertNotIn("QC_JOBS=2", ran, out)

    def test_changed_code_passes_no_plain_and_says_so(self):
        ran, out = self.gate("Wuber/Core/Base.lua")
        self.assertIn("--since", ran, out)
        self.assertIn("--no-plain", ran, out)
        self.assertEqual(out.count("quick-check --no-plain: each picked test runs once"), 1, out)

    def test_suite_and_wide_never_pass_no_plain(self):
        for flag in ("--suite", "--full-suite", "--wide"):
            ran, out = self.gate("Wuber/Core/Base.lua", flag)
            self.assertNotIn("--no-plain", ran, flag + out)
            self.assertNotIn("--no-plain", out, flag)

    def test_without_a_surface_group_the_picked_tests_still_run_plain(self):
        ran, out = self.gate("tools/x.sh")
        self.assertIn("--since", ran, out)
        self.assertNotIn("--no-plain", ran, out)


def _gate_check():
    import importlib.util
    spec = importlib.util.spec_from_file_location("g", os.path.join(HERE, "pr-gate-check.py"))
    g = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(g)
    return g


class Printed(unittest.TestCase):
    def test_script_prints_the_gate_lines_and_meaning(self):
        with open(SH, encoding="utf-8") as fh:
            src = fh.read()
        self.assertIn('echo "pr-checks: PASS ($gate gate${last:+, since last pass $last})"', src)
        self.assertIn('echo "pr-checks: PASS (small change: scrub only)"', src)
        self.assertIn("hosted full suite is the required check", src)
        self.assertIn("--full-suite", src)

    def test_gate_check_still_accepts_both_lines_with_the_meaning_text(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location("g", os.path.join(HERE, "pr-gate-check.py"))
        g = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(g)
        meaning = "pr-checks: the full gate here means the cheap local checks plus the changed-file tests passed"
        self.assertTrue(g.check("pr-checks: PASS (full gate)\n" + meaning, [], "a", ["Wuber/a.lua"])[0])
        self.assertTrue(g.check("pr-checks: PASS (fast gate)", [], "a", ["tests/ui/a_test.lua"])[0])
        self.assertTrue(g.check("pr-checks: PASS (fast gate)", [], "a", ["Wuber/a.lua"])[0])
        self.assertIsNone(g.LINE.search(meaning), "the meaning text is not read as a gate line")


def _mk(r, n):
    os.makedirs(os.path.join(r, "tools"), exist_ok=True)
    return os.path.join(r, "tools", n)


if __name__ == "__main__":
    unittest.main()
