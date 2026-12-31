#!/usr/bin/env python3
"""ci.yml job "all-checks": pass only when every check passed on this commit, here or in the proven overflow run.

Env: EVENT, HEAD_REF, QUICK, QUICK_CHANGED, HEAVY, FALLBACK (needs.<job>.result), HEAVY_NEEDED (quick's output "heavy":
"no" for a docs-only pull request, whose heavy jobs are skipped), WHERE (route's output), WAIT (overflow-wait's result),
REMOTE (overflow-wait's output result), REMOTE_URL. "heavy" (all the jobs, or the home share of a split run) must always
be "success" otherwise. A split run (WHERE garage) also needs the overflow's share: proven and passed there, or passed
in "fallback" here. A release run is never split and never skipped. LAYOUT (the output of "reuse"): "leaned" = the layout jobs of an earlier
push stand for this one, only ever in a release run; the next step of all-checks looks at that run again (tools/ci-reuse.py).
Anything else fails.
"""
import os
import sys


def problems(env):
    out = []
    event = env.get("EVENT", "")
    if env.get("QUICK") != "success":
        out.append("quick: %s" % env.get("QUICK"))
    qc = env.get("QUICK_CHANGED")
    if event == "pull_request":
        if qc != "success":
            out.append("quick-changed: %s" % qc)
    elif qc not in ("success", "skipped"):  # quick-changed only runs for pull requests
        out.append("quick-changed: %s" % qc)
    heavy = env.get("HEAVY")
    release = (env.get("HEAD_REF") or "").startswith("release/")
    if env.get("LAYOUT") == "leaned" and not (event == "pull_request" and release):
        out.append("the layout jobs were left out, and this is no release pull request")
    if event == "pull_request" and env.get("HEAVY_NEEDED") == "no" and heavy == "skipped" and not release:
        pass  # a docs-only pull request: quick's tools/ci-scope.py said no heavy checks
    else:
        split = env.get("WHERE") == "garage"
        away = env.get("WAIT") == "success" and env.get("REMOTE") == "success"
        home_again = env.get("FALLBACK") == "success" and env.get("REMOTE") != "failure"
        if heavy != "success" or (split and (release or not (away or home_again))):
            out.append("heavy checks: here %s, overflow %s/%s, fallback here %s"
                       % (heavy, env.get("WAIT") or "-", env.get("REMOTE") or "-", env.get("FALLBACK") or "-"))
    return out


def main(env=os.environ):
    where = "our own runners"
    if env.get("WHERE") == "garage" and env.get("REMOTE") == "success":
        where = "our own runners and the overflow run " + env.get("REMOTE_URL", "")
    if env.get("HEAVY_NEEDED") == "no" and env.get("HEAVY") == "skipped":
        where = "no runner (docs only)"
    print("event: %s; quick %s, quick-changed %s; heavy checks on %s" % (
        env.get("EVENT"), env.get("QUICK"), env.get("QUICK_CHANGED"), where))
    bad = problems(env)
    for p in bad:
        print("a job did not succeed (%s)" % p)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
