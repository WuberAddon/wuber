# Merge drivers for generated files

Pull requests kept clashing in files that are generated or are sorted lists, not in code: on 4 and 5 Dec 2026, 13 of the
25 merges of a base into a branch that git could not finish on its own clashed in one of these three, and 7 clashed in
nothing else (replayed with `git merge-tree` and the drivers on: those 7 merge cleanly, the other 6 keep only their
code, docs or language-file clashes). Each clash cost a fix job. A driver merges them the way the fix jobs did by hand.

| File | Driver | Rule |
|---|---|---|
| `tests/fixtures/test-times.txt` | `wuber-test-times` | Three-way by test name: a test either side added stays, a test either side removed (renamed, split) goes. The side that refreshed more times (a full run) gives the order and the times; a test only the other side has keeps that side's time. |
| `tests/locale/fit_known.lua` | `wuber-fit-known` | Per section and language, three-way by entry: an entry either side added stays, an entry either side took off stays off (the list only shrinks). Comments go with the entry after them. Then `tools/premerge.py` runs the languages pass on the merged tree, takes off what now fits and rekeys lines that moved. |
| `tests/locale/fit_coverage.txt` | `wuber-fit-coverage` | "drawn" keys three-way, byte-sorted as the test writes them; the `count` ratchet is the base plus each side's own rise (each allowed in its own pull request), a fall counted once (both lowered: the lower): never above what the two sides allowed together, so a merge adds no allowance of its own. Then `tools/premerge.py` lowers it to what the test counts, or recollects the drawn keys with its own tool when the merged tree fails the ratchet. |

Not covered, still a person (or a fix job): code, docs and the language files; `tests/lib/files.lua` and other Lua lists
(a union leaves two closing braces); `tests/fixtures/alpha-known.txt` (its two clashes changed the format on one side).

## How it fits together

- `.gitattributes` names the driver for each file. git reads the driver's command only from git config, never from the
  repository, and reads attributes from the branch being merged (an older branch has no merge= lines and no driver
  scripts). So each clone runs `python tools/merge-drivers/setup.py` once: it copies the drivers into its git folder,
  writes the config and the same merge= lines into `info/attributes`, so every worktree and every branch, old or new,
  gets them (`--check` says whether it is done; rerun it after a driver changes). `tools/premerge.py` runs it itself.
- git calls `sh '<git dir>/wuber-merge-drivers/run.sh' <kind> %O %A %B %L %P`, which runs `merge_driver.py` (Python 3.8+, standard
  library). Fail safe: when Python is missing or the driver cannot read a side, run.sh leaves an ordinary conflict with
  markers, exactly what git does without a driver.
- GitHub merges on its own servers and never runs these drivers, so a pull request still shows CONFLICTING there.
  `python tools/premerge.py <PR>` merges the base into the branch locally with the drivers on, regenerates, runs the
  relevant tests and the scrub check, and pushes the merge commit to the branch (no rebase, no force-push).
  `--check` only says whether the drivers would settle every clash.
- Tests: `python tests/tools/merge_drivers_test.py`, on the real clashes of 5 Dec 2026 recorded in
  `tests/tools/merge_drivers_data/` and on a throwaway repository for the git wiring.
