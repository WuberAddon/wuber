---
name: "wow-addon-workflow"
description: "Read before building, fixing, testing or reviewing the Wuber addon (or any WoW Forever addon): the build/test/check commands, how a fix round is run by roles, how to prove a bug with a failing test, what only the real game can show, and the release steps that belong to the maintainer."
---

# WoW addon workflow (learned building Wuber)

This file is the method. Roles are named, not tools: lead, builder, test runner, reviewer (`ROLES.md`).

## 0. Before touching the addon
- Read `AGENTS.md` (hard rules, testing gate, releases, git) and `CODE-RULES.md` (rules for code). They are not repeated here.

## 1. Build, test, push
Commands: AGENTS.md, "Build and test". The gate before a pull request, and what never runs locally: AGENTS.md, "Testing gate".

### Before you push
- **Sync and check first:** run `git fetch origin && git merge origin/main` (no rebase, no force), `lua5.1 tools/check.lua` and your changed tests. If `main` itself fails `check.lua`, do not push; say so on the board and wait.
- **One push when green:** push a branch once, after its local gate passes. Do not push again while that pull request's GitHub run is in progress unless the run already failed; batch follow-up fixes into one push.
- **No close/reopen or manual re-runs:** never close and reopen a pull request to re-test, and never re-run jobs on an old merge commit. The description is read when the check runs, so say on the board that a retest is needed; Claude's retest tool handles it one pull request at a time.
- **Keep docs pull requests pure:** docs only (`docs/**`, `*.md` outside `Wuber/` and `lab/`, `.agents/**`, `GEMINI.md`) runs just the quick hosted checks (the local gate still decides for itself), in minutes. Never mix a test, tool or addon file into one; put tests in their own pull request.
- **Leave out what you do not need:** the heavy suite starts only after the quick checks pass, and the layout jobs only when screens or words changed. Do not touch UI, Theme, Locales or layout files in a pull request that does not need them.
- **Check runner load before a batch:** `gh api repos/WuberAddon/wuber/actions/runs?status=queued --jq .total_count`; above 6 queued runs, hold non-urgent pushes.
- **Working on CI itself:** keep it fast (about 4 to 5 minutes) by rebalancing slow jobs within GitHub's concurrent runner limit, never by dropping test or layout coverage.

## 2. Addon hard rules
AGENTS.md, "Hard rules", and CODE-RULES.md, "Hard rules for code". They hold for any WoW Forever addon where they are not about Wuber itself. Also:
- Invites count as a protected action: only from a secure button on a real click.
- Say in the pull request whether players need a full restart (new files) or only a `/reload`.

## 2b. Safe parallelism
- Before a multi-step job or wave, check the file lists: run disjoint `Wuber/` modules in parallel, and start read-only previews and Lab probes early.
- Never have two Lua writers on the same files, and only one `Wuber/Locales/` writer at a time. When steps collide on locales, build their code and tests first without touching `Wuber/Locales/*.lua`, then add the nine languages and open the pull request once that folder is free.
- Pacing for a swarm's pull requests: `GEMINI.md`, "Swarm pacing".
- **Swarm models:** Use **Gemini Helium** (`gemini-helium-medium`) for smaller tasks (running tests, writing small code changes, or very small tasks); **Gemini 4 Neon** (`gemini-4-neon-medium`) otherwise; and **Carbon** only when the maintainer specifically names it for a job.

## 3. Offline testing: the fake game
- `tests/harness.lua` is a Lua 5.1 fake of the WoW API (frames, regions, units, a manual clock, events, addon messages, chat, trades, saved variables) that runs every module headless. It raises on forbidden calls like the client does; a test that leaves a violation fails, even inside pcall.
- **Prove a bug first.** A finding (from a reviewer, a tool or a player) becomes a bug only when a test that fails on today's code shows it. Keep that test with the fix. How to write it: CODE-RULES.md, "Testing rules".
- Layout: `tools/layout-check.lua` checks every screen for clipped rows, unintended "..." and buttons covered by another frame. Look at the result before calling a UI change done.
- **The fake game is a guess.** A feature can pass every offline test and fail in the first minute in the real game. Never call a UI fix done before the maintainer has seen it work in game.

## 4. A fix round, by role
1. **Lead** reads the issue(s), splits the work into groups of about 10 minutes each (one bug, or several small bugs in the same file; no two groups on the same addon file), writes down for each group its files and its tests, and states the hard rules once. A change to a shared helper or the fake game is an early group, merged first.
2. **Builder** takes one group in its own worktree: proof test first (fails), then the fix (passes), `tools/check.lua` and the group's tests green before hand-back. Never use `git stash` in a worktree: the stash is shared by all worktrees. The lead takes a group itself only after the builder failed once, or when the triage wrote down why it is hard.
3. **Test runner** runs check.lua and the group's tests the moment a group reports, and the light gate once at the end, before the pull request is opened. It reports only the short result: pass/fail counts, the failing test and its key assertion.
4. **Reviewer**, someone who did not build the change, reads the diff (code, screens, a new-player read, security) and lists findings, each marked "proven" (with the failing test) or "not proven / to prove it:".
5. **Lead** judges real failures, merges group by group with a quick check after each merge, then the finish: the light gate, the pull request, the regenerated map after the last merge if headers changed, and a short summary (what changed, what is proven, what is not).
Keep the whole round short: about 20 to 45 minutes, not hours.
- **When a round is worth it.** Sort each finding: *fix now* (a red hosted check, or something a player can hit in this release with the switches as shipped), *later* (behind a switch that is off in this release, a missing piece for a later release, style), or *not a bug* (say why). Only *fix now* items start a round. *Later* items go under `## Later` in the pull request body and into the next release's plan. At most two fix rounds per pull request after its first review; then the maintainer decides: merge with the later list, or one more round. A finding an earlier review already raised is not new.
- **Every fix round:** done by the session that built the branch; a fresh session with only the findings and the branch only when the builder has ended, or for a round the maintainer adds; proof test first; grep every helper you call; the narrow tests while fixing; the gate once at the end of the round.

## 5. In-game proof (lab/ and the maintainer)
- `lab/` is a separate dev-only addon (the main addon never mentions it): login checks, a guided test run with Yes/No prompts only where a human must judge, a passive mode that checks real play, and a photo tour of every screen with demo data (never sent, never saved).
- Only the maintainer runs it in the real game. Give a short numbered list of only the steps that are needed this time, each with the question that tests the fix it is there for. After the run the maintainer logs out and reports; read the saved variables and screenshots for the result.

## 6. Versions and release (the maintainer's)
- Internal builds use a "-dev" version when the addon announces versions to others; the real number is set only in the build that goes to players. Never reuse a released number.
- A release needs: the whole suite green (the hosted checks), check.lua with 0 failures, the map regenerated, a changelog that covers everything since the last version players got, a security read of the diff, and a test of that exact build in game.
- On every release, check every page of `site/` so its screenshots use the most recent in-game test screenshots for that release, styled to match the current site phone style (`site/README.md`, transparent rounded outline, `tools/site-images.py --check`, zero personal names).
- The branch, `tools/release.sh` and `--ship`: AGENTS.md, "Releases". Each step in detail: `docs/RELEASING.md`.
- The maintainer makes the GitHub release, and publishing it triggers `addon-hosts` to upload the zip to CurseForge automatically (never hand-upload a duplicate). Contributors and tools never publish, upload or push to main.
- CurseForge page HTML is a whitelist (div/section/img/iframe, limited inline styles); images go in the project's Media tab.
- Any text players will read, Discord and the website included: AGENTS.md, "Everything public is for players only".

## 7. Other addons
For another WoW Forever addon with no tests, write its promises from its README and changelog first, then test those in a fake game like this one. Copy and adapt the harness and the check scripts; do not reinvent them.
