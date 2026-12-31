#!/usr/bin/env python3
"""The test times of a whole hosted run -> tests/fixtures/test-times.txt, by which the suite's shards are dealt.

    gh run download <run id> --pattern 'times-suite-*' --dir <folder>
    python tools/hosted-times.py <folder> [--write]

A test the fixture does not know is dealt round robin, whatever it costs, so with many new tests one runner ends up with twice the work
of another and everybody waits for it. Each suite job of the hosted checks uploads what its tests took (tools/ci-shard.sh); this
joins them. It first proves the run was whole: every shard of the run is there, and every test ran in exactly one. The hosted runners
are slower than the PC the times came from, and other tools count in those seconds (tools/reach-tests.lua's budget), so the new times are
scaled: the tests both lists know keep their sum. Without --write it only says what it would do. Exit 2: the run is not whole."""
import argparse
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "tests", "fixtures", "test-times.txt")


class NotWhole(Exception):
    pass


def lines(path):
    with open(path, encoding="utf-8", newline="") as fh:
        return [l.rstrip("\r") for l in fh.read().split("\n") if l.strip()]


def join(files):
    """{path: lines} of a run's times-K-of-N.txt -> [(seconds, name)] in the suite's order, and N."""
    shards, of, total, took = set(), None, None, {}
    for path, text in sorted(files.items()):
        m = re.search(r"times-(\d+)-of-(\d+)\.txt$", path)
        if not m:
            continue
        k, n = int(m.group(1)), int(m.group(2))
        if of not in (None, n) or k in shards:
            raise NotWhole("the files are not of one run (%s)" % os.path.basename(path))
        shards.add(k)
        of, ended = n, False
        for line in text:
            part = line.split("\t", 2)
            if part[0] == "of":
                if total not in (None, int(part[1])):
                    raise NotWhole("the shards saw different lists of tests (%d and %s)" % (total, part[1]))
                total, ended = int(part[1]), True
                continue
            i = int(part[0])
            if i in took:
                raise NotWhole("two shards ran test %d (%s)" % (i, part[2]))
            took[i] = (float(part[1]), part[2])
        if not ended:
            raise NotWhole("shard %d did not finish" % k)
    if not shards or shards != set(range(1, of + 1)):
        raise NotWhole("only %d of %s shards are there" % (len(shards), of))
    if set(took) != set(range(1, total + 1)):
        raise NotWhole("%d of the %d tests ran" % (len(took), total))
    return [took[i] for i in sorted(took)], of


def scaled(new, old):
    """The new times in the old list's seconds: the tests both know keep their sum. -> [(seconds, name)], the factor."""
    known = {name: s for s, name in old}
    both = [(s, known[name]) for s, name in new if name in known]
    here = sum(s for s, _ in both)
    factor = sum(o for _, o in both) / here if here > 0 else 1.0
    return [(s * factor, name) for s, name in new], factor


def shares(times, tests, n):
    """The heaviest and the average of n shards dealt by `times` ({name: seconds}), when the tests really take `tests` (as
    tests/lib/shard.lua deals: the longest first, each to the least loaded; the unknown ones round robin)."""
    load, real = [0.0] * n, [0.0] * n
    order = sorted(((times[name], i) for i, (_, name) in enumerate(tests) if name in times), key=lambda x: (-x[0], x[1]))
    for s, i in order:
        k = min(range(n), key=lambda j: (load[j], j))
        load[k] += s
        real[k] += tests[i][0]
    rest = [i for i, (_, name) in enumerate(tests) if name not in times]
    for at, i in enumerate(rest):
        real[at % n] += tests[i][0]
    return max(real), sum(real) / n


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("folder")
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--fixture", default=FIXTURE)
    a = ap.parse_args(argv)
    found = glob.glob(os.path.join(a.folder, "**", "times-*-of-*.txt"), recursive=True)
    try:
        new, n = join({p: lines(p) for p in found})
    except NotWhole as e:
        print("hosted-times: not a whole run: %s; nothing written" % e, file=sys.stderr)
        return 2
    old = [(float(s), name) for s, name in (l.split("\t", 1) for l in lines(a.fixture))]
    out, factor = scaled(new, old)
    names = {name for _, name in new}
    known = {name for _, name in old}
    print("hosted-times: %d tests in %d shards, %d of them new to the list, %d names in it that no longer exist; hosted seconds x %.3f" % (
        len(new), n, len(names - known), len(known - names), factor))
    was, now = shares(dict((name, s) for s, name in old), new, n), shares(dict((name, s) for s, name in out), new, n)
    print("hosted-times: heaviest shard %.0f s of an average %.0f s with the old list, %.0f s with the new one" % (was[0], was[1], now[0]))
    if a.write:
        with open(a.fixture, "w", encoding="utf-8", newline="\n") as fh:
            fh.write("".join("%.3f\t%s\n" % (s, name) for s, name in out))
        print("hosted-times: wrote " + os.path.basename(a.fixture))
    return 0


if __name__ == "__main__":
    sys.exit(main())
