#!/usr/bin/env python3
"""Tests of the CI overflow wiring (tools/ci-overflow, .github/workflows/ci.yml and checks-heavy.yml).
The point: the overflow runs the IDENTICAL heavy checks, and all-checks never passes a commit whose heavy checks did not
pass here or in a proven overflow run. Standard library only (runs in the hosted "quick" job)."""
import importlib.util
import os
import re
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "ci-overflow"))
import common  # noqa: E402
import decide  # noqa: E402
import route  # noqa: E402
import wait  # noqa: E402

E = "$" + "{{"  # the expression opener, kept out of this file's own text


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as fh:
        return fh.read()


CI = read(".github/workflows/ci.yml")
HEAVY = read(".github/workflows/checks-heavy.yml")
MIRROR = read("tools/ci-overflow/overflow.yml")


def job_block(text, job):
    m = re.search(r"^  " + re.escape(job) + r":\n((?:    .*\n|\s*\n)+)", text, re.M)
    return m.group(1) if m else ""


def with_keys(block):
    m = re.search(r"^    with:\n((?:      .*\n)+)", block, re.M)
    return sorted(re.findall(r"^      ([a-z_]+):", m.group(1), re.M)) if m else []


def jobs_of(text):
    body = text.split("\njobs:\n", 1)[1]
    return re.findall(r"^  ([a-z][a-z0-9-]*):\s*$", body, re.M)


class Identical(unittest.TestCase):
    def test_heavy_jobs_live_only_in_checks_heavy(self):
        ci_steps = "\n".join(l for l in CI.split("\njobs:\n", 1)[1].splitlines() if not l.lstrip().startswith("#"))
        for marker in ("tools/ci-shard.sh", "tools/layout-check.lua", "--languages-only"):
            self.assertNotIn(marker, ci_steps, "a heavy step is back in ci.yml: it must live in checks-heavy.yml only")
            self.assertIn(marker, HEAVY)
        self.assertNotIn("ci-shard", MIRROR)
        self.assertEqual(jobs_of(HEAVY), ["suite", "layout", "layout-extra", "layout-languages"])

    def test_heavy_job_count(self):
        groups = re.search(r"group: \[([0-9, ]+)\]", HEAVY).group(1).split(",")
        windows = re.search(r'window: \[([^\]]+)\]', HEAVY).group(1).split(",")
        sizes = re.search(r'size: \[([^\]]+)\]', HEAVY).group(1).split(",")
        batches = re.findall(r"^          - name: [a-z]$", HEAVY, re.M)
        self.assertEqual(len(groups) + len(windows) * len(sizes) + 1 + len(batches), common.HEAVY_JOBS)

    def test_both_sides_call_the_one_file_with_the_same_inputs(self):
        home = job_block(CI, "heavy")
        away = job_block(MIRROR, "heavy")
        self.assertIn("uses: ./.github/workflows/checks-heavy.yml\n", home)
        self.assertRegex(away, r"uses: WuberAddon/wuber/\.github/workflows/checks-heavy\.yml@main\n")
        declared = sorted(re.findall(r"^      ([a-z_]+):\n        description", HEAVY, re.M))
        self.assertEqual(with_keys(home), declared)
        self.assertEqual(with_keys(away), declared)
        self.assertIn("repository: WuberAddon/wuber\n", away)
        self.assertEqual(common.heavy_ref(MIRROR), "main")

    def test_heavy_reads_no_github_event_facts(self):
        for bad in ("github.event", "github.head_ref", "github.base_ref", "github.sha", "github.ref"):
            self.assertNotIn(bad, HEAVY, "checks-heavy.yml must read %s from its inputs" % bad)
        self.assertEqual(HEAVY.count("ref: " + E + " inputs.sha }}"), 4)
        self.assertEqual(HEAVY.count("expect: " + E + " inputs.sha }}"), 4)

    def test_mirror_has_no_secrets_and_only_dispatch(self):
        self.assertNotRegex(MIRROR, r"secrets[.:]")
        self.assertIn("on:\n  workflow_dispatch:", MIRROR)
        self.assertIn("permissions:\n  contents: read", MIRROR)

    def test_all_checks_needs_everything(self):
        block = job_block(CI, "all-checks")
        self.assertIn("needs: [quick, quick-changed, route, overflow-wait, heavy]", block)
        self.assertIn("python3 tools/ci-overflow/decide.py", block)
        self.assertIn("if: " + E + " !cancelled() }}", block)  # every outcome but a cancel is judged
        self.assertIn("if: " + E + " !cancelled() && needs.quick.result == 'success' && needs.quick.outputs.heavy != 'no' && "
                      "(needs.route.outputs.where != 'garage' || needs.overflow-wait.outputs.result == 'fallback') }}",
                      job_block(CI, "heavy"))

    def test_heavy_starts_only_after_quick(self):
        for job, needs in (("route", "needs: quick"), ("heavy", "needs: [quick, route, overflow-wait]"),
                           ("checks-windows-fallback", "needs: quick")):
            self.assertIn("    " + needs + "\n", job_block(CI, job))
        self.assertIn("if: needs.quick.outputs.heavy != 'no'\n", job_block(CI, "route"))
        self.assertIn("needs: route\n", job_block(CI, "overflow-wait"))

    def test_concurrency_never_cancels_release_runs(self):
        m = re.search(r"^concurrency:\n  group: (.*)\n  cancel-in-progress: (.*)\n", CI, re.M)
        self.assertIsNotNone(m)
        for part in m.groups():
            self.assertIn("!startsWith(github.head_ref, 'release/')", part)
            self.assertIn("github.ref == 'refs/heads/main'", part)
        self.assertIn("|| github.run_id }}", m.group(1))

    def test_normalise_ignores_only_the_ref(self):
        other = MIRROR.replace("checks-heavy.yml@main", "checks-heavy.yml@claude/x")
        self.assertEqual(common.normalise(other), common.normalise(MIRROR))
        self.assertNotEqual(common.normalise(MIRROR.replace("contents: read", "contents: write")), common.normalise(MIRROR))
        self.assertEqual(common.normalise(MIRROR.replace("\n", "\r\n")), common.normalise(MIRROR))


OK = {"EVENT": "pull_request", "QUICK": "success", "QUICK_CHANGED": "success", "HEAVY": "success",
      "WHERE": "home", "WAIT": "skipped", "REMOTE": ""}


class Decide(unittest.TestCase):
    def check(self, ok, **kv):
        env = dict(OK, **kv)
        self.assertEqual(decide.problems(env) == [], ok, env)

    def test_home(self):
        self.check(True)
        self.check(False, HEAVY="failure")
        self.check(False, HEAVY="cancelled")
        self.check(False, QUICK="failure")
        self.check(False, QUICK_CHANGED="skipped")
        self.check(True, EVENT="push", QUICK_CHANGED="skipped")

    def test_docs_only(self):
        self.check(True, HEAVY="skipped", HEAVY_NEEDED="no", WHERE="", WAIT="skipped")
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="yes", WHERE="", WAIT="skipped")
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="", WHERE="", WAIT="skipped")  # quick red before its scope step
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="no", WHERE="", WAIT="skipped", QUICK="failure")
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="no", WHERE="", WAIT="skipped", EVENT="push", QUICK_CHANGED="skipped")

    def test_overflow(self):
        self.check(True, HEAVY="skipped", WHERE="garage", WAIT="success", REMOTE="success")
        self.check(False, HEAVY="skipped", WHERE="garage", WAIT="failure", REMOTE="failure")
        self.check(False, HEAVY="skipped", WHERE="garage", WAIT="success", REMOTE="fallback")
        self.check(False, HEAVY="skipped", WHERE="garage", WAIT="cancelled", REMOTE="")
        self.check(False, HEAVY="skipped", WHERE="home", WAIT="success", REMOTE="success")
        self.check(False, HEAVY="skipped", WHERE="", WAIT="skipped", REMOTE="")
        self.check(True, HEAVY="success", WHERE="garage", WAIT="success", REMOTE="fallback")
        self.check(False, HEAVY="failure", WHERE="garage", WAIT="success", REMOTE="fallback")


class ReleasePath(unittest.TestCase):
    """A release pull request's path never changes: every job, all on our own runners."""

    def test_route_stays_home(self):
        for mode in ("on", "always"):
            self.assertEqual(route.static_reason(dict(BASE, CI_OVERFLOW=mode, HEAD_REF="release/2.7.0")),
                             "release pull request")

    def test_scope_rules_answer_run_everything(self):
        spec = importlib.util.spec_from_file_location("ci_scope", os.path.join(ROOT, "tools", "ci-scope.py"))
        scope = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(scope)
        self.assertEqual(scope.decide("pull_request", "release/2.7.0")[:2], (True, True))
        self.assertIn("release/*) echo \"run=yes\"", HEAVY)
        self.assertEqual(HEAVY.count("HEAD_REF: " + E + " inputs.head_ref }}"), 3)

    def test_skipped_heavy_fails_a_release(self):
        for kv in ({"HEAVY_NEEDED": "no", "WHERE": ""},
                   {"HEAVY_NEEDED": "yes", "WHERE": "garage", "WAIT": "success", "REMOTE": "success"}):
            env = dict(OK, HEAVY="skipped", HEAD_REF="release/2.7.0", **kv)
            self.assertNotEqual(decide.problems(env), [], env)


BASE = {"CI_OVERFLOW": "on", "EVENT": "pull_request", "REPO": "WuberAddon/wuber", "HEAD_REPO": "WuberAddon/wuber",
        "HEAD_REF": "claude/x", "BASE_REF": "main", "REF": "refs/pull/1/merge", "OVERFLOW_TOKEN": "t"}


class Route(unittest.TestCase):
    def test_switch_and_static_cases(self):
        self.assertIsNone(route.static_reason(BASE))
        self.assertIsNone(route.static_reason(dict(BASE, CI_OVERFLOW="always")))
        for kv in ({"CI_OVERFLOW": ""}, {"CI_OVERFLOW": "off"}, {"CI_OVERFLOW": "yes"},
                   {"HEAD_REPO": "someone/wuber"}, {"OVERFLOW_TOKEN": ""}, {"HEAD_REF": "release/2.7.0"}, {"BASE_REF": "release/2.7.0"},
                   {"EVENT": "schedule"}, {"EVENT": "workflow_dispatch"},
                   {"EVENT": "push", "REF": "refs/heads/claude/look-260"}):
            self.assertIsNotNone(route.static_reason(dict(BASE, **kv)), kv)
        self.assertIsNone(route.static_reason(dict(BASE, EVENT="push", REF="refs/heads/main")))

    def test_busy(self):
        self.assertFalse(route.busy(40, 0, 0))
        self.assertFalse(route.busy(40, 0, 7))
        self.assertTrue(route.busy(40, 0, 8))
        self.assertTrue(route.busy(40, 1, 0))

    def test_overflow_reasons(self):
        self.assertIsNone(route.overflow_reason(MIRROR, "b1", "b1", 0, 2))
        self.assertIsNotNone(route.overflow_reason(None, "b1", "b1", 0, 2))
        self.assertIsNotNone(route.overflow_reason(MIRROR + "# x\n", "b1", "b1", 0, 2))
        self.assertIsNotNone(route.overflow_reason(MIRROR, "b2", "b1", 0, 2))
        self.assertIsNotNone(route.overflow_reason(MIRROR, "b1", "b1", 2, 2))

    def test_switch_off_needs_no_network(self):
        out = tempfile.NamedTemporaryFile("w", delete=False)
        out.close()
        try:
            self.assertEqual(route.main(dict(BASE, CI_OVERFLOW="off", GITHUB_OUTPUT=out.name)), 0)
            with open(out.name, encoding="utf-8") as fh:
                self.assertEqual(fh.read(), "where=home\n")
        finally:
            os.unlink(out.name)


RUN = {"repository": {"full_name": common.OVERFLOW_REPO}, "path": common.OVERFLOW_FILE,
       "event": "workflow_dispatch", "head_branch": "main"}


class Wait(unittest.TestCase):
    def test_proof(self):
        self.assertIsNone(wait.proof_problem(RUN, MIRROR, "b1", "b1"))
        for kv in ({"repository": {"full_name": "someone/else"}}, {"path": ".github/workflows/other.yml"},
                   {"event": "push"}, {"head_branch": "evil"}):
            self.assertIsNotNone(wait.proof_problem(dict(RUN, **kv), MIRROR, "b1", "b1"), kv)
        self.assertIsNotNone(wait.proof_problem(RUN, MIRROR.replace("contents: read", "contents: write"), "b1", "b1"))
        self.assertIsNotNone(wait.proof_problem(RUN, None, "b1", "b1"))
        self.assertIsNotNone(wait.proof_problem(RUN, MIRROR, None, "b1"))
        self.assertIsNotNone(wait.proof_problem(RUN, MIRROR, "b2", "b1"))

    def test_jobs(self):
        green = [{"name": "heavy / j%d" % i, "conclusion": "success"} for i in range(common.HEAVY_JOBS)]
        self.assertIsNone(wait.jobs_problem(green))
        self.assertIsNotNone(wait.jobs_problem(green[:-1]))
        self.assertIsNotNone(wait.jobs_problem(green[:-1] + [{"name": "heavy / x", "conclusion": "skipped"}]))

    def test_inputs_match_the_overflow_workflow(self):
        declared = sorted(re.findall(r"^      ([a-z_]+):\n", MIRROR.split("inputs:", 1)[1].split("permissions:", 1)[0], re.M))
        env = dict(BASE, REPO="WuberAddon/wuber", RUN_ID="1", RUN_ATTEMPT="1", SHA="a" * 40, PR_HEAD="b" * 40)
        self.assertEqual(sorted(route.dispatch_inputs(env)), declared)

    def test_title(self):
        self.assertEqual(common.title("WuberAddon/wuber", 5, 2, "abc"), "WuberAddon/wuber run 5.2 abc")


if __name__ == "__main__":
    unittest.main(verbosity=1)
