# CLAUDE.md
Read AGENTS.md first; it points to ROLES.md, CODE-RULES.md and the wow-addon-workflow skill.

Short version of the gates (AGENTS.md "Testing gate" and "Releases" have the rest):
- Ordinary pull requests and the fixes on a release branch: the fast gate only, `bash tools/pr-checks.sh .` (seconds to a few minutes). Paste its PASS line.
- A release: one branch `release/<x.y.z>`, then `bash tools/release.sh <x.y.z>` (bump first, one push, hosted checks and the local wide gate at 16 shards on the same commit, zip and texts last). It never merges or tags; `--ship` does that only after the maintainer's yes.
