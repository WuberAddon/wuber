#!/usr/bin/env python3
"""ci.yml job "route": run all the heavy checks here (home), or split them with the overflow repository (garage)?

Repository variable CI_OVERFLOW (the one switch):
  off or unset   always home: everything runs on WuberAddon/wuber's own runners
  on or always   split whenever the overflow can take it: 13 jobs here and 20 there at the same time, however busy or
                 idle our own runners are, so both pools fill together
Always home, whatever the switch says: forks, release pull requests, pull requests into a branch that is neither main nor
a long branch (tools/long-branches.txt), runs other than pull_request or push to main, a dispatcher whose heartbeat (variable CI_OVERFLOW_HEARTBEAT, seconds since 1970) was
over 2 minutes old when this run started, a commit whose checks-heavy.yml differs from the one the overflow calls, an
overflow repository that cannot be read or whose split.yml differs from tools/ci-overflow/split.yml, and an overflow
already running CI_OVERFLOW_MAX_RUNS (default 4) borrowed runs.
A route job can wait a long time for one of our own runners, so the dispatcher on the maintainer's PC may already have
started the overflow run of this very run and commit (same name); then route adopts it (after the same checks).
Otherwise it starts the run itself (workflow_dispatch of split.yml with the secret OVERFLOW_DISPATCH_TOKEN, which can
only start and cancel Actions runs in the overflow repository; forks never get it, so they stay home).
Any error here, a missing token or a refused start included, means home: a broken route never blocks a check.
"""
import datetime
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common  # noqa: E402

STALE_SECONDS = 120


def static_reason(env):
    """Why this run must stay home without asking GitHub anything, or None."""
    mode = (env.get("CI_OVERFLOW") or "off").strip().lower()
    if mode not in ("on", "always"):
        return "CI_OVERFLOW is %s" % (mode or "off")
    if not env.get("OVERFLOW_TOKEN"):
        return "no OVERFLOW_DISPATCH_TOKEN (a fork, or the secret is missing)"
    event = env.get("EVENT", "")
    if (env.get("HEAD_REF") or "").startswith("release/"):
        return "release pull request"
    if event == "pull_request":
        if env.get("HEAD_REPO") != env.get("REPO"):
            return "pull request from another repository (fork)"
        base = env.get("BASE_REF") or ""
        if base != "main" and base not in common.long_branches():
            return "pull request into %s, not main or a long branch" % base
    elif event == "push":
        if env.get("REF") != "refs/heads/main":
            return "push to %s" % env.get("REF")
    else:
        return "event %s" % event
    return None


def stale(heartbeat, started_at):
    """True when the dispatcher's heartbeat was over 2 minutes old when this run attempt started (GitHub reads repository
    variables when a run is queued, so the run's own start is the time to compare with, not now), or is not there."""
    try:
        beat = float(heartbeat)
        start = datetime.datetime.fromisoformat(started_at.replace("Z", "+00:00")).timestamp()
    except (TypeError, ValueError, AttributeError):
        return True
    return start - beat > STALE_SECONDS


def overflow_reason(mirror_text, heavy_ref_blob, local_heavy_blob, active_runs, max_runs):
    if mirror_text is None:
        return "the overflow repository's workflow cannot be read"
    with open(common.MIRROR, encoding="utf-8") as fh:
        if common.normalise(fh.read()) != common.normalise(mirror_text):
            return "the overflow repository's split.yml differs from tools/ci-overflow/split.yml"
    if heavy_ref_blob != local_heavy_blob:
        return "this commit's checks-heavy.yml differs from the one the overflow calls"
    if active_runs >= max_runs:
        return "the overflow already runs %d borrowed runs (limit %d)" % (active_runs, max_runs)
    return None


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
            own = common.api("repos/%s/actions/runs/%s" % (env["REPO"], env["RUN_ID"])) or {}
            if stale(env.get("CI_OVERFLOW_HEARTBEAT"), own.get("run_started_at")):
                why = "the dispatcher's heartbeat is stale"
        except Exception as e:  # never block a check on the router
            why = "could not decide (%s: %s)" % (type(e).__name__, e)
    if why is None:
        try:
            mirror = common.api("repos/%s/contents/%s" % (common.OVERFLOW_REPO, common.OVERFLOW_FILE), raw=True)
            ref = common.heavy_ref(mirror) if mirror else None
            ref_blob = common.remote_blob(env["REPO"], common.HEAVY_FILE, ref) if ref else None
            name = common.title(env["REPO"], env["RUN_ID"], env["RUN_ATTEMPT"], env["SHA"])
            existing = common.find_run(name)
            why = overflow_reason(mirror, ref_blob, common.local_blob(common.HEAVY_FILE),
                                  0 if existing else overflow_active(), int(env.get("CI_OVERFLOW_MAX_RUNS") or 4))
            if why is None and existing:
                print("route: overflow (wuber-garage runners); adopted the run already started for us: %s (%s)"
                      % (existing.get("html_url"), name))
                common.output(env, where="garage")
                return 0
        except Exception as e:  # never block a check on the router
            why = "could not decide (%s: %s)" % (type(e).__name__, e)
    if why:
        print("route: home (%s)" % why)
        common.output(env, where="home")
        return 0
    inputs = dispatch_inputs(env)
    try:
        common.api("repos/%s/actions/workflows/split.yml/dispatches" % common.OVERFLOW_REPO, method="POST",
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
