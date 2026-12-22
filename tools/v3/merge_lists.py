#!/usr/bin/env python3
"""tools/v3/merge_lists.py: git merge drivers for the lists every version 3 part writes in (the "merged" paths of owners.txt).

  python merge_lists.py <way> <base> <ours> <theirs> <path>      git calls it (%O %A %B %P); the result goes into <ours>
      language     Wuber/Locales/*.lua: by key (the English text). Two branches that add words at the same spot do not clash.
      column-N     a list with tab-separated columns: column N is the key (tests/click-ratchet.txt)
      lua-row      a Lua table with one row a line, "{ kind = ..., reason = ... }": all before the reason is the key (tests/layout/allow.lua)
      whole-line   a list where the line itself is the key (tools/globals-baseline.txt)

An entry one side added, changed or took out is added, changed or taken out. The same entry changed in two different ways is a
clash: exit 1, and git gets an ordinary conflict with markers. So is anything the driver can not account for: after the merge it
reads the result again and compares it with the entries it must hold. tools/v3/join.py passes the drivers on the command line of
its own merges, so no other merge in the clone uses them. Python 3.8+, standard library only.
"""
import re
import subprocess
import sys

ENTRY = re.compile(r'(-- )?L\["((?:[^"\\]|\\.)*)"\] = "(?:[^"\\]|\\.)*"')


class Clash(Exception):
    pass


def key_language(line):
    m = ENTRY.match(line)
    if not m:
        return None
    # a line that is switched off ("-- L[") is no word on screen: the whole line is its key, there may be two of one text
    return ("off", line) if m.group(1) else ("on", m.group(2))


def key_column(n):
    def key(line):
        w = line.split("\t")
        return None if line.startswith("#") or len(w) < n else w[n - 1]
    return key


def key_line(line):
    return None if line.startswith("#") or not line.strip() else line


def key_lua_row(line):
    m = re.match(r"\s+(\{ .*?)(?:, )?(?:reason|known) = .*\},?(?:\s*--.*)?\Z", line)
    return m.group(1) if m else None


def way(name):
    if name == "language":
        return key_language
    if name == "lua-row":
        return key_lua_row
    if name == "whole-line":
        return key_line
    m = re.match(r"column-(\d)\Z", name)
    if m:
        return key_column(int(m.group(1)))
    raise Clash("no such way to merge: " + name)


class File:
    """the lines of one side, cut into entries (with the comment lines right above them) and the lines between"""

    def __init__(self, text, key):
        self.lines = text.split("\n")
        self.entries, self.order = {}, []  # key -> (the entry's line, the comment lines above it)
        above = []
        for line in self.lines:
            k = key(line)
            if k is None:
                above = above + [line] if line.lstrip().startswith("--") else []
                continue
            if k in self.entries:
                raise Clash("the same entry twice on one side: %s" % (k,))
            self.entries[k] = (line, above)
            self.order.append(k)
            above = []
        self.rest = [l for l in self.lines if key(l) is None]


def merge(base, ours, theirs, key):
    b, o, t = File(base, key), File(ours, key), File(theirs, key)
    want, clash = {}, []
    for k in dict.fromkeys(o.order + t.order + b.order):
        vb, vo, vt = (f.entries.get(k, (None,))[0] for f in (b, o, t))
        if vo == vt or vt == vb:
            v = vo
        elif vo == vb:
            v = vt
        else:
            clash.append(k)
            continue
        if v is not None:
            want[k] = v
    if clash:
        raise Clash("the same entry was changed in two ways: " + "; ".join(str(k[1] if isinstance(k, tuple) else k)[:80] for k in clash[:5]))
    # the lines between: only one side may have changed them, apart from comments that came with a new entry
    came = {l for k in t.order if k not in b.entries for l in t.entries[k][1]}
    here = {l for k in o.order if k not in b.entries for l in o.entries[k][1]}

    def plain(f, new):
        return [l for l in f.rest if l.strip() and l not in new]
    if plain(b, set()) != plain(t, came - set(b.rest)):
        if plain(b, set()) != plain(o, here - set(b.rest)):
            raise Clash("both sides changed the lines between the entries")
        o, t, came = t, o, here  # theirs is the frame then, and ours brings the entries
    # the frame's lines, without what went, with what changed; then every new entry behind the one it follows on its own side
    out, at = [], {}
    for line in o.lines:
        k = key(line)
        if k is not None and k not in want:
            continue
        out.append(want[k] if k is not None else line)
    have = set(o.entries)

    def places():
        return {key(l): i for i, l in enumerate(out) if key(l) is not None}
    at = places()
    for i, k in enumerate(t.order):
        if k in have or k not in want:
            continue
        spot = next((at[p] for p in reversed(t.order[:i]) if p in at), None)
        if spot is None:  # nothing before it: in front of the first entry
            spot = min(at.values()) - 1 if at else len(out) - 2
        block = [l for l in t.entries[k][1] if l not in b.rest and l not in out] + [want[k]]
        out[spot + 1:spot + 1] = block
        at = {p: (n + len(block) if n > spot else n) for p, n in at.items()}
        at[k] = spot + len(block)
    result = "\n".join(out)
    got = {k: v[0] for k, v in File(result, key).entries.items()}
    if got != want:
        raise Clash("the merged file does not hold the entries it must (a fault in merge_lists.py)")
    return result


def main(argv):
    if len(argv) != 6:
        print(__doc__)
        return 2
    _, name, base, ours, theirs, path = argv
    try:
        texts = []
        for f in (base, ours, theirs):
            with open(f, encoding="utf-8", newline="") as fh:
                texts.append(fh.read())
        result = merge(*texts, way(name))
    except (Clash, OSError, UnicodeError) as e:
        print("merge_lists: %s: %s" % (path, e), file=sys.stderr)
        subprocess.run(["git", "merge-file", "-L", path + " (ours)", "-L", path + " (base)", "-L", path + " (theirs)", ours, base, theirs])
        return 1
    with open(ours, "w", encoding="utf-8", newline="") as fh:
        fh.write(result)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
