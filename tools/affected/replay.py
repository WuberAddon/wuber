#!/usr/bin/env python3
"""Would tools/affected/select.lua have left out a test that went red? Replays real red runs of the hosted checks.

  python tools/affected/replay.py --runs runs.json --clone DIR --out results.json [--cache DIR] [--limit N] [--minutes M]
  python tools/affected/replay.py --report results.json

runs.json: a list of red runs, newest first: {"id", "pr", "merge": the merge commit the run tested, "tests": [names of the failing tests]}
(the run's artifact "failed-merged" and its referenced_workflows hold both). --clone: a scratch clone that has those commits; two
worktrees are made beside it. --cache keeps every run's record, so a changed select.lua is judged again in seconds. For every run, exactly what would have happened on a pull request:
  1. the base is the merge commit's first parent. The test files of the failing tests are recorded there (tools/affected/record.lua,
     only those files) and joined into a map, as the nightly map would have held them;
  2. the selection is asked in the merge commit's own tree;
  3. a failing test whose file is not selected is a MISS.
A run where "everything" was selected proves nothing about the finer rules, so those are counted apart, and for them the finer rules
are asked again with the machinery rule off (--finer): "would the function rules alone have picked it?" is reported, not judged.
A test that fails at the base too (before the change; here, or in the hosted run of the base: "base_red" of the run) is marked "red before": no selection can owe that one to the change.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
LUA = os.environ.get("WUBER_LUA", "lua5.1")
TOOLS = ("chunks.lua", "record.lua", "select.lua")


def sh(cmd, cwd, env=None, timeout=3000):
    p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout,
                       env=dict(os.environ, **(env or {})))
    return p.returncode, p.stdout.decode("utf-8", "replace")


def checkout(tree, commit):
    code, text = sh(["git", "checkout", "-q", "--force", "--detach", commit], tree)
    if code:
        raise RuntimeError("cannot check out %s: %s" % (commit, text[-300:]))
    sh(["git", "clean", "-fdq", "-e", "tests/out"], tree)
    os.makedirs(os.path.join(tree, "tools", "affected"), exist_ok=True)
    os.makedirs(os.path.join(tree, "tests", "out"), exist_ok=True)
    for t in TOOLS:
        shutil.copy(os.path.join(HERE, t), os.path.join(tree, "tools", "affected", t))
    with open(os.path.join(tree, "tests", "safety-tests.txt"), "w", newline="\n") as f:
        f.write("replay/* 0\n")  # the safety list may not help here: it always runs


def part_file(p):
    """a test file's path from the root (tools/affected/chunks.lua, C.partFile)"""
    bits = p.split("/", 2)
    return "Wuber/Features/%s/tests/%s.lua" % (bits[1], bits[2]) if len(bits) == 3 and bits[0] == "features" else "tests/%s.lua" % p


def parts_of(tree, names):
    """test name -> the part (test file) that holds it, in this tree"""
    text = open(os.path.join(tree, "tests", "run.lua"), encoding="utf-8", newline="").read()
    parts = set(re.findall(r'"([\w\-]+(?:/[\w\-]+)*)"', text)) | set(re.findall(r'"/([\w\-/]+)\.lua"', text))
    for d in sorted(os.listdir(os.path.join(tree, "tests"))):
        full = os.path.join(tree, "tests", d)
        if os.path.isdir(full) and d != "out":
            parts |= {d + "/" + f[:-4] for f in os.listdir(full) if f.endswith("_test.lua")}
    parts = sorted(p for p in parts if os.path.isfile(os.path.join(tree, "tests", p + ".lua")) and not p.startswith("lib/"))
    found = {}

    runner = os.path.join(tree, "tests", "run.lua")
    old = "WUBER_LIST_PARTS" not in text  # a tree from before the listing: its runner gets one for the question, a part at a time

    def ask(some):
        if old:
            head = "local function test(name, fn)\n"
            if head not in text or len(some) > 60:
                return
            with open(runner, "w", encoding="utf-8", newline="") as f:
                f.write(text.replace(head, head + '\tif ONLY and not inPart and not ONLY.run then return end io.write("PART\\t", name, "\\n") if true then return end\n', 1))
            try:
                for p in some:
                    _, out = sh([LUA, "tests/run.lua", "--files=" + p], tree)
                    for line in out.splitlines():
                        if line.startswith("PART\t") and line[5:].rstrip("\r") in names:
                            found.setdefault(line[5:].rstrip("\r"), set()).add(p)
            finally:
                with open(runner, "w", encoding="utf-8", newline="") as f:
                    f.write(text)
            return
        for i in range(0, len(some), 200):
            _, out = sh([LUA, "tests/run.lua", "--files=" + ",".join(some[i:i + 200])], tree, {"WUBER_LIST_PARTS": "1"})
            for line in out.splitlines():
                bits = line.rstrip("\r").split("\t", 2)
                if len(bits) == 3 and bits[0] == "PART" and bits[2] in names:
                    found.setdefault(bits[2], set()).add(bits[1])

    # first the files that hold a good piece of the name; every file only for a name still without one
    texts = {p: open(os.path.join(tree, part_file(p)), encoding="utf-8", errors="replace").read() for p in ["run"] + parts}
    likely = set()
    for n in names:
        pieces = [n] + [x for x in (n[:24], n[-24:]) if len(x) == 24]
        for piece in pieces:
            hit = {p for p, t in texts.items() if piece in t.replace('\\"', '"')}
            if hit and len(hit) <= 25:
                likely |= hit
                break
    ask(sorted(likely))
    if names - set(found):
        ask(["run"] + parts)
    return found


def one(run, base_tree, merge_tree, cache):
    merge = run["merge"]
    base = sh(["git", "rev-parse", merge + "^1"], merge_tree)[1].strip()
    checkout(merge_tree, merge)
    names = {t for t in run["tests"] if "DID NOT FINISH" not in t}
    where = parts_of(merge_tree, names)
    res = {"id": run["id"], "pr": run.get("pr"), "base": base, "merge": merge, "tests": len(names), "misses": [], "red_before": [],
           "unknown": sorted(names - set(where))}
    if not where:
        res["verdict"] = "no failing test has a file here"
        return res
    parts = sorted({p for ps in where.values() for p in ps})
    checkout(base_tree, base)
    same = [p for p in parts if p == "run" or (
        os.path.isfile(os.path.join(base_tree, "tests", p + ".lua")) and
        open(os.path.join(base_tree, "tests", p + ".lua"), "rb").read() == open(os.path.join(merge_tree, "tests", p + ".lua"), "rb").read())]
    res["parts"], res["parts_changed_themselves"] = len(parts), len(parts) - len(same)
    if not same:
        res["verdict"] = "their own test files changed"
        return res
    out = os.path.join(base_tree, "tests", "out", "affected")
    os.makedirs(out, exist_ok=True)
    record, kept = os.path.join(out, "record-1-of-1.txt"), os.path.join(cache or out, "%s.txt" % run["id"])
    key = "%s %s\n" % (base, ",".join(same))
    red = None
    if cache and os.path.exists(kept):
        lines = open(kept, encoding="utf-8").read().split("\n", 2)
        if lines[0] + "\n" == key:
            red = set(json.loads(lines[1]))
            with open(record, "w", encoding="utf-8", newline="\n") as f:
                f.write(lines[2])
    if red is None:
        code, text = sh([LUA, "tools/affected/record.lua", "--out=tests/out/affected/record-1-of-1.txt", "--files=" + ",".join(same)], base_tree,
                        {"WUBER_LOGIN_MEM_WARN": "1", "WUBER_FLOOR_SEEDS": "2", "WUBER_PR_DIET": "1"})
        red = {l[6:].strip() for l in text.splitlines() if l.startswith("FAIL  ")}
        if cache:
            with open(kept, "w", encoding="utf-8", newline="\n") as f:
                f.write(key + json.dumps(sorted(red)) + "\n" + open(record, encoding="utf-8").read())
    code, text = sh([LUA, "tools/affected/select.lua", "--join", "1", "tests/out/affected", "--map=tests/out/affected/map.txt"], base_tree)
    if code:
        res["verdict"] = "no map: " + text[-300:]
        return res
    # what failed under the markers at the base makes a part "unsure" (always run): judge without that, or it would hide a miss
    mp = open(os.path.join(out, "map.txt"), encoding="utf-8").read()
    head, body = mp.split("\n", 1)
    body = "\n".join(("\t".join(l.split("\t")[:2] + [l.split("\t")[2].replace("u", "")]) if l.startswith("P\t") else l) for l in body.split("\n"))
    picks = {}
    for mode in ("", "--finer"):
        path = os.path.join(merge_tree, "tests", "out", "map.txt")
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(head.split("\t")[0] + "\tnosum\n" + body)
        listing = os.path.join(merge_tree, "tests", "out", "picked.txt")
        cmd = [LUA, "tools/affected/select.lua", "--map=tests/out/map.txt", "--out=tests/out/picked.txt", "--nosum",
               "--explain=" + ",".join(same)] + ([mode] if mode else [])
        code, text = sh(cmd, merge_tree)
        if code:
            picks[mode] = (None, "could not tell: " + text[-200:])
            continue
        got = open(listing, encoding="utf-8").read().split()
        lines = text.strip().splitlines()
        picks[mode] = (None if got == ["all"] else set(got), lines[-1])
        if got != ["all"]:
            res["because"] = dict(l.split(": ", 1) for l in lines[:-1])
        if got != ["all"]:
            break
    got, why = picks[""]
    res["everything"] = got is None
    res["why"] = why
    if got is None and "--finer" in picks:
        got = picks["--finer"][0]
        res["finer"] = "everything" if got is None else "by itself"
    # how each failing test would have come to run: its own file is new or changed, a rule about what it used, or only "everything"
    how = res["how"] = {"own file": 0, "a rule": 0, "everything": 0, "red before": 0, "left out": 0}
    for t, ps in where.items():
        how["red before" if t in red or t in run.get("base_red", ()) else "own file" if ps - set(same) else
            "a rule" if got is not None and ps & got else "everything" if res["everything"] else "left out"] += 1
    if got is not None:
        for t, ps in sorted(where.items()):
            if not (ps & got) and not (ps - set(same)):
                known = t in red or t in run.get("base_red", ())
                res["red_before" if known else "misses"].append({"test": t, "parts": sorted(ps)})
    if res["misses"]:  # is it red with the change in place when only its own test file runs? If not, its neighbours in the shard made it red
        some = sorted({p for m in res["misses"] for p in m["parts"]})
        code, text = sh([LUA, "tests/run.lua", "--files=" + ",".join(some)], merge_tree)
        fails = {l[6:].strip() for l in text.splitlines() if l.startswith("FAIL  ")}
        for m in res["misses"]:
            m["alone"] = "red" if m["test"] in fails else "green"
    res["verdict"] = ("caught because everything ran" if res["misses"] and res["everything"] else "MISS" if res["misses"] else "red before the change" if res["red_before"] else "caught")
    return res


def report(rows):
    done = [r for r in rows if "everything" in r or r["verdict"] == "their own test files changed"]
    how = {}
    for r in done:
        for k, n in (r.get("how") or {"own file": r["tests"]}).items():
            how[k] = how.get(k, 0) + n
    by_rule = [r for r in done if (r.get("how") or {}).get("a rule")]
    print("red runs replayed: %d, of %d pull requests; failing tests in them: %d" % (len(done), len({r["pr"] for r in done}), sum(r["tests"] for r in done)))
    print("  %5d were red before the change too (not the change's doing)" % how.get("red before", 0))
    print("  %5d picked: their own test file is new or changed" % how.get("own file", 0))
    print("  %5d picked by a rule about what the test used (in %d runs, of %d pull requests)" % (
        how.get("a rule", 0), len(by_rule), len({r["pr"] for r in by_rule})))
    print("  %5d run only because everything runs (the rules alone would leave them out)" % how.get("everything", 0))
    print("  %5d LEFT OUT" % how.get("left out", 0))
    print("everything would have run in %d of the runs; where it did, the rules were asked too, and counted above" % sum(1 for r in done if r.get("everything")))
    for r in done:
        for m in r["misses"]:
            print("%s: run %s, pull request %s: %s (%s)" % ("only because everything runs" if r.get("everything") else "LEFT OUT",
                                                            r["id"], r["pr"], m["test"], ", ".join(m["parts"])))
            if m.get("alone") == "green":
                print("    (its test file is green on that very commit when it runs by itself: the other tests of its shard made it red)")
    before = {}
    for r in done:
        for m in r["red_before"]:
            before.setdefault(m["test"], []).append("%s" % r["pr"])
    for t, prs in sorted(before.items()):
        print("red before too: %s (pull requests %s)" % (t, ", ".join(sorted(set(prs)))))
    for r in rows:
        if r not in done:
            print("not judged: run %s, pull request %s: %s" % (r["id"], r["pr"], r["verdict"][:150]))
    print("the runs: " + ", ".join("%s" % r["id"] for r in done))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--runs")
    ap.add_argument("--clone")
    ap.add_argument("--out", default="replay-results.json")
    ap.add_argument("--cache")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--minutes", type=float, default=0)
    ap.add_argument("--report")
    a = ap.parse_args()
    if a.report:
        report(json.load(open(a.report)))
        return 0
    rows = json.load(open(a.out)) if os.path.exists(a.out) else []
    had = {r["id"] for r in rows}
    trees = [os.path.abspath(a.clone) + s for s in ("-base", "-merge")]
    for t in trees:
        if not os.path.isdir(t):
            code, text = sh(["git", "worktree", "add", "-q", "--detach", t, "HEAD"], a.clone)
            if code:
                sys.exit(text)
    t0, n = time.time(), 0
    if a.cache:
        os.makedirs(a.cache, exist_ok=True)
    for run in json.load(open(a.runs)):
        if run["id"] in had:
            continue
        if (a.limit and n >= a.limit) or (a.minutes and time.time() - t0 > a.minutes * 60):
            break
        n += 1
        t1 = time.time()
        try:
            r = one(run, trees[0], trees[1], a.cache)
        except Exception as e:  # noqa: BLE001 (one bad run must not end the replay; it is listed as not replayed)
            r = {"id": run["id"], "pr": run.get("pr"), "tests": len(run["tests"]), "misses": [], "red_before": [], "verdict": "error: %r" % e}
        rows.append(r)
        print("%s #%s %s: %s (%s) %d s" % (r["id"], r["pr"], r["verdict"][:120], r.get("why", ""), r.get("finer", ""), time.time() - t1), flush=True)
        json.dump(rows, open(a.out, "w"), indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
