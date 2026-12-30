#!/bin/bash
# tools/affected/pick.sh: which test files does this hosted run need? For tools/ci-shard.sh only.
# Prints one line and exits 0:
#   as-before           not a pull request into a long branch (tools/long-branches.txt), or a release branch: nothing changes
#   all <why>           a pull request into a long branch that needs the whole suite
#   some <file> <times> the test files are in <file>, one a line; <times>: the test times to split them by, or - for none
# Exit 3: it could not find out (the first parent could not be fetched). The shard must then fail, not guess: the shards of a run
# share the tests out between them, and one that chose otherwise than the rest could leave a test to nobody.
# The pull request is read from the run's own event file (GITHUB_EVENT_PATH): in this repository the pull_request event, in the
# overflow repository the inputs of its run (tools/ci-overflow/split.yml). The map is the BASE's (the merge commit's first
# parent), so a pull request that brings a new map is not judged by it.
cd "$(dirname "$0")/../.." || exit 3
LUA="${WUBER_LUA:-lua5.1}"
PY=$(command -v python3 || command -v python)
out=tests/out/affected-pick
if [ -z "${GITHUB_EVENT_PATH:-}" ] || [ ! -f "$GITHUB_EVENT_PATH" ] || [ -z "$PY" ]; then echo as-before; exit 0; fi
facts=$("$PY" -B - "$GITHUB_EVENT_PATH" <<'PYEOF' | tr -d '\r'
import json
import sys
sys.path.insert(0, "tools/ci-overflow")
from common import long_branches
with open(sys.argv[1], encoding="utf-8") as fh:
    e = json.load(fh)
pr, given = e.get("pull_request"), e.get("inputs") or {}
base = head = ""
if pr:
    base, head = pr["base"]["ref"], pr["head"]["ref"]
    same = (pr["head"].get("repo") or {}).get("full_name") == pr["base"]["repo"]["full_name"]
elif given.get("event") == "pull_request":
    base, head, same = given.get("base_ref") or "", given.get("head_ref") or "", True  # (a fork's run never goes there)
if base not in long_branches() or head.startswith("release/"):
    print("as-before")
elif not same:
    print("all a pull request from another repository")
else:
    print("ask")
PYEOF
)
case "$facts" in
  as-before|all\ *) echo "$facts"; exit 0 ;;
  ask) ;;
  *) echo "all the event file could not be read"; exit 0 ;;
esac
# several shards ask at once in one checkout: the first one finds out, the others wait for its answer
mkdir -p tests/out
if ! mkdir "$out" 2>/dev/null; then
  for _ in $(seq 1 600); do [ -f "$out/answer" ] && break; sleep 0.5; done
  [ -f "$out/answer" ] || { echo "affected: the first shard gave no answer" >&2; exit 3; }
  cat "$out/answer"
  exit "$(cat "$out/code")"
fi
answer() { echo "${2:-0}" > "$out/code"; printf '%s\n' "$1" > "$out/answer.tmp"; mv "$out/answer.tmp" "$out/answer"; printf '%s\n' "$1"; exit "${2:-0}"; }
sha=$(git rev-parse HEAD)
for try in 1 2 3 4 5; do
  git rev-parse -q --verify "HEAD^1^{commit}" >/dev/null && break
  [ -f "$(git rev-parse --git-path shallow)" ] || break # (the whole history is here: there is no parent)
  git fetch -q --no-tags --depth=2 origin "$sha" >&2 || sleep $((try * ${WUBER_PICK_WAIT:-5}))
done
if ! git rev-parse -q --verify "HEAD^1^{commit}" >/dev/null; then
  [ -f "$(git rev-parse --git-path shallow)" ] && answer "affected: the first parent of $sha could not be fetched" 3
  answer "all the tested commit has no parent"
fi
git rev-parse -q --verify "HEAD^2^{commit}" >/dev/null || answer "all the tested commit is no merge commit"
# what decides which tests run, and how, is no test's dependency: a change to it is proven by the whole suite
own=$(git diff --name-only HEAD^1 HEAD -- tools/affected tools/ci-shard.sh tools/ci-overflow tools/long-branches.txt tools/branch-base.sh \
  tests/safety-tests.txt .github | head -n 1) || answer "affected: the change could not be read" 3
[ -z "$own" ] || answer "all the choice of tests or the workflows changed: $own"
git show "HEAD^1:tests/fixtures/affected-map.txt" > "$out/map.txt" 2>/dev/null || answer "all the base has no map"
said=$("$LUA" tools/affected/select.lua --map="$out/map.txt" --out="$out/parts.txt" --why 2>&1 | tr -d '\r')
printf '%s\n' "$said" > "$out/why.txt"
last=$(printf '%s\n' "$said" | tail -n 1)
case "$last" in
  "affected: all: "*) answer "all ${last#affected: all: }" ;;
  "affected: could not tell: "*) answer "all could not tell: ${last#affected: could not tell: }" ;;
  "affected: "[0-9]*" of "[0-9]*" test files") ;;
  *) answer "affected: the selection broke: $last" 3 ;; # (killed, out of memory: another shard may get further)
esac
parts=$(paste -sd, "$out/parts.txt")
[ "${#parts}" -lt 100000 ] || answer "all nearly every test file is picked" # (one argument holds 128 KB)
# their recorded times, so that the shards share these tests evenly and not the whole suite
if ! WUBER_LIST_PARTS=1 "$LUA" tests/run.lua --files="$parts" > "$out/listing.txt" 2>&1; then
  answer "all the picked test files could not be listed"
fi
"$LUA" tools/affected/select.lua --times="$out/listing.txt" --out="$out/times.txt" >&2 || answer "all the picked tests could not be timed"
echo "affected: ${last#affected: }; the largest causes:" >&2
grep -E '^ *[0-9]+  ' "$out/why.txt" | head -n 12 >&2
answer "some $out/parts.txt $out/times.txt"
