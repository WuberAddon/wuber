#!/usr/bin/env python3
"""ci.yml job "overflow-wait": wait for the overflow run of this commit and pass its result on.

Outputs: result = success | failure | fallback, url, run_id.
  success   the overflow run passed, and it is proven to be ours: the run of tools/ci-overflow/split.yml (same text but
            the @ref) on the overflow repository's main, started by workflow_dispatch, named after this run and commit,
            and it called checks-heavy.yml with the very bytes of this commit's file (referenced_workflows), all
            20 jobs of the overflow's share present and green
  failure   the same proven run failed: a real red, the job fails so all-checks fails (the run's link is printed)
  fallback  no run started in CI_OVERFLOW_START_MINUTES (default 3), or it could not be proven, or it was cancelled,
            or it ran over 90 minutes, or GitHub could not be read: ci.yml's "fallback" job then runs those checks here,
            so a check is never lost
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common  # noqa: E402

POLL = 30
TOTAL_LIMIT = 90 * 60


def proof_problem(run, mirror_text, ref_blob, local_heavy_blob):
    """Why this run cannot be trusted as ours, or None. Pure: the caller fetches the texts."""
    if (run.get("repository") or {}).get("full_name") != common.OVERFLOW_REPO:
        return "not in %s" % common.OVERFLOW_REPO
    if run.get("path") != common.OVERFLOW_FILE:
        return "not the run of %s (%s)" % (common.OVERFLOW_FILE, run.get("path"))
    if run.get("event") != "workflow_dispatch":
        return "not started by workflow_dispatch (%s)" % run.get("event")
    if run.get("head_branch") != "main":
        return "not on the overflow repository's main (%s)" % run.get("head_branch")
    if mirror_text is None:
        return "its split.yml cannot be read"
    with open(common.MIRROR, encoding="utf-8") as fh:
        if common.normalise(fh.read()) != common.normalise(mirror_text):
            return "its split.yml differs from tools/ci-overflow/split.yml"
    if ref_blob is None:
        return "it did not call %s" % common.HEAVY_USES
    if ref_blob != local_heavy_blob:
        return "it called another checks-heavy.yml than this commit's"
    return None


def heavy_ref_blob(run, repo):
    for w in run.get("referenced_workflows") or []:
        path = w.get("path", "")
        if path.split("@")[0] == common.HEAVY_USES and w.get("sha"):
            return common.remote_blob(repo, common.HEAVY_FILE, w["sha"])
    return None


def jobs_problem(jobs):
    heavy = [j for j in jobs if j.get("name", "").startswith("heavy / ")]
    ran = [j for j in heavy if j.get("conclusion") != "skipped"]  # the home share's jobs never appear here as run
    if len(ran) < common.OVERFLOW_JOBS:
        return "only %d of the %d heavy jobs of the overflow's share ran" % (len(ran), common.OVERFLOW_JOBS)
    bad = [j["name"] for j in ran if j.get("conclusion") != "success"]
    return ("not green: " + ", ".join(bad)) if bad else None


def main(env=os.environ, sleep=time.sleep, clock=time.monotonic):
    name = common.title(env["REPO"], env["RUN_ID"], env["RUN_ATTEMPT"], env["SHA"])
    start_limit = float(env.get("CI_OVERFLOW_START_MINUTES") or 3) * 60
    local_heavy = common.local_blob(common.HEAVY_FILE)
    t0 = clock()
    proven = False
    print("waiting for the overflow run named: " + name)
    while True:
        waited = clock() - t0
        try:
            run = common.find_run(name)
        except Exception as e:  # GitHub hiccup: try again, the limits below still apply
            print("could not list the overflow runs (%s); trying again" % e)
            run = None
        if run is None:
            if waited > start_limit:
                return fallback(env, "no overflow run in %d min" % (start_limit // 60))
            sleep(POLL)
            continue
        common.output(env, run_id=run["id"], url=run.get("html_url", ""))
        if not proven:
            try:
                mirror = common.api("repos/%s/contents/%s?ref=%s" % (common.OVERFLOW_REPO, common.OVERFLOW_FILE,
                                                                     run.get("head_sha")), raw=True)
                problem = proof_problem(run, mirror, heavy_ref_blob(run, env["REPO"]), local_heavy)
            except Exception as e:
                problem = "could not check it (%s)" % e
            if problem and waited <= start_limit and "did not call" in problem:
                sleep(POLL)  # referenced_workflows can appear a little after the run
                continue
            if problem:
                return fallback(env, "the overflow run %s cannot be trusted: %s" % (run.get("html_url"), problem), run)
            proven = True
            print("overflow run %s: proven (same split.yml, same checks-heavy.yml, this commit)" % run.get("html_url"))
        status = run.get("status")
        if status == "completed":
            try:
                d = common.api("repos/%s/actions/runs/%s/jobs?per_page=100&filter=latest"
                               % (common.OVERFLOW_REPO, run["id"])) or {}
            except Exception as e:
                if run.get("conclusion") != "failure":  # a real red stays red; anything else runs here again
                    return fallback(env, "could not read the overflow run's jobs (%s)" % e)
                print("could not read the overflow run's jobs (%s)" % e)
                d = {}
            jobs = d.get("jobs", [])
            for j in sorted(jobs, key=lambda j: j.get("name", "")):
                print("  %-55s %s" % (j.get("name"), j.get("conclusion")))
            if run.get("conclusion") == "success":
                problem = jobs_problem(jobs)
                if problem:
                    return fallback(env, "the overflow run passed but " + problem)
                common.output(env, result="success")
                print("OVERFLOW PASSED: %s" % run.get("html_url"))
                return 0
            if run.get("conclusion") == "failure":
                common.output(env, result="failure")
                print("OVERFLOW FAILED: the heavy checks of this commit failed in %s" % run.get("html_url"))
                return 1
            return fallback(env, "the overflow run ended %s" % run.get("conclusion"))
        if status in ("queued", "waiting", "pending", "requested") and waited > start_limit:
            return fallback(env, "the overflow run had not started after %d min" % (start_limit // 60), run)
        if waited > TOTAL_LIMIT:
            return fallback(env, "the overflow run took over %d min" % (TOTAL_LIMIT // 60), run)
        sleep(POLL)


def fallback(env, why, run=None):
    print("FALLBACK: %s; the heavy checks run on our own runners instead" % why)
    if run and run.get("status") != "completed" and run.get("repository", {}).get("full_name") == common.OVERFLOW_REPO:
        try:  # free the garage's runners: this run's result will not be used
            common.api("repos/%s/actions/runs/%s/cancel" % (common.OVERFLOW_REPO, run["id"]), method="POST")
            print("cancelled the overflow run %s" % run.get("html_url"))
        except Exception as e:
            print("could not cancel the overflow run (%s)" % e)
    common.output(env, result="fallback")
    return 0


def run(env=os.environ):
    """main(), but whatever goes wrong while waiting means fallback: the checks run at home, a good change never fails."""
    try:
        return main(env)
    except Exception as e:
        return fallback(env, "waiting for the overflow broke (%s: %s)" % (type(e).__name__, e))


if __name__ == "__main__":
    sys.exit(run())
