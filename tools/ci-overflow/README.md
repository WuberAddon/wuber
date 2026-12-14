# CI overflow: the heavy checks on borrowed runners

WuberAddon's own runners run 40 jobs at once. One checks run needs 36, so a busy hour leaves pull requests waiting. When that
happens, a run's 33 heavy jobs (suite x18, layout x9, layout-extra, layout-languages x5) run on the runners of the
wuber-garage organisation instead, in the repository wuber-garage/wuber-overflow. Up to 100 jobs at once in total.

## The same checks on both sides

- The heavy jobs exist once: `.github/workflows/checks-heavy.yml`. `ci.yml`'s job `heavy` calls it here; the overflow
  repository's only workflow, `overflow.yml` (its source is `tools/ci-overflow/overflow.yml` in this repository), calls the
  same file of this repository. Same jobs, steps, Lua, fixtures, shard split and commit.
- `overflow-wait` trusts an overflow run only when it is the run of that overflow.yml (same text as this tree's copy,
  except the `@ref`), started by workflow_dispatch on the overflow repository's main, named after this run and commit,
  and it called checks-heavy.yml with the very bytes of this commit's file (the run's referenced_workflows), with all 33
  jobs present. Anything else: fallback, the jobs run here.
- The overflow starts only after the run's "quick" job passed, and never for a docs-only pull request (`tools/ci-scope.py`).
- `tools/test_ci_overflow.py` (run by the hosted "quick" job) fails when the two sides could differ: a heavy step back in
  ci.yml, different inputs, a different job count, checks-heavy.yml reading github.* instead of its inputs.

## Who decides

| job | what it does |
|---|---|
| `route` | home or overflow (`route.py`); on overflow it starts the run with the secret OVERFLOW_DISPATCH_TOKEN |
| `overflow-wait` | waits for and proves the overflow run (`wait.py`); no run in 8 minutes, or no proof: fallback |
| `heavy` | the heavy jobs here, when route said home or the overflow fell back |
| `all-checks` | the required check (`decide.py`): every job green here, or heavy skipped AND the proven overflow run green |

Always home: forks and Dependabot (no secret), release pull requests, pull requests into other branches, pushes other than
main, the nightly run and runs by hand, a commit that changes checks-heavy.yml (until it is on main), and while the
overflow already runs two borrowed runs.

## The switch

Repository variable `CI_OVERFLOW` on WuberAddon/wuber (Settings > Secrets and variables > Actions > Variables):

- `off` (or no variable): everything runs on our own runners, exactly as before. The one switch back.
- `on`: overflow only while our own runners are busy (another run queued, or no room for 33 more jobs).
- `always`: overflow whenever it can (for tests).

Optional: `CI_OVERFLOW_MAX_RUNS` (default 2 borrowed runs at once), `CI_HOME_SLOTS` (default 40),
`CI_OVERFLOW_START_MINUTES` (default 8).

## The garage gives way

The garage's scoring loop reads a small file written every minute by a watcher on the maintainer's PC: while Wuber borrows
the organisation's runners, the garage starts no new scoring run (running ones finish) and looks again every minute. The
watcher also cancels an overflow run whose Wuber run already ended. Neither can change a check's result.
