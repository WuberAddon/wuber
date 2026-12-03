#!/usr/bin/env python3
"""tools/unwrap-check.py: proves a localisation step only WRAPPED English text (plan: "unwrap check").

For every Lua file under Wuber/ (not the language files Wuber/Locales/) that the branch changed against --base (default origin/main, through the merge
base), it replaces each W.L["x"] (and W.L['x']) by the plain string "x" in the NEW file and in the OLD one and
compares the two. A pure wrap gives back the old file byte for byte. Whatever is left is printed as a short diff:
the list of non-trivial edits (W.Lf, W.LC, W.Plural, comparisons, moved lines), each of which needs a test that
names it. New files and deleted files are listed, not compared.

Usage: python tools/unwrap-check.py [<repo or worktree>] [--base REF] [--strict] [--quiet] [paths ...]
  --strict   exit 1 when any non-trivial edit is left (default: exit 0, report only)
  --quiet    the summary lines only, no diff hunks
  --self-test  run the built-in checks of the unwrap rule and exit
Last line: "unwrap-check: <n> files, <p> pure wraps, <k> with <m> non-trivial lines".
"""
import difflib
import re
import subprocess
import sys

# W.L["..."] or W.L['...'] with the usual Lua escapes inside; the whole call becomes the bare string literal
WRAP = re.compile(r"""W\.L\[\s*("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')\s*\]""")


def unwrap(text):
    return WRAP.sub(lambda m: m.group(1), text)


def git(repo, *args):
    out = subprocess.run(["git", "-C", repo] + list(args), capture_output=True)
    if out.returncode != 0:
        return None
    return out.stdout.decode("utf-8", "replace")


def self_test():
    cases = [
        ('x = W.L["Open"]', 'x = "Open"'),
        ("x = W.L['Open']", "x = 'Open'"),
        ('t(W.L["Say \\"hi\\""], W.L[ "b" ])', 't("Say \\"hi\\"", "b")'),
        ('W.Lf("%s x", a)', 'W.Lf("%s x", a)'),
        ('W.L[key]', 'W.L[key]'),
    ]
    bad = [(a, unwrap(a), b) for a, b in cases if unwrap(a) != b]
    for a, got, want in bad:
        print("unwrap-check self-test: %r -> %r, wanted %r" % (a, got, want))
    print("unwrap-check self-test: %s" % ("PASS" if not bad else "FAIL"))
    return 0 if not bad else 1


def main(argv):
    repo, base, strict, quiet, paths = ".", "origin/main", False, False, []
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("-h", "--help"):
            print(__doc__)
            return 0
        if a == "--self-test":
            return self_test()
        if a == "--base":
            i += 1
            base = argv[i]
        elif a == "--strict":
            strict = True
        elif a == "--quiet":
            quiet = True
        elif repo == "." and not paths and git(a, "rev-parse", "--git-dir") is not None and not a.endswith(".lua"):
            repo = a
        else:
            paths.append(a)
        i += 1
    mb = (git(repo, "merge-base", base, "HEAD") or "").strip()
    if not mb:
        print("unwrap-check: no merge base with %s" % base)
        return 2
    changed = git(repo, "diff", "--name-status", mb, "--", "Wuber") or ""
    files = pure = 0
    noisy = []
    for line in changed.splitlines():
        parts = line.split("\t")
        status, path = parts[0], parts[-1]
        # the language files are data written by tools/i18n/i18n.lua, not wrapped code
        if not path.endswith(".lua") or path.startswith("Wuber/Locales/") or (paths and path not in paths):
            continue
        if status.startswith("A"):
            print("unwrap-check: new file %s (not compared)" % path)
            continue
        if status.startswith("D"):
            print("unwrap-check: deleted file %s" % path)
            continue
        files += 1
        old = git(repo, "show", "%s:%s" % (mb, parts[1] if status.startswith("R") else path)) or ""
        try:
            with open("%s/%s" % (repo, path), "rb") as f:
                new = f.read().decode("utf-8", "replace")
        except OSError:
            continue
        # both sides unwrapped: a base that already wraps some text (a stacked step) compares like a plain one
        if unwrap(new) == unwrap(old):
            pure += 1
            continue
        diff = list(difflib.unified_diff(unwrap(old).splitlines(), unwrap(new).splitlines(), "a/" + path + " (unwrapped)", "b/" + path + " (unwrapped)", n=0, lineterm=""))
        n = sum(1 for d in diff if d[:1] in "+-" and not d.startswith(("+++", "---")))
        noisy.append((path, n))
        if not quiet:
            print("\n".join(diff))
    m = sum(n for _, n in noisy)
    for path, n in noisy:
        print("unwrap-check: %s: %d non-trivial lines" % (path, n))
    print("unwrap-check: %d files, %d pure wraps, %d with %d non-trivial lines" % (files, pure, len(noisy), m))
    return 1 if strict and noisy else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
