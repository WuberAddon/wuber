-- tests/lessons/quick_check_no_plain_test.lua: tools/quick-check.sh --no-plain and its chunking (job 4573).
-- The hosted quick-changed job ran every selected test twice (plain and with the surface guard) in JOBS round-robin chunks,
-- 8 processes on a 4-core runner, while the suite jobs of the same run already ran every test plain: a pull request that
-- touched the test machinery hit the 600 s part timeout. --no-plain keeps only the guarded twin; chunks are now three per
-- process slot so the queue keeps every slot busy. These tests run quick-check.sh in a small throwaway repository with a
-- fake Lua that records each tests/run.lua call.
local T = ...
local rawTest, eq, ok = T.test, T.eq, T.ok

local WIN = package.config:sub(1, 1) == "\\"
local function exists(p)
	local h = p and io.open(p, "rb")
	if h then h:close() return true end
	return false
end
local function findBash()
	for _, name in ipairs({ "WUBER_BASH", "BASH" }) do
		local v = os.getenv(name)
		if v and v ~= "" then return v end
	end
	if WIN then
		for _, pf in ipairs({ os.getenv("ProgramFiles"), os.getenv("ProgramW6432"), os.getenv("ProgramFiles(x86)") }) do
			for _, rel in ipairs({ "\\Git\\bin\\bash.exe", "\\Git\\usr\\bin\\bash.exe" }) do
				if pf and exists(pf .. rel) then return pf .. rel end
			end
		end
	end
	return "bash"
end
local BASH = findBash()
local TMP = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/")

local seq = 0
local function sh(cmd)
	seq = seq + 1
	local path = TMP .. "/wuber-qc-noplain-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
	local f = assert(io.open(path, "wb"))
	f:write(cmd, "\n")
	f:close()
	local run = '"' .. BASH .. '" "' .. path .. '" 2>&1'
	if WIN then run = '"' .. run .. '"' end
	local p = io.popen(run)
	local out = p:read("*a")
	p:close()
	os.remove(path)
	return out
end

local _root, _out
local function root()
	if not _root then _root = sh("pwd"):gsub("%s+$", "") end
	return _root
end
local function outDir()
	if not _out then _out = sh("pwd -W 2>/dev/null || pwd"):gsub("%s+$", "") .. "/tests/out" end
	return _out
end
local created = {}
local function test(name, fn)
	rawTest(name, function()
		local good, err = pcall(fn)
		for _, d in ipairs(created) do
			sh('chmod -R u+w "' .. d .. '" 2>/dev/null; rm -rf "' .. d .. '"')
		end
		created = {}
		if not good then error(err, 0) end
	end)
end

local function put(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
end

local PARTS = { "p01", "p02", "p03", "p04", "p05", "p06", "p07", "p08", "p09", "p10", "p11", "p12" }

-- per-run folder under tests/out/, cleaned at the end of each test
local function makeRepo()
	seq = seq + 1
	local d = outDir() .. "/qc-noplain-" .. os.time() .. "-" .. math.floor(os.clock() * 1000000) .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq
	created[#created + 1] = d
	sh('mkdir -p "' .. d .. '/tools" "' .. d .. '/tests/out" "' .. d .. '/Wuber" "' .. d .. '/qc-cache"')
	sh('cp "' .. root() .. '/tools/quick-check.sh" "' .. d .. '/tools/quick-check.sh"')
	put(d .. "/tests/run.lua", "local NOT_AUTO = { tools = true }\n")
	put(d .. "/tests/surface-guard.lua", "-- the guard is here, so the surface group may run\n")
	put(d .. "/tools/tests-for.lua", "-- the fake Lua answers for it\n")
	put(d .. "/tools/check.lua", "")
	put(d .. "/tools/arch-guard.lua", "")
	put(d .. "/.gitignore", "tests/out/\nqc-cache/\n")
	-- the fake Lua: tests-for.lua names the twelve parts; run.lua --files=a,b passes one test a part (FAKE_FAIL=<part> fails
	-- that part's guarded run) and logs "S=<WUBER_SURFACE> <parts>"; a run.lua filter call logs "S=.. filter"
	put(d .. "/fakelua.sh", [[#!/bin/bash
args="$*"
case "$args" in
  *"tools/tests-for.lua"*) echo "tests: --files=]] .. table.concat(PARTS, ",") .. [["; exit 0 ;;
  *"tests/run.lua --files="*)
    files="${args#*--files=}"; files="${files%% *}"
    echo "S=${WUBER_SURFACE:-0} $files" >> tests/out/calls.txt
    n=$(printf '%s\n' "$files" | tr ',' '\n' | grep -c .)
    if [ "${WUBER_SURFACE:-0}" = 1 ] && [ -n "$FAKE_FAIL" ] && printf ',%s,' "$files" | grep -q ",$FAKE_FAIL,"; then
      echo "$((n - 1)) passed, 1 failed, 0 pending, 0 skipped"; exit 1
    fi
    echo "$n passed, 0 failed, 0 pending, 0 skipped"; exit 0 ;;
  *"tests/run.lua"*) echo "S=${WUBER_SURFACE:-0} filter" >> tests/out/calls.txt; echo "1 passed, 0 failed, 0 pending, 0 skipped"; exit 0 ;;
  *) exit 0 ;;
esac
]])
	put(d .. "/Wuber/Foo.lua", "local x = 1\n")
	sh('chmod +x "' .. d .. '/fakelua.sh" "' .. d .. '/tools/quick-check.sh"')
	sh('cd "' .. d .. '" && { git init -q 2>/dev/null; true; } && git config user.name "Test" && git config user.email "test@example.com" && git add -A && git commit -q --allow-empty -m "base"')
	put(d .. "/Wuber/Foo.lua", "local x = " .. os.time() .. seq .. "\n")
	sh('cd "' .. d .. '" && git add -A && git commit -q -m "change Foo"')
	return d
end

-- run quick-check in the repo; returns its output and the calls the fake Lua logged
local function run(d, env, flags)
	-- (a guarded run of this very test must not hand its own switch on: the plain runs would all count as guarded ones)
	local out = sh('cd "' .. d .. '" && : > tests/out/calls.txt && env -u WUBER_SURFACE ' .. env .. ' QC_JOBS=2 QC_CACHE="' .. d .. '/qc-cache" WUBER_LUA="' .. d
		.. '/fakelua.sh" bash tools/quick-check.sh . --since HEAD~1 --no-ratchet ' .. flags .. '; echo "exit=$?"')
	local calls = { plain = {}, surf = {}, plainCalls = 0, surfCalls = 0, filters = 0 }
	local h = io.open(d .. "/tests/out/calls.txt", "rb")
	for line in (h and h:read("*a") or ""):gmatch("[^\n]+") do
		local s, what = line:match("^S=(%d) (.*)$")
		if what == "filter" then calls.filters = calls.filters + 1
		elseif s then
			local bucket = s == "1" and calls.surf or calls.plain
			if s == "1" then calls.surfCalls = calls.surfCalls + 1 else calls.plainCalls = calls.plainCalls + 1 end
			for p in what:gmatch("[^,]+") do bucket[p] = (bucket[p] or 0) + 1 end
		end
	end
	if h then h:close() end
	return out, calls
end

local function eachOnce(bucket, out)
	for _, p in ipairs(PARTS) do eq(bucket[p], 1, p .. " ran once: " .. out) end
end

test("quick-check.sh: by default every selected part runs once plain and once guarded, in three chunks a process slot", function()
	local d = makeRepo()
	local out, c = run(d, "", "")
	ok(out:find("quick-check: PASS (", 1, true), out)
	ok(out:find("exit=0", 1, true), out)
	eachOnce(c.plain, out)
	eachOnce(c.surf, out)
	eq(c.plainCalls, 6, "QC_JOBS=2: six plain chunks: " .. out)
	eq(c.surfCalls, 6, "and six guarded twins: " .. out)
	ok(c.filters > 0, "no coverage map: the whole-repo filter tests run plain")
end)

test("quick-check.sh --no-plain: only the guarded run of each selected part, no plain test at all, the checks still run", function()
	local d = makeRepo()
	local out, c = run(d, "", "--no-plain")
	ok(out:find("quick-check: PASS (12 tests,", 1, true), "PASS counts the guarded tests: " .. out)
	ok(out:find("plain run left out (--no-plain)", 1, true), out)
	eachOnce(c.surf, out)
	eq(next(c.plain), nil, "no plain --files run: " .. out)
	eq(c.plainCalls, 0, out)
	eq(c.filters, 0, "the plain whole-repo filter tests are left to the suite too: " .. out)
	local out2, c2 = run(d, "QC_PLAIN=0", "")
	ok(out2:find("quick-check: PASS (12 tests,", 1, true), "QC_PLAIN=0 is the same as --no-plain: " .. out2)
	eq(c2.plainCalls, 0, out2)
	eachOnce(c2.surf, out2)
end)

test("quick-check.sh --no-plain: a guard hit still fails the check", function()
	local d = makeRepo()
	local out = run(d, "FAKE_FAIL=p07", "--no-plain")
	ok(out:find("quick-check: FAIL:", 1, true), out)
	ok(out:find("surface: p", 1, true), "named as a surface failure: " .. out)
	ok(out:find("exit=1", 1, true), out)
end)
