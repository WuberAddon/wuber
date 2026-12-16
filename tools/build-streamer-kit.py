#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Builds the Wuber Streamer Kit zip from streamer-kit/, adding the Wuber logo from brand/ and the licence text.

    python tools/build-streamer-kit.py <version> [--out FOLDER]     writes Wuber-Streamer-Kit-<version>.zip (default: tests/out)

Only files git knows about (or would add) go in. It publishes nothing.
"""
import os
import re
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOP = "Wuber-Streamer-Kit/"
EXTRA = {"overlay/wuber-logo.png": "brand/Wuberlogo-square-512.png", "LICENSE": "LICENSE"}   # one copy each in the repository


def build(version, out):
    if not re.match(r"^\d+\.\d+\.\d+$", version):
        raise SystemExit("build-streamer-kit: the version must look like 1.0.0")
    listed = subprocess.run(["git", "-C", ROOT, "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "streamer-kit"],
                            capture_output=True, check=True).stdout.decode("utf-8").split("\0")
    files = {p[len("streamer-kit/"):]: p for p in listed if p}
    files.update(EXTRA)
    os.makedirs(out, exist_ok=True)
    path = os.path.join(out, "Wuber-Streamer-Kit-%s.zip" % version)
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for name in sorted(files):
            z.write(os.path.join(ROOT, files[name]), TOP + name)
    print("build-streamer-kit: %d files -> %s" % (len(files), path))
    return path


if __name__ == "__main__":
    args = sys.argv[1:]
    out = os.path.join(ROOT, "tests", "out")
    if "--out" in args:
        i = args.index("--out")
        out = args[i + 1]
        del args[i:i + 2]
    if len(args) != 1:
        raise SystemExit(__doc__)
    build(args[0], out)
