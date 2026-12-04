-- The local gate runs the hosted layout-languages check when words players see change, and a version bump's quick check
-- finishes (job 4696, after PR 461: the hosted text fit check failed after the push because tools/pr-checks.sh had not run it,
-- and the light gate's quick-check chunk 1 held every test of a version bump and hit its 300 s limit, then 900 s, with 0 failures).
--   * tools/text-scope.sh: Locales, UI, Theme, player text on a changed Wuber/Drive line, a new Drive file, the gate's own files
--     need the languages pass; a Drive change without words, a comment, tests or docs do not
--   * tools/pr-checks.sh: the fast and the full gate run "tools/layout-check.lua --languages-only --jobs 8" (2 while the game runs),
--     the English layout check gets --no-languages, and a failure names its scene and label, one line a problem
--   * tools/quick-select.lua --chunk-secs and tools/quick-check.sh: a whole-suite selection is many chunks, each with a time limit
--     that fits its own estimate (300 s + 4 x the estimate)
-- The pr-checks cases run it on a throwaway git tree with a fake Lua, so no real suite or layout check starts.
local T = ...
local eq, ok = T.eq, T.ok

local seq = 0
local function tmpbase() return (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/") end
local function sh(cmd)
	seq = seq + 1
	local path = tmpbase() .. "/wuber-prlang-cmd-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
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
local function newdir(tag) return tmpbase() .. "/wuber-prlang-" .. tag .. "-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq end
local function commit(d, msg) sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm "' .. (msg or "c") .. '"') end

-- text-scope: a tree whose base holds a Drive file, a Locales file and a test
local function scopeTree()
	local d = newdir("scope")
	put(d .. "/Wuber/Drive/Plan.lua", 'local DR = {}\nfunction DR.Go(plan)\n\tplan.color = "wait"\n\tplan.title = W.L["Waiting"]\nend\n')
	put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "Warten"\n')
	put(d .. "/tests/mutation/old_test.lua", "-- old\n")
	sh('cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base')
	return d
end
local function scope(d) return (sh('cd "' .. d .. '" && bash "' .. ROOT .. '/tools/text-scope.sh" base'):gsub("%s+$", "")) end
local function reset(d) sh('cd "' .. d .. '" && git reset -q --hard base && git clean -qfd') end

-- guard: infra, failed before because tools/text-scope.sh did not exist (the languages pass ran only for Theme, UI and Locales)
T.test("text-scope: words players see need the languages pass; a Drive change without words, a comment or a test does not", function()
	local d = scopeTree()
	eq(scope(d), "languages=skip", "no change")
	put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "Bitte warten"\n')
	ok(scope(d):find("^languages=run Wuber/Locales/deDE.lua"), scope(d))
	reset(d)
	put(d .. "/Wuber/Drive/Plan.lua", 'local DR = {}\nfunction DR.Go(plan)\n\tplan.color = "busy"\n\tplan.title = W.L["Waiting"]\nend\n')
	eq(scope(d), "languages=skip", "a one-word literal (a colour key) is not player text")
	reset(d)
	put(d .. "/Wuber/Drive/Plan.lua", 'local DR = {}\n-- a note about the plan, with "quoted words" in it\nfunction DR.Go(plan)\n\tplan.color = "wait"\n\tplan.title = W.L["Waiting"]\nend\n')
	eq(scope(d), "languages=skip", "a comment line is not player text")
	reset(d)
	put(d .. "/Wuber/Drive/Plan.lua", 'local DR = {}\nfunction DR.Go(plan)\n\tplan.color = "wait"\n\tplan.title = W.L["Waiting for the crew"]\nend\n')
	ok(scope(d):find("^languages=run Wuber/Drive/Plan.lua"), scope(d))
	reset(d)
	put(d .. "/Wuber/Drive/Plan.lua", 'local DR = {}\nfunction DR.Go(plan)\n\tplan.color = "wait"\n\tplan.title = W.L["Waiting"]\n\treturn false, "clickers offline"\nend\n')
	ok(scope(d):find("^languages=run Wuber/Drive/Plan.lua"), "a two-word literal: " .. scope(d))
	reset(d)
	put(d .. "/Wuber/Drive/Plan.lua", 'local DR = {}\nfunction DR.Go(plan)\n\tplan.color = "wait"\n\tplan.title = W.Lf("%s is in the group", plan.name)\nend\n')
	ok(scope(d):find("^languages=run Wuber/Drive/Plan.lua"), "W.Lf: " .. scope(d))
	reset(d)
	put(d .. "/Wuber/Drive/New.lua", "return 1\n")
	ok(scope(d):find("^languages=run Wuber/Drive/New.lua"), "an untracked new Drive file: " .. scope(d))
	commit(d, "new drive file")
	ok(scope(d):find("^languages=run Wuber/Drive/New.lua"), "a committed new Drive file: " .. scope(d))
	reset(d)
	put(d .. "/tests/mutation/old_test.lua", '-- changed\nlocal s = "some words here"\n')
	eq(scope(d), "languages=skip", "a test is not player text")
	for _, p in ipairs({ "Wuber/UI/Driver/Draw.lua", "Wuber/Theme/Tokens.lua", "tools/layout-check.lua", "tests/locale/fit_known.lua", "tests/layout/engine.lua" }) do
		reset(d)
		put(d .. "/" .. p, "-- x\n")
		ok(scope(d):find("^languages=run " .. p:gsub("%p", "%%%0")), p .. ": " .. scope(d))
	end
end)

-- guard: infra, failed before because tools/cpu-friendly.sh had no friendly_jobs (the languages pass took no game-friendly --jobs)
T.test("cpu-friendly: friendly_jobs keeps 8 without the game; while it runs at most 2 and never more than half the cores", function()
	local function fj(env, n)
		return (sh('unset WUBER_WOW_RUNNING WUBER_WOW_EXE WUBER_CORES; export ' .. env .. '; . "' .. ROOT .. '/tools/cpu-friendly.sh"; friendly_jobs ' .. n):gsub("%s+$", ""))
	end
	eq(fj("WUBER_WOW_RUNNING=0 WUBER_CORES=32", "8"), "8")
	eq(fj("WUBER_WOW_RUNNING=0 WUBER_CORES=32", ""), "8")
	eq(fj("WUBER_WOW_RUNNING=1 WUBER_CORES=32", "8"), "2")
	eq(fj("WUBER_WOW_RUNNING=1 WUBER_CORES=2", "8"), "1")
end)

-- guard: infra, failed before because quick-check always ran on 8 processes (a version bump took about 26 minutes)
T.test("cpu-friendly: friendly_qc_jobs is 12 without the game when 20 GB or more are free, else 8", function()
	local function qj(env)
		return (sh('unset WUBER_WOW_RUNNING WUBER_WOW_EXE WUBER_CORES WUBER_FREE_GB; export ' .. env .. '; . "' .. ROOT .. '/tools/cpu-friendly.sh"; friendly_qc_jobs'):gsub("%s+$", ""))
	end
	eq(qj("WUBER_WOW_RUNNING=0 WUBER_FREE_GB=28"), "12")
	eq(qj("WUBER_WOW_RUNNING=0 WUBER_FREE_GB=20"), "12")
	eq(qj("WUBER_WOW_RUNNING=0 WUBER_FREE_GB=19"), "8")
	eq(qj("WUBER_WOW_RUNNING=1 WUBER_FREE_GB=28"), "8")
	local g = sh('unset WUBER_FREE_GB; . "' .. ROOT .. '/tools/cpu-friendly.sh"; friendly_free_gb'):gsub("%s+$", "")
	ok(g:match("^%d+$"), "free memory reads as a whole number of GB: " .. g)
end)

-- pr-checks on a throwaway tree: a fake Lua that logs its arguments and passes, unless FAKE_LANG_FAIL is set for the languages pass
local function tree()
	local d = newdir("gate")
	sh('mkdir -p "' .. d .. '/tools" && cd "' .. ROOT .. '/tools" && cp pr-checks.sh pr-scope.lua cpu-friendly.sh below-normal.py text-scope.sh "' .. d .. '/tools/"')
	put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "Warten"\n')
	put(d .. "/Wuber/Core/Net.lua", "return 1\n")
	put(d .. "/tests/mutation/old_test.lua", "-- old\n")
	put(d .. "/tests/locale/old_test.lua", "-- old\n")
	put(d .. "/tests/run.lua", "local NOT_AUTO = { lib = true, ui = true,\n\tfixtures = true }\n")
	put(d .. "/tools/quick-check.sh", '#!/bin/bash\necho "$QC_JOBS" > tests/out/qc-jobs.txt\necho "quick-check: PASS (1 tests)"\nexit 0\n')
	put(d .. "/fakelua.sh", '#!/bin/bash\nif [ "$1" = tools/pr-scope.lua ]; then exec "' .. REAL_LUA .. '" "$@"; fi\necho "$*" >> "' .. d .. '/calls.txt"\n'
		.. 'if [ -n "$FAKE_LANG_FAIL" ] && [[ "$*" == *--languages-only* ]]; then\n'
		.. '  echo \'deDE:console_closed | x1 | 1920x1080 | Build.lua:129(Kit.lua) text "Fenster offen lassen" | cut: 12 px over\'\n'
		.. '  echo \'ruRU:whatsnew_list | x1 | 1920x1080 | ListBar.lua:150(Kit.lua) row | cut: 3 px   [known: inherited]\'\n'
		.. '  echo \'zhCN:chat_float | x1 | 1920x1080 | Button.lua:922(Tokens.lua) title | under: runs under its card\'\n'
		.. '  echo "GAUNTLET layout result=fail shots=9 problems=2 known=1 covered=0 daylight=0 routes=0 languages=2"\n  exit 1\nfi\n'
		.. 'echo "5 passed, 0 failed, 0 pending, 0 skipped"\necho "GAUNTLET layout result=pass shots=9 problems=0 known=0 covered=0 daylight=0 routes=0 languages=0"\nexit 0\n')
	put(d .. "/fakepy.sh", "#!/bin/bash\necho '0 hits'\nexit 0\n")
	put(d .. "/.gitignore", "tests/out/\ncalls.txt\nfake*.sh\n")
	sh('cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base')
	return d
end
local function checks(d, env, args)
	return sh('unset QC_JOBS WUBER_FREE_GB WUBER_SHARDS WUBER_SUITE_PARENT WUBER_SUITE_NESTED WUBER_CORES WUBER_SUITE_LOCK WUBER_SUITE_CACHE WUBER_SUITE_SLOTS WUBER_SUITE_FRESH WUBER_WOW_EXE FAKE_LANG_FAIL; cd "' .. d .. '" && export ' .. env .. ' && WUBER_LUA="' .. d .. '/fakelua.sh" PYTHON="' .. d .. '/fakepy.sh" bash tools/pr-checks.sh . --base base ' .. (args or "") .. '; echo "exit=$?"')
end
local function calls(d) return sh('cat "' .. d .. '/calls.txt" 2>/dev/null') end

-- guard: infra, failed before because the local gate ran the languages pass only inside the English layout check, never with the
-- hosted job's command, and never for player text in a Drive file
T.test("pr-checks: a full gate that changes words runs the hosted languages command beside the English check, which leaves it out", function()
	local d = tree()
	put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "Bitte warten"\n')
	commit(d, "words")
	local plan = checks(d, "WUBER_WOW_RUNNING=0 WUBER_CORES=32", "--plan")
	ok(plan:find("plan languages=run (Wuber/Locales/deDE.lua)", 1, true), plan)
	local out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_CORES=32")
	ok(out:find("mode=full", 1, true), out)
	ok(out:find("languages=0 ", 1, true), out)
	ok(out:find("=> PASS", 1, true), out)
	local c = calls(d)
	ok(c:find("tools/layout-check.lua --languages-only --jobs 8", 1, true), c)
	ok(c:find("tools/layout-check.lua --no-languages", 1, true), c)
end)

-- guard: infra, failed before because the light gate's quick-check always ran on 8 processes
T.test("pr-checks: the light gate gives quick-check 12 processes without the game when memory allows, 8 otherwise", function()
	local d = tree()
	put(d .. "/Wuber/Core/Net.lua", "return 2\n")
	commit(d, "code")
	local function qcjobs(env)
		local out = checks(d, env)
		ok(out:find("=> PASS", 1, true), out)
		return (sh('cat "' .. d .. '/tests/out/qc-jobs.txt"'):gsub("%s+$", ""))
	end
	eq(qcjobs("WUBER_WOW_RUNNING=0 WUBER_FREE_GB=28"), "12")
	eq(qcjobs("WUBER_WOW_RUNNING=0 WUBER_FREE_GB=8"), "8")
	eq(qcjobs("WUBER_WOW_RUNNING=1 WUBER_FREE_GB=28"), "8")
	eq(qcjobs("WUBER_WOW_RUNNING=0 WUBER_FREE_GB=28 QC_JOBS=3"), "3")
end)

-- guard: infra, failed before because the languages pass took the default --jobs while the game ran
T.test("pr-checks: while the game runs the languages pass takes --jobs 2", function()
	local d = tree()
	put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "Bitte warten"\n')
	commit(d, "words")
	local out = checks(d, "WUBER_WOW_RUNNING=1 WUBER_CORES=32")
	ok(out:find("=> PASS", 1, true), out)
	local c = calls(d)
	ok(c:find("tools/layout-check.lua --languages-only --jobs 2", 1, true), c)
	ok(not c:find("--jobs 8", 1, true), c)
end)

-- guard: infra, failed before because the fast gate never ran the languages pass
T.test("pr-checks: the fast gate runs the languages pass too when a new text fit test comes in", function()
	local d = tree()
	put(d .. "/tests/locale/fit_new_test.lua", "-- new\n")
	commit(d, "new fit test")
	local out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_CORES=32", "--mode fast")
	ok(out:find("mode=fast", 1, true), out)
	ok(out:find("languages=0 ", 1, true), out)
	ok(calls(d):find("tools/layout-check.lua --languages-only --jobs 8", 1, true), calls(d))
end)

-- guard: infra, failed before because a code-only change would also have run the pass (or now: it must still be skipped)
T.test("pr-checks: a change with no words players see skips the languages pass", function()
	local d = tree()
	put(d .. "/Wuber/Core/Net.lua", "return 2\n")
	commit(d, "code")
	local out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_CORES=32")
	ok(out:find("languages=- ", 1, true), out)
	ok(out:find("=> PASS", 1, true), out)
	ok(not calls(d):find("--languages-only", 1, true), calls(d))
	ok(checks(d, "WUBER_WOW_RUNNING=0", "--plan"):find("plan languages=skip", 1, true))
end)

-- guard: infra, failed before because a failing languages pass printed only "layout=<n>" with no scene or label
T.test("pr-checks: a failing languages pass fails the gate and names each scene, label and kind, not the known ones", function()
	local d = tree()
	put(d .. "/Wuber/Locales/deDE.lua", 'L["Waiting"] = "Bitte warten"\n')
	commit(d, "words")
	local out = checks(d, "WUBER_WOW_RUNNING=0 WUBER_CORES=32 FAKE_LANG_FAIL=1")
	ok(out:find('pr-checks: languages FAIL: deDE:console_closed | Build.lua:129(Kit.lua) text "Fenster offen lassen" | cut', 1, true), out)
	ok(out:find("pr-checks: languages FAIL: zhCN:chat_float | Button.lua:922(Tokens.lua) title | under", 1, true), out)
	ok(not out:find("ListBar.lua:150", 1, true), "a known problem is not listed: " .. out)
	ok(out:find("languages=2(exit 1)", 1, true), out)
	ok(out:find("=> FAIL", 1, true), out)
	ok(out:find("exit=1", 1, true), out)
	ok(not out:find("PASS (full gate)", 1, true), out)
end)

-- quick-select: a made-up map of 100 tests of 10 s each, every one running Core/Base.lua (a version bump selects them all)
local function selectTree()
	local d = newdir("select")
	local m, t = {}, {}
	for i = 1, 100 do m[#m + 1] = ("t%03d\tCore/Base.lua"):format(i) t[#t + 1] = ("10\tt%03d"):format(i) end
	put(d .. "/map.txt", table.concat(m, "\n") .. "\n")
	put(d .. "/times.txt", table.concat(t, "\n") .. "\n")
	sh('mkdir -p "' .. d .. '/out"')
	return d
end
local function sel(d, args)
	sh('rm -f "' .. d .. '"/out/names-*.txt')
	return sh('cd "' .. ROOT .. '" && "' .. REAL_LUA .. '" tools/quick-select.lua --map="' .. d .. '/map.txt" --out="' .. d .. '/out" --times="' .. d .. '/times.txt" ' .. args .. ' Wuber/Core/Base.lua')
end
local function chunks(out)
	local n, most = 0, 0
	for _, s in out:gmatch("chunk: (%d+) (%d+)") do n = n + 1 most = math.max(most, tonumber(s)) end
	return n, most
end

-- guard: infra, failed before because quick-select made at most --jobs chunks, so a 1-job run put a whole suite in one chunk
T.test("quick-select: --chunk-secs splits a whole-suite selection so no chunk is planned longer than that", function()
	local d = selectTree()
	local out = sel(d, "--jobs=1")
	ok(out:find("selected 100 tests", 1, true), out)
	eq(select(1, chunks(out)), 1, "without --chunk-secs one job is one chunk of the whole selection: " .. out)
	eq(select(2, chunks(out)), 1000, out)
	out = sel(d, "--jobs=1 --chunk-secs=100")
	eq(select(1, chunks(out)), 10, out)
	eq(select(2, chunks(out)), 100, out)
	eq((sh('ls "' .. d .. '"/out/names-*.txt | wc -l'):gsub("%s+", "")), "10")
	eq((sh('cat "' .. d .. '"/out/names-*.txt | grep -c .'):gsub("%s+", "")), "100", "every test in exactly one chunk")
	out = sel(d, "--jobs=1 --chunk-secs=100 --max-chunks=4")
	eq(select(1, chunks(out)), 4, out)
	out = sel(d, "--jobs=7 --chunk-secs=100")
	eq(select(1, chunks(out)), 10, out)
	out = sel(d, "--jobs=7 --chunk-secs=5000")
	eq(select(1, chunks(out)), 7, "a long --chunk-secs never makes fewer chunks than --jobs: " .. out)
end)

-- guard: infra, failed before because quick-check gave every names chunk 300 s whatever its size
T.test("quick-check: a version bump's selection is chunks of about QC_CHUNK_SECS, each with a limit of 300 s + 4 x its estimate", function()
	local d = selectTree()
	local g = newdir("qc")
	sh('mkdir -p "' .. g .. '/tools" "' .. g .. '/tests/fixtures" && cd "' .. ROOT .. '/tools" && cp quick-check.sh quick-select.lua tests-for.lua gates.lua "' .. g .. '/tools/" && cp "' .. d .. '/times.txt" "' .. g .. '/tests/fixtures/test-times.txt"')
	put(g .. "/tests/run.lua", "local NOT_AUTO = { lib = true,\n\tfixtures = true }\n")
	put(g .. "/Wuber/Core/Base.lua", 'W.VERSION = "1.0.0"\n')
	put(g .. "/.gitignore", "tests/out/\n")
	sh('cd "' .. g .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base')
	put(g .. "/Wuber/Core/Base.lua", 'W.VERSION = "1.0.1"\n')
	commit(g, "version")
	local out = sh('cd "' .. g .. '" && QC_MAP="' .. d .. '/map.txt" QC_JOBS=2 QC_CHUNK_SECS=100 WUBER_LUA="' .. REAL_LUA .. '" bash tools/quick-check.sh . --since base --no-surface --list')
	local n = 0
	for tests, est, limit in out:gmatch("chunk %d+: (%d+) tests, about (%d+) s, limit (%d+) s") do
		n = n + 1
		eq(tests, "10", out)
		eq(est, "100", out)
		eq(limit, "700", out)
	end
	eq(n, 10, out)
end)
