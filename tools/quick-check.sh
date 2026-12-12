#!/bin/bash
# The quick check the lead (and a group) runs after a change or a merge. Job 2690 (23 Nov 2026): it checks what the change TOUCHES.
# Usage: bash tools/quick-check.sh [repo or worktree] [--since <ref>] [--layout] [--build-map] [--list] [--no-ratchet] [--no-map]
#   --no-map       leave the coverage map and the cheap whole-repo tests out: only the changed test files and the test files written
#                  for or naming a changed file (the hosted suite runs the rest).
#   --light        with --no-map: the light gate of tools/pr-checks.sh (job 5080, 12 Dec 2026). Adds (1) the cheap whole-repo rule tests
#                  (LIGHT_RULES below: the TOC and file bookkeeping, locale key parity, text fit coverage, file size warnings, the API
#                  ledger, fakepins2, static surface, the lab's Auto check list; picked by name from tests/fixtures/test-times.txt, one
#                  run.lua --names= process, about 30 s) and (2) the coverage map's tests for the changed Wuber/ files when the map
#                  estimates them at QC_LIGHT_MAP_SECS (default 150) test seconds or less and the map file is at most QC_LIGHT_MAP_DAYS
#                  (default 14) days old; a bigger pick or no map keeps the old --no-map selection. Bookkeeping gates nothing they
#                  watch changed stay out (tools/gates.lua --skip). The red hosted runs of 2.6.4 and 2.6.5 were mostly these tests.
#   --since <ref>  the diff base (default QC_BASE, else HEAD~1: after a merge, everything the merge brought in);
#                  the working tree and untracked files count too.
#   --layout       also the layout sweep of only the screens the changed files draw (tools/layout-check.lua --quick --files);
#                  a shared UI file (Core, Theme, Kit, Window, Fold ...) = the FULL sweep, as the finish stage runs it.
#   --build-map    build the coverage map once (tools/coverage-map.lua, 8 shards, below-normal, hidden by the caller) and
#                  cache it; a round does this once on its base. Cache: tests/out/coverage-map.txt here and a shared copy
#                  in QC_CACHE (optional).
#   --list         print what would run (the selected test names and parts, "chunk <i>: <n> tests, about <s> s, limit <l> s"), run nothing
#   --surface / --no-surface   the "surface" group (below) on / off; QC_SURFACE=0|1|auto does the same (auto = on when a Wuber/ Lua file changed)
#   --all-gates    run the bookkeeping gates (tools/gates.lua) even when nothing they watch changed; QC_GATES=all does the same.
#                  The default is QC_GATES=scoped on this PC and all on a hosted runner (GITHUB_ACTIONS=true): a gate whose watched
#                  files did not change is left out of the selection here; the hosted suite, rounds and releases run every gate.
#   --no-ratchet   skip the click-path ratchet (tools/click-ratchet.lua: a test file whose direct clicks rose, or a new one, fails; a second)
#   --no-plain     run the selected tests only in the surface group (below), not plain as well; QC_PLAIN=0 does the same. For the
#                  hosted quick-changed job and tools/pr-checks.sh outside --suite/--wide: the hosted suite jobs run every test plain
#                  on the same commit, so the plain run was the same work twice. The checks (check.lua, arch-guard, unwrap-check,
#                  ratchet) still run. Without a coverage map the cheap whole-repo tests are left to the hosted suite too.
# A changed Wuber/ Lua file is also read by tools/unwrap-check.py --lost-only (Python: python, or PYTHON): a text origin/main shows
#   through W.L["..."] that the branch writes as a plain string again fails (a merge that took an older copy of a file).
# What runs (at most QC_JOBS = 8 processes at once; Lua 5.1 only, never LuaJIT: the maintainer has not approved a LuaJIT trial):
#   1. tools/check.lua and the cheap whole-repo tests (TOC files, HAVE_UI, TOC order, headers, Media, metadata ...), as before;
#   Wuber/Locales/*.lua is data: it picks the locale and text fit test files, never the coverage map's tests.
#   2. every test the coverage map says ran code of a changed Wuber/ file (tests/run.lua --names=<file>, in balanced chunks of at most
#      about QC_CHUNK_SECS (default 240) estimated seconds each, so a version bump (Core/Base.lua or the TOC: every test, about
#      4,400 s) is about 20 chunks the queue spreads over QC_JOBS processes. Each chunk's time limit fits its own estimate:
#      300 s + 4 x the estimate (a small chunk keeps the old 300 s; job 4696: one chunk of the whole selection hit 300 s and
#      900 s with 0 failures, so a version-bump pull request could not finish the light gate);
#   3. a changed Wuber file the map has never seen, a changed test file, the TOC / xml / Media: the file-name map of
#      tools/tests-for.lua (whole test parts, run.lua --files=). No map at all: step 3 for every changed file.
#   4. a change to tests/run.lua, tests/lib, the harness, fakes, fixtures, transcripts: it prints "FULL SUITE NEEDED" (never
#      silent) and still runs 1.
# The "surface" group (tests/surface-guard.lua): the tests selected in 2 and 3 run a second time with WUBER_SURFACE=1, so the fake game
#   refuses what the real client refuses (undocumented or protected calls, secret values). Hits show as "surface: <test>" failures; the
#   hardware-click rule stays off (WUBER_SURFACE_HW=on tries it). Allowed names, with a reason each: tests/surface/allow.lua.
# Prints ONE last line: "quick-check: PASS (<n> tests, <f> changed files, <s> s)" or "quick-check: FAIL: <what failed>"; exit 0 / 1.
# NOT the finish: the finish stage, the gauntlet, fresh-suite and every judged run stay the full suite and the full layout sweep.
# It does not run map.lua --check (ARCHITECTURE.md may be stale in a round) and writes no transcript.
dir=""; since="${QC_BASE:-}"; layout=0; build=0; list=0; surface="${QC_SURFACE:-auto}"; ratchet=1; plain="${QC_PLAIN:-1}"; usemap=1; lightsel=0
gates="${QC_GATES:-}"; [ -n "$gates" ] || { [ "${GITHUB_ACTIONS:-}" = true ] && gates=all || gates=scoped; }
while [ $# -gt 0 ]; do
  case "$1" in
    --since) since="$2"; shift ;;
    --layout) layout=1 ;;
    --build-map) build=1 ;;
    --list) list=1 ;;
    --surface) surface=1 ;;
    --no-surface) surface=0 ;;
    --no-ratchet) ratchet=0 ;;
    --no-map) usemap=0 ;;
    --light) lightsel=1 ;;
    --no-plain) plain=0 ;;
    --all-gates) gates=all ;;
    *) dir="$1" ;;
  esac
  shift
done
[ -n "$dir" ] || dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LUA="${WUBER_LUA:-${LUA:-lua5.1}}"
export WUBER_LAB_DIR="${WUBER_LAB_DIR:-$(cd "$(dirname "$0")/.." && pwd)/lab/WuberLab}"
JOBS="${QC_JOBS:-8}"
[ "$JOBS" -gt 8 ] && JOBS=8
CACHE="${QC_CACHE:-${TMPDIR:-/tmp}/wuber-qc-cache}"
cd "$dir" || { echo "quick-check: FAIL: no such directory $dir"; exit 1; }
tmp="tests/out/quick-check"
mkdir -p "$tmp"   # a folder every run reuses (no folder deletes); only its own files are removed below

if [ "$build" = 1 ]; then
  rm -f tests/out/coverage-map.*.txt
  for k in $(seq 1 "$JOBS"); do nice -n 10 "$LUA" tools/coverage-map.lua --shard "$k/$JOBS" > "tests/out/cm-$k.log" 2>&1 & done
  wait
  "$LUA" tools/coverage-map.lua --join "$JOBS" > tests/out/cm-join.log 2>&1 || { echo "quick-check: FAIL: coverage map join"; exit 1; }
  mkdir -p "$CACHE" && cp tests/out/coverage-map.txt "$CACHE/coverage-map.txt" && git rev-parse HEAD > "$CACHE/coverage-map.commit"
  echo "quick-check: coverage map built ($(wc -l < tests/out/coverage-map.txt) tests) and cached in $CACHE"
  exit 0
fi

rm -f "$tmp"/*.out "$tmp"/names-*.txt "$tmp"/cmd-*.sh "$tmp"/s-hits-*.tsv
start=$SECONDS
t0=$(date +%s.%N)

# is tests/<folder>/ one run.lua loads file by file? (the folder list is gone: run.lua finds every folder of tests/ itself, except those in its NOT_AUTO table)
folder_part() { [ -d "tests/$1" ] && ! awk '/NOT_AUTO = \{/,/\}/' tests/run.lua | grep -qw "$1"; }
# the changed files: against the base, the working tree, and untracked files
if [ -z "$since" ]; then git rev-parse --verify -q HEAD~1 >/dev/null && since="HEAD~1" || since="HEAD"; fi
diffbase=$(git merge-base "$since" HEAD 2>/dev/null) || diffbase="$since"
changed=$( { git diff --name-only "$diffbase" 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null; } | sort -u )
nchanged=$(printf '%s\n' "$changed" | grep -c .)
wfiles=$(printf '%s\n' "$changed" | grep -E '^Wuber/.*\.lua$')
# a locale file is data (words, no logic): it picks the locale and text fit tests (below), not every test that loaded it
locfiles=$(printf '%s\n' "$wfiles" | grep -E '^Wuber/Locales/')
codefiles=$(printf '%s\n' "$wfiles" | grep -vE '^Wuber/Locales/')
otherfiles=$(printf '%s\n' "$changed" | grep -E '^(tests/|Wuber/.*\.(toc|xml)$|Wuber/Media/)')

# the bookkeeping gates nothing they watch changed (tools/gates.lua --skip): their test-name starts and test parts are left out
gateskip=""; gateparts=""; gatenames=""
if [ "$gates" != all ] && [ -f tools/gates.lua ]; then
  gateskip=$("$LUA" tools/gates.lua --skip $changed 2>/dev/null)
  gatenames=$(printf '%s\n' "$gateskip" | sed -n 's/^gate: //p' | paste -sd' ' -)
  gateparts=$(printf '%s\n' "$gateskip" | sed -n 's/^part: //p')
fi

MAP=""
for c in "${QC_MAP:-}" "tests/out/coverage-map.txt" "$CACHE/coverage-map.txt"; do
  [ "$usemap" = 1 ] && [ -n "$c" ] && [ -f "$c" ] && { MAP="$c"; break; }
done

ALWAYS=( "every TOC file exists and parses" "tests/lib/files.lua accounts for every Wuber TOC file" "HAVE_UI is true:"
  "tools/check.lua passes:" "TOC order: SPEC3's list" "tools/map.lua lists" "module headers: every hook slot"
  "every Media texture the Lua names exists" "every effect sheet FX.lua names exists" "TOC metadata: Author"
  # whole-repo bookkeeping the coverage map cannot pick (they read files, they call no addon code); the two gates are still left
  # out when nothing they watch changed (tools/gates.lua --skip)
  "never mentions the lab" "b4 api gate" "guess ratchet" )
# --light (tools/pr-checks.sh's light gate): the ALWAYS list without the check.lua test (the gate runs check.lua itself), plus the
# whole-repo rule tests that turned most hosted runs red in 2.6.4 and 2.6.5 (job 5080: 30 of the last 60 red runs named one).
# Each is a fixed text a test name contains; together about 30 s. The effects table and probe gates (about 9 minutes) are not
# here: the coverage map picks the ones of the screens a change draws, when the pick is small.
LIGHT_RULES=( "every TOC file exists and parses" "tests/lib/files.lua accounts for every Wuber TOC file" "HAVE_UI is true:"
  "TOC order: SPEC3's list" "tools/map.lua lists" "module headers: every hook slot" "every Media texture the Lua names"
  "every effect sheet FX.lua names" "TOC metadata: Author" "never mentions the lab" "guess ratchet"
  "b4 api " "fakepins2 " "static surface:" "locale: every language file holds every key" "text fit coverage:" "-line warning"
  "lab auto coverage: every screen" "lab auto coverage: each ported row" )

cmds=()      # one shell command per job
chunklist=() # --list: each names chunk, its size, estimate and time limit
labels=()
notes=()
selnote=""
picked=""
parts=""
unmapped_files="$codefiles"
# the coverage map's picked tests as run.lua --names= commands (reads $sel and $tmp/names-*.txt)
add_map_chunks() {
  declare -gA chunk_est=()
  while read -r _ ci cs; do [ -n "$ci" ] && chunk_est[$ci]="$cs"; done < <(printf '%s\n' "$sel" | grep '^chunk: ')
  selnote=$(printf '%s\n' "$sel" | grep '^selected')
  picked=$(printf '%s\n' "$sel" | grep '^picked: ')
  unmapped_files=$(printf '%s\n' "$sel" | sed -n 's/^unmapped: //p')
  for f in $(printf '%s\n' "$sel" | sed -n 's/^nofilter: //p'); do notes+=("map has no test named like: $f"); done
  for nf in "$tmp"/names-*.txt; do
    [ -f "$nf" ] || continue
    i=$(basename "$nf" .txt); i=${i#names-}
    est="${chunk_est[$i]:-0}"; case "$est" in ''|*[!0-9]*) est=0 ;; esac
    cmds+=("timeout $((300 + 4 * est)) \"$LUA\" tests/run.lua --names=$nf > $tmp/n$i.out 2>&1"); labels+=("tests chunk $i")
    chunklist+=("chunk $i: $(grep -c . "$nf") tests, about $est s, limit $((300 + 4 * est)) s")
  done
}
if [ -n "$MAP" ]; then
  alw=(); for a in "${ALWAYS[@]}"; do alw+=("--always=$a"); done
  gsk=(); while IFS= read -r p; do [ -n "$p" ] && gsk+=("--skip-prefix=$p"); done < <(printf '%s\n' "$gateskip" | sed -n 's/^prefix: //p')
  CHUNK_SECS="${QC_CHUNK_SECS:-240}"
  case "$CHUNK_SECS" in ''|*[!0-9]*|0) CHUNK_SECS=240 ;; esac
  sel=$("$LUA" tools/quick-select.lua --map="$MAP" --out="$tmp" --jobs=$((JOBS - 1)) --chunk-secs="$CHUNK_SECS" --max-chunks=64 --times=tests/fixtures/test-times.txt "${alw[@]}" "${gsk[@]}" $wfiles)
  add_map_chunks
elif [ "$usemap" = 0 ] && [ "$lightsel" = 1 ]; then
  # --light: (2) the coverage map's tests, only when they are few and the map is recent; else the old --no-map selection
  LMAP=""
  for c in "${QC_MAP:-}" "tests/out/coverage-map.txt" "$CACHE/coverage-map.txt"; do
    [ -n "$c" ] && [ -f "$c" ] && { LMAP="$c"; break; }
  done
  LMAP_SECS="${QC_LIGHT_MAP_SECS:-150}"; case "$LMAP_SECS" in ''|*[!0-9]*) LMAP_SECS=150 ;; esac
  LMAP_DAYS="${QC_LIGHT_MAP_DAYS:-14}"; case "$LMAP_DAYS" in ''|*[!0-9]*) LMAP_DAYS=14 ;; esac
  if [ -z "$codefiles" ]; then
    notes+=("--light: no changed Wuber/ code file, so no coverage map tests")
  elif [ -z "$LMAP" ]; then
    notes+=("--light: no coverage map, so only the tests of the changed files (bash tools/quick-check.sh --build-map builds it)")
  elif [ -n "$(find "$LMAP" -mtime +"$LMAP_DAYS" 2>/dev/null)" ]; then
    notes+=("--light: the coverage map is older than $LMAP_DAYS days, so only the tests of the changed files (bash tools/quick-check.sh --build-map)")
  else
    gsk=(); while IFS= read -r p; do [ -n "$p" ] && gsk+=("--skip-prefix=$p"); done < <(printf '%s\n' "$gateskip" | sed -n 's/^prefix: //p')
    sel=$("$LUA" tools/quick-select.lua --map="$LMAP" --out="$tmp" --jobs=$((JOBS - 1)) --chunk-secs=240 --max-chunks=64 --times=tests/fixtures/test-times.txt "${gsk[@]}" $wfiles)
    # the whole pick's estimate: the sum of its chunks ("selected ... about S s" is the longest chunk)
    lest=$(printf '%s\n' "$sel" | awk '/^chunk: / { t += $3 } END { printf "%d", t }')
    if [ -n "$lest" ] && [ "$lest" -le "$LMAP_SECS" ]; then
      add_map_chunks
      notes+=("--light: the coverage map's tests ran (about $lest s, the limit is $LMAP_SECS s)")
    else
      rm -f "$tmp"/names-*.txt
      notes+=("--light: the coverage map's pick is about ${lest:-?} s, over $LMAP_SECS s: only the tests of the changed files; the hosted suite runs the rest")
      [ -n "$(printf '%s\n' "$sel" | grep '^picked: ')" ] && picked=$(printf '%s\n' "$sel" | grep '^picked: ')
    fi
  fi
elif [ "$usemap" = 0 ]; then
  notes+=("--no-map: only the tests of the changed files; the hosted suite runs the rest")
else
  notes+=("no coverage map: file-name map only (bash tools/quick-check.sh --build-map builds it)")
  for k in "${!ALWAYS[@]}"; do
    cmds+=("timeout 120 \"$LUA\" tests/run.lua \"${ALWAYS[$k]}\" > $tmp/f$k.out 2>&1"); labels+=("${ALWAYS[$k]}")
  done
fi
# --light: (1) the cheap whole-repo rule tests, by exact name from tests/fixtures/test-times.txt, in one run.lua process (names the
# map already picked are left out; a bookkeeping gate nothing it watches changed is left out, as above)
if [ "$lightsel" = 1 ] && [ -f tests/fixtures/test-times.txt ]; then
  rulepat="$tmp/rules-pat.txt"; rulenames="$tmp/names-r.txt"
  printf '%s\n' "${LIGHT_RULES[@]}" > "$rulepat"
  cut -f2- tests/fixtures/test-times.txt | tr -d '\r' | grep -F -f "$rulepat" | sort -u > "$rulenames.all"
  cat "$tmp"/names-[0-9]*.txt > "$rulenames.seen" 2>/dev/null
  awk -v P="$(printf '%s\n' "$gateskip" | sed -n 's/^prefix: //p')" -v S="$rulenames.seen" 'BEGIN { n = split(tolower(P), pp, "\n")
      while ((getline x < S) > 0) seen[x] = 1 }
    { l = tolower($0); for (i = 1; i <= n; i++) if (pp[i] != "" && index(l, pp[i]) == 1) next; if (!($0 in seen)) print }' "$rulenames.all" > "$rulenames"
  rm -f "$rulenames.all" "$rulenames.seen" "$rulepat"
  if [ -s "$rulenames" ]; then
    cmds+=("timeout 600 \"$LUA\" tests/run.lua --names=$rulenames > $tmp/nr.out 2>&1"); labels+=("rule tests")
    chunklist+=("rules: $(grep -c . "$rulenames") whole-repo rule tests")
    notes+=("--light: $(grep -c . "$rulenames") whole-repo rule tests (LIGHT_RULES)")
  fi
fi
# --light: (3) the effects table tests (tests/buttons: every control has a row and does what its row says) of the screens a
# changed Wuber/UI/Settings, UI/Rider or UI/Driver file draws, when their test-times estimate is at most QC_LIGHT_EFFECTS_SECS
# (default 150); a shared UI file (Kit, Fold, Window ...) or a bigger set is left to the hosted suite. One run.lua process.
if [ "$lightsel" = 1 ] && [ -f tests/fixtures/test-times.txt ]; then
  effpre=$(for f in $codefiles; do case "$f" in
      Wuber/UI/Settings/*) echo "buttons settings" ;;
      Wuber/UI/Rider/*) echo "buttons rider" ;;
      Wuber/UI/Driver/*[Ee]arn*) echo "buttons earnings" ;;
      Wuber/UI/Driver/*) echo "buttons driver" ;;
    esac; done | sort -u)
  if [ -n "$effpre" ]; then
    EFF_SECS="${QC_LIGHT_EFFECTS_SECS:-150}"; case "$EFF_SECS" in ''|*[!0-9]*) EFF_SECS=150 ;; esac
    effnames="$tmp/names-e.txt"
    tr -d '\r' < tests/fixtures/test-times.txt | awk -F'\t' -v P="$effpre" 'BEGIN { n = split(P, pp, "\n") }
      index($2, "effects table") { for (i = 1; i <= n; i++) { c = substr($2, length(pp[i]) + 1, 1)
        if (index($2, pp[i]) == 1 && (c == ":" || c ~ /[0-9]/)) { print; break } } }' > "$effnames.t"
    eest=$(awk -F'\t' '{ t += $1 } END { printf "%d", t }' "$effnames.t")
    if [ "$eest" -le "$EFF_SECS" ]; then
      cut -f2- "$effnames.t" | grep -vxF -f <(cat "$tmp"/names-[0-9]*.txt 2>/dev/null; echo "-") > "$effnames"
      if [ -s "$effnames" ]; then
        cmds+=("timeout 600 \"$LUA\" tests/run.lua --names=$effnames > $tmp/ne.out 2>&1"); labels+=("effects table tests")
        chunklist+=("effects: $(grep -c . "$effnames") effects table tests ($(printf '%s' "$effpre" | paste -sd, -)), about $eest s")
        notes+=("--light: the effects table tests of $(printf '%s' "$effpre" | paste -sd, -) (about $eest s)")
      fi
    else
      notes+=("--light: the effects table tests of $(printf '%s' "$effpre" | paste -sd, -) are about $eest s, over $EFF_SECS s: left to the hosted suite")
    fi
    rm -f "$effnames.t"
  fi
fi
# a changed test in one of the folders run.lua loads file by file (tests/r49/..._test.lua): run.lua --files= takes it as <folder>/<name>
foldertests=""; restfiles=""
for f in $otherfiles; do
  if [[ "$f" =~ ^tests/([A-Za-z0-9_]+)/([A-Za-z0-9_]+_test)\.lua$ ]] && folder_part "${BASH_REMATCH[1]}"; then
    [ -f "$f" ] && foldertests="$foldertests${BASH_REMATCH[1]}/${BASH_REMATCH[2]},"
  else restfiles="$restfiles $f"; fi
done
# the file-name map (tools/tests-for.lua) for what the coverage map cannot say
tf=$("$LUA" tools/tests-for.lua --quiet $unmapped_files $restfiles 2>&1)
if printf '%s' "$tf" | grep -q "full suite needed"; then
  notes+=("FULL SUITE NEEDED: $(printf '%s\n' $restfiles | grep -E '^tests/(run|lib/|harness|fixtures/|transcripts/)' | head -3 | tr '\n' ' ')changed test machinery")
fi
parts=$(printf '%s\n' "$tf" | sed -n 's/^tests: --files=//p')
# a changed Wuber file's own test parts too (its Test: line, the part named for it, a part that names its module): the map says what ran
# its code, this says what is written for it
if [ -n "$codefiles" ]; then
  sp=$("$LUA" tools/tests-for.lua --quiet --strict $codefiles 2>&1 | sed -n 's/^tests: --files=//p')
  [ -n "$sp" ] && parts="${parts:+$parts,}$sp"
fi
# every small test part whose text names the file (FlightPins, Trips ...): the tests the map cannot see (a test that made a world and
# called nothing after its boot) are found by their words; a word that names more than 15 parts (Window, Base) is left to the map
for f in $codefiles; do
  b=$(basename "$f" .lua)
  hits=$(grep -rlw --include='*.lua' "$b" tests 2>/dev/null | grep -v -E '^tests/(out|lib|hunt|fixtures|transcripts|layout|preview|rec)/|^tests/(run|harness)' )
  [ "$(printf '%s\n' "$hits" | grep -c .)" -gt 15 ] && continue
  for h in $hits; do
    if [[ "$h" =~ ^tests/([A-Za-z0-9_]+)/([A-Za-z0-9_]+_test)\.lua$ ]] && folder_part "${BASH_REMATCH[1]}"; then parts="${parts:+$parts,}${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
    elif [[ "$h" =~ ^tests/([A-Za-z0-9_/]+)\.lua$ ]] && grep -q "\"${BASH_REMATCH[1]}\"" tests/run.lua; then parts="${parts:+$parts,}${BASH_REMATCH[1]}"; fi
  done
done
# the locale and text fit tests: tests/locale/, tests/localisation/, a test named for a locale, a fit, a glyph or a font, and
# every test that reads the locale files
if [ -n "$locfiles" ]; then
  nloc=0
  for h in $( { ls tests/locale/*_test.lua tests/localisation/*_test.lua tests/*/*{locale,fit,glyph,font}*_test.lua 2>/dev/null
      grep -lE 'Wuber/Locales|LocalePacks' tests/*/*_test.lua 2>/dev/null; } | sort -u ); do
    if [[ "$h" =~ ^tests/([A-Za-z0-9_]+)/([A-Za-z0-9_]+_test)\.lua$ ]] && folder_part "${BASH_REMATCH[1]}"; then
      parts="${parts:+$parts,}${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"; nloc=$((nloc + 1))
    fi
  done
  notes+=("locale files changed: $nloc locale and text fit test files (the coverage map is not used for them)")
fi
if [ -n "$foldertests" ]; then parts="$foldertests$parts"; fi
parts=$(printf '%s' "$parts" | tr ',' '\n' | grep . | sort -u | paste -sd, -)
# a gate test part nothing it watches changed: left to the hosted suite (tools/gates.lua)
if [ -n "$gateparts" ] && [ -n "$parts" ]; then
  parts=$(printf '%s' "$parts" | tr ',' '\n' | grep -vxF -f <(printf '%s\n' "$gateparts") | paste -sd, -)
fi
[ -n "$gatenames" ] && notes+=("gates not run here (nothing they watch changed; the hosted suite runs them): $gatenames")
# the surface group: the same selected tests again with the guard on (a copy of each --names= / --files= command, its own .out)
case "$surface" in
  0|off) surface=0 ;;
  1|on) surface=1 ;;
  *) surface=0; [ -n "$wfiles" ] && surface=1; printf '%s\n' "$otherfiles" | grep -qE '^tests/(surface|harness|fixtures/surface)' && surface=1 ;;
esac
[ -f tests/surface-guard.lua ] || surface=0
# a whole test part gets 600 s; WUBER_QUICK_PART_TIMEOUT raises it where the machine is slow and the change is large
# (the hosted job: a pull request that touches the test machinery runs every part, guarded, with --no-plain)
PART_TIMEOUT="${WUBER_QUICK_PART_TIMEOUT:-600}"
case "$PART_TIMEOUT" in ''|*[!0-9]*) PART_TIMEOUT=600 ;; esac
if [ -n "$parts" ]; then
  IFS=',' read -r -a _parts <<< "$parts"
  # three chunks a process slot: the queue below keeps JOBS busy, so one slow chunk no longer holds the others up (job 4573:
  # JOBS chunks of whole parts, dealt round robin, left one long chunk running alone on the hosted runner)
  nchunks=$((JOBS * 3))
  [ "${#_parts[@]}" -lt "$nchunks" ] && nchunks="${#_parts[@]}"
  if [ "$nchunks" -le 1 ]; then
    cmds+=("timeout $PART_TIMEOUT \"$LUA\" tests/run.lua --files=$parts > $tmp/p.out 2>&1"); labels+=("test parts $parts")
  else
    declare -a _chunks
    for idx in "${!_parts[@]}"; do
      c=$((idx % nchunks))
      _chunks[$c]="${_chunks[$c]:+${_chunks[$c]},}${_parts[$idx]}"
    done
    for c in "${!_chunks[@]}"; do
      k=$((c + 1))
      cmds+=("timeout $PART_TIMEOUT \"$LUA\" tests/run.lua --files=${_chunks[$c]} > $tmp/p$k.out 2>&1"); labels+=("test parts ${_chunks[$c]}")
    done
  fi
fi
if [ "$surface" = 1 ]; then
  for k in "${!cmds[@]}"; do
    case "${cmds[$k]}" in
      *"tests/run.lua --names="*|*"tests/run.lua --files="*)
        twin="${cmds[$k]//> $tmp\//> $tmp/s-}"
        cmds+=("WUBER_SURFACE=1 WUBER_SURFACE_LOG=$tmp/s-hits-$k.tsv $twin"); labels+=("surface of ${labels[$k]}") ;;
    esac
  done
fi
# --no-plain: drop the plain test runs (the surface twins above stay); the caller runs every test plain elsewhere
case "$plain" in 0|off|no) plain=0 ;; *) plain=1 ;; esac
if [ "$plain" = 0 ]; then
  _c=(); _l=()
  for k in "${!cmds[@]}"; do
    case "${cmds[$k]}" in
      "WUBER_SURFACE=1 "*) ;;
      *"tests/run.lua "*) continue ;;
    esac
    _c+=("${cmds[$k]}"); _l+=("${labels[$k]}")
  done
  cmds=("${_c[@]}"); labels=("${_l[@]}")
  if [ "$surface" = 1 ]; then notes+=("plain run left out (--no-plain): the selected tests ran only with the surface guard")
  else notes+=("plain run left out (--no-plain) and the surface group is off: no test ran here, only the checks"); fi
fi
cmds+=("\"$LUA\" tools/check.lua > $tmp/check.out 2>&1"); labels+=("tools/check.lua")
# ARCHITECTURE.md is generated by the maintainer after the last merge: a branch that touches it fails here (tools/arch-guard.lua)
cmds+=("\"$LUA\" tools/arch-guard.lua --base origin/main > $tmp/arch.out 2>&1"); labels+=("tools/arch-guard.lua")
# a W.L wrap the base has and the branch lost (tools/unwrap-check.py --lost-only): a translated client would read English there
if [ -n "$wfiles" ] && [ -f tools/unwrap-check.py ]; then
  PY="${PYTHON:-python}"; command -v "$PY" >/dev/null 2>&1 || PY=python3
  cmds+=("\"$PY\" tools/unwrap-check.py . --base origin/main --lost-only > $tmp/unwrap.out 2>&1"); labels+=("tools/unwrap-check.py")
fi
# the click-path ratchet (Fable item 5): a test that clicks by calling OnClick skips the hit test; its count may only fall
if [ "$ratchet" = 1 ] && [ -f tools/click-ratchet.lua ]; then cmds+=("\"$LUA\" tools/click-ratchet.lua > $tmp/ratchet.out 2>&1"); labels+=("tools/click-ratchet.lua"); fi

if [ "$list" = 1 ]; then
  echo "changed since $since: $nchanged files; map: ${MAP:-none}"; echo "$selnote"; for n in "${notes[@]}"; do echo "note: $n"; done
  echo "parts: ${parts:-none}"; for c in "${chunklist[@]}"; do echo "$c"; done; cat "$tmp"/names-*.txt 2>/dev/null; exit 0
fi

# run them, at most JOBS at once
pids=(); running=0
for k in "${!cmds[@]}"; do
  [ "$running" -ge "$JOBS" ] && { wait -n; running=$((running - 1)); }
  ( eval "${cmds[$k]}" ) & pids[$k]=$!
  running=$((running + 1))
done
bad=(); ntests=0
for k in "${!cmds[@]}"; do
  wait "${pids[$k]}"; rc=$?
  if [ "${labels[$k]}" = "tools/check.lua" ] && [ $rc -ne 0 ]; then bad+=("tools/check.lua"); echo "--- tools/check.lua"; grep -v "^lab:" "$tmp/check.out" | tail -15; fi
  if [ "${labels[$k]}" = "tools/click-ratchet.lua" ] && [ $rc -ne 0 ]; then bad+=("tools/click-ratchet.lua: a test clicks without the hit test"); echo "--- tools/click-ratchet.lua"; cat "$tmp/ratchet.out"; fi
  if [ "${labels[$k]}" = "tools/unwrap-check.py" ] && [ $rc -ne 0 ]; then bad+=("tools/unwrap-check.py: a W.L wrap of the base is lost"); echo "--- tools/unwrap-check.py"; cat "$tmp/unwrap.out"; fi
  if [ "${labels[$k]}" = "tools/arch-guard.lua" ] && [ $rc -ne 0 ]; then bad+=("tools/arch-guard.lua: the branch changes ARCHITECTURE.md"); echo "--- tools/arch-guard.lua"; cat "$tmp/arch.out"; fi
done
# collect the test outputs (n*.out chunks, f*.out filters, p*.out parts)
for o in "$tmp"/n*.out "$tmp"/f*.out "$tmp"/p*.out; do
  [ -f "$o" ] || continue
  p=$(sed -n 's/^\([0-9]*\) passed, \([0-9]*\) failed.*/\1 \2/p' "$o" | tail -1)
  np=${p% *}; nf=${p#* }
  ntests=$((ntests + ${np:-0}))
  # (a part whose only selected test is pending, e.g. "0 passed, 0 failed, 1 pending", ran fine: not a failure)
  npend=$(sed -n 's/^[0-9]* passed, [0-9]* failed, \([0-9]*\) pending.*/\1/p' "$o" | tail -1)
  if [ -z "$p" ] || [ "${nf:-1}" != 0 ] || { [ "${np:-0}" = 0 ] && [ "${npend:-0}" = 0 ]; }; then
    b=$(basename "$o" .out); case "$b" in n*) b="tests chunk ${b#n}";; f*) b="whole-repo test ${b#f}";; p*) b="test parts ${b#p}";; esac; bad+=("$b"); echo "--- $o"; grep -v "^PASS" "$o" | head -15
  fi
done
# the surface group's outputs: a failing test here (and not in the plain run) is a guard hit; they do not count in ntests
nsurf=0
for o in "$tmp"/s-n*.out "$tmp"/s-p*.out; do
  [ -f "$o" ] || continue
  p=$(sed -n 's/^\([0-9]*\) passed, \([0-9]*\) failed.*/\1 \2/p' "$o" | tail -1)
  np=${p% *}; nf=${p#* }
  nsurf=$((nsurf + ${np:-0}))
  if [ -z "$p" ] || [ "${nf:-1}" != 0 ]; then
    bad+=("surface: $(basename "$o" .out | sed 's/^s-//')"); echo "--- surface group $o (the guard's lines say API name and file:line)"; grep -v "^PASS" "$o" | head -15
  fi
done
[ "$surface" = 1 ] && notes+=("surface group: $nsurf tests ran again with WUBER_SURFACE=1")
[ "$plain" = 0 ] && ntests=$nsurf
secs=$(awk "BEGIN{printf \"%.1f\", $(date +%s.%N) - $t0}")

if [ "$layout" = 1 ]; then
  LAYOUT_TIMEOUT="${WUBER_LAYOUT_TIMEOUT:-1800}"
  case "$LAYOUT_TIMEOUT" in ''|*[!0-9]*) LAYOUT_TIMEOUT=1800 ;; esac
  scope=$("$LUA" tools/quick-select.lua --layout-scope $wfiles)
  case "$scope" in
    none*) notes+=("layout: no Wuber file changed, nothing to draw") ;;
    narrow*) notes+=("layout: only the screens of the changed files (--quick)")
      lo=$(timeout "$LAYOUT_TIMEOUT" "$LUA" tools/layout-check.lua --quick --files $wfiles 2>&1 | tail -4)
      printf '%s\n' "$lo" | grep -q "GAUNTLET layout result=pass\|nothing to check" || { bad+=("layout"); echo "--- layout"; printf '%s\n' "$lo"; } ;;
    *) notes+=("layout: a shared UI file changed ($scope): the FULL sweep")
      lo=$(timeout "$LAYOUT_TIMEOUT" "$LUA" tools/layout-check.lua 2>&1 | tail -4)
      printf '%s\n' "$lo" | grep -q "GAUNTLET layout result=pass" || { bad+=("layout"); echo "--- layout"; printf '%s\n' "$lo"; } ;;
  esac
  secs=$(awk "BEGIN{printf \"%.1f\", $(date +%s.%N) - $t0}")
fi
for n in "${notes[@]}"; do echo "note: $n"; done
[ -n "$selnote" ] && echo "$selnote"
[ -n "$picked" ] && echo "$picked"
if [ ${#bad[@]} -gt 0 ]; then
  ( IFS=';'; echo "quick-check: FAIL: ${bad[*]}" )
  exit 1
fi
echo "quick-check: PASS ($ntests tests, $nchanged changed files, $secs s)"
