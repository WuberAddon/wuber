#!/usr/bin/env python3
"""ci.yml, job "all-checks": are the layout walks that two runners shared whole?

A layout job takes one whole walk of the screens and half of another (.github/workflows/checks-heavy.yml, matrix half and of). Each half
proves its own shares (tools/layout-check.lua --deal N --shares A-B) and writes down what they were dealt and every shot they took
(--deal-record). Here the halves are laid side by side: every share of a walk answered once, all of them were dealt the same list, one of
them took the photo tour, and together they took every shot once. A half that is missing is red, and so is a shot nobody took.

  python3 tools/ci-layout-join.py <folder> [--must]
The folder holds the failed-shares-*.txt of the run. --must (a release, main, a run by hand): every walk checks-heavy.yml halves must be
there; without it a run whose layout jobs had nothing to do (tools/ci-scope.py) has no such file at all. Exit 1: not whole."""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def halved():
    """The walks checks-heavy.yml gives to two runners."""
    with open(os.path.join(ROOT, ".github", "workflows", "checks-heavy.yml"), encoding="utf-8") as fh:
        text = fh.read().replace("\r\n", "\n")
    m = re.search(r"^        include: \$\{\{ fromJSON\(.* \|\| '([^']*)'\) \}\}$", text, re.M)
    return sorted({j["half"] for j in json.loads(m.group(1))})


def problems(texts, must=None):
    """texts: what the files hold. -> [what is wrong], walks, shots"""
    runs, bad = {}, []
    for text in texts:
        for line in text.splitlines():
            f = line.split("\t")
            run = runs.setdefault(f[1], {"shares": {}, "shots": {}, "of": set(), "all": set(), "mine": 0, "tours": 0}) if len(f) > 1 else None
            if f[0] == "SHARE" and len(f) == 7:
                k, of, every, mine = (int(x) for x in f[2:6])
                run["shares"][k] = run["shares"].get(k, 0) + 1
                run["of"].add(of)
                run["all"].add(every)
                run["mine"] += mine
                run["tours"] += f[6] == "here"
            elif f[0] == "TRIED" and len(f) == 3:
                run["shots"][f[2]] = run["shots"].get(f[2], 0) + 1
            elif line.strip():
                bad.append("a line nobody understands: " + line[:80])
    for name, r in sorted(runs.items()):
        n, every = max(r["of"], default=0), max(r["all"], default=0)
        twice = [s for s, c in r["shots"].items() if c > 1]
        if len(r["of"]) != 1 or len(r["all"]) != 1:
            bad.append(name + ": its shares were not dealt from one list")
        elif sorted(r["shares"]) != list(range(1, n + 1)) or set(r["shares"].values()) != {1}:
            bad.append("%s: shares %s answered, of %d" % (name, ", ".join("%d%s" % (k, "" if c == 1 else " (%d times)" % c) for k, c in sorted(r["shares"].items())), n))
        elif r["tours"] != 1:
            bad.append("%s: %d shares took the tour" % (name, r["tours"]))
        elif twice or len(r["shots"]) != every or r["mine"] != every or every == 0:
            bad.append("%s: %d of its %d shots were taken%s" % (name, len(r["shots"]), every, ", %s twice" % twice[0] if twice else ""))
    if must is not None and len(runs) != must:
        bad.append("%d walks are here, checks-heavy.yml halves %d" % (len(runs), must))
    return bad, len(runs), sum(len(r["shots"]) for r in runs.values())


def main(argv):
    texts = []
    for path in sorted(glob.glob(os.path.join(argv[0], "**", "failed-shares-*.txt"), recursive=True)):
        with open(path, encoding="utf-8") as fh:
            texts.append(fh.read())
    must = len(halved()) if "--must" in argv or texts else None
    bad, walks, shots = problems(texts, must)
    for b in bad:
        print("LAYOUT NOT WHOLE: " + b)
    if not bad:
        print("the layout walks two runners shared: %d, whole (%d declared shots, each taken once)" % (walks, shots) if texts
              else "no layout walk was shared out in this run")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
