#!/usr/bin/env python3
"""Do the jobs of .github/workflows/checks-heavy.yml together still run every check there is?

The heavy checks are spread over many runners by lists in that file (the matrices). A window, a size, a language or a shard that
falls out of such a list would be checked nowhere, and nothing else would notice: every job that is left stays green. So this test
reads the lists, works out what a full run (main, nightly, a release pull request) starts, and compares it with what
tools/layout-check.lua says there is. Each of them exactly once. Standard library only (runs in the hosted "quick" job)."""
import json
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as fh:
        return fh.read().replace("\r\n", "\n")


HEAVY = read(".github/workflows/checks-heavy.yml")
CHECK = read("tools/layout-check.lua")


def matrix(key):
    """The full list of one matrix (the last of its three: inputs.part == all)."""
    m = re.search(r"^        %s: \$\{\{ fromJSON\(.* \|\| '([^']*)'\) \}\}$" % key, HEAVY, re.M)
    assert m, "checks-heavy.yml: no list for " + key
    return json.loads(m.group(1))


def lua_list(name):
    m = re.search(r"^local %s = \{(.*)\}(?: --.*)?$" % name, CHECK, re.M)
    assert m, "tools/layout-check.lua: no list " + name
    return re.findall(r'"([^"]+)"', m.group(1))


def step(start):
    m = re.search(r"^      - name: %s.*\n((?:        .*\n|\s*\n)+)" % re.escape(start), HEAVY, re.M)
    assert m, "checks-heavy.yml: no step " + start
    return m.group(1)


LOCALES = lua_list("ALL_LOCALES")
STEPS = lua_list("SIZE_STEPS")
WHOLE = re.findall(r"(\w+) = true", re.search(r"^local FULL_LOCALES = \{(.*?)\}", CHECK, re.M).group(1))
WINDOWS = ["%sx%s" % w for w in re.findall(r"\{ (\d+), (\d+), [\d.]+ \}", re.search(r"^local WINDOWS = (.*)$", CHECK, re.M).group(1))]
SCALES = re.findall(r"[\d.]+", re.search(r"^local SCALES = \{(.*)\}", CHECK, re.M).group(1))


class Suite(unittest.TestCase):
    def test_every_shard_once(self):
        """On 16 runners, and on 32 when no layout job runs (inputs.layout == leaned)."""
        run = step("Tests, shards")
        self.assertIn("for k in $g $((g + RUNNERS)) $((g + 2 * RUNNERS)) $((g + 3 * RUNNERS)); do\n", run)
        self.assertIn('bash tools/ci-shard.sh "$k" $((4 * RUNNERS)) >', run)
        wide, usual = re.search(r"^          RUNNERS: \$\{\{ inputs\.layout == 'leaned' && (\d+) \|\| (\d+) \}\}$", HEAVY, re.M).groups()
        lists = {usual: matrix("group"),
                 wide: json.loads(re.search(r"^        group: \$\{\{ fromJSON\(inputs\.layout == 'leaned' && '([^']*)' \|\| inputs\.part == 'home'", HEAVY, re.M).group(1))}
        self.assertEqual(len(lists), 2)
        for n, groups in lists.items():
            shards = [g + i * int(n) for g in groups for i in range(4)]
            self.assertEqual(sorted(shards), list(range(1, 4 * int(n) + 1)), n)


class English(unittest.TestCase):
    def test_every_window_and_every_size_of_the_sweep_once(self):
        """A walk is one job's, or its two halves are in two jobs."""
        jobs = matrix("include")
        halves = sorted((j["half"], j["of"]) for j in jobs)
        shared = {h for h, _ in halves}
        self.assertEqual(halves, sorted((h, of) for h in shared for of in ("1", "2")))
        whole = [j["walk"] for j in jobs]
        self.assertEqual(sorted(whole + sorted(shared)), sorted(["%s@%s" % (w, s) for w in WINDOWS for s in SCALES] + STEPS + ["named-small", "named-large"]))
        self.assertEqual(len(lua_list("SIZE_NAMED")), 2)  # small and large

    def test_what_a_job_starts(self):
        run = step("Layout check, whole walk")
        self.assertIn('case "$WALK" in *@*) walk=(--config "$WALK") ;; *) walk=(--sizes "$WALK") ;; esac\n', run)
        self.assertIn('lua5.1 tools/layout-check.lua --no-daylight --no-routes "${walk[@]}" --deal 4 --jobs 4 2>&1', run)
        # only an ordinary pull request leaves windows out, never a size of the sweep
        self.assertIn('if [ "$EVENT" = "pull_request" ] && [[ "$BRANCH_HEAD" != release/* ]]; then', run)
        self.assertEqual(run.count("exit 0"), 1)
        run = step("Layout check, half")
        self.assertIn('--sizes "$HALF" --deal 8 --shares "$SHARES" --jobs 4 --deal-record "tests/out/failed-shares-$HALF-${{ matrix.of }}.txt" 2>&1', run)
        self.assertIn("          SHARES: ${{ matrix.of == '1' && '1-4' || '5-8' }}\n", run)
        self.assertNotIn("exit", run)

    def test_the_halves_are_joined(self):
        self.assertIn("            tests/out/failed-shares-*.txt\n", HEAVY)
        self.assertIn("        if: always() # (a later push of a release that leans on this run needs this answer, whatever else is red: tools/ci-reuse.py)\n"
                      "        run: python3 tools/ci-layout-join.py failed ${{ needs.heavy.result != 'skipped' && (github.event_name != 'pull_request' || "
                      "startsWith(github.head_ref, 'release/')) && needs.reuse.outputs.layout != 'leaned' && '--must' || '' }}\n", read(".github/workflows/ci.yml"))

    def test_the_driving_windows_own_sizes(self):
        self.assertIn("run: lua5.1 tools/layout-check.lua --no-daylight --no-routes --sizes drive --jobs 4\n", HEAVY)

    def test_daylight_and_routes(self):
        self.assertIn("run: lua5.1 tools/layout-check.lua --daylight-only\n", HEAVY)
        self.assertIn("run: lua5.1 tools/layout-check.lua --routes-only\n", HEAVY)


class Languages(unittest.TestCase):
    def test_every_whole_walk_once(self):
        """deDE, ruRU and zhCN: every screen at the gate's own size and at the two ends of the window size slider."""
        jobs = matrix("batch")
        self.assertEqual(sorted((j["walk"], j["at"]) for j in jobs),
                         sorted((l, at) for l in WHOLE for at in ("gate", STEPS[0], STEPS[-1])))
        run = step("Layout check, every screen in")
        self.assertIn('if [ "$AT" = gate ]; then\n            lua5.1 tools/layout-check.lua --languages-only --locales "$WALK" --deal 4', run)
        self.assertIn('elif [ "$EVENT" != "pull_request" ] || [[ "$BRANCH_HEAD" == release/* ]]; then\n            '
                      'lua5.1 tools/layout-check.lua --sizes "$AT" --languages-only --locales "$WALK" --deal 4', run)

    def test_the_usual_screens_of_every_language_once(self):
        self.assertEqual(sorted(j["usual"] for j in matrix("batch")), sorted(LOCALES))
        run = step("Layout check, the usual screens in")
        self.assertIn('--sizes %s --languages-only --locales "$USUAL" --few-screens' % ",".join(STEPS), run)
        # at the gate's own size: the six that have no whole walk of it
        self.assertIn("            %s) ;;" % "|".join(l for l in LOCALES if l in WHOLE), run)
        self.assertIn('*) lua5.1 tools/layout-check.lua --languages-only --locales "$USUAL" 2>&1 | tee -a "$log" || code=1 ;;', run)
        self.assertIn("exit $code\n", run)


class NothingIsWaved(unittest.TestCase):
    def test_a_red_part_stays_red(self):
        self.assertNotIn("continue-on-error", HEAVY)
        self.assertEqual(HEAVY.count("fail-fast: false"), 3)
        for name in ("Layout check, whole walk", "Layout check, half", "Layout check, every screen in", "Layout check, the usual screens in"):
            self.assertIn("set -o pipefail\n", step(name), name)  # (tee must not hide the checker's answer)


class LeaningOnAnEarlierPush(unittest.TestCase):
    CI = read(".github/workflows/ci.yml")

    def test_the_layout_jobs_stay_away_only_when_an_earlier_push_stands_for_them(self):
        self.assertEqual(len(re.findall(r"^    if: (?:inputs\.part != 'home' && )?inputs\.layout != 'leaned'", HEAVY, re.M)), 3)
        self.assertEqual(HEAVY.count("inputs.layout"), 5)  # those three, the suite's list and its count of runners
        self.assertNotIn("inputs.layout", HEAVY[HEAVY.index("\n  suite:"):HEAVY.index("    strategy:")])  # the suite always runs
        self.assertRegex(HEAVY, r"      layout:\n        description: .*\n        type: string\n        default: run\n")
        self.assertEqual(self.CI.count("      layout: ${{ needs.reuse.outputs.layout == 'leaned' && 'leaned' || 'run' }}\n"), 1)

    def test_mains_own_copy_judges_and_all_checks_looks_again(self):
        self.assertEqual(self.CI.count('git show HEAD^1:tools/ci-reuse.py > "$RUNNER_TEMP/ci-reuse.py"'), 2)
        self.assertNotIn("python3 tools/ci-reuse.py", self.CI)
        last = self.CI[self.CI.index("\n  all-checks:"):self.CI.index("\n  record:")]
        self.assertIn("needs: [quick, quick-changed, route, overflow-wait, heavy, fallback, reuse]\n", last)
        self.assertIn("        if: needs.reuse.outputs.layout == 'leaned'\n", last)
        self.assertIn('verify --run "$LEANS_ON"', last)
        self.assertIn('exit "${PIPESTATUS[0]}"\n', last)
        self.assertIn("          LAYOUT: ${{ needs.reuse.outputs.layout }}\n", last)

    def test_quick_changed_runs_whole_either_way(self):
        line = re.search(r"^        part: (.*)$", self.CI[self.CI.index("\n  quick-changed:"):], re.M).group(1)
        for parts in (json.loads(x) for x in re.findall(r"'(\[[^']*\])'", line)):
            self.assertEqual(parts, ["%d/%d" % (i + 1, len(parts)) for i in range(len(parts))])


if __name__ == "__main__":
    unittest.main(verbosity=1)
