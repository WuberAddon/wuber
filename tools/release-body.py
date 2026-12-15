#!/usr/bin/env python3
"""tools/release-body.py: the player part of docs/release-notes-<x.y.z>.md, for the GitHub release body.

    python tools/release-body.py <x.y.z>                 prints the player part of docs/release-notes-<x.y.z>.md
    python tools/release-body.py --file <notes.md>       the same for any notes file
    python tools/release-body.py <x.y.z> --out <file>    writes it to a file instead (UTF-8)

The notes file starts with instructions for the CurseForge changelog box ("Paste everything below the line ..."), then a line "---",
then the text players read. Only the part after the first "---" line goes on the GitHub release (and so to the Discord post); a file
with no such line is printed whole. The output always ends with the link to Wuber's CurseForge page. Exit 0: printed; exit 1: the file is missing or the player part is empty; exit 2: bad usage.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RULE = re.compile(r"^\s{0,3}---+\s*$")
DOWNLOAD_URL = "https://www.curseforge.com/wow/addons/wuber"
DOWNLOAD_LINE = "[Get Wuber on CurseForge](%s)" % DOWNLOAD_URL


def player_part(text):
    """The text after the first "---" line, trimmed; the whole text when there is no such line."""
    lines = text.replace("\r\n", "\n").split("\n")
    for i, line in enumerate(lines):
        if RULE.match(line):
            return "\n".join(lines[i + 1:]).strip() + "\n"
    return text.replace("\r\n", "\n").strip() + "\n"


def with_download_link(body):
    """The body with the CurseForge link as its last line (not added twice when the last line already has it)."""
    body = body.replace("\r\n", "\n").rstrip("\n") + "\n"
    if DOWNLOAD_URL in body.rstrip("\n").split("\n")[-1]:
        return body
    return body + "\n" + DOWNLOAD_LINE + "\n"


def main(argv):
    ver = path = out = None
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("-h", "--help"):
            print(__doc__.strip())
            return 0
        if a in ("--file", "--out"):
            if i + 1 >= len(argv):
                print("release-body: %s needs a value" % a, file=sys.stderr)
                return 2
            if a == "--file":
                path = argv[i + 1]
            else:
                out = argv[i + 1]
            i += 2
            continue
        if a.startswith("-") or ver:
            print("release-body: unexpected argument %s (--help)" % a, file=sys.stderr)
            return 2
        ver = a
        i += 1
    if not path:
        if not ver or not re.match(r"^\d+\.\d+\.\d+$", ver):
            print("release-body: give a version x.y.z or --file <notes.md> (--help)", file=sys.stderr)
            return 2
        path = os.path.join(ROOT, "docs", "release-notes-%s.md" % ver)
    if not os.path.isfile(path):
        print("release-body: no file %s" % path, file=sys.stderr)
        return 1
    with open(path, encoding="utf-8") as f:
        body = player_part(f.read())
    if not body.strip():
        print("release-body: %s has nothing after its first --- line" % path, file=sys.stderr)
        return 1
    body = with_download_link(body)
    if out:
        with open(out, "w", encoding="utf-8", newline="\n") as f:
            f.write(body)
    else:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stdout.write(body)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
