#!/bin/bash
# tools/branch-base.sh [ref]: the base a branch is compared with: origin/main, or origin/<long branch> (tools/long-branches.txt).
#   with a ref    that ref when it is origin/<long branch>, else the answer without one
#   in a hosted pull request run (GITHUB_BASE_REF is set)   the pull request's own base when it is a long branch, else origin/main
#   else          the long branch this work grew from: the two share a commit that main does not have. A release/... branch, a
#                 long branch itself and everything else: origin/main
# Prints one line, always. Used by tools/pr-checks.sh, tools/quick-check.sh and tools/pr-ready.py.
long=$(cat "$(dirname "$0")/long-branches.txt" 2>/dev/null | tr -d '\r' | grep -vE '^[[:space:]]*(#|$)|^(main|master|release/.*)$')
is_long() { [ -n "$1" ] && printf '%s\n' "$long" | grep -qxF -- "$1"; }
is_long "${1#origin/}" && [ "$1" != "${1#origin/}" ] && { echo "$1"; exit 0; }
if [ -n "${GITHUB_BASE_REF:-}" ]; then
  if is_long "$GITHUB_BASE_REF"; then echo "origin/$GITHUB_BASE_REF"; else echo origin/main; fi
  exit 0
fi
head=$(git symbolic-ref --short -q HEAD)
case "$head" in main|master|release/*) echo origin/main; exit 0 ;; esac
is_long "$head" && { echo origin/main; exit 0; }
while IFS= read -r b; do
  [ -n "$b" ] || continue
  mb=$(git merge-base "origin/$b" HEAD 2>/dev/null) || continue
  git rev-parse --verify -q "origin/main^{commit}" >/dev/null || continue
  git merge-base --is-ancestor "$mb" origin/main 2>/dev/null || { echo "origin/$b"; exit 0; }
done <<< "$long"
echo origin/main
