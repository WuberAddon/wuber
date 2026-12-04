"""Tests for tools/pr-gate-check.py.  python tools/test_pr_gate_check.py"""
import importlib.util
import os
import shutil
import subprocess
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("pr_gate_check", os.path.join(HERE, "pr-gate-check.py"))
G = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(G)

FAST = "pr-checks: PASS (fast gate)"
FULL = "pr-checks: PASS (full gate)"
SMALL = "pr-checks: PASS (small change: scrub only)"
TESTS_ONLY = ["tests/ui/new_test.lua"]
ADDON = ["Wuber/UI/Driver/Draw.lua", "tests/ui/new_test.lua"]


def ok(body, files, labels=(), actor="someone"):
    return G.check(body, list(labels), actor, files)[0]


class Line(unittest.TestCase):
    def test_no_line_fails(self):
        self.assertFalse(ok("What changed: a thing.", TESTS_ONLY))

    def test_empty_or_missing_body_fails(self):
        self.assertFalse(ok("", TESTS_ONLY))
        self.assertFalse(ok(None, TESTS_ONLY))

    def test_fast_line_passes_for_tests_only(self):
        self.assertTrue(ok("Text\n" + FAST + "\nmore", TESTS_ONLY))

    def test_full_line_passes_for_addon_change(self):
        self.assertTrue(ok(FULL, ADDON))

    def test_windows_line_endings(self):
        self.assertTrue(ok("Text\r\n" + FULL + "\r\nmore", ADDON))

    def test_fail_line_is_not_a_pass(self):
        self.assertFalse(ok("pr-checks: FAIL (full gate)", ADDON))

    def test_line_must_stand_alone(self):
        self.assertFalse(ok("I did not get " + FULL + " yet", ADDON))


class Scope(unittest.TestCase):
    # the faster release workflow (the maintainer, 4 Dec 2026): the fast gate line is enough for a change under Wuber/;
    # the whole suite runs once per release on the release commit
    def test_fast_line_with_addon_change_passes(self):
        good, why = G.check(FAST, [], "someone", ADDON)
        self.assertTrue(good, why)
        self.assertIn("Wuber/ changed", why)

    def test_fast_line_alone_passes_a_version_bump(self):
        self.assertTrue(ok(FAST, ["Wuber/Core/Base.lua", "Wuber/Wuber.toc"]))

    def test_full_line_beside_fast_line_passes_addon_change(self):
        self.assertTrue(ok(FAST + "\n" + FULL, ADDON))

    def test_docs_only_with_fast_line_passes(self):
        self.assertTrue(ok(FAST, ["docs/notes.md", "AGENTS.md"]))


class Release(unittest.TestCase):
    RUNNING = "release-gate: running on 0123456789abcdef0123456789abcdef01234567 (the local wide suite, 16 shards)"

    def test_release_branch_may_carry_the_running_line(self):
        good, why = G.check(self.RUNNING, [], "someone", ADDON, head="release/2.5.3")
        self.assertTrue(good, why)
        self.assertIn("release", why)

    def test_running_line_on_another_branch_fails(self):
        self.assertFalse(G.check(self.RUNNING, [], "someone", ADDON, head="claude/x")[0])
        self.assertFalse(G.check(self.RUNNING, [], "someone", ADDON, head="release/next")[0])
        self.assertFalse(G.check(self.RUNNING, [], "someone", ADDON)[0])

    def test_running_line_needs_a_commit_and_its_own_line(self):
        self.assertFalse(G.check("release-gate: running on soon", [], "s", ADDON, head="release/2.5.3")[0])
        self.assertFalse(G.check("see " + self.RUNNING, [], "s", ADDON, head="release/2.5.3")[0])

    def test_release_branch_with_the_pass_line_is_judged_as_usual(self):
        self.assertTrue(G.check(FULL + "\nrelease-gate: PASS on 0123456", [], "s", ADDON, head="release/2.5.3")[0])

    def test_main_reads_the_head_branch_from_the_environment(self):
        old = dict(os.environ)
        try:
            os.environ.update(PR_BODY=self.RUNNING, PR_LABELS="", PR_ACTOR="someone", GITHUB_HEAD_REF="release/2.5.3")
            os.environ.pop("PR_HEAD", None)
            self.assertEqual(G.main(["--files", "Wuber/Core/Base.lua"]), 0)
            os.environ["GITHUB_HEAD_REF"] = "claude/x"
            self.assertEqual(G.main(["--files", "Wuber/Core/Base.lua"]), 1)
        finally:
            os.environ.clear()
            os.environ.update(old)


class Small(unittest.TestCase):
    FOLDERS = {"mutation", "ui", "lessons"}
    NOT_AUTO = {"ui", "lib"}

    def small_ok(self, changes, body=SMALL):
        return G.check(body, [], "someone", [p for _, p in changes], changes, self.FOLDERS, self.NOT_AUTO)

    def test_small_line_passes_for_small_files(self):
        good, why = self.small_ok([("M", "docs/a.md"), ("A", "tests/mutation/n_test.lua"), ("M", "lab/WuberLab/Lab.lua"),
                                   ("M", "release/CHANGELOG-2.5.0.md"), ("M", "tools/make_release_zip.py")])
        self.assertTrue(good, why)

    def test_small_line_fails_when_any_file_is_not_small(self):
        for st, p in (("M", "Wuber/Core/Base.lua"), ("M", "tools/pr-checks.sh"), ("M", ".github/workflows/ci.yml"), ("M", "AGENTS.md"),
                      ("M", "tests/mutation/old_test.lua"), ("A", "tests/ui/n_test.lua"), ("A", "tests/new/n_test.lua"),
                      ("D", "docs/a.md"), ("M", "tests/harness.lua"), ("M", "tools/globals-baseline.txt"), ("M", "scrub-check.py")):
            good, why = self.small_ok([("M", "docs/a.md"), (st, p)])
            self.assertFalse(good, p)
            self.assertIn("small change", why)

    def test_small_line_with_files_only_counts_tests_as_changed(self):
        self.assertFalse(ok(SMALL, ["tests/mutation/n_test.lua"]))
        self.assertTrue(ok(SMALL, ["docs/a.md", "README.md"]))

    def test_full_line_beside_small_line_is_judged_as_full(self):
        self.assertTrue(ok(SMALL + "\n" + FULL, ["Wuber/a.lua"]))

    def test_small_line_must_stand_alone_and_be_exact(self):
        self.assertFalse(ok("I think " + SMALL, ["docs/a.md"]))
        self.assertFalse(ok("pr-checks: PASS (small gate)", ["docs/a.md"]))

    def test_old_lines_still_accepted(self):
        self.assertTrue(ok(FAST, TESTS_ONLY))
        self.assertTrue(ok(FULL, ADDON))


LUA = shutil.which("lua5.1") or os.environ.get("WUBER_LUA") or os.environ.get("LUA")


@unittest.skipUnless(LUA and shutil.which(LUA), "needs lua5.1")
class SameRuleAsPrScope(unittest.TestCase):
    """small() here and P.small in tools/pr-scope.lua must agree path by path."""
    CASES = [("M", "docs/a.md"), ("A", "docs/img/x.png"), ("M", "docs/x.lua"), ("M", "README.md"), ("M", "AGENTS.md"), ("M", "CLAUDE.md"),
             ("M", "lab/WuberLab/Lab.lua"), ("M", "release/CHANGELOG.md"), ("M", "release/x.py"), ("M", "release/page.html"),
             ("A", "tests/mutation/n_test.lua"), ("A", "tests/ui/n_test.lua"), ("A", "tests/zzz/n_test.lua"), ("M", "tests/mutation/o_test.lua"),
             ("M", "tests/harness.lua"), ("A", "tests/lib/x.lua"), ("M", "tests/run.lua"), ("M", "Wuber/a.lua"), ("M", ".github/x.yml"),
             ("M", "scrub-check.py"), ("D", "docs/a.md"), ("M", ".gitignore"), ("M", "LICENSE")] + \
            [("M", "tools/" + n) for n in ("pr-checks.sh", "quick-check.sh", "quick-check.ps1", "ci-shard.sh", "suite-par.sh", "suite-guard.sh",
                                          "suite.sh", "cpu-friendly.sh", "check.lua", "forbidden.lua", "taint.lua", "pr-scope.lua",
                                          "pr-gate-check.py", "arch-guard.lua", "unwrap-check.py", "click-ratchet.lua", "quick-select.lua",
                                          "tests-for.lua", "layout-check.lua", "globals-baseline.txt", "i18n/i18n.lua", "preview/x.lua",
                                          "hooks/pre-push", "test_pr_gate_check.py", "make_release_zip.py", "hunt/x.lua", "test_new.py",
                                          "log-digest.py")]

    def test_python_and_lua_agree(self):
        script = ('local P = dofile("tools/pr-scope.lua")\n'
                  'for line in io.lines() do local s, p = line:match("^(%S+)\\t(.*)$")\n'
                  'print((P.small(s, p, { mutation = true, ui = true }, { ui = true })) and "1" or "0") end\n')
        root = os.path.dirname(HERE)
        r = subprocess.run([LUA, "-e", script], input="\n".join("%s\t%s" % c for c in self.CASES) + "\n", capture_output=True,
                           text=True, cwd=root)
        self.assertEqual(r.returncode, 0, r.stderr)
        lua = r.stdout.split()
        for (st, p), l in zip(self.CASES, lua):
            py = G.small(st, p, {"mutation", "ui"}, {"ui"})[0]
            self.assertEqual(py, l == "1", "%s %s: python %s, lua %s" % (st, p, py, l))
        self.assertEqual(len(lua), len(self.CASES))


class Skips(unittest.TestCase):
    def test_dependabot_skipped(self):
        self.assertTrue(ok("", ADDON, actor="dependabot[bot]"))

    def test_no_gate_label_skipped(self):
        self.assertTrue(ok("", ["docs/a.md"], labels=["docs", "no-gate"]))

    def test_other_label_not_skipped(self):
        self.assertFalse(ok("", ["docs/a.md"], labels=["docs"]))


class Cli(unittest.TestCase):
    def run_cli(self, body, files, labels="", actor="someone"):
        env = dict(os.environ, PR_BODY=body, PR_LABELS=labels, PR_ACTOR=actor)
        return subprocess.run([sys.executable, os.path.join(HERE, "pr-gate-check.py"), "--files"] + files,
                              capture_output=True, text=True, env=env)

    def test_exit_codes(self):
        self.assertEqual(self.run_cli(FULL, ["Wuber/a.lua"]).returncode, 0)
        r = self.run_cli("nothing", ["Wuber/a.lua"])
        self.assertEqual(r.returncode, 1)
        self.assertIn("pr-checks", r.stdout)

    def test_labels_from_env(self):
        self.assertEqual(self.run_cli("", ["a.md"], labels="docs,no-gate").returncode, 0)


if __name__ == "__main__":
    unittest.main()
