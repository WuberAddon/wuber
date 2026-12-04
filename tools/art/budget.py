#!/usr/bin/env python3
"""Wuber: how big the addon zip is. Fails when it is over the budget (default 16 MB).

    python tools/art/budget.py [--repo .] [--ref HEAD] [--limit-mb 16]

Makes the zip with git archive of Wuber/ at --ref (default HEAD: commit the art first), counts its bytes as
git writes them (no file is written) and prints the size. 1 MB here is 1,048,576 bytes.
Exit 0 within the budget, 1 over it, 2 when git fails. Tool only: it writes nothing into Wuber/.
"""
import argparse
import subprocess
import sys

MB = 1048576


def zip_size(repo, ref="HEAD", folder="Wuber/"):
    res = subprocess.run(["git", "-C", repo, "archive", "--format=zip", ref, folder], capture_output=True)
    if res.returncode != 0:
        raise RuntimeError("git archive failed: " + res.stderr.decode("utf-8", "replace").strip())
    return len(res.stdout)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Zip size of Wuber/ (git archive) against the budget.")
    ap.add_argument("--repo", default=".", help="the repository or worktree (default here)")
    ap.add_argument("--ref", default="HEAD", help="the commit to measure (default HEAD)")
    ap.add_argument("--limit-mb", type=float, default=16.0, help="the budget in MB of 1,048,576 bytes (default 16)")
    a = ap.parse_args(argv)
    try:
        size = zip_size(a.repo, a.ref)
    except RuntimeError as e:
        print("budget: " + str(e), file=sys.stderr)
        return 2
    limit = int(a.limit_mb * MB)
    ok = size <= limit
    print("budget: Wuber/ zip at %s is %d bytes (%.2f MB), budget %.2f MB: %s"
          % (a.ref, size, size / float(MB), a.limit_mb, "PASS" if ok else "FAIL, over by %d bytes" % (size - limit)))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
