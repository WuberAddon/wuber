#!/bin/bash
# tools/affected/agree.sh <folder>: did every shard of this run choose the same tests? (ci.yml, all-checks)
# Each shard that looked for its change's tests leaves an empty file failed-pick.<sum>.K-of-N.txt (tools/ci-shard.sh). A run without
# any (into main or a release branch) has nothing to compare. Two different sums: the shards shared different lists, so a test may have run
# nowhere. A shard on two lists, or a missing one, is told too: the lists come as artifacts, and one that did not arrive proves nothing.
# Exit 1 when the choice differs or a shard is missing.
dir="${1:-failed}"
mapfile -t files < <(find "$dir" -type f -name 'failed-pick.*-of-*.txt' 2>/dev/null | sed 's/.*\///' | sort -u)
if [ "${#files[@]}" = 0 ]; then
  # the heavy checks of a pull request into a long branch ran, so the files must be there
  if [ "${HEAVY:-}" = success ] && [ -n "${GITHUB_BASE_REF:-}" ] && [ "${HEAD_REF#release/}" = "${HEAD_REF:-}" ] &&
      [ "$(bash "$(dirname "$0")/../branch-base.sh" "origin/$GITHUB_BASE_REF")" = "origin/$GITHUB_BASE_REF" ] && [ "$GITHUB_BASE_REF" != main ]; then
    echo "::error title=Affected tests::no shard told which tests it chose (their lists did not arrive); run all jobs again"
    exit 1
  fi
  exit 0
fi
sums=$(printf '%s\n' "${files[@]}" | sed -E 's/^failed-pick\.([^.]*)\..*/\1/' | sort -u)
of=$(printf '%s\n' "${files[@]}" | sed -E 's/.*-of-([0-9]+)\.txt$/\1/' | sort -u)
have=$(printf '%s\n' "${files[@]}" | sed -E 's/^failed-pick\.[^.]*\.([0-9]+)-of-.*/\1/' | sort -u | grep -c .)
if [ "$(printf '%s\n' "$sums" | grep -c .)" != 1 ] || [ "$(printf '%s\n' "$of" | grep -c .)" != 1 ]; then
  echo "::error title=Affected tests::the shards did not choose the same tests ($(echo $sums)); run the suite jobs again"
  exit 1
fi
if [ "$have" != "$of" ]; then
  echo "::error title=Affected tests::only $have of $of shards told which tests they chose (their lists did not arrive); run all jobs again"
  exit 1
fi
if [ "$sums" = all ]; then echo "affected: every shard ran its share of the whole suite"; else echo "affected: all $of shards shared the same picked tests ($sums)"; fi
