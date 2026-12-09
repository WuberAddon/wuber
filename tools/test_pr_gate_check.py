"""Tests for tools/pr-gate-check.py.  python tools/test_pr_gate_check.py"""
import contextlib
import importlib.util
import io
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
    def test_no_line_passes_and_recomputes_scope(self):
        good, why = G.check("What changed: a thing.", [], "someone", TESTS_ONLY)
        self.assertTrue(good, why)
        self.assertTrue(why.startswith("ok:"), why)
        good_addon, why_addon = G.check("What changed: a thing.", [], "someone", ADDON)
        self.assertTrue(good_addon, why_addon)
        self.assertIn("Wuber/ changed", why_addon)
        good_small, why_small = G.check("What changed: a thing.", [], "someone", ["docs/a.md"])
        self.assertTrue(good_small, why_small)
        self.assertIn("small change", why_small)

    def test_empty_or_missing_body_passes(self):
        self.assertTrue(ok("", TESTS_ONLY))
        self.assertTrue(ok(None, TESTS_ONLY))

    def test_fast_line_passes_for_tests_only(self):
        self.assertTrue(ok("Text\n" + FAST + "\nmore", TESTS_ONLY))

    def test_full_line_passes_for_addon_change(self):
        self.assertTrue(ok(FULL, ADDON))

    def test_hosted_line_passes_with_or_without_run_id(self):
        self.assertTrue(ok("pr-checks: PASS (hosted gate)", ADDON))
        self.assertTrue(ok("pr-checks: PASS (hosted gate, run 123456)", ADDON))

    def test_since_last_pass_line_is_a_fast_gate_line(self):
        line = "pr-checks: PASS (fast gate, since last pass 0123abc)"
        self.assertEqual([a for a, _ in G.LINE.findall(line)], ["fast"])
        self.assertTrue(ok(line, ADDON))

    def test_windows_line_endings(self):
        self.assertTrue(ok("Text\r\n" + FULL + "\r\nmore", ADDON))

    def test_fail_line_recomputes_scope(self):
        good, why = G.check("pr-checks: FAIL (full gate)", [], "someone", ADDON)
        self.assertTrue(good, why)
        self.assertIn("fast gate", why)


class Light(unittest.TestCase):
    SUMMARY = "pr-checks: mode=light check=ok suite=quick transcript=- layout=- languages=- scrub=0/0 => PASS in 0m41s"

    def test_the_light_summary_line_and_the_light_pass_line_are_gate_lines(self):
        for line in (self.SUMMARY, "pr-checks: PASS (light gate)", "pr-checks: PASS (light gate, since last pass 0123abc)"):
            good, why = G.check("Text\r\n" + line + "\r\nmore", [], "someone", ADDON)
            self.assertTrue(good, why)
            self.assertIn("light gate", why, line)

    def test_a_failed_light_run_is_not_a_light_gate_line(self):
        self.assertIsNone(G.LIGHT_LINE.search(self.SUMMARY.replace("=> PASS", "=> FAIL")))

    def test_old_lines_are_still_read(self):
        for line, word in ((FAST, "fast gate"), (FULL, "full gate")):
            self.assertIn(word, G.check(line, [], "someone", ADDON)[1])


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

    def test_running_line_on_another_branch_recomputes_scope(self):
        good, why = G.check(self.RUNNING, [], "someone", ADDON, head="claude/x")
        self.assertTrue(good, why)
        self.assertIn("Wuber/ changed", why)

    def test_release_branch_with_the_pass_line_is_judged_as_usual(self):
        self.assertTrue(G.check(FULL + "\nrelease-gate: PASS on 0123456", [], "s", ADDON, head="release/2.5.3")[0])

    def test_main_reads_the_head_branch_from_the_environment(self):
        old = dict(os.environ)
        try:
            os.environ.update(PR_BODY=self.RUNNING, PR_LABELS="", PR_ACTOR="someone", GITHUB_HEAD_REF="release/2.5.3")
            os.environ.pop("PR_HEAD", None)
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc = G.main(["--files", "Wuber/Core/Base.lua"])
            self.assertEqual(rc, 0)
            self.assertIn("release pull request", buf.getvalue())
            os.environ["GITHUB_HEAD_REF"] = "claude/x"
            buf2 = io.StringIO()
            with contextlib.redirect_stdout(buf2):
                rc2 = G.main(["--files", "Wuber/Core/Base.lua"])
            self.assertEqual(rc2, 0)
            self.assertNotIn("release pull request", buf2.getvalue())
            self.assertIn("Wuber/ changed", buf2.getvalue())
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
        # inline or mistyped small line is ignored and scope is recomputed
        self.assertTrue(ok("I think " + SMALL, ["docs/a.md"]))
        self.assertTrue(ok("pr-checks: PASS (small gate)", ["docs/a.md"]))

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

    def test_other_label_recomputes_scope(self):
        self.assertTrue(ok("", ["docs/a.md"], labels=["docs"]))


class Cli(unittest.TestCase):
    def run_cli(self, body, files, labels="", actor="someone"):
        env = dict(os.environ, PR_BODY=body, PR_LABELS=labels, PR_ACTOR=actor)
        return subprocess.run([sys.executable, os.path.join(HERE, "pr-gate-check.py"), "--files"] + files,
                              capture_output=True, text=True, env=env)

    def test_exit_codes(self):
        self.assertEqual(self.run_cli(FULL, ["Wuber/a.lua"]).returncode, 0)
        r = self.run_cli("nothing", ["Wuber/a.lua"])
        self.assertEqual(r.returncode, 0)
        self.assertIn("ok:", r.stdout)
        r_bad_small = self.run_cli(SMALL, ["Wuber/a.lua"])
        self.assertEqual(r_bad_small.returncode, 1)
        self.assertIn("small change", r_bad_small.stdout)

    def test_labels_from_env(self):
        self.assertEqual(self.run_cli("", ["a.md"], labels="docs,no-gate").returncode, 0)


if __name__ == "__main__":
    unittest.main()
