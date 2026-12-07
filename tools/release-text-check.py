#!/usr/bin/env python3
"""release-text-check.py: the public-text check for release text, commit messages, branch names and pull request text.

    python tools/release-text-check.py --release                 release text of this checkout (see RELEASE_GLOBS)
    python tools/release-text-check.py --files F [F ...]         these files, as release text
    python tools/release-text-check.py --message FILE            a commit message file (lines starting with # are dropped)
    python tools/release-text-check.py --branch NAME             a branch name
    python tools/release-text-check.py --pr-text FILE            a pull request title and body
    python tools/release-text-check.py --pr-env                  the pull request of a CI run (PR_TITLE, PR_BODY, PR_BRANCH)
    python tools/release-text-check.py --range BASE..HEAD        the messages of those commits
    python tools/release-text-check.py --pre-push                a git pre-push hook: reads the hook's lines from stdin
    options: --rules FILE (default tools/release-text-rules.txt)   --patterns FILE (repeatable; the scrub-check list
             format; the private list goes here, and its hits never print the matched text)

The rules are in tools/release-text-rules.txt (kinds and format are explained at the top of that file). Exit 0: clean.
Exit 1: a hit. Exit 2: bad usage. A hit prints "<where>:<line>: <kind>: <message>" and never the text that matched.
Branch names must also look like <claude|author|google|agy>/<lowercase words, digits, - . _>, or release/<x.y.z> (the one branch of a release).
Hooks: tools/hooks/commit-msg and tools/hooks/pre-push call this; `git config core.hooksPath tools/hooks` turns them on.
Python 3, standard library only.
"""
import glob
import importlib.util
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DEFAULT_RULES = os.path.join(HERE, "release-text-rules.txt")
RELEASE_GLOBS = ["release/*.md", "release/changes/*.md", "release/*.txt", "release/*.html", "docs/release-notes-*.md", "docs/curseforge-page.md"]
BRANCH_OK = re.compile(r"^(?:(claude|author|google|agy)/[a-z0-9][a-z0-9._-]*|release/\d+\.\d+\.\d+)$")
# which kinds apply to which kind of text
APPLIES = {
    "files": {"prose-size", "prose-hype", "prose-compare", "price", "names", "private"},
    "pr": {"prose-size", "prose-hype", "prose-compare", "price", "names", "private"},
    "message": {"prose-size", "prose-hype", "prose-compare", "price", "private"},
    "branch": {"private"},
}


def load_rules(path):
    rules, allow = [], []
    with open(path, encoding="utf-8") as f:
        for n, raw in enumerate(f, 1):
            line = raw.rstrip("\r\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            parts = line.split("\t")
            if parts[0] == "ALLOW" and len(parts) >= 2:
                allow.append(re.compile(parts[1], re.I))
                continue
            if len(parts) != 3 or not parts[2].strip():
                raise ValueError("%s:%d: need KIND<TAB>REGEX<TAB>message" % (path, n))
            try:
                rules.append((parts[0], re.compile(parts[1], re.I), parts[2].strip()))
            except re.error as e:
                raise ValueError("%s:%d: bad regex: %s" % (path, n, e))
    return rules, allow


def load_scrub():
    spec = importlib.util.spec_from_file_location("scrub_check", os.path.join(ROOT, "scrub-check.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def scan(where, text, kind_of_text, rules, allow):
    """[(where, line, kind, message)] for one text. Never carries the matched text.
    An ALLOW pattern that starts with ^ exempts the whole line (Co-Authored-By lines); any other ALLOW pattern exempts
    a match that contains it (the GitHub no-reply address)."""
    hits = []
    kinds = APPLIES[kind_of_text]
    whole = [a for a in allow if a.pattern.startswith("^")]
    part = [a for a in allow if not a.pattern.startswith("^")]
    for i, line in enumerate(text.splitlines(), 1):
        if any(a.search(line) for a in whole):
            continue
        for kind, rx, msg in rules:
            if kind not in kinds:
                continue
            for m in rx.finditer(line):
                if any(a.search(m.group(0)) for a in part):
                    continue
                hits.append((where, i, kind, msg))
                break
    return hits


def scan_with_lists(where, text, kind_of_text, rules, allow, lists):
    hits = scan(where, text, kind_of_text, rules, allow)
    for pats, pallow in lists:
        for i, line in enumerate(text.splitlines(), 1):
            if any(a.search(line) for a in pallow):
                continue
            for name, rx in pats:
                if rx.search(line):
                    hits.append((where, i, "pattern", "matches the pattern %s of the private list (text not shown)" % name))
    return hits


def check_branch(name, rules, allow, lists):
    hits = scan_with_lists("branch " + name, name, "branch", rules, allow, lists)
    if not BRANCH_OK.match(name) and name not in ("main",):
        hits.append(("branch " + name, 1, "branch", "a branch is named claude/<words>, author/<words>, google/<words> or agy/<words>, lowercase, or release/<x.y.z>"))
    return hits


def git(*args):
    r = subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", errors="replace", cwd=ROOT)
    return r.returncode, r.stdout


def commit_messages(rev_range):
    rc, out = git("log", "--format=%H%x1f%B%x1e", rev_range)
    if rc != 0:
        raise ValueError("git log %s failed" % rev_range)
    msgs = []
    for rec in out.split("\x1e"):
        rec = rec.strip("\n")
        if "\x1f" in rec:
            sha, body = rec.split("\x1f", 1)
            msgs.append((sha.strip()[:10], body))
    return msgs


def pre_push(stdin, rules, allow, lists):
    hits = []
    zero = "0" * 40
    for raw in stdin.read().splitlines():
        parts = raw.split()
        if len(parts) < 4:
            continue
        local_ref, local_sha, remote_ref, remote_sha = parts[:4]
        if local_sha == zero or not remote_ref.startswith("refs/heads/"):
            continue  # a deletion, or a tag (tags are the maintainer's, not judged here)
        hits += check_branch(remote_ref[len("refs/heads/"):], rules, allow, lists)
        rng = local_sha if remote_sha == zero else "%s..%s" % (remote_sha, local_sha)
        if remote_sha == zero:
            rc, out = git("rev-list", local_sha, "--not", "--remotes")
            if rc == 0:
                shas = out.split()
                msgs = []
                for sha in shas:
                    _, body = git("log", "-1", "--format=%B", sha)
                    msgs.append((sha[:10], body))
            else:
                msgs = []
        else:
            msgs = commit_messages(rng)
        for sha, body in msgs:
            hits += scan_with_lists("commit " + sha, body, "message", rules, allow, lists)
    return hits


def release_files():
    out = []
    for g in RELEASE_GLOBS:
        out += sorted(glob.glob(os.path.join(ROOT, g)))
    return out


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def main(argv):
    args = list(argv)

    def opt(flag, many=False):
        vals = []
        while flag in args:
            i = args.index(flag)
            vals.append(args[i + 1])
            del args[i:i + 2]
        return vals if many else (vals[0] if vals else None)

    try:
        rules_path = opt("--rules") or DEFAULT_RULES
        rules, allow = load_rules(rules_path)
        lists = []
        for p in opt("--patterns", many=True):
            scrub = load_scrub()
            lists.append(scrub.load_patterns(p))
    except (OSError, ValueError, IndexError) as e:
        sys.stderr.write("release-text-check: %s\n" % e)
        return 2
    hits, checked = [], 0
    try:
        if "--release" in args:
            args.remove("--release")
            for f in release_files():
                checked += 1
                hits += scan_with_lists(os.path.relpath(f, ROOT).replace(os.sep, "/"), read(f), "files", rules, allow, lists)
        if "--files" in args:
            i = args.index("--files")
            files = [a for a in args[i + 1:] if not a.startswith("--")]
            del args[i:i + 1 + len(files)]
            for f in files:
                checked += 1
                hits += scan_with_lists(f, read(f), "files", rules, allow, lists)
        m = opt("--message")
        if m:
            checked += 1
            text = "\n".join(l for l in read(m).splitlines() if not l.startswith("#"))
            hits += scan_with_lists("commit message", text, "message", rules, allow, lists)
        b = opt("--branch")
        if b:
            checked += 1
            hits += check_branch(b, rules, allow, lists)
        p = opt("--pr-text")
        if p:
            checked += 1
            hits += scan_with_lists("pull request", read(p), "pr", rules, allow, lists)
        if "--pr-env" in args:
            args.remove("--pr-env")
            checked += 1
            text = (os.environ.get("PR_TITLE", "") + "\n" + os.environ.get("PR_BODY", ""))
            hits += scan_with_lists("pull request", text, "pr", rules, allow, lists)
            if os.environ.get("PR_BRANCH"):
                hits += check_branch(os.environ["PR_BRANCH"], rules, allow, lists)
        r = opt("--range")
        if r:
            for sha, body in commit_messages(r):
                checked += 1
                hits += scan_with_lists("commit " + sha, body, "message", rules, allow, lists)
        if "--pre-push" in args:
            args.remove("--pre-push")
            checked += 1
            hits += pre_push(sys.stdin, rules, allow, lists)
    except (OSError, ValueError, IndexError) as e:
        sys.stderr.write("release-text-check: %s\n" % e)
        return 2
    if args:
        sys.stderr.write("release-text-check: unknown arguments %s (see the top of this file)\n" % args)
        return 2
    if checked == 0:
        sys.stderr.write(__doc__)
        return 2
    for where, line, kind, msg in hits:
        print("%s:%d: %s: %s" % (where, line, kind, msg))
    print("release-text-check: %d texts checked, %d hits" % (checked, len(hits)))
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
