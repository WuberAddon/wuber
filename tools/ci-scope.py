#!/usr/bin/env python3
"""Which hosted checks does this pull request need? (the maintainer's gate change of 14 Dec 2026.) Standard library only.

  python3 tools/ci-scope.py --event pull_request|push|schedule|workflow_dispatch [--head-ref BRANCH]

Prints (and writes to GITHUB_OUTPUT):
  heavy=yes|no   no: a docs-only pull request. Only the quick checks run (ci.yml: quick and quick-changed).
  layout=yes|no  no: no screen, word or layout-check input changed. The layout and layout-extra jobs of checks-heavy.yml
                 pass at once, like the languages pass (tools/text-scope.sh).
Read from the tested merge commit: the files that differ from its first parent (checkout with fetch-depth 2 or more).
Anything but a pull request (push to main, nightly, by hand), a release pull request (head release/...; also read from
the environment's HEAD_REF), a commit that is no merge, and every doubt answer yes.
"""
import argparse
import os
import re
import subprocess
import sys

# docs-only: never these folders or kinds of file, whatever else matches
NOT_DOC_DIRS = re.compile(r"^(Wuber|lab|tests|tools|\.github)/")
CODE_EXT = re.compile(r"\.(lua|toc|py|sh|js|ps1|cmd|bat|xml|yml|yaml)$", re.I)
DOC = [re.compile(p) for p in (r"^docs/", r"\.md$", r"^release/changes/", r"^site/.*\.(md|txt|html)$", r"^\.agents/")]

# a feature's tests live in its own folder (docs/FEATURES.md): never shipped, so they draw nothing
FEATURE_TEST = re.compile(r"^Wuber/Features/[^/]+/tests/")
# paths whose change always needs the layout check: the screens and words, the check itself, the fake game it draws
# with, the Lab (its photo tour is the list of screens) and the job's own wiring
LAYOUT = [re.compile(p) for p in (
    r"^Wuber/(UI|Theme|Locales|Media|FX)/", r"^Wuber/Features/[^/]+/[^/]+$", r"^Wuber/[^/]+$", r"\.toc$", r"^Wuber/Core/(Words|Locale|Places)\.lua$", r"^lab/",
    r"^tests/(layout|preview|lib)/", r"^tests/fixtures/(?!test-times\.txt$)", r"^tests/harness", r"^tests/locale/fit_",
    r"^tools/layout", r"^tools/preview/", r"^tools/(text-scope\.sh|forbidden\.lua|ci-scope\.py)$",
    r"^\.github/(actions/|workflows/checks-heavy\.yml$)",
)]
# any other addon file needs it when it draws or holds player text (before or after the change) ...
DRAWS = re.compile(r"CreateFrame|CreateFontString|CreateTexture|CreateAnimationGroup|SetPoint|SetSize|SetWidth|SetHeight"
                   r"|SetText|SetFont|SetTexture|SetAtlas|SetShown|\bW\.UI\b|\bW\.Theme\b|W\.L[\[(f]|W\.LWords|(?<![\w.])L\[")
# ... or a changed line, not a comment, holds a quoted literal with two words (as tools/text-scope.sh counts words)
TWO_WORDS = re.compile(r"\"[^\"]*[A-Za-z] +[A-Za-z][^\"]*\"|'[^']*[A-Za-z] +[A-Za-z][^']*'")


def is_doc(path):
    if NOT_DOC_DIRS.search(path) or CODE_EXT.search(path):
        return False
    return any(p.search(path) for p in DOC)


def docs_only(paths):
    return bool(paths) and all(is_doc(p) for p in paths)


def layout_needed(paths, texts, changed_lines):
    """texts(path) -> (before, after), None where the file does not exist; changed_lines(path) -> added and removed lines."""
    if not paths:
        return True
    for p in paths:
        if any(r.search(p) for r in LAYOUT):
            return True
        if not p.startswith("Wuber/") or FEATURE_TEST.search(p):
            continue
        if not p.endswith(".lua"):
            return True
        before, after = texts(p)
        if before is None or after is None:  # a new or deleted addon file
            return True
        if DRAWS.search(before) or DRAWS.search(after):
            return True
        if any(TWO_WORDS.search(l) for l in changed_lines(p) if not l.lstrip().startswith("--")):
            return True
    return False


def git(*args):
    return subprocess.run(["git", "-c", "core.quotePath=false", *args], capture_output=True, check=True).stdout.decode(
        "utf-8", "replace")


def show(rev, path):
    try:
        return git("show", "%s:%s" % (rev, path))
    except subprocess.CalledProcessError:
        return None


def decide(event, head_ref=""):
    """(heavy, layout, why)"""
    if (head_ref or "").startswith("release/"):
        return True, True, "release pull request (%s): everything runs" % head_ref
    if event != "pull_request":
        return True, True, "not a pull request (%s): everything runs" % (event or "no event")
    try:
        git("rev-parse", "--verify", "--quiet", "HEAD^2")  # the merge commit of a pull request has two parents
        paths = [p for p in git("diff", "--name-only", "--no-renames", "-z", "HEAD^1", "HEAD").split("\0") if p]
        if not paths:
            return True, True, "no changed file found: everything runs"
        if docs_only(paths):
            return False, False, "docs only (%d files): the quick checks only" % len(paths)
        layout = layout_needed(
            paths, lambda p: (show("HEAD^1", p), show("HEAD", p)),
            lambda p: [l[1:] for l in git("diff", "-U0", "HEAD^1", "HEAD", "--", p).splitlines()
                       if l[:1] in "+-" and l[:3] not in ("+++", "---")])
        return True, layout, ("screens, words or layout-check inputs changed: everything runs" if layout else
                              "no screen or word changed: the layout check is skipped")
    except (OSError, subprocess.CalledProcessError) as e:
        return True, True, "could not read the change (%s): everything runs" % e


def main(argv=None, env=os.environ):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--event", required=True)
    ap.add_argument("--head-ref", default=env.get("HEAD_REF", ""))
    a = ap.parse_args(argv)
    heavy, layout, why = decide(a.event, a.head_ref)
    lines = "heavy=%s\nlayout=%s\n" % ("yes" if heavy else "no", "yes" if layout else "no")
    print("ci-scope: " + why)
    sys.stdout.write(lines)
    if env.get("GITHUB_OUTPUT"):
        with open(env["GITHUB_OUTPUT"], "a", encoding="utf-8") as fh:
            fh.write(lines)
    return 0


if __name__ == "__main__":
    sys.exit(main())
