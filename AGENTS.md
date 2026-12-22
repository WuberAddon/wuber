# AGENTS.md: working on Wuber

For any coding tool or person working on this project. Read it first, then:
- before you touch code: `CODE-RULES.md`;
- before you build, fix, test, review or push: `.agents/skills/wow-addon-workflow/SKILL.md`;
- your role and its limits: `ROLES.md`.

## What the project is
Wuber is a World of Warcraft addon for WoW Forever (Interface 16001, Lua 5.1) that treats a Warlock summon like a ride: a rider sees which Warlocks are online, requests one with a click, and the driver summons and is paid in the trade window. There is no server; clients talk over a chat channel, whispers and addon messages.

## How work is organised
- **Issues are the work list.** Work only on an issue you were given.
- **One issue per branch and per pull request** (release branches: see "Releases"). Branch names: `claude/<n>`, `author/<topic>` (n = the issue number).
- **Work in your own git worktree**, not in the main checkout.
- Several contributors and tools may work here at the same time, each on their own branch. GitHub (issues and pull requests) is the only shared place; nobody waits for, starts, drives or reads another contributor's tool.
- A finding from a reviewer or another tool becomes a bug only after a failing test proves it.
- A pull request says what changed, the test that fails before and passes after, and anything not proven.
- **Dependent work.** Build nothing on a draft pull request until that draft's own measurement is written in it. The session that opens a pull request keeps it until the hosted checks are green and its review is OK, fixing its own red checks and review points (at most two rounds). A new fix session is only for a builder that has ended, or for a round the maintainer adds.
- Which findings start a fix round, and how many rounds: the workflow skill, section 4.

## Hard rules (never break these)
`CODE-RULES.md` adds the rules for writing code. These hold for every session:
- **No personal data anywhere:** no names, secrets, keys, e-mail addresses, drive or home-folder paths, account ids, recordings or screenshots with names. Comments say "the author", never a name.
- **Never change words players see** without the maintainer's approval (label `needs-author`). Never shorten player-facing text to make it fit: make the frame fit, or leave the change open and ask.
- **Secure and hardware-click rules:** chat, cast, `/target` and trade-accept happen only from a secure macro on a real click (`UI.Secure`, `Drive.Button`). No `SendChatMessage` from addon code. Secure frames are created at PLAYER_LOGIN only and are never shown, hidden, moved or changed in combat.
- **Addon messages** are at most 250 bytes (the game's limit is 255) and go through the existing outboxes, because the game allows each prefix only 10 messages plus 1 a second.
- **Forbidden calls:** `C_TradeInfo.SetTradeMoney` and everything in `tools/forbidden.lua`, the one list. Wuber never puts gold in a trade; the player does.
- **No one-click payment claims.** Never word or design anything as if one click pays: the trade needs the players' own steps, and Wuber only says what to type.
- **Only `[Wuber]` drivers appear as drivers** in the rider's list. A line tagged `[Wuber]` is another driver's advert, never a buyer. Sellers heard in public chat may be shown only in the separate "Heard in chat" block (off unless the player turns it on), never as drivers: never in `W.drivers`, on a map, in a count or in a ride record.
- **Founder status is locked** to EU-PvE and `W.CREATOR` (`Core/Base.lua`: `W.FOUNDER_RULESET`, `W.IsCreator`). Do not loosen it or add another way to become a founder.
- **Mages get only Wuber Eats deliveries:** no Mage portals and no coupons for anything Mage; ride coupons are for Warlock summons only. The Scroll of Liminal Passage (item 213548, spell 434752) is allowed only as (a) driver protection, on by default, and (b) an opt-in Wuber-to-Wuber hop route behind `W.SCROLL_HOP_ON` (off); neither lets a Mage sell portals.
- **Public names never change** (`W.*`, `UI.*`, `DR.*`, `D.*`, `T.*`, `FX.*`, `W.Map.*`, `WuberAPI.*`): they keep name and behaviour even if you move the code.
- **New files need a full game restart** (a `/reload` does not find them); say so in the pull request. The other steps for a new file: `CODE-RULES.md`, "Add a new module".
- **Generated files** (`ARCHITECTURE.md`, the seed and flight blocks) are regenerated only by the maintainer or lead after the last merge, never on a feature branch.

## Where things are
| What | Where |
|---|---|
| The addon | `Wuber/{Core,Net,Theme,FX,UI,Drive}/` (`Wuber/Wuber.toc` is the load order) |
| Module map (generated) | `ARCHITECTURE.md`; hand-written intro `tools/architecture-intro.md` |
| Adding a feature (one folder, `Wuber/Features/<Name>/`) | `docs/FEATURES.md` |
| Tests and fake game | `tests/`, `tests/run.lua`, `tests/harness.lua`; the fake game: `tests/README.md` (when to run what: only "Testing gate" below) |
| Every limit on what Wuber sends to other players (checked by a test) | `docs/POLITE-SENDING.md` |
| Every helper script and its options | `tools/README.md` |
| In-game test addon (Wuber never mentions it) | `lab/` |
| Release steps | `docs/RELEASING.md` |
| Lines no test protects (mutation run) | `tools/audit/README.md` |
| Version 3 (branches `claude/300-...`): who owns which file, new and old tests, joining | `tools/v3/README.md` |

To find code: search `ARCHITECTURE.md` for the screen, event or `W.`/`UI.`/`DR.`/`D.` name, then read only that module's file and its test (its `Test:` line).

## Build and test
Use Lua 5.1, not LuaJIT (it changes table order and random numbers, so tests differ). Run from the root of your worktree.
- After every change: `lua5.1 tools/check.lua` (about a second).
- While working: `lua5.1 tests/run.lua "<text>"` (only tests whose name contains the text), or `lua5.1 tools/tests-for.lua [--run] <files>` (the tests that cover those files).
- UI changes: `lua5.1 tools/layout-check.lua --screen <id>` must say 0 problems (one screen).
- Scrub check: `python scrub-check.py . --patterns scrub-patterns.public.txt`, and again with the private list if you have it, must print 0 hits.
- A bookkeeping gate that fails because its rows are behind: run the command its message names (`bash tools/update-gates.sh <gate id>`) and read the diff.

### Set up on Windows
- **Lua 5.1:** get the official binaries (lua.org, or LuaBinaries on SourceForge). Put `lua5.1.exe` on your PATH, or set `WUBER_LUA` to its full path and call that same file (PowerShell: `& $env:WUBER_LUA tools/check.lua`).
- **The `.sh` tools need Git Bash**, not the `bash` PowerShell finds first (WSL's, which cannot see your Windows Lua): `& "$env:ProgramFiles\Git\bin\bash.exe" tools/pr-checks.sh .`
- **Shell rule:** never write long nested-quote PowerShell inside a bash command. Put it in a `.ps1` or `.py` file and run that.

## Testing gate
The heavy work runs on GitHub, not on your PC. This holds for every contributor and tool.
- **Before a pull request** run `bash tools/pr-checks.sh .` in your worktree (`--private <patterns file>` adds the private scrub list). It picks the gate itself and says which on its first line. Never pass `--mode`.
- **LIGHT gate**, for every ordinary pull request, a change under `Wuber/` too: check.lua, only the tests the changed files reach, and the scrub check with both lists. It must PASS. Aim: under 2 minutes.
- **SMALL change** (docs, release text, `lab/`, a new test file in an existing `tests/` folder, tools that are not gate or CI machinery; `tools/pr-scope.lua` decides): the scrub check only, plus the click ratchet when it adds a test. This file, `CLAUDE.md`, `GEMINI.md` and `CONTRIBUTING.md` are not small.
- **One local gate at a time** on one PC.
- **Never run the full suite (`--suite`, `--wide`, `tools/suite-par.sh`), the whole layout check or the languages pass locally unless the maintainer asks.**
- **The hosted checks are the proof** and are required to merge (`all-checks`): the full suite, the layout check at three screen sizes and the nine languages, as far as the change needs them. When one fails, fix it and run only the failing test or screen locally. A red main is fixed first, before anything else is merged.
- **A long branch** collects pull requests before main (`tools/long-branches.txt`, now `claude/300-base`). A branch made from it is compared with it and its pull request goes into it; the tools find that out themselves. The hosted checks then run the test files the change can touch and always the safety tests (`tools/affected/README.md`).
- **Never take a line out of `tests/safety-tests.txt`** or lower its number to make a check pass: `tools/safety-list-check.py` fails for it, here and hosted, unless the maintainer put the label `fewer-safety-tests` on the pull request.
- **Paste the summary line** into the pull request description, as a line of its own: `pr-checks: mode=light ... => PASS ...` or `pr-checks: PASS (small change: scrub only)`. Never open a pull request with a `FAIL` line or blame `main` in it: fix it or wait.
- `tools/pr-gate-check.py` (hosted) reads that line and recomputes the scope; a false `small change` claim fails. A release pull request carries the `release-gate:` line that `tools/release.sh` writes. A pull request of docs or release text only can carry the label `no-gate`; Dependabot is skipped.

## Releases
- One branch per release, `release/<x.y.z>`, made from main. Every fix for it is its own commit there (no pull request per fix), checked with the light gate only.
- When the branch is done: `bash tools/release.sh <x.y.z>` (PowerShell: `tools/release.ps1`). It commits the version first, pushes once, opens the release pull request, waits for the hosted checks on that commit (the proof), and only then builds the zip and texts from it. It stops on any failure, a review that says `Verdict: hold`, or an open pull request into the branch. `--local-wide` only when the maintainer asks or GitHub is down. It never merges, tags or releases.
- **Preview yes first.** A release plan lists every change to looks or words and the steps that wait on it. Ask for the maintainer's yes before the first of those steps is built; until then build only what does not need it. Ask for the next release's preview while this one is in its release test.
- Only after the maintainer's yes: `bash tools/release.sh <x.y.z> --ship` merges with a merge commit (never a bypass), checks that main has exactly the tested tree, tags it and builds the zip from it. Players never get a zip built from a commit that is not on main.
- The other steps: `docs/RELEASING.md` and the workflow skill, section 6.

## Everything public is for players only
Players read every Discord post or edit (bot, webhook, release feed, pinned and welcome posts), the GitHub release notes, the website and the store page.
- Never in that text: instructions meant for the maintainer ("Paste everything below the line", "Keep it in step with ..."), file names or paths, job, PR or commit numbers, branch names, gate or check lines, "Maintainer notes", internal tool or model names, or text cut off mid-list ("Fixed ...").
- Before anything goes out, read the exact final text as a player who has never seen the repository would. If a line would puzzle them, cut it.
- Release texts keep the player part separate from the maintainer's notes, and only the player part is published.
- Verify every factual claim (place, distance, condition, price, visibility) against the code, and cite `file:line` in the change file, outside the player text.
- Automated posts get a test that fails on such text.
- If a bad post still goes out: edit it in place at once (no second post, no ping) and tell the maintainer.

## Git
- Commit messages start with `#<issue>`. One logical change per commit, with check.lua and its tests green.
- **No pushes to main, no force pushes, no tags and no releases.** Those are the maintainer's.
- Merging into main happens through a pull request, after the checks pass and the maintainer approves.
- A clash only in `tests/fixtures/test-times.txt`, `tests/locale/fit_known.lua` or `tests/locale/fit_coverage.txt`: run `python tools/premerge.py <PR>` (`tools/merge-drivers/README.md`). Never edit them by hand to settle a clash, and never raise the coverage count.

## If you are asked to review a pull request
Change no file, push nothing, and post the review with `gh pr review <n> --comment --body "..."`.

## What needs the maintainer
- Choosing the work, and rule changes.
- Any wording players see (`needs-author`), art, and decisions about behaviour.
- Anything run in the real game, uploads, releases, tags, and anything public (Discord posts and edits, the website, the store page).
- If you are stuck on a choice, write it into the issue or the pull request with a recommended answer and carry on with the rest.
