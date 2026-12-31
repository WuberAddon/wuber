#!/usr/bin/env python3
"""Tests of the CI overflow wiring (tools/ci-overflow, .github/workflows/ci.yml and checks-heavy.yml).
The point: the overflow runs the IDENTICAL heavy checks, and all-checks never passes a commit whose heavy checks did not
pass here or in a proven overflow run. Standard library only (runs in the hosted "quick" job)."""
import importlib.util
import json
import os
import re
import sys
import tempfile
import unittest
import urllib.error
from unittest import mock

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
MIRROR = read("tools/ci-overflow/split.yml")


def job_block(text, job):
    m = re.search(r"^  " + re.escape(job) + r":\n((?:    .*\n|\s*\n)+)", text, re.M)
    return m.group(1) if m else ""


def with_keys(block):
    m = re.search(r"^    with:\n((?:      .*\n)+)", block, re.M)
    return sorted(re.findall(r"^      ([a-z_]+):", m.group(1), re.M)) if m else []


def shares(part):
    """The jobs checks-heavy.yml runs for inputs.part, read from its matrices and the layout-extra condition."""
    found = re.findall(r"(group|include|batch): \$\{\{ fromJSON\((?:inputs\.layout == 'leaned' && '[^']*' \|\| )?inputs\.part == 'home' && '([^']*)' \|\| "
                       r"inputs\.part == 'overflow' && '([^']*)' \|\| '([^']*)'\) \}\}", HEAVY)
    assert [k for k, *_ in found] == ["group", "include", "batch"], found
    index = {"home": 0, "overflow": 1, "all": 2}[part]
    out = [(key, json.dumps(v, sort_keys=True)) for key, *values in found for v in json.loads(values[index])]
    if part != "home":
        out.append(("extra", ""))
    return out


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

    def test_heavy_job_count_and_shares(self):
        every, home, away = shares("all"), shares("home"), shares("overflow")
        self.assertEqual(len(every), common.HEAVY_JOBS)
        self.assertEqual(len(set(every)), len(every))
        self.assertEqual(len(away), common.OVERFLOW_JOBS)
        self.assertEqual(sorted(home + away), sorted(every), "every job is in exactly one share")
        self.assertEqual([v for k, v in every if k == "group"], [str(g) for g in range(1, 15)])
        self.assertIn("    if: inputs.part != 'home' ", job_block(HEAVY, "layout-extra"))
        self.assertIn("      part:\n        description", HEAVY)
        self.assertIn("        default: all\n", HEAVY)

    def test_both_sides_call_the_one_file_with_the_same_inputs(self):
        home = job_block(CI, "heavy")
        again = job_block(CI, "fallback")
        away = job_block(MIRROR, "heavy")
        for block in (home, again):
            self.assertIn("uses: ./.github/workflows/checks-heavy.yml\n", block)
        self.assertIn("needs.route.outputs.where == 'garage' && 'home' || 'all' }}", home)
        self.assertIn("      part: overflow\n", again)
        self.assertIn("      part: overflow\n", away)
        # (a release leans on the layout jobs of an earlier push only at home: the overflow never hears of it, and its default is "run")
        own = [k for k in with_keys(home) if k != "layout"]
        self.assertEqual(with_keys(again), own)
        self.assertRegex(HEAVY, r"      layout:\n        description: .*\n        type: string\n        default: run\n")
        self.assertRegex(away, r"uses: WuberAddon/wuber/\.github/workflows/checks-heavy\.yml@main\n")
        declared = sorted(re.findall(r"^      ([a-z_]+):\n        description", HEAVY, re.M))
        self.assertEqual(with_keys(home), declared)
        self.assertEqual(with_keys(away), own)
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
        self.assertIn("needs: [quick, quick-changed, route, overflow-wait, heavy, fallback, reuse]", block)
        self.assertIn("python3 tools/ci-overflow/decide.py", block)
        self.assertIn("if: " + E + " !cancelled() }}", block)  # every outcome but a cancel is judged
        for name in ("HEAVY", "FALLBACK", "WHERE", "WAIT", "REMOTE", "HEAD_REF"):
            self.assertIn("          " + name + ": " + E, block)

    def test_quick_changed_parts(self):
        """A release pull request deals quick-changed onto n runners: every part 1/n .. n/n once; one into a long branch the
        same onto fewer; any other has the one 1/1."""
        block = job_block(CI, "quick-changed")
        m = re.search(r"part: \$\{\{ fromJSON\(needs\.reuse\.outputs\.layout == 'leaned' && '[^']*' \|\| startsWith\(github\.head_ref, 'release/'\) && '([^']*)' "
                      r"\|\| github\.base_ref == '([^']*)' && '([^']*)' \|\| '([^']*)'\) \}\}", block)
        self.assertIsNotNone(m)
        release, long_, other = (json.loads(m.group(g)) for g in (1, 3, 4))
        self.assertEqual([m.group(2)], common.long_branches())
        self.assertEqual(long_, ["%d/%d" % (k, len(long_)) for k in range(1, len(long_) + 1)])
        self.assertEqual(release, ["%d/%d" % (k, len(release)) for k in range(1, len(release) + 1)])
        self.assertEqual(other, ["1/1"])
        # quick is done before the heavy jobs start: the parts and all 36 heavy jobs fit the 40 jobs of one release run
        self.assertLessEqual(len(release) + common.HEAVY_JOBS, 40)
        self.assertIn("fail-fast: false", block)
        self.assertIn("WUBER_QUICK_PART: " + E + " matrix.part }}", block)
        self.assertEqual(block.count("startsWith(matrix.part, '1/')"), 4)  # the scope check, the safety list, the /reload proof's packs and list, and the stub report, once a run
        self.assertNotIn("continue-on-error", block.split("- name: Test stubs")[0])

    def test_a_run_by_hand_checks_the_commit_it_was_given(self):
        for job in ("heavy", "fallback"):
            self.assertIn("      sha: " + E + " inputs.sha || github.sha }}\n", job_block(CI, job))
        self.assertIn("          ref: " + E + " inputs.sha }} # empty but in a run by hand", job_block(CI, "quick"))
        self.assertRegex(CI, r"  workflow_dispatch:\n    inputs:\n      sha:\n(        .*\n)*?        default: \"\"\n")
        for job in ("quick-changed", "route", "overflow-wait", "all-checks"):
            self.assertNotIn("inputs.", job_block(CI, job), "a pull request's jobs know no inputs")

    def test_all_checks_compares_the_choice_of_the_shards_before_it_decides(self):
        block = job_block(CI, "all-checks")
        self.assertLess(block.index("bash tools/affected/agree.sh failed"), block.index("python3 tools/ci-overflow/decide.py"))
        self.assertNotIn("agree.sh failed ||", block)

    def test_the_map_is_never_recorded_on_a_pull_request_and_nothing_waits_for_it(self):
        self.assertIn("    if: github.event_name == 'workflow_dispatch' && inputs.record\n", job_block(CI, "record"))
        self.assertNotIn("record", job_block(CI, "all-checks"))

    def test_the_nightly_run_starts_every_long_branch(self):
        with open(os.path.join(ROOT, ".github", "workflows", "nightly-long-branch.yml"), encoding="utf-8") as fh:
            night = fh.read()
        names = re.search(r"BRANCHES: ([^#\n]*)", night).group(1).split()
        self.assertEqual(names, common.long_branches())
        self.assertIn('gh workflow run ci.yml --ref "$b"', night)
        self.assertNotRegex(night, r"secrets[.:]|pull_request")

    def test_a_run_of_an_older_commit_never_counts_as_the_nightly_one(self):
        # GitHub files both under the branch's newest commit; only the name of the run tells them apart
        self.assertIn("run-name: " + E + " inputs.sha && format('checks of {0}', inputs.sha) || '' }}\n", CI)
        with open(os.path.join(ROOT, ".github", "workflows", "nightly-long-branch.yml"), encoding="utf-8") as fh:
            night = fh.read()
        self.assertIn("--json displayTitle", night)
        self.assertIn('(startswith(\\"checks of \\") | not) or . == \\"checks of $tip\\"', night)

    def test_the_safety_list_is_compared_with_the_base_by_the_bases_own_copy_of_the_check(self):
        block = job_block(CI, "quick-changed")
        self.assertIn("git show HEAD^1:tools/safety-list-check.py", block)
        self.assertIn("--base HEAD^1", block)

    def test_the_two_shares_start_together_and_fallback_runs_the_overflow_share(self):
        self.assertIn("if: " + E + " !cancelled() && needs.quick.result == 'success' && needs.quick.outputs.heavy != 'no' }}",
                      job_block(CI, "heavy"))
        self.assertIn("if: " + E + " !cancelled() && needs.route.outputs.where == 'garage' && "
                      "needs.overflow-wait.outputs.result != 'success' && needs.overflow-wait.outputs.result != 'failure' }}",
                      job_block(CI, "fallback"))

    def test_heavy_starts_only_after_quick(self):
        for job, needs in (("route", "needs: quick"), ("heavy", "needs: [quick, route, reuse]"),
                           ("fallback", "needs: [quick, route, overflow-wait]"), ("checks-windows-fallback", "needs: quick")):
            self.assertIn("    " + needs + "\n", job_block(CI, job))
        self.assertIn("if: needs.quick.outputs.heavy != 'no'\n", job_block(CI, "route"))
        self.assertIn("needs: route\n", job_block(CI, "overflow-wait"))

    def test_failed_lists_of_a_dropped_overflow_run_are_not_merged(self):
        block = job_block(CI, "overflow-wait")
        keep = "if: always() && (steps.wait.outputs.result == 'success' || steps.wait.outputs.result == 'failure')\n"
        self.assertEqual(block.count(keep), 2)  # the download and the upload
        self.assertNotIn("steps.wait.outputs.run_id != ''", block)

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

    def test_only_a_release_pull_request_may_leave_the_layout_jobs_out(self):
        self.check(True, LAYOUT="leaned", HEAD_REF="release/9.9.9")
        self.check(False, LAYOUT="leaned", HEAD_REF="release/9.9.9", HEAVY="failure")  # (the suite)
        self.check(False, LAYOUT="leaned", HEAD_REF="release/9.9.9", HEAVY="skipped")
        self.check(False, LAYOUT="leaned", HEAD_REF="claude/x")
        self.check(False, LAYOUT="leaned", HEAD_REF="release/9.9.9", EVENT="push", QUICK_CHANGED="skipped")
        self.check(True, LAYOUT="run")
        self.check(True, LAYOUT="")

    def test_docs_only(self):
        self.check(True, HEAVY="skipped", HEAVY_NEEDED="no", WHERE="", WAIT="skipped")
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="yes", WHERE="", WAIT="skipped")
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="", WHERE="", WAIT="skipped")  # quick red before its scope step
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="no", WHERE="", WAIT="skipped", QUICK="failure")
        self.check(False, HEAVY="skipped", HEAVY_NEEDED="no", WHERE="", WAIT="skipped", EVENT="push", QUICK_CHANGED="skipped")

    def test_split(self):
        s = {"WHERE": "garage", "WAIT": "success", "REMOTE": "success", "FALLBACK": "skipped"}
        self.check(True, **s)
        self.check(False, **dict(s, HEAVY="skipped"))  # the home share must run and pass
        self.check(False, **dict(s, HEAVY="failure"))
        self.check(False, **dict(s, WAIT="failure", REMOTE="failure"))
        self.check(False, **dict(s, WAIT="failure", REMOTE="failure", FALLBACK="success"))  # a real red stays red
        self.check(True, **dict(s, REMOTE="fallback", FALLBACK="success"))
        self.check(True, **dict(s, WAIT="failure", REMOTE="", FALLBACK="success"))  # waiting itself broke
        self.check(False, **dict(s, REMOTE="fallback"))
        self.check(False, **dict(s, REMOTE="fallback", FALLBACK="failure"))
        self.check(False, **dict(s, WAIT="cancelled", REMOTE=""))
        self.check(True, WHERE="", WAIT="skipped", FALLBACK="skipped")  # route broke: all 36 ran here
        self.check(False, HEAVY="skipped", WHERE="home", WAIT="success", REMOTE="success")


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

    def test_a_long_branch_is_split_like_main_and_nothing_else_is(self):
        for name in common.long_branches():
            env = dict(BASE, BASE_REF=name)
            self.assertIsNone(route.static_reason(env))
            for kv in ({"HEAD_REPO": "someone/wuber"}, {"OVERFLOW_TOKEN": ""}, {"HEAD_REF": "release/3.0.0"}, {"CI_OVERFLOW": "off"},
                       {"EVENT": "push", "REF": "refs/heads/" + name}, {"EVENT": "workflow_dispatch"}):
                self.assertIsNotNone(route.static_reason(dict(env, **kv)), kv)
        for name in ("", "claude/300", "claude/300-base2", "release/3.0.0", "# Long branches"):
            self.assertIsNotNone(route.static_reason(dict(BASE, BASE_REF=name)), name)

    def test_the_list_of_long_branches(self):
        self.assertEqual(common.long_branches(), ["claude/300-base"])
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "long.txt")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write("# words\nmain\nmaster\nrelease/3.0.0\n\n  claude/x-base  # why\n")
            self.assertEqual(common.long_branches(path), ["claude/x-base"])
            self.assertEqual(common.long_branches(path + "-gone"), [])

    def test_stale_heartbeat(self):
        started = "2026-12-14T19:00:00Z"
        beat = 1797274800  # that moment
        self.assertFalse(route.stale(str(beat - 119), started))
        self.assertFalse(route.stale(str(beat + 600), started))
        self.assertTrue(route.stale(str(beat - 121), started))
        for missing in ((None, started), ("", started), ("x", started), (str(beat), None)):
            self.assertTrue(route.stale(*missing), missing)

    def test_split_whether_or_not_home_is_busy(self):
        def api(path, raw=False, tries=3, method="GET", data=None):
            if method == "POST":
                posted.append(path)
                return ""
            if "/contents/" in path:
                return MIRROR if raw else {"sha": "b1"}
            if path.endswith("/actions/runs/1"):
                return {"run_started_at": "2026-12-14T19:00:00Z"}
            self.assertNotIn("repos/WuberAddon/wuber/actions/runs?", path)  # nothing is decided from run status
            return {"workflow_runs": []}

        for beat, where in (("1797274790", "garage"), ("1797274000", "home")):
            posted = []
            out = self.route(api, CI_OVERFLOW_HEARTBEAT=beat)
            self.assertEqual(out, "where=%s\n" % where)
            self.assertEqual(len(posted), 1 if where == "garage" else 0)

    def test_a_failed_dispatch_runs_at_home(self):
        def api(path, raw=False, tries=3, method="GET", data=None):
            if method == "POST":
                raise urllib.error.URLError("reset")
            if "/contents/" in path:
                return MIRROR if raw else {"sha": "b1"}
            return {"run_started_at": "2026-12-14T19:00:00Z", "workflow_runs": []}

        self.assertEqual(self.route(api, CI_OVERFLOW_HEARTBEAT="1797274800"), "where=home\n")

    def test_a_failed_post_raises(self):
        with mock.patch.object(common.urllib.request, "urlopen", side_effect=urllib.error.URLError("reset")) as urlopen:
            with self.assertRaises(urllib.error.URLError):
                common.api("repos/x/y/actions/workflows/split.yml/dispatches", method="POST", data={})
        self.assertEqual(urlopen.call_count, 1)

    def route(self, api, **kv):
        out = tempfile.NamedTemporaryFile("w", delete=False)
        out.close()
        env = dict(BASE, RUN_ID="1", RUN_ATTEMPT="1", SHA="a" * 40, PR_HEAD="b" * 40, GITHUB_OUTPUT=out.name, **kv)
        try:
            with mock.patch.object(common, "api", api), mock.patch.object(common, "local_blob", return_value="b1"):
                self.assertEqual(route.main(env), 0)
            with open(out.name, encoding="utf-8") as fh:
                return fh.read()
        finally:
            os.unlink(out.name)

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
        green = [{"name": "heavy / j%d" % i, "conclusion": "success"} for i in range(common.OVERFLOW_JOBS)]
        self.assertIsNone(wait.jobs_problem(green))
        self.assertIsNotNone(wait.jobs_problem(green[:-1]))
        self.assertIsNotNone(wait.jobs_problem(green[:-1] + [{"name": "heavy / x", "conclusion": "skipped"}]))

    def wait(self, conclusion, jobs_error=True):
        run = dict(RUN, id=7, status="completed", conclusion=conclusion, head_sha="c", html_url="u",
                   referenced_workflows=[{"path": common.HEAVY_USES + "@x", "sha": "s"}])

        def api(path, raw=False, tries=3, method="GET", data=None):
            if "/jobs?" in path and jobs_error:
                raise urllib.error.URLError("hiccup")
            if "/contents/" in path:
                return MIRROR if raw else {"sha": "b1"}
            return {}

        out = tempfile.NamedTemporaryFile("w", delete=False)
        out.close()
        env = dict(BASE, REPO="WuberAddon/wuber", RUN_ID="1", RUN_ATTEMPT="1", SHA="a" * 40, GITHUB_OUTPUT=out.name)
        try:
            with mock.patch.object(common, "api", api), mock.patch.object(common, "local_blob", return_value="b1"), \
                    mock.patch.object(common, "find_run", return_value=run):
                code = wait.run(env)
            with open(out.name, encoding="utf-8") as fh:
                return code, re.findall(r"^result=(\w+)", fh.read(), re.M)
        finally:
            os.unlink(out.name)

    def test_a_hiccup_after_the_run_falls_back(self):
        self.assertEqual(self.wait("success"), (0, ["fallback"]))
        self.assertEqual(self.wait("failure"), (1, ["failure"]))

    def test_any_other_breakage_falls_back(self):
        out = tempfile.NamedTemporaryFile("w", delete=False)
        out.close()
        try:
            with mock.patch.object(wait, "main", side_effect=ValueError("boom")):
                self.assertEqual(wait.run(dict(GITHUB_OUTPUT=out.name)), 0)
            with open(out.name, encoding="utf-8") as fh:
                self.assertEqual(fh.read(), "result=fallback\n")
        finally:
            os.unlink(out.name)

    def test_inputs_match_the_overflow_workflow(self):
        declared = sorted(re.findall(r"^      ([a-z_]+):\n", MIRROR.split("inputs:", 1)[1].split("permissions:", 1)[0], re.M))
        env = dict(BASE, REPO="WuberAddon/wuber", RUN_ID="1", RUN_ATTEMPT="1", SHA="a" * 40, PR_HEAD="b" * 40)
        self.assertEqual(sorted(route.dispatch_inputs(env)), declared)

    def test_title(self):
        self.assertEqual(common.title("WuberAddon/wuber", 5, 2, "abc"), "WuberAddon/wuber run 5.2 abc")


if __name__ == "__main__":
    unittest.main(verbosity=1)
