#!/usr/bin/env python3
"""tools/v3/rehearsal.py: tries the version 3 tools on made-up branches of the real repository, in a clone.

  python tools/v3/rehearsal.py <empty folder> [--only name,name] [--jobs 2]

Clones this repository's last commit into the folder as claude/300-base, makes the branches below from it (some fine, some clashing,
some breaking the rules), joins them one after the other with the real tests, and compares every answer with the expected one. After each
"no" the base, the clone and the joiner's worktree must be untouched. Exit 0: all as expected. It takes some minutes a branch that gets to its tests.
"""
import argparse
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import owners  # noqa: E402

BASE = owners.BASE
LANGS = "deDE esES esMX frFR koKR ptBR ruRU zhCN zhTW".split()


class Clone:
    def __init__(self, d):
        self.d = d

    def git(self, *a, check=True):
        return owners.git(self.d, *a, check=check)

    def read(self, path):
        with open(os.path.join(self.d, path), encoding="utf-8", newline="") as fh:
            return fh.read()

    def write(self, path, text):
        p = os.path.join(self.d, path)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)

    def end(self, path, text):
        self.write(path, self.read(path).rstrip("\n") + "\n" + text)

    def swap(self, path, old, new):
        t = self.read(path)
        if t.count(old) != 1:
            sys.exit("rehearsal: %s has changed: %r is there %d times; choose another line" % (path, old, t.count(old)))
        self.write(path, t.replace(old, new))

    def words(self, *pairs):
        """new words, all at the end of the live part of the nine files: where everybody adds them"""
        for lang in LANGS:
            path = "Wuber/Locales/%s.lua" % lang
            t = self.read(path)
            at = t.index("\n-- No longer in the code") + 1
            self.write(path, t[:at] + "".join('L["%s"] = "%s"\n' % (en, tr) for en, tr in pairs) + "\n" + t[at:])
        # ... and the list of words a screen draws, which every new word needs too
        path = "tests/locale/fit_coverage.txt"
        lines = self.read(path).rstrip("\n").split("\n")
        first = next(i for i, l in enumerate(lines) if l.startswith("drawn\t"))
        for en, _ in pairs:
            lines.insert(next((i for i in range(first, len(lines)) if lines[i] > "drawn\t" + en), len(lines)), "drawn\t" + en)
        self.write(path, "\n".join(lines) + "\n")


def test_file(name, body="	T.ok(true, name)\n"):
    return 'local T = ...\nlocal name = "v3 rehearsal: %s"\nT.test(name, function()\n%send)\n' % (name, body)


# name, what it does, expected answer, words that must be in it, edits
def trips(c):
    c.end("Wuber/UI/Rider/Trips.lua", '\n-- (rehearsal)\nMod.rehearsal = function() return W.L["Rehearsal of the trips page"] end\n')
    c.words(("Rehearsal of the trips page", "x trips"))
    c.write("tests/v3_trips/a_test.lua", test_file("trips"))


def drivers(c):
    c.end("Wuber/UI/Rider/Cards.lua", '\n-- (rehearsal)\nMod.rehearsal = function() return W.L["Rehearsal of the driver list"] end\n')
    c.words(("Rehearsal of the driver list", "x drivers"))
    c.write("tests/v3_drivers/a_test.lua", test_file("drivers"))


def recap(c):
    c.end("Wuber/UI/Rider/Wrapped.lua", '\n-- (rehearsal)\nMod.rehearsal = function() return W.L["Rehearsal of the trips page"] end\n')
    c.words(("Rehearsal of the trips page", "x recap says it in another way"))


def maps(c):
    c.end("Wuber/UI/Map/Pins.lua", "-- (rehearsal)\n")
    c.end("Wuber/Theme/Widgets.lua", "-- (rehearsal)\n")
    c.end("Wuber/UI/Secure.lua", "-- (rehearsal)\n")
    c.end("Wuber/UI/Rider/Done.lua", "-- (rehearsal)\n")


def slots(c):
    c.end("Wuber/UI/Secure.lua", "-- (rehearsal)\n")


def commands(c):
    os.remove(os.path.join(c.d, "tests/ui/commands_test.lua"))


def commands2(c, name="commands_test"):
    os.remove(os.path.join(c.d, "tests/ui/%s.lua" % name))
    c.write("tests/v3_commands/retired.txt", "tests/ui/%s.lua  tests/v3_commands/a_test.lua stands in for it (rehearsal)\n" % name)
    c.write("tests/v3_commands/a_test.lua", test_file("commands"))


def commands3(c):
    commands2(c, "bug_test")


def eats(c):
    c.write("tests/ui/rehearsal_test.lua", test_file("eats"))
    c.end("tests/run.lua", "-- (rehearsal)\n")


def world(c):
    c.end("ARCHITECTURE.md", "rehearsal\n")


def earnings(c):
    c.swap("Wuber/UI/Driver/Earnings.lua", 'if e.state == "used" then used = used + 1 end', 'if e.state == "used" then used = used + 2 end')


def allowed(c, row):
    c.swap("tests/layout/allow.lua", "local LIST = {\n", "local LIST = {\n" + '\t{ kind = "words", screen = "^rehearsal_%s/", reason = "rehearsal" },\n' % row)


def bird(c):
    c.end("tests/ui/settings/pages_test.lua", "-- (rehearsal: the bird card)\n")
    allowed(c, "bird")


def cards(c):
    c.end("tests/ui/settings/pages_test.lua", "-- (rehearsal: the first steps)\n")


def world2(c):
    allowed(c, "world")


def gut(c):
    text = c.read("tests/mutation/secure_guards_test.lua")
    at = [m.start() for m in re.finditer(r"^test\(", text, re.M)]
    c.write("tests/mutation/secure_guards_test.lua", text[:at[1]])
    c.write("tests/v3_earnings/retired.txt", "fewer tests/mutation/secure_guards_test.lua  old drawing gone (rehearsal)\n")


def deep(c):
    c.write("tests/v3_trips/pages/deep_test.lua", test_file("deep", '	error("broken")\n'))


def marks(c):
    text = c.read("tests/net/driver-readers.txt")
    c.write("tests/net/driver-readers.txt", text + "<<<<<<< HEAD\n=======\n" + text.rstrip("\n").split("\n")[-1] + "\n>>>>>>> base\n")


def rows(c):
    c.end("tools/globals-baseline.txt", "read RehearsalName\n")


BRANCHES = [
    ("claude/300-trips-page", "own file, new words, new test", "YES", ["tests passed"], trips),
    ("claude/300-drivers", "own file, new words in the same spot", "YES", ["entry by entry", "Wuber/Locales/deDE.lua"], drivers),
    ("claude/300-recap", "a word trips added too, with another translation", "NO",
     ["clashes", "Wuber/Locales/ruRU.lua (every part writes in it: the same entry was changed in two ways: Rehearsal of the trips page)"], recap),
    ("claude/300-maps", "two files of other parts and one that is lent out", "NO", ["Wuber/Theme/Widgets.lua belongs to controls", "Wuber/UI/Rider/Done.lua is lent to claude/300-cut-rehearsal", "Wuber/UI/Secure.lua belongs to slots"], maps),
    ("claude/300-slots-pay", "a slot branch whose turn it is not", "NO", ["one branch at a time"], slots),
    ("claude/300-commands", "an old test deleted without a word", "NO", ["tests/ui/commands_test.lua is an old test and is deleted without a word"], commands),
    ("claude/300-commands-2", "the same, with the reason", "YES", ["old test deleted: tests/ui/commands_test.lua"], commands2),
    ("claude/300-commands-3", "an old test that looks at other parts too", "NO", ["tests/ui/bug_test.lua is an old test that looks at other parts too"], commands3),
    ("claude/300-eats", "a new test in an old folder, and tests/run.lua", "NO", ["tests/v3_eats/", "tests/run.lua belongs to joiner"], eats),
    ("claude/300-world", "a generated file", "NO", ["ARCHITECTURE.md"], world),
    ("claude/300-earnings", "its page counts wrong", "NO", ["tests fail on the merged tree", "failing tests:"], earnings),
    ("claude/300-bird", "changes an old test", "YES", ["old test changed"], bird),
    ("claude/300-cards", "changes the same spot of that test", "NO", ["clashes", "changed there last by"], cards),
    ("claude/300-world-2", "a row in the layout list, where bird added one", "YES", ["entry by entry: tests/layout/allow.lua"], world2),
    ("claude/300-earnings-gut", "tests of the summon buttons cut to one", "NO", ["and it does not look at your part: it looks at slots"], gut),
    ("claude/300-trips-deep", "a test in a folder nobody looks in", "NO", ["has tests in it that never run", "tests/v3_trips/deep_test.lua"], deep),
    ("claude/300-crew-marks", "a shared list with conflict markers", "NO", ["tests/net/driver-readers.txt has the marks of an unfinished merge"], marks),
    ("claude/300-crew-rows", "a new row in a watched list", "YES", ["tools/globals-baseline.txt: new: read RehearsalName"], rows),
    ("claude/300-nobody", "a part that does not exist", "NO", ["no part of version 3"], world),
]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folder")
    ap.add_argument("--only", default="")
    ap.add_argument("--jobs", default="2")
    a = ap.parse_args()
    top = os.path.abspath(a.folder)
    if os.path.isdir(top) and os.listdir(top):
        sys.exit("rehearsal: %s is not empty" % top)
    os.makedirs(top, exist_ok=True)
    src = owners.git(HERE, "rev-parse", "--show-toplevel").strip()
    head = owners.git(src, "rev-parse", "HEAD").strip()
    c = Clone(os.path.join(top, "wuber"))
    owners.git(src, "clone", "-q", "--no-checkout", "--shared", src, c.d)
    for k, v in (("user.name", "Rehearsal"), ("user.email", "r@r"), ("commit.gpgsign", "false")):
        c.git("config", k, v)
    c.git("checkout", "-q", "-B", BASE, head)
    c.git("remote", "remove", "origin")
    c.git("update-ref", "refs/remotes/origin/main", head)  # (some checks compare with it)
    if not os.path.exists(os.path.join(c.d, "tests/safety-tests.txt")):  # (nothing goes in before it: a short one stands in)
        c.write("tests/safety-tests.txt", "attacks/ask_test 1\n")
    c.end("tools/v3/owners.txt", "  Wuber/UI/Rider/Done.lua  claude/300-cut-rehearsal  rehearsal\n")  # (the loans are the last thing in it)
    c.git("add", "-A")
    c.git("commit", "-q", "-m", "Rehearsal: a list of safety tests, and a file that is lent out")
    head = c.git("rev-parse", "HEAD").strip()
    todo = [b for b in BRANCHES if not a.only or b[0][len(owners.PREFIX):] in a.only.split(",")]
    for name, _, _, _, edit in todo:
        c.git("checkout", "-q", "-b", name, head)
        edit(c)
        c.git("add", "-A")
        c.git("commit", "-q", "-m", "Rehearsal: " + name)
    c.git("checkout", "-q", BASE)
    bad = []
    for name, what, want, words, _ in todo:
        before, t0 = c.git("for-each-ref"), time.time()
        r = subprocess.run([sys.executable, "tools/v3/join.py", "join", name, "--jobs", a.jobs], cwd=c.d, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        text = r.stdout.decode("utf-8", "replace").replace("\r\n", "\n")
        with open(os.path.join(top, name.split("/")[1] + ".txt"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        wrong = []
        if r.returncode != (0 if want == "YES" else 1) or not text.strip().split("\n")[-1].startswith("JOIN: " + want):
            wrong.append("expected " + want)
        wrong += ["it does not say %r" % w for w in words if w not in text]
        if want == "NO" and c.git("for-each-ref") != before:
            wrong.append("a branch moved")
        for d in (c.d, os.path.join(top, "wuber-wt", "v3-join-tool")):
            if os.path.isdir(d) and owners.git(d, "status", "--porcelain").strip():
                wrong.append("not clean: " + d)
        passed = re.search(r"(\d+) tests passed", text)
        print("%-4s %-24s %-52s %-4s %4d s%s" % ("ok" if not wrong else "BAD", name[7:], what, want, time.time() - t0,
                                                 "  %s tests" % passed.group(1) if passed else ""), flush=True)
        for w in wrong:
            print("       " + w)
        if wrong:
            bad.append(name)
    print("rehearsal: %d branches, %d not as expected (what each join said: %s)" % (len(todo), len(bad), top))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
