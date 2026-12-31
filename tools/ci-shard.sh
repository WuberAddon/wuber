#!/bin/bash
# One shard of the suite for CI (.github/workflows/ci.yml): runs tests/run.lua --shard K/N (the same split as
# tools/suite-par.sh, balanced by tests/fixtures/test-times.txt), keeps its log and writes the names of its
# failing tests, one per line, to tests/out/failed-K-of-N.txt (empty file = none failed).
# And tests/out/times-K-of-N.txt: the seconds each of its tests took.
# Usage: tools/ci-shard.sh K N        Lua is $WUBER_LUA, else lua5.1.   A filter may follow: tools/ci-shard.sh K N "text"
# A pull request into a long branch (tools/long-branches.txt) runs only the test files its change can touch, split over the same N
# shards (tools/affected/pick.sh, tools/affected/README.md); main, forks, release branches, pushes, nightly runs and runs by hand
# run every test, as before. Every shard of a run must make the same choice: each leaves an empty file named after its choice
# (tests/out/failed-pick.<sum>.K-of-N.txt), and all-checks compares them (tools/affected/agree.sh).
# Exit: the shard's own exit code, or 2 when the shard died without printing its "shard K/N:" summary line.
k="$1"; n="$2"; shift 2
LUA="${WUBER_LUA:-lua5.1}"
export WUBER_LAB_DIR="${WUBER_LAB_DIR:-$(cd "$(dirname "$0")/.." && pwd)/lab/WuberLab}"
cd "$(dirname "$0")/.." || exit 2
mkdir -p tests/out
log="tests/out/shard-$k-of-$n.log"
list="tests/out/failed-$k-of-$n.txt"
start=$SECONDS
pick=as-before; only=()
[ $# = 0 ] && { pick=$(bash tools/affected/pick.sh); pickcode=$?; }
if [ "${pickcode:-0}" != 0 ]; then
  echo "ci-shard: shard $k/$n did not run: it could not find out which tests this change needs ($pick)"
  echo "SHARD $k/$n DID NOT RUN (the choice of tests failed; run the job again)" > "$list"
  exit 2
fi
case "$pick" in
  as-before) ;;
  some\ *)
    read -r _ parts times <<< "$pick"
    # the times are told to this process alone (no environment variable: a test that makes a plan of its own must not see them, and
    # nothing in front of tests/run.lua: about 17 test files start the Lua that arg[-1] names)
    only=("--files=$(paste -sd, "$parts")" "--times=$times")
    echo "ci-shard: only the $(grep -c . "$parts") test files this change can touch"
    : > "tests/out/failed-pick.$(cat "$parts" "$times" | cksum | tr -dc '0-9').$k-of-$n.txt" ;;
  *)
    echo "ci-shard: every test (${pick#all })"
    : > "tests/out/failed-pick.all.$k-of-$n.txt" ;;
esac
"$LUA" tests/run.lua "$@" "${only[@]}" --shard "$k/$n" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}
grep -E '^FAIL  ' "$log" | sed 's/^FAIL  //' > "$list"
# what each test took here, "number<tab>seconds<tab>name": tools/hosted-times.py joins them (and sees that every test ran in one shard)
awk -F'\t' '$1 == "T" { print $2 "\t" $5 "\t" $6 } $1 == "E" { print "of\t" $2 }' "tests/out/results.$k-of-$n.txt" > "tests/out/times-$k-of-$n.txt" 2>/dev/null
if ! grep -qE "^shard $k/$n: [0-9]+ passed, [0-9]+ failed" "$log"; then
  echo "ci-shard: shard $k/$n did not finish (no summary line, exit $code)"
  echo "SHARD $k/$n DID NOT FINISH (exit $code)" >> "$list"
  [ "$code" = 0 ] && code=2
fi
echo "ci-shard: shard $k/$n: exit $code, $(grep -c . "$list") failing, $((SECONDS - start)) s"
exit $code
