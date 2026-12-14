# GEMINI.md

Read `AGENTS.md` first; it points to `ROLES.md`, `CODE-RULES.md`, and the `wow-addon-workflow` skill (`.agents/skills/wow-addon-workflow/SKILL.md`).

## Before opening or pushing a PR (CI habits)
- **Sync and check first:** Run `git fetch origin && git merge origin/main` (no rebase, no force) and `lua5.1 tools/check.lua` (syntax, globals, module line warnings). If `main` itself fails `check.lua`, do NOT push; say so on the board and wait.
- **One push when green:** Push a PR branch once, after its local gate passes. Do not push again while that PR's GitHub run is still in progress unless the run already failed; batch follow-up fixes into one push.
- **Real PASS gate line only:** Put the real light-gate line `pr-checks: mode=light ... => PASS ...` in the PR body. Never open a PR with a `FAIL` line or blame `main` in it: fix it or wait.
- **No close/reopen or manual re-runs:** Never close/reopen PRs to re-test, and never re-run jobs on an old merge commit. Say on the board that a retest is needed; Claude's retest tool handles it one PR at a time.
- **Space swarm PRs:** Open at most one new PR every 5 minutes, and keep at most 4 open `google` PRs waiting for checks at once; the rest wait as pushed branches until one finishes.
- **Lane scoping:** Prefer one PR per lane; docs-only and report-only lanes may share one PR.
- **Keep docs and report PRs pure:** Docs-only PRs (only `docs/**`, `*.md` outside `Wuber/` and `lab/`, `.agents/**`, `GEMINI.md`) run the quick checks only, in minutes instead of a 37-job run. Never mix a test, tool, or addon file into a docs PR; put tests in their own PR.
- **Quick gates the suite; avoid unrelated UI/Locale edits:** GitHub runs the heavy suite only after quick checks pass, and the 9 layout jobs only when screens or words changed. Run `lua5.1 tools/check.lua` and your changed tests locally before every push (a red quick check stops the whole run), and do not touch UI, Theme, Locales, or layout files in a PR that does not need them (it turns the layout jobs on).
- **Check runner load before a batch:** Run `gh api repos/WuberAddon/wuber/actions/runs?status=queued --jq .total_count`; above 6 queued runs, hold non-urgent pushes.
- **2,000-line limit is a warning only:** Since 14 Dec 2026 (the maintainer: "its an arbitrary limit"), the 2,000-line module limit is a WARNING only. Never split, squeeze, or delete comments just to fit it, and never blame it in a PR body.

## Product rules
- **Mages get only Wuber Eats deliveries, nothing else, ever:** No Mage portals, no coupons for anything Mage. Ride coupons exist for Warlock summons only.

## Swarm models
- Every swarm member runs **Gemini 4 Neon** at **MEDIUM** effort; use Carbon only when the maintainer names it for one job.
