#!/usr/bin/env python3
"""tools/premerge.py: make a pull request that conflicts only in generated files mergeable again, without a person.

    python tools/premerge.py <PR> [--repo DIR] [--worktree DIR] [--no-push] [--jobs N]
    python tools/premerge.py --head claude/x --base main [...]        (no gh: name the branches yourself)
    python tools/premerge.py <PR> --check                               only say whether the drivers settle every clash
                                                                        (git merge-tree, no worktree, nothing written)

GitHub merges on its own servers and never runs our merge drivers, so a pull request whose base moved shows CONFLICTING
even when every clash is in a file a driver can merge (tests/fixtures/test-times.txt, tests/locale/fit_known.lua,
tests/locale/fit_coverage.txt: .gitattributes and tools/merge-drivers/README.md). This does the merge here:
  1. reads the PR (gh pr view): open, same repository, head branch claude/..., no "google" label; else it stops
  2. turns the merge drivers on in this clone (tools/merge-drivers/setup.py; one time, idempotent)
  3. in its own worktree (default <repo>-wt/premerge-<PR> beside the main checkout; reused when it exists and is clean;
     never the main checkout, never a branch switch there) checks out the PR head and merges origin/<base> into it
     (git merge --no-ff, a merge commit; never a rebase, never a force-push)
  4. a conflict the drivers did not settle: the merge is aborted and it stops: NEEDS A PERSON, with the files
  5. regenerates what a driver merged when both sides changed it:
       fit_known.lua    the languages pass (tools/layout-check.lua --languages-only) on the merged tree; entries that now
                        fit are taken off, entries whose source line only moved get their new key; the pass is run again
                        and must pass
       fit_coverage.txt the coverage test ("text fit coverage"); when it passes and says the count fell, the count is
                        lowered; when it fails, the drawn keys are recollected (layout-check --quick --collect-labels) and
                        the count recomputed, which may never rise above what the driver allowed (the two sides'
                        allowances together): else NEEDS A PERSON
       test-times.txt   nothing (a plan; the next full refresh rewrites it)
     and commits the result as its own commit on top of the merge
  6. checks: no conflict markers in the driver files; lua5.1 tests/run.lua "text fit" when a fit file was merged;
     lua5.1 tests/run.lua "suite-par" when the test times were; the scrub check with BOTH lists (scrub-patterns.public.txt
     and the private list named by WUBER_SCRUB_PRIVATE; without it nothing is pushed)
  7. git push origin HEAD:<head> (a fast-forward of the PR branch; never main, never force). The hosted checks then
     run on the new head as on any push.
Exit 0: pushed, or nothing to do. Exit 2: needs a person (or a check failed); the PR branch is untouched. Exit 1: usage
or setup error. The last line is PREMERGE OK ..., PREMERGE NEEDS A PERSON: ... or PREMERGE FAILED: ....
Lua: WUBER_LUA, LUA or lua5.1 on the PATH. Python 3.8+, git 2.38+, gh (unless --head/--base).
"""
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "merge-drivers"))
import merge_driver  # noqa: E402
import setup as driver_setup  # noqa: E402

TIMES = "tests/fixtures/test-times.txt"
KNOWN = "tests/locale/fit_known.lua"
COVERAGE = "tests/locale/fit_coverage.txt"
DRIVER_FILES = [TIMES, KNOWN, COVERAGE]


class Stop(Exception):
    def __init__(self, code, msg):
        Exception.__init__(self, msg)
        self.code = code


def say(msg):
    print("premerge: " + msg, flush=True)


def run(args, cwd, check=True, env=None, capture=True):
    r = subprocess.run(args, cwd=cwd, env=env, stdout=subprocess.PIPE if capture else None,
                       stderr=subprocess.STDOUT if capture else None)
    out = r.stdout.decode("utf-8", "replace") if capture and r.stdout is not None else ""
    if check and r.returncode != 0:
        raise Stop(1, "%s failed (exit %d): %s" % (" ".join(args[:3]), r.returncode, out.strip()[-600:]))
    return r.returncode, out


def git(cwd, *args, check=True):
    return run(["git"] + list(args), cwd, check=check)[1].strip()


def lua():
    return os.environ.get("WUBER_LUA") or os.environ.get("LUA") or "lua5.1"


def pr_info(repo, n):
    rc, out = run(["gh", "pr", "view", str(n), "--json",
                   "state,headRefName,baseRefName,isCrossRepository,labels,headRefOid"], repo, check=False)
    if rc != 0:
        raise Stop(1, "gh pr view %s failed: %s" % (n, out.strip()[-300:]))
    j = json.loads(out)
    if j.get("state") != "OPEN":
        raise Stop(2, "PR #%s is %s, not open" % (n, j.get("state")))
    if j.get("isCrossRepository"):
        raise Stop(2, "PR #%s comes from another repository: not pushed to from here" % n)
    if any((l.get("name") or "").lower() == "google" for l in j.get("labels") or []):
        raise Stop(2, "PR #%s has the google label: it is not ours to touch" % n)
    return j["headRefName"], j["baseRefName"], j.get("headRefOid")


def worktree_for(repo, tag, given):
    if given:
        return os.path.abspath(given)
    common = git(repo, "rev-parse", "--path-format=absolute", "--git-common-dir")
    top = os.path.dirname(common.rstrip("/\\"))
    return os.path.join(os.path.dirname(top), os.path.basename(top) + "-wt", "premerge-" + tag)


def prepare_worktree(repo, wt, head_ref):
    if os.path.isdir(wt):
        if git(wt, "status", "--porcelain"):
            raise Stop(1, "the worktree %s has changes: not reusing it" % wt)
        git(wt, "checkout", "--quiet", "--detach", head_ref)
    else:
        git(repo, "worktree", "add", "--detach", wt, head_ref)


def changed_both_sides(wt, mb, ours, theirs):
    both = []
    for f in DRIVER_FILES:
        a = run(["git", "diff", "--quiet", mb, ours, "--", f], wt, check=False)[0]
        b = run(["git", "diff", "--quiet", mb, theirs, "--", f], wt, check=False)[0]
        if a == 1 and b == 1:
            both.append(f)
    return both


def has_markers(path):
    with open(path, "rb") as fh:
        for line in fh:
            if line.startswith(b"<<<<<<< ") or line.startswith(b">>>>>>> ") or line.rstrip(b"\r\n") == b"=======":
                return True
    return False


def languages_pass(wt, jobs, outfile):
    env = dict(os.environ, WUBER_WOW_RUNNING=os.environ.get("WUBER_WOW_RUNNING", "0"))
    r = subprocess.run([lua(), "tools/layout-check.lua", "--languages-only", "--jobs", str(jobs)], cwd=wt, env=env,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    with open(outfile, "wb") as fh:
        fh.write(r.stdout)
    return r.returncode, r.stdout.decode("utf-8", "replace")


def regen_known(wt, jobs, tmp):
    say("fit_known.lua: languages pass on the merged tree (a few minutes)")
    rc, report = languages_pass(wt, jobs, os.path.join(tmp, "languages-1.txt"))
    if rc == 0:
        return False
    path = os.path.join(wt, KNOWN)
    text = merge_driver.read(path)
    new, off, rekeyed = merge_driver.apply_languages_report(text, report)
    if off == 0 and rekeyed == 0:
        raise Stop(2, "the languages pass fails on the merged tree and names no entry to take off or rekey: a real layout problem (%s)"
                   % os.path.join(tmp, "languages-1.txt"))
    merge_driver.write(path, new)
    say("fit_known.lua: %d entries taken off (now fit), %d rekeyed (line moved)" % (off, rekeyed))
    # the pass's only problems were the entries that now fit, all taken off: no second pass needed
    m_all = re.search(r"([0-9]+) problems,", report)
    m_fit = re.search(r"problems per kind: now-fits=([0-9]+)$", report, re.M)
    if m_all and m_fit and int(m_all.group(1)) == int(m_fit.group(1)) == off:
        return True
    say("fit_known.lua: other problems were reported too; checking again")
    rc, _ = languages_pass(wt, jobs, os.path.join(tmp, "languages-2.txt"))
    if rc != 0:
        raise Stop(2, "the languages pass still fails after the fit_known update (%s)" % os.path.join(tmp, "languages-2.txt"))
    return True


def read_count(path):
    m = re.search(r"^count\t([0-9]+)$", merge_driver.read(path), re.M)
    return int(m.group(1)) if m else None


def set_count(path, n):
    text = merge_driver.read(path)
    merge_driver.write(path, re.sub(r"^count\t[0-9]+$", "count\t%d" % n, text, count=1, flags=re.M))


def regen_coverage(wt, tmp):
    path = os.path.join(wt, COVERAGE)
    merged = read_count(path)
    rc, out = run([lua(), "tests/run.lua", "text fit coverage"], wt, check=False)
    if rc == 0:
        m = re.search(r"lower its count line to ([0-9]+)", out)
        if m and int(m.group(1)) < merged:
            set_count(path, int(m.group(1)))
            say("fit_coverage.txt: count lowered %d -> %s (the ratchet only falls)" % (merged, m.group(1)))
            return True
        return False
    say("fit_coverage.txt: the merged count fails the ratchet; recollecting the drawn keys (layout-check --quick --collect-labels)")
    labels = os.path.join(tmp, "fit-labels.lua")
    rc, out = run([lua(), "tools/layout-check.lua", "--quick", "--collect-labels", labels], wt, check=False)
    if not os.path.isfile(labels):
        raise Stop(2, "layout-check --collect-labels wrote no labels file (exit %d)" % rc)
    keep = merge_driver.read(path)
    env = dict(os.environ, WUBER_FIT_LABELS=labels)
    run([lua(), "tests/run.lua", "text fit coverage"], wt, check=False, env=env)
    now = read_count(path)
    if now is None or now > merged:
        merge_driver.write(path, keep)
        raise Stop(2, "the merged tree leaves %s keys uncovered, more than the %d the two sides allowed together: show the new keys on a shot or in a slot"
                   % (now, merged))
    say("fit_coverage.txt: recollected, count %d -> %d" % (merged, now))
    return True


def scrub(wt):
    private = os.environ.get("WUBER_SCRUB_PRIVATE")
    if not private or not os.path.isfile(private):
        raise Stop(2, "WUBER_SCRUB_PRIVATE does not name the private scrub list: nothing is pushed without both lists")
    py = sys.executable or "python"
    for pats in (os.path.join(wt, "scrub-patterns.public.txt"), private):
        rc, out = run([py, "scrub-check.py", ".", "--patterns", pats], wt, check=False)
        if rc != 0:
            raise Stop(2, "scrub check failed (%s list): %s" % ("public" if pats.endswith("public.txt") else "private",
                                                                 out.strip().splitlines()[-1] if out.strip() else rc))
    say("scrub: public 0, private 0")


def main(argv):
    import argparse
    ap = argparse.ArgumentParser(description="merge the base into a PR branch with the merge drivers on, regenerate, check, push")
    ap.add_argument("pr", nargs="?")
    ap.add_argument("--repo", default=".")
    ap.add_argument("--worktree")
    ap.add_argument("--head")
    ap.add_argument("--base")
    ap.add_argument("--no-push", action="store_true")
    ap.add_argument("--jobs", type=int, default=8)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--ours-rev", help="replay: merge into this commit instead of origin/<head> (implies --no-push)")
    ap.add_argument("--theirs-rev", help="replay: merge this commit instead of origin/<base>")
    a = ap.parse_args(argv[1:])
    if not a.pr and not (a.head and a.base):
        ap.error("give a PR number, or --head and --base")
    repo = os.path.abspath(a.repo)
    if a.head and a.base:
        head, base = a.head, a.base
    else:
        head, base, _ = pr_info(repo, a.pr)
    if not head.startswith("claude/"):
        raise Stop(2, "the head branch %s is not a claude/ branch: not pushed to from here" % head)
    if head in ("main", "master") or base == head:
        raise Stop(1, "bad branches: head %s, base %s" % (head, base))
    driver_setup.configure(repo)
    if a.ours_rev or a.theirs_rev:
        if not (a.ours_rev and a.theirs_rev):
            raise Stop(1, "--ours-rev and --theirs-rev go together")
        ours, theirs, a.no_push = a.ours_rev, a.theirs_rev, True
    else:
        git(repo, "fetch", "--quiet", "origin", "+refs/heads/%s:refs/remotes/origin/%s" % (head, head),
            "+refs/heads/%s:refs/remotes/origin/%s" % (base, base))
        ours, theirs = "origin/" + head, "origin/" + base
    if a.check:
        rc, out = run(["git", "merge-tree", "--write-tree", "--name-only", "--no-messages", ours, theirs], repo, check=False)
        if rc == 0:
            print("PREMERGE OK no clash left with the drivers on: %s merges cleanly into %s here" % (base, head))
            return 0
        if rc != 1:
            raise Stop(1, "git merge-tree failed: %s" % out.strip()[-300:])
        files = out.strip().splitlines()[1:]
        print("PREMERGE NEEDS A PERSON: clashes the drivers do not settle: %s" % ", ".join(files))
        return 2
    wt = worktree_for(repo, a.pr or re.sub(r"[^\w.-]", "-", head), a.worktree)
    prepare_worktree(repo, wt, ours)
    ours_sha, theirs_sha = git(wt, "rev-parse", "HEAD"), git(wt, "rev-parse", theirs)
    mb = git(wt, "merge-base", ours_sha, theirs_sha)
    if mb == theirs_sha:
        say("%s already contains %s: nothing to merge" % (head, base))
        print("PREMERGE OK nothing to do")
        return 0
    both = changed_both_sides(wt, mb, ours_sha, theirs_sha)
    say("merging %s (%s) into %s (%s) in %s" % (theirs, theirs_sha[:8], head, ours_sha[:8], wt))
    rc, out = run(["git", "merge", "--no-ff", "--no-edit", "-m", "Merge %s into %s" % (base, head), theirs_sha], wt, check=False)
    if rc != 0:
        conflicted = git(wt, "diff", "--name-only", "--diff-filter=U", check=False).split()
        run(["git", "merge", "--abort"], wt, check=False)
        if conflicted:
            raise Stop(2, "conflicts the drivers do not settle: %s" % ", ".join(conflicted))
        raise Stop(1, "git merge failed: %s" % out.strip()[-400:])
    for f in both:
        if has_markers(os.path.join(wt, f)):
            raise Stop(2, "conflict markers left in %s" % f)
    say("merged; driver files both sides changed: %s" % (", ".join(both) or "none"))
    regenerated = []
    with tempfile.TemporaryDirectory(prefix="premerge-") as tmp:
        if KNOWN in both and regen_known(wt, a.jobs, tmp):
            regenerated.append(KNOWN)
        if COVERAGE in both and regen_coverage(wt, tmp):
            regenerated.append(COVERAGE)
        if regenerated:
            git(wt, "add", "--", *regenerated)
            git(wt, "commit", "--quiet", "-m", "Regenerate %s on the merged tree" % ", ".join(os.path.basename(f) for f in regenerated))
        if KNOWN in both or COVERAGE in both:
            rc, out = run([lua(), "tests/run.lua", "text fit"], wt, check=False)
            if rc != 0:
                raise Stop(2, "tests \"text fit\" fail on the merged tree:\n" + out.strip()[-1500:])
            say("tests \"text fit\": pass")
        if TIMES in both:
            rc, out = run([lua(), "tests/run.lua", "suite-par"], wt, check=False)
            if rc != 0:
                raise Stop(2, "tests \"suite-par\" fail on the merged tree:\n" + out.strip()[-1500:])
            say("tests \"suite-par\": pass")
    new_head = git(wt, "rev-parse", "HEAD")
    if a.no_push:
        print("PREMERGE OK %s (not pushed: --no-push; worktree %s)" % (new_head[:8], wt))
        return 0
    scrub(wt)
    git(wt, "push", "origin", "HEAD:refs/heads/%s" % head)
    print("PREMERGE OK %s pushed to %s (merged %s %s; regenerated: %s)" % (new_head[:8], head, base, theirs_sha[:8],
                                                                         ", ".join(regenerated) or "nothing"))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except Stop as e:
        print(("PREMERGE NEEDS A PERSON: " if e.code == 2 else "PREMERGE FAILED: ") + str(e))
        sys.exit(e.code)
