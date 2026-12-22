-- The local gate remembers its last PASS and checks only the fix (7 Dec 2026: one branch ran the same 25-minute gate ten times,
-- once for every small fix, because quick-check always started from the merge base).
--   * tools/pr-checks.sh: a PASS on a committed tree is kept in tests/out/pr-checks-pass.txt; the next fast gate on the same branch
--     runs quick-check --since that head and the languages pass only when words changed after it; the last line shows the run time
--   * tools/quick-select.lua and tools/quick-check.sh: Wuber/Locales/*.lua picks the locale and text fit tests, not every test the
--     coverage map saw loading it; the file that ran in the most tests is named
-- The pr-checks cases run it on a throwaway git tree with a fake Lua and a fake quick-check that log their arguments.
local T = ...
local eq, ok = T.eq, T.ok

local seq = 0
local function tmpbase() return (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/") end
local function sh(cmd)
	seq = seq + 1
	local path = tmpbase() .. "/wuber-prsince-cmd-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
	local f = assert(io.open(path, "wb"))
	f:write(cmd, "\n")
	f:close()
	local p = io.popen('bash "' .. path .. '" 2>&1')
	local out = p:read("*a")
	p:close()
	os.remove(path)
	return out
end
local _ROOT
local function root()
	if not _ROOT then _ROOT = sh("pwd"):gsub("%s+$", "") end
	return _ROOT
end
local REAL_LUA = (os.getenv("WUBER_LUA") ~= "" and os.getenv("WUBER_LUA")) or (arg and arg[-1]) or "lua5.1"
local madeDir = {}
local function put(path, text)
	local dir = path:match("^(.*)/[^/]+$")
	if dir and not madeDir[dir] then
		sh('mkdir -p "' .. dir .. '"')
		madeDir[dir] = true
	end
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
	if path:match("%.sh$") then sh('chmod +x "' .. path .. '"') end
end
local function newdir(tag) seq = seq + 1 return tmpbase() .. "/wuber-prsince-" .. tag .. "-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq end
local function git(d, cmd) return (sh('cd "' .. d .. '" && git -c user.name=t -c user.email=t@t ' .. cmd):gsub("%s+$", "")) end
local function commit(d, msg) sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm "' .. msg .. '"') end
local function head(d) return git(d, "rev-parse HEAD") end

local sharedGateTree, sharedGateBase
local function tree()
	if not sharedGateTree then
		local d = newdir("gate")
		local r = root()
		local dirs = { d .. "/tools", d .. "/Wuber/Locales", d .. "/Wuber/Core", d .. "/tests/mutation" }
		for _, p in ipairs(dirs) do madeDir[p] = true end
		sh('mkdir -p "' .. table.concat(dirs, '" "') .. '" && cd "' .. r .. '/tools" && cp pr-checks.sh pr-scope.lua cpu-friendly.sh below-normal.py text-scope.sh "' .. d .. '/tools/"')
		put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "Warten"\n')
		put(d .. "/Wuber/Core/Net.lua", "return 1\n")
		put(d .. "/tests/mutation/old_test.lua", "-- old\n")
		put(d .. "/tests/run.lua", "local NOT_AUTO = { lib = true,\n\tfixtures = true }\n")
		put(d .. "/tools/quick-check.sh", '#!/bin/bash\necho "$*" >> quick.txt\nif [ -n "$FAKE_PICKED" ]; then echo "picked: $FAKE_PICKED"; fi\n'
			.. 'if [ -n "$FAKE_QUICK_FAIL" ]; then echo "quick-check: FAIL: x"; exit 1; fi\necho "quick-check: PASS (1 tests)"\n')
		put(d .. "/fakelua.sh", '#!/bin/bash\nif [ "$1" = tools/pr-scope.lua ]; then exec "' .. REAL_LUA .. '" "$@"; fi\necho "$*" >> calls.txt\n'
			.. 'echo "GAUNTLET layout result=pass shots=9 problems=0 known=0 covered=0 daylight=0 routes=0 languages=0"\n')
		put(d .. "/fakepy.sh", "#!/bin/bash\necho '0 hits'\n")
		put(d .. "/.gitignore", "tests/out/\ncalls.txt\nquick.txt\nfake*.sh\n")
		sharedGateBase = sh('cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base && git checkout -q -b work && git rev-parse base'):match("(%x+)%s*$")
		sharedGateTree = d
	else
		sh('cd "' .. sharedGateTree .. '" && git checkout -q -f base && git reset -q --hard ' .. sharedGateBase .. ' && git checkout -q -B work ' .. sharedGateBase .. ' && (git branch -D other >/dev/null 2>&1 || true) && git clean -qfd && rm -f calls.txt quick.txt tests/out/pr-checks-pass*.txt')
	end
	return sharedGateTree
end
local function checks(d, args, env)
	return sh(': > "' .. d .. '/calls.txt" && : > "' .. d .. '/quick.txt"; unset WUBER_SUITE_LOCK WUBER_SLOW_SECS FAKE_PICKED FAKE_QUICK_FAIL; cd "' .. d .. '" && export WUBER_WOW_RUNNING=0 WUBER_CORES=32 ' .. (env or "")
		.. ' && WUBER_LUA="' .. d .. '/fakelua.sh" PYTHON="' .. d .. '/fakepy.sh" bash tools/pr-checks.sh . --base base ' .. (args or "--mode fast") .. '; echo "exit=$?"')
end
local function read(d, f)
	local fh = io.open(d .. "/" .. f, "rb")
	if not fh then return "" end
	local s = fh:read("*a")
	fh:close()
	return (s:gsub("%s+$", ""))
end
local function sinceOf(d) return read(d, "quick.txt"):match("%-%-since (%S+)") end
local function words(d, s) put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "' .. s .. '"\n') commit(d, "words") end
local function code(d, n) put(d .. "/Wuber/Core/Net.lua", "return " .. n .. "\n") commit(d, "code " .. n) end

-- guard: infra, failed before because every run diffed against the merge base and ran the languages pass again
T.test("pr-checks: after a PASS the next run on the branch checks only what changed since it", function()
	local d = tree()
	local base = git(d, "rev-parse base")
	words(d, "Bitte warten")
	local first = head(d)
	local out = checks(d)
	ok(out:find("pr-checks: PASS (fast gate)\n", 1, true), out)
	eq(sinceOf(d), base, out)
	ok(read(d, "calls.txt"):find("--languages-only", 1, true), out)
	eq(read(d, "tests/out/pr-checks-pass.txt"), "work " .. base .. " " .. first)
	code(d, 2)
	local plan = checks(d, "--mode fast --plan")
	ok(plan:find("plan since=" .. first:sub(1, 7), 1, true), plan)
	ok(plan:find("plan languages=skip", 1, true), plan)
	out = checks(d)
	ok(out:find("pr-checks: PASS (fast gate, since last pass " .. first:sub(1, 7) .. ")", 1, true), out)
	eq(sinceOf(d), first, out)
	ok(not read(d, "calls.txt"):find("--languages-only", 1, true), "no words changed since the pass: " .. read(d, "calls.txt"))
	ok(read(d, "calls.txt"):find("tools/check.lua", 1, true), "check.lua still runs")
	local second = head(d)
	words(d, "Warte kurz")
	out = checks(d)
	eq(sinceOf(d), second, out)
	ok(read(d, "calls.txt"):find("--languages-only", 1, true), "words changed since the pass: " .. out)
end)

-- guard: infra, new rule: a remembered PASS must never hide a change that no PASS covered
T.test("pr-checks: a failed run, uncommitted work, another branch, a rewritten head or --mode full start from the merge base", function()
	local d = tree()
	local base = git(d, "rev-parse base")
	code(d, 2)
	local out = checks(d, nil, "FAKE_QUICK_FAIL=1")
	ok(out:find("=> FAIL", 1, true), out)
	eq(read(d, "tests/out/pr-checks-pass.txt"), "", "a FAIL is not remembered")
	put(d .. "/Wuber/Core/Net.lua", "return 3\n")
	out = checks(d)
	ok(out:find("not remembered", 1, true), out)
	eq(read(d, "tests/out/pr-checks-pass.txt"), "", "uncommitted work is not remembered")
	commit(d, "three")
	out = checks(d, "--mode fast --layout none")
	eq(read(d, "tests/out/pr-checks-pass.txt"), "", "--layout none leaves a check out: " .. out)
	checks(d)
	local passed = head(d)
	code(d, 4)
	out = checks(d, "--mode full")
	eq(sinceOf(d), base, out)
	ok(not out:find("since last pass", 1, true), out)
	git(d, "reset -q --hard " .. passed)
	git(d, "commit -q --amend -m rewritten")
	out = checks(d)
	eq(sinceOf(d), base, "an amended head: " .. out)
	git(d, "checkout -q -b other")
	code(d, 5)
	out = checks(d)
	eq(sinceOf(d), base, "another branch: " .. out)
	-- the base moved and was merged in
	git(d, "checkout -q base")
	put(d .. "/Wuber/Core/Other.lua", "return 1\n")
	commit(d, "base moves")
	git(d, "checkout -q other")
	git(d, "merge -q --no-edit base")
	out = checks(d)
	eq(sinceOf(d), git(d, "rev-parse base"), "a merged base: " .. out)
end)

-- guard: infra, failed before because the summary said nothing about time or why a run was long
T.test("pr-checks: the last line shows the run time, and a slow run names the file that picked the tests", function()
	local d = tree()
	code(d, 2)
	local why = "5575 tests picked because of Wuber/Core/Net.lua"
	local out = checks(d, nil, 'FAKE_PICKED="' .. why .. '"')
	ok(out:find("=> PASS in %d+m%d+s\nexit=0"), out)
	ok(not out:find(why, 1, true), "a quick run does not name a file: " .. out)
	code(d, 3)
	out = checks(d, nil, 'WUBER_SLOW_SECS=0 FAKE_PICKED="' .. why .. '"')
	ok(out:find("=> PASS in %d+m%d+s, 5575 tests picked because of Wuber/Core/Net%.lua\nexit=0"), out)
end)

-- guard: infra, new mode: the light gate keeps its own memory, so its PASS never lets a fast gate skip the languages pass
T.test("pr-checks: the default light gate runs no layout or languages pass, and its PASS is not the fast gate's", function()
	local d = tree()
	local base = git(d, "rev-parse base")
	words(d, "Bitte warten")
	local first = head(d)
	local out = checks(d, "")
	ok(out:find("pr-checks: PASS (light gate)\n", 1, true), out)
	ok(out:find("pr-checks: mode=light check=ok suite=quick transcript=- layout=- languages=- ", 1, true), out)
	ok(read(d, "quick.txt"):find("--no-map", 1, true), read(d, "quick.txt"))
	ok(not read(d, "calls.txt"):find("layout-check", 1, true), read(d, "calls.txt"))
	eq(read(d, "tests/out/pr-checks-pass-light.txt"), "work " .. base .. " " .. first)
	eq(read(d, "tests/out/pr-checks-pass.txt"), "")
	out = checks(d, "--mode fast")
	eq(sinceOf(d), base, out)
	ok(read(d, "calls.txt"):find("--languages-only", 1, true), out)
	code(d, 2)
	out = checks(d, "")
	eq(sinceOf(d), first, "the next light run starts at the last light PASS: " .. out)
end)

-- quick-check on a throwaway tree with a made-up coverage map (shared across the qc/select tests, reset to base before each)
local sharedQcTree, sharedQcBase
local function qcTree()
	if not sharedQcTree then
		local d = newdir("qc")
		local r = root()
		local dirs = { d .. "/tools", d .. "/tests/fixtures", d .. "/Wuber/Locales", d .. "/Wuber/Core", d .. "/tests/locale", d .. "/tests/localisation", d .. "/tests/theme", d .. "/tests/busyzones", d .. "/tests/core" }
		for _, p in ipairs(dirs) do madeDir[p] = true end
		sh('mkdir -p "' .. table.concat(dirs, '" "') .. '" && cd "' .. r .. '/tools" && cp quick-check.sh quick-select.lua tests-for.lua gates.lua "' .. d .. '/tools/"')
		put(d .. "/tests/run.lua", "local NOT_AUTO = { lib = true,\n\tfixtures = true }\n")
		put(d .. "/Wuber/Locales/deDE.lua", 'L["a"] = "b"\n')
		put(d .. "/Wuber/Core/Net.lua", "return 1\n")
		put(d .. "/tests/locale/words_test.lua", "-- x\n")
		put(d .. "/tests/localisation/glyph_coverage_test.lua", "-- x\n")
		put(d .. "/tests/theme/fit_test.lua", "-- x\n")
		put(d .. "/tests/busyzones/zones_test.lua", "-- reads Wuber/Locales\n")
		put(d .. "/tests/core/other_test.lua", "-- x\n")
		put(d .. "/.gitignore", "tests/out/\nmap.txt\n")
		put(d .. "/map.txt", "loads every file\tLocales/deDE.lua,Core/Net.lua\nonly loads words\tLocales/deDE.lua\nnet only\tCore/Net.lua\n")
		sharedQcBase = sh('cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base && git rev-parse base'):match("(%x+)%s*$")
		sharedQcTree = d
	else
		sh('cd "' .. sharedQcTree .. '" && git reset -q --hard ' .. sharedQcBase .. ' && git clean -qfd')
	end
	return sharedQcTree
end
local function list(d)
	return sh('cd "' .. d .. '" && QC_MAP="' .. d .. '/map.txt" QC_CACHE="' .. d .. '/none" WUBER_LUA="' .. REAL_LUA .. '" bash tools/quick-check.sh . --since base --no-surface --list')
end

-- guard: infra, failed before because a locale file picked every test the coverage map saw loading it
T.test("quick-check: a locale file picks the locale and text fit tests, not the tests the map saw loading it", function()
	local d = qcTree()
	put(d .. "/Wuber/Locales/deDE.lua", 'L["a"] = "c"\n')
	commit(d, "words")
	local out = list(d)
	ok(not out:find("only loads words", 1, true), out)
	ok(not out:find("loads every file", 1, true), out)
	local parts = "," .. (out:match("parts: ([^\n]*)") or "") .. ","
	for _, p in ipairs({ "locale/words_test", "localisation/glyph_coverage_test", "theme/fit_test", "busyzones/zones_test" }) do
		ok(parts:find("," .. p .. ",", 1, true), p .. " not picked: " .. out)
	end
	ok(not parts:find("core/other_test", 1, true), out)
	put(d .. "/Wuber/Core/Net.lua", "return 2\n")
	commit(d, "code")
	out = list(d)
	ok(out:find("net only", 1, true), "a code file still picks by the map: " .. out)
	ok(not out:find("only loads words", 1, true), out)
end)

-- guard: infra, new flag: the light gate runs only the changed files' own tests, never the coverage map's
T.test("quick-check: --no-map leaves the coverage map's tests out and keeps a changed test file", function()
	local d = qcTree()
	put(d .. "/Wuber/Core/Net.lua", "return 2\n")
	put(d .. "/tests/core/other_test.lua", "-- y\n")
	commit(d, "code")
	local out = sh('cd "' .. d .. '" && QC_MAP="' .. d .. '/map.txt" QC_CACHE="' .. d .. '/none" WUBER_LUA="' .. REAL_LUA .. '" bash tools/quick-check.sh . --since base --no-surface --no-map --list')
	ok(not out:find("net only", 1, true), out)
	ok(not out:find("loads every file", 1, true), out)
	ok(out:find("core/other_test", 1, true), out)
end)

-- guard: infra, failed before because quick-select did not say which file picked the most tests
T.test("quick-select: names the changed file that ran in the most tests, never a locale file", function()
	local d = qcTree()
	sh('mkdir -p "' .. d .. '/out"')
	local out = sh('cd "' .. root() .. '" && "' .. REAL_LUA .. '" tools/quick-select.lua --map="' .. d .. '/map.txt" --out="' .. d .. '/out" Wuber/Locales/deDE.lua Wuber/Core/Net.lua')
	ok(out:find("picked: 2 tests picked because of Wuber/Core/Net.lua", 1, true), out)
	ok(out:find("selected 2 tests", 1, true), out)
end)
