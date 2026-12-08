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
- UI changes: `lua5.1 tools/layout-check.lua --screen <id>` (0 problems); the full `lua5.1 tools/layout-check.lua` runs at release and rounds.
- Once per release or round (never per ordinary PR; see "Testing gate" below): the whole suite, `WUBER_LUA=lua5.1 bash tools/suite-par.sh . 16`. A final count only counts on a fresh clone of the final commit (a leftover `tests/out` from an earlier run can hide order-dependent failures).
- Scrub check: `python scrub-check.py . --patterns scrub-patterns.public.txt` must print 0 hits.
- **CI:** Run the gate in "Testing gate" below before opening a pull request. The hosted checks run the full suite and the layout check on every pull request. Keep hosted CI fast (~4–5 min) by sharding/rebalancing straggler jobs (`suite`, `layout-languages`) within GitHub's concurrent runner limit (20 Free, 40 Pro, 60 Team) without dropping test or layout coverage. If main goes red, fix it first, before anything else is merged.

### Testing gate (the same rule as AGENTS.md)
- Run `bash tools/pr-checks.sh .` in your worktree. It picks the gate itself and says which on its first line.
- Every ordinary pull request, a change under `Wuber/` too, needs the fast gate to PASS: check.lua, the tests of the changed files, a short layout check on the changed screens, the languages pass when words changed, scrub.
- The full gate (the whole suite, `WUBER_SUITE_LOCK=<lock folder> bash tools/pr-checks.sh . --wide`, 16 shards) runs once per release on the release commit (`tools/release.sh`) and in rounds; never per pull request, never `--shards 4` for a release.
- Never pass `--mode`. Only whole-suite runs are one at a time.
- Paste the PASS line into the pull request description, as a line of its own: `pr-checks: PASS (fast gate)`, `pr-checks: PASS (full gate)` or `pr-checks: PASS (small change: scrub only)`.
- The hosted check `tools/pr-gate-check.py` fails a pull request with no such line. A release pull request (`release/<x.y.z>`) may carry `release-gate: running on <commit>` while its wide gate runs. A pull request of docs or release text only can carry the label `no-gate`; Dependabot is skipped.
- The description is read when the check runs: after editing it, re-run the failed check.

## 2. Addon hard rules
- Lua 5.1 only; at most 200 locals per function/chunk (aim for 170 or fewer), at most 60 upvalues.
- Never Scale-animate a frame holding text (alpha, translation, size only).
- Protected actions (chat, cast, target, trade accept, invites) only from a secure button on a real hardware click. Secure frames are created at login, never shown, moved or changed in combat. Never `C_TradeInfo.SetTradeMoney`.
- Hook with `hooksecurefunc` / `HookScript`; never replace Blizzard globals; do not insert into shared Blizzard tables or dropdowns (taint).
- Addon messages at most 250 bytes through one throttled outbox; trust only the event's sender, never a name in the payload.
- Handlers run under pcall. New files need a full game restart; a /reload is enough otherwise (say which in the pull request).
- Forbidden in this client (not just protected; any call pops "blocked from an action only available to the Blizzard UI"): registering COMBAT_LOG_EVENT_UNFILTERED, CombatLogGetCurrentEventInfo, C_Club.SendCharacterInvitation, RegisterAllEvents. The list is `tools/forbidden.lua`; add new ones there.
- **Scroll of Liminal Passage (7 Dec 2026):** Mages still get no portals. Scroll of Liminal Passage is allowed in 2.6.1 as (a) driver protection, on by default, and (b) an opt-in Wuber-to-Wuber hop route behind a switch.

## 2b. Safe parallelism and wave speedups
- Before starting any multi-step job or wave, check file lists for safe parallelism: run disjoint `Wuber/` modules in parallel; build the code + tests phase of locale-colliding steps without touching `Wuber/Locales/*.lua`, then add the 9 languages and open the pull request once `Wuber/Locales/` is free; start read-only previews and Lab probes early.
- Keep a single `Wuber/Locales/` writer at a time, never have two Lua writers on the same files, and keep at most 3 pull requests testing at once.

## 3. Offline testing: the fake game
- `tests/harness.lua` is a Lua 5.1 fake of the WoW API (frames, regions, units, a manual clock, events, addon messages, chat, trades, saved variables) that runs every module headless. It raises on forbidden calls like the client does; a test that leaves a violation fails, even inside pcall.
- **Every fix gets a test that fails before and passes after.** Test both sides of every yes/no check. A secure-frame test clicks the named secure button (as the player would), never the plain frame under it. A missing helper is an error, never a silent fallback. Use two-window scenarios for anything networked or multibox-related.
- **Prove a bug first.** A finding (from a reviewer, a tool or a player) becomes a bug only when a test that fails on today's code shows it. Write and run the proof test before touching the addon code, and keep the test with the fix. A test must assert the promise, not the symptom.
- Layout: `tools/layout-check.lua` checks every screen for clipped rows, unintended "..." and buttons covered by another frame. Look at the result before calling a UI change done.
- **The fake game is a guess.** A feature can pass every offline test and fail in the first minute in the real game (a back arrow and a drag fix once passed every test and failed in game). Never call a UI fix done before the maintainer has seen it work in game.

## 4. A fix round, by role
1. **Lead** reads the issue(s), splits the work into groups of about 10 minutes each (one bug, or several small bugs in the same file; no two groups on the same addon file), writes down for each group its files and its tests, and states the hard rules once. A change to a shared helper or the fake game is an early group, merged first.
2. **Builder** takes one group in its own worktree: proof test first (fails), then the fix (passes), `tools/check.lua` and the group's tests green before hand-back. Never use `git stash` in a worktree: the stash is shared by all worktrees. The lead takes a group itself only after the builder failed once, or when the triage wrote down why it is hard.
3. **Test runner** runs the checks the moment a group reports (check.lua, the group's tests), and at the end the whole suite and the layout check, locally, before the pull request is opened (the hosted checks on every pull request run the full suite and layout check; ordinary pull requests run the fast gate locally). It reports only the short result (pass/fail counts, the failing test and its key assertion) and never designs a fix.
4. **Reviewer**, someone who did not build the change, reads the diff (code, screens, a new-player read, security) and lists findings, each marked "proven" (with the failing test) or "not proven / to prove it:". Nobody marks their own homework.
5. **Lead** judges real failures, merges group by group with a quick check after each merge, then the finish: the fast gate locally before the pull request (the hosted checks run the full suite on every pull request; if main goes red, fixing it comes first, before anything else is merged), one layout run, the regenerated map if headers changed, and a short summary (what changed, what is proven, what is not).
Keep the whole round short: about 20 to 45 minutes, not hours.
- **When a round is worth it.** Sort each finding: *fix now* (a red hosted check, or something a player can hit in this release with the switches as shipped), *later* (behind a switch that is off in this release, a missing piece for a later release, style), or *not a bug* (say why). Only *fix now* items start a round. *Later* items go under `## Later` in the pull request body and into the next release's plan. At most two fix rounds per pull request after its first review; then the maintainer decides: merge with the later list, or one more round. A finding an earlier review already raised is not new.
- **Every fix round:** a fresh session with only the findings and the branch; proof test first; grep every helper you call; test both sides of every yes/no; click the real secure button in secure-frame tests; the narrow tests while fixing; the gate once at the end of the round.

## 5. In-game proof (lab/ and the maintainer)
- `lab/` is a separate dev-only addon (the main addon never mentions it): login checks, a guided test run with Yes/No prompts only where a human must judge, a passive mode that checks real play, and a photo tour of every screen with demo data (never sent, never saved).
- Only the maintainer runs it in the real game. Give a short numbered list of only the steps that are needed this time, each with the question that tests the fix it is there for. After the run the maintainer logs out and reports; read the saved variables and screenshots for the result.
- Anything automatic (auto-whispers, sync) must not fire once per game window: only one window acts per target, and cooldowns persist in SavedVariables so a /reload does not reset them. Sync only between windows the player marks as their own accounts.

## 6. Versions and release (the maintainer's)
- Internal builds use a "-dev" version when the addon announces versions to others; the real number is set only in the build that goes to players. Never reuse a released number.
- A release needs: the whole suite green, check.lua with 0 failures, the map regenerated, a changelog that covers everything since the last version players got, a security read of the diff, and a test of that exact build in game.
- On every release, check every page of `site/` so its screenshots use the most recent in-game test screenshots for that release, styled to match the current site phone style (`site/README.md`, transparent rounded outline, `tools/site-images.py --check`, zero personal names).
- One branch per release, `release/<x.y.z>`; its fixes go on it with the fast gate only. `bash tools/release.sh <x.y.z>` then sets the version first, pushes once, runs the hosted checks and the local wide gate on that same commit, waits for both and builds the zip (`tools/make_release_zip.py`, which stamps the version and refuses personal names), sha256, release notes and CurseForge texts last from that commit; it never merges, tags or releases. After the maintainer's yes, `bash tools/release.sh <x.y.z> --ship` merges (a merge commit), checks the merged main tree is the tested tree, tags it and builds the zip from main (`docs/RELEASING.md`).
- **Post-release addon sites (automatic via `.github/workflows/addon-hosts.yml` and `tools/upload-hosts.py`):** Publishing the GitHub release automatically sends `Wuber-<x.y.z>.zip` (byte for byte) and the player changelog to every configured site — never hand-upload a duplicate zip. Contributors and tools never publish, upload or push to main.
  - **CurseForge:** Auto-uploads via secret `CF_API_KEY` and `## X-Curse-Project-ID` in `Wuber/Wuber.toc`.
  - **Wago Addons:** Auto-uploads via secret `WAGO_API_TOKEN` and repository variable `WAGO_PROJECT_ID` (or `## X-Wago-ID` in `Wuber/Wuber.toc`).
  - **WowUp / WowUp Hub:** With repository variable `RELEASE_JSON=on`, `addon-hosts` attaches BigWigs-format `release.json` (`flavor: "forever"`, `interface: 16001`) to the GitHub release so WowUp and WowUp Hub match `Wuber-<x.y.z>.zip` automatically (no `-forever.zip` rename needed). WowUp Hub also reads `.previews/` screenshots from the tagged release and GitHub repo topics for categories.
  - **WoWInterface (optional):** Auto-uploads stable releases once `WOWI_API_TOKEN` and `WOWI_ADDON_ID`/`## X-WoWI-ID` are configured (pre-releases are skipped).
- **After every release (maintainer checks):**
  - Check the `addon-hosts` GitHub Actions run summary: confirm each enabled site (`CurseForge`, `Wago Addons`) reports `uploaded` and the `release-json` job attached `release.json` to the GitHub release.
  - If one site failed or was added after a release, re-run `addon-hosts.yml` via `workflow_dispatch` for that single host (`dry_run=true` first, then `dry_run=false` with `hosts=<site>`); never re-upload to a site that already has that version.
  - Before tagging a release with UI changes, refresh `.previews/*.png` from the latest `site/assets/img/*-720.webp` screenshots so WowUp Hub picks up the newest previews.
  - If the store description changed, update the CurseForge page HTML (`release/curseforge-page.html` — whitelist of `div`/`section`/`img`/`iframe` and limited inline styles; images go in the Media tab) and Wago description by hand, since `addon-hosts` uploads releases and changelogs only.

### Everything public is for players only (the maintainer, 5 Dec 2026 06:20: "everything we post on discord must be customer facing, they shouldnt see stuff like that")
Every Discord post or edit (bot, webhook, release feed, pinned and welcome posts), GitHub release notes, the website and store page text is read by players. It must never contain: instructions meant for the maintainer ("Paste everything below the line", "Keep it in step with ..."), file names or paths, job, PR or commit numbers, branch names, gate or check lines, "Maintainer notes", internal tool or model names, or text cut off mid-list ("Fixed ..."). Before anything goes out, read the exact final text as a player who has never seen the repository would; if a line would puzzle them, cut it. Release texts keep the player part separate from the maintainer's notes, and only the player part is published (2.5.3's GitHub release and Discord post went out with the CurseForge paste header and a cut-off list). Automated posts get a test that fails on such text. If a bad post still goes out: edit it in place at once (no second post, no ping) and tell the maintainer.

## 7. Other addons
For another WoW Forever addon with no tests, write its promises from its README and changelog first, then test those in a fake game like this one. Copy and adapt the harness and the check scripts; do not reinvent them.
