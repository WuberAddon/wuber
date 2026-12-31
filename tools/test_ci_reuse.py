#!/usr/bin/env python3
"""tools/ci-reuse.py: when may a release's second push lean on the layout jobs of an earlier one? A throwaway repository, a made-up GitHub.
Every test but the first few is a way in which it must NOT lean."""
import contextlib
import datetime
import importlib.util
import io
import json
import os
import shutil
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
spec = importlib.util.spec_from_file_location("ci_reuse", os.path.join(HERE, "ci-reuse.py"))
R = importlib.util.module_from_spec(spec)
spec.loader.exec_module(R)
LUA = os.environ.get("WUBER_LUA") or shutil.which("lua5.1") or "lua5.1"

REPO, BRANCH = "WuberAddon/wuber", "release/9.9.9"
NOW = datetime.datetime(2026, 12, 30, 12, 0, tzinfo=datetime.timezone.utc)
HEAVY = ("jobs:\n        include: ${{ fromJSON(inputs.part == 'home' && '[]' || '[{\"window\":\"a\"},{\"window\":\"b\"}]') }}\n"
         "        batch: ${{ fromJSON(inputs.part == 'home' && '[]' || '[{\"walk\":\"deDE\"}]') }}\n")
NAMES = ["heavy / layout (a, 1)", "heavy / layout (b, 1)", "heavy / layout-extra", "heavy / layout-languages (deDE, gate)"]
FILES = {".github/workflows/checks-heavy.yml": HEAVY, ".github/workflows/ci.yml": "x\n", "Wuber/a.lua": "1\n", "tools/t.py": "1\n",
         "tests/drive/plan_test.lua": "1\n", "tests/lib/world.lua": "1\n", "tests/layout/run.lua": "1\n", "docs/n.md": "1\n", "SPEC.md": "1\n"}


class Fake(R.Hub):
    def __init__(self):
        super().__init__(REPO)
        self.all, self.of, self.logs = [], {}, {}

    def runs(self, branch):
        return self.all

    def run(self, run_id):
        return next(r for r in self.all if r["id"] == int(run_id))

    def jobs(self, run_id):
        return self.of[run_id]

    def log(self, job_id):
        return self.logs[job_id]

    def add(self, n, head, tested, conclusion="failure", names=NAMES, hours=1):
        at = (NOW - datetime.timedelta(hours=hours)).strftime("%Y-%m-%dT%H:%M:%SZ")
        run = {"id": n * 100, "run_number": n, "path": R.WORKFLOW, "event": "pull_request", "head_branch": BRANCH, "head_sha": head,
               "head_repository": {"full_name": REPO}, "created_at": at, "conclusion": conclusion, "status": "completed"}
        self.all.append(run)
        self.of[run["id"]] = jobs = []
        for i, name in enumerate(names):
            jobs.append({"id": n * 1000 + i, "name": name, "conclusion": "success", "status": "completed",
                         "steps": [{"name": "Install Lua 5.1", "conclusion": "success"}, {"name": "Layout check, every screen", "conclusion": "success"}]})
            self.logs[n * 1000 + i] = ('2026-12-30T10:00:00.1Z echo "MERGE-CHECK tested commit:   $tested (event: $EVENT)"\n'
                                       "2026-12-30T10:00:00.2Z MERGE-CHECK tested commit:   %s (event: pull_request)\r\n2026-12-30T10:00:01Z more\n" % tested)
        jobs.append({"id": n * 1000 + 99, "name": "all-checks", "conclusion": conclusion, "status": "completed",
                     "steps": [{"name": "Merge the failing-test lists and decide", "conclusion": conclusion}, {"name": R.JOINED, "conclusion": "success"}]})
        return run


class Reuse(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d, True)
        self.was = os.getcwd()
        self.addCleanup(os.chdir, self.was)
        os.chdir(self.d)
        for a in (["init", "-q", "-b", "main"], ["config", "user.name", "t"], ["config", "user.email", "t" + chr(64) + "t"], ["config", "core.autocrlf", "false"],
                  ["config", "uploadpack.allowAnySHA1InWant", "true"], ["remote", "add", "origin", self.d]):
            self.git(*a)
        self.base = self.commit(FILES, "base")
        self.git("switch", "-q", "-c", "work")
        self.one = self.commit({"Wuber/a.lua": "2\n"}, "one")
        self.tested_one = self.merge(self.one)
        self.hub = Fake()
        self.run_one = self.hub.add(1, self.one, self.tested_one)
        self.said = []

    def git(self, *a):
        r = subprocess.run(["git", *a], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout.strip()

    def commit(self, files, message):
        for rel, text in files.items():
            if text is None:
                os.remove(rel)
                continue
            os.makedirs(os.path.dirname(rel) or ".", exist_ok=True)
            with open(rel, "w", encoding="utf-8", newline="\n") as fh:
                fh.write(text)
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", message)
        return self.git("rev-parse", "HEAD")

    def merge(self, head, base=None):
        """The merge commit GitHub makes for a pull request."""
        return self.git("commit-tree", head + "^{tree}", "-p", base or self.base, "-p", head, "-m", "Merge")

    def decide(self, head, **env):
        tested = self.merge(head)
        e = {"EVENT": "pull_request", "HEAD_REF": BRANCH, "REPO": REPO, "HEAD_REPO": REPO, "SHA": tested, "RUN_NUMBER": "9", **env}
        self.said = []
        got = R.decide(e, self.hub, NOW, self.said.append)
        return got and got[0]["run_number"]

    def no(self, want, head, **env):
        self.assertIsNone(self.decide(head, **env), self.said)
        self.assertIn(want, "\n".join(self.said))

    MEND = {"tests/drive/plan_test.lua": "2\n", "tests/drive/new_test.lua": "1\n", "docs/n.md": "2\n"}

    # it leans

    def test_a_mend_of_tests_and_texts_leans_on_the_push_before(self):
        self.assertEqual(self.decide(self.commit(self.MEND, "two")), 1)
        said = self.said[-1]
        for want in ("run 100", self.one, "3 files", "tests/drive/new_test.lua"):  # the proof names the run, the commit and the files
            self.assertIn(want, said)

    def test_it_leans_on_the_run_that_did_the_work_not_on_one_that_leaned(self):
        two = self.commit(self.MEND, "two")
        self.hub.add(2, two, self.merge(two), names=[])  # (leaned: it has no layout jobs)
        self.assertEqual(self.decide(self.commit({"tests/drive/new_test.lua": "2\n"}, "three")), 1)
        self.assertIn("run 200 (%s): no, it has 0 of the 1 layout-extra jobs" % two[:7], "\n".join(self.said))

    def test_a_test_that_went_counts_as_a_changed_test(self):
        self.assertEqual(self.decide(self.commit({"tests/drive/plan_test.lua": None}, "two")), 1)

    # it does not

    def test_anything_the_layout_jobs_may_read_runs_everything(self):
        for rel in ("Wuber/a.lua", "tools/t.py", ".github/workflows/ci.yml", "tests/lib/world.lua", "tests/layout/run.lua", "tests/run.lua", "SPEC.md",
                    "tests/layout/new_test.lua", "tests/gallery/new_test.lua", "tests/fixtures/x.txt", "lab/WuberLab/x.lua", "Wuber/x_test.lua", "docs/x.lua", "new"):
            self.git("reset", "-q", "--hard", self.one)
            self.no(rel + " first", self.commit({**self.MEND, rel: "9\n"}, "two"))

    def test_a_file_moved_out_of_the_addon_runs_everything(self):
        self.git("mv", "Wuber/a.lua", "tests/drive/a_test.lua")
        self.no("Wuber/a.lua first", self.commit({}, "two"))

    def test_checks_bent_for_one_push_and_bent_back_run_everything(self):
        bent = self.commit({"tools/t.py": "exit 0\n", "Wuber/a.lua": "broken\n"}, "bent")
        self.hub.all.clear()
        self.hub.add(2, bent, self.merge(bent), "success")
        self.no("tools/t.py first", self.commit({"tools/t.py": "1\n"}, "straight again"))

    def test_main_moved_with_the_addon_in_between(self):
        two = self.commit(self.MEND, "two")
        self.git("switch", "-q", "main")
        moved = self.commit({"Wuber/b.lua": "1\n"}, "main moved")
        self.git("switch", "-q", "-c", "m", two)
        self.git("merge", "-q", "--no-edit", moved)
        self.no("Wuber/b.lua first", self.git("rev-parse", "HEAD"))

    def test_a_layout_job_that_is_red_missing_double_skipped_or_running(self):
        two = self.commit(self.MEND, "two")
        jobs = self.hub.of[100]
        keep = json.dumps(jobs)

        def bend(want, change):
            jobs[:] = json.loads(keep)
            change()
            self.no(want, two)
        bend("layout (a, 1) did not run green (failure)", lambda: jobs[0].update(conclusion="failure"))
        bend("layout-extra did not run green (cancelled)", lambda: jobs[2].update(conclusion="cancelled"))
        bend("did not run green (in_progress)", lambda: jobs[3].update(conclusion=None, status="in_progress"))
        bend("1 of the 2 layout jobs", lambda: jobs.pop(1))
        bend("0 of the 1 layout-languages jobs", lambda: jobs.pop(3))
        bend("2 of the 2 layout jobs", lambda: jobs[1].update(name=jobs[0]["name"]))
        bend("did not run green (success)", lambda: jobs[1]["steps"][1].update(conclusion="skipped"))
        bend("did not run green (success)", lambda: jobs[1]["steps"].pop(1))
        whole = "did not find the shared layout walks whole"
        bend(whole, lambda: jobs[4]["steps"][1].update(conclusion="failure"))
        bend(whole, lambda: jobs[4]["steps"][1].update(conclusion="skipped"))
        bend(whole, lambda: jobs[4]["steps"].pop())
        bend(whole, lambda: jobs.pop())
        jobs[:] = json.loads(keep)
        self.assertEqual(self.decide(two), 1, "control")

    def test_a_job_that_tested_another_commit_or_says_nothing(self):
        two = self.commit(self.MEND, "two")
        keep = dict(self.hub.logs)
        self.hub.logs[1001] = self.hub.logs[1001].replace(self.tested_one, self.merge(self.base))
        self.no("do not all say", two)
        self.hub.logs[1001] = "nothing\n"
        self.no("do not all say", two)
        # a line that the branch's own code prints later in the job counts for nothing
        self.hub.logs.update(keep)
        late = "2026-12-30T10:09:00Z MERGE-CHECK tested commit:   %s (event: pull_request)\n" % self.merge(self.base)
        for k in keep:
            self.hub.logs[k] += late
        self.assertEqual(self.decide(two), 1)
        # all agree, but on a commit that is not the merge of that run's head
        other = self.merge(self.base)
        for k in keep:
            self.hub.logs[k] = keep[k].replace(self.tested_one, other)
        self.no("not the merge of its own head", two)

    def test_a_run_of_another_branch_workflow_event_or_repository_and_an_old_one(self):
        two = self.commit(self.MEND, "two")
        run = self.hub.all[0]
        for key, value in (("path", ".github/workflows/other.yml"), ("event", "workflow_dispatch"), ("head_branch", "claude/x"),
                           ("head_repository", {"full_name": "someone/wuber"}), ("head_repository", None)):
            was, run[key] = run[key], value
            self.no("not a run of the same checks", two)
            run[key] = was
        run["created_at"] = "2026-12-25T10:00:00Z"
        self.no("older than 72 hours", two)

    def test_only_an_earlier_run_counts(self):
        self.no("no earlier run", self.commit(self.MEND, "two"), RUN_NUMBER="1")

    def test_only_a_release_pull_request_of_this_repository(self):
        two = self.commit(self.MEND, "two")
        self.no("only a release pull request", two, HEAD_REF="claude/x")
        self.no("only a release pull request", two, EVENT="push")
        self.no("another repository", two, HEAD_REPO="someone/wuber")

    def test_an_error_means_everything_runs(self):
        two = self.commit(self.MEND, "two")
        self.hub.logs.clear()
        self.no("layout jobs: run (KeyError", two)

    # the second look in all-checks, and the release script

    def ask(self, *args, **env):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            code = R.main(list(args), {"EVENT": "pull_request", "HEAD_REF": BRANCH, "REPO": REPO, "HEAD_REPO": REPO, "RUN_NUMBER": "9", **env}, self.hub)
        return code, out.getvalue().strip()

    def fresh(self):
        for r in self.hub.all:
            r["created_at"] = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    def test_verify_looks_again(self):
        self.fresh()
        two = self.commit(self.MEND, "two")
        code, said = self.ask("verify", "--run", "100", SHA=self.merge(two))
        self.assertEqual(code, 0, said)
        self.assertIn("proven by run 100 of commit " + self.one, said)
        self.assertEqual(self.ask("verify", "--run", "100", SHA=self.merge(two), RUN_NUMBER="1")[0], 1)
        self.assertEqual(self.ask("verify", "--run", "100", SHA=self.merge(two), HEAD_REF="claude/x")[0], 1)
        self.assertEqual(self.ask("verify", "--run", "", SHA=self.merge(two))[0], 1)
        self.hub.of[100][0]["conclusion"] = "failure"
        self.assertEqual(self.ask("verify", "--run", "100", SHA=self.merge(two))[0], 1)

    def test_prove_for_the_exact_commit_that_ships(self):
        two = self.commit(self.MEND, "two")
        self.hub.add(2, two, self.merge(two), "success", names=[])
        self.fresh()
        code, said = self.ask("prove", "--branch", BRANCH, "--commit", two)
        self.assertEqual((code, said.split(" of ")[0]), (0, "leans on run 100"), said)
        self.assertIn(self.one, said)
        # a run that did them itself
        three = self.commit({"Wuber/a.lua": "3\n"}, "three")
        self.assertEqual(self.ask("prove", "--branch", BRANCH, "--commit", three)[0], 1)  # (no run yet)
        run = self.hub.add(3, three, self.merge(three), "success")
        self.fresh()
        self.assertEqual(self.ask("prove", "--branch", BRANCH, "--commit", three), (0, "own run 300"))
        run["conclusion"] = "failure"
        self.assertEqual(self.ask("prove", "--branch", BRANCH, "--commit", three)[0], 1)
        # it says green without the layout jobs, and nothing stands for them
        run["conclusion"] = "success"
        self.hub.of[300] = []
        self.assertEqual(self.ask("prove", "--branch", BRANCH, "--commit", three)[0], 1)

    def test_a_whole_clone_stays_whole(self):
        """(a fetch with a depth writes .git/shallow, and everybody who uses that clone loses its history)"""
        clone = os.path.join(self.d, "..", os.path.basename(self.d) + "-clone")
        self.addCleanup(shutil.rmtree, clone, True)
        self.git("clone", "-q", "--no-local", self.d, clone)
        os.chdir(clone)
        self.hub.fetch(self.tested_one)
        self.assertEqual(self.git("rev-parse", "--is-shallow-repository"), "false")
        self.assertEqual(self.git("rev-parse", self.tested_one + "^2"), self.one)
        os.chdir(self.d)


class Names(unittest.TestCase):
    def test_the_step_it_asks_for_is_in_the_workflow(self):
        with open(os.path.join(ROOT, ".github", "workflows", "ci.yml"), encoding="utf-8") as fh:
            self.assertEqual(fh.read().count("      - name: %s\n" % R.JOINED), 1)


class Closed(unittest.TestCase):
    def lua(self, code, **kw):
        return subprocess.run([LUA, "-e", code], cwd=ROOT, capture_output=True, text=True, **kw)

    def test_the_layout_check_refuses_exactly_what_counts_as_harmless(self):
        files = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True).stdout.decode("utf-8", "replace").split("\0")
        files = [f for f in files if f and "\n" not in f] + ["tests/new/a_test.lua", "tests/a_test.lua", "tests/x/fixtures/a_test.lua", "docs/a/b.md", "x.md", "release/x.txt"]
        r = self.lua('local c = dofile("tests/layout/closed.lua") for l in io.lines() do print(c.is((l:gsub("\\r", ""))) and "yes" or "no") end', input="\n".join(files) + "\n")
        self.assertEqual(r.returncode, 0, r.stderr)
        said = r.stdout.split()
        self.assertEqual(len(said), len(files))
        self.assertEqual([f for f, s in zip(files, said) if (s == "yes") != R.harmless(f)], [])
        self.assertGreater(said.count("yes"), 2000, "control: there are many tests")

    def test_the_lock(self):
        test = "tests/layout/../gallery/../affected/select_test.lua"
        for root in (".", ROOT.replace("\\", "/"), ROOT):
            for call in ("io.open(p)", "io.lines(p)", "loadfile(p)", "dofile(p)"):
                r = self.lua('local root = [[%s]] dofile("tests/layout/closed.lua").lock(root) local p = root .. "/%s" %s' % (root, test, "local x = " + call))
                self.assertIn("may not read tests/affected/select_test.lua", r.stderr, call)
        r = self.lua('dofile("tests/layout/closed.lua").lock(".") assert(io.open("./README.md")) assert(loadfile("./tests/layout/run.lua")) print("fine")')
        self.assertEqual(r.stdout.strip(), "fine", r.stderr)

    def test_the_layout_check_locks_itself(self):
        with open(os.path.join(ROOT, "tools", "layout-check.lua"), encoding="utf-8") as fh:
            text = fh.read()
        lock = text.index('dofile(root .. "/tests/layout/closed.lua").lock(root)\n')
        self.assertLess(text.index("local root"), lock)
        self.assertNotIn("loadfile(root", text[:lock].replace("-- ", ""))  # nothing of the tests is loaded before it


if __name__ == "__main__":
    unittest.main(verbosity=1)
