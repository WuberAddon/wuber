#!/usr/bin/env python3
"""pr-gate-check.py: a pull request must say which local gate it passed.

    python tools/pr-gate-check.py --base origin/main          files = the diff against that ref
    python tools/pr-gate-check.py --files F [F ...]           files given by hand

Reads the pull request text from the environment: PR_BODY (the description), PR_LABELS (comma separated label names),
PR_ACTOR (who opened or updated it). The description must have a line of its own:
    pr-checks: PASS (fast gate)     or     pr-checks: PASS (full gate)
(the first and last words of the summary line of tools/pr-checks.sh). A change under Wuber/ needs the full gate line.
The line may be a Markdown list item ("- ", "* " or "+ " in front) and may sit in backticks; it may not be part of a sentence.
When the words are there but not on a line of their own, the failure says so.
Skipped for Dependabot and for a pull request labelled "no-gate" (docs and release text only).
Exit 0: fine or skipped. Exit 1: a problem (printed). Exit 2: bad usage. Python 3, standard library only.
"""
import os
import re
import subprocess
import sys

# alone on its line; a list marker in front and backticks around it are how Markdown descriptions often carry it
LINE = re.compile(r"^[ \t]*(?:[-*+][ \t]+)?`?pr-checks: PASS \((fast|full) gate\)`?[ \t]*$", re.M)
WORDS = re.compile(r"pr-checks: PASS \((?:fast|full) gate\)")
SKIP_ACTORS = {"dependabot[bot]", "dependabot-preview[bot]"}
SKIP_LABEL = "no-gate"


def check(body, labels, actor, files):
    """Returns (ok, message)."""
    if (actor or "").lower() in SKIP_ACTORS:
        return True, "skipped: opened by Dependabot"
    if SKIP_LABEL in [l.strip() for l in labels]:
        return True, 'skipped: labelled "%s"' % SKIP_LABEL
    text = (body or "").replace("\r\n", "\n").replace("\r", "\n")
    gates = set(LINE.findall(text))
    if not gates and WORDS.search(text):
        return False, ('the description has the words "pr-checks: PASS (... gate)" but not on a line of their own. '
                       "Put the line alone on its line (a list item or backticks are fine), not inside a sentence.")
    if not gates:
        return False, ('the description has no line "pr-checks: PASS (fast gate)" or "pr-checks: PASS (full gate)". '
                       "Run bash tools/pr-checks.sh <worktree> and paste its gate line and PASS into the description.")
    touches_addon = any(f.replace("\\", "/").startswith("Wuber/") for f in files)
    if touches_addon and "full" not in gates:
        return False, ("this change touches Wuber/ but the description only has the fast gate line. "
                       'Run the full gate and paste "pr-checks: PASS (full gate)".')
    return True, "ok: " + " + ".join(sorted(gates)) + " gate" + (", Wuber/ changed" if touches_addon else "")


def main(argv):
    files, base = None, None
    args = list(argv)
    while args:
        a = args.pop(0)
        if a == "--base" and args:
            base = args.pop(0)
        elif a == "--files":
            files = list(args)
            args = []
        else:
            print(__doc__)
            return 2
    if files is None:
        if not base:
            print(__doc__)
            return 2
        r = subprocess.run(["git", "diff", "--name-only", base + "...HEAD"], capture_output=True, text=True)
        if r.returncode != 0:
            print("pr-gate-check: git diff failed: " + r.stderr.strip())
            return 2
        files = [l for l in r.stdout.splitlines() if l.strip()]
    labels = [l for l in os.environ.get("PR_LABELS", "").split(",") if l.strip()]
    good, why = check(os.environ.get("PR_BODY", ""), labels, os.environ.get("PR_ACTOR", ""), files)
    print(("pr-gate-check: " if good else "pr-gate-check: FAIL: ") + why)
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
