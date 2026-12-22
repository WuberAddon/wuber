# ROLES.md: who does what

Methods and skills are written by role. Any capable tool or person can play a role; the limits below apply to whoever does.

## Roles
| Role | What it does |
|---|---|
| Planner / lead | Reads the issue, splits the work into groups, judges real failures, merges the groups into the work branch; merges a pull request into main only after the checks pass and the maintainer approves, writes the summary |
| Builder | Makes one group's change in its own worktree with its tests; check.lua and its tests green before hand-back |
| Test runner | Runs check.lua, filtered tests, layout checks of single screens, greps and the local gate (AGENTS.md, "Testing gate"); reports only the short result; never designs a fix |
| Reviewer | Reads a branch's diff (code, screens, new-player read, security) and lists findings, each marked "proven" (with the failing test) or "not proven / to prove it:" |
| Live checker | Runs a group's tests the moment it reports |
| Advisor when stuck | Consulted after two failed attempts, or for secure-click/taint and cross-window races |

The test runner and live checker run and report; design, root causes and real code stay with the lead or the builder.

## Limits
- Work comes back as a pull request from your own branch. The checks and the lead judge it.
- A run is small: 1 to 3 issues, then stop and say what is left.
- **Nobody marks their own homework.** The checks decide, and a review is done by someone other than the builder.
- What only the maintainer does: AGENTS.md, "Git" and "What needs the maintainer".
