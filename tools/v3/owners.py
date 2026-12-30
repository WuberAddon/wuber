#!/usr/bin/env python3
"""tools/v3/owners.py: may this version 3 branch change these files? (tools/v3/owners.txt says who owns what.)

  python tools/v3/owners.py check [--branch NAME] [--base REF] [--repo DIR]   this branch, with its uncommitted and new files
  python tools/v3/owners.py check --hosted                                    the merge commit of a pull request (HEAD_REF, BASE_REF)
  python tools/v3/owners.py who <path>...                                     who owns it
  python tools/v3/owners.py reach [<part> | <old test>...]                    which old tests a part may delete, and which look at others too
  python tools/v3/owners.py self [--repo DIR]                                 is owners.txt itself in order?

Exit 0: fine, or not a version 3 branch (then nothing is judged). 1: a file somebody else owns. 2: could not find out.
The rules are read from the base (claude/300-base), never from the branch: a branch can not give itself a file.
Standard library only and no file beside it, so the hosted check can run the base's copy on its own.
"""
import argparse
import io
import os
import re
import subprocess
import sys
import tarfile

RULES = "tools/v3/owners.txt"
BASE = "claude/300-base"
PREFIX = "claude/300-"
OWN_TESTS = "tests/v3_"
GALLERY = "tests/gallery/screens/"
MERGED, GENERATED, OLD = "merged", "generated", "old-tests"


class Trouble(Exception):
    """could not find out: never a pass"""


# ---------------------------------------------------------------- the rules

def pattern(glob):
    out, i = "", 0
    while i < len(glob):
        if glob.startswith("**", i):
            out, i = out + ".*", i + 2
        elif glob[i] == "*":
            out, i = out + "[^/]*", i + 1
        else:
            out, i = out + re.escape(glob[i]), i + 1
    return re.compile(out + r"\Z")


def exactness(glob):
    """a path without a star first, then the longer start before the first star, then the longer text"""
    return ("*" not in glob, len(glob.split("*")[0]), len(glob.replace("*", "")))


class Part:
    def __init__(self, name):
        self.name, self.does, self.turn = name, "", None
        self.owns, self.shares, self.branches, self.lists, self.notes, self.proof = [], [], [], [], [], []
        self.sorts = False


class Rules:
    def __init__(self, text, read_list=None):
        """read_list(path) -> the text of a 'lists' file, or None"""
        self.parts, self.merged, self.generated, self.old, self.loans, self.wrong = {}, [], [], [], [], []
        self.shared, self.watched, self.no_list = set(), [], []  # no_list: 'lists' files that are not there
        self._listed_tests = []
        part = section = None
        for n, raw in enumerate(text.split("\n"), 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            words = line.split(None, 1)
            word, rest = words[0], (words[1].strip() if len(words) > 1 else "")
            if raw[:1] not in " \t":
                part = section = None
                if word == "part" and re.match(r"[a-z][a-z0-9]*\Z", rest):
                    if rest in self.parts:
                        self.wrong.append("line %d: part %s is there twice" % (n, rest))
                    part = self.parts.setdefault(rest, Part(rest))
                elif word in ("merged", "watched", "generated", "old-tests", "loans", "shared") and not rest:
                    section = word
                else:
                    self.wrong.append("line %d: not understood: %s" % (n, line))
            elif part and word == "does":
                part.does = rest
            elif part and word == "owns" and rest:
                part.owns.append(rest)
            elif part and word == "shares" and rest:
                part.shares.append(rest)
            elif part and word == "sorts" and rest == OLD:
                part.sorts = True
            elif part and word == "branches" and rest.startswith(PREFIX):
                part.branches.append(rest)
            elif part and word == "turn" and rest:
                part.turn = rest
            elif part and word == "lists" and rest:
                part.lists.append(rest)
            elif part and word == "proof" and rest:
                part.proof.append(rest)
            elif part and word == "note" and " : " in rest:
                g, t = rest.split(" : ", 1)
                part.notes.append((g.strip(), t.strip()))
            elif section == "merged" and rest:
                self.merged.append((word, rest))
            elif section == "generated" and rest:
                self.generated.append((word, rest))
            elif section == "watched" and not rest:
                self.watched.append(word)
            elif section == "old-tests" and not rest:
                self.old.append(word)
            elif section == "shared":
                self.shared.update(line.split())
            elif section == "loans" and len(rest.split(None, 1)) == 2 and rest.startswith(PREFIX):
                self.loans.append((word,) + tuple(rest.split(None, 1)))
            else:
                self.wrong.append("line %d: not understood: %s" % (n, line))
        for p in self.parts.values():
            for f in p.lists:
                text = read_list(f) if read_list else None
                if text is None:
                    self.no_list.append(f)
                for g in self._listed(text or ""):
                    self._listed_tests.append((g, p.name))
        self.wrong += ["%s is watched, and not in the list 'merged'" % f for f in self.watched if f not in dict(self.merged)]
        self.shared_parts = self.shared & set(self.parts)
        lines = [(g, p.name) for p in self.parts.values() for g in p.owns]
        seen = {}
        for g, name in lines:
            if g in seen:
                self.wrong.append("%s is given to %s and to %s" % (g, seen[g], name))
            seen[g] = name
        self.lines = sorted(((exactness(g), g, pattern(g), name) for g, name in lines), key=lambda x: x[0], reverse=True)

    @staticmethod
    def _listed(text):
        """tests/safety-tests.txt: '<test file without .lua> <number>' or '<folder>/* <number>', under tests/"""
        for line in text.split("\n"):
            w = line.split("#")[0].split()
            if w and re.match(r"[\w./*-]+\Z", w[0]):
                g = w[0] if w[0].startswith("tests/") else "tests/" + w[0]
                yield g if g.endswith(("*", ".lua")) else g + ".lua"

    def owner(self, path):
        """a part's name, or MERGED, GENERATED, OLD, or None"""
        if any(pattern(g).match(path) for g, _ in self.merged):
            return MERGED
        if any(pattern(g).match(path) for g, _ in self.generated):
            return GENERATED
        best = next(((name, g) for _, g, rx, name in self.lines if rx.match(path)), (None, "**"))
        m = re.match(re.escape(OWN_TESTS) + r"([^/]+)/", path)
        if m:
            return best[0] if best[1] != "**" else m.group(1) if m.group(1) in self.parts else None
        m = re.match(re.escape(GALLERY) + r"([a-z0-9]+)(_[^/]*)?\.lua\Z", path)
        if m and m.group(1) in self.parts:
            return m.group(1)
        for g, name in self._listed_tests:
            if pattern(g).match(path):
                return name
        if best[1] == "**" and any(pattern(g).match(path) for g in self.old):
            return OLD
        return best[0]

    def shares(self, part, path):
        """may this part change it beside its owner? Not when a more exact line gives the file to somebody"""
        mine = [exactness(g) for g in self.parts[part].shares if pattern(g).match(path)]
        return bool(mine) and not any(rx.match(path) and e > max(mine) for e, _, rx, _ in self.lines)

    def lent_to(self, path):
        return [b for f, b, _ in self.loans if f == path]

    def part_of(self, branch):
        """the part a branch works for: the longest name that fits"""
        rest = branch[len(PREFIX):] if branch.startswith(PREFIX) else ""
        fits = [n for n in self.parts if rest == n or rest.startswith(n + "-")]
        for p in self.parts.values():
            if any(pattern(g).match(branch) for g in p.branches):
                fits.append(p.name)
        return max(fits, key=len) if fits else None

    def note(self, owner, path):
        p = self.parts.get(owner)
        fits = [(exactness(g), t) for g, t in (p.notes if p else []) if pattern(g).match(path)]
        return max(fits)[1] if fits else ""


# ---------------------------------------------------------------- what an old test looks at

class Reach:
    """Which parts does an old test look at? By its text: it names an addon module ("UI.Rider.Home"), an addon file, or something a file's
    header lists as its API (UI.TripsHM). The names in the "shared" list of owners.txt (the ways to open a page) say nothing: nearly every
    test uses them. Nor does it count as another part that a test names one of the shared parts there (the window, the kit)."""

    def __init__(self, rules, files):
        """files = {path under Wuber/: text}"""
        self.names, twice = {}, set()
        for path, text in files.items():
            if not path.endswith(".lua") or path.startswith("Wuber/Locales/"):
                continue
            part = rules.owner(path) or "joiner"
            head = re.match(r"(?:--[^\n]*\n)*", text.replace("\r", "")).group(0)
            m = re.search(r"-- Module:\s*([\w.]+)", head)
            api = re.search(r"-- API:(.*?)(?=\n-- [A-Z]\w+:|\Z)", head, re.S)
            found = [m.group(1)] if m else []
            found += [path[len("Wuber/"):]] + re.findall(r"\b(?:UI|D|DR|Net|FX|Eats|T|Drive|Map)\.[A-Za-z]\w*", api.group(1) if api else "")
            for name in found:
                if self.names.get(name, part) != part:
                    twice.add(name)
                self.names[name] = part
        for name in twice | rules.shared:
            self.names.pop(name, None)

    def of(self, text):
        """the parts a test looks at, the shared ones among them"""
        said = set(re.findall(r'"([\w.]+)"', text)) | set(re.findall(r"(?=\b(\w+\.\w+))", text))
        said |= {re.sub(r"^.*?Wuber/", "", f).lstrip("/") for f in re.findall(r"[\w/]+\.lua", text)}
        return {self.names[s] for s in said if s in self.names}


def reach_at(repo, rules, rev):
    """Reach for the addon as this commit has it"""
    r = subprocess.run(["git", "-C", repo, "archive", "--format=tar", rev, "--", "Wuber"], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode != 0:
        raise Trouble("git archive: " + r.stderr.decode("utf-8", "replace").strip()[-300:])
    with tarfile.open(fileobj=io.BytesIO(r.stdout)) as tar:
        return Reach(rules, {m.name: tar.extractfile(m).read().decode("utf-8", "replace") for m in tar if m.isfile() and m.name.endswith(".lua")})


def cases(text):
    """(tests, checks) a test file names in its text. (join.py asks the test runner itself: tests made in a loop count there.)"""
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text or "", flags=re.S)
    text = re.sub(r"--[^\n]*", "", text)
    return (len(re.findall(r"(?<!function )(?<![\w:.])(?:T\.)?test\s*\(", text)),
            len(re.findall(r"(?<!function )(?<![\w:.])(?:T\.)?(?:eq|ok|near|assert)\s*\(", text)))


class Sight:
    """What the judge sees of a change besides the names of the files. tip None: the working tree"""

    def __init__(self, repo, rules, start, tip, changed):
        self.repo, self.rules, self.start, self.reach, self.counted = repo, rules, start, None, {}
        tests = [(letter, p) for letter, p, _ in changed if p.startswith("tests/") and p.endswith(".lua")]
        old = {p for _, p in tests if rules.owner(p) == OLD}
        lists = {p for _, p, _ in changed if p in rules.watched}
        self.old = blobs(repo, start, [p for letter, p in tests if p in old and letter != "A"] + sorted(lists))
        self.new = blobs(repo, tip, [p for letter, p in tests if letter != "D" and (p in old or p.startswith(OWN_TESTS))] + sorted(lists))
        self.marked = marked(repo, start, tip, changed)

    def looks(self, path):
        """the parts an old test looks at, by its text before the change"""
        if self.reach is None:
            self.reach = reach_at(self.repo, self.rules, self.start)
        return self.reach.of(self.old.get(path) or "")

    def tests(self, path):
        """(tests before, tests now)"""
        return self.counted.get(path) or (cases(self.old.get(path))[0], cases(self.new.get(path))[0])

    def checks(self, path):
        return cases(self.old.get(path))[1], cases(self.new.get(path))[1]

    def rows(self):
        """what the branch adds to the watched lists, or raises there"""
        out = []
        for path in self.rules.watched:
            m = re.match(r"column-(\d)\Z", dict(self.rules.merged).get(path, ""))
            sides = []
            for text in (self.old.get(path), self.new.get(path)):
                rows = [l.rstrip("\r") for l in (text or "").split("\n") if l.strip() and not l.startswith("#")]
                sides.append({(l.split("\t") + [""] * 9)[int(m.group(1)) - 1] if m else l: l for l in rows})
            before, now = sides
            for k, line in now.items():
                a, b = (next((int(w) for w in l.split("\t") if w.isdigit()), 0) for l in (before.get(k, ""), line))
                if k not in before:
                    out.append("%s: new: %s" % (path, line.replace("\t", "  ")))
                elif b > a:
                    out.append("%s: raised from %d: %s" % (path, a, line.replace("\t", "  ")))
        return out


# ---------------------------------------------------------------- git

def git(repo, *args, check=True, raw=False):
    r = subprocess.run(["git", "-C", repo, "-c", "core.quotePath=false"] + list(args),
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode != 0:
        if check:
            raise Trouble("git %s: %s" % (" ".join(args[:3]), r.stderr.decode("utf-8", "replace").strip()[-300:]))
        return None
    return r.stdout if raw else r.stdout.decode("utf-8", "replace")


def show(repo, rev, path):
    return git(repo, "show", "%s:%s" % (rev, path), check=False)


def blobs(repo, rev, paths):
    """{path: its text in this commit, or in the working tree when rev is None}; a file that is not there is left out"""
    out = {}
    if rev is None:
        for p in paths:
            try:
                with open(os.path.join(repo, p), encoding="utf-8", errors="replace", newline="") as fh:
                    out[p] = fh.read()
            except OSError:
                pass
        return out
    if not paths:
        return out
    r = subprocess.run(["git", "-C", repo, "cat-file", "--batch"], input="".join("%s:%s\n" % (rev, p) for p in paths).encode("utf-8"),
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode != 0:
        raise Trouble("git cat-file: " + r.stderr.decode("utf-8", "replace").strip()[-300:])
    at = 0
    for p in paths:
        end = r.stdout.index(b"\n", at)
        head = r.stdout[at:end].split()
        at = end + 1
        if head[-1] == b"missing":
            continue
        size = int(head[-1])
        if head[-2] == b"blob":
            out[p] = r.stdout[at:at + size].decode("utf-8", "replace")
        at += size + 1
    return out


def marked(repo, a, b, changed):
    """the files in which this change leaves conflict markers"""
    mark, out, path = re.compile(r"(<{7}|>{7}) "), set(), None
    for line in git(repo, "diff", "-U0", "--no-color", "--no-renames", "--no-ext-diff", "--no-textconv", a, *([b] if b else []), "--").split("\n"):
        if line.startswith("+++ "):
            path = line[6:].rstrip("\t\r")
        elif line.startswith("+") and mark.match(line[1:]):
            out.add(path)
    if not b:  # (a new file git does not know yet is in no diff)
        for p, text in blobs(repo, None, [p for letter, p, _ in changed if letter == "A"]).items():
            if any(mark.match(l) for l in text.split("\n")):
                out.add(p)
    return out


def rules_at(repo, rev):
    """the rules as this commit has them; None when it has none yet"""
    text = show(repo, rev, RULES)
    if text is None:
        return None
    return Rules(text, lambda f: show(repo, rev, f))


def is_ancestor(repo, a, b):
    return git(repo, "merge-base", "--is-ancestor", a, b, check=False) is not None


def known(repo, *names):
    """the commits of those names this clone knows"""
    return [c.strip() for c in (git(repo, "rev-parse", "--verify", "-q", n + "^{commit}", check=False) for n in names) if c]


def misnamed(repo, commit):
    """does this commit stand on work that is in claude/300-base and not in main? Then it is version 3 work, whatever its branch is called"""
    mains = known(repo, "refs/remotes/origin/main", "refs/heads/main")
    for base in known(repo, "refs/heads/" + BASE, "refs/remotes/origin/" + BASE) if mains else []:
        mb = (git(repo, "merge-base", base, commit, check=False) or "").strip()
        if mb and not any(is_ancestor(repo, mb, m) for m in mains):
            return True
    return False


def base_commit(repo, given=None):
    """the newest claude/300-base this clone knows: its own branch or origin's, whichever holds the other"""
    names = [given] if given else ["refs/heads/" + BASE, "refs/remotes/origin/" + BASE]
    found = known(repo, *names)
    if not found:
        raise Trouble("this clone does not know %s (git fetch origin)" % (given or BASE))
    if len(found) == 2 and is_ancestor(repo, found[0], found[1]):
        return found[1]
    return found[0]


def raw_changes(text):
    """git diff --raw -z --no-renames -> [(letter, path, new mode)]"""
    out, bits = [], text.split("\0")
    for i in range(0, len(bits) - 1, 2):
        w = bits[i].split()
        out.append((w[4][0], bits[i + 1], w[1]))
    return out


def changes(repo, a, b=None):
    """what b (or the working tree, new files too) changes against commit a"""
    got = raw_changes(git(repo, "diff", "--raw", "-z", "--no-renames", "--no-ext-diff", a, *([b] if b else []), "--"))
    if not b:
        new = git(repo, "ls-files", "--others", "--exclude-standard", "-z")
        got += [("A", p, "100644") for p in new.split("\0") if p]
    return got


# ---------------------------------------------------------------- the judgement

def lost(rules, part, letter, path, gone, fewer, sight):
    """(what is wrong, what to do) when an old test file goes, or loses tests, and it may not; else None"""
    home = "%s%s/" % (OWN_TESTS, part)
    before, now = sight.tests(path) if path.endswith(".lua") else (0, 0)
    less = "loses %d of its %d tests" % (before - now, before)
    if letter != "D" and now >= before:
        return None
    if letter != "D" and now == 0:
        return ("is an old test with no test left in it (it had %d)" % before, "Bring them back; or delete the file, with a line in %sretired.txt." % home)
    if path.endswith(".lua") and not rules.parts[part].sorts:
        looks = sight.looks(path)
        others = sorted(looks - rules.shared_parts - {part})
        ask = "If one of its cases is wrong now, change that case where it is. To take it away ask the safety builder, or the joiner to lend you the file."
        if part not in looks:
            at = "it looks at " + ", ".join(others) if others else "only at what every screen uses (%s)" % ", ".join(sorted(looks)) if looks \
                else "nobody can tell which part it looks at"
            return ("%s, and it does not look at your part: %s" % ("is an old test and is deleted" if letter == "D" else less, at), ask)
        if others and letter == "D":
            return ("is an old test that looks at other parts too: " + ", ".join(others), "Keep the file and take out only the cases about your own screen.")
        if others and path not in fewer:
            return ("%s, and it looks at other parts too: %s" % (less, ", ".join(others)),
                    "Take out only the cases about your own screen, and say so in %sretired.txt: fewer %s <which, and why>." % (home, path))
    if letter == "D" and path not in gone:
        return ("is an old test and is deleted without a word",
                "Add a line to %sretired.txt: %s <why, or the new test that catches the same>." % (home, path))
    if letter != "D" and rules.parts[part].sorts and path not in fewer:
        return (less + " without a word", "Add a line to %sretired.txt: fewer %s <why, or where they are now>." % (home, path))
    return None


def judge(rules, branch, changed, retired, sight):
    """(problems, facts): problems = [(path, what is wrong, what to do)]; retired = the text of the part's retired.txt; sight = Sight(...)"""
    part = rules.part_of(branch)
    facts = {"part": part, "old": [], "rows": sight.rows()}
    if not part:
        names = ", ".join(sorted(rules.parts))
        return [("", 'no part of version 3 is called like branch "%s"' % branch,
                 "Name the branch claude/300-<part>-<what>. The parts: %s." % names)], facts
    problems = []
    turn = rules.parts[part].turn
    if turn and turn != branch:
        problems.append(("", 'part "%s" takes one branch at a time, and it is %s' % (
            part, "nobody's turn now" if turn == "nobody" else "the turn of " + turn),
            "Ask the joiner for the turn (the line 'turn' in %s)." % RULES))
    gone, fewer = set(), set()
    for line in retired.split("\n"):
        w = line.split("#")[0].split()
        if len(w) >= 4 and w[0] == "fewer":
            fewer.add(w[1])
        elif len(w) >= 3:  # the file and a reason of at least two words
            gone.add(w[0])
    home = "%s%s/" % (OWN_TESTS, part)
    for letter, path, mode in changed:
        owner = rules.owner(path)
        lent = rules.lent_to(path)
        if owner == OLD:
            facts["old"].append((letter, path))
        if path in sight.marked:
            problems.append((path, "has the marks of an unfinished merge in it (<<<<<<<)", "Settle the clash and take the marks out."))
        m = re.match(re.escape(OWN_TESTS) + r"([^/]+)/(.*/)?([^/]*)\.lua\Z", path)
        if m and letter != "D" and not path.startswith(OWN_TESTS + "joiner/lists/") \
                and (m.group(2) or not m.group(3).endswith("_test")) and (m.group(3).endswith("_test") or sight.tests(path)[1]):
            name = re.sub(r"^tests?_|_tests?$", "", m.group(3))
            problems.append((path, "has tests in it that never run", "Only %s%s/<name>_test.lua is found, right in that folder: call it %s%s/%s_test.lua."
                             % (OWN_TESTS, m.group(1), OWN_TESTS, m.group(1), name)))
        if mode in ("120000", "160000"):
            problems.append((path, "is a link to somewhere else", "Add the file itself."))
        elif part == "joiner":
            continue  # (brings main in, settles clashes, lends files: it may change everything)
        elif branch in lent:
            continue
        elif lent:
            problems.append((path, "is lent to " + " and ".join(lent),
                             "Wait until that work is joined, then take claude/300-base in and make your change there. (Joined already? Then the joiner takes the line out of 'loans'.)"))
        elif owner == part or rules.shares(part, path):
            continue
        elif owner == GENERATED:
            how = next(h for g, h in rules.generated if pattern(g).match(path))
            problems.append((path, "is written by a tool (%s)" % how, "Leave it as it was: the joiner writes it new."))
        elif owner == MERGED:
            if letter == "D":
                problems.append((path, "is a list every part uses", "It can not be deleted."))
        elif owner == OLD:
            if letter == "A":
                problems.append((path, "is a new test in an old folder", "Put it in %s." % home))
            else:
                wrong = lost(rules, part, letter, path, gone, fewer, sight)
                if wrong:
                    problems.append((path,) + wrong)
        else:
            name = owner or "joiner"
            does = rules.parts[name].does if name in rules.parts else ""
            problems.append((path, "belongs to %s (%s)" % (name, does.split(":")[0].rstrip(".")),
                             rules.note(name, path) or "Ask the %s builder, or the joiner to lend it to you (loans in %s)." % (name, RULES)))
    facts["old"] = [old_line(letter, path, sight) for letter, path in facts["old"]]
    return problems, facts


def old_line(letter, path, sight):
    out = "old test %s: %s" % ({"D": "deleted", "A": "added"}.get(letter, "changed"), path)
    if not path.endswith(".lua"):
        return out
    (t0, t1), (c0, c1) = sight.tests(path), sight.checks(path)
    if letter in "AD":
        return "%s (%d tests)" % (out, t1 if letter == "A" else t0)
    return out + (" (%d tests before, %d now)" % (t0, t1) if t0 != t1 else " (%d tests)" % t0) \
        + (", %d checks before, %d now" % (c0, c1) if c1 < c0 else "")


def report(branch, part, problems, head="owners"):
    files = len({p for p, _, _ in problems if p})
    out = ['%s: NO: branch %s (part "%s")%s' % (head, branch, part or "?",
           " changes %d file%s it may not:" % (files, "" if files == 1 else "s") if files else ":")]
    told = set()
    for path, what, do in problems:
        out.append("  %s%s%s" % (path, " " if path else "", what))
        if do not in told:
            out.append("      " + do)
            told.add(do)
    return "\n".join(out)


def judge_commits(repo, rules, branch, start, tip):
    """tip = a commit; the branch's own work against start"""
    part = rules.part_of(branch)
    retired = show(repo, tip, "%s%s/retired.txt" % (OWN_TESTS, part)) if part else None
    changed = changes(repo, start, tip)
    return judge(rules, branch, changed, retired or "", Sight(repo, rules, start, tip, changed))


def check(a):
    repo = a.repo
    if a.hosted:
        branch, base = a.branch or os.environ.get("HEAD_REF", ""), os.environ.get("BASE_REF", "")
        if base != BASE:
            print("owners: not a pull request into %s: nothing to judge" % BASE)
            return 0
        if git(repo, "rev-parse", "-q", "--verify", "HEAD^2", check=False) is None:
            raise Trouble("the checked-out commit is not the pull request's merge commit with its parents (fetch-depth 2)")
        start, tip = "HEAD^1", "HEAD"
    else:
        branch = a.branch or (git(repo, "symbolic-ref", "--short", "-q", "HEAD", check=False) or "").strip()
        if not branch.startswith(PREFIX) or branch == BASE:
            if branch and branch not in ("main", BASE) and not branch.startswith("release/") and misnamed(repo, a.branch or "HEAD"):
                print('owners: NO: branch %s stands on %s, so it is version 3 work, and its name does not begin with "%s"' % (branch, BASE, PREFIX))
                print("      Name it after your part: git branch -m claude/300-<part>-<what>  (the parts: %s)" % RULES)
                return 1
            print("owners: %s is not a version 3 work branch: nothing to judge" % (branch or "no branch"))
            return 0
        base = base_commit(repo, a.base)
        tip = None if not a.branch else git(repo, "rev-parse", "--verify", a.branch + "^{commit}").strip()
        start = (git(repo, "merge-base", base, tip or "HEAD", check=False) or "").strip()
        if not start:
            raise Trouble("%s and %s have no commit in common" % (branch, BASE))
    rules = rules_at(repo, start if a.hosted else base)
    if rules is None:
        print("owners: %s has no %s yet: nothing to judge" % (BASE, RULES))
        return 0
    if rules.wrong:
        raise Trouble("%s on %s is not in order: %s" % (RULES, BASE, "; ".join(rules.wrong)))
    if tip:
        problems, facts = judge_commits(repo, rules, branch, start, tip)
    else:
        part, text = rules.part_of(branch), ""
        path = os.path.join(repo, "%s%s" % (OWN_TESTS, part), "retired.txt")
        if os.path.exists(path):
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
        changed = changes(repo, start)
        problems, facts = judge(rules, branch, changed, text, Sight(repo, rules, start, None, changed))
    if problems:
        print(report(branch, facts["part"], problems))
        return 1
    print('owners: OK: branch %s (part "%s") changes only files it may' % (branch, facts["part"]))
    for line in facts["old"] + facts["rows"]:
        print("  " + line)
    return 0


def reach_list(repo, rules, asked):
    files = (git(repo, "ls-tree", "-r", "--name-only", "-z", "HEAD", "--", "tests") or "").split("\0")
    old = [f for f in files if f.endswith(".lua") and rules.owner(f) == OLD]
    unknown = [a for a in asked if a not in rules.parts and a not in old]
    if unknown:
        raise Trouble("no part and no old test: " + ", ".join(unknown))
    reach = reach_at(repo, rules, "HEAD")
    texts = git(repo, "archive", "--format=tar", "HEAD", "--", "tests", raw=True)
    with tarfile.open(fileobj=io.BytesIO(texts)) as tar:
        looks = {m.name: reach.of(tar.extractfile(m).read().decode("utf-8", "replace")) for m in tar if m.name in set(old)}
    for f in asked:
        if f in looks:
            print("%s: %s" % (f, ", ".join(sorted(looks[f])) or "nobody can tell"))
    for name in [a for a in asked if a in rules.parts] or ([] if asked else sorted(rules.parts)):
        mine = sorted(f for f in looks if name in looks[f])
        alone = [f for f in mine if not looks[f] - rules.shared_parts - {name}]
        if not mine:
            continue
        print("%s: %d old tests look at it; it may delete %d of them:" % (name, len(mine), len(alone)))
        if asked:
            for f in mine:
                print("  %-60s %s" % (f, "only this part" if f in alone else "also " + ", ".join(sorted(looks[f] - rules.shared_parts - {name}))))
    return 0


def lists_missing(repo):
    """the 'lists' files of owners.txt that are not there. (Not a fault for self_check: another branch may still have to bring them.)"""
    return Rules(blobs(repo, None, [RULES]).get(RULES, ""), lambda f: blobs(repo, None, [f]).get(f)).no_list


def self_check(repo):
    """is owners.txt in order against the files that are there? -> list of faults"""
    def read(f):
        try:
            with open(os.path.join(repo, f), encoding="utf-8") as fh:
                return fh.read()
        except OSError:
            return None
    text = read(RULES)
    if text is None:
        return ["no " + RULES]
    rules = Rules(text, read)
    wrong = list(rules.wrong)
    files = [f for f in git(repo, "ls-files", "-co", "--exclude-standard", "-z").split("\0") if f]
    for p in rules.parts.values():
        if not p.does:
            wrong.append("part %s has no 'does' line" % p.name)
        for g in p.owns:
            # (a whole folder may still be empty: another branch brings it)
            if not g.endswith("/**") and not any(pattern(g).match(f) for f in files) and g.startswith("Wuber/"):
                wrong.append("part %s owns %s, and there is no such file" % (p.name, g))
        if p.turn and p.turn != "nobody" and rules.part_of(p.turn) != p.name:
            wrong.append("the turn of part %s is given to %s, a branch of another part" % (p.name, p.turn))
    lent = [l[:2] for l in rules.loans]
    wrong += ["%s is lent to %s twice" % l for l in sorted(set(lent)) if lent.count(l) > 1]
    for f, b, _ in rules.loans:
        if f not in files:
            wrong.append("%s is lent out, and there is no such file" % f)
        if not rules.part_of(b):
            wrong.append("%s is lent to %s, a branch of no part" % (f, b))
    for g, _ in rules.merged + rules.generated:
        if not any(pattern(g).match(f) for f in files):
            wrong.append("%s is in %s, and there is no such file" % (g, RULES))
    for f in files:
        if f.startswith("Wuber/") and rules.owner(f) in (None, "joiner"):
            wrong.append("%s: no part owns this addon file" % f)
        if f.startswith(OWN_TESTS) and rules.owner(f) is None:
            wrong.append("%s: there is no part of that name" % f)
    if "joiner" not in rules.parts:
        wrong.append("there is no part joiner")
    return wrong


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=["check", "who", "reach", "self"])
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--branch")
    ap.add_argument("--base")
    ap.add_argument("--repo", default=".")
    ap.add_argument("--hosted", action="store_true")
    a = ap.parse_args(argv)
    try:
        a.repo = git(a.repo, "rev-parse", "--show-toplevel").strip()  # (from a folder inside it git would see only that folder)
        if a.what == "check":
            return check(a)
        if a.what == "self":
            wrong = self_check(a.repo) + ["%s is not there, and it names tests that nobody else may change" % f for f in lists_missing(a.repo)]
            print("\n".join("owners: " + w for w in wrong) or "owners: %s is in order" % RULES)
            return 1 if wrong else 0
        with open(os.path.join(a.repo, RULES), encoding="utf-8") as fh:
            rules = Rules(fh.read(), lambda f: blobs(a.repo, None, [f]).get(f))
        if a.what == "reach":
            return reach_list(a.repo, rules, [p.replace("\\", "/") for p in a.paths])
        for p in a.paths:
            p = p.replace("\\", "/")
            name = rules.owner(p)
            say = {MERGED: "every part (merged entry by entry)", GENERATED: "nobody by hand: a tool writes it",
                   OLD: "every part (a test from before version 3)", None: "the joiner"}
            print("%s: %s" % (p, say.get(name) or "%s (%s)" % (name, rules.parts[name].does)))
        return 0
    except Trouble as e:
        print("owners: COULD NOT FIND OUT: %s" % e)
        return 2


if __name__ == "__main__":
    sys.exit(main())
