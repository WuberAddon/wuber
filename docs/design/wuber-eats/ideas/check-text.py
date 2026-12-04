#!/usr/bin/env python3
"""Check 04-voice-and-redteam.md for voice-line length (>120 chars) and personal data/names."""

from __future__ import annotations

import re
import sys
from pathlib import Path

MAX_LEN = 120
TARGET = Path(__file__).resolve().parent / "04-voice-and-redteam.md"

# Patterns that must never appear anywhere in the document (privacy/scrub safety).
FORBIDDEN_PATTERNS = [
    (re.compile(r"[A-Za-z]:\\"), "Windows drive path"),
    (re.compile(r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b"), "email address"),
    (re.compile(r"\b(john|jane|bob|alice|dave|steve|sarah|mike|chris|alex|tom|sam|ben|dan|nick|matt|mark|paul|luke|adam|james|david|michael|robert|william|richard|joseph|thomas|charles|daniel|matthew|anthony|donald|steven|andrew|joshua|kenneth|kevin|brian|george|edward|ronald|timothy|jason|jeffrey|ryan|jacob|gary|nicholas|eric|jonathan|stephen|larry|justin|scott|brandon|benjamin|samuel|frank|gregory|raymond|patrick|jack|dennis|jerry|tyler|aaron|henry|douglas|peter|nathan|zachary|kyle|walter|harold|jeremy|ethan|carl|keith|roger|gerald|christian|terry|sean|austin|arthur|lawrence|jesse|dylan|bryan|joe|jordan|billy|bruce|albert|willie|gabriel|logan|alan|juan|wayne|roy|ralph|randy|eugene|vincent|russell|elijah|louis|bobby|philip|johnny)\b", re.IGNORECASE), "real-looking personal name"),
]

VOICE_RE = re.compile(r'`VOICE:`\s*"([^"]*)"')


def main() -> int:
    if not TARGET.exists():
        print(f"ERROR: {TARGET.name} not found", file=sys.stderr)
        return 1

    text = TARGET.read_text(encoding="utf-8")
    lines = text.splitlines()

    voice_count = 0
    errors: list[str] = []

    for lineno, line in enumerate(lines, start=1):
        # Check forbidden patterns across the entire file
        for pat, label in FORBIDDEN_PATTERNS:
            m = pat.search(line)
            if m:
                errors.append(f"Line {lineno}: forbidden {label} ({m.group(0)!r})")

        # Check every VOICE line for > 120 characters
        for m in VOICE_RE.finditer(line):
            voice_count += 1
            voice_text = m.group(1)
            if len(voice_text) > MAX_LEN:
                errors.append(
                    f"Line {lineno}: voice line too long ({len(voice_text)} > {MAX_LEN} chars): {voice_text!r}"
                )

    if voice_count == 0:
        errors.append("No VOICE lines found to check.")

    if errors:
        print(f"FAIL: {len(errors)} issue(s) found across {voice_count} voice lines:")
        for err in errors:
            print(f"  - {err}")
        return 1

    print(f"PASS: checked {voice_count} voice lines (all <= {MAX_LEN} chars, 0 personal names/paths).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
