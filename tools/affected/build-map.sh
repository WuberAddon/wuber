#!/bin/bash
# tools/affected/build-map.sh: makes tests/fixtures/affected-map.txt, the list of what every test file uses (tools/affected/README.md).
#   bash tools/affected/build-map.sh [--jobs J] [--shards N]        all of it: N shards, J at a time (default 3 and 48), then the join
#   bash tools/affected/build-map.sh --shard K/N                    one shard: tests/out/affected/record-K-of-N.txt (the hosted runs)
#   bash tools/affected/build-map.sh --join N [folder]              the join of the N shards' records in that folder
# The suite's whole time once (about 4 hours of one core). The run proves nothing: its failures only make a test file "unsure".
# It runs with what an ordinary pull request's hosted suite sets, so it takes the same road through the tests.
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 2
LUA="${WUBER_LUA:-lua5.1}"
out="tests/out/affected"
jobs=3; shards=48; one=""; join=""; from="$out"
while [ $# -gt 0 ]; do
  case "$1" in
    --jobs) jobs="$2"; shift ;;
    --shards) shards="$2"; shift ;;
    --shard) one="$2"; shift ;;
    --join) join="$2"; shift; [ -n "${2:-}" ] && { from="$2"; shift; } ;;
    *) echo "build-map: unknown option $1"; exit 2 ;;
  esac
  shift
done
mkdir -p "$out"
if [ -f tools/cpu-friendly.sh ]; then . tools/cpu-friendly.sh; friendly_lower >/dev/null 2>&1; fi
export WUBER_LOGIN_MEM_WARN=1 WUBER_FLOOR_SEEDS=2 WUBER_PR_DIET=1
shard() { # K N
  local rec="$out/record-$1-of-$2.txt" log="$out/record-$1-of-$2.log"
  rm -f "$rec"
  "$LUA" tools/affected/record.lua "--out=$rec" --shard "$1/$2" > "$log" 2>&1
  if [ "$(tail -n 1 "$rec" 2>/dev/null)" != end ]; then
    echo "build-map: shard $1/$2 left no whole record:"; tail -n 5 "$log"
    rm -f "$rec"
    return 1
  fi
  echo "build-map: shard $1/$2: $(tail -n 1 "$log")" | cut -c1-200
}
joined() { "$LUA" tools/affected/select.lua --join "$1" "$2"; }
if [ -n "$one" ]; then shard "${one%/*}" "${one#*/}"; exit $?; fi
if [ -n "$join" ]; then joined "$join" "$from"; exit $?; fi
rm -f "$out"/record-*.txt
running=0; bad=0
for k in $(seq 1 "$shards"); do
  [ "$running" -ge "$jobs" ] && { wait -n || bad=1; running=$((running - 1)); }
  shard "$k" "$shards" & running=$((running + 1))
done
while [ "$running" -gt 0 ]; do wait -n || bad=1; running=$((running - 1)); done
[ "$bad" = 0 ] || { echo "build-map: FAIL: a shard left no record; no map is written"; exit 1; }
joined "$shards" "$out"
