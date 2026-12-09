-- tools/cpu-friendly.sh and its use in tools/pr-checks.sh: a pre-PR run stays light while the game runs (the PC felt
-- sluggish during a full run, so the maintainer did not start the game). On a free PC 8 shards (never more than the cores),
-- 4 while another full suite holds the suite lock; while Wow.exe runs at most 2 and never more than half the cores; the run drops itself to below-normal priority, so what it starts inherits that.
-- The unit cases source the helper with WUBER_WOW_RUNNING / WUBER_CORES set; the last ones run pr-checks.sh on a throwaway
-- git tree with a fake Lua, so no real suite starts.
local T = ...
local eq, ok = T.eq, T.ok

local seq = 0
local function tmpbase() return (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/") end
local function sh(cmd)
	seq = seq + 1
	local path = tmpbase() .. "/wuber-prcpu-cmd-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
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
local function friendly(env, call)
	return (sh('unset WUBER_WOW_RUNNING WUBER_WOW_EXE WUBER_CORES WUBER_SUITE_BUSY WUBER_SUITE_LOCK; ' .. env .. ' . "' .. ROOT .. '/tools/cpu-friendly.sh"; ' .. call):gsub("%s+$", ""))
end

-- guard: infra, failed before because tools/cpu-friendly.sh did not exist and pr-checks.sh defaulted to 16 shards
-- guard: infra, failed before because a free PC was held to 4 shards (a full suite took 28 minutes instead of 17 at 8)
T.test("cpu-friendly: 8 shards on a free PC, 4 beside another suite; while the game runs at most 2, and at most half the cores", function()
	eq(friendly("export WUBER_WOW_RUNNING=0 WUBER_SUITE_BUSY=0 WUBER_CORES=32;", "friendly_shards 16"), "8")
	eq(friendly("export WUBER_WOW_RUNNING=0 WUBER_SUITE_BUSY=0 WUBER_CORES=32;", "friendly_shards 3"), "3")
	eq(friendly("export WUBER_WOW_RUNNING=0 WUBER_SUITE_BUSY=0 WUBER_CORES=32;", "friendly_shards"), "8")
	eq(friendly("export WUBER_WOW_RUNNING=0 WUBER_SUITE_BUSY=0 WUBER_CORES=6;", "friendly_shards 8"), "6")
	eq(friendly("export WUBER_WOW_RUNNING=0 WUBER_SUITE_BUSY=1 WUBER_CORES=32;", "friendly_shards 16"), "4")
	eq(friendly("export WUBER_WOW_RUNNING=0 WUBER_SUITE_BUSY=1 WUBER_CORES=32;", "friendly_shards"), "4")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_SUITE_BUSY=0 WUBER_CORES=32;", "friendly_shards"), "2")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_CORES=32;", "friendly_shards 16"), "2")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_CORES=32;", "friendly_shards 1"), "1")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_CORES=3;", "friendly_shards 4"), "1")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_CORES=2;", "friendly_shards 4"), "1")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_CORES=4;", "friendly_shards 4"), "2")
end)

-- guard: infra, failed before because cpu-friendly.sh did not look at the suite lock
T.test("cpu-friendly: another suite holding or waiting for the suite lock means busy; an empty lock folder or a dead holder does not", function()
	local lock = tmpbase() .. "/wuber-prcpu-lock-" .. os.time() .. "-" .. tostring({}):gsub("%W", "")
	sh('mkdir -p "' .. lock .. '"')
	local env = "export WUBER_WOW_RUNNING=0 WUBER_CORES=32 WUBER_SUITE_LOCK=" .. lock .. ";"
	eq(friendly(env, "friendly_busy && echo busy || echo free; friendly_shards"), "free\n8")
	-- a dead pid: the bash that wrote it has ended
	sh('bash -c \'echo "$$ 0" > "' .. lock .. '/held.dead"\'')
	eq(friendly(env, "friendly_busy && echo busy || echo free"), "free")
	-- a live holder (a short sleep, ended by its own pid) and a live waiter
	eq(friendly(env, 'sleep 30 & p=$!; echo "$p 0" > "' .. lock .. '/held.$p"; friendly_busy && echo busy || echo free; friendly_shards; friendly_note x; kill $p'),
		"busy\n4\npr-checks: cpu (x): game not running, another suite holds the suite lock: at most 4 shards, below-normal priority")
	eq(friendly(env, 'sleep 30 & p=$!; echo "$p 0" > "' .. lock .. '/wait.$p"; friendly_busy && echo busy || echo free; kill $p'), "busy")
	eq(friendly(env .. " export WUBER_SUITE_BUSY=0;", 'sleep 30 & p=$!; echo "$p 0" > "' .. lock .. '/held.$p"; friendly_busy && echo busy || echo free; kill $p'), "free")
end)

-- guard: infra, failed before because tools/cpu-friendly.sh did not exist
T.test("cpu-friendly: the layout check runs beside the suite unless the game runs on a PC with under 6 cores", function()
	eq(friendly("export WUBER_WOW_RUNNING=0 WUBER_CORES=2;", "friendly_beside && echo beside || echo after"), "beside")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_CORES=32;", "friendly_beside && echo beside || echo after"), "beside")
	eq(friendly("export WUBER_WOW_RUNNING=1 WUBER_CORES=4;", "friendly_beside && echo beside || echo after"), "after")
end)

-- guard: infra, failed before because tools/cpu-friendly.sh did not exist
T.test("cpu-friendly: the game check finds a running program by name and not a missing one", function()
	-- the bash running this check is itself a running bash.exe (Windows) or bash (elsewhere)
	local self = friendly("", '[ -r /proc/$$/winpid ] && echo bash.exe || echo bash')
	eq(friendly("export WUBER_WOW_EXE=" .. self .. ";", "friendly_wow && echo yes || echo no"), "yes")
	eq(friendly("export WUBER_WOW_EXE=wuber-no-such-game-zz.exe;", "friendly_wow && echo yes || echo no"), "no")
	eq(friendly("export WUBER_WOW_EXE=bash.exe WUBER_WOW_RUNNING=0;", "friendly_wow && echo yes || echo no"), "no")
	eq(friendly("export WUBER_WOW_EXE=wuber-no-such-game-zz.exe WUBER_WOW_RUNNING=1;", "friendly_wow && echo yes || echo no"), "yes")
end)

-- guard: infra, failed before because tools/cpu-friendly.sh and tools/below-normal.py did not exist
T.test("cpu-friendly: friendly_lower puts the shell at below-normal priority and a process it starts inherits it", function()
	local out = friendly("", [[friendly_lower "]] .. ROOT .. [[/tools"; py=python; [ -n "$PYTHON" ] && py="$PYTHON"; export py; bash -c 'if [ -r /proc/$$/winpid ]; then read -r w < /proc/$$/winpid; "$py" "]] .. ROOT .. [[/tools/below-normal.py" --show "$w"; else n=$(ps -o ni= -p $$ 2>/dev/null | tr -d " "); if [ -z "$n" ]; then echo below-normal; elif [ "$n" -ge 10 ]; then echo below-normal; else echo "nice $n"; fi; fi']])
	ok(out == "below-normal" or out == "idle", out)
end)

-- the end-to-end cases: a git tree with pr-checks.sh, the helper and the suite runner, a fake Lua that "passes" and logs its arguments
local function put(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
	if path:match("%.sh$") then sh('chmod +x "' .. path .. '"') end
end
local function tree()
	local d = tmpbase() .. "/wuber-prcpu-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq
	sh('mkdir -p "' .. d .. '/Wuber" "' .. d .. '/tests/mutation" "' .. d .. '/tools" && cd "' .. ROOT .. '/tools" && cp pr-checks.sh pr-scope.lua cpu-friendly.sh below-normal.py suite-par.sh suite-guard.sh "' .. d .. '/tools/"')
	put(d .. "/Wuber/a.lua", "return 1\n")
	put(d .. "/tools/x.sh", "# x\n")
	put(d .. "/tests/mutation/old_test.lua", "-- old\n")
	put(d .. "/tests/run.lua", "local NOT_AUTO = { lib = true, ui = true,\n\tfixtures = true }\n")
	put(d .. "/fakelua.sh", '#!/bin/bash\nif [ "$1" = tools/pr-scope.lua ]; then exec "' .. REAL_LUA .. '" "$@"; fi\necho "$*" >> "' .. d .. '/calls.txt"\necho "5 passed, 0 failed, 0 pending, 0 skipped"\nexit 0\n')
	put(d .. "/fakepy.sh", "#!/bin/bash\necho '0 hits'\nexit 0\n")
	put(d .. "/.gitignore", "tests/out/\ncalls.txt\nfake*.sh\n")
	sh('cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base')
	return d
end
local function checks(d, env, args)
	return sh('unset WUBER_SUITE_BUSY WUBER_SHARDS WUBER_SUITE_PARENT WUBER_SUITE_NESTED WUBER_CORES WUBER_SUITE_LOCK WUBER_SUITE_CACHE WUBER_SUITE_SLOTS WUBER_SUITE_FRESH WUBER_WOW_EXE; cd "' .. d .. '" && export ' .. env .. ' && WUBER_LUA="' .. d .. '/fakelua.sh" PYTHON="' .. d .. '/fakepy.sh" bash tools/pr-checks.sh . --base base ' .. args .. '; echo "exit=$?"')
end
local function shardsOf(calls)
	local seen = {}
	for k, n in calls:gmatch("%-%-shard (%d+)/(%d+)") do seen[#seen + 1] = k .. "/" .. n end
	table.sort(seen)
	return table.concat(seen, ",")
end

-- guard: infra, failed before because pr-checks.sh ran 16 shards whether or not the game was running
T.test("pr-checks: while the game runs a full gate uses 2 shards even when 16 are asked for, and says so", function()
	local d = tree()
	-- a changed existing test needs the full gate (a tools/ script that is not gate machinery is a small change since 3 Dec)
	put(d .. "/tests/mutation/old_test.lua", "-- changed\n")
	sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm tools')
	local out = checks(d, "WUBER_WOW_RUNNING=1 WUBER_CORES=32", "--suite --shards 16")
	ok(out:find("mode=full", 1, true), out)
	ok(out:find("Wow.exe running: at most 2 shards", 1, true), out)
	ok(out:find("=> PASS", 1, true), out)
	local calls = sh('cat "' .. d .. '/calls.txt"')
	eq(shardsOf(calls), "1/2,2/2", calls)
	ok(calls:find("--join 2", 1, true), calls)
end)

-- guard: infra, failed before because pr-checks.sh defaulted to 16 shards, then held a free PC to 4
T.test("pr-checks: without the game a full gate uses 8 shards on a free PC, at most 8, and 4 beside another suite", function()
	local d = tree()
	-- a changed existing test needs the full gate (a tools/ script that is not gate machinery is a small change since 3 Dec)
	put(d .. "/tests/mutation/old_test.lua", "-- changed\n")
	sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm tools')
	local out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_CORES=32", "--suite")
	ok(out:find("game not running: at most 8 shards", 1, true), out)
	ok(out:find("=> PASS", 1, true), out)
	local calls = sh('cat "' .. d .. '/calls.txt"')
	eq(shardsOf(calls), "1/8,2/8,3/8,4/8,5/8,6/8,7/8,8/8", calls)
	sh('mv "' .. d .. '/calls.txt" "' .. d .. '/calls-1.txt"')
	out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_SUITE_FRESH=1 WUBER_CORES=32", "--suite --shards 16")
	ok(out:find("=> PASS", 1, true), out)
	calls = sh('cat "' .. d .. '/calls.txt"')
	ok(calls:find("--join 8", 1, true), calls)
	sh('mv "' .. d .. '/calls.txt" "' .. d .. '/calls-2.txt"')
	out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_SUITE_FRESH=1 WUBER_SUITE_BUSY=1 WUBER_CORES=32", "--suite")
	ok(out:find("another suite holds the suite lock: at most 4 shards", 1, true), out)
	calls = sh('cat "' .. d .. '/calls.txt"')
	eq(shardsOf(calls), "1/4,2/4,3/4,4/4", calls)
end)

-- guard: infra; the light full gate (the default since 28 Nov) starts no shards: one quick-check at below-normal priority
T.test("pr-checks: the fast gate for changed code prints its (fast gate) meaning, starts one process at below-normal priority and no shards", function()
	local d = tree()
	put(d .. "/tools/x.sh", "# y\n")
	put(d .. "/tools/quick-check.sh", '#!/bin/bash\necho run >> tests/out/quick-runs.txt\nif [ -r /proc/$$/winpid ]; then read -r w < /proc/$$/winpid; python "$(dirname "$0")/below-normal.py" --show "$w"; else n=$(ps -o ni= -p $$ 2>/dev/null | tr -d " "); if [ -z "$n" ] || [ "$n" -ge 10 ]; then echo below-normal; else echo "nice $n"; fi; fi > tests/out/quick-prio.txt\necho "quick-check: PASS (1 tests)"\nexit 0\n')
	sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm tools')
	local out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_CORES=32", "--mode fast")
	ok(out:find("fast gate for changed code", 1, true), out)
	ok(out:find("PASS (fast gate)", 1, true), out)
	ok(out:find("the hosted full suite is the required check", 1, true), out)
	ok(out:find("suite=quick", 1, true), out)
	ok(out:find("=> PASS", 1, true), out)
	local runs = sh('cat "' .. d .. '/tests/out/quick-runs.txt"')
	eq(select(2, runs:gsub("run", "")), 1, runs)
	eq((sh('cat "' .. d .. '/tests/out/quick-prio.txt"'):gsub("%s+$", "")), "below-normal")
	local calls = sh('cat "' .. d .. '/calls.txt"')
	ok(not calls:find("--shard", 1, true), calls)
end)

-- guard: infra, failed before because pr-checks.sh did not look for the game
T.test("pr-checks: while the game runs the fast gate still runs the new test 3 times", function()
	local d = tree()
	put(d .. "/tests/mutation/new_guards_test.lua", "-- new\n")
	sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm new')
	-- a lone new test is a small change since 3 Dec; --mode fast asks for the stricter fast gate it still fits
	local out = checks(d, "WUBER_WOW_RUNNING=1 WUBER_CORES=32", "--mode fast")
	ok(out:find("mode=fast", 1, true), out)
	ok(out:find("suite=5/0x3", 1, true), out)
	ok(out:find("Wow.exe running", 1, true), out)
	local calls = sh('cat "' .. d .. '/calls.txt"')
	local n = 0
	for _ in calls:gmatch("tests/run%.lua %-%-files=mutation/new_guards_test") do n = n + 1 end
	eq(n, 3, calls)
end)
