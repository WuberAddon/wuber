#!/usr/bin/env python3
"""tools/unwrap-check.py: proves a localisation step only WRAPPED English text (plan: "unwrap check").

For every Lua file under Wuber/ (not the language files Wuber/Locales/) that the branch changed against --base (default origin/main, through the merge
base), it replaces each W.L["x"] (and W.L['x']) by the plain string "x" in the NEW file and in the OLD one and
compares the two. A pure wrap gives back the old file byte for byte. Whatever is left is printed as a short diff:
the list of non-trivial edits (W.Lf, W.LC, W.Plural, comparisons, moved lines), each of which needs a test that
names it. New files and deleted files are listed, not compared.

It also FAILS (exit 1, with or without --strict) on a LOST WRAP: a text the base shows through W.L["x"] that the
branch writes as the plain string "x" again. Both sides unwrapped are the same file then, so the comparison above
cannot see it, English tests pass, and a translated client reads English there (a merge that took an older copy of
a file did exactly this). A text that is gone, or that moved into W.Lf / W.LC / W.Plural, is not a lost wrap. A wrap
taken off on purpose (a text that is sent, saved or compared) says so on its line, in a comment holding the words
"not through W.L". Not lost either: a text in quotes in a comment, and L["x"] in a file that says "local L = W.L".

Usage: python tools/unwrap-check.py [<repo or worktree>] [--base REF] [--strict] [--quiet] [--lost-only] [paths ...]
  --strict     exit 1 when any non-trivial edit is left (default: exit 0, report only)
  --quiet      the summary lines only, no diff hunks
  --lost-only  only the lost-wrap check (what tools/quick-check.sh runs); no merge base: "SKIPPED", exit 0
  --self-test  run the built-in checks of the unwrap rule and exit
Last line: "unwrap-check: <n> files, <p> pure wraps, <k> with <m> non-trivial lines", then, when a wrap was lost,
"unwrap-check: FAIL: <w> lost W.L wraps in <f> files" (with --lost-only the last line is
"unwrap-check: PASS (no W.L wrap lost in <n> files)" or that FAIL line).
"""
import collections
import difflib
import re
import subprocess
import sys

# W.L["..."] or W.L['...'] with the usual Lua escapes inside; the whole call becomes the bare string literal
WRAP = re.compile(r"""W\.L\[\s*("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')\s*\]""")


# a line that still asks the language pack another way, or says the wrap is off on purpose
ASKS = ("W.Lf(", "W.LC(", "W.Plural(", "not through W.L")


# the same through a file's own short name for W.L ("local L = W.L"), and what says so
SHORT = re.compile(r"""(?<![\w.:])L\[\s*("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')\s*\]""")
OWN_L = re.compile(r"^\s*local L = W\.L\s*(?:--.*)?$", re.M)
# a string, or a comment to the end of its line (a string may hold two dashes)
WORDS = re.compile(r"""("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')|--[^\n]*""")


def code(line):
    """the line without its comment"""
    return WORDS.sub(lambda m: m.group(1) or "", line)


def unwrap(text):
    return WRAP.sub(lambda m: m.group(1), text)


def lost_wraps(old, new):
    """The keys the old text wraps more often than the new one while the new one holds more plain copies of the
    same string literal: [(literal, wraps lost)]. Lines that name W.Lf, W.LC, W.Plural or "not through W.L" are
    not counted as plain copies."""
    def read(text):
        """how often each text is asked for, and the lines of code with those calls and the comments taken out"""
        own = OWN_L.search(text) is not None
        asked, left = collections.Counter(), []
        for line in text.splitlines():
            skip, line = any(a in line for a in ASKS), code(line)
            for wrap in (WRAP, SHORT) if own else (WRAP,):
                asked.update(wrap.findall(line))
                line = wrap.sub("", line)
            if not skip:
                left.append(line)
        return asked, left

    (was, old_left), (now, new_left) = read(old), read(new)

    def plain(lines, lit):
        return sum(line.count(lit) for line in lines)

    out = []
    for lit in was:
        gone = was[lit] - now[lit]
        if gone > 0:
            more = plain(new_left, lit) - plain(old_left, lit)
            if more > 0:
                out.append((lit, min(gone, more)))
    return out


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
    # (old, new, the lost wraps)
    lost_cases = [
        ('add(W.L["Open"])', 'add("Open")', [('"Open"', 1)]),
        ('add(W.L["Open"], W.L["Open"])', 'add(W.L["Open"], "Open")', [('"Open"', 1)]),
        ('add("Open")', 'add(W.L["Open"])', []),
        ('add(W.L["Open"])', 'add(W.L["Open"]) -- a note', []),
        ('add(W.L["Open"])', 'add(other)', []),
        ('add(W.L["%s is on the way"] .. n)', 'add(W.Lf("%s is on the way", n))', []),
        ('add(W.L["Open"])', 'add(W.LC("menu", "Open"))', []),
        ('send(W.L["Open"])', 'send("Open") -- not through W.L: other addons read it', []),
        ('a(W.L["Open"])\nb("Open")', 'a("Open")\nb(W.L["Open"])', []),
        ("add(W.L['Open'])", "add('Open')", [("'Open'", 1)]),
        # a comment is no text of the page; the lost wrap beside it is still one
        ('add(W.L["Open"])', 'add(other) -- (it was "Open")', []),
        ('add(W.L["Open"])', '-- "Open" is the button\nadd("Open")', [('"Open"', 1)]),
        ('add(W.L["a -- b"])', 'add("a -- b")', [('"a -- b"', 1)]),
        # the file's own short name for W.L; without that line, or beside it, a plain string is lost all the same
        ('add(W.L["Open"])', 'local L = W.L\nadd(L["Open"])', []),
        ('add(W.L["Open"])', 'add(L["Open"])', [('"Open"', 1)]),
        ('add(W.L["Open"])', 'local L = names\nadd(L["Open"])', [('"Open"', 1)]),
        ('add(W.L["Open"], W.L["Open"])', 'local L = W.L\nadd(L["Open"], "Open")', [('"Open"', 1)]),
        ('local L = W.L\nadd(L["Open"])', 'local L = W.L\nadd("Open")', [('"Open"', 1)]),
    ]
    for old, new, want in lost_cases:
        got = lost_wraps(old, new)
        if got != want:
            bad.append((old, got, want))
            print("unwrap-check self-test: lost wraps of %r -> %r: %r, wanted %r" % (old, new, got, want))
    print("unwrap-check self-test: %s" % ("PASS" if not bad else "FAIL"))
    return 0 if not bad else 1


def main(argv):
    repo, base, strict, quiet, lost_only, paths = ".", "origin/main", False, False, False, []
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
        elif a == "--lost-only":
            lost_only = True
        elif repo == "." and not paths and git(a, "rev-parse", "--git-dir") is not None and not a.endswith(".lua"):
            repo = a
        else:
            paths.append(a)
        i += 1
    mb = (git(repo, "merge-base", base, "HEAD") or "").strip()
    if not mb:
        if lost_only:
            print("unwrap-check: SKIPPED (no merge base with %s)" % base)
            return 0
        print("unwrap-check: no merge base with %s" % base)
        return 2
    changed = git(repo, "diff", "--name-status", mb, "--", "Wuber") or ""
    files = pure = 0
    noisy = []
    lost = []
    for line in changed.splitlines():
        parts = line.split("\t")
        status, path = parts[0], parts[-1]
        # the language files are data written by tools/i18n/i18n.lua, not wrapped code
        if not path.endswith(".lua") or path.startswith("Wuber/Locales/") or (paths and path not in paths):
            continue
        if status.startswith("A"):
            if not lost_only:
                print("unwrap-check: new file %s (not compared)" % path)
            continue
        if status.startswith("D"):
            if not lost_only:
                print("unwrap-check: deleted file %s" % path)
            continue
        files += 1
        old = git(repo, "show", "%s:%s" % (mb, parts[1] if status.startswith("R") else path)) or ""
        try:
            with open("%s/%s" % (repo, path), "rb") as f:
                new = f.read().decode("utf-8", "replace")
        except OSError:
            continue
        gone = lost_wraps(old, new)
        if gone:
            lost.append((path, gone))
        if lost_only:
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
    if not lost_only:
        print("unwrap-check: %d files, %d pure wraps, %d with %d non-trivial lines" % (files, pure, len(noisy), m))
    for path, gone in lost:
        for lit, n in gone:
            print("unwrap-check: LOST WRAP %s: W.L[%s] is the plain string again%s" % (path, lit, " (%d times)" % n if n > 1 else ""))
    if lost:
        print("  The base shows these texts through W.L; this branch writes them in English only (a merge that took an")
        print("  older copy of the file does this). Put the wraps back: git checkout %s -- <file>, then redo this" % base)
        print("  branch's own change. A wrap taken off on purpose: a comment with \"not through W.L\" on its line.")
        print("unwrap-check: FAIL: %d lost W.L wraps in %d files" % (sum(n for _, g in lost for _, n in g), len(lost)))
        return 1
    if lost_only:
        print("unwrap-check: PASS (no W.L wrap lost in %d files)" % files)
        return 0
    return 1 if strict and noisy else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
