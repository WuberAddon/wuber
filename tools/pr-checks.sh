#!/bin/bash
# tools/pr-checks.sh: the checks AGENTS.md asks for before a pull request, in one command, with a short summary
# (job 2749; made so a helper runs one command instead of many steps).
# It first reads what the branch changed against --base (default origin/main, or the long branch it grew from: tools/branch-base.sh; tools/pr-scope.lua decides):
#   LIGHT gate (the maintainer, 9 Dec 2026: the hosted checks prove the rest), the DEFAULT for every branch that is not small:
#     1. check.lua  2. only the tests for the changed files (tools/quick-check.sh --since <merge base> --no-map: the changed test files and
#     the test files written for or naming a changed module, never the coverage map's thousands), in chunks side by side by the shard rules; a branch that
#     only adds tests or edits Markdown runs those test files once, in 1 process, with the click ratchet  3. the scrub check, both lists
#     (--private, else WUBER_PRIVATE_PATTERNS). Below-normal priority. NO layout check, NO languages pass and NO whole suite: the hosted
#     checks run all three on every pull request and are required to merge. Aim: under 2 minutes. It prints "pr-checks: PASS (light gate)"
#     and the summary line "pr-checks: mode=light ... => PASS ..."; paste the summary line into the pull request description.
#     Run one local gate at a time. --layout auto|full|quick, --mode fast, --mode full, --suite, --wide, --baseline, --record and
#     --hosted ask for more and run the gates below.
#   SMALL change (the maintainer, 3 Dec 2026), when every change is docs or Markdown outside Wuber/ (not the rule files), release/ text,
#     lab/, a NEW test file in an existing tests/ folder, or a tools/ script that is not gate or CI machinery (pr-scope.lua lists them):
#     ONLY the scrub check (and the click ratchet, 2 seconds, when it adds a test file), in seconds; it prints "pr-checks: PASS (small change: scrub only)". The hosted checks and main's own hosted
#     full suite are the safety net; a red main is fixed first. --mode small on a branch that is not small is refused (exit 2).
#   FAST gate (--mode fast, or --layout auto|full|quick), when every change is a NEW test file in an existing tests/ folder or a Markdown file outside Wuber/ and lab/:
#     1. lua5.1 tools/check.lua   2. the click ratchet   3. the new test files (and the test files that name a changed Markdown
#     file) 3 times, in 3 processes at once   4. the scrub check. No full suite and no layout check here: the hosted checks run the
#     full suite on every pull request, and a branch like that cannot change another test's result except through shared state.
#   FAST gate for changed code (the maintainer, 4 Dec 2026; the default until 9 Dec 2026), the same flags on anything else (addon code,
#   tools, a changed or deleted test, test machinery): 1. check.lua  2. tools/quick-check.sh --since <merge base> (the tests for the
#   changed files plus every test file the branch adds or edits; with --no-plain when addon Lua changed, so each runs once: qc_once)  3. a SHORT layout check on the changed screens only (layout-check.lua
#   --no-languages --quick --files <the changed Wuber/ files>: 2 game windows, only the shots those files draw)  4. the languages pass when
#   words players see changed  5. scrub. Seconds to many minutes. It prints "pr-checks: PASS (fast gate)".
#   The hosted full suite on every pull request is the required check; a release is proven by the hosted checks on the release commit
#   (tools/release.sh; --local-wide there also runs --wide here).
#   FULL gate: --mode full (the light full gate below, with the whole layout check), --suite / --full-suite, --wide, --baseline, --record.
#   From 28 Nov 2026 the LIGHT full gate
#   is the default: the hosted checks run the whole suite (4 shards) on every pull request and are required to merge, so the local
#   "(full gate)" means: the cheap local checks plus the tests of the changed files passed; the hosted full suite is the required check.
#     1. lua5.1 tools/check.lua (it runs the forbidden and taint checks)
#     2. tools/quick-check.sh --since <merge base>: only the tests for the changed files, plus every test file the branch adds or edits
#        (no whole suite). Add --suite (or --full-suite) to run the whole suite locally as before: rounds, releases, a transcript compare.
#        --baseline and --record always mean --suite.
#     2 (with --suite). the full suite (tools/suite-par.sh, --shards N, default 8 when the PC is free; more than 8 only in wide mode, below); --baseline <file> compares the transcript with that file
#        (WUBER_BASELINE, --compare-transcript); --record <file> records this tree's transcript and copies it there
#     3. AT THE SAME TIME as 2, the layout check (when anything under Wuber/ changed): --layout full (every shot and the route walks), quick (--quick), none, or
#        auto (the default: full, but skipped when nothing under Wuber/ or the layout check's own files changed)
#        (always with --no-languages: the languages pass is its own step, LANGUAGES below)
#     LANGUAGES (text fit gate), in the FAST and the FULL gate alike (never in the light gate): when the branch adds or changes words players see
#        (tools/text-scope.sh decides, the same script the hosted layout-languages job asks: Wuber/Locales, Wuber/UI, Wuber/Theme,
#        player text in a Wuber/Drive file, or the gate's own files), the hosted job's own command runs here too:
#        lua5.1 tools/layout-check.lua --languages-only --jobs 8 (the nine languages at 1920x1080@1, each with its margin, judged by
#        tests/locale/fit_known.lua; a few minutes). While Wow.exe runs, --jobs drops to 2 (friendly_jobs) and the pass waits for the
#        other phases instead of running beside them. A failure prints one line a problem, "pr-checks: languages FAIL: <scene> |
#        <label> | <kind>" (at most 12; the rest are in tests/out/pr-checks-languages.txt). Skipped only for a small change and with
#        --layout none (it says so). --plan prints a second line "pr-checks: plan languages=run|skip".
#     4. the scrub check on what is COMMITTED (git archive HEAD, so tests/out and local files are not scanned):
#        the public list always, and --private <patterns file> (a list kept outside the repository) when given
# Usage: bash tools/pr-checks.sh <repo or worktree> [--mode auto|small|fast|full] [--base REF] [--baseline FILE | --record FILE]
#                                [--layout auto|full|quick|none] [--private FILE] [--shards N] [--no-suite]
#                                [--suite | --full-suite] [--wide] [--hosted] [--plan]
# WIDE MODE (release proofs and other whole-suite runs that should finish fast): only the explicit --wide flag switches it on.
#   --wide means the full gate with the whole suite at --shards N (default 16, at most 16). Wide mode needs the suite lock
#   (WUBER_SUITE_LOCK set; refused with exit 2 without it, so nothing else heavy runs beside it), does not apply the game's
#   2-shard limit (a release proof runs at its width also while the game runs), and prints "pr-checks: wide suite" lines with
#   the start time and how long the suite took. Without --wide, --suite --shards N included: default 8 and never more than 8
#   when the PC is free, at most 4 while another full suite holds or waits for the suite lock, at most 2 shards while Wow.exe runs.
# SINCE LAST PASS (7 Dec 2026): a PASS on a committed, clean tree is remembered in tests/out/pr-checks-pass.txt (git-ignored):
#   branch, merge base, head. (The light gate does the same in its own file, tests/out/pr-checks-pass-light.txt, so a light PASS
#   never makes a later fast gate skip anything.) The next FAST gate for changed code on the same branch runs quick-check.sh --since that head, so only the
#   fix's files pick tests, runs the languages pass only when tools/text-scope.sh says words changed since it, and prints
#   "pr-checks: PASS (fast gate, since last pass <sha7>)". Everything else (check.lua, the layout check of the changed screens, scrub)
#   is as before. It starts from the merge base again after a rebase, an amend or a merge of the base, on another branch, and for
#   --mode full, --suite, --wide and --hosted. Small changes, uncommitted work, --layout none and --no-suite are never remembered.
# --plan prints what would run ("pr-checks: plan mode=... suite=none|changed-files|whole layout=...") and runs nothing.
# --mode fast on a branch with changed code runs the fast gate for changed code (above). --baseline and --record always mean the full gate.
# CPU (tools/cpu-friendly.sh): the run drops itself to below-normal priority at the start, so every process it starts is
# below normal too, and looks for the game (Wow.exe) at the start and before each phase: while it runs, at most 2 shards
# (never more than half the cores; without the game 8, or 4 while another suite holds the suite lock) and the fast gate's runs at most 2 at a time; it prints a "pr-checks: cpu" line when that changes.
# Lua 5.1: lua5.1 on the PATH, or LUA / WUBER_LUA. Python: python, or PYTHON.
# Every step's full output goes to tests/out/pr-checks-<step>.txt; the LAST line printed is the summary:
#   pr-checks: mode=<small|light|fast|full> check=<ok|FAIL> suite=<passed>/<failed>[x3] transcript=<same|DIFF|recorded|-> layout=<problems|skip|-> languages=<problems|skip|-> scrub=<0|HITS>/<0|HITS|-> => PASS|FAIL in <m>m<s>s
#   A run over 10 minutes (WUBER_SLOW_SECS, 600) whose tests the coverage map picked ends ", <N> tests picked because of <file>".
# On PASS it also prints, before the summary, a line of its own: "pr-checks: PASS (small change: scrub only)", "pr-checks: PASS (fast gate)"
# or "pr-checks: PASS (full gate)" (the line
# tools/pr-gate-check.py looks for in the pull request description) and, for the light full gate, what it means.
# Exit 0 when everything passed.
if [ "$1" = "--help" ] || [ -z "$1" ]; then awk 'NR > 1 && /^#/ { print; next } NR > 1 { exit }' "$0"; exit 0; fi
dir="$1"; shift
baseline=""; record=""; layout="auto"; private=""; shards=8; suite=1; mode=auto; base=""; wholesuite=0; plan=0; wide=0; shards_given=0; hosted=0; layout_given=0
while [ $# -gt 0 ]; do
  case "$1" in
    --baseline) baseline="$2"; shift ;;
    --record) record="$2"; shift ;;
    --layout) layout="$2"; [ "$2" != none ] && layout_given=1; shift ;;
    --private) private="$2"; shift ;;
    --shards) shards="$2"; shards_given=1; shift ;;
    --mode) mode="$2"; shift ;;
    --base) base="$2"; shift ;;
    --no-suite) suite=0 ;;
    --suite|--full-suite) wholesuite=1 ;;
    --wide) wide=1; wholesuite=1 ;;
    --hosted) hosted=1 ;;
    --plan) plan=1 ;;
    *) echo "pr-checks: unknown option $1"; exit 2 ;;
  esac
  shift
done
user_layout="$layout"; suite_asked="$suite"
case "$mode" in auto|small|fast|full) ;; *) echo "pr-checks: --mode auto, small, fast or full, got $mode"; exit 2 ;; esac
# wide mode: only --wide (default 16 shards, 1 to 16). Without --wide the shard count is left as before (friendly_shards caps it).
if [ "$wide" = 1 ]; then
  [ "$shards_given" = 0 ] && shards=16
  if ! [[ "$shards" =~ ^[0-9]+$ ]] || [ "$shards" -lt 1 ]; then echo "pr-checks: --shards $shards is not a count from 1 to 16; using 16"; shards=16; fi
  [ "$shards" -gt 16 ] && { echo "pr-checks: --shards $shards: at most 16; using 16"; shards=16; }
fi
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
# the base: --base, else origin/main or the long branch this work grew from (tools/branch-base.sh)
[ -n "$base" ] || base=$(bash "$here/branch-base.sh" 2>/dev/null)
[ -n "$base" ] || base=origin/main
mkdir -p tests/out
out=tests/out
fail=0
# a version 3 work branch (claude/300-...) may change only the files its part owns (tools/v3/README.md). Any other branch passes, but one that
# grew out of claude/300-base: its name is wrong
if [ "$plan" = 0 ] && [ -f tools/v3/owners.py ]; then
  case "$(git symbolic-ref --short -q HEAD)" in
    ""|main|release/*|claude/300-base) ;;
    *) "$PY" tools/v3/owners.py check || { echo "pr-checks: FAIL: files this branch may not change, or a wrong branch name (above)"; exit 1; } ;;
  esac
fi
# no branch takes a safety test off its list (tests/safety-tests.txt) without the maintainer; the hosted checks ask the same
if [ "$plan" = 0 ] && [ -f tools/safety-list-check.py ]; then
  "$PY" tools/safety-list-check.py --base "$(git merge-base "$base" HEAD 2>/dev/null || echo "$base")" || { echo "pr-checks: FAIL: a safety test went (above)"; exit 1; }
fi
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
fastok=$(printf '%s\n' "$scope" | sed -n 's/^fast=//p')
if [ "$mode" = small ] && [ "$smode" != small ]; then echo "pr-checks: REFUSED --mode small: this branch is not a small change ($sreason)"; exit 2; fi
# a small branch asked for the stricter fast gate: fast when pr-scope says it fits, else the full gate
if [ "$smode" = small ] && [ "$mode" = fast ]; then
  if [ "$fastok" = yes ]; then smode=fast; sreason="--mode fast"; else smode=full; sreason="small but not a fast-gate branch (lab or tools)"; fi
fi
# a changed Markdown file: the test files that name it run too; one that is not a folder test (harness, lib, run.lua) means the full gate
[ "$smode" = fast ] && for d in $(printf '%s\n' "$scope" | sed -n 's/^doc=//p'); do
  b=$(basename "$d")
  for h in $(grep -rlF --include='*.lua' "$b" tests 2>/dev/null | grep -v '^tests/out/'); do
    if [[ "$h" =~ ^tests/([A-Za-z0-9_]+)/([A-Za-z0-9_]+_test)\.lua$ ]] && [[ ",$folders," == *",${BASH_REMATCH[1]},"* ]] && [[ ",$notauto," != *",${BASH_REMATCH[1]},"* ]]; then
      parts="$parts"$'\n'"${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
    else
      smode=full; sreason="$h reads $d"
    fi
  done
done
[ -n "$baseline$record" ] && { smode=full; sreason="a transcript run"; wholesuite=1; }
[ "$wide" = 1 ] && [ "$smode" != full ] && { smode=full; sreason="a wide suite run"; }
[ "$mode" = full ] && { smode=full; sreason="--mode full"; }
light=0; [ "$smode" = full ] && [ "$wholesuite" = 0 ] && light=1
# the gate's name: the light gate is the FAST gate for changed code unless --mode full asked for the full one (the maintainer, 4 Dec 2026);
# it then runs the layout check on the changed screens only (layout=changed)
gate="$smode"; [ "$light" = 1 ] && [ "$mode" != full ] && gate=fast
# the LIGHT gate, the default (the maintainer, 9 Dec 2026): every branch that is not small, when nothing asked for more
if [ "$mode" = auto ] && [ "$smode" != small ] && [ "$wholesuite" = 0 ] && [ "$hosted" = 0 ] && [ "$layout_given" = 0 ]; then
  gate=light
  [ -n "$private" ] || private="${WUBER_PRIVATE_PATTERNS:-}"
fi
mbase=$(git merge-base "$base" HEAD 2>/dev/null) || mbase="$base"
# since last pass: the fast gate for changed code starts from the head it last passed on, when that head still describes this branch
passfile="$out/pr-checks-pass.txt"
[ "$gate" = light ] && passfile="$out/pr-checks-pass-light.txt"
branch=$(git symbolic-ref --short -q HEAD)
head0=$(git rev-parse HEAD 2>/dev/null)
clean0=0; [ -z "$(git status --porcelain 2>/dev/null)" ] && clean0=1
since="$mbase"; last=""
if { [ "$gate" = light ] && [ "$smode" = full ] || { [ "$gate" = fast ] && [ "$light" = 1 ]; }; } && [ "$hosted" = 0 ] && [ -n "$branch" ] && [ -f "$passfile" ]; then
  read -r pbranch pbase phead < <(tr -d '\r' < "$passfile")
  if [ "$pbranch" = "$branch" ] && [ "$pbase" = "$(git rev-parse "$mbase" 2>/dev/null)" ] && git merge-base --is-ancestor "$phead" HEAD 2>/dev/null; then
    since="$phead"; last=$(printf '%.7s' "$phead")
  fi
fi
# the summary line's tail: the run time, and for a slow run the file that picked the most tests
took() {
  local t="in $((SECONDS / 60))m$((SECONDS % 60))s" why=""
  if [ "$SECONDS" -ge "${WUBER_SLOW_SECS:-600}" ] && [ -f "$out/pr-checks-quick.txt" ] && [ "$quick_ran" = 1 ]; then
    why=$(sed -n 's/^picked: //p' "$out/pr-checks-quick.txt" | tr -d '\r' | tail -n 1)
  fi
  printf '%s%s' "$t" "${why:+, $why}"
}
quick_ran=0
# (text fit gate) the languages pass of the layout check: in the fast and the full gate, when words players see can have changed
# (tools/text-scope.sh, the list the hosted layout-languages job uses too)
langs=skip; langwhy=""
if [ "$gate" != light ] && { [ "$smode" = full ] || [ "$smode" = fast ]; }; then
  if [ -f tools/text-scope.sh ]; then
    ts=$(bash tools/text-scope.sh "$since" | tr -d '\r')
    case "$ts" in "languages=run"*) langs=run; langwhy="${ts#languages=run }" ;; esac
  fi
fi
[ "$langs" = run ] && [ "$layout" = none ] && { langs=skip; langwhy="--layout none"; }
if [ "$plan" = 1 ]; then
  if [ "$smode" = small ]; then ps=none; elif [ "$smode" = fast ]; then ps=new-tests; elif [ "$light" = 1 ]; then ps=changed-files; else ps=whole; fi
  pl="$layout"
  if [ "$gate" = light ] || [ "$smode" = fast ] || [ "$smode" = small ]; then pl=none; elif [ "$layout" = auto ]; then if printf '%s\n' "$scope" | grep -q '^layout=skip'; then pl=none; elif [ "$gate" = fast ]; then pl=changed; else pl=full; fi; fi
  if [ "$hosted" = 1 ]; then
    echo "pr-checks: plan mode=hosted suite=quick+ci layout=hosted"
    echo "pr-checks: plan languages=$langs${langwhy:+ ($langwhy)}"
    exit 0
  fi
  if [ "$wide" = 1 ]; then echo "pr-checks: plan mode=$gate suite=$ps layout=$pl wide=$shards"; else echo "pr-checks: plan mode=$gate suite=$ps layout=$pl"; fi
  echo "pr-checks: plan languages=$langs${langwhy:+ ($langwhy)}"
  [ -n "$last" ] && echo "pr-checks: plan since=$last (last pass)"
  exit 0
fi
if [ "$wide" = 1 ] && [ -z "$WUBER_SUITE_LOCK" ]; then
  echo "pr-checks: REFUSED wide mode ($shards shards): set WUBER_SUITE_LOCK (the suite lock) so nothing else heavy runs beside it"; exit 2
fi
echo "pr-checks: $gate gate: $sreason"
if [ "$gate" = light ]; then
  echo "pr-checks: light gate: check.lua, the changed-file tests and scrub run here; no layout check, languages pass or whole suite: the hosted checks run them and are required to merge"
elif [ "$light" = 1 ] && [ "$gate" = fast ]; then
  echo "pr-checks: fast gate for changed code: check.lua, the changed-file tests and a short layout check on the changed screens run here; the whole suite runs once per release on the release commit (tools/release.sh) and the hosted full suite is the required check"
elif [ "$light" = 1 ]; then
  echo "pr-checks: light full gate: check.lua, the changed-file tests and the layout check run here; the hosted full suite is the required check (--suite runs the whole suite locally)"
fi
[ -n "$last" ] && echo "pr-checks: since last pass $last: the changed-file tests and the languages pass look only at what changed after it ($passfile)"
st="-"; tr="-"; lay="-"; lng="-"
[ -n "$langwhy" ] && [ "$langs" = skip ] && echo "pr-checks: languages pass skipped ($langwhy) although words players see may have changed"
# (text fit gate) the languages pass: the hosted layout-languages job's command, --jobs lowered while the game runs
gpid=""
start_languages() {
  local ljobs; ljobs=$(friendly_jobs 8)
  echo "pr-checks: languages pass ($langwhy): $LUA tools/layout-check.lua --languages-only --jobs $ljobs"
  timeout "${WUBER_LAYOUT_TIMEOUT:-1800}" "$LUA" tools/layout-check.lua --languages-only --jobs "$ljobs" > "$out/pr-checks-languages.txt" 2>&1 &
  gpid=$!
}
# HOSTED MODE (--hosted): run check.lua, quick-check, and scrub locally, require pushed branch, then trigger ci.yml and watch.
# Falls back to the local gate automatically if GitHub errors or the run does not start within 10 min.
run_scrub_local() {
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
}
# EACH PICKED TEST ONCE (8 Dec 2026): quick-check runs the picked tests plain and again with the surface guard, and the hosted suite
# already runs every test plain on the same commit. So outside --suite/--full-suite/--wide it gets --no-plain, only when its surface
# group will run (its own rule: a Wuber/ Lua file or the guard's own files changed): without that group --no-plain would run no test.
# $1: the diff base quick-check gets. Sets qcflags.
# quick-check with $qcjobs processes since $since; sets st and fail. A chunk killed by its time limit (exit 3) is named here and
# is its own result, quick-TIMEOUT: still not a PASS.
quick_result() {
  QC_JOBS="$qcjobs" bash tools/quick-check.sh . --since "$since" "${qcflags[@]}" > "$out/pr-checks-quick.txt" 2>&1
  local rc=$?
  grep -E '^--- .* TIMED OUT after ' "$out/pr-checks-quick.txt" | sed 's/^--- /pr-checks: /'
  case "$rc" in 0) st=quick ;; 3) st=quick-TIMEOUT; fail=1 ;; *) st=quick-FAIL; fail=1 ;; esac
}
qc_once() {
  qcflags=()
  [ "$wholesuite" = 0 ] && [ -f tests/surface-guard.lua ] || return 0
  case "${QC_SURFACE:-auto}" in
    0|off) return 0 ;;
    1|on) ;;
    *) { git diff --name-only "$(git merge-base "$1" HEAD 2>/dev/null || echo "$1")"; git ls-files --others --exclude-standard; } 2>/dev/null |
         grep -E '^Wuber/.*\.lua$|^tests/(surface|harness|fixtures/surface)' >/dev/null || return 0 ;;
  esac
  qcflags=(--no-plain)
  echo "pr-checks: quick-check --no-plain: each picked test runs once, with the surface guard (the hosted suite runs every test plain)"
}
if [ "$hosted" = 1 ]; then
  GH="${WUBER_GH:-gh}"
  h_start_timeout="${WUBER_HOSTED_START_TIMEOUT:-600}"
  h_watch_timeout="${WUBER_HOSTED_WATCH_TIMEOUT:-2700}"
  h_poll="${WUBER_HOSTED_POLL:-10}"
  branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
  head_sha=$(git rev-parse HEAD 2>/dev/null)
  remote_sha=$(git rev-parse "origin/$branch" 2>/dev/null)
  if [ -z "$branch" ] || [ "$branch" = "HEAD" ] || [ "$remote_sha" != "$head_sha" ]; then
    echo "pr-checks: --hosted requires the branch ($branch) to be pushed to origin (HEAD ${head_sha:-?} != origin/$branch ${remote_sha:-missing})"
    exit 2
  fi
  if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
    echo "pr-checks: --hosted requires a clean working tree (commit and push uncommitted changes first)"
    exit 2
  fi
  cpu_phase check
  if "$LUA" tools/check.lua > "$out/pr-checks-check.txt" 2>&1; then chk=ok; else chk=FAIL; fail=1; fi
  cpu_phase tests
  qc_once "$mbase"
  qcjobs="${QC_JOBS:-8}"; since_hosted="$since"; since="$mbase"; quick_result; since="$since_hosted"
  run_scrub_local
  if [ "$fail" = 1 ]; then
    echo "pr-checks: mode=hosted check=$chk suite=$st transcript=- layout=- languages=- scrub=$pub/$prv => FAIL in $((SECONDS / 60))m$((SECONDS % 60))s"
    exit 1
  fi
  hosted_fallback=""
  run_id=""
  prior_ids=""
  if command -v "$GH" >/dev/null 2>&1 || [ -x "$GH" ]; then
    prior_json=$("$GH" run list --workflow ci.yml --branch "$branch" --limit 20 --json databaseId,headSha 2>/dev/null || echo "[]")
    prior_ids=$("$PY" -c 'import json,sys; sha=sys.argv[1]; data=json.loads(sys.stdin.read() or "[]"); print(",".join(str(r["databaseId"]) for r in data if r.get("headSha")==sha))' "$head_sha" <<< "$prior_json" 2>/dev/null || true)
  fi
  if ! command -v "$GH" >/dev/null 2>&1 && [ ! -x "$GH" ]; then
    hosted_fallback="gh not found"
  elif ! "$GH" workflow run ci.yml --ref "$branch" > "$out/pr-checks-hosted-trigger.txt" 2>&1; then
    hosted_fallback="gh workflow run failed"
  else
    deadline=$((SECONDS + h_start_timeout))
    while [ "$SECONDS" -le "$deadline" ]; do
      runs_json=$("$GH" run list --workflow ci.yml --branch "$branch" --limit 20 --json databaseId,headSha,status 2>"$out/pr-checks-hosted-list.err")
      if [ $? -ne 0 ]; then
        hosted_fallback="gh run list failed"
        break
      fi
      run_id=$("$PY" -c 'import json,sys; sha=sys.argv[1]; prior=set(x for x in sys.argv[2].split(",") if x); data=json.loads(sys.stdin.read() or "[]"); hits=[str(r["databaseId"]) for r in data if r.get("headSha")==sha and str(r.get("databaseId")) not in prior]; print(hits[0] if hits else "")' "$head_sha" "$prior_ids" <<< "$runs_json")
      [ -n "$run_id" ] && break
      [ "$SECONDS" -ge "$deadline" ] && break
      sleep "$h_poll"
    done
    if [ -z "$hosted_fallback" ] && [ -z "$run_id" ]; then
      hosted_fallback="run did not start within ${h_start_timeout}s"
    fi
  fi
  if [ -z "$hosted_fallback" ]; then
    echo "pr-checks: hosted gate: watching run $run_id on $branch ($head_sha)"
    timeout "$h_watch_timeout" "$GH" run watch "$run_id" --exit-status > "$out/pr-checks-hosted-watch.txt" 2>&1
    wcode=$?
    if [ "$wcode" = 0 ]; then
      echo "pr-checks: PASS (hosted gate, run $run_id)"
      echo "pr-checks: mode=hosted check=$chk suite=$st transcript=- layout=hosted languages=- scrub=$pub/$prv => PASS in $((SECONDS / 60))m$((SECONDS % 60))s"
      exit 0
    fi
    # Distinguish a genuine CI failure from a gh/network error or watch timeout
    conc=$("$GH" run view "$run_id" --json conclusion -q .conclusion 2>/dev/null || true)
    if [ "$conc" = "failure" ] || [ "$conc" = "cancelled" ] || [ "$conc" = "timed_out" ]; then
      echo "pr-checks: FAIL (hosted gate, run $run_id, conclusion=$conc)"
      echo "pr-checks: mode=hosted check=$chk suite=$st transcript=- layout=hosted-FAIL languages=- scrub=$pub/$prv => FAIL in $((SECONDS / 60))m$((SECONDS % 60))s"
      exit 1
    fi
    hosted_fallback="gh run watch failed (exit $wcode)"
  fi
  echo "pr-checks: hosted gate unavailable ($hosted_fallback); falling back to local gate"
  fail=0; chk="-"; st="-"; tr="-"; lay="-"; lng="-"
fi
# without the game it runs beside everything else from the start; while the game runs, after the other phases (below)
[ "$langs" = run ] && ! friendly_wow && start_languages
if [ "$smode" = small ]; then
  # a small change: nothing but the scrub check below, and the click ratchet when it adds a test (17 Dec 2026: a new Lab test that
  # clicked past the hit test passed as small and failed the hosted suite)
  chk="-"; suite=0; layout=none
  if [ -f tools/click-ratchet.lua ] && scope_in | grep -qE $'\ttests/.*\\.lua$' && ! "$LUA" tools/click-ratchet.lua > "$out/pr-checks-ratchet.txt" 2>&1; then
    chk="ratchet=FAIL"; fail=1
    tail -n 5 "$out/pr-checks-ratchet.txt" | sed 's/^/pr-checks: click ratchet: /'
  fi
else
# 1. check.lua
cpu_phase check
if "$LUA" tools/check.lua > "$out/pr-checks-check.txt" 2>&1; then chk=ok; else chk=FAIL; fail=1; fi
fi
if [ "$gate" = light ] && [ "$smode" = fast ]; then
  # new tests and Markdown only: the click ratchet, then those test files once, in one process
  if [ -f tools/click-ratchet.lua ] && ! "$LUA" tools/click-ratchet.lua > "$out/pr-checks-ratchet.txt" 2>&1; then chk="$chk,ratchet=FAIL"; fail=1; fi
  plist=$(printf '%s\n' "$parts" | grep . | sort -u | paste -sd, -)
  if [ -n "$plist" ]; then
    cpu_phase tests
    timeout 900 "$LUA" tests/run.lua --files="$plist" > "$out/pr-checks-light.txt" 2>&1
    c=$(grep -E '^[0-9]+ passed, [0-9]+ failed' "$out/pr-checks-light.txt" | tail -n 1)
    p=$(echo "$c" | sed -n 's/^\([0-9]*\) passed.*/\1/p'); f=$(echo "$c" | sed -n 's/.* \([0-9]*\) failed.*/\1/p')
    { [ -z "$p" ] || [ "$p" = 0 ] || [ "${f:-1}" != 0 ]; } && fail=1
    st="${p:-0}/${f:-?}"
  else
    st="none"
  fi
  suite=0; layout=none
elif [ "$smode" = fast ]; then
  # 2. the click ratchet (a new test may not click past the hit test)
  if [ -f tools/click-ratchet.lua ] && ! "$LUA" tools/click-ratchet.lua > "$out/pr-checks-ratchet.txt" 2>&1; then chk="$chk,ratchet=FAIL"; fail=1; fi
  # 3. the new tests, 3 runs at once (an order or state problem inside them shows as a run that differs)
  plist=$(printf '%s\n' "$parts" | grep . | sort -u | paste -sd, -)
  if [ -n "$plist" ]; then
    cpu_phase tests
    # (wait on these pids only: a bare wait would also reap the languages pass running beside them and lose its exit code)
    fpids=()
    for i in 1 2 3; do
      # while the game runs, the third run waits for the first two
      [ "$i" = 3 ] && friendly_wow && wait "${fpids[@]}"
      timeout 900 "$LUA" tests/run.lua --files="$plist" > "$out/pr-checks-fast-$i.txt" 2>&1 &
      fpids+=($!)
    done
    wait "${fpids[@]}"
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
[ "$gate" = light ] && layout=none
if [ "$layout" = auto ]; then
  if printf '%s\n' "$scope" | grep -q '^layout=skip'; then
    layout=none; lay=skip
  elif [ "$gate" = fast ]; then layout=changed
  else layout=full; fi
fi
# 3. the layout check, started first so it runs while the suite runs (after it while the game runs on a small PC)
lpid=""
cpu_phase suite
beside=1; friendly_beside || beside=0
start_layout() {
  lflags=()
  [ "$layout" = quick ] && lflags=(--quick)
  [ "$layout" = full ] && lflags=(--no-languages)
  if [ "$layout" = changed ]; then
    # the fast gate: 2 game windows, only the shots the changed Wuber/ files draw (all shots when only the layout check's own files changed)
    lflags=(--no-languages --quick)
    mapfile -t lfiles < <({ git diff --name-only --diff-filter=AMR "$mbase" -- Wuber/; git ls-files --others --exclude-standard -- Wuber/; } 2>/dev/null | sort -u | grep .)
    [ "${#lfiles[@]}" -gt 0 ] && lflags+=(--files "${lfiles[@]}")
  fi
  timeout "${WUBER_LAYOUT_TIMEOUT:-1800}" "$LUA" tools/layout-check.lua "${lflags[@]}" > "$out/pr-checks-layout.txt" 2>&1 &
  lpid=$!
}
[ "$layout" != "none" ] && [ "$beside" = 1 ] && start_layout
# 2. the tests of the changed files only (the light, fast and light full gates)
if [ "$light" = 1 ] && ! { [ "$gate" = light ] && [ "$smode" = fast ]; }; then
  cpu_phase tests
  quick_ran=1
  qc_once "$since"
  qcjobs="${QC_JOBS:-8}"
  # the light gate: only the files' own tests (no coverage map), its chunks side by side by the shard rules
  # (tools/cpu-friendly.sh: the cores, at most 8; 4 while another suite holds the lock; 2 while the game runs)
  if [ "$gate" = light ]; then qcjobs=$(friendly_shards 8); qcflags+=(--no-map); fi
  quick_result
fi
# 2. the suite
if [ "$suite" = 1 ] && [ "$light" = 0 ]; then
  flags=()
  if [ -n "$baseline" ]; then flags=(--compare-transcript); export WUBER_BASELINE="$baseline"; fi
  if [ -n "$record" ]; then flags=(--record-transcript); fi
  if [ "$wide" = 1 ]; then
    wstart=$SECONDS
    echo "pr-checks: wide suite: $shards shards under the suite lock, started $(date '+%Y-%m-%d %H:%M:%S')"
  else
    shards=$(friendly_shards "$shards")
  fi
  WUBER_LUA="$LUA" bash tools/suite-par.sh . "$shards" "${flags[@]}" > "$out/pr-checks-suite.txt" 2>&1
  code=$?
  [ "$wide" = 1 ] && echo "pr-checks: wide suite: finished $(date '+%Y-%m-%d %H:%M:%S'), took $(( (SECONDS - wstart) / 60 ))m $(( (SECONDS - wstart) % 60 ))s (exit $code)"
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
# LANGUAGES: started now when the game kept it from running beside the rest; its problems, one line each, scene and label
if [ "$langs" = run ]; then
  [ -z "$gpid" ] && { cpu_phase languages; start_languages; }
  wait "$gpid"
  gcode=$?
  lng=$(grep -oE 'problems=[0-9]+' "$out/pr-checks-languages.txt" | tail -n 1 | cut -d= -f2)
  lng="${lng:-?}"
  if [ "$gcode" != 0 ] || [ "$lng" != 0 ]; then
    fail=1
    [ "$gcode" != 0 ] && lng="$lng(exit $gcode)"
    probs=$(grep -E ' \| ' "$out/pr-checks-languages.txt" | grep -vE '\[(known|allowed): ' | grep -v '^note: ')
    nprobs=$(printf '%s\n' "$probs" | grep -c .)
    printf '%s\n' "$probs" | grep . | head -n 12 | awk -F ' [|] ' '{
      if (NF >= 5) { k = $5; sub(/:.*/, "", k); printf "pr-checks: languages FAIL: %s | %s | %s\n", $1, $4, k }
      else printf "pr-checks: languages FAIL: %s\n", substr($0, 1, 200) }'
    [ "$nprobs" -gt 12 ] && echo "pr-checks: languages FAIL: ... and $((nprobs - 12)) more"
    if [ "$nprobs" = 0 ]; then
      echo "pr-checks: languages FAIL: exit $gcode and no problem line (a Lua error or a broken shot?); its last lines:"
      tail -n 4 "$out/pr-checks-languages.txt" | sed 's/^/pr-checks:   /'
    fi
    echo "pr-checks: languages: scene | label | kind above; the whole output is $out/pr-checks-languages.txt (the hosted layout-languages job runs the same command)"
  fi
fi
# 4. the scrub check on the committed tree
run_scrub_local
# warning only: test stubs of Wuber's own functions (tools/stub-report.lua). It never changes the verdict.
[ -f tools/stub-report.lua ] && { "$LUA" tools/stub-report.lua --base "$base" || true; }
verdict=PASS; [ "$fail" = 1 ] && verdict=FAIL
if [ "$fail" = 0 ] && [ "$smode" = small ]; then
  echo "pr-checks: PASS (small change: scrub only)"
elif [ "$fail" = 0 ]; then
  echo "pr-checks: PASS ($gate gate${last:+, since last pass $last})"
  [ "$gate" = light ] && echo "pr-checks: the light gate here means check.lua, the changed-file tests and scrub passed; the hosted checks (full suite, layout, languages) are the required proof"
  [ "$light" = 1 ] && [ "$gate" = fast ] && echo "pr-checks: the fast gate here means the cheap local checks, the changed-file tests and the layout check of the changed screens passed; the hosted full suite is the required check"
  [ "$light" = 1 ] && [ "$gate" = full ] && echo "pr-checks: the full gate here means the cheap local checks plus the changed-file tests passed; the hosted full suite is the required check"
fi
# remember a PASS for the next run: only a committed tree that did not move, and only a run that left nothing out
if [ "$fail" = 0 ] && [ "$smode" != small ] && [ "$hosted" = 0 ] && [ "$user_layout" != none ] && [ "$suite_asked" = 1 ] && [ -n "$branch" ]; then
  if [ "$clean0" = 1 ] && [ "$(git rev-parse HEAD 2>/dev/null)" = "$head0" ] && [ -z "$(git status --porcelain 2>/dev/null)" ]; then
    printf '%s %s %s\n' "$branch" "$(git rev-parse "$mbase")" "$head0" > "$passfile"
  else
    echo "pr-checks: this PASS is not remembered (uncommitted or new files): the next run starts where this one did"
  fi
fi
echo "pr-checks: mode=$gate check=$chk suite=$st transcript=$tr layout=$lay languages=$lng scrub=$pub/$prv => $verdict $(took)"
exit $fail
