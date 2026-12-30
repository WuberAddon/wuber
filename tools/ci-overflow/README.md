# CI overflow: the heavy checks on borrowed runners

WuberAddon's own runners run 40 jobs at once; the wuber-garage organisation's run 60. A run of a pull request into main
or into a long branch (`tools/long-branches.txt`), or of a push to main, is split across both at the same time, whether or not either pool is busy: of its 33 heavy jobs, 13
run at home (suite 7 of 18, layout 4 of 9, languages 2 of 5) and 20 in the repository wuber-garage/wuber-overflow (suite 11,
layout 5, layout-extra, languages 3). Both pools fill together and one run finishes sooner. quick, quick-changed, route,
overflow-wait and all-checks always run at home.

## The same checks on both sides

- The heavy jobs exist once: `.github/workflows/checks-heavy.yml`, with an input `part` (all, home, overflow) that picks the
  matrix entries. `ci.yml` calls it here; the overflow repository's `split.yml` (its source is `tools/ci-overflow/split.yml`)
  calls the same file of this repository. Same steps, Lua, fixtures, shard split and commit.
- `overflow-wait` trusts an overflow run only when it is the run of that split.yml (same text as this tree's copy, except
  the `@ref`), started by workflow_dispatch on the overflow repository's main, named after this run and commit, and it
  called checks-heavy.yml with the very bytes of this commit's file (the run's referenced_workflows), with all 20 jobs of
  its share present. Anything else: fallback, those jobs run here.
- Nothing starts before the run's "quick" job passed, and a docs-only pull request has no heavy jobs (`tools/ci-scope.py`).
- `tools/test_ci_overflow.py` (run by the hosted "quick" job) fails when the two sides could differ, or when the two shares
  do not add up to every job exactly once.

## Who decides

| job | what it does |
|---|---|
| `route` | split or all-home (`route.py`); on split it starts the run with the secret OVERFLOW_DISPATCH_TOKEN |
| `overflow-wait` | waits for and proves the overflow run (`wait.py`); no start in 3 minutes, no proof, or any breakage: fallback |
| `heavy` | here: all 33 jobs, or the 13 of the home share |
| `fallback` | here: the 20 overflow jobs, when the overflow run cannot be used |
| `all-checks` | the required check (`decide.py`): the home jobs green, and the overflow share green there or in `fallback` |

Always home: forks and Dependabot (no secret), release pull requests (head release/...; they also run every check, whatever
changed), pull requests into any other branch, pushes other than main, the nightly run and runs by hand, a commit that changes
checks-heavy.yml (until it is on main), a stale dispatcher heartbeat, and while the overflow already runs 4 borrowed runs.

## The switch

Repository variable `CI_OVERFLOW` on WuberAddon/wuber (Settings > Secrets and variables > Actions > Variables):

- `off` (or no variable): everything runs on our own runners. The one switch back.
- `on` or `always`: split.

`CI_OVERFLOW_HEARTBEAT` is written about every 45 seconds by the dispatcher on the maintainer's PC (seconds since 1970). When
it was more than 2 minutes old as a run started, that run stays home. Optional: `CI_OVERFLOW_MAX_RUNS` (default 4),
`CI_OVERFLOW_START_MINUTES` (default 3).

## The garage gives way

The garage's scoring loop reads a small file written every minute by a watcher on the maintainer's PC: while Wuber work is
waiting or borrowing the organisation's runners, the garage starts no new scoring run (running ones finish) and looks again every minute. The
watcher also cancels an overflow run whose Wuber run already ended. Neither can change a check's result.
