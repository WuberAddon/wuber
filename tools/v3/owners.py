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
        self.owns, self.branches, self.lists, self.notes, self.proof = [], [], [], [], []


class Rules:
    def __init__(self, text, read_list=None):
        """read_list(path) -> the text of a 'lists' file, or None"""
        self.parts, self.merged, self.generated, self.old, self.loans, self.wrong = {}, [], [], [], [], []
        self.shared = set()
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
                elif word in ("merged", "generated", "old-tests", "loans", "shared") and not rest:
                    section = word
                else:
                    self.wrong.append("line %d: not understood: %s" % (n, line))
            elif part and word == "does":
                part.does = rest
            elif part and word == "owns" and rest:
                part.owns.append(rest)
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
                for g in self._listed((read_list(f) if read_list else None) or ""):
                    self._listed_tests.append((g, p.name))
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
    header lists as its API (UI.TripsHM). What the "shared" list of owners.txt names (the window, the kit, the ways to open a page) says
    nothing: nearly every test uses it."""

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
        self.shared = rules.shared

    def of(self, text):
        """the parts a test looks at"""
        said = set(re.findall(r'"([\w.]+)"', text)) | set(re.findall(r"(?=\b(\w+\.\w+))", text))
        said |= {re.sub(r"^.*?Wuber/", "", f).lstrip("/") for f in re.findall(r"[\w/]+\.lua", text)}
        return {self.names[s] for s in said if s in self.names} - self.shared


def reach_at(repo, rules, rev):
    """Reach for the addon as this commit has it"""
    r = subprocess.run(["git", "-C", repo, "archive", "--format=tar", rev, "--", "Wuber"], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode != 0:
        raise Trouble("git archive: " + r.stderr.decode("utf-8", "replace").strip()[-300:])
    with tarfile.open(fileobj=io.BytesIO(r.stdout)) as tar:
        return Reach(rules, {m.name: tar.extractfile(m).read().decode("utf-8", "replace") for m in tar if m.isfile() and m.name.endswith(".lua")})


def looks_at(repo, rules, rev, changed):
    """{deleted old test: the parts it looks at}"""
    gone = [p for letter, p, _ in changed if letter == "D" and rules.owner(p) == OLD and p.endswith(".lua")]
    if not gone:
        return {}
    reach = reach_at(repo, rules, rev)
    return {p: reach.of(show(repo, rev, p) or "") for p in gone}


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


def rules_at(repo, rev):
    """the rules as this commit has them; None when it has none yet"""
    text = show(repo, rev, RULES)
    if text is None:
        return None
    return Rules(text, lambda f: show(repo, rev, f))


def is_ancestor(repo, a, b):
    return git(repo, "merge-base", "--is-ancestor", a, b, check=False) is not None


def base_commit(repo, given=None):
    """the newest claude/300-base this clone knows: its own branch or origin's, whichever holds the other"""
    names = [given] if given else ["refs/heads/" + BASE, "refs/remotes/origin/" + BASE]
    found = [c.strip() for c in (git(repo, "rev-parse", "--verify", "-q", n + "^{commit}", check=False) for n in names) if c]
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

def judge(rules, branch, changed, retired="", looks=None):
    """(problems, facts): problems = [(path, what is wrong, what to do)]; retired = the text of the part's retired.txt;
    looks = looks_at(...) for the old tests that go"""
    part = rules.part_of(branch)
    facts = {"part": part, "old": [], "merged": []}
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
    gone = set()
    for line in retired.split("\n"):
        w = line.split("#")[0].split()
        if len(w) >= 3:  # the file and a reason of at least two words
            gone.add(w[0])
    home = "%s%s/" % (OWN_TESTS, part)
    for letter, path, mode in changed:
        owner = rules.owner(path)
        if mode in ("120000", "160000"):
            problems.append((path, "is a link to somewhere else", "Add the file itself."))
        elif part == "joiner":
            continue  # (brings main in, settles clashes, lends files: it may change everything)
        elif branch in rules.lent_to(path):
            continue
        elif rules.lent_to(path):
            problems.append((path, "is lent to " + " and ".join(rules.lent_to(path)),
                             "Wait until that branch is joined, then take claude/300-base in and make your change there."))
        elif owner == part:
            continue
        elif owner == GENERATED:
            how = next(h for g, h in rules.generated if pattern(g).match(path))
            problems.append((path, "is written by a tool (%s)" % how, "Leave it as it was: the joiner writes it new."))
        elif owner == MERGED:
            facts["merged"].append(path)
            if letter == "D":
                problems.append((path, "is a list every part uses", "It can not be deleted."))
        elif owner == OLD:
            facts["old"].append((letter, path))
            if letter == "A":
                problems.append((path, "is a new test in an old folder", "Put it in %s." % home))
            elif letter == "D" and path not in gone:
                problems.append((path, "is an old test and is deleted without a word",
                                 "Add a line to %sretired.txt: %s <why, or the new test that catches the same>." % (home, path)))
            elif letter == "D" and (looks or {}).get(path, set()) - {part}:
                problems.append((path, "is an old test that looks at other parts too: " + ", ".join(sorted(looks[path] - {part})),
                                 "Keep the file and take out only the cases about your own screen."))
        else:
            name = owner or "joiner"
            does = rules.parts[name].does if name in rules.parts else ""
            problems.append((path, "belongs to %s (%s)" % (name, does.split(":")[0].rstrip(".")),
                             rules.note(name, path) or "Ask the %s builder, or the joiner to lend it to you (loans in %s)." % (name, RULES)))
    return problems, facts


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
    return judge(rules, branch, changed, retired or "", looks_at(repo, rules, start, changed))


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
        path = os.path.join(git(repo, "rev-parse", "--show-toplevel").strip(), "%s%s" % (OWN_TESTS, part), "retired.txt")
        if os.path.exists(path):
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
        changed = changes(repo, start)
        problems, facts = judge(rules, branch, changed, text, looks_at(repo, rules, start, changed))
    if problems:
        print(report(branch, facts["part"], problems))
        return 1
    print('owners: OK: branch %s (part "%s") changes only files it may' % (branch, facts["part"]))
    for letter, path in facts["old"]:
        print("  old test %s: %s" % ("deleted" if letter == "D" else "changed", path))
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
            print("%s: %s" % (f, ", ".join(sorted(looks[f])) or "no part"))
    for name in [a for a in asked if a in rules.parts] or ([] if asked else sorted(rules.parts)):
        mine = sorted(f for f in looks if name in looks[f])
        alone = [f for f in mine if looks[f] == {name}]
        if not mine:
            continue
        print("%s: %d old tests look at it; it may delete %d of them:" % (name, len(mine), len(alone)))
        if asked:
            for f in mine:
                print("  %-60s %s" % (f, "only this part" if f in alone else "also " + ", ".join(sorted(looks[f] - {name}))))
    return 0


def self_check(repo):
    """is owners.txt in order against the files that are there? -> list of faults"""
    top = git(repo, "rev-parse", "--show-toplevel").strip()

    def read(f):
        try:
            with open(os.path.join(top, f), encoding="utf-8") as fh:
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
    lent = [f for f, _, _ in rules.loans]
    wrong += ["%s is lent out twice" % f for f in sorted(set(lent)) if lent.count(f) > 1]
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
        if a.what == "check":
            return check(a)
        if a.what == "self":
            wrong = self_check(a.repo)
            print("\n".join("owners: " + w for w in wrong) or "owners: %s is in order" % RULES)
            return 1 if wrong else 0
        top = git(a.repo, "rev-parse", "--show-toplevel").strip()
        with open(os.path.join(top, RULES), encoding="utf-8") as fh:
            rules = Rules(fh.read(), lambda f: open(os.path.join(top, f), encoding="utf-8").read()
                          if os.path.exists(os.path.join(top, f)) else None)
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
