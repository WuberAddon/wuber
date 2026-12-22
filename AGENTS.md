# AGENTS.md: working on Wuber

This file is for any coding tool or person starting work on this project. Read it first. It points to longer files instead of copying them.

## What the project is
Wuber is a World of Warcraft addon for WoW Forever (Interface 16001, Lua 5.1) that treats a Warlock summon like a ride: a rider sees which Warlocks are online, requests one with a click, and the driver summons and is paid in the trade window. There is no server; clients talk over a chat channel, whispers and addon messages. The addon is in `Wuber/{Core,Net,Theme,FX,UI,Drive}/`, a fake game and test suite are in `tests/`, check tools in `tools/`, and a separate in-game test addon in `lab/` (Wuber never mentions it).

## How work is organised
- **Issues are the work list.** Work only on an issue you were given.
- **One issue per branch and per pull request.** Branch names: `claude/<n>`, `author/<topic>` (n = the issue number). Commit messages start with `#<issue>`.
- **Work in your own git worktree**, not in the main checkout.
- Several contributors and tools may work in this repository at the same time, each on their own branch. GitHub (issues and pull requests) is the only shared place; nobody starts, drives or reads another contributor's tool.
- Read `ROLES.md` to see which role you play and its limits.
- A finding from a reviewer or another tool becomes a bug only after a failing test proves it.
- Before a pull request run the gate in "Testing gate" below (check.lua, the changed-file tests and the scrub check in one command).
- A pull request says what changed, the test that fails before and passes after, and anything not proven.
- Review rounds: only findings a player can hit in this release start a fix round; at most two rounds per pull request after the first review, then the maintainer decides merge-or-fix. Details: the workflow skill, section 4.

## Hard rules (never break these)
The full list is in `CODE-RULES.md`. The ones every session needs:
- **No personal data anywhere:** no secrets, keys, e-mail addresses, drive or home-folder paths, account ids, recordings or screenshots with names. Comments say "the author", never a name. Run the scrub check (below) before a pull request.
- **Never change words players see** without the maintainer's approval (label `needs-author`). Never shorten player-facing text to make it fit: make the frame fit, or leave the change open and ask.
- **Lua 5.1 only:** no `goto`, `//`, integer division or bit operators. Locals and upvalue limits: see `CODE-RULES.md` "Hard rules".
- **Secure and hardware-click rules:** chat, cast, `/target` and trade-accept only from a secure macro on a real click. No `SendChatMessage` from addon code. Secure frames only at PLAYER_LOGIN, never changed in combat. Addon messages at most 250 bytes, sent through the existing outboxes.
- **Forbidden calls:** `C_TradeInfo.SetTradeMoney` and everything in `tools/forbidden.lua` (the one list; see `CODE-RULES.md`). Wuber never puts gold in a trade.
- **Never Scale-animate a frame that holds text.**
- **No one-click payment claims.** Only `[Wuber]` drivers appear as drivers in the rider's list; sellers heard in public chat may be shown only in the separate "Heard in chat" block (off unless the player turns it on), never as drivers: never in `W.drivers`, on a map, in a count or in a ride record.
- **Founder status is locked** to EU-PvE and the creator list in `Core/Base.lua`. Do not loosen it.
- **Marketing wording** (price, "free"): see `CODE-RULES.md` "Hard rules".
- **Public names never change** (`W.*`, `UI.*`, `DR.*`, `D.*`, `T.*`, `FX.*`, `W.Map.*`, `WuberAPI.*`).
- **New files need a full game restart**; say so in the pull request. A new file in `Wuber/Wuber.toc` also needs: a nil-safe fallback for `/reload` with the old file list, its entry in `W.MissingParts` (`Wuber/UI/Commands.lua`), and a `docs/MODULE-GUIDE.md` entry.
- **Generated files** (`ARCHITECTURE.md`, seed and flight blocks) are regenerated only by the maintainer or lead after the last merge, never on a feature branch.

## Where things are
| What | Where |
|---|---|
| The addon | `Wuber/` (`Wuber.toc` is the load order) |
| Module map (generated) | `ARCHITECTURE.md`; hand-written intro `tools/architecture-intro.md` |
| Full rules for code, modules, commands and git | `CODE-RULES.md` |
| Roles | `ROLES.md` |
| Working method (build, test, fix round, release) | `.agents/skills/wow-addon-workflow/SKILL.md` |
| Tests and fake game | `tests/`, `tests/run.lua`, `tests/harness.lua` |
| Every limit on what Wuber sends to other players (checked by a test) | `docs/POLITE-SENDING.md` |
| Check tools | `tools/check.lua`, `tools/layout-check.lua`, `tools/quick-check.sh` |
| In-game test addon | `lab/` |
| Scrub check (no personal data) | `scrub-check.py`, `scrub-patterns.public.txt` |
| Lines no test protects (mutation run) | `tools/audit/README.md` |
| Every helper script (surface guard, click ratchet, PR summary, probe import, evidence report) | `tools/README.md` |

To find code: search `ARCHITECTURE.md` for the screen, event or `W.`/`UI.`/`DR.`/`D.` name, then read only that module's file and its test (its `Test:` line). The header block at the top of each file is its contract.

## Build and test
Use Lua 5.1, not LuaJIT (LuaJIT changes table order and random numbers, so tests differ). Run from the repository root or your worktree.
- After every change: `lua5.1 tools/check.lua` (about a second).
- While working: `lua5.1 tests/run.lua "<text>"` (only tests whose name contains the text).
- Tests covering some files: `lua5.1 tools/tests-for.lua [--run] <files>`.
- Speed: `lua5.1 tools/profile-tests.lua --screens` measures every screen change in the fake game (ms, KB, widgets made, SetPoint/SetText calls, OnUpdate left running; `--deep` names the functions, slow); budget tests are in `tests/speed/`.
- UI changes: `lua5.1 tools/layout-check.lua --screen <id>` must say 0 problems (one screen, while working). The whole layout check is left to the hosted checks.
- Full suite: the hosted checks run it on every pull request; run it locally only when the maintainer asks: `WUBER_LUA=lua5.1 bash tools/suite-par.sh .` (parallel shards; the default is the machine's core count, at most 16, and at most half while other suites run; 16 is only a default for fast PCs, `bash tools/suite-par.sh . 4` sets it). Serially on any machine: `lua5.1 tests/run.lua`.
- Several checkouts on one PC: set `WUBER_SUITE_LOCK` to one shared folder and up to `WUBER_SUITE_SLOTS` (default 3) full suites run at once and the rest wait in line there (stale after a dead pid or 60 minutes; after 45 minutes it runs anyway). A pass is cached by the git tree hash of the working tree plus the lua5.1 executable hash in `WUBER_SUITE_CACHE` (default `tests/out/cache`): the same code again prints "CACHE HIT: same code already passed" and exits 0; `--fresh` or `--force` runs it anyway, a failing run is never cached. Details: `tools/README.md`.
- Scrub check: `python scrub-check.py . --patterns scrub-patterns.public.txt` must print 0 hits.
- CI: the hosted checks run the FULL suite (48 shards on 12 runners), the layout check and the nine languages on every pull request, side by side with other pull requests. They are required to merge and are the proof. Locally there are two gates: a SMALL branch (docs, release text, `lab/`, a new test file in an existing `tests/` folder, tools that are not gate or CI machinery; `tools/pr-scope.lua` decides) runs only the scrub check; any other branch, a change under `Wuber/` too, runs the LIGHT gate (check.lua, the changed-file tests, scrub). If main goes red, fix it first, before anything else is merged. What a pull request runs depends on what it changes (`tools/ci-scope.py`): a docs-only one gets the quick jobs only, the layout check runs only when screens or words changed, and the heavy jobs start only after "quick" passed; push to main always runs everything.
- All the checks before a pull request in one command, one summary line: `bash tools/pr-checks.sh <worktree> [--private <patterns>]` (`--help`). It reads the branch's changes against `origin/main` (`tools/pr-scope.lua`) and picks SMALL (the scrub check only) or LIGHT (check.lua, only the tests for the changed files (in chunks side by side by the shard rules of `tools/cpu-friendly.sh`), scrub; no layout check, no languages pass, no whole suite). It runs at below-normal priority (`tools/cpu-friendly.sh`). The heavier runs still exist and only run when asked for: `--mode fast` (the older fast gate: coverage-map tests, layout check of the changed screens, languages pass), `--layout auto|full|quick`, `--mode full`, `--suite` (or `--full-suite`), `--wide` (16 shards), `--baseline`/`--record`, `--hosted`. `--plan` prints what would run and runs nothing; `--mode small` is refused (exit 2) on a branch that is not small.
- Before a pull request, all of the above in one command: `python tools/pr-ready.py --prefix claude/ --title "#<n> ..." --what ... --why ... --test ... --issue <n>` (checks, scrub, push of your branch, the pull request; `--dry-run` shows what it would do, `--help` for the rest). A long log in 10 lines: `python tools/log-digest.py tests/out/join.log`. More tools: `tools/README.md`.
- Bookkeeping gates (probe rows, API ledger rows, ratchets; `tools/gates.lua` lists them): when one fails because its rows are behind, run the command its message names (`bash tools/update-gates.sh <gate id>`) and read the diff. The local quick check runs such a gate only when a file it watches changed; the hosted checks run them all.
- A PR body block from the added lines (new API names with surface flags, forbidden names, direct test clicks): `lua5.1 tools/pr-summary.lua <base> <head>`.
- Regenerate the map after a header, TOC or size change: `lua5.1 tools/map.lua --write` (maintainer or lead only, after the last merge).

### Set up on Windows
- **Lua 5.1:** get the official Lua 5.1 binaries (lua.org, or LuaBinaries on SourceForge). Not LuaJIT: it changes table order and random numbers, so tests differ.
- **Point the tools at it:** put `lua5.1.exe` on your PATH, or set `WUBER_LUA` to its full path. The suite reads `WUBER_LUA`; the other commands use whatever you type, so call the same executable.
- **PowerShell example** (current session only):

      $env:WUBER_LUA = "<full path to lua5.1.exe>"
      & $env:WUBER_LUA tools/check.lua

- **`tools/suite-par.sh` needs Git Bash**, not the `bash` that PowerShell finds first (that is WSL's, which cannot see your Windows Lua). From PowerShell:

      & "$env:ProgramFiles\Git\bin\bash.exe" tools/suite-par.sh . 16

- **Shell rule:** never write long nested-quote PowerShell inside a bash command. Put it in a `.ps1` or `.py` file and run that.

## Testing gate
The heavy work runs on GitHub, not on the PC (the maintainer, 9 Dec 2026).
- Run `bash tools/pr-checks.sh .` in your worktree (add `--private <patterns file>` for the private scrub list). It picks the gate itself and says which on its first line.
- Every ordinary pull request (a change under `Wuber/` too) needs the LIGHT gate to PASS: check.lua, only the tests of the changed files and the older tests they reach (chunks side by side: at most 8, 4 beside another suite, 2 while the game runs; below-normal priority) and the scrub check, both lists. Aim: under 2 minutes. A small branch runs the scrub check only, plus the click ratchet when it adds a test.
- One local gate at a time on one PC.
- Never run `--wide`, `--suite`, the whole layout check or the languages pass locally unless the maintainer asks.
- The hosted checks (the full suite, the layout check at three screen sizes, the nine languages; the required check is `all-checks`) run on every pull request, prove the rest and are required to merge. When one fails, fix it and run only the failing test or screen locally. A red main is fixed first.
- Never pass `--mode`.
- A long branch collects pull requests before main (`tools/long-branches.txt`, now `claude/300-base`). A branch made from it is compared with it and its pull request goes into it: the tools find that out themselves (`tools/branch-base.sh`; `--base origin/claude/300-base` says it outright). The hosted checks then run the test files the change can touch and always the safety tests (`tools/affected/README.md`); the whole suite runs there every night. Everything else stays as above.
- Never take a line out of `tests/safety-tests.txt` or lower its number to make a check pass.
- Paste the summary line into the pull request description, as a line of its own: `pr-checks: mode=light ... => PASS ...` (a small change: `pr-checks: PASS (small change: scrub only)`).
- The hosted check `tools/pr-gate-check.py` reads that line (the older `fast gate` and `full gate` lines still count) and recomputes the scope from the changed files. A `small change` claim on a pull request that is not small fails. A pull request of docs or release text only can carry the label `no-gate`; Dependabot is skipped.

## Releases
- One branch per release: `release/<x.y.z>`, made from main. Every fix for that release goes on it as its own commit (no pull request per fix), each checked with the light gate only.
- When the branch is done: `bash tools/release.sh <x.y.z>` (PowerShell: `tools/release.ps1 <x.y.z>`). With no chat in the middle it sets the version and commits it FIRST, pushes once, opens or updates the one release pull request and waits for the hosted checks on that commit (`all-checks` green): they are the proof. Only then does it build the zip, its sha256, the release notes and the CurseForge texts from that exact commit. No local suite runs; `--local-wide` (only when the maintainer asks, or when GitHub is down) also runs the 16-shard wide gate beside the hosted checks. Any failure stops it with one plain line. It also stops while a review says `Verdict: hold` for that version (until the same file gets a line `Hold lifted: <why>`) or a pull request into the release branch is open. It never merges, tags or releases.
- After the maintainer's yes: `bash tools/release.sh <x.y.z> --ship` merges the release pull request (merge commit, never a bypass), checks that the merged main commit has exactly the tested tree, tags `v<x.y.z>` on that main commit and builds the zip from it. A zip is never built for players from a commit that is not on main. Details: `docs/RELEASING.md`.


## Everything public is for players only (the maintainer, 5 Dec 2026 06:20: "everything we post on discord must be customer facing, they shouldnt see stuff like that")
Every Discord post or edit (bot, webhook, release feed, pinned and welcome posts), GitHub release notes, the website and store page text is read by players. It must never contain: instructions meant for the maintainer ("Paste everything below the line", "Keep it in step with ..."), file names or paths, job, PR or commit numbers, branch names, gate or check lines, "Maintainer notes", internal tool or model names, or text cut off mid-list ("Fixed ..."). Before anything goes out, read the exact final text as a player who has never seen the repository would; if a line would puzzle them, cut it. Release texts keep the player part separate from the maintainer's notes, and only the player part is published (2.5.3's GitHub release and Discord post went out with the CurseForge paste header and a cut-off list). Automated posts get a test that fails on such text. If a bad post still goes out: edit it in place at once (no second post, no ping) and tell the maintainer. Verify every factual claim in player text (place, distance, condition, price, visibility) against the code, and cite `file:line` in the change file (outside the player text).

## Git
- Work on your own branch in your own worktree.
- One logical change per commit; check.lua and its tests green.
- **No pushes to main, no force pushes, no tags and no releases.** Those are the maintainer's. Releases (zip, CurseForge upload) are made by the maintainer; `tools/release.sh` prepares one without merging or tagging, and only its `--ship` step (run after the maintainer's yes) merges and tags.
- Merging into main happens through a pull request, after the checks pass and the maintainer approves.
- Generated files merge by themselves: `tests/fixtures/test-times.txt`, `tests/locale/fit_known.lua` and `tests/locale/fit_coverage.txt` have merge drivers (`tools/merge-drivers/README.md`; one-time `python tools/merge-drivers/setup.py` per clone). GitHub does not run them, so a pull request whose only clashes are in those files is made mergeable with `python tools/premerge.py <PR>` (merges the base in with the drivers on, regenerates, runs the fit and plan tests and the scrub check with both lists, pushes a merge commit to the branch; `--check` only reports). Never edit those files by hand to settle a clash, and never raise the coverage count.

## If you are asked to review a pull request
Change no file, push nothing, and post the review with `gh pr review <n> --comment --body "..."`. Never push main, tags or releases.

## What needs the maintainer
- Choosing the work.
- Any wording players see (`needs-author`), art, and decisions about behaviour.
- Anything run in the real game (see the workflow skill), uploads, releases, tags, rule changes.
- If you are stuck on a choice, write it into the issue or the pull request with a recommended answer and carry on with the rest.

## Decisions
- **Scroll of Liminal Passage (7 Dec 2026):** Mages still get no portals. Scroll of Liminal Passage (item 213548, spell 434752) is allowed in 2.6.1 as (a) driver protection, on by default, and (b) an opt-in Wuber-to-Wuber hop route behind `W.SCROLL_HOP_ON`.
