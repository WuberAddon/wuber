-- tools/perf-audit.lua --own counts the garbage made while Wuber's code is running, apart from the fake game's. Each test
-- here plants something in a copy of the addon and measures it with the real tool (a one-minute rider session). And the
-- addon's loadstring: what it makes runs in the addons' globals, never in the real ones. Loaded by tests/run.lua.
local T = ...
local H, eq, ok = T.H, T.eq, T.ok
local LUA = os.getenv("WUBER_LUA") or "lua5.1"
local root = T.dir .. "/.."
local windows = package.config:sub(1, 1) == "\\"

local function slurp(path)
	local f = assert(io.open(path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end
local function put(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
end

-- Every process gets its own folder in the OS temp folder, and every test its own folder in that one (shards run as
-- separate processes at the same time: in a shared folder one shard's planted files and reports overwrote another's).
-- Each test removes its own folder when it ends. The names are all the same length, so every run loads like paths.
local temp = (os.getenv("TEMP") or os.getenv("TMPDIR") or os.getenv("TMP") or "/tmp"):gsub("\\", "/"):gsub("/+$", "")
local unique = os.tmpname()
os.remove(unique) -- only the name is wanted; on Windows tmpname makes a file in the drive root
local mine = temp .. "/wuber-perf-own-" .. os.time() .. "-" .. (tostring({}):gsub("%W", "")) .. "-"
	.. ((unique:gsub("\\", "/"):match("([^/]*)$")):gsub("%W", ""))
local tests, base, copied = 0, nil, false -- the running test's folder, and whether the addon is in it yet
local function remove(dir)
	if windows then os.execute('rmdir /s /q "' .. dir:gsub("/", "\\") .. '" 2>nul')
	else os.execute('rm -rf "' .. dir .. '"') end
end
local function test(name, fn)
	T.test(name, function()
		tests = tests + 1
		base, copied = mine .. "-" .. tests, false
		local okRun, err = pcall(fn)
		if copied then
			remove(base)
		end
		if not okRun then error(err, 0) end
	end)
end

-- a copy of the addon, in a folder named Wuber as the tool wants it
local originals = {}
for _, file in ipairs({ "UI/Commands.lua", "Theme/Forms.lua" }) do originals[file] = slurp(H.ADDONS.Wuber .. "/" .. file) end
local function copy()
	local to = base .. "/Wuber"
	if not copied then
		local from = H.ADDONS.Wuber
		if windows then
			os.execute('mkdir "' .. base:gsub("/", "\\") .. '" 2>nul')
			os.execute('xcopy /E /I /Q /Y "' .. from:gsub("/", "\\") .. '" "' .. to:gsub("/", "\\") .. '" >nul')
		else
			os.execute('mkdir -p "' .. to .. '" && cp -r "' .. from .. '/." "' .. to .. '"')
		end
		copied = true
	end
	return to
end

-- (2.8.0 release) Lua 5.1 doubles its string table inside the allocator when a new string fills it (lstring.c luaS_newlstr ->
-- luaS_resize), also while the collector is stopped, so a run whose addon copy has a few more strings than another can see
-- that one doubling (32768 -> 65536 slots of 8 bytes: exactly 512 KB) fall inside its measured minute and the other not.
-- It is the interpreter's own table, not garbage anyone made: a difference of exactly one doubling counts as no difference.
-- (Hosted, Linux: three runs off by exactly +-512 KB after the 2.8.0 card added its strings; never seen on this PC.)
local STRTAB_STEP = 512
local function near(diff, tol)
	return math.abs(diff) <= tol or math.abs(math.abs(diff) - STRTAB_STEP) <= tol
end

local TIMES = 2000 -- how often the planted ticker's loop runs, once a second, in the rider's window only
local function planted(body)
	return "\ndo\n\tlocal keep = {} for i = 1, " .. TIMES .. " do keep[i] = false end\n\tlocal make = CreateVector2D\n"
		.. "\tif UnitName(\"player\") == \"Plain\" then C_Timer.NewTicker(1, function() for i = 1, " .. TIMES .. " do " .. body .. " end end) end\nend\n"
end

-- the tool's report over the copy with these lines added at the end of these files
local runs = {}
local function measure(name, added)
	if runs[name] then return runs[name] end
	local dir = copy()
	for file, text in pairs(originals) do put(dir .. "/" .. file, text .. (added[file] or "")) end
	-- Leylines off in the copy: its extra timers can push the idle planted ticker (no CPU time) out of the report's top 40
	-- (2.8.2: and every timer site is listed, --timers 400: the top 40 by CPU time put the idle ticker at the edge, where any
	-- change in another file's CPU time moved it in or out)
	local bf = assert(io.open(dir .. "/Core/Base.lua", "rb"))
	local baseText = bf:read("*a")
	bf:close()
	put(dir .. "/Core/Base.lua", (baseText:gsub("\n(W%.RINGS_[A-Z_]*ON) = true", "\n%1 = false")))
	local out = base .. "/" .. name .. ".txt"
	os.remove(out)
	local p = io.popen('cd "' .. root .. '" && "' .. LUA .. '" tools/perf-audit.lua --role rider --minutes 1 --own --timers 400 --addon "' .. dir
		.. '" --out "' .. out .. '" 2>&1')
	local said = p:read("*a")
	p:close()
	local f = io.open(out, "rb")
	ok(f, "the tool wrote no report:\n" .. said)
	local r = {}
	for k, v in f:read("*a"):gmatch("([^\r\n=]+)=([^\r\n]*)") do r[k] = tonumber(v) or v end
	f:close()
	eq(r.fake_game_errors, 0, name .. ": " .. tostring(r.error_1))
	runs[name] = r
	return r
end
local function idle() return measure("idle", { ["UI/Commands.lua"] = planted("local _ = i") }) end

test("perf-audit --own: own plus fake game is the whole, and a table made by the addon is own garbage, all of it", function()
	local a = idle()
	local b = measure("own", { ["UI/Commands.lua"] = planted("keep[i] = {}") })
	for _, r in ipairs({ a, b }) do
		local own, fake, all = r.own_garbage_kb_per_minute_avg, r.fake_garbage_kb_per_minute_avg, r.garbage_kb_per_minute_avg
		ok(own > 0 and fake > 0, "both sides made garbage")
		ok(math.abs(own + fake - all) <= all * 0.001, ("own %d + fake %d is not the whole %d"):format(own, fake, all))
		ok((r.calls_total or 0) > 0 and (r.calls_SetText or 0) > 0 and (r.calls_GetTime or 0) > 0, "calls into the game are counted")
		local planted_ = false
		for k, v in pairs(r) do
			if k:match("^timer_%d+$") then
				ok(not v:find("perf-audit.lua", 1, true), "a timer is named by the tool's own wrapper: " .. v)
				planted_ = planted_ or v:find("^UI/Commands%.lua:%d+ | C_Timer%.NewTicker") ~= nil
			end
		end
		ok(planted_, "the planted ticker is listed under the addon's file and line")
	end
	-- what one empty table weighs in this Lua
	local keep, n = {}, 20000
	for i = 1, n do keep[i] = false end
	collectgarbage("collect")
	collectgarbage("stop")
	local k0 = collectgarbage("count")
	for i = 1, n do keep[i] = {} end
	local each = (collectgarbage("count") - k0) / n
	collectgarbage("restart")
	local c = measure("fake", { ["UI/Commands.lua"] = planted("local _ = make(1, 2)") })
	local made = (c.calls_CreateVector2D or 0) - (a.calls_CreateVector2D or 0) -- the ticks of the minute, times TIMES
	ok(made >= 55 * TIMES, "the planted ticker ran: " .. made)
	local want, got = made * each, b.own_garbage_kb_per_minute_avg - a.own_garbage_kb_per_minute_avg
	ok(near(got - want, want * 0.01), ("planted %.0f KB of the addon's own, counted %.0f"):format(want, got))
end)

test("perf-audit --own: a table made by the fake game, asked for by the addon, is not own garbage", function()
	local a = idle()
	local c = measure("fake", { ["UI/Commands.lua"] = planted("local _ = make(1, 2)") })
	local own = c.own_garbage_kb_per_minute_avg - a.own_garbage_kb_per_minute_avg
	local fake = c.fake_garbage_kb_per_minute_avg - a.fake_garbage_kb_per_minute_avg
	ok(fake > 10000, "the fake game made the planted garbage: " .. fake)
	ok(near(own, math.max(10, a.own_garbage_kb_per_minute_avg * 0.0005)), "own garbage moved by " .. own .. " KB")
end)

test("perf-audit --own: a harmless edit in another file moves nothing", function()
	local a = idle()
	local d = measure("harmless", { ["UI/Commands.lua"] = planted("local _ = i"),
		["Theme/Forms.lua"] = "\ndo local function unused() return {} end end\n" })
	local moved = d.own_garbage_kb_per_minute_avg - a.own_garbage_kb_per_minute_avg
	ok(near(moved, math.max(10, a.own_garbage_kb_per_minute_avg * 0.0005)), "own garbage moved by " .. moved .. " KB")
	eq(d.calls_total, a.calls_total, "calls into the game")
end)

test("fake game: code the addon makes with loadstring cannot reach the real globals", function()
	local w = H.NewWorld({})
	local c = w:addClient("Mia Runner", { spot = "Orgrimmar", class = "WARLOCK" })
	local made = c.env["_G"]["load" .. "string"]
	local chunk = assert(made("return collectgarbage, io, os, debug, _G"))
	local gc, io_, os_, dbg, g = chunk()
	eq(gc, nil, "collectgarbage")
	eq(io_, nil, "io")
	eq(os_, nil, "os")
	eq(dbg, nil, "debug")
	ok(g == c.env, "its globals are the addons' globals")
	local inner = assert(made("return loadstring('return os')"))()
	eq(inner(), nil, "and what that code makes with loadstring too")
	local bad, err = made("this is not Lua")
	ok(bad == nil and type(err) == "string", "a parse error is returned, as by loadstring")
end)
