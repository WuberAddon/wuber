#!/usr/bin/env python3
"""tools/safety-list-check.py: does this branch take safety tests away? (tests/safety-tests.txt)

  python tools/safety-list-check.py --base origin/claude/300-base     the list in this checkout against the one of that commit

tests/affected/safety_list_test.lua holds the tests against the list of the same checkout. A branch that deletes tests and takes them
off the list in the same change passes that test, so here the list itself is compared with the base's. It fails when
  * a line of the base's list is gone, and no folder line ("attacks/*") of the new list covers it,
  * a number is lower than the base's, or
  * the list is gone.
More lines and higher numbers are always fine. A base without the list has nothing to compare: fine.

Taking a safety test away is the maintainer's decision: the label "fewer-safety-tests" on the pull request (PR_LABELS, comma separated)
lets the change through, and what went is printed all the same. The hosted checks run the base's own copy of this file
(.github/workflows/ci.yml, "No safety test may go"). Standard library only, no file beside it.
Exit 0: fine. 1: safety tests went. 2: could not find out.
"""
import argparse
import os
import re
import subprocess
import sys

LIST = "tests/safety-tests.txt"
LABEL = "fewer-safety-tests"
LINE = re.compile(r"([\w/-]+(?:/\*)?)\s+(\d+)\Z")


def read(text):
    """{name: number}. A line that is not understood is an error: it could hide what it stands for."""
    out = {}
    for raw in text.splitlines():
        line = raw.split("#")[0].strip()
        if not line:
            continue
        m = LINE.match(line)
        if not m:
            raise ValueError("a line that is not understood: " + line)
        if m.group(1) in out:
            raise ValueError("a line that is there twice: " + m.group(1))
        out[m.group(1)] = int(m.group(2))
    return out


def lost(old, new):
    """what the new list promises less than the old one"""
    out = []
    for name, least in sorted(old.items()):
        if name in new:
            if new[name] < least:
                out.append("%s: %d tests, %d before" % (name, new[name], least))
            continue
        folder = name.rsplit("/", 1)[0] + "/*"
        # single files that became one folder line: the folder must promise at least what its files did together
        if folder != name and folder in new and folder not in old:
            before = sum(n for k, n in old.items() if k.startswith(folder[:-1]) and k not in new)
            if new[folder] >= before:
                continue
            out.append("%s is in %s now, which says %d tests, %d before" % (name, folder, new[folder], before))
            continue
        out.append("%s is not on the list any more (%d tests)" % (name, least))
    return out


def base_text(base):
    r = subprocess.run(["git", "rev-parse", "--verify", "--quiet", base + "^{commit}"], stdout=subprocess.PIPE)
    if r.returncode:
        raise RuntimeError("no such commit here: " + base)
    r = subprocess.run(["git", "ls-tree", "--name-only", base, "--", LIST], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode:
        raise RuntimeError(r.stderr.decode("utf-8", "replace").strip())
    if not r.stdout.strip():
        return None
    r = subprocess.run(["git", "show", "%s:%s" % (base, LIST)], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode:
        raise RuntimeError(r.stderr.decode("utf-8", "replace").strip())
    return r.stdout.decode("utf-8")


def judge(old_text, new_text, labels):
    """(exit code, message)"""
    if old_text is None:
        return 0, "safety list: the base has none, nothing to compare"
    old = read(old_text)
    if new_text is None:
        gone = ["%s is gone" % LIST]
    else:
        gone = lost(old, read(new_text))
    if not gone:
        return 0, "safety list: nothing went (%d lines, %d on the base)" % (len(read(new_text)), len(old))
    said = "\n".join("  " + g for g in gone)
    if LABEL in [l.strip() for l in labels.split(",")]:
        return 0, 'safety list: these went, allowed by the label "%s":\n%s' % (LABEL, said)
    return 1, ("safety list: FAIL: this change takes safety tests away:\n%s\nPut them back. Only the maintainer lets a safety test go, "
               'with the label "%s" on the pull request.' % (said, LABEL))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--base", required=True)
    a = ap.parse_args(argv)
    try:
        new = None
        if os.path.exists(LIST):
            with open(LIST, encoding="utf-8") as fh:
                new = fh.read()
        code, said = judge(base_text(a.base), new, os.environ.get("PR_LABELS", ""))
    except (RuntimeError, ValueError, OSError) as e:
        code, said = 2, "safety list: could not find out: %s" % e
    print(said)
    return code


if __name__ == "__main__":
    sys.exit(main())
