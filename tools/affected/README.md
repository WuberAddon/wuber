# Only the tests a change can touch

A pull request into a long branch (`tools/long-branches.txt`) runs the test files its change can touch, not all of them. Pull requests into `main` and into release branches, release branches themselves, forks, pushes, nightly runs and runs by hand run every test, as always.

The rule: **a test file is left out only when nothing it used on the day of the map is different now.** Any doubt means everything.

## How it knows

`tests/fixtures/affected-map.txt` says for every test file what it used when the map was made: the functions of the addon and the Lab that ran in it, the files it read or looked for in vain, the folders it listed, the helpers it names. Each comes with a hash of what it looked like. `select.lua` compares the hashes with the checkout. It asks git nothing, so an old map is still right: it only picks more.

The header of `select.lua` lists what makes a test file run, and what makes everything run. In short: a function that ran changed; a name given a value while a file loads changed and code that ran writes that name (also through other such names: `Mod.WAIT = K.WAIT` hands a change of `K.WAIT` on); a statement that acts at load changed (then every test file that loaded that file runs); a file, helper or folder it used changed; the test file is new or changed; it cannot be judged.

These run every time:

- the safety tests (`tests/safety-tests.txt`): summons, payments, messages between players. `tests/affected/safety_list_test.lua` fails when one is missing, "pending", or has fewer tests than the list says. `tests/run.lua` fails a listed test that checks nothing or prints SKIP, and `tools/safety-list-check.py` fails a pull request that takes a line away or lowers a number;
- test files that start another program, or had a failing test when the map was made.

## In the hosted checks

`tools/ci-shard.sh` asks `pick.sh`, which reads the pull request from the run's event file (so it works on both runner pools), takes the map of the **base** (a pull request cannot bring its own), and shares the picked tests over the same 72 shards. A shard that cannot fetch the base fails; it never guesses. All shards must choose the same tests: `agree.sh` compares them in `all-checks`.

The whole suite runs on the long branch every night (`.github/workflows/nightly-long-branch.yml`), and by hand:

    gh workflow run ci.yml --ref claude/300-base                      # the newest commit
    gh workflow run ci.yml --ref claude/300-base -f sha=<commit>      # one commit

## A new map

The nightly run makes one (artifact `affected-map` of its run). Put it into a pull request when the choice has grown wide, and after every change to the test machinery: until then everything runs, because the map no longer fits.

    gh run download <run> -n affected-map -D tests/fixtures

By hand with `-f record=true`, or here with `bash tools/affected/build-map.sh` (about four hours of one core, three processes).

## How much it saves

Less than one would hope, because nearly every test starts the whole addon. Of nine merged pull requests that still apply to 2.9.5 (undone one by one and judged with the whole map), four picked over 19,800 of the 20,000 seconds of tests: each changed code that runs at every login, such as the window frame or the places list. One ran everything, because undoing it took a safety test away. The others picked 46%, 66%, 82% and 89%. A change to one screen's own functions gains most. Smaller gains come from sharing only the picked tests out evenly.

## Trying it

    lua5.1 tools/affected/select.lua --why                          # what this checkout would run, and why
    lua5.1 tools/affected/select.lua --explain=ui/fold_test
    python tools/affected/replay.py --help                          # would it have missed a real red run?

`replay-results.txt` holds the last replay: 104 red runs of 103 pull requests. Of the failing tests that were green before the change, all but two would have run; those two are green when their files run alone.

## What it cannot see

- Code that reaches a new name without writing it: `W[a .. b]` in a function that does not name the table either. A walk (`pairs(T)`) and an index (`T[...]`) on the table itself are seen.
- A test that behaves differently because of the clock, the machine or an earlier test in the same process. A new test file moves the others to other shards, so it can turn a test red that only passed thanks to its old neighbours.

That is why the safety tests always run and the whole suite runs every night.
