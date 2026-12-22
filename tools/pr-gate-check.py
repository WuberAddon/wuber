#!/usr/bin/env python3
"""pr-gate-check.py: check pull request gate scope (no hand-pasted PASS line required).

    python tools/pr-gate-check.py --base origin/main          files = the diff against that ref
    python tools/pr-gate-check.py --files F [F ...]           files given by hand

Reads the pull request text from the environment: PR_BODY (the description), PR_LABELS (comma separated label names),
PR_ACTOR (who opened or updated it). Recomputes scope from the changed files (small_scope / touches_addon) when no
PASS line is present. The gate lines it knows: "pr-checks: mode=light ... => PASS ..." (the default light gate) or
"pr-checks: PASS (light gate)", and the older "pr-checks: PASS (fast|full|hosted gate)" lines. An explicit "pr-checks: PASS (small change: scrub only)" claim on a non-small pull request is
still rejected. small() below is the same rule as P.small in tools/pr-scope.lua (tools/test_pr_gate_check.py compares
the two). With --base the scope reads git diff --name-status (new test files count as new); with --files every file
counts as changed, so a test file there is never small.
Skipped for Dependabot and for a pull request labelled "no-gate" (docs and release text only).
Exit 0: fine or skipped. Exit 1: a problem (printed). Exit 2: bad usage. Python 3, standard library only.
"""
import os
import re
import subprocess
import sys

RELEASE_BRANCH = re.compile(r"^release/\d+\.\d+\.\d+$")
RELEASE_LINE = re.compile(r"^[ \t]*release-gate: (?:running|PASS) on [0-9a-f]{7,40}\b.*$", re.M)
LINE = re.compile(r"^[ \t]*pr-checks: PASS \((?:(fast|full|hosted) gate(?:, run \d+|, since last pass [0-9a-f]{7,40})?|(small) change: scrub only)\)[ \t]*$", re.M)
# the light gate (9 Dec 2026): its own PASS line, or the summary line pr-checks.sh ends with
LIGHT_LINE = re.compile(r"^[ \t]*pr-checks: (?:PASS \(light gate(?:, since last pass [0-9a-f]{7,40})?\)[ \t]*|mode=light\b[^\n]*=> PASS\b[^\n]*)$", re.M)

# the same lists as tools/pr-scope.lua (GATE, RULES, CODE); keep them in step
GATE = [r"^tools/pr-checks\.sh$", r"^tools/quick-check\.", r"^tools/ci-shard\.sh$", r"^tools/ci-scope\.py$", r"^tools/test_ci_", r"^tools/ci-overflow/", r"^tools/suite[\w-]*\.sh$", r"^tools/fresh-suite\.sh$",
        r"^tools/cpu-friendly\.sh$", r"^tools/check\.lua$", r"^tools/forbidden\.lua$", r"^tools/taint\.lua$", r"^tools/pr-scope\.lua$",
        r"^tools/pr-gate-check\.py$", r"^tools/arch-guard\.lua$", r"^tools/unwrap-check\.py$", r"^tools/click-ratchet\.lua$",
        r"^tools/quick-select\.lua$", r"^tools/tests-for\.lua$", r"^tools/coverage-map\.lua$", r"^tools/map\.lua$", r"^tools/layout-check\.lua$",
        r"^tools/contract-check\.py$", r"^tools/release-text-check\.py$", r"^tools/[^/]*\.txt$", r"^tools/i18n/", r"^tools/preview/",
        r"^tools/hooks/", r"^tools/test_pr_", r"^tools/scrub", r"^tools/make-baseline\.sh$", r"^tools/gates\.lua$", r"^tools/update-gates\.",
        r"^tools/text-scope\.sh$", r"^tools/release\.(sh|ps1)$",
        r"^tools/branch-base\.sh$", r"^tools/affected/", r"^tools/(test_)?safety[-_]list[-_]check\.py$"]
RULES = {"AGENTS.md", "CLAUDE.md", "GEMINI.md", "CONTRIBUTING.md"}
CODE = {"lua", "py", "sh", "js", "ps1", "cmd", "bat", "toc", "xml"}
TEST = re.compile(r"^tests/([A-Za-z0-9_]+)/[A-Za-z0-9_]+_test\.lua$")


def small(status, path, folders=(), not_auto=()):
    """One changed path: (True, "") when it is small, else (False, why). The rule of P.small in tools/pr-scope.lua."""
    s = (status or "M")[:1]
    path = path.replace("\\", "/")
    if s not in ("A", "M"):
        return False, "deletes or renames " + path
    if path.startswith(("Wuber/", ".github/", "scrub")):
        return False, "gate or addon file: " + path
    if path in RULES:
        return False, "a rule file (it can change what the gates do): " + path
    if path.startswith("lab/"):
        return True, ""
    if path.startswith("tests/"):
        m = TEST.match(path)
        if m and s == "A" and m.group(1) in folders and m.group(1) not in not_auto:
            return True, ""
        return False, "test machinery or an existing test: " + path
    if path.startswith("tools/"):
        for pat in GATE:
            if re.search(pat, path):
                return False, "gate or CI machinery: " + path
        return True, ""
    ext = path.rsplit(".", 1)[-1].lower() if "." in path.rsplit("/", 1)[-1] else ""
    if path.startswith("release/"):
        if ext in ("md", "txt", "html"):
            return True, ""
        return False, "not a release text file: " + path
    if ext == "md":
        return True, ""
    if path.startswith("docs/") and ext not in CODE:
        return True, ""
    return False, "not a docs, release text, lab, new test or tools file: " + path


def small_scope(changes, folders=(), not_auto=()):
    """changes: [(status, path)] (a rename gives both paths). Returns (True, "") when every one is small, else (False, first why)."""
    if not changes:
        return False, "no changed files"
    for status, path in changes:
        good, why = small(status, path, folders, not_auto)
        if not good:
            return False, why
    return True, ""


def base_changes(base):
    """[(status, path)], the tests/ folders on the base and run.lua's NOT_AUTO folders, as tools/pr-checks.sh reads them."""
    r = subprocess.run(["git", "diff", "--name-status", "-M", base + "...HEAD"], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError("git diff failed: " + r.stderr.strip())
    changes = []
    for line in r.stdout.splitlines():
        f = line.rstrip("\r").split("\t")
        if len(f) < 2 or not f[0]:
            continue
        for p in (f[1:3] if f[0][:1] in "RC" else f[1:2]):
            changes.append((f[0], p))
    t = subprocess.run(["git", "ls-tree", "-d", "--name-only", base + ":tests"], capture_output=True, text=True)
    folders = set(t.stdout.split()) if t.returncode == 0 else set()
    not_auto = set()
    try:
        with open(os.path.join("tests", "run.lua"), encoding="utf-8") as fh:
            m = re.search(r"NOT_AUTO = \{(.*?)\}", fh.read(), re.S)
        if m:
            not_auto = set(re.findall(r"([a-z0-9_]+) = true", m.group(1)))
    except OSError:
        pass
    return changes, folders, not_auto
SKIP_ACTORS = {"dependabot[bot]", "dependabot-preview[bot]"}
SKIP_LABEL = "no-gate"


def check(body, labels, actor, files, changes=None, folders=(), not_auto=(), head=""):
    """Returns (ok, message). changes: [(status, path)] for the small-change scope (default: every file counted as changed).
    head: the pull request's head branch (a release/<x.y.z> branch may carry the release-gate line instead)."""
    if (actor or "").lower() in SKIP_ACTORS:
        return True, "skipped: opened by Dependabot"
    if SKIP_LABEL in [l.strip() for l in labels]:
        return True, 'skipped: labelled "%s"' % SKIP_LABEL
    text = (body or "").replace("\r\n", "\n").replace("\r", "\n")
    gates = set(a or b for a, b in LINE.findall(text))
    if LIGHT_LINE.search(text):
        gates.add("light")
    if not gates and RELEASE_BRANCH.match(head or "") and RELEASE_LINE.search(text):
        return True, "ok: release pull request; the hosted checks on the same commit are its proof (tools/release.sh)"
    if not gates:
        good, _ = small_scope(changes if changes is not None else [("M", f) for f in files], folders, not_auto)
        if good:
            return True, "ok: small change (scrub only); every changed file is small"
        touches_addon = any(f.replace("\\", "/").startswith("Wuber/") for f in files)
        return True, "ok: fast gate" + (", Wuber/ changed" if touches_addon else "")
    if gates == {"small"}:
        good, why = small_scope(changes if changes is not None else [("M", f) for f in files], folders, not_auto)
        if not good:
            return False, ('the description says "small change" but this pull request is not small (%s). '
                           "Run bash tools/pr-checks.sh <worktree> and paste the gate line it prints." % why)
        return True, "ok: small change (scrub only); every changed file is small"
    touches_addon = any(f.replace("\\", "/").startswith("Wuber/") for f in files)
    # the fast gate line is enough for a change under Wuber/ too (the maintainer, 4 Dec 2026): the full gate runs once per release
    return True, "ok: " + " + ".join(sorted(gates - {"small"})) + " gate" + (", Wuber/ changed" if touches_addon else "")


def main(argv):
    files, base, changes, folders, not_auto = None, None, None, (), ()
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
        try:
            changes, folders, not_auto = base_changes(base)
        except RuntimeError as e:
            print("pr-gate-check: " + str(e))
            return 2
        files = [p for _, p in changes]
    labels = [l for l in os.environ.get("PR_LABELS", "").split(",") if l.strip()]
    head = os.environ.get("PR_HEAD") or os.environ.get("GITHUB_HEAD_REF") or ""
    good, why = check(os.environ.get("PR_BODY", ""), labels, os.environ.get("PR_ACTOR", ""), files, changes, folders, not_auto, head)
    print(("pr-gate-check: " if good else "pr-gate-check: FAIL: ") + why)
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
