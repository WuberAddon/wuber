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
local ROOT = sh("pwd"):gsub("%s+$", "")
local REAL_LUA = (os.getenv("WUBER_LUA") ~= "" and os.getenv("WUBER_LUA")) or (arg and arg[-1]) or "lua5.1"
local function put(path, text)
	sh('mkdir -p "$(dirname "' .. path .. '")"')
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
	if path:match("%.sh$") then sh('chmod +x "' .. path .. '"') end
end
local function newdir(tag) return tmpbase() .. "/wuber-prsince-" .. tag .. "-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq end
local function git(d, cmd) return (sh('cd "' .. d .. '" && git -c user.name=t -c user.email=t@t ' .. cmd):gsub("%s+$", "")) end
local function commit(d, msg) git(d, "add -A") git(d, 'commit -qm "' .. msg .. '"') end
local function head(d) return git(d, "rev-parse HEAD") end

local function tree()
	local d = newdir("gate")
	sh('mkdir -p "' .. d .. '/tools" && cd "' .. ROOT .. '/tools" && cp pr-checks.sh pr-scope.lua cpu-friendly.sh below-normal.py text-scope.sh "' .. d .. '/tools/"')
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
	git(d, "init -q .")
	commit(d, "base")
	git(d, "branch -q base")
	git(d, "checkout -q -b work")
	return d
end
local function checks(d, args, env)
	sh('cd "' .. d .. '" && : > calls.txt && : > quick.txt')
	return sh('unset WUBER_SUITE_LOCK WUBER_SLOW_SECS FAKE_PICKED FAKE_QUICK_FAIL; cd "' .. d .. '" && export WUBER_WOW_RUNNING=0 WUBER_CORES=32 ' .. (env or "")
		.. ' && WUBER_LUA="' .. d .. '/fakelua.sh" PYTHON="' .. d .. '/fakepy.sh" bash tools/pr-checks.sh . --base base ' .. (args or "--mode fast") .. '; echo "exit=$?"')
end
local function read(d, f) return (sh('cat "' .. d .. '/' .. f .. '" 2>/dev/null'):gsub("%s+$", "")) end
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
	ok(read(d, "quick.txt"):find("--light", 1, true), "the light gate also runs the cheap rule tests: " .. read(d, "quick.txt"))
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

-- quick-check on a throwaway tree with a made-up coverage map
local function qcTree()
	local d = newdir("qc")
	sh('mkdir -p "' .. d .. '/tools" "' .. d .. '/tests/fixtures" && cd "' .. ROOT .. '/tools" && cp quick-check.sh quick-select.lua tests-for.lua gates.lua "' .. d .. '/tools/"')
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
	git(d, "init -q .")
	commit(d, "base")
	git(d, "branch -q base")
	return d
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

-- guard: infra, new flag (job 5080): the light gate also runs the cheap whole-repo rule tests, a changed screen's effects table
-- tests when they are few, and the coverage map's tests only when the map picks few
T.test("quick-check: --light adds the rule tests, a changed screen's effects table tests and a small map pick", function()
	local d = qcTree()
	put(d .. "/tests/fixtures/test-times.txt", table.concat({
		"2.9\tlocale: every language file holds every key of the code, with the English's places and codes",
		"0.2\ttext fit coverage: keys neither drawn in the sweep, nor in a slot, nor self-sizing may only fall (fit_coverage.txt)",
		"4.7\tbuttons settings1: every visible control has a row in the effects table and every row has its control",
		"14.9\tbuttons rider3: every visible control has a row in the effects table and every row has its control",
		"9.0\tsome slow test nobody asked for",
		"1.0\tnet only",
		"1.0\tloads every file",
	}, "\n") .. "\n")
	put(d .. "/Wuber/Core/Net.lua", "return 2\n")
	put(d .. "/Wuber/UI/Settings/Panel.lua", "return 1\n")
	commit(d, "code")
	local function light(env)
		return sh('cd "' .. d .. '" && ' .. (env or "") .. ' QC_MAP="' .. d .. '/map.txt" QC_CACHE="' .. d .. '/none" WUBER_LUA="' .. REAL_LUA .. '" bash tools/quick-check.sh . --since base --no-surface --no-map --light --list')
	end
	local out = light()
	ok(out:find("locale: every language file holds every key", 1, true), "a rule test: " .. out)
	ok(out:find("text fit coverage: keys neither drawn", 1, true), "a rule test: " .. out)
	ok(out:find("buttons settings1: every visible control has a row", 1, true), "the changed screen's effects table: " .. out)
	ok(not out:find("buttons rider3", 1, true), "an unchanged screen's effects table stays out: " .. out)
	ok(not out:find("some slow test nobody asked for", 1, true), out)
	ok(out:find("net only", 1, true), "a small map pick runs: " .. out)
	out = light("QC_LIGHT_MAP_SECS=0 QC_LIGHT_EFFECTS_SECS=0")
	ok(not out:find("net only", 1, true), "a map pick over the limit stays out: " .. out)
	ok(out:find("over 0 s", 1, true), "and says so: " .. out)
	ok(not out:find("buttons settings1", 1, true), "effects table tests over the limit stay out: " .. out)
	ok(out:find("locale: every language file holds every key", 1, true), "the rule tests still run: " .. out)
	out = sh('cd "' .. d .. '" && QC_MAP="' .. d .. '/map.txt" QC_CACHE="' .. d .. '/none" WUBER_LUA="' .. REAL_LUA .. '" bash tools/quick-check.sh . --since base --no-surface --no-map --list')
	ok(not out:find("locale: every language file holds every key", 1, true), "--no-map alone is unchanged: " .. out)
	ok(not out:find("net only", 1, true), out)
end)

-- guard: infra, failed before because quick-select did not say which file picked the most tests
T.test("quick-select: names the changed file that ran in the most tests, never a locale file", function()
	local d = qcTree()
	sh('mkdir -p "' .. d .. '/out"')
	local out = sh('cd "' .. ROOT .. '" && "' .. REAL_LUA .. '" tools/quick-select.lua --map="' .. d .. '/map.txt" --out="' .. d .. '/out" Wuber/Locales/deDE.lua Wuber/Core/Net.lua')
	ok(out:find("picked: 2 tests picked because of Wuber/Core/Net.lua", 1, true), out)
	ok(out:find("selected 2 tests", 1, true), out)
end)
