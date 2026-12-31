#!/usr/bin/env python3
"""May a release's second push lean on the layout jobs of an earlier push?

The layout jobs (layout, layout-extra, layout-languages) draw every screen. They read Wuber/, tools/, lab/ and the scenes and helpers
under tests/, never a test file. When a push of a release pull request changes nothing but test files and texts, those jobs would
do again, to the letter, what they did for the push before. Then this run leans on them, and the runners they leave free take the suite
and the quick check of the changed files, which always run whole again: a test file can change what any test finds.

It leans only when ALL of this holds; anything else, any doubt and any error means "run everything":
  - it is a pull request of this repository itself (no fork) from a release/ branch;
  - an earlier run of this same workflow (ci.yml) for this branch, at most three days old, ran every layout job there is, all of them
    green, none of their checks skipped, and its all-checks found the walks that two of them shared whole. A run that leaned itself has no such jobs, so nobody leans on a leaner;
  - every one of those jobs says in its own log, before any code of the branch ran in it, which commit it tested, and all say the same;
    that commit is the merge of that run's own head;
  - between that commit's files and the ones tested now only files changed that the layout check never reads (harmless() below).
    tools/layout-check.lua refuses to open such a file (tests/layout/closed.lua), so this is not a guess.
So Wuber/, tools/, .github/ and the shared test helpers are byte for byte what the earlier jobs ran with: a branch that bends the checks,
lets them pass and bends them back has changed .github/ or tools/ in between, and everything runs again.
The hosted checks run the copy of this script that main has, not the branch's own.

  python3 tools/ci-reuse.py decide           ci.yml, job "reuse": writes layout=leaned|run, run=<id>, commit=<head it tested> to GITHUB_OUTPUT
  python3 tools/ci-reuse.py verify --run ID  ci.yml, job "all-checks": looks at that run again; exit 1 when it does not hold (any more)
  python3 tools/ci-reuse.py prove --commit SHA --branch release/x.y.z
                                             tools/release.sh: prints one line, "own run ..." or "leans on run ...", for the exact commit
                                             that ships; exit 1 when the layout jobs of that commit are proven by neither
Standard library, git and gh only."""
import argparse
import datetime
import json
import os
import re
import subprocess
import sys

WORKFLOW = ".github/workflows/ci.yml"
HEAVY = ".github/workflows/checks-heavy.yml"
MAX_AGE_HOURS = 72
LOOK_BACK = 6  # earlier runs looked at, the newest first
CLOSED_FOLDERS = ("tests/layout/", "tests/gallery/", "tests/lib/", "tests/fixtures/")
JOINED = "Are the layout walks two runners shared whole?"  # the step of all-checks that says so
TESTED = re.compile(r"^\S+Z MERGE-CHECK tested commit:\s+([0-9a-f]{40}) \(event: pull_request\)\s*$", re.M)


class No(Exception):
    """Why this run must run everything."""


def harmless(path):
    """Can the layout check not read this file? The same rule as tests/layout/closed.lua (tools/test_ci_reuse.py compares them)."""
    if path == "tests/safety-tests.txt":
        return True
    if path.startswith("tests/") and path.endswith("_test.lua"):
        return not path.startswith(CLOSED_FOLDERS) and "/fixtures/" not in path
    return path.endswith(".md") and path.startswith(("docs/", "release/"))  # (not the root: the fake game reads SPEC.md)


def git(*args):
    r = subprocess.run(["git", *args], capture_output=True)
    if r.returncode != 0:
        raise No("git %s failed: %s" % (args[0], r.stderr.decode("utf-8", "replace").strip()[-200:]))
    return r.stdout.decode("utf-8", "surrogateescape")


class Hub:
    """The few things asked of GitHub, through gh."""

    def __init__(self, repo):
        self.repo = repo
        self.gh = os.environ.get("RELEASE_GH", "gh").split()

    def call(self, path, *extra):
        r = subprocess.run([*self.gh, "api", *extra, "repos/%s/%s" % (self.repo, path)], capture_output=True)
        if r.returncode != 0:
            raise No("GitHub did not answer %s: %s" % (path.split("?")[0], r.stderr.decode("utf-8", "replace").strip()[-200:]))
        return r.stdout.decode("utf-8", "replace")

    def runs(self, branch):
        return json.loads(self.call("actions/workflows/ci.yml/runs?event=pull_request&per_page=30&branch=" + branch.replace("/", "%2F")))["workflow_runs"]

    def run(self, run_id):
        return json.loads(self.call("actions/runs/%d" % int(run_id)))

    def jobs(self, run_id):
        out, page = [], 1
        while True:
            got = json.loads(self.call("actions/runs/%d/jobs?filter=latest&per_page=100&page=%d" % (int(run_id), page)))
            out += got["jobs"]
            if len(out) >= got["total_count"] or not got["jobs"]:
                return out
            page += 1

    def log(self, job_id):
        try:
            return self.call("actions/jobs/%d/logs" % int(job_id), "--allow-escape-sequences")
        except No:
            return self.call("actions/jobs/%d/logs" % int(job_id))  # (a gh that does not know the option)

    def fetch(self, sha):
        # never --depth in a whole clone: it would cut the history off for everybody who uses it
        shallow = git("rev-parse", "--is-shallow-repository").strip() == "true"
        git("fetch", "-q", "--no-tags", *(["--depth=1"] if shallow else []), os.environ.get("REUSE_REMOTE", "origin"), sha)


def wanted(heavy_text):
    """{kind: how many jobs} of the layout jobs in checks-heavy.yml."""
    out = {"layout-extra": 1}
    for kind, key in (("layout", "include"), ("layout-languages", "batch")):
        m = re.search(r"^        %s: \$\{\{ fromJSON\(.* \|\| '([^']*)'\) \}\}$" % key, heavy_text.replace("\r\n", "\n"), re.M)
        if not m:
            raise No("checks-heavy.yml has no list of the %s jobs" % kind)
        out[kind] = len(json.loads(m.group(1)))
    return out


def layout_jobs(jobs, want):
    """The layout jobs of a run, all of them and all green; No(why) otherwise."""
    out = []
    for kind, n in want.items():
        mine = [j for j in jobs if re.fullmatch(r"heavy / %s(?: \(.*\))?" % kind, j["name"])]
        if len(mine) != n or len({j["name"] for j in mine}) != n:
            raise No("it has %d of the %d %s jobs" % (len(mine), n, kind))
        for j in mine:
            checks = [s for s in j["steps"] if s["name"].startswith("Layout check")]
            if j["conclusion"] != "success" or not checks or any(s["conclusion"] != "success" for s in checks):
                raise No("%s did not run green (%s)" % (j["name"], j["conclusion"] or j["status"]))
        out += mine
    last = [s for j in jobs if j["name"] == "all-checks" for s in j["steps"] if s["name"] == JOINED]
    if [s["conclusion"] for s in last] != ["success"]:
        raise No("its all-checks did not find the shared layout walks whole")
    return out


def tested_by(hub, run, jobs):
    """The commit all these jobs tested, by their own logs: the merge of the run's own head."""
    said = set()
    for j in jobs:
        m = TESTED.search(hub.log(j["id"]))  # the first one: printed before anything of the branch runs in the job
        said.add(m.group(1) if m else None)
    if len(said) != 1 or None in said:
        raise No("its jobs do not all say that they tested one commit")
    sha = said.pop()
    hub.fetch(sha)
    parents = re.findall(r"^parent ([0-9a-f]{40})$", git("cat-file", "commit", sha).split("\n\n", 1)[0], re.M)
    if len(parents) != 2 or parents[1] != run["head_sha"]:
        raise No("the commit it tested is not the merge of its own head")
    return sha


def changed(old, new):
    return [p for p in git("diff", "--name-only", "--no-renames", "-z", old, new, "--").split("\0") if p]


def same_kind(run, repo, branch):
    return (run["path"].split("@")[0] == WORKFLOW and run["event"] == "pull_request" and run["head_branch"] == branch
            and (run.get("head_repository") or {}).get("full_name") == repo)


def holds(hub, run, repo, branch, new, now):
    """The files between the commit this earlier run tested and `new`, when its layout jobs stand for `new`; No(why) otherwise."""
    if not same_kind(run, repo, branch):
        raise No("it is not a run of the same checks for this branch")
    age = now - datetime.datetime.fromisoformat(run["created_at"].replace("Z", "+00:00"))
    if age > datetime.timedelta(hours=MAX_AGE_HOURS):
        raise No("it is older than %d hours" % MAX_AGE_HOURS)
    jobs = layout_jobs(hub.jobs(run["id"]), wanted(git("show", new + ":" + HEAVY)))
    files = changed(tested_by(hub, run, jobs), new)
    bad = [p for p in files if not harmless(p)]
    if bad:
        raise No("%d files the layout jobs may read changed since, %s first" % (len(bad), bad[0]))
    return files


def find(hub, repo, branch, new, before, now, say=print):
    """The newest earlier run whose layout jobs stand for the commit `new`: (run, files). None when there is none."""
    looked = 0
    for run in sorted(hub.runs(branch), key=lambda r: -r["run_number"]):
        if run["run_number"] >= before or looked >= LOOK_BACK:
            continue
        looked += 1
        try:
            return run, holds(hub, run, repo, branch, new, now)
        except No as why:
            say("run %d (%s): no, %s" % (run["id"], run["head_sha"][:7], why))
    return None


def line(run, files):
    return "run %d of commit %s; since then only %s changed, which the layout check never reads" % (
        run["id"], run["head_sha"], "%d files (%s)" % (len(files), ", ".join(files[:8]) + (", ..." if len(files) > 8 else "")) if files else "nothing")


def static_reason(env):
    if env.get("EVENT") != "pull_request" or not (env.get("HEAD_REF") or "").startswith("release/"):
        return "only a release pull request leans on an earlier push"
    if not env.get("REPO") or env.get("HEAD_REPO") != env.get("REPO"):
        return "a pull request from another repository"
    return None


def decide(env, hub, now, say=print):
    why = static_reason(env)
    if why:
        say("layout jobs: run (%s)" % why)
        return None
    try:
        got = find(hub, env["REPO"], env["HEAD_REF"], env["SHA"], int(env["RUN_NUMBER"]), now, say)
    except Exception as e:  # any doubt: run everything
        say("layout jobs: run (%s: %s)" % (type(e).__name__, e))
        return None
    say("layout jobs: " + ("lean on " + line(*got) if got else "run (no earlier run stands for them)"))
    return got


def prove(hub, repo, branch, commit, now):
    """One line for the commit that ships. Its own newest run did the layout jobs, or leaned on a run that stands for this commit."""
    mine = [r for r in hub.runs(branch) if r["head_sha"] == commit and same_kind(r, repo, branch)]
    if not mine:
        raise No("no run of the checks for " + commit)
    run = max(mine, key=lambda r: r["run_number"])
    if run["conclusion"] != "success":
        raise No("the newest run of the checks for %s is not green" % commit)
    try:
        jobs = layout_jobs(hub.jobs(run["id"]), wanted(git("show", commit + ":" + HEAVY)))
        if git("rev-parse", tested_by(hub, run, jobs) + "^{tree}") != git("rev-parse", commit + "^{tree}"):
            raise No("it tested other files than this commit has")
        return "own run %d" % run["id"]
    except No as own:
        got = find(hub, repo, branch, commit, run["run_number"], now, lambda text: print("ci-reuse: " + text, file=sys.stderr))
        if not got:
            raise No("run %d did not do the layout jobs (%s), and no earlier run stands for them" % (run["id"], own))
        return "leans on " + line(*got)


def output(**values):
    path = os.environ.get("GITHUB_OUTPUT")
    if path:
        with open(path, "a", encoding="utf-8", newline="\n") as fh:
            fh.write("".join("%s=%s\n" % kv for kv in values.items()))


def summary(text):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8", newline="\n") as fh:
            fh.write(text + "\n")


def main(argv=None, env=os.environ, hub=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("what", choices=("decide", "verify", "prove"))
    ap.add_argument("--run")
    ap.add_argument("--commit")
    ap.add_argument("--branch")
    ap.add_argument("--repo", default=env.get("REPO") or "WuberAddon/wuber")
    a = ap.parse_args(argv)
    hub = hub or Hub(a.repo)
    now = datetime.datetime.now(datetime.timezone.utc)
    if a.what == "decide":
        got = decide(env, hub, now)
        output(layout="leaned" if got else "run", run=got[0]["id"] if got else "", commit=got[0]["head_sha"] if got else "")
        if got:
            summary("The layout jobs of this push lean on " + line(*got) + ".")
        return 0
    try:
        if a.what == "verify":
            why = static_reason(env)
            if why:
                raise No(why)
            run = hub.run(a.run)
            if run["run_number"] >= int(env["RUN_NUMBER"]):
                raise No("run %s is not an earlier one" % a.run)
            print("layout jobs: not run here, proven by " + line(run, holds(hub, run, a.repo, env["HEAD_REF"], env["SHA"], now)))
        else:
            print(prove(hub, a.repo, a.branch, a.commit, now))
        return 0
    except Exception as e:
        print("ci-reuse: the layout jobs are not proven: %s" % e)
        return 1


if __name__ == "__main__":
    sys.exit(main())
