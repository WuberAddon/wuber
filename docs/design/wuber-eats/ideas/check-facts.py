#!/usr/bin/env python3
"""Verify that every table row in 01-mage-facts.md has a source or UNVERIFIED,
and that no Windows drive paths appear in the file."""

import os
import re
import sys

VALID_SOURCE_PREFIXES = (
    "blizzard ui source:",
    "repo doc:",
    "web:",
    "http://",
    "https://",
    "client api doc",
    "addonlearn/src/",
)

DRIVE_PATH_RE = re.compile(r"(?<![A-Za-z0-9])[A-Za-z]:[/\\]")


def check_file(path):
    with open(path, "r", encoding="utf-8") as fh:
        lines = fh.readlines()

    errors = []
    total_rows = 0
    verified_rows = 0
    unverified_rows = []

    in_table = False
    source_col = None

    for lineno, raw in enumerate(lines, 1):
        line = raw.strip()

        # Privacy / scrub check: no Windows drive paths
        if DRIVE_PATH_RE.search(line):
            errors.append(f"Line {lineno}: Windows drive path detected: {line}")

        if not line.startswith("|"):
            in_table = False
            source_col = None
            continue

        cells = [c.strip() for c in line.strip("|").split("|")]

        # Header row
        if not in_table:
            in_table = True
            source_col = None
            for idx, name in enumerate(cells):
                if name.lower() == "source":
                    source_col = idx
                    break
            if source_col is None:
                errors.append(f"Line {lineno}: table missing a 'Source' column")
            continue

        # Separator row (| :--- | ...)
        if all(re.fullmatch(r":?-{3,}:?", c) for c in cells if c):
            continue

        total_rows += 1
        if source_col is None or source_col >= len(cells):
            errors.append(f"Line {lineno}: row missing Source cell")
            continue

        src = cells[source_col]
        if not src:
            errors.append(f"Line {lineno}: empty Source cell")
            continue

        if "UNVERIFIED" in src:
            unverified_rows.append((lineno, cells[0]))
        elif any(src.lower().startswith(p) for p in VALID_SOURCE_PREFIXES):
            verified_rows += 1
        else:
            errors.append(
                f"Line {lineno}: unrecognized Source value '{src}' (expected a source citation or UNVERIFIED)"
            )

    print(f"File: {os.path.basename(path)}")
    print(f"Total table rows: {total_rows}")
    print(f"Verified rows: {verified_rows}")
    print(f"UNVERIFIED rows: {len(unverified_rows)}")
    for lineno, label in unverified_rows:
        print(f"  - line {lineno}: {label}")

    if errors:
        print(f"ERRORS ({len(errors)}):", file=sys.stderr)
        for err in errors:
            print(f"  ! {err}", file=sys.stderr)
        return 1

    print("check-facts: PASS")
    return 0


def main():
    default_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "01-mage-facts.md")
    target = sys.argv[1] if len(sys.argv) > 1 else default_path
    sys.exit(check_file(target))


if __name__ == "__main__":
    main()
