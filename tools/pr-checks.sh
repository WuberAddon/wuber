#!/bin/bash
# tools/pr-checks.sh: the checks AGENTS.md asks for before a pull request, in one command, with a short summary
# (job 2749; made so a helper runs one command instead of many steps).
# It first reads what the branch changed against --base (default origin/main; tools/pr-scope.lua decides):
#   FAST gate, when every change is a NEW test file in an existing tests/ folder or a Markdown file outside Wuber/ and lab/:
#     1. lua5.1 tools/check.lua   2. the click ratchet   3. the new test files (and the test files that name a changed Markdown
#     file) 3 times, in 3 processes at once   4. the scrub check. No full suite and no layout check here: the hosted checks run the
#     full suite on every pull request, and a branch like that cannot change another test's result except through shared state.
#   FULL gate, for anything else (addon code, tools, a changed or deleted test, test machinery):
#     1. lua5.1 tools/check.lua
#     2. the full suite (tools/suite-par.sh, --shards N, default 4, never more than 4); --baseline <file> compares the transcript with that file
#        (WUBER_BASELINE, --compare-transcript); --record <file> records this tree's transcript and copies it there
#     3. AT THE SAME TIME as 2, the layout check: --layout full (every shot and the route walks), quick (--quick), none, or
#        auto (the default: full, but skipped when nothing under Wuber/ or the layout check's own files changed)
#     4. the scrub check on what is COMMITTED (git archive HEAD, so tests/out and local files are not scanned):
#        the public list always, and --private <patterns file> (a list kept outside the repository) when given
# Usage: bash tools/pr-checks.sh <repo or worktree> [--mode auto|fast|full] [--base REF] [--baseline FILE | --record FILE]
#                                [--layout auto|full|quick|none] [--private FILE] [--shards N] [--no-suite]
# --mode fast on a branch that needs the full gate is refused (exit 2). --baseline and --record always mean the full gate.
# CPU (tools/cpu-friendly.sh): the run drops itself to below-normal priority at the start, so every process it starts is
# below normal too, and looks for the game (Wow.exe) at the start and before each phase: while it runs, at most 2 shards
# (never more than half the cores) and the fast gate's runs at most 2 at a time; it prints a "pr-checks: cpu" line when that changes.
# Lua 5.1: lua5.1 on the PATH, or LUA / WUBER_LUA. Python: python, or PYTHON.
# Every step's full output goes to tests/out/pr-checks-<step>.txt; the LAST line printed is the summary:
#   pr-checks: mode=<fast|full> check=<ok|FAIL> suite=<passed>/<failed>[x3] transcript=<same|DIFF|recorded|-> layout=<problems|skip|-> scrub=<0|HITS>/<0|HITS|-> => PASS|FAIL
# Exit 0 when everything passed.
if [ "$1" = "--help" ] || [ -z "$1" ]; then awk 'NR > 1 && /^#/ { print; next } NR > 1 { exit }' "$0"; exit 0; fi
dir="$1"; shift
baseline=""; record=""; layout="auto"; private=""; shards=4; suite=1; mode=auto; base=origin/main
while [ $# -gt 0 ]; do
  case "$1" in
    --baseline) baseline="$2"; shift ;;
    --record) record="$2"; shift ;;
    --layout) layout="$2"; shift ;;
    --private) private="$2"; shift ;;
    --shards) shards="$2"; shift ;;
    --mode) mode="$2"; shift ;;
    --base) base="$2"; shift ;;
    --no-suite) suite=0 ;;
    *) echo "pr-checks: unknown option $1"; exit 2 ;;
  esac
  shift
done
case "$mode" in auto|fast|full) ;; *) echo "pr-checks: --mode auto, fast or full, got $mode"; exit 2 ;; esac
LUA="${WUBER_LUA:-${LUA:-lua5.1}}"
PY="${PYTHON:-python}"
here="$(cd "$(dirname "$0")" && pwd)"
# CPU-friendly run (tools/cpu-friendly.sh); a copy of this script without it keeps 4 shards at most and normal priority
if [ -f "$here/cpu-friendly.sh" ]; then
  . "$here/cpu-friendly.sh"
else
  friendly_wow() { return 1; }
  friendly_shards() { local w="${1:-4}"; [ "$w" -gt 4 ] && w=4; echo "$w"; }
  friendly_beside() { return 0; }
  friendly_note() { :; }
  friendly_lower() { :; }
fi
friendly_lower "$here"
cpu_state=""
cpu_phase() { local s=off; friendly_wow && s=on; [ "$s" != "$cpu_state" ] && friendly_note "$1"; cpu_state="$s"; }
cpu_phase start
cd "$dir" || exit 2
mkdir -p tests/out
out=tests/out
fail=0
# the lab addon checked is the worktree's own (suite-par.sh would take the one beside the script that runs it)
export WUBER_LAB_DIR="$PWD/lab/WuberLab"
# 0. what the branch changed: committed since the merge base, uncommitted, and untracked (as added)
scope_in() {
  local mb; mb=$(git merge-base "$base" HEAD 2>/dev/null) || mb="$base"
  git diff --name-status -M "$mb" 2>/dev/null
  git ls-files --others --exclude-standard 2>/dev/null | sed 's/^/A\t/'
}
folders=$(git ls-tree -d --name-only "$base:tests" 2>/dev/null | paste -sd, -)
notauto=$(awk '/NOT_AUTO = \{/,/\}/' tests/run.lua | grep -oE '[a-z0-9_]+ = true' | cut -d' ' -f1 | paste -sd, -)
scope=$(scope_in | "$LUA" tools/pr-scope.lua --folders="$folders" --not-auto="$notauto")
smode=$(printf '%s\n' "$scope" | sed -n 's/^mode=//p')
sreason=$(printf '%s\n' "$scope" | sed -n 's/^reason=//p')
parts=$(printf '%s\n' "$scope" | sed -n 's/^part=//p')
# a changed Markdown file: the test files that name it run too; one that is not a folder test (harness, lib, run.lua) means the full gate
for d in $(printf '%s\n' "$scope" | sed -n 's/^doc=//p'); do
  b=$(basename "$d")
  for h in $(grep -rlF --include='*.lua' "$b" tests 2>/dev/null | grep -v '^tests/out/'); do
    if [[ "$h" =~ ^tests/([A-Za-z0-9_]+)/([A-Za-z0-9_]+_test)\.lua$ ]] && [[ ",$folders," == *",${BASH_REMATCH[1]},"* ]] && [[ ",$notauto," != *",${BASH_REMATCH[1]},"* ]]; then
      parts="$parts"$'\n'"${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
    else
      smode=full; sreason="$h reads $d"
    fi
  done
done
[ -n "$baseline$record" ] && { smode=full; sreason="a transcript run"; }
if [ "$mode" = fast ] && [ "$smode" != fast ]; then echo "pr-checks: REFUSED --mode fast: this branch needs the full gate ($sreason)"; exit 2; fi
[ "$mode" = full ] && { smode=full; sreason="--mode full"; }
echo "pr-checks: $smode gate: $sreason"
# 1. check.lua
cpu_phase check
if "$LUA" tools/check.lua > "$out/pr-checks-check.txt" 2>&1; then chk=ok; else chk=FAIL; fail=1; fi
st="-"; tr="-"; lay="-"
if [ "$smode" = fast ]; then
  # 2. the click ratchet (a new test may not click past the hit test)
  if [ -f tools/click-ratchet.lua ] && ! "$LUA" tools/click-ratchet.lua > "$out/pr-checks-ratchet.txt" 2>&1; then chk="$chk,ratchet=FAIL"; fail=1; fi
  # 3. the new tests, 3 runs at once (an order or state problem inside them shows as a run that differs)
  plist=$(printf '%s\n' "$parts" | grep . | sort -u | paste -sd, -)
  if [ -n "$plist" ]; then
    cpu_phase tests
    for i in 1 2 3; do
      # while the game runs, the third run waits for the first two
      [ "$i" = 3 ] && friendly_wow && wait
      timeout 900 "$LUA" tests/run.lua --files="$plist" > "$out/pr-checks-fast-$i.txt" 2>&1 &
    done
    wait
    tp=0; tf=0
    for i in 1 2 3; do
      c=$(grep -E '^[0-9]+ passed, [0-9]+ failed' "$out/pr-checks-fast-$i.txt" | tail -n 1)
      p=$(echo "$c" | sed -n 's/^\([0-9]*\) passed.*/\1/p'); f=$(echo "$c" | sed -n 's/.* \([0-9]*\) failed.*/\1/p')
      { [ -z "$p" ] || [ "$p" = 0 ] || [ "${f:-1}" != 0 ]; } && fail=1
      tp=$((tp + ${p:-0})); tf=$((tf + ${f:-1}))
    done
    st="$((tp / 3))/$tf""x3"
  else
    st="none"
  fi
  suite=0; layout=none
fi
if [ "$layout" = auto ]; then
  if printf '%s\n' "$scope" | grep -q '^layout=skip'; then layout=none; lay=skip; else layout=full; fi
fi
# 3. the layout check, started first so it runs while the suite runs (after it while the game runs on a small PC)
lpid=""
cpu_phase suite
beside=1; friendly_beside || beside=0
start_layout() {
  lflags=()
  [ "$layout" = quick ] && lflags=(--quick)
  "$LUA" tools/layout-check.lua "${lflags[@]}" > "$out/pr-checks-layout.txt" 2>&1 &
  lpid=$!
}
[ "$layout" != "none" ] && [ "$beside" = 1 ] && start_layout
# 2. the suite
if [ "$suite" = 1 ]; then
  flags=()
  if [ -n "$baseline" ]; then flags=(--compare-transcript); export WUBER_BASELINE="$baseline"; fi
  if [ -n "$record" ]; then flags=(--record-transcript); fi
  shards=$(friendly_shards "$shards")
  WUBER_LUA="$LUA" bash tools/suite-par.sh . "$shards" "${flags[@]}" > "$out/pr-checks-suite.txt" 2>&1
  code=$?
  counts=$(grep -E '[0-9]+ passed, [0-9]+ failed' "$out/pr-checks-suite.txt" | tail -n 1)
  p=$(echo "$counts" | sed -n 's/^\([0-9]*\) passed.*/\1/p'); f=$(echo "$counts" | sed -n 's/.* \([0-9]*\) failed.*/\1/p')
  st="${p:-?}/${f:-?}"
  if [ -n "$baseline" ]; then
    if grep -qiE 'transcript.*(differ|DIFFERENT|changed)' "$out/pr-checks-suite.txt"; then tr=DIFF; else tr=same; fi
  fi
  if [ -n "$record" ]; then cp "$out/transcript.txt" "$record" && tr=recorded || tr=FAIL; fi
  if [ "$code" != 0 ] || [ "${f:-1}" != 0 ] || [ "$tr" = DIFF ] || [ "$tr" = FAIL ]; then fail=1; fi
fi
[ "$layout" != "none" ] && [ "$beside" = 0 ] && { cpu_phase layout; start_layout; }
if [ -n "$lpid" ]; then
  wait "$lpid"
  lcode=$?
  lay=$(grep -oE 'problems=[0-9]+' "$out/pr-checks-layout.txt" | tail -n 1 | cut -d= -f2)
  lay="${lay:-?}"
  [ "$lcode" != 0 ] && { fail=1; lay="$lay(exit $lcode)"; }
fi
# 4. the scrub check on the committed tree
cpu_phase scrub
tmp="$out/pr-checks-archive"
rm -rf "$tmp"; mkdir -p "$tmp"
git archive HEAD | tar -x -C "$tmp"
if "$PY" scrub-check.py "$tmp" --patterns scrub-patterns.public.txt > "$out/pr-checks-scrub-public.txt" 2>&1; then pub=0; else pub=HITS; fi
prv="-"
if [ -n "$private" ]; then
  if "$PY" scrub-check.py "$tmp" --patterns "$private" > "$out/pr-checks-scrub-private.txt" 2>&1; then prv=0; else prv=HITS; fi
fi
rm -rf "$tmp"
[ "$pub" != 0 ] && fail=1
[ -n "$private" ] && [ "$prv" != 0 ] && fail=1
verdict=PASS; [ "$fail" = 1 ] && verdict=FAIL
echo "pr-checks: mode=$smode check=$chk suite=$st transcript=$tr layout=$lay scrub=$pub/$prv => $verdict"
exit $fail
