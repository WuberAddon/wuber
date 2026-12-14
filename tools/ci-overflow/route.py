#!/usr/bin/env python3
"""ci.yml job "route": run the heavy checks here (home) or in the overflow repository (garage)?

Repository variable CI_OVERFLOW (the one switch):
  off or unset  always home: everything runs on WuberAddon/wuber's own runners, exactly as before the overflow
  on            garage only while our own runners are busy (a queued run, or not room for another 33 jobs)
  always        garage whenever the overflow can take it (for tests)
Always home, whatever the switch says: forks (the dispatcher only serves this repository's own branches), release
pull requests and runs other than pull_request or push to main, a commit whose checks-heavy.yml differs from the one the
overflow calls, an overflow repository that cannot be read or whose overflow.yml differs from tools/ci-overflow/overflow.yml,
and an overflow already running CI_OVERFLOW_MAX_RUNS (default 2) borrowed runs.
A route job can wait a long time for one of our own runners when they are all busy, so the watcher on the maintainer's PC
may already have started the overflow run of this very run and commit (same name); then route adopts it (after the same
checks) instead of starting a second one.
On "garage" it otherwise starts the overflow run itself (workflow_dispatch of overflow.yml with the secret OVERFLOW_DISPATCH_TOKEN,
which can only start and cancel Actions runs in the overflow repository; forks never get it, so they stay home).
Any error here, a missing token or a refused start included, means home: a broken route never blocks a check.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common  # noqa: E402

ACTIVE = ("queued", "in_progress", "waiting", "pending", "requested")


def static_reason(env):
    """Why this run must stay home without asking GitHub anything, or None."""
    mode = (env.get("CI_OVERFLOW") or "off").strip().lower()
    if mode not in ("on", "always"):
        return "CI_OVERFLOW is %s" % (mode or "off")
    if not env.get("OVERFLOW_TOKEN"):
        return "no OVERFLOW_DISPATCH_TOKEN (a fork, or the secret is missing)"
    event = env.get("EVENT", "")
    if event == "pull_request":
        if env.get("HEAD_REPO") != env.get("REPO"):
            return "pull request from another repository (fork)"
        if (env.get("HEAD_REF") or "").startswith("release/"):
            return "release pull request"
        if (env.get("BASE_REF") or "") != "main":
            return "pull request into %s, not main" % env.get("BASE_REF")
    elif event == "push":
        if env.get("REF") != "refs/heads/main":
            return "push to %s" % env.get("REF")
    else:
        return "event %s" % event
    return None


def busy(home_slots, queued_runs, active_jobs):
    """Our own runners are busy when another run waits, or another 33 heavy jobs would not fit next to the running ones."""
    return queued_runs > 0 or active_jobs + common.HEAVY_JOBS > home_slots


def overflow_reason(mirror_text, heavy_ref_blob, local_heavy_blob, active_runs, max_runs):
    if mirror_text is None:
        return "the overflow repository's workflow cannot be read"
    with open(common.MIRROR, encoding="utf-8") as fh:
        if common.normalise(fh.read()) != common.normalise(mirror_text):
            return "the overflow repository's overflow.yml differs from tools/ci-overflow/overflow.yml"
    if heavy_ref_blob != local_heavy_blob:
        return "this commit's checks-heavy.yml differs from the one the overflow calls"
    if active_runs >= max_runs:
        return "the overflow already runs %d borrowed runs (limit %d)" % (active_runs, max_runs)
    return None


def home_load(repo, own_run):
    queued = common.api("repos/%s/actions/runs?status=queued&per_page=100" % repo) or {}
    queued_runs = [r for r in queued.get("workflow_runs", []) if str(r.get("id")) != str(own_run)]
    if queued_runs:
        return len(queued_runs), 0  # busy already: spare the API calls (this run's token allows 1000 an hour)
    running = common.api("repos/%s/actions/runs?status=in_progress&per_page=100" % repo) or {}
    jobs = 0
    for r in running.get("workflow_runs", []):
        if str(r.get("id")) == str(own_run):
            continue
        js = common.api("repos/%s/actions/runs/%s/jobs?per_page=100&filter=latest" % (repo, r["id"])) or {}
        jobs += sum(1 for j in js.get("jobs", []) if j.get("status") in ACTIVE)
    return len(queued_runs), jobs


def overflow_active():
    n = 0
    for status in ("queued", "in_progress"):
        d = common.api("repos/%s/actions/runs?status=%s&per_page=100" % (common.OVERFLOW_REPO, status)) or {}
        n += len(d.get("workflow_runs", []))
    return n


def main(env=os.environ):
    why = static_reason(env)
    if why is None:
        try:
            mode = env.get("CI_OVERFLOW", "").strip().lower()
            mirror = common.api("repos/%s/contents/%s" % (common.OVERFLOW_REPO, common.OVERFLOW_FILE), raw=True)
            ref = common.heavy_ref(mirror) if mirror else None
            ref_blob = common.remote_blob(env["REPO"], common.HEAVY_FILE, ref) if ref else None
            name = common.title(env["REPO"], env["RUN_ID"], env["RUN_ATTEMPT"], env["SHA"])
            existing = common.find_run(name)
            why = overflow_reason(mirror, ref_blob, common.local_blob(common.HEAVY_FILE),
                                  0 if existing else overflow_active(), int(env.get("CI_OVERFLOW_MAX_RUNS") or 2))
            if why is None and existing:
                print("route: overflow (wuber-garage runners); adopted the run already started for us: %s (%s)"
                      % (existing.get("html_url"), name))
                common.output(env, where="garage")
                return 0
            if why is None and mode != "always":
                queued_runs, jobs = home_load(env["REPO"], env.get("RUN_ID"))
                print("home: %d other runs queued, %d jobs queued or running in other runs" % (queued_runs, jobs))
                if not busy(int(env.get("CI_HOME_SLOTS") or 40), queued_runs, jobs):
                    why = "our own runners have room"
        except Exception as e:  # never block a check on the router
            why = "could not decide (%s: %s)" % (type(e).__name__, e)
    if why:
        print("route: home (%s)" % why)
        common.output(env, where="home")
        return 0
    inputs = dispatch_inputs(env)
    try:
        common.api("repos/%s/actions/workflows/overflow.yml/dispatches" % common.OVERFLOW_REPO, method="POST",
                   data={"ref": "main", "inputs": inputs})
    except Exception as e:
        print("::warning title=CI overflow::could not start the overflow run (%s: %s); the checks run here"
              % (type(e).__name__, e))
        common.output(env, where="home")
        return 0
    print("route: overflow (wuber-garage runners); started " + json.dumps(inputs, sort_keys=True))
    common.output(env, where="garage")
    return 0


def dispatch_inputs(env):
    return {"title": common.title(env["REPO"], env["RUN_ID"], env["RUN_ATTEMPT"], env["SHA"]), "sha": env["SHA"],
            "event": env["EVENT"], "base_ref": env.get("BASE_REF") or "", "head_ref": env.get("HEAD_REF") or "",
            "pr_head": env.get("PR_HEAD") or ""}


if __name__ == "__main__":
    sys.exit(main())
