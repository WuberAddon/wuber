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

    def test_addon_change_is_full_mode_with_changed_file_tests_only(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        code, out = self.plan()
        self.assertEqual(code, 0, out)
        self.assertIn("plan mode=full suite=changed-files", out)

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

    def test_tests_only_stays_fast(self):
        self.reset()
        self.commit("tests/ui/new_test.lua")
        code, out = self.plan()
        self.assertIn("plan mode=fast suite=new-tests layout=none", out)

    def test_layout_runs_when_wuber_changed(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        self.assertIn("layout=full", self.plan()[1])

    def test_edited_test_is_full_mode_light(self):
        self.reset()
        self.commit("tests/ui/old_test.lua")
        self.assertIn("plan mode=full suite=changed-files", self.plan()[1])

    def test_wide_flag_means_whole_suite_at_16(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        code, out = self.plan("--wide")
        self.assertEqual(code, 0, out)
        self.assertIn("plan mode=full suite=whole layout=full wide=16", out)
        self.assertIn("wide=8", self.plan("--wide", "--shards", "8")[1])

    def test_suite_with_more_than_4_shards_is_wide(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        self.assertIn("suite=whole layout=full wide=12", self.plan("--suite", "--shards", "12")[1])
        self.assertIn("wide=16", self.plan("--suite", "--shards", "40")[1])

    def test_default_mode_stays_at_4_shards(self):
        self.reset()
        self.commit("Wuber/Core/Base.lua")
        code, out = self.plan("--shards", "8")
        self.assertIn("needs --wide or --suite", out)
        self.assertNotIn("wide=", out)
        self.assertNotIn("wide=", self.plan("--suite")[1])
        self.assertNotIn("wide=", self.plan("--suite", "--shards", "4")[1])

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


class Printed(unittest.TestCase):
    def test_script_prints_the_gate_lines_and_meaning(self):
        with open(SH, encoding="utf-8") as fh:
            src = fh.read()
        self.assertIn('echo "pr-checks: PASS ($smode gate)"', src)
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
        self.assertFalse(g.check(meaning, [], "a", ["Wuber/a.lua"])[0])


def _mk(r, n):
    os.makedirs(os.path.join(r, "tools"), exist_ok=True)
    return os.path.join(r, "tools", n)


if __name__ == "__main__":
    unittest.main()
