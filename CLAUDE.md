# CLAUDE.md
Read AGENTS.md first; it points to ROLES.md, CODE-RULES.md and the wow-addon-workflow skill.

Short version of the gates (AGENTS.md "Testing gate" and "Releases" have the rest):
- Ordinary pull requests and the fixes on a release branch: the LIGHT gate only, `bash tools/pr-checks.sh .` (check.lua, changed-file tests, the cheap whole-repo rule tests, scrub; aim: under 4 minutes), one local gate at a time. Paste its `pr-checks: mode=light ... => PASS` line. The hosted checks prove the rest: never run `--wide` or `--suite` locally unless the maintainer asks.
- A release: one branch `release/<x.y.z>`, then `bash tools/release.sh <x.y.z>` (bump first, one push, the hosted checks on that commit are the proof, zip and texts last; `--local-wide` only when the maintainer asks). It never merges or tags; `--ship` does that only after the maintainer's yes.
