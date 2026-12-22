# Working on version 3 side by side

This counts only for branches named `claude/300-...` and pull requests into `claude/300-base`. Nothing here changes anything for `main`.

## For a builder

- **Your branch name says your part**: `claude/300-<part>` or `claude/300-<part>-<what>`. The parts and their files are in `owners.txt`. Work
  that stands on `claude/300-base` under another kind of name is refused.
  Whose file is it? `python tools/v3/owners.py who Wuber/UI/Bird.lua`
- **Change only your part's files.** Check at any time (a second or two, committed or not): `python tools/v3/owners.py check`.
  `tools/pr-checks.sh` and the hosted checks run it too, and it names the owner. You need a change in another part's file: ask its
  owner, or ask the joiner to lend you the file (a line under `loans`; while it is lent only you may change it).
- **New tests go into `tests/v3_<part>/<name>_test.lua`.** They are found without a line in `tests/run.lua`. Your gallery screens:
  `tests/gallery/screens/<part>.lua` and `<part>_<name>.lua`.
  Only there: not in a folder inside it, and not under another kind of name. The check refuses a test that would never run.
- **An old test that your new screen makes wrong**: change the case where it is, any part may. To take tests away, your part must be one the
  test looks at, and you say why in `tests/v3_<part>/retired.txt` (leave the lists in `tests/run.lua` alone):

      tests/ui/bug_test.lua  tests/v3_commands/bug_test.lua catches the same
      fewer tests/ui/both_test.lua  the two cases about my page went, the rest stays

  The first line is for a file you delete: only one that looks at no other part. The second is for cases you take out of a file that looks at
  other parts too. A test that does not look at your part, or of which nobody can tell, keeps all its cases: ask the safety builder, or the
  joiner to lend you the file. Which ones are yours alone:
  `python tools/v3/owners.py reach <part>`. (It goes by the text: the modules, files and API names a test mentions. The window, the kit and the
  like do not count, see `shared` in `owners.txt`.)
- **A new row in `tools/globals-baseline.txt`, `tests/net/driver-readers.txt` or `tests/click-ratchet.txt`** lets something through that a test
  would stop. The check and the join print it. In `driver-readers.txt` the third column says what the new reader does with a told row.
- **Words**: add them to the nine files in `Wuber/Locales/` as always. They are merged word by word, so two parts may add words in the
  same spot. Only one word with two different translations is a clash.
- **Do not commit** `ARCHITECTURE.md` or `docs/localisation/KEYS.md`: a tool writes them, on the base.
- **Take the base in** with `python tools/v3/join.py sync`, not `git merge`: plain git clashes in the language files.

| Files everybody changes | What happens |
|---|---|
| `Wuber/Locales/*.lua` | merged word by word |
| `tests/click-ratchet.txt`, `tests/net/driver-readers.txt`, `tools/globals-baseline.txt`, `tests/fixtures/test-times.txt`, `tests/locale/fit_*` | merged line by line, each line by its own name |
| `tests/layout/allow.lua`, `allow_languages.lua` | merged row by row; a row that takes two lines is not known to it and may clash |
| `tests/run.lua` | nobody but the joiner: new tests are found, old ones are retired in your own list |
| `Wuber/Wuber.toc` and the lists of files | one owner, foundation |
| `ARCHITECTURE.md`, `docs/localisation/KEYS.md` | written by a tool on the base |

A pull request page on GitHub does not know these ways of merging and may show a conflict that is none. After `sync` it is gone.

## For the joiner

    python tools/v3/join.py join claude/300-trips

ends with one line, `JOIN: YES: ...` (exit 0), `JOIN: NO: ...` (exit 1) or `JOIN: NO (not tried): ...` (exit 2: a wrong name, a base with
uncommitted changes). It works in a worktree of its own, `<repository>-wt/v3-join-tool`. `claude/300-base` moves only after a yes, and nothing
is ever pushed. One join runs at a time.

It asks: may the branch change these files (by the base's list, never the branch's)? Does it merge? Can every shared list still be
read? Is anything in it that may not be public?
Do the tests pass on the merged tree: those the quick check finds for the change, all of `tests/v3_<part>/`, the part's `proof` tests, the
safety tests when the addon changed, and those the map of affected tests names, when there is one? A failing test that fails without the
branch too is named as such: then the base is red, and that comes first.

- **Read the `note` lines**: every old test that changed, with its number of tests before and after (as the test runner counts them), and every
  new row in a list that lets something through.
- **First the list of safety tests**: as long as `tests/safety-tests.txt` is not on the base, only the joiner's branches and the one that brings
  it go in. `owners.py self` says so too.
- **Several finished branches in one**: a branch `claude/300-join-<n>`. The tests and the proof of every part whose files it changes run.
- **Test machinery changed** (`tests/run.lua`, `tests/lib/`, `Wuber.toc`, the check tools), or a file under `tests/` that no test names: every
  test can be affected. Let the hosted checks run them all, then `--suite-green "<which run>"`; the words go into the commit.
- **What it does not run**: the layout check, and older tests far away from the change when they would take more than 10 minutes (the last
  line then says how many files). Start the hosted checks on `claude/300-base` for those.
- **How long**: seconds for a "no" from the rules, about a minute when the merged tree is the reason; on a busy PC with 2 test processes 1 to 3 minutes for one file and about 15 when words
  changed (the language tests of all nine languages). `--jobs 6` on a quiet PC.
- **Slots**: only the branch named behind `turn` may change them. The join ends its turn; write the next name yourself.
- **Loans** end with the join as well, also when a branch comes in as part of another one. A file may be lent to two branches; the second
  settles what clashes. A pull request merged on GitHub ends no loan: take its lines out by hand.
- **Main into version 3**: a branch `claude/300-joiner-main`, there `join.py sync --from origin/main`, then join it.
- **`join.py generated`** on `claude/300-base` writes the generated files new.
- **The list** changes only in a branch `claude/300-joiner-...`. `python tools/v3/owners.py self` checks it. The branch name is taken at its
  word: the check keeps honest builders apart, it does not stop somebody who gives a branch the joiner's name.

## Files

`owners.txt` the list, `owners.py` the check, `merge_lists.py` the merging of lists, `join.py` the joiner's tool, `rehearsal.py` a try-out of
all of it on made-up branches in a clone. Tests: `python tests/tools/v3_owners_test.py`, `python tests/tools/v3_join_test.py`,
`lua5.1 tests/run.lua --files=v3_joiner/retired_test`.
