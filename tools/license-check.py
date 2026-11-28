#!/usr/bin/env python
"""Licence check: LICENSE is the GNU GPL v3, no .toc says MIT, the shipped copy matches.

    python tools/license-check.py [repo root]      exit 0 clean, 1 with a list of problems

Checks:
  - LICENSE (and Wuber/LICENSE, the copy that goes in the release zip) is the full GPL-3.0 text, the same bytes;
  - NOTICE and README name GPL-3.0-only;
  - every .toc file outside tests/ has no "MIT" in a ## License / ## X-License line; Wuber/Wuber.toc and the lab's
    toc say "## X-License: GPL-3.0-only".
"""
import os
import re
import sys

WANT = "GPL-3.0-only"
MARKS = ("GNU GENERAL PUBLIC LICENSE", "Version 3, 29 June 2007", "END OF TERMS AND CONDITIONS")


def read(root, rel):
    p = os.path.join(root, rel)
    if not os.path.isfile(p):
        return None
    with open(p, "rb") as f:
        return f.read().decode("utf-8", "replace")


def check(root):
    bad = []
    texts = {}
    for rel in ("LICENSE", "Wuber/LICENSE"):
        t = read(root, rel)
        texts[rel] = t
        if t is None:
            bad.append("%s: missing" % rel)
        elif not all(m in t for m in MARKS) or re.search(r"\bMIT License\b", t[:400]):
            bad.append("%s: not the GNU GPL version 3 text" % rel)
    if texts["LICENSE"] is not None and texts["Wuber/LICENSE"] is not None and texts["LICENSE"] != texts["Wuber/LICENSE"]:
        bad.append("Wuber/LICENSE differs from LICENSE")
    for rel in ("NOTICE", "README.md"):
        t = read(root, rel)
        if t is None or WANT not in t:
            bad.append("%s: does not say %s" % (rel, WANT))
    for top, dirs, files in os.walk(root):
        dirs[:] = [d for d in dirs if d not in (".git", "tests", "out")]
        for n in files:
            if not n.lower().endswith(".toc"):
                continue
            rel = os.path.relpath(os.path.join(top, n), root).replace("\\", "/")
            t = read(root, rel) or ""
            for i, line in enumerate(t.splitlines(), 1):
                if re.match(r"##\s*(X-)?Licen[sc]e\s*:", line, re.I) and re.search(r"\bMIT\b", line, re.I):
                    bad.append("%s:%d: toc still says MIT" % (rel, i))
            if rel in ("Wuber/Wuber.toc", "lab/WuberLab/WuberLab.toc") and not re.search(
                    r"^## X-License: *%s\s*$" % re.escape(WANT), t, re.M):
                bad.append("%s: no '## X-License: %s'" % (rel, WANT))
    return bad


def main(argv):
    root = argv[1] if len(argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    bad = check(root)
    for b in bad:
        sys.stderr.write(b + "\n")
    print("licence check: %s" % ("%d problems" % len(bad) if bad else "clean (GPL-3.0-only)"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
