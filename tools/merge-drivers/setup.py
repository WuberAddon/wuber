#!/usr/bin/env python3
"""tools/merge-drivers/setup.py: turn on the repository's merge drivers in this clone (one time; idempotent).

    python tools/merge-drivers/setup.py [<repo>]          (default: the current folder)
    python tools/merge-drivers/setup.py --check [<repo>]  exit 0 when everything below is in place, else 1

git reads a merge driver's COMMAND only from git config, never from the repository, and reads attributes from the
branch being merged, which for a branch made before the drivers existed has no merge= lines and no driver scripts.
So this puts all three into the clone's own git folder, which every worktree of the clone shares:
  - a copy of run.sh and merge_driver.py in <git common dir>/wuber-merge-drivers/ (refreshed on every run)
  - git config --local merge.<driver>.name/.driver, pointing at that copy
  - the merge= lines in <git common dir>/info/attributes (the same lines as .gitattributes)
Running it once in the main checkout covers all worktrees and every branch, old or new. Without it git merges these
files as plain text (the old conflicts, nothing worse). tools/premerge.py runs it itself.
"""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

DRIVERS = [
    ("wuber-test-times", "test-times", "tests/fixtures/test-times.txt",
     "test plan times: three-way by test name, the fresher refresh's times"),
    ("wuber-fit-known", "fit-known", "tests/locale/fit_known.lua",
     "text fit known list: three-way by entry, the list only shrinks"),
    ("wuber-fit-coverage", "fit-coverage", "tests/locale/fit_coverage.txt",
     "text fit coverage ratchet: drawn keys three-way, the count never raised"),
]
FILES = ["run.sh", "merge_driver.py"]
MARK = "# merge drivers (tools/merge-drivers/setup.py)"


def common_dir(repo):
    r = subprocess.run(["git", "-C", repo, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                       stdout=subprocess.PIPE, check=True)
    return r.stdout.decode("utf-8").strip()


def install_dir(repo):
    return os.path.join(common_dir(repo), "wuber-merge-drivers").replace("\\", "/")


def wanted(repo):
    d = install_dir(repo)
    out = []
    for name, kind, _, about in DRIVERS:
        out.append(("merge.%s.name" % name, about))
        out.append(("merge.%s.driver" % name, "sh '%s/run.sh' %s %%O %%A %%B %%L %%P" % (d, kind)))
    return out


def attr_lines():
    return [MARK] + ["%s merge=%s" % (path, name) for name, _, path, _ in DRIVERS]


def get(repo, key):
    r = subprocess.run(["git", "-C", repo, "config", "--local", "--get", key], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    return r.stdout.decode("utf-8").strip() if r.returncode == 0 else None


def read(path):
    try:
        with open(path, "rb") as f:
            return f.read()
    except OSError:
        return None


def attributes_path(repo):
    return os.path.join(common_dir(repo), "info", "attributes")


def check(repo="."):
    if not all(get(repo, k) == v for k, v in wanted(repo)):
        return False
    d = install_dir(repo)
    if any(read(os.path.join(HERE, f)) != read(os.path.join(d, f)) for f in FILES):
        return False
    have = (read(attributes_path(repo)) or b"").decode("utf-8", "replace").splitlines()
    return all(l in have for l in attr_lines())


def configure(repo="."):
    d = install_dir(repo)
    os.makedirs(d, exist_ok=True)
    for f in FILES:
        if read(os.path.join(HERE, f)) != read(os.path.join(d, f)):
            shutil.copyfile(os.path.join(HERE, f), os.path.join(d, f))
    for k, v in wanted(repo):
        if get(repo, k) != v:
            subprocess.run(["git", "-C", repo, "config", "--local", k, v], check=True)
    ap = attributes_path(repo)
    text = (read(ap) or b"").decode("utf-8", "replace")
    have = text.splitlines()
    missing = [l for l in attr_lines() if l not in have]
    if missing:
        os.makedirs(os.path.dirname(ap), exist_ok=True)
        with open(ap, "ab") as f:
            if text and not text.endswith("\n"):
                f.write(b"\n")
            f.write(("\n".join(missing) + "\n").encode("utf-8"))
    return True


def main(argv):
    args = [a for a in argv[1:] if a != "--check"]
    repo = args[0] if args else "."
    if "--check" in argv:
        ok = check(repo)
        print("merge drivers: %s" % ("set up" if ok else "NOT set up (python tools/merge-drivers/setup.py)"))
        return 0 if ok else 1
    configure(repo)
    print("merge drivers: set up in %s (%s)" % (install_dir(repo), ", ".join(n for n, _, _, _ in DRIVERS)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
