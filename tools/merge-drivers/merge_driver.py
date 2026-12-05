#!/usr/bin/env python3
"""Merge drivers for generated files and sorted lists (git merge drivers; see tools/merge-drivers/README.md).

    python tools/merge-drivers/merge_driver.py <kind> <base> <ours> <theirs> [<path>]

git calls it as  driver %O %A %B %P  through tools/merge-drivers/run.sh. The merged text is written over <ours>.
Exit 0: merged cleanly. Exit 1: not sure; run.sh then leaves an ordinary conflict (git merge-file markers).
Kinds:
  test-times    tests/fixtures/test-times.txt: one "seconds TAB name" per test, a plan, not a contract. Three-way by
                test name: a test either side added stays, a test either side removed (renamed, split) goes. The fresher
                side (the one that changed more tests' times against the base: a full refresh) gives the order and its
                times; a test only the other side has keeps that side's time, after its neighbour. A stale name costs
                nothing (the shard plan skips it; the next full refresh drops it).
  fit-known     tests/locale/fit_known.lua: per section (sweep, slots) and language, three-way by entry key: an entry
                either side added stays, an entry either side took off goes (the list only shrinks: taking an entry off
                means it was fixed). The comment header merges like text; a header conflict is not resolved.
  fit-coverage  tests/locale/fit_coverage.txt: "drawn" lines three-way (sorted, byte order, as the test writes them);
                the "count" ratchet: the base plus each side's own rise, the larger fall once (both lowered: the
                lower); never above what the two sides allowed together.
                tools/premerge.py then recomputes the file with its own tool when it can.
  fit-known-fixup <fit_known.lua> <report>   (not a git driver; tools/premerge.py) apply a languages pass's report on
                the merged tree: entries that now fit are taken off, entries whose source line moved are rekeyed.
Deterministic, standard library only, Python 3.8+. Any input it cannot read makes it exit 1 (a normal conflict).
"""
import re
import subprocess
import sys
import tempfile
import os


class Unsure(Exception):
    pass


def read(path):
    with open(path, "rb") as f:
        data = f.read()
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError:
        raise Unsure("not UTF-8: " + path)
    if "\r\n" in text:
        raise Unsure("CRLF line endings: " + path)
    return text


def write(path, text):
    with open(path, "wb") as f:
        f.write(text.encode("utf-8"))


def ordered_union(primary, secondary, keep):
    """Keys of primary in its order, then each key only in secondary placed after its nearest earlier neighbour
    from secondary that is already placed (or at the start). Only keys for which keep(k) is true."""
    out = [k for k in primary if keep(k)]
    placed = set(out)
    pos = {k: i for i, k in enumerate(out)}
    inserts = {}  # anchor (or None) -> list of keys, in secondary's order
    anchor = None
    for k in secondary:
        if k in placed:
            anchor = k
            continue
        if keep(k) and k not in inserts.get(anchor, []):
            inserts.setdefault(anchor, []).append(k)
    result = list(inserts.get(None, []))
    for k in out:
        result.append(k)
        result.extend(inserts.get(k, []))
    seen, final = set(), []
    for k in result:
        if k not in seen:
            seen.add(k)
            final.append(k)
    return final


def three_way_keys(b, o, t):
    """Which keys stay: in both sides, or added by one side (absent from base). A key one side removed goes."""
    def keep(k):
        if k == END:
            return k in o or k in t
        ino, int_, inb = k in o, k in t, k in b
        if ino and int_:
            return True
        if inb:
            return False  # removed by one side
        return ino or int_
    return keep


def pick(k, b, o, t, prefer):
    """The value of k: the side that changed it; both changed (or added on both): prefer ('o' or 't')."""
    if k not in o:
        return t[k]
    if k not in t:
        return o[k]
    if k in b:
        if o[k] == b[k]:
            return t[k]
        if t[k] == b[k]:
            return o[k]
    return o[k] if prefer == "o" else t[k]


# ---------------------------------------------------------------- test-times

TT = re.compile(r"^([0-9]+(?:\.[0-9]+)?)\t(.+)$")


def parse_times(text):
    order, secs = [], {}
    for line in text.split("\n"):
        if line == "":
            continue
        m = TT.match(line)
        if not m:
            raise Unsure("not 'seconds TAB name': " + line[:80])
        name = m.group(2)
        if name not in secs:
            order.append(name)
        secs[name] = m.group(1)  # as written: the merge never rewrites a time
    return order, secs


def merge_test_times(base, ours, theirs):
    bo, b = parse_times(base)
    oo, o = parse_times(ours)
    to, t = parse_times(theirs)
    fresh_o = sum(1 for k in o if k in b and o[k] != b[k])
    fresh_t = sum(1 for k in t if k in b and t[k] != b[k])
    prefer = "o" if fresh_o > fresh_t else "t"  # a tie goes to theirs (the base being merged in)
    first, second = (o, t) if prefer == "o" else (t, o)
    keep = three_way_keys(b, o, t)
    names = ordered_union(oo, to, keep) if prefer == "o" else ordered_union(to, oo, keep)
    return "".join("%s\t%s\n" % (first[k] if k in first else second[k], k) for k in names)


# ---------------------------------------------------------------- fit-known

END = "\0end"  # the comment lines just before a language's closing brace
FK_SECTION = re.compile(r"^\t(\w+) = \{$")
FK_LOCALE = re.compile(r"^\t\t(\w+) = \{$")
FK_ENTRY = re.compile(r'^\t\t\t\["((?:[^"\\]|\\.)*)"\] = ("(?:[^"\\]|\\.)*"),$')


def parse_known(text):
    """-> (header text up to and including 'return {', {section: {locale: {key: value}}}, orders)"""
    lines = text.split("\n")
    try:
        start = lines.index("return {")
    except ValueError:
        raise Unsure("no 'return {' line")
    header = "\n".join(lines[: start + 1]) + "\n"
    data, sorder, lorder, korder = {}, [], {}, {}
    sec = loc = None
    end = None
    pending = []
    for i in range(start + 1, len(lines)):
        line = lines[i]
        if line == "}":
            end = i
            break
        if sec is None:
            m = FK_SECTION.match(line)
            if not m or m.group(1) in data:
                raise Unsure("unexpected line in fit_known: " + line[:80])
            sec = m.group(1)
            data[sec], lorder[sec] = {}, []
            sorder.append(sec)
            continue
        if loc is None:
            if line == "\t},":
                sec = None
                continue
            m = FK_LOCALE.match(line)
            if not m or m.group(1) in data[sec]:
                raise Unsure("unexpected line in fit_known: " + line[:80])
            loc = m.group(1)
            data[sec][loc] = {}
            lorder[sec].append(loc)
            korder[(sec, loc)] = []
            continue
        if line.startswith("\t\t\t--"):
            pending.append(line)  # a comment belongs to the entry after it
            continue
        if line == "\t\t},":
            if pending:
                data[sec][loc][END] = "\n".join(pending)
                korder[(sec, loc)].append(END)
                pending = []
            loc = None
            continue
        m = FK_ENTRY.match(line)
        if not m:
            raise Unsure("unexpected line in fit_known: " + line[:80])
        k, v = m.group(1), "\n".join(pending + ['\t\t\t["%s"] = %s,' % (m.group(1), m.group(2))])
        pending = []
        if k in data[sec][loc]:
            raise Unsure("a key twice in one language: " + k[:80])
        korder[(sec, loc)].append(k)
        data[sec][loc][k] = v
    if end is None or sec is not None or any(l.strip() for l in lines[end + 1:]):
        raise Unsure("fit_known does not end with its closing brace")
    return header, data, sorder, lorder, korder


def merge_text3(base, ours, theirs):
    """git merge-file on three texts; None when it conflicts."""
    if ours == theirs:
        return ours
    if ours == base:
        return theirs
    if theirs == base:
        return ours
    with tempfile.TemporaryDirectory() as d:
        paths = []
        for n, s in (("o", ours), ("b", base), ("t", theirs)):
            p = os.path.join(d, n)
            write(p, s)
            paths.append(p)
        r = subprocess.run(["git", "merge-file", "-p"] + paths, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        if r.returncode != 0:
            return None
        return r.stdout.decode("utf-8")


def merge_fit_known(base, ours, theirs):
    hb, b, sb, lb, kb = parse_known(base)
    ho, o, so, lo, ko = parse_known(ours)
    ht, t, st, lt, kt = parse_known(theirs)
    header = merge_text3(hb, ho, ht)
    if header is None:
        raise Unsure("the fit_known header conflicts")
    out = [header]
    for sec in ordered_union(so, st, lambda s: True):
        out.append("\t%s = {\n" % sec)
        bs, os_, ts = b.get(sec, {}), o.get(sec, {}), t.get(sec, {})
        for loc in ordered_union(lo.get(sec, []), lt.get(sec, []), lambda s: True):
            bl, ol, tl = bs.get(loc, {}), os_.get(loc, {}), ts.get(loc, {})
            keep = three_way_keys(bl, ol, tl)
            keys = ordered_union(ko.get((sec, loc), []), kt.get((sec, loc), []), keep)
            if END in keys:
                keys = [k for k in keys if k != END] + [END]
            # a language whose every entry went stays as an empty table (as written by hand)
            out.append("\t\t%s = {\n" % loc)
            for k in keys:
                out.append(pick(k, bl, ol, tl, "t") + "\n")
            out.append("\t\t},\n")
        out.append("\t},\n")
    out.append("}\n")
    return "".join(out)


# ---------------------------------------------------------------- fit-coverage

def parse_coverage(text):
    header, count, drawn = [], None, []
    for line in text.split("\n"):
        if line == "":
            continue
        if line.startswith("#"):
            if count is not None or drawn:
                raise Unsure("a comment after the data in fit_coverage")
            header.append(line)
            continue
        k, sep, v = line.partition("\t")
        if not sep:
            raise Unsure("not 'word TAB value': " + line[:80])
        if k == "count":
            if count is not None or not re.match(r"^[0-9]+$", v):
                raise Unsure("bad count line: " + line[:80])
            count = int(v)
        elif k == "drawn":
            drawn.append(v)
        else:
            raise Unsure("unknown line in fit_coverage: " + line[:80])
    if count is None:
        raise Unsure("no count line")
    return header, count, drawn


def merged_count(cb, co, ct):
    """The ratchet after a merge: the base plus each side's own rise (each was allowed in its own pull request, for
    keys it added); a fall counts once, the larger one. Never above what the two sides allowed together, so a merge
    adds no allowance of its own; tools/premerge.py then lowers it to what the merged tree really has."""
    do, dt = co - cb, ct - cb
    return cb + max(do, 0) + max(dt, 0) + min(do, dt, 0)


def merge_fit_coverage(base, ours, theirs):
    hb, cb, db = parse_coverage(base)
    ho, co, do = parse_coverage(ours)
    ht, ct, dt = parse_coverage(theirs)
    header = merge_text3("\n".join(hb) + "\n", "\n".join(ho) + "\n", "\n".join(ht) + "\n")
    if header is None:
        # only the "<n> keys in all" total differs: it is rewritten by the next regeneration; take theirs
        header = "\n".join(ht) + "\n"
    count = merged_count(cb, co, ct)
    sb, so, st = set(db), set(do), set(dt)
    keep = three_way_keys(sb, so, st)
    drawn = sorted((k for k in so | st if keep(k)), key=lambda s: s.encode("utf-8"))
    return header + "count\t%d\n" % count + "".join("drawn\t%s\n" % k for k in drawn)


# ---------------------------------------------------------------- fit-known, after the languages pass

NOW_FITS = "now fits: take it off the list"  # tools/layout-check.lua FitKnown.NOW_FITS
RE_NOW_FITS = re.compile(r"^(\w+):fit_known \| (.+) \| " + re.escape(NOW_FITS))
RE_MOVED = re.compile(r"^note: fit_known: line moved, the key is now: (\w+) \| (.+)$")


def loose(key):
    return re.sub(r":[0-9]+", ":#", key)


def lua_unescape(k):
    return re.sub(r"\\(.)", r"\1", k)


def lua_escape(k):
    return k.replace("\\", "\\\\").replace('"', '\\"')


def apply_languages_report(text, report):
    """fit_known.lua after a languages pass (tools/layout-check.lua --languages-only) on the merged tree: an entry
    the pass says now fits is taken off; an entry whose source line only moved gets the key the pass names.
    Only the sweep section (the pass judges only that). Returns (new text, taken off, rekeyed)."""
    stale, moved = set(), {}
    for line in report.splitlines():
        m = RE_NOW_FITS.match(line)
        if m:
            stale.add((m.group(1), m.group(2)))
            continue
        m = RE_MOVED.match(line)
        if m:
            moved.setdefault(m.group(1), {})[loose(m.group(2))] = m.group(2)
    out, sec, loc, off, rekeyed = [], None, None, 0, 0
    lines = text.split("\n")
    i = 0
    pending = []
    for line in lines:
        ms = FK_SECTION.match(line)
        if ms:
            sec = ms.group(1)
        ml = FK_LOCALE.match(line)
        if ml:
            loc = ml.group(1)
        if sec == "sweep" and line.startswith("\t\t\t--"):
            pending.append(line)
            continue
        me = FK_ENTRY.match(line) if sec == "sweep" else None
        if me:
            key = lua_unescape(me.group(1))
            if (loc, key) in stale:
                off += 1
                pending = []  # its comment goes with it
                continue
            new = moved.get(loc, {}).get(loose(key))
            if new and new != key:
                line = '\t\t\t["%s"] = %s,' % (lua_escape(new), me.group(2))
                rekeyed += 1
        out.extend(pending)
        pending = []
        out.append(line)
    out.extend(pending)
    return "\n".join(out), off, rekeyed


def main_fixup(argv):
    """merge_driver.py fit-known-fixup <fit_known.lua> <languages report>: apply the report in place."""
    text, report = read(argv[2]), read_any(argv[3])
    new, off, rekeyed = apply_languages_report(text, report)
    write(argv[2], new)
    print("fit_known: %d taken off (now fit), %d rekeyed (line moved)" % (off, rekeyed))
    return 0


def read_any(path):
    with open(path, "rb") as f:
        return f.read().decode("utf-8", "replace").replace("\r\n", "\n")


KINDS = {"test-times": merge_test_times, "fit-known": merge_fit_known, "fit-coverage": merge_fit_coverage}


def main(argv):
    if len(argv) == 4 and argv[1] == "fit-known-fixup":
        return main_fixup(argv)
    if len(argv) < 5 or argv[1] not in KINDS:
        sys.stderr.write(__doc__)
        return 2
    kind, pb, po, pt = argv[1:5]
    try:
        merged = KINDS[kind](read(pb), read(po), read(pt))
    except Unsure as e:
        sys.stderr.write("merge driver %s: leaving a normal conflict: %s\n" % (kind, e))
        return 1
    write(po, merged)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
