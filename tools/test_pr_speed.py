#!/usr/bin/env python3
"""tools/pr-speed.py on small made-up lists: the definitions in its header, one by one. No network, no git."""
import importlib.util
import os
import unittest

spec = importlib.util.spec_from_file_location("pr_speed", os.path.join(os.path.dirname(os.path.abspath(__file__)), "pr-speed.py"))
P = importlib.util.module_from_spec(spec)
spec.loader.exec_module(P)
UI, WORDS, LOGIC, TEST = "Wuber/UI/Rider/Home.lua", "Wuber/Locales/deDE.lua", "Wuber/Net/Rings.lua", "tests/ui/home_test.lua"


def pr(number, files, branch=None, opened="10:00", merged="20:00", who="User"):
    return {"number": number, "createdAt": "2026-12-05T%s:00Z" % opened, "mergedAt": "2026-12-05T%s:00Z" % merged,
            "headRefName": branch or "claude/%d" % number, "author": {"__typename": who}, "files": files}


def run(rid, number, start, end, green, red=None):
    return {"id": rid, "branch": number if isinstance(number, str) else "claude/%d" % number, "start": P.when("2026-12-05T%s:00Z" % start),
            "end": P.when("2026-12-05T%s:00Z" % end), "green": green, "red": (not green) if red is None else red}


class Speed(unittest.TestCase):
    def test_the_three_groups(self):
        self.assertEqual(P.groups(40, False, False), ["any", "with words", "strict"])
        for files, want in (([(UI, 40)], 3), ([(UI, 41)], 0), ([(TEST, 5)], 0), ([(UI, 1), (WORDS, 90)], 2), ([(UI, 1), (LOGIC, 1)], 1),
                            ([(UI, 1), ("Wuber/Wuber.toc", 1)], 1), ([(UI, 20), ("Wuber/Theme/Glass.lua", 20)], 3),
                            ([(UI, 20), ("Wuber/Theme/Glass.lua", 21)], 0), ([(UI, 1), ("Wuber/Media/a.tga", 0)], 1)):
            screen, _, words, other, _ = P.sums(files)
            self.assertEqual(len(P.groups(screen, words, other)), want, files)

    def test_lines_and_fit_files(self):
        self.assertEqual(P.sums([(UI, 3), (TEST, 5), ("tools/check.lua", 2), ("tests/fixtures/test-times.txt", 9000), ("docs/a.md", 4)])[:2], (3, 7))
        for path in ("tests/locale/fit_coverage.txt", "tests/layout/allow.lua", "tests/layout/eats_screens.lua", "tests/click-ratchet.txt"):
            self.assertTrue(P.sums([(path, 1)])[4], path)
        for path in ("tests/layout/engine_test.lua", "tests/locale/words_test.lua", "tests/ui/fit_test.lua", UI):
            self.assertFalse(P.sums([(path, 1)])[4], path)

    def test_first_green_and_red_share(self):
        prs = [pr(1, [(UI, 5), (TEST, 20)]), pr(2, [(UI, 5)]), pr(3, [(UI, 10), (TEST, 40)]), pr(4, [(UI, 500)]),
               pr(5, [(UI, 5)], branch="release/2.9.9"), pr(6, [(UI, 5)], who="Bot")]
        runs = [run(1, 1, "10:01", "10:20", False), run(2, 1, "10:30", "11:00", True), run(3, 1, "11:10", "11:30", True),
                run(4, 2, "10:00", "10:10", True), run(5, 3, "10:05", "10:25", False), run(6, 3, "21:00", "21:10", True),
                run(7, "release/2.9.9", "10:05", "10:25", False), run(8, 1, "08:00", "08:10", True)]
        res = P.measure(prs, runs, [], runs[:4])
        g = res["groups"]["strict"]
        self.assertEqual((g["changes"], g["timed"], g["with_run"], g["with_red"]), (3, 2, 3, 2))  # 3 went green only after its merge
        self.assertEqual((g["middle"], round(g["slowest_tenth"], 6)), (35.0, 55.0))  # 60 and 10 minutes
        self.assertEqual((g["screen_lines"], g["test_lines"]), (20, 60))
        self.assertEqual(res["runs"], {"finished": 4, "red": 1})
        self.assertIn("2 of 3 (66.7%)", P.report(res, "x"))

    def test_runs_belong_to_a_pull_request_while_it_is_open(self):
        runs = [run(1, 1, "09:00", "09:10", True), run(2, 1, "10:30", "11:00", True), run(3, 1, "20:30", "21:00", True), run(4, 2, "10:30", "11:00", True)]
        heads = [("claude/1", P.when("2026-12-05T10:00:00Z"), P.when("2026-12-05T20:00:00Z")), ("claude/9", P.when("2026-12-05T10:00:00Z"), None)]
        self.assertEqual([r["id"] for r in P.of_heads(runs, heads)], [2])
        heads.append(("claude/2", P.when("2026-12-05T10:00:00Z"), None))
        self.assertEqual([r["id"] for r in P.of_heads(runs, heads)], [2, 4])

    def test_a_red_run_started_again_until_green_is_a_red_run(self):
        said = {1: "failure", 2: "cancelled", 3: "success"}
        get = lambda n: {"conclusion": said[n]}
        self.assertTrue(P.red_before("x", 7, 4, get))
        said[1] = "success"
        self.assertFalse(P.red_before("x", 7, 4, get))
        self.assertFalse(P.red_before("x", 7, 1, None))  # one attempt: nothing is asked
        runs = [run(1, 1, "10:01", "10:20", True, red=True), run(2, 1, "10:30", "11:00", True)]
        res = P.measure([pr(1, [(UI, 5)])], runs, [], runs)
        g = res["groups"]["strict"]
        self.assertEqual((g["with_red"], g["middle"], res["runs"]["red"]), (1, 20.0, 1))

    def test_commits(self):
        res = P.measure([], [], [[(UI, 4), (TEST, 10)], [(UI, 4), (WORDS, 9), ("tests/locale/fit_coverage.txt", 6)], [(UI, 4), (LOGIC, 1)],
                                 [(TEST, 3)], [(UI, 100)]], [])
        self.assertEqual(res["commits"], {"small": 2, "screen_lines": 8, "test_lines": 16, "screen_commits": 4, "with_fit": 1, "all": 5})
        self.assertIn("none of 0", P.report(res, "x"))

    def test_percentile(self):
        self.assertIsNone(P.percentile([], .5))
        self.assertEqual(P.percentile([3], .9), 3)
        self.assertEqual(P.percentile([4, 1, 3, 2], .5), 2.5)


if __name__ == "__main__":
    unittest.main(verbosity=1)
