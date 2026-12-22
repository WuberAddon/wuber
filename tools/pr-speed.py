#!/usr/bin/env python3
"""How quick is a small screen change, and how often do the checks go red? Six numbers, always measured the same way.

  python tools/pr-speed.py --since 2026-12-02 --until 2026-12-22 [--base main ...] [--ref origin/main] [--out FILE] [--json FILE]

Needs git (with the history of --ref) and gh, logged in. It only reads. Dates are UTC days: --since is in, --until is not. The same
script, unchanged, measures at the start, after each milestone and after the release; a changed definition means measuring the start again.

WORDS
  screen line        a line added or removed in a Lua file under Wuber/UI/ or Wuber/Theme/.
  test line          a line added or removed under tests/ or tools/, but not in tests/fixtures/ (recorded data) and not in the choice
                     map or time lists.
  other addon code   any other file under Wuber/. Words are counted apart: a file under Wuber/Locales/ holds only words.
  small change       a merged pull request into --base with 1 to 40 screen lines. Three groups, from strict to wide:
                       strict      no other file under Wuber/ at all
                       with words  Wuber/Locales/ may change too (a new label needs its nine languages), nothing else  <- the headline
                       any         whatever else it changes
                     Pull requests from release/... branches and by bots are left out of all three.
  run                a finished run of the workflow "checks" (ci.yml) for a pull request, cancelled runs left out. It is red when
                     its conclusion is anything but success, and also when it was started again ("Re-run") after a red attempt: GitHub
                     then shows only the last attempt, so the earlier ones are asked for one by one.
  fit file           a list or scene the layout and text-fit checks make a screen change edit by hand: tests/locale/fit_*,
                     tests/layout/* that is no *_test.lua, tests/click-ratchet.txt, tests/fixtures/scene-budgets.lua.
NUMBERS
  1  opened to first green, the middle       minutes from a small change's opening to the end of its first green run (median).
  2  opened to first green, slowest tenth    the 90th percentile of the same (between two values: in proportion).
     A small change that never had a green run is counted and told, and is in neither.
  3  share with a red run                    small changes with one red run or more / all small changes that had a run.
  4  test lines for each screen line         over all small changes: test lines / screen lines. And the same for commits: not merges,
                                             on --ref, 1 to 40 screen lines, no other addon code (words may change).
  5  share of runs that are red              red runs / all finished runs, over every pull request into --base, merged or not, release
                                             branches too.
  6  share of screen commits that edit fit files   commits (not merges, on --ref) with a screen line or more that also change a fit file.
LIMITS
  A pull request opened early as a draft counts from its opening. GitHub names at most 100 files a pull request in one answer; the rest
  is asked for. Runs belong to a pull request by its branch and the time between its opening and its end (GitHub empties the direct link).
"""
import argparse
import datetime as dt
import json
import re
import subprocess
import sys

SCREEN = re.compile(r"^Wuber/(UI|Theme)/.*\.lua$")
WORDS = re.compile(r"^Wuber/Locales/")
TEST = re.compile(r"^(tests|tools)/(?!fixtures/)")
FIT = re.compile(r"^tests/(locale/fit_[^/]*|layout/(?!.*_test\.lua$).*|click-ratchet\.txt|fixtures/scene-budgets\.lua)$")
SMALL = 40


def run(*cmd):
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode:
        sys.exit("pr-speed: %s failed: %s" % (cmd[0], p.stderr.decode("utf-8", "replace").strip()[:300]))
    return p.stdout.decode("utf-8", "replace")


def when(text):
    return dt.datetime.fromisoformat(text.replace("Z", "+00:00"))


def sums(files):
    """[(path, lines)] -> screen lines, test lines, words changed?, other addon code changed?, fit file changed?"""
    screen = sum(n for p, n in files if SCREEN.match(p))
    test = sum(n for p, n in files if TEST.match(p))
    words = any(WORDS.match(p) for p, _ in files)
    other = any(p.startswith("Wuber/") and not SCREEN.match(p) and not WORDS.match(p) for p, _ in files)
    return screen, test, words, other, any(FIT.match(p) for p, _ in files)


def groups(screen, words, other):
    if not 1 <= screen <= SMALL:
        return []
    return ["any"] + (["with words"] if not other else []) + (["strict"] if not other and not words else [])


def percentile(values, share):
    """between the two nearest values, in proportion; None for no value"""
    v = sorted(values)
    if not v:
        return None
    at = (len(v) - 1) * share
    low = int(at)
    return v[low] + (v[min(low + 1, len(v) - 1)] - v[low]) * (at - low)


PRS = """query($q: String!, $after: String) { search(query: $q, type: ISSUE, first: 25, after: $after) { pageInfo { hasNextPage endCursor }
 nodes { ... on PullRequest { number createdAt mergedAt headRefName baseRefName author { __typename login }
  files(first: 100) { totalCount nodes { path additions deletions } } } } } }"""


def pull_requests(repo, base, since, until):
    out, day = [], since
    while day < until:  # (a search answers with 1000 at most: a week at a time)
        end = min(day + dt.timedelta(days=7), until)
        q = "repo:%s is:pr is:merged base:%s merged:%s..%s" % (repo, base, day.isoformat(), (end - dt.timedelta(days=1)).isoformat())
        after = None
        while True:
            cmd = ["gh", "api", "graphql", "-f", "query=" + PRS, "-f", "q=" + q] + (["-f", "after=" + after] if after else [])
            d = json.loads(run(*cmd))["data"]["search"]
            for n in d["nodes"]:
                files = [(f["path"], f["additions"] + f["deletions"]) for f in n["files"]["nodes"]]
                if n["files"]["totalCount"] > len(files):
                    files = [(f["filename"], f["additions"] + f["deletions"]) for page in json.loads(run(
                        "gh", "api", "--paginate", "--slurp", "repos/%s/pulls/%d/files?per_page=100" % (repo, n["number"]))) for f in page]
                n["files"] = files
                out.append(n)
            if not d["pageInfo"]["hasNextPage"]:
                break
            after = d["pageInfo"]["endCursor"]
        day = end
    return out


HEADS = """query($q: String!, $after: String) { search(query: $q, type: ISSUE, first: 100, after: $after) { pageInfo { hasNextPage endCursor }
 nodes { ... on PullRequest { createdAt closedAt headRefName } } } }"""


def opened_heads(repo, base, since, until):
    """[(branch, opened, ended or None)] of every pull request into base opened in the days, merged or not"""
    out, day = [], since
    while day < until:
        q, after = "repo:%s is:pr base:%s created:%s" % (repo, base, day.isoformat()), None
        while True:
            d = json.loads(run("gh", "api", "graphql", "-f", "query=" + HEADS, "-f", "q=" + q, *(["-f", "after=" + after] if after else [])))
            d = d["data"]["search"]
            out += [(n["headRefName"], when(n["createdAt"]), when(n["closedAt"]) if n["closedAt"] else None) for n in d["nodes"]]
            if not d["pageInfo"]["hasNextPage"]:
                break
            after = d["pageInfo"]["endCursor"]
        day += dt.timedelta(days=1)
    return out


def of_heads(runs, heads):
    """the runs that belong to one of those pull requests: its branch, and started while it was open"""
    by = {}
    for branch, opened, ended in heads:
        by.setdefault(branch, []).append((opened - dt.timedelta(minutes=1), ended))
    return [r for r in runs if any(o <= r["start"] and (e is None or r["start"] <= e) for o, e in by.get(r["branch"], []))]


def red_before(repo, rid, attempts, get=None):
    """Whether an attempt before the last one ended red. (GitHub's list of runs tells only of the last attempt.)"""
    get = get or (lambda n: json.loads(run("gh", "api", "repos/%s/actions/runs/%d/attempts/%d" % (repo, rid, n))))
    return any(get(n)["conclusion"] not in ("success", "cancelled", "skipped", None) for n in range(1, attempts))


def finished_runs(repo, since, until):
    out, day = {}, since
    while day < until:
        page = 1
        while True:
            d = json.loads(run("gh", "api", "repos/%s/actions/workflows/ci.yml/runs?event=pull_request&created=%s&per_page=100&page=%d"
                               % (repo, day.isoformat(), page)))
            for r in d["workflow_runs"]:
                if r["status"] == "completed" and r["conclusion"] not in ("cancelled", "skipped", None):
                    out[r["id"]] = {"id": r["id"], "branch": r["head_branch"], "repo": (r.get("head_repository") or {}).get("full_name"),
                                    "start": when(r["created_at"]), "end": when(r["updated_at"]), "green": r["conclusion"] == "success",
                                    "red": r["conclusion"] != "success" or red_before(repo, r["id"], r.get("run_attempt") or 1)}
            if page * 100 >= min(d["total_count"], 1000):
                break
            page += 1
        day += dt.timedelta(days=1)
    return list(out.values())


def commits(ref, since, until):
    text = run("git", "log", "--no-merges", "--no-renames", "--numstat", "--format=@%H", "--since=%sT00:00:00Z" % since, "--until=%sT00:00:00Z" % until, ref)
    out, cur = [], None
    for line in text.splitlines():
        if line.startswith("@"):
            cur = []
            out.append(cur)
        elif line.strip():
            a, d, path = line.split("\t", 2)
            cur.append((path, (int(a) + int(d)) if a != "-" else 0))
    return out


def measure(prs, runs, commit_files, base_runs):
    """The numbers, from plain lists (tools/test_pr_speed.py). base_runs: the runs number 5 counts."""
    by_branch = {}
    for r in runs:
        by_branch.setdefault(r["branch"], []).append(r)
    res = {"groups": {}, "pull_requests": len(prs)}
    small = {"strict": [], "with words": [], "any": []}
    for p in prs:
        opened, ended = when(p["createdAt"]), when(p["mergedAt"])
        mine = [r for r in by_branch.get(p["headRefName"], []) if opened - dt.timedelta(minutes=1) <= r["start"] <= ended]
        if p["headRefName"].startswith("release/") or (p.get("author") or {}).get("__typename") == "Bot":
            continue
        screen, test, words, other, _ = sums(p["files"])
        greens = [r["end"] for r in mine if r["green"]]
        row = {"number": p["number"], "screen": screen, "test": test, "runs": len(mine), "red": sum(r["red"] for r in mine),
               "minutes": (min(greens) - opened).total_seconds() / 60 if greens else None}
        for g in groups(screen, words, other):
            small[g].append(row)
    for g, rows in small.items():
        ran = [r for r in rows if r["runs"]]
        times = [r["minutes"] for r in rows if r["minutes"] is not None]
        lines = sum(r["screen"] for r in rows)
        res["groups"][g] = {"changes": len(rows), "timed": len(times), "middle": percentile(times, .5), "slowest_tenth": percentile(times, .9),
                            "with_run": len(ran), "with_red": sum(1 for r in ran if r["red"]), "screen_lines": lines,
                            "test_lines": sum(r["test"] for r in rows), "numbers": sorted(r["number"] for r in rows)}
    c = {"small": 0, "screen_lines": 0, "test_lines": 0, "screen_commits": 0, "with_fit": 0, "all": len(commit_files)}
    for files in commit_files:
        screen, test, words, other, fit = sums(files)
        if screen:
            c["screen_commits"] += 1
            c["with_fit"] += fit
        if "with words" in groups(screen, words, other):
            c["small"] += 1
            c["screen_lines"] += screen
            c["test_lines"] += test
    res["commits"] = c
    res["runs"] = {"finished": len(base_runs), "red": sum(r["red"] for r in base_runs)}
    return res


def share(a, b):
    return "%d of %d (%.1f%%)" % (a, b, 100.0 * a / b) if b else "none of 0"


def ratio(a, b):
    return "%.2f to 1 (%d to %d)" % (a / b, a, b) if b else "-"


def minutes(x):
    return "-" if x is None else "%.1f min" % x


def report(res, head):
    g, order = res["groups"], ("with words", "strict", "any")
    row = lambda name, f: "%-46s" % name + "".join("%-30s" % f(g[k]) for k in order).rstrip()
    c, r = res["commits"], res["runs"]
    return "\n".join([
        head, "",
        "%-46s" % "Small screen changes (merged pull requests)" + "".join("%-30s" % k for k in ("with words (headline)", "strict", "any")).rstrip(),
        row("   how many", lambda x: "%d" % x["changes"]),
        row("1  opened to first green, the middle", lambda x: minutes(x["middle"])),
        row("2  opened to first green, slowest tenth", lambda x: minutes(x["slowest_tenth"])),
        row("   with a green run, so timed", lambda x: "%d" % x["timed"]),
        row("3  share with a red run", lambda x: share(x["with_red"], x["with_run"])),
        row("4  test lines for each screen line", lambda x: ratio(x["test_lines"], x["screen_lines"])),
        "   the same for small commits                  %s, %d commits" % (ratio(c["test_lines"], c["screen_lines"]), c["small"]),
        "5  red runs, every pull request                %s" % share(r["red"], r["finished"]),
        "6  screen commits that edit fit files         %s" % share(c["with_fit"], c["screen_commits"]),
        "", "The definitions are in the header of tools/pr-speed.py.", ""])


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--since", required=True, type=dt.date.fromisoformat)
    ap.add_argument("--until", required=True, type=dt.date.fromisoformat)
    ap.add_argument("--base", nargs="+", default=["main"])
    ap.add_argument("--ref", default="origin/main")
    ap.add_argument("--repo", default="WuberAddon/wuber")
    ap.add_argument("--out", help="also write the report here")
    ap.add_argument("--json", help="also write the raw numbers here")
    a = ap.parse_args(argv)
    prs = [p for b in a.base for p in pull_requests(a.repo, b, a.since, a.until)]
    # a pull request merged on the first days may have opened, and run, before them
    first = min([a.since] + [when(p["createdAt"]).date() for p in prs])
    early = max(first, a.since - dt.timedelta(days=14))
    runs = finished_runs(a.repo, early, a.until)
    heads = [h for b in a.base for h in opened_heads(a.repo, b, early, a.until)]
    start = dt.datetime.combine(a.since, dt.time(), dt.timezone.utc)
    res = measure(prs, runs, commits(a.ref, a.since, a.until), of_heads([r for r in runs if r["start"] >= start], heads))
    tip = run("git", "rev-parse", "--short=10", a.ref).strip()
    head = "Wuber pull request speed, %s up to %s (not in it), into %s, commits up to %s" % (a.since, a.until, " and ".join(a.base), tip)
    text = report(res, head)
    print(text)
    if a.out:
        with open(a.out, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    if a.json:
        with open(a.json, "w", encoding="utf-8", newline="\n") as f:
            json.dump(dict(res, since=str(a.since), until=str(a.until), base=a.base, commit=tip), f, indent=1, sort_keys=True)
            f.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
