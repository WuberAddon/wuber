#!/usr/bin/env python3
"""ci.yml job "all-checks": pass only when every check passed on this commit, here or in the proven overflow run.

Env: EVENT, QUICK, QUICK_CHANGED, HEAVY (needs.<job>.result), HEAVY_NEEDED (quick's output "heavy": "no" for a docs-only
pull request, whose "heavy" is skipped), WHERE (route's output), WAIT (overflow-wait's result),
REMOTE (overflow-wait's output result), REMOTE_URL. A skipped "heavy" counts only when route sent the run to the
overflow and overflow-wait proved and passed it; anything else that is not "success" fails.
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
    if event == "pull_request" and env.get("HEAVY_NEEDED") == "no" and heavy == "skipped" and not release:
        pass  # a docs-only pull request: quick's tools/ci-scope.py said no heavy checks
    elif heavy == "success":
        pass  # ran here
    elif (not release and heavy == "skipped" and env.get("WHERE") == "garage" and env.get("WAIT") == "success"
          and env.get("REMOTE") == "success"):
        pass  # ran in the proven overflow run
    else:
        out.append("heavy checks: here %s, overflow %s/%s" % (heavy, env.get("WAIT") or "-", env.get("REMOTE") or "-"))
    return out


def main(env=os.environ):
    where = "the overflow run " + env.get("REMOTE_URL", "") if env.get("HEAVY") == "skipped" else "our own runners"
    if env.get("HEAVY_NEEDED") == "no":
        where = "no runner (docs only)"
    print("event: %s; quick %s, quick-changed %s; heavy checks on %s" % (
        env.get("EVENT"), env.get("QUICK"), env.get("QUICK_CHANGED"), where))
    bad = problems(env)
    for p in bad:
        print("a job did not succeed (%s)" % p)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
