#!/usr/bin/env bash
# tests/attacks/prove.sh: proves that the safety tests of this folder can go red, and its known reds green, by breaking or mending a
# copy of the addon in memory (tests/attacks/breaks.lua; no file changes). About seven minutes, one process.
#   bash tests/attacks/prove.sh            all files
#   bash tests/attacks/prove.sh cancel     one file
# Run it after a change to these tests, to breaks.lua, or to a screen or engine file they name.
cd "$(dirname "$0")/../.." || exit 1
export WUBER_PROVE=1
bad=0
for f in tests/attacks/${1:-*}_test.lua; do
	n=$(basename "$f" .lua)
	[ "$n" = list_test ] && continue
	out=$(lua5.1 tests/run.lua --files="attacks/$n" 2>&1)
	line=$(printf '%s\n' "$out" | grep -E '^[0-9]+ passed, ' | tail -1)
	echo "$n: ${line:-did not finish}"
	case "$line" in
		"0 passed"*) bad=1 ;;
		*" passed, 0 failed, 0 pending"*) ;;
		*) bad=1; printf '%s\n' "$out" | grep -A2 -E '^FAIL|not finish' ;;
	esac
done
[ $bad = 0 ] && echo "attacks: every proof holds" || echo "attacks: a proof FAILED"
exit $bad
