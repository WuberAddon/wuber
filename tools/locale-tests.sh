#!/usr/bin/env bash
# Run Wuber's localised-client tests (tests/localisation/localised_clients_test.lua) for one locale or all.
# The fake game plays the client in that language (tests/lib/locales.lua); known failures are listed in
# tests/localisation/known_failures.lua and tests/localisation/KNOWN-FAILURES.md.
#
#   bash tools/locale-tests.sh deDE         one locale (enUS deDE frFR esES esMX ptBR ruRU koKR zhCN zhTW)
#   bash tools/locale-tests.sh all          every locale, at most 4 at a time (below normal priority when available)
#   bash tools/locale-tests.sh deDE frFR    several
#   bash tools/locale-tests.sh --list       the locales
#   bash tools/locale-tests.sh --help
#
# Uses WUBER_LUA (default lua5.1). Prints one line per locale: PASS/FAIL, passed and failed counts; the full
# output of a failing locale follows its line. Exit 0 only when every locale passed.
set -u
LOCALES="enUS deDE frFR esES esMX ptBR ruRU koKR zhCN zhTW"
case "${1:-}" in
	""|-h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	--list) echo "$LOCALES"; exit 0 ;;
esac
cd "$(dirname "$0")/.." || exit 2
LUA="${WUBER_LUA:-lua5.1}"
if [ "$1" = "all" ]; then set -- $LOCALES; fi
for loc in "$@"; do
	case " $LOCALES " in *" $loc "*) ;; *) echo "unknown locale: $loc (one of: $LOCALES)"; exit 2 ;; esac
done
NICE=""
if command -v nice >/dev/null 2>&1; then NICE="nice -n 10"; fi
TMP="$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/wuber-locale-$$")"
mkdir -p "$TMP"
running=0
for loc in "$@"; do
	$NICE "$LUA" tests/run.lua "localised $loc " > "$TMP/$loc.log" 2>&1 &
	running=$((running + 1))
	if [ "$running" -ge 4 ]; then wait -n 2>/dev/null || wait; running=$((running - 1)); fi
done
wait
status=0
for loc in "$@"; do
	sum="$(grep -E '^[0-9]+ passed, [0-9]+ failed' "$TMP/$loc.log" | tail -1)"
	failed="$(echo "$sum" | sed -n 's/^[0-9]* passed, \([0-9]*\) failed.*/\1/p')"
	if [ -n "$failed" ] && [ "$failed" = "0" ]; then
		echo "PASS $loc: $sum"
	else
		echo "FAIL $loc: ${sum:-no summary line}"
		grep -E '^(FAIL|      )' "$TMP/$loc.log" | head -60
		status=1
	fi
done
exit $status
