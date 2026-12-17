---
name: "wow-addon-workflow"
description: "Read before building, fixing, testing or reviewing the Wuber addon (or any WoW Forever addon): the build/test/check commands, how a fix round is run by roles, how to prove a bug with a failing test, what only the real game can show, and the release steps that belong to the maintainer."
---

# WoW addon workflow (learned building Wuber)

Roles are named, not tools: lead, builder, test runner, reviewer. See ROLES.md. Rules for code are in CODE-RULES.md; this file is the method.

## 0. Before touching the addon
- Read AGENTS.md (CLAUDE.md is only a pointer to it) and CODE-RULES.md.
- Work on an issue you were given, on your own branch (`claude/<n>`, `author/<topic>`) in your own git worktree.
- Never push to main, tag or release; never upload; never put personal data in the repository.
- Never shorten or reword player-facing text to make it fit; wording changes need the maintainer (label `needs-author`).
- WoW Forever: Interface 16001, **Lua 5.1** client. The author may run several game windows on separate accounts (separate SavedVariables) at the same time, so anything automatic must not fire once per window.

## 1. Build, test, check
- Lua 5.1 only. LuaJIT is not a substitute (different table order and random numbers).
- After every change: `lua5.1 tools/check.lua`.
- While working: `lua5.1 tests/run.lua "<text>"`; `lua5.1 tools/tests-for.lua [--run] <files>` finds the tests for changed files.
- UI changes: `lua5.1 tools/layout-check.lua --screen <id>` (0 problems, one screen while working); the whole layout check runs on GitHub.
- The whole suite runs on GitHub on every pull request, the release commit included. Run it locally only when the maintainer asks (`WUBER_LUA=lua5.1 bash tools/suite-par.sh . 16`; a final count only counts on a fresh clone of the final commit).
- Scrub check: `python scrub-check.py . --patterns scrub-patterns.public.txt` (and private patterns) must print 0 hits.
- **CI:** Run the gate in "Testing gate" below before opening a pull request. The hosted checks run the full suite and the layout check on every pull request and must be green before merge. Keep hosted CI fast (~4–5 min) by sharding/rebalancing straggler jobs (`suite`, `layout-languages`) within GitHub's concurrent runner limit (20 Free, 40 Pro, 60 Team) without dropping test or layout coverage. If main goes red, fix it first, before anything else is merged.

### Testing gate (the same rule as AGENTS.md)
The heavy work runs on GitHub, not on the PC (the maintainer, 9 Dec 2026). This holds for every contributor and tool.
- Run `bash tools/pr-checks.sh .` in your worktree. It picks the gate itself and says which on its first line.
- Every ordinary pull request, a change under `Wuber/` too, needs the LIGHT gate to PASS: `lua5.1 tools/check.lua`, only the tests of the changed files (chunks side by side: at most 8, 4 beside another suite, 2 while the game runs; below-normal priority), and public+private scrub. A small change runs scrub only.
- **One local gate at a time, never two**, in light mode; let the hosted checks prove the rest (full suite, layout, all 9 languages).
- **Never run `--wide` or `--suite` locally unless the maintainer asks**; nor the whole suite, the whole layout check or the languages pass by hand.
- Never pass `--mode`.
- Paste the summary line into the pull request description, as a line of its own: `pr-checks: mode=light ... => PASS ...` or `pr-checks: PASS (small change: scrub only)`.
- The hosted check `tools/pr-gate-check.py` reads it (the older fast and full gate lines still count). A release pull request (`release/<x.y.z>`) carries `release-gate:` lines written by `tools/release.sh`. A pull request of docs or release text only can carry the label `no-gate`; Dependabot is skipped.
- The description is read when the check runs: never close/reopen a pull request or re-run jobs on an old merge commit—say on the board that a retest is needed so Claude's retest tool runs it one pull request at a time.

### CI habits and PR pacing (before pushing)
- **Sync and check first:** Run `git fetch origin && git merge origin/main` (no rebase, no force) and `lua5.1 tools/check.lua` (syntax, globals, module line warnings). If `main` itself fails `check.lua`, do NOT push; say so on the board and wait.
- **One push when green:** Push a pull request branch once, after its local gate passes. Do not push again while that pull request's GitHub run is still in progress unless the run already failed; batch follow-up fixes into one push.
- **Real PASS gate line only:** Put the real light-gate line `pr-checks: mode=light ... => PASS ...` in the pull request body. Never open a pull request with a `FAIL` line or blame `main` in it: fix it or wait.
- **No close/reopen or manual re-runs:** Never close/reopen pull requests to re-test, and never re-run jobs on an old merge commit. Say on the board that a retest is needed; Claude's retest tool handles it one pull request at a time.
- **Space swarm PRs:** Open at most one new pull request every 5 minutes, and keep at most 4 open `google` pull requests waiting for checks at once; the rest wait as pushed branches until one finishes.
- **Lane scoping:** Prefer one pull request per lane; docs-only and report-only lanes may share one pull request.
- **Keep docs and report PRs pure:** Docs-only pull requests (only `docs/**`, `*.md` outside `Wuber/` and `lab/`, `.agents/**`, `GEMINI.md`) run the quick checks only, in minutes instead of a 37-job run. Never mix a test, tool, or addon file into a docs pull request; put tests in their own pull request.
- **Quick gates the suite; avoid unrelated UI/Locale edits:** GitHub runs the heavy suite only after quick checks pass, and the 9 layout jobs only when screens or words changed. Run `lua5.1 tools/check.lua` and your changed tests locally before every push (a red quick check stops the whole run), and do not touch UI, Theme, Locales, or layout files in a pull request that does not need them (it turns the layout jobs on).
- **Check runner load before a batch:** Run `gh api repos/WuberAddon/wuber/actions/runs?status=queued --jq .total_count`; above 6 queued runs, hold non-urgent pushes.
- **2,000-line limit is a warning only:** Since 14 Dec 2026 (the maintainer: "its an arbitrary limit"), the 2,000-line module limit is a WARNING only. Never split, squeeze, or delete comments just to fit it, and never blame it in a pull request body.

## 2. Addon hard rules
- Lua 5.1 only; at most 200 locals per function/chunk (aim for 170 or fewer), at most 60 upvalues.
- **2,000-line module limit is a warning only** (since 14 Dec 2026; the maintainer: "its an arbitrary limit"): never split, squeeze, or delete comments just to fit it, and never blame it in a pull request body.
- Never Scale-animate a frame holding text (alpha, translation, size only).
- Protected actions (chat, cast, target, trade accept, invites) only from a secure button on a real hardware click. Secure frames are created at login, never shown, moved or changed in combat. Never `C_TradeInfo.SetTradeMoney`.
- Hook with `hooksecurefunc` / `HookScript`; never replace Blizzard globals; do not insert into shared Blizzard tables or dropdowns (taint).
- Addon messages at most 250 bytes through one throttled outbox; trust only the event's sender, never a name in the payload.
- Handlers run under pcall. New files need a full game restart; a /reload is enough otherwise (say which in the pull request).
- Forbidden in this client (not just protected; any call pops "blocked from an action only available to the Blizzard UI"): registering COMBAT_LOG_EVENT_UNFILTERED, CombatLogGetCurrentEventInfo, C_Club.SendCharacterInvitation, RegisterAllEvents. The list is `tools/forbidden.lua`; add new ones there.
- **Mages get only Wuber Eats deliveries, nothing else, ever:** No Mage portals, no coupons for anything Mage. Ride coupons exist for Warlock summons only.
- **Scroll of Liminal Passage (7 Dec 2026):** Mages still get no portals. Scroll of Liminal Passage is allowed in 2.6.1 as (a) driver protection, on by default, and (b) an opt-in Wuber-to-Wuber hop route behind a switch.

## 2b. Safe parallelism and wave speedups
- Before starting any multi-step job or wave, check file lists for safe parallelism: run disjoint `Wuber/` modules in parallel; build the code + tests phase of locale-colliding steps without touching `Wuber/Locales/*.lua`, then add the 9 languages and open the pull request once `Wuber/Locales/` is free; start read-only previews and Lab probes early.
- Keep a single `Wuber/Locales/` writer at a time, never have two Lua writers on the same files, and keep at most 4 open `google` pull requests waiting for checks at once.
- Space swarm pull requests: open at most one new pull request every 5 minutes (the rest wait as pushed branches until one finishes), and prefer one pull request per lane (docs-only and report-only lanes may share one pull request).
- Check runner load before pushing a batch (`gh api repos/WuberAddon/wuber/actions/runs?status=queued --jq .total_count`); above 6 queued runs, hold non-urgent pushes.
- **Swarm models:** Every swarm member runs **Gemini 4 Neon** at **MEDIUM** effort; use Carbon only when the maintainer names it for one job.

## 3. Offline testing: the fake game
- `tests/harness.lua` is a Lua 5.1 fake of the WoW API (frames, regions, units, a manual clock, events, addon messages, chat, trades, saved variables) that runs every module headless. It raises on forbidden calls like the client does; a test that leaves a violation fails, even inside pcall.
- **Every fix gets a test that fails before and passes after.** Test both sides of every yes/no check. A secure-frame test clicks the named secure button (as the player would), never the plain frame under it. A missing helper is an error, never a silent fallback. Use two-window scenarios for anything networked or multibox-related.
- **Prove a bug first.** A finding (from a reviewer, a tool or a player) becomes a bug only when a test that fails on today's code shows it. Write and run the proof test before touching the addon code, and keep the test with the fix. A test must assert the promise, not the symptom.
- Layout: `tools/layout-check.lua` checks every screen for clipped rows, unintended "..." and buttons covered by another frame. Look at the result before calling a UI change done.
- **The fake game is a guess.** A feature can pass every offline test and fail in the first minute in the real game (a back arrow and a drag fix once passed every test and failed in game). Never call a UI fix done before the maintainer has seen it work in game.

## 4. A fix round, by role
1. **Lead** reads the issue(s), splits the work into groups of about 10 minutes each (one bug, or several small bugs in the same file; no two groups on the same addon file), writes down for each group its files and its tests, and states the hard rules once. A change to a shared helper or the fake game is an early group, merged first.
2. **Builder** takes one group in its own worktree: proof test first (fails), then the fix (passes), `tools/check.lua` and the group's tests green before hand-back. Never use `git stash` in a worktree: the stash is shared by all worktrees. The lead takes a group itself only after the builder failed once, or when the triage wrote down why it is hard.
3. **Test runner** runs the checks the moment a group reports (check.lua, the group's tests), and at the end the light gate, one at a time at below-normal priority (`check.lua`, scrub, changed-file tests only), before the pull request is opened (the hosted checks run the full suite, 9 languages, and layout check on every pull request). It reports only the short result (pass/fail counts, the failing test and its key assertion) and never designs a fix.
4. **Reviewer**, someone who did not build the change, reads the diff (code, screens, a new-player read, security) and lists findings, each marked "proven" (with the failing test) or "not proven / to prove it:". Nobody marks their own homework.
5. **Lead** judges real failures, merges group by group with a quick check after each merge, then the finish: the light gate locally before the pull request (the hosted checks run the full suite and layout check on every pull request; if main goes red, fixing it comes first, before anything else is merged), the regenerated map if headers changed, and a short summary (what changed, what is proven, what is not).
Keep the whole round short: about 20 to 45 minutes, not hours.
- **When a round is worth it.** Sort each finding: *fix now* (a red hosted check, or something a player can hit in this release with the switches as shipped), *later* (behind a switch that is off in this release, a missing piece for a later release, style), or *not a bug* (say why). Only *fix now* items start a round. *Later* items go under `## Later` in the pull request body and into the next release's plan. At most two fix rounds per pull request after its first review; then the maintainer decides: merge with the later list, or one more round. A finding an earlier review already raised is not new.
- **Dependent work (12 Dec 2026):** nothing is built on a draft pull request until that draft's own measurement is written in it. The builder keeps its pull request until the hosted checks are green and the review is OK, fixing its own red checks and review points; the review is still done by someone else.
- **Every fix round:** done by the session that built the branch; a fresh session with only the findings and the branch only when the builder has ended, or for a round the maintainer adds. Proof test first; grep every helper you call; test both sides of every yes/no; click the real secure button in secure-frame tests; the narrow tests while fixing; the gate once at the end of the round.

## 5. In-game proof (lab/ and the maintainer)
- `lab/` is a separate dev-only addon (the main addon never mentions it): login checks, a guided test run with Yes/No prompts only where a human must judge, a passive mode that checks real play, and a photo tour of every screen with demo data (never sent, never saved).
- Only the maintainer runs it in the real game. Give a short numbered list of only the steps that are needed this time, each with the question that tests the fix it is there for. After the run the maintainer logs out and reports; read the saved variables and screenshots for the result.
- Anything automatic (auto-whispers, sync) must not fire once per game window: only one window acts per target, and cooldowns persist in SavedVariables so a /reload does not reset them. Sync only between windows the player marks as their own accounts.

## 6. Versions and release (the maintainer's)
- Internal builds use a "-dev" version when the addon announces versions to others; the real number is set only in the build that goes to players. Never reuse a released number.
- **Preview yes first (12 Dec 2026):** the release plan lists up front every yes-point for a change to looks or words and the steps that wait on it. The yes is asked before the first of those steps is built; until then only steps that do not need it are built. The next release's preview is asked while this one is in its release test.
- A release needs: the whole suite green (the hosted checks), check.lua with 0 failures, the map regenerated, a changelog that covers everything since the last version players got, a security read of the diff, and a test of that exact build in game.
- On every release, check every page of `site/` so its screenshots use the most recent in-game test screenshots for that release, styled to match the current site phone style (`site/README.md`, transparent rounded outline, `tools/site-images.py --check`, zero personal names).
- One branch per release, `release/<x.y.z>`; its fixes go on it with the light gate only. `bash tools/release.sh <x.y.z>` then sets the version first, pushes once, waits for the hosted checks on that commit (the proof; `--local-wide` only when the maintainer asks) and builds the zip (`tools/make_release_zip.py`, which stamps the version and refuses personal names), sha256, release notes and CurseForge texts last from that commit; it never merges, tags or releases. After the maintainer's yes, `bash tools/release.sh <x.y.z> --ship` merges (a merge commit), checks the merged main tree is the tested tree, tags it and builds the zip from main (`docs/RELEASING.md`).
- The maintainer makes the GitHub release, and publishing it triggers `addon-hosts` to upload the zip to CurseForge automatically (never hand-upload a duplicate). Contributors and tools never publish, upload or push to main.
- CurseForge page HTML is a whitelist (div/section/img/iframe, limited inline styles); images go in the project's Media tab.

### Everything public is for players only (the maintainer, 5 Dec 2026 06:20: "everything we post on discord must be customer facing, they shouldnt see stuff like that")
Every Discord post or edit (bot, webhook, release feed, pinned and welcome posts), GitHub release notes, the website and store page text is read by players. It must never contain: instructions meant for the maintainer ("Paste everything below the line", "Keep it in step with ..."), file names or paths, job, PR or commit numbers, branch names, gate or check lines, "Maintainer notes", internal tool or model names, or text cut off mid-list ("Fixed ..."). Before anything goes out, read the exact final text as a player who has never seen the repository would; if a line would puzzle them, cut it. Release texts keep the player part separate from the maintainer's notes, and only the player part is published (2.5.3's GitHub release and Discord post went out with the CurseForge paste header and a cut-off list). Automated posts get a test that fails on such text. If a bad post still goes out: edit it in place at once (no second post, no ping) and tell the maintainer.

## 7. Other addons
For another WoW Forever addon with no tests, write its promises from its README and changelog first, then test those in a fake game like this one. Copy and adapt the harness and the check scripts; do not reinvent them.
