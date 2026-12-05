#!/usr/bin/env python3
"""Tests of the merge drivers (tools/merge-drivers/) on real conflicts recorded on 5 Dec 2026, and of the git wiring.

    python tests/tools/merge_drivers_test.py        (from the repo root; standard library and git only)

Each recorded case in tests/tools/merge_drivers_data/<case>.tar.xz (xz: the sides share most lines) holds the three sides git gave (base, ours, theirs)
and the file the fix job committed by hand (hand), taken from the merge commits on GitHub:
  times-513-511  tests/fixtures/test-times.txt: the slow-test split branch merging main after the 8-shard refresh
  times-260-513  tests/fixtures/test-times.txt: the 2.6.0 branch merging main after the split
  known-509-514  tests/locale/fit_known.lua: the look branch merging the 2.6.0 branch; plus languages.txt, the
                 languages pass (tools/layout-check.lua --languages-only) on the merged tree with the driver's file
  coverage-512   tests/locale/fit_coverage.txt: the Mage eats branch merging the 2.6.0 branch
"""
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "merge-drivers"))
import merge_driver as D  # noqa: E402
import setup as S  # noqa: E402

DATA = os.path.join(ROOT, "tests", "tools", "merge_drivers_data")


def case(name):
    out = {}
    with tarfile.open(os.path.join(DATA, name + ".tar.xz"), "r:xz") as t:
        for m in t.getmembers():
            if m.isfile():
                out[os.path.basename(m.name)] = t.extractfile(m).read().decode("utf-8")
    return out


def times(text):
    r = {}
    for line in text.splitlines():
        if line:
            s, n = line.split("\t", 1)
            r[n] = s
    return r


def known_entries(text):
    out, loc = set(), None
    for line in text.splitlines():
        m = D.FK_LOCALE.match(line)
        if m:
            loc = m.group(1)
        m = D.FK_ENTRY.match(line)
        if m:
            out.add((loc, m.group(1), m.group(2)))
    return out


def conflicts_plain(c):
    """git merge-file on the three sides: does a plain text merge conflict (the clash that happened)?"""
    with tempfile.TemporaryDirectory() as d:
        p = []
        for n in ("ours", "base", "theirs"):
            f = os.path.join(d, n)
            D.write(f, c[n])
            p.append(f)
        return subprocess.run(["git", "merge-file", "-q", "-p"] + p, stdout=subprocess.DEVNULL).returncode != 0


class Recorded(unittest.TestCase):
    def test_times_513_511_split_branch_merging_the_refresh(self):
        c = case("times-513-511")
        self.assertTrue(conflicts_plain(c), "a plain text merge conflicts (the clash of 5 Dec)")
        got, hand, ours, theirs = times(D.merge_test_times(c["base"], c["ours"], c["theirs"])), times(c["hand"]), times(c["ours"]), times(c["theirs"])
        # every test the fix job kept is there
        self.assertEqual(sorted(set(hand) - set(got)), [])
        # the only extra names: the 4 tests main's refresh listed under the names the split branch renamed into parts
        extra = sorted(set(got) - set(hand))
        self.assertEqual(len(extra), 4, extra)
        for n in extra:
            self.assertIn(n, theirs)
            self.assertNotIn(n, ours)
        # times: the fresh full refresh's (main's), else the branch's own for its new part names
        for n, s in got.items():
            self.assertEqual(s, theirs[n] if n in theirs else ours[n], n)
        # the fix job re-measured 34 tests by hand; every other time is the same as its
        same = sum(1 for n in hand if hand[n] == got[n])
        self.assertEqual(len(hand) - same, 34)

    def test_times_260_513_the_split_reaches_the_260_branch(self):
        c = case("times-260-513")
        self.assertTrue(conflicts_plain(c))
        got, hand, base, theirs = times(D.merge_test_times(c["base"], c["ours"], c["theirs"])), times(c["hand"]), times(c["base"]), times(c["theirs"])
        # the same times as the hand merge for every test both have
        self.assertTrue(all(hand[n] == got[n] for n in got))
        # the hand merge also kept 231 names one side had removed (229 main's split turned into parts, 2 the branch
        # renamed): stale names the plan never runs; the driver drops them
        ours = times(c["ours"])
        gone = set(hand) - set(got)
        self.assertEqual(len(gone), 231)
        self.assertTrue(all(n in base and (n not in theirs or n not in ours) for n in gone))
        self.assertEqual(sum(1 for n in gone if n not in theirs), 229)
        self.assertEqual(set(got) - set(hand), set())

    def test_known_509_514_driver_then_languages_pass_equals_the_hand_fix(self):
        c = case("known-509-514")
        self.assertTrue(conflicts_plain(c))
        merged = D.merge_fit_known(c["base"], c["ours"], c["theirs"])
        self.assertEqual(merged, c["driver"], "the driver's output is the file the languages pass was recorded on")
        fixed, off, rekeyed = D.apply_languages_report(merged, c["languages.txt"])
        # the pass on the merged tree found 2 entries that now fit (taken off) and 115 whose source line only moved
        # (rekeyed: the gate counts a moved line, the fix job rekeyed 17 of them by hand and left 98 stale)
        self.assertEqual((off, rekeyed), (2, 115))

        def loose(entries):
            return {(loc, D.loose(k), why) for loc, k, why in entries}
        self.assertEqual(loose(known_entries(fixed)), loose(known_entries(c["hand"])),
                         "the same entries and reasons as the hand fix of two fix jobs (union, languages pass, a zhTW entry taken off), "
                         "line numbers aside")
        self.assertEqual(len(known_entries(fixed)), len(known_entries(c["hand"])))
        # the file stays loadable Lua of the same shape
        self.assertTrue(fixed.rstrip().endswith("}"))

    def test_coverage_512_drawn_keys_as_by_hand_and_the_count_never_raised(self):
        c = case("coverage-512")
        self.assertTrue(conflicts_plain(c))
        got = D.merge_fit_coverage(c["base"], c["ours"], c["theirs"])
        _, cg, dg = D.parse_coverage(got)
        _, ch, dh = D.parse_coverage(c["hand"])
        _, co, _ = D.parse_coverage(c["ours"])
        _, ct, _ = D.parse_coverage(c["theirs"])
        # every key the driver keeps the hand regeneration kept; the regeneration (a full English sweep on the merged
        # tree, tools/premerge.py's fallback) also found 3 keys neither side had drawn (#514's new Clickers lines)
        self.assertEqual(set(dg) - set(dh), set())
        _, _, db = D.parse_coverage(c["base"])
        _, _, do = D.parse_coverage(c["ours"])
        _, _, dt = D.parse_coverage(c["theirs"])
        extra = set(dh) - set(dg)
        self.assertEqual(len(extra), 3, sorted(extra))
        self.assertFalse(extra & (set(do) | set(dt)))
        _, cb, _ = D.parse_coverage(c["base"])
        self.assertLessEqual(cg, cb + max(co - cb, 0) + max(ct - cb, 0), "never above what the two sides allowed together")
        self.assertLessEqual(ch, cg, "the hand regeneration only lowered it further (tools/premerge.py lowers it the same way)")


class Rules(unittest.TestCase):
    BASE_KNOWN = 'return {\n\tsweep = {\n\t\tdeDE = {\n\t\t\t["a | X.lua:1(T.lua) t | cut"] = "x",\n\t\t\t["b | X.lua:2(T.lua) t | cut"] = "x",\n\t\t},\n\t},\n\tslots = {\n\t},\n}\n'

    def test_known_an_entry_one_side_took_off_stays_off(self):
        ours = self.BASE_KNOWN.replace('\t\t\t["a | X.lua:1(T.lua) t | cut"] = "x",\n', "")
        theirs = self.BASE_KNOWN.replace('\t\t},\n\t},', '\t\t\t["c | X.lua:3(T.lua) t | cut"] = "y",\n\t\t},\n\t},', 1)
        got = D.merge_fit_known(self.BASE_KNOWN, ours, theirs)
        self.assertNotIn('"a |', got)
        self.assertIn('"b |', got)
        self.assertIn('"c |', got)
        self.assertEqual(got, D.merge_fit_known(self.BASE_KNOWN, ours, theirs), "deterministic")

    def test_known_unreadable_side_is_a_normal_conflict(self):
        with self.assertRaises(D.Unsure):
            D.merge_fit_known(self.BASE_KNOWN, self.BASE_KNOWN + "x = 1\n", self.BASE_KNOWN)

    def test_coverage_count(self):
        b = "# h\ncount\t10\ndrawn\ta\n"
        self.assertIn("count\t7\n", D.merge_fit_coverage(b, b.replace("10", "8"), b.replace("10", "7")), "both lowered: the lower")
        self.assertIn("count\t12\n", D.merge_fit_coverage(b, b, b.replace("10", "12")), "one side's own change is kept as it is")
        # both raised (each for its own new keys): the base plus both rises, as the hand fix of the weekly recap branch
        # did on 5 Dec (base 1836, sides 1842 and 1838, merged tree 1844 uncovered)
        self.assertEqual(D.merged_count(1836, 1842, 1838), 1844)
        self.assertEqual(D.merged_count(10, 12, 9), 11, "a rise and a fall")

    def test_times_bad_line_is_unsure(self):
        with self.assertRaises(D.Unsure):
            D.merge_test_times("1.0\ta\n", "1.0\ta\nnonsense\n", "1.0\ta\n")

    def test_languages_report_moves_and_takes_off(self):
        rep = ("deDE:fit_known | a | X.lua:1(T.lua) t | cut | %s (tests/locale/fit_known.lua; it was: x)\n" % D.NOW_FITS
               + "note: fit_known: line moved, the key is now: deDE | b | X.lua:9(T.lua) t | cut\n")
        got, off, rekeyed = D.apply_languages_report(self.BASE_KNOWN, rep)
        self.assertEqual((off, rekeyed), (1, 1))
        self.assertNotIn('"a |', got)
        self.assertIn('["b | X.lua:9(T.lua) t | cut"] = "x"', got)


class Git(unittest.TestCase):
    """The wiring end to end: .gitattributes + setup.py + run.sh inside a real git merge."""

    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="merge-drivers-test-")
        r = self.d
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "core.autocrlf", "false")
        os.makedirs(os.path.join(r, "tests", "locale"))  # no tools/merge-drivers here either: setup.py's copy runs
        with open(os.path.join(r, ".gitattributes"), "w", newline="\n") as f:
            f.write("* text=auto eol=lf\n")  # no merge= line: an old branch; setup.py's info/attributes carries it
        S.configure(r)
        self.assertTrue(S.check(r))
        self.write("# h\ncount\t10\ndrawn\ta\ndrawn\tc\n")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "base")
        self.git("checkout", "-q", "-b", "side")
        self.write("# h\ncount\t9\ndrawn\ta\ndrawn\tb\ndrawn\tc\n")
        self.git("commit", "-q", "-am", "side")
        self.git("checkout", "-q", "main")

    def tearDown(self):
        shutil.rmtree(self.d, ignore_errors=True)  # the test's own temp folder outside the repository

    def git(self, *a, check=True):
        r = subprocess.run(["git", "-C", self.d] + list(a), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if check and r.returncode != 0:
            raise AssertionError(r.stdout.decode("utf-8", "replace"))
        return r

    def write(self, text):
        with open(os.path.join(self.d, "tests", "locale", "fit_coverage.txt"), "w", newline="\n") as f:
            f.write(text)

    def read(self):
        with open(os.path.join(self.d, "tests", "locale", "fit_coverage.txt"), newline="") as f:
            return f.read()

    def test_a_clash_merges_by_itself(self):
        self.write("# h\ncount\t8\ndrawn\ta\ndrawn\tc\ndrawn\td\n")
        self.git("commit", "-q", "-am", "main")
        r = self.git("merge", "--no-edit", "side", check=False)
        self.assertEqual(r.returncode, 0, r.stdout.decode("utf-8", "replace"))
        self.assertEqual(self.read(), "# h\ncount\t8\ndrawn\ta\ndrawn\tb\ndrawn\tc\ndrawn\td\n")

    def test_fail_safe_an_unreadable_side_leaves_a_normal_conflict(self):
        self.write("# h\ncount\t8\nsomething else\ndrawn\ta\n")
        self.git("commit", "-q", "-am", "main")
        r = self.git("merge", "--no-edit", "side", check=False)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("<<<<<<<", self.read())
        self.assertIn("tests/locale/fit_coverage.txt", self.git("diff", "--name-only", "--diff-filter=U").stdout.decode())


class Wiring(unittest.TestCase):
    def test_gitattributes_names_each_driver_setup_knows(self):
        with open(os.path.join(ROOT, ".gitattributes"), encoding="utf-8") as f:
            attrs = f.read()
        for name, kind, path, _ in S.DRIVERS:
            self.assertIn("%s merge=%s" % (path, name), attrs)
            self.assertRegex(attrs, r"(?m)^\S+ merge=%s$" % re.escape(name))
            self.assertIn(kind, D.KINDS)


if __name__ == "__main__":
    unittest.main(verbosity=1)
