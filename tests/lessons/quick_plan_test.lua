-- tests/lessons/quick_plan_test.lua: the chunk planner (tools/quick-plan.lua) and the time limit's own result.
-- A change to the network files picked far more than a chunk's 600 s of slow tests, the parts were dealt round robin by name,
-- and two of the chunks were killed by the limit with no failing test, reported as a plain FAIL.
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
	local path = TMP .. "/wuber-qc-plan-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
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
local REAL_LUA = (os.getenv("WUBER_LUA") or (arg and arg[-1]) or "lua5.1"):gsub("\\", "/")

local function put(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
end
local seq2 = 0
local function newdir(tag)
	seq2 = seq2 + 1
	local d = outDir() .. "/" .. tag .. "-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq2
	sh('mkdir -p "' .. d .. '"')
	return d
end

-- the planner over made-up parts: returns the chunks, and part/name -> how often it was planned
local function plan(times, list, partNames, share)
	local d = newdir("qc-plan")
	put(d .. "/times.txt", times)
	put(d .. "/list.txt", list)
	-- (always set: the hosted job that runs this test has a share of its own in the environment)
	local out = sh('WUBER_QUICK_PART=' .. (share or "") .. ' "' .. REAL_LUA .. '" "' .. root() .. '/tools/quick-plan.lua" --list="' .. d .. '/list.txt" --times="' .. d
		.. '/times.txt" --parts=' .. partNames .. ' --out="' .. d .. '" --target=300 --jobs=2')
	local inList = {}
	for part, name in list:gmatch("PART\t([^\t]+)\t([^\n]+)") do
		inList[part] = inList[part] or {}
		table.insert(inList[part], name)
	end
	local chunks, seen = {}, {}
	for _, est, nt, parts, nf in out:gmatch("pchunk\t(%d+)\t(%d+)\t(%d+)\t(%S+)\t([^\r\n]+)") do
		chunks[#chunks + 1] = { est = tonumber(est), n = tonumber(nt), parts = parts }
		if nf == "-" then
			for p in parts:gmatch("[^,]+") do
				seen["part " .. p] = (seen["part " .. p] or 0) + 1
				for _, name in ipairs(inList[p] or {}) do seen[name] = (seen[name] or 0) + 1 end
			end
		else
			local f = assert(io.open(nf, "rb"))
			for name in f:read("*a"):gmatch("[^\r\n]+") do seen[name] = (seen[name] or 0) + 1 end
			f:close()
		end
	end
	return chunks, seen, out
end

T.test("quick-plan: times far over the limit make enough chunks, and every test is planned exactly once", function()
	local times, list, names = {}, {}, {}
	local function add(part, name, secs)
		names[#names + 1] = name
		list[#list + 1] = "PART\t" .. part .. "\t" .. name
		if secs then times[#times + 1] = secs .. "\t" .. name end
	end
	for p = 1, 12 do for i = 1, 5 do add("net/p" .. p, "p" .. p .. " test " .. i, 40) end end -- 12 parts of 200 s
	for i = 1, 30 do add("net/big", "big test " .. i, 50) end -- one part of 1500 s: split by test
	for i = 1, 40 do add("net/new", "new test " .. i) end -- no time recorded: slow
	local parts = {}
	for p = 1, 12 do parts[p] = "net/p" .. p end
	parts[#parts + 1] = "net/big,net/new,net/empty"
	local chunks, seen, out = plan(table.concat(times, "\n"), table.concat(list, "\n") .. "\n", table.concat(parts, ","))
	-- 2400 + 1500 + 40 x 20 + the empty part
	ok(#chunks >= 16, "enough chunks for 4,700 s at 300 s each: " .. #chunks .. " " .. out)
	for _, c in ipairs(chunks) do ok(c.est <= 300, "no chunk planned over the target: " .. out) end
	for _, n in ipairs(names) do eq(seen[n], 1, n .. ": " .. out) end
	eq(seen["part net/empty"], 1, "a part with no listed test still runs: " .. out)
end)

T.test("quick-plan: the parts 1/4 to 4/4 of a release run together plan every test exactly once, in even shares", function()
	local times, list, names, parts = {}, {}, {}, {}
	local function add(part, name, secs)
		names[#names + 1] = name
		list[#list + 1] = "PART\t" .. part .. "\t" .. name
		if secs then times[#times + 1] = secs .. "\t" .. name end
	end
	for p = 1, 20 do parts[p] = "net/p" .. p for i = 1, 6 do add("net/p" .. p, "p" .. p .. " test " .. i, 5 + p) end end
	for i = 1, 40 do add("net/big", "big test " .. i, 30) end -- split by test
	for i = 1, 20 do add("net/new", "new test " .. i) end -- no time recorded
	parts[#parts + 1] = "net/big,net/new,net/empty"
	local t, l, p = table.concat(times, "\n"), table.concat(list, "\n") .. "\n", table.concat(parts, ",")
	local total, seen, said = {}, {}, ""
	for k = 1, 4 do
		local chunks, mine, out = plan(t, l, p, k .. "/4")
		ok(#chunks > 0, "part " .. k .. " has work: " .. out)
		ok(out:find("quick-plan: part " .. k .. " of 4: ", 1, true), "the log says the share: " .. out)
		total[k] = 0
		for _, c in ipairs(chunks) do total[k] = total[k] + c.est end
		for n, c in pairs(mine) do seen[n] = (seen[n] or 0) + c end
		said = said .. out
	end
	for _, n in ipairs(names) do eq(seen[n], 1, n .. " is in exactly one share: " .. said) end
	eq(seen["part net/empty"], 1, "a part with no listed test is in one share: " .. said)
	table.sort(total)
	ok(total[4] <= total[1] * 1.1, "the shares are even: " .. table.concat(total, " "))
	-- one runner: the plan as it was, word for word
	local _, _, plain = plan(t, l, p)
	local _, _, one = plan(t, l, p, "1/1")
	local function tidy(s) return (s:gsub("%S*pnames", "pnames")) end
	eq(tidy(one), tidy(plain), "1/1 is the whole plan")
	-- a wrong share plans nothing, so quick-check.sh runs every part rather than none
	local bad, _, why = plan(t, l, p, "5/4")
	eq(#bad, 0, why)
	ok(why:find("WUBER_QUICK_PART must be k/n", 1, true), why)
end)

T.test("quick-check.sh: a chunk killed by its time limit says TIMED OUT, names the test, and is not a test failure", function()
	local d = newdir("qc-timeout")
	sh('mkdir -p "' .. d .. '/tools" "' .. d .. '/tests/out" "' .. d .. '/Wuber"')
	sh('cp "' .. root() .. '/tools/quick-check.sh" "' .. d .. '/tools/quick-check.sh"')
	put(d .. "/tests/run.lua", "local NOT_AUTO = { tools = true }\n")
	put(d .. "/tools/tests-for.lua", "-- the fake Lua answers for it\n")
	put(d .. "/.gitignore", "tests/out/\n")
	put(d .. "/fakelua.sh", [[#!/bin/bash
case "$*" in
  *"tools/tests-for.lua"*) echo "tests: --files=slowpart"; exit 0 ;;
  *"tests/run.lua --files="*) echo "the slow test" > "$WUBER_TEST_MARK"; exec sleep 20 ;;
  *) echo "1 passed, 0 failed, 0 pending, 0 skipped"; exit 0 ;;
esac
]])
	put(d .. "/Wuber/Foo.lua", "local x = 1\n")
	sh('chmod +x "' .. d .. '/fakelua.sh" && cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base')
	put(d .. "/Wuber/Foo.lua", "local x = 2\n")
	local out = sh('cd "' .. d .. '" && WUBER_QUICK_PART_TIMEOUT=2 QC_JOBS=2 WUBER_LUA="' .. d
		.. '/fakelua.sh" bash tools/quick-check.sh . --since HEAD --no-ratchet --no-surface; echo "exit=$?"')
	ok(out:find("chunk p TIMED OUT after 2 s (no failing test); it was running: the slow test", 1, true), out)
	ok(out:find("quick-check: TIMEOUT: ", 1, true), out)
	ok(not out:find("quick-check: FAIL", 1, true), out)
	ok(out:find("exit=3", 1, true), out)
end)
