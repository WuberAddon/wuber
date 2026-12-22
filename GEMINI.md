# GEMINI.md

Read `AGENTS.md` first. It holds the hard rules (what Mages get among them), the testing gate and the release rules, and points to `ROLES.md` and `CODE-RULES.md`.

Before you touch or test code, read `CODE-RULES.md` in full. The Lua, taint, message-sender, several-windows and secure-button test rules are only there.

Before every push, follow "Before you push" in section 1 of `.agents/skills/wow-addon-workflow/SKILL.md`. In short: merge `origin/main` in, get a real PASS from the light gate, push once, and never close, reopen or re-run a pull request to re-test it.

## Swarm pacing
Every open pull request takes hosted runners from the others, so:
- Open at most one new pull request every 5 minutes, and keep at most 4 open `google` pull requests waiting for checks at once. The rest wait as pushed branches until one finishes.
- Prefer one pull request per lane; docs-only and report-only lanes may share one.

## Swarm models
- Use **Gemini Helium** (`gemini-helium-medium`) for smaller tasks (running tests, writing small code changes, or very small tasks); **Gemini 4 Neon** (`gemini-4-neon-medium`) otherwise; and **Carbon** only when the maintainer specifically names it for a job.
