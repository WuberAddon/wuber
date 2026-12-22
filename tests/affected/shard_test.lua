-- tests/affected/shard_test.lua: tools/ci-shard.sh, tools/affected/pick.sh and agree.sh from end to end, on a throwaway repository with a
-- small test runner: which tests do the shards of a hosted run share out? A pull request into a long branch shares the picked ones,
-- everything else the whole list, and a shard that cannot find out fails instead of guessing.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local WINDOWS = package.config:sub(1, 1) == "\\"
local function exists(p) local h = io.open(p, "rb") if h then h:close() end return h ~= nil end
local BASH = os.getenv("WUBER_BASH")
if not BASH or BASH == "" then
	BASH = "bash"
	for _, v in ipairs(WINDOWS and { "ProgramFiles", "ProgramW6432", "ProgramFiles(x86)" } or {}) do
		local p = (os.getenv(v) or "?") .. "\\Git\\bin\\bash.exe"
		if exists(p) then BASH = p break end
	end
end
-- (four shards run at once in one checkout, tools/ci-shard.sh: every process works in a folder of its own)
local ID = "affected-shard-" .. os.time() .. "-" .. tostring({}):gsub("%W", ""):sub(-10)
local SCRIPT = T.dir .. "/out/" .. ID .. ".sh"
local function bash(text)
	local f = assert(io.open(SCRIPT, "wb"))
	f:write(text)
	f:close()
	local run = '"' .. BASH .. '" "' .. SCRIPT .. '" 2>&1'
	local p = assert(io.popen(WINDOWS and ('"' .. run .. '"') or run))
	local out = p:read("*a")
	p:close()
	os.remove(SCRIPT)
	return out:gsub("\r", "")
end

local RUN = [[
local parts = { "safe/ride_test", "t/one_test", "t/two_test", "t/new_test" }
local only, k, n
for i, a in ipairs(arg) do
	only = a:match("^%-%-files=(.*)$") or only
	if a:find("^%-%-times=") and k == nil and os.getenv("WUBER_LIST_PARTS") ~= "1" then print("told " .. arg[1] .. " " .. a) end
	if a == "--shard" then k, n = arg[i + 1]:match("(%d+)/(%d+)") end
end
local i = 0
-- about 17 test files start the Lua that arg[-1] names: it must be the interpreter, whatever the shard was told
if arg[-1] ~= (os.getenv("WUBER_LUA") or "lua5.1") then print("PASS  test of ... arg[-1] is no Lua: " .. tostring(arg[-1])) end
if os.getenv("WUBER_PLAN_TIMES") then print("PASS  test of ... a test sees the plan's times") end
for _, p in ipairs(parts) do
	local f = io.open("tests/" .. p .. ".lua")
	if f and (not only or ("," .. only .. ","):find("," .. p .. ",", 1, true)) then
		f:close()
		i = i + 1
		if os.getenv("WUBER_LIST_PARTS") == "1" then print("PART\t" .. p .. "\ttest of " .. p)
		elseif (i - 1) % n + 1 == tonumber(k) then print("PASS  test of " .. p) end
	end
end
if k then print("\nshard " .. k .. "/" .. n .. ": 1 passed, 0 failed (results x)") end
]]
local SETUP = [==[
set -u
here="$PWD"; [ -f tools/ci-shard.sh ] || { echo "no checkout"; exit 1; }
lua="${WUBER_LUA:-lua5.1}"; export WUBER_LUA="$lua" WUBER_PICK_WAIT=0
unset GITHUB_BASE_REF GITHUB_EVENT_PATH HEAVY HEAD_REF GITHUB_ACTIONS
box="$here/tests/out/@ID@"; mkdir -p "$box/repo"; cd "$box/repo" || exit 1
g() { git -c user.name=x -c user.email=none -c core.autocrlf=false -c commit.gpgsign=false "$@"; }
g init -q . && g checkout -q -b claude/300-base
mkdir -p tools/affected tools/ci-overflow tests/t tests/safe tests/fixtures tests/out Wuber .github/workflows .github/actions/merge-check
cp "$here"/tools/affected/*.* tools/affected/; cp "$here"/tools/{ci-shard,branch-base}.sh "$here"/tools/long-branches.txt tools/
cp "$here"/tools/ci-overflow/{common.py,split.yml} tools/ci-overflow/
printf 'tests/out/\n__pycache__/\n' > .gitignore
cp "$here/tests/out/@ID@.lua" tests/run.lua
echo 'return 1' > tests/harness.lua; : > tests/fixtures/test-times.txt; echo 'safe/* 1' > tests/safety-tests.txt
printf 'local _, W = ...\nfunction W.One() return 1 end\nfunction W.Two() return 2 end\n' > Wuber/A.lua
for t in t/one t/two safe/ride; do echo "-- $t" > tests/${t}_test.lua; done
hashes=$("$lua" -e 'local C = dofile("tools/affected/chunks.lua") for _, f in ipairs(C.functions(io.open("Wuber/A.lua"):read("*a"))) do io.write(f.hash, " ") end')
read -r hmain hone htwo <<< "$hashes"
mkdir -p tests/out/affected
{ echo "record 1"; printf 'machinery\ttests/harness.lua\n'
  printf 'part\tsafe/ride_test\t1\t\n'; printf 'part\tt/one_test\t1\t\nran\tWuber/A.lua\t%s %s\n' "$hmain" "$hone"
  printf 'part\tt/two_test\t1\t\nran\tWuber/A.lua\t%s %s\n' "$hmain" "$htwo"; echo end; } > tests/out/affected/record-1-of-1.txt
"$lua" tools/affected/select.lua --join 1 tests/out/affected > /dev/null || exit 1
cp tests/fixtures/affected-map.txt "$box/map.txt"
g add -A && g commit -q -m base
pr() { # pr <what to change>: a merge commit of the change into the base, checked out on its own
  g checkout -q -B work claude/300-base; eval "$1"; g add -A; g commit -q -m change
  g checkout -q --detach claude/300-base; g merge -q --no-ff -m merge work; rm -rf tests/out/*; }
event() { # event <base> <head> <head repo>
  printf '{"pull_request":{"base":{"ref":"%s","repo":{"full_name":"o/r"}},"head":{"ref":"%s","repo":{"full_name":"%s"}}}}' "$1" "$2" "${3:-o/r}" > "$box/event.json"
  export GITHUB_EVENT_PATH="$box/event.json"; }
shards() { # both shards at once, as a runner does; prints what ran, how the shards ended and what all-checks says of their choice
  bash tools/ci-shard.sh 1 2 > "$box/1.txt" 2>&1 & a=$!; bash tools/ci-shard.sh 2 2 > "$box/2.txt" 2>&1 & b=$!
  wait $a; ca=$?; wait $b; cb=$?
  sed -n 's/^told /told: /p' "$box/1.txt"
  echo "ran: $(cat "$box"/[12].txt | sed -n 's/^PASS  test of //p' | sort | paste -sd' ' -)| exit $ca $cb"
  bash tools/affected/agree.sh tests/out > "$box/agree.txt" 2>&1; echo "agree: $? $(cut -c1-60 "$box/agree.txt")"
}
one='sed -i "s/return 1/return 11/" Wuber/A.lua'
]==]
local function run(body)
	local f = assert(io.open(T.dir .. "/out/" .. ID .. ".lua", "wb"))
	f:write(RUN)
	f:close()
	return bash((SETUP:gsub("@ID@", ID)) .. body .. '\ncd "$here" && rm -rf "$box" "$box.lua"\n')
end
local function has(out, line, what) ok(("\n" .. out):find("\n" .. line, 1, true), what .. ": expected \"" .. line .. "\" in:\n" .. out) end

test("affected shards: a pull request into a long branch shares only the picked tests out, at home and in the overflow", function()
	local out = run([==[
pr "$one"; event claude/300-base claude/x; shards
rm -rf tests/out/*; sed -i 's/.*//' tests/t/none 2>/dev/null
sha=$(git rev-parse HEAD); g branch -q -f merged "$sha"; g -C "$box/repo" config uploadpack.allowAnySHA1InWant true
g init -q "$box/far"; cd "$box/far"; g remote add origin "file://$box/repo"; g fetch -q --depth=1 origin "$sha"; g checkout -q --detach FETCH_HEAD; mkdir -p tests/out
printf '{"inputs":{"event":"pull_request","base_ref":"claude/300-base","head_ref":"claude/x","sha":"%s"}}' "$sha" > "$box/event.json"
echo overflow; git rev-parse -q --verify 'HEAD^1' > /dev/null || echo shallow; shards
rm -rf tests/out/*; cd "$box/repo"; echo new; pr 'echo "-- new" > tests/t/new_test.lua'; shards]==])
	local home, far = out:match("^(.*)\noverflow\n(.*)$")
	ok(home and far, out)
	has(home, "ran: safe/ride_test t/one_test| exit 0 0", "at home")
	has(home, "told: --files=run,safe/ride_test,t/one_test --times=tests/out/affected-pick/times.txt", "how the runner was called")
	has(home, "agree: 0 affected: all 2 shards shared the same picked tests", "at home")
	has(far, "shallow", "the overflow's checkout knows no parent")
	has(far, "ran: safe/ride_test t/one_test| exit 0 0", "in the overflow")
	has(far:match("\nnew\n.*") or "", "ran: safe/ride_test t/new_test| exit 0 0", "a new test file")
end)

test("affected shards: into main, from a release branch, by hand and from a fork every test runs", function()
	local out = run([==[
pr "$one"
for e in "main claude/x" "release/3.0.0 claude/x" "claude/300-base release/3.0.0"; do event $e; echo "$e"; shards; rm -rf tests/out/*; done
echo '{"inputs":{"sha":"","record":"false"}}' > "$box/event.json"; echo "by hand"; shards; rm -rf tests/out/*
event claude/300-base claude/x some/fork; echo fork; shards]==])
	local all = "ran: safe/ride_test t/one_test t/two_test| exit 0 0\n"
	for _, name in ipairs({ "main claude/x", "release/3.0.0 claude/x", "claude/300-base release/3.0.0", "by hand" }) do
		has(out, name .. "\n" .. all .. "agree: 0 \n", name)
	end
	has(out, "fork\n" .. all .. "agree: 0 affected: every shard ran its share of the whole suite", "fork")
end)

test("affected shards: any doubt runs every test, and a pull request is never judged by a map it brings itself", function()
	local out = run([==[
event claude/300-base claude/x
pr "$one; echo 'return 2' > tests/harness.lua"; echo machinery; shards
for f in tools/affected/select.lua tools/ci-shard.sh tests/safety-tests.txt .github/x.yml; do pr "$one; echo '# x' >> $f"; echo "own $f"; shards; done
g checkout -q claude/300-base; g rm -q tests/fixtures/affected-map.txt; g commit -q -m "no map"
pr "$one; cp $box/map.txt tests/fixtures/affected-map.txt"; echo "own map"; shards
g checkout -q claude/300-base; sed 's/t\/two_test/t\/tow_test/' "$box/map.txt" > tests/fixtures/affected-map.txt; g add -A; g commit -q -m "broken map"
pr "$one"; echo "broken map"; shards
rm -rf tests/out/*; g checkout -q claude/300-base; echo "no merge"; shards]==])
	for _, name in ipairs({ "machinery", "own tools/affected/select.lua", "own tools/ci-shard.sh", "own tests/safety-tests.txt", "own .github/x.yml", "own map", "broken map", "no merge" }) do
		has(out, name .. "\nran: safe/ride_test t/one_test t/two_test| exit 0 0\nagree: 0 affected: every shard ran", name)
	end
end)

test("affected shards: a shard that cannot find out fails, and all-checks sees shards that chose differently or did not tell", function()
	local out = run([==[
pr "$one"; event claude/300-base claude/x; sha=$(git rev-parse HEAD)
g init -q "$box/far"; cd "$box/far"; g remote add origin "file://$box/repo"; g -C "$box/repo" config uploadpack.allowAnySHA1InWant true
g fetch -q --depth=1 origin "$sha"; g checkout -q --detach FETCH_HEAD; mkdir -p tests/out; g remote set-url origin "file://$box/gone"
echo lost; shards; cat tests/out/failed-1-of-2.txt
cd "$box/repo"; shards > /dev/null
f=$(ls tests/out/failed-pick.*.2-of-2.txt); mv "$f" tests/out/failed-pick.123.2-of-2.txt; echo differ; bash tools/affected/agree.sh tests/out; echo "= $?"
rm tests/out/failed-pick.123.2-of-2.txt; echo missing; bash tools/affected/agree.sh tests/out; echo "= $?"
rm tests/out/failed-pick.*
for v in "claude/300-base claude/x success" "claude/300-base claude/x skipped" "main claude/x success" "claude/300-base release/3.0.0 success"; do
  set -- $v; GITHUB_BASE_REF=$1 HEAD_REF=$2 HEAVY=$3 bash tools/affected/agree.sh tests/out > /dev/null; echo "none $v = $?"
done]==])
	has(out, "lost\nran: | exit 2 2\n", "no first parent")
	ok(out:find("SHARD 1/2 DID NOT RUN", 1, true), out)
	ok(out:find("differ\n[^\n]*did not choose the same tests[^\n]*\n= 1\n"), out)
	ok(out:find("missing\n[^\n]*only 1 of 2 shards[^\n]*\n= 1\n"), out)
	has(out, "none claude/300-base claude/x success = 1", "nobody told")
	has(out, "none claude/300-base claude/x skipped = 0", "docs only")
	has(out, "none main claude/x success = 0", "into main")
	has(out, "none claude/300-base release/3.0.0 success = 0", "a release")
end)

test("long branches: tools/branch-base.sh names main, or the long branch the work grew from, and never one for a release", function()
	local out = run([==[
ref() { git update-ref "refs/remotes/origin/$1" "$2"; }
say() { echo "$1: $(bash tools/branch-base.sh ${2:-})"; }
first=$(git rev-parse HEAD); ref main "$first"; ref claude/300-base "$first"
g checkout -q -b claude/early; g commit -q --allow-empty -m x; say "no commit of its own yet"
g checkout -q claude/300-base; g commit -q --allow-empty -m long; ref claude/300-base HEAD; say "the long branch itself"
g checkout -q -b claude/child; g commit -q --allow-empty -m y; say "grown from it"
g checkout -q -b release/3.0.0; say "a release"
g checkout -q -b claude/from-main "$first"; g commit -q --allow-empty -m z; say "grown from main"
say "told the long branch" origin/claude/300-base; say "told another" origin/claude/other; say "told a commit" "$first"
g checkout -q claude/child; export GITHUB_BASE_REF=main; say "hosted, into main"; GITHUB_BASE_REF=release/3.0.0; say "hosted, into a release" origin/release/3.0.0
GITHUB_BASE_REF=claude/300-base; g checkout -q --detach; say "hosted, into the long branch" origin/claude/300-base; unset GITHUB_BASE_REF
printf 'main\nrelease/3.0.0\n' > tools/long-branches.txt; g checkout -q claude/child; say "a list that names main" origin/main
rm tools/long-branches.txt; say "no list"]==])
	eq((out:gsub("%s+$", "")), table.concat({
		"no commit of its own yet: origin/main", "the long branch itself: origin/main", "grown from it: origin/claude/300-base",
		"a release: origin/main", "grown from main: origin/main", "told the long branch: origin/claude/300-base", "told another: origin/main",
		"told a commit: origin/main", "hosted, into main: origin/main", "hosted, into a release: origin/main",
		"hosted, into the long branch: origin/claude/300-base", "a list that names main: origin/main", "no list: origin/main" }, "\n"), "the bases")
end)

test("affected runs: with --files= every test of a file runs, also behind a test that loads another test file to look at it", function()
	local lua = os.getenv("WUBER_LUA") or "lua5.1"
	local cmd = ('"%s" "%s/run.lua" --files=attacks/list_test,attacks/rings_silent_test'):format(lua, T.dir)
	local function count(list, mark)
		local p = assert(io.popen(list and (WINDOWS and ('"set WUBER_LIST_PARTS=1&&' .. cmd .. ' 2>&1"') or ("WUBER_LIST_PARTS=1 " .. cmd .. " 2>&1"))
			or (WINDOWS and ('"' .. cmd .. ' 2>&1"') or (cmd .. " 2>&1"))))
		local n, text = 0, p:read("*a")
		p:close()
		for line in text:gmatch("[^\r\n]+") do if line:find(mark) then n = n + 1 end end
		return n, text
	end
	local named, ran = count(true, "^PART\t"), nil
	ok(named >= 9, "tests in the files: " .. named)
	local text
	ran, text = count(false, "^PASS  ")
	eq(ran, named, "tests that ran:\n" .. text)
end)
