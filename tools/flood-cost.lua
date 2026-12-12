-- tools/flood-cost.lua: what a busy evening's whispers cost a driver's own computer (frame time and memory).
--   lua5.1 tools/flood-cost.lua [options]          (lua5.1 tools/flood-cost.lua --help)
-- Plays the real-load scene (tests/lib/real_load.lua: one driver among about 300 clients of older releases, about 110 addon
-- whispers a minute landing on her) and measures only the driver's own code with tests/lib/flood_cost.lua: CPU ms and
-- VM instructions a game second, KB allocated a second, the dearest second and the dearest single piece of work, where it
-- goes (by event, timer, frame script; with --pass deep by function and file), and what her saved variables and her
-- other tables grew by over the counted minutes.
-- Options (defaults in brackets):
--   --pass time|count|deep [time]   one a run: CPU ms / instructions and KB allocated (the same on any PC) / functions
--   --driver net|closed|drive|ride [closed]   the driver: the light network-only one of the calibrated scene; the whole
--                            addon with the window shut; with the window open on Drive; with it open on Ride
--   --seed N [1]   --minutes N [30]   --warm N [10, minutes not counted]
--   --addon-dir <folder>     the driver runs that Wuber folder [this checkout's]
--   --old VERSION=<folder>   (repeatable) a Wuber folder for the old clients of that version, instead of its tag
--   --set KNOB=VALUE         (repeatable) a number knob of the scene
--   --top N [25]             functions listed by --pass deep
--   --step N [1000]          instructions between two samples of --pass deep (larger: faster, coarser)
-- The old versions come from the tags of this clone, as tools/real-load.lua. The fake game's own work is in the ms:
-- compare runs (before and after a change), do not quote them as game ms. Exit 1: a Lua error in the run.
local here = (arg and arg[0] or "tools/flood-cost.lua"):gsub("\\", "/"):match("^(.*)/[^/]*$") or "."
local root = here .. "/.."

local function usage()
	local f = io.open(here .. "/flood-cost.lua", "rb")
	local out = {}
	if f then
		for line in f:lines() do
			if not line:find("^%-%-") then break end
			out[#out + 1] = (line:gsub("^%-%- ?", ""))
		end
		f:close()
	end
	print(table.concat(out, "\n"))
end

local o = { pass = "time", driver = "closed", seed = 1, old = {}, set = {}, top = 25 }
do
	local i = 1
	local function value() i = i + 1 return arg[i] end
	local function fail(msg) io.stderr:write("flood-cost: " .. msg .. "\n") os.exit(2) end
	while arg[i] do
		local a = arg[i]
		if a == "--help" or a == "-h" then usage() os.exit(0)
		elseif a == "--pass" then
			o.pass = value()
			if o.pass ~= "time" and o.pass ~= "count" and o.pass ~= "deep" then fail("--pass is time, count or deep") end
		elseif a == "--driver" then
			o.driver = value()
			if o.driver ~= "net" and o.driver ~= "closed" and o.driver ~= "drive" and o.driver ~= "ride" then fail("--driver is net, closed, drive or ride") end
		elseif a == "--seed" then o.seed = tonumber(value()) or fail("--seed needs a number")
		elseif a == "--minutes" then o.minutes = tonumber(value()) or fail("--minutes needs a number")
		elseif a == "--warm" then o.warm = tonumber(value()) or fail("--warm needs a number")
		elseif a == "--top" then o.top = tonumber(value()) or fail("--top needs a number")
		elseif a == "--step" then o.step = tonumber(value()) or fail("--step needs a number")
		elseif a == "--addon-dir" then o.addonDir = (value():gsub("\\", "/"):gsub("/+$", ""))
		elseif a == "--old" then
			local k, v = tostring(value()):match("^([%d%.]+)=(.+)$")
			if not k then fail("--old needs VERSION=<folder>") end
			o.old[k] = (v:gsub("\\", "/"):gsub("/+$", ""))
		elseif a == "--set" then
			local k, v = tostring(value()):match("^([%w_]+)=(.*)$")
			if not k or not tonumber(v) then fail("--set needs KNOB=NUMBER") end
			o.set[k] = tonumber(v)
		else fail("unknown option " .. a .. " (--help lists them)") end
		i = i + 1
	end
end

package.path = root .. "/tests/?.lua;" .. package.path
arg[0] = root .. "/tests/run.lua" -- the harness finds the repository from the running script's path
local H = require("harness")
local Swarm = dofile(root .. "/tests/lib/swarm.lua")(H)
local RL = dofile(root .. "/tests/lib/real_load.lua")(H, Swarm)
local FC = dofile(root .. "/tests/lib/flood_cost.lua")(H)

local oldDirs = {}
for _, e in ipairs(RL.KNOBS.mix) do
	local ver = e[1]
	local dir, why = o.old[ver], nil
	if not dir then dir, why = RL.release(root, "v" .. ver) end
	if dir then
		oldDirs[ver] = dir
	elseif ver == RL.KNOBS.mix[1][1] then
		io.stderr:write("flood-cost: " .. tostring(why) .. "; give --old " .. ver .. "=<its Wuber folder>\n")
		os.exit(1)
	else
		io.stderr:write("flood-cost: " .. tostring(why) .. ": the clients of " .. ver .. " run the code of " .. RL.KNOBS.mix[1][1] .. "\n")
	end
end

local run = { seed = o.seed, minutes = o.minutes, warm = o.warm, testDir = o.addonDir, oldDirs = oldDirs, fullDriver = o.driver ~= "net" }
for k, v in pairs(o.set) do run[k] = v end
local meter, heap0, heap1
run.onReady = function(ctx)
	local W = ctx.driver.W
	if o.driver == "drive" or o.driver == "ride" then
		W.UI.Toggle(true)
		ctx.w:advance(1)
		W.UI.SelectTab(o.driver == "drive" and "Drive" or "Ride")
	end
	meter = FC.meter(ctx.w, ctx.driver, { pass = o.pass, step = o.step })
end
run.onCounted = function(ctx)
	collectgarbage("collect")
	heap0 = FC.heap(ctx.driver)
	meter:start()
end
run.progress = function(minute, of)
	io.stderr:write(string.format("flood-cost: minute %d of %d, %.0f s CPU, %.0f MB\n", minute, of, os.clock(), collectgarbage("count") / 1024))
	io.stderr:flush()
end
local c0 = os.clock()
local M, w, ctx = RL.run(run)
meter:stop()
meter:close()
heap1 = FC.heap(ctx.driver)
local F = meter:figures()
local d = M.driver

local function n0(v) return string.format("%.0f", v) end
print(string.format("flood cost: driver %s, pass %s, seed %d, %d counted minutes, %s", o.driver, o.pass, o.seed, M.minutes, o.addonDir or "this checkout"))
print(string.format("scene: she heard %.0f whispers a minute (Q %.0f, K %.0f, F %.0f), %.1f left and %.1f were dropped a minute; %d Lua errors",
	d.inAll.median, d.inQ.median, d.inK.median, d.inF.median, d.sent, d.dropped, M.errors))
local heard = d.inAll.mean * M.minutes
print(string.format("driver's own code: %d slices in %.0f game seconds", F.slices, F.seconds))
if o.pass == "time" then
	print(string.format("  CPU: %.2f ms a game second (median second %.0f ms, 9 in 10 under %.0f, 99 in 100 under %.0f, dearest second %.0f ms); dearest single slice %.0f ms (%s)",
		F.msPerSec, F.perSec.median, F.perSec.p90, F.perSec.p99, F.perSec.peak, F.worst.cost, tostring(F.worst.where)))
	print(string.format("  per whisper heard: %.3f ms", heard > 0 and F.ms / heard or 0))
else
	print(string.format("  instructions: %s a game second (median second %s, 99 in 100 under %s, dearest second %s); dearest single slice %s (%s)",
		n0(F.instrPerSec), n0(F.perSec.median), n0(F.perSec.p99), n0(F.perSec.peak), n0(F.worst.cost), tostring(F.worst.where)))
	if o.pass == "count" then print(string.format("  allocated: %.1f KB a game second (%.0f KB a minute); per whisper heard: %.2f KB", F.kbPerSec, F.kbPerSec * 60, heard > 0 and F.kb / heard or 0)) end
	print(string.format("  per whisper heard: %s instructions", n0(heard > 0 and F.instr / heard or 0)))
end
print("")
print("| started by | slices | ms | instructions | KB allocated |")
print("|---|---|---|---|---|")
for i = 1, math.min(14, #F.byWhere) do
	local s = F.byWhere[i]
	print(string.format("| %s | %d | %.0f | %s | %.0f |", s.where, s.slices, s.ms, n0(s.instr), s.kb))
end
if F.fns then
	local total = math.max(1, F.instr)
	print("")
	print("| file | share of the instructions | sampled ms |")
	print("|---|---|---|")
	for i = 1, math.min(20, #F.files) do
		local f = F.files[i]
		print(string.format("| %s | %.1f%% | %.0f |", f.file, 100 * f.self / total, f.ms))
	end
	print("")
	print("| function (file:line) | name | own share | with what it calls | sampled ms |")
	print("|---|---|---|---|---|")
	for i = 1, math.min(o.top, #F.fns) do
		local f = F.fns[i]
		print(string.format("| %s | %s | %.1f%% | %.1f%% | %.0f |", f.where, tostring(f.name or "?"), 100 * f.self / total, 100 * f.incl / total, f.ms))
	end
	local incl = {}
	for _, f in ipairs(F.fns) do if f.where:sub(1, 6) == "Wuber/" then incl[#incl + 1] = f end end
	table.sort(incl, function(a, b) if a.incl ~= b.incl then return a.incl > b.incl end return a.where < b.where end)
	print("")
	print("| addon function, by what it and its callees cost | name | with what it calls | own share |")
	print("|---|---|---|---|")
	for i = 1, math.min(o.top + 15, #incl) do
		local f = incl[i]
		print(string.format("| %s | %s | %.1f%% | %.1f%% |", f.where, tostring(f.name or "?"), 100 * f.incl / total, 100 * f.self / total))
	end
end
if F.worstSlices then
	print("")
	print("the dearest single pieces of work (one frame each), and the addon functions each went through:")
	for _, s in ipairs(F.worstSlices) do
		local parts = {}
		for i = 1, math.min(9, #s.fns) do
			local f = s.fns[i]
			if f.where:find("Core/Runtime.lua", 1, true) == nil then parts[#parts + 1] = string.format("%s %s %.0f%%", f.where, tostring(f.name or "?"), 100 * f.incl / math.max(1, s.cost)) end
		end
		print(string.format("- %s instructions, %s, at %.0f s: %s", n0(s.cost), s.where, s.at, table.concat(parts, "; ")))
	end
end
local rows, grew = FC.heapDiff(heap0, heap1)
local hours = M.minutes / 60
print("")
print(string.format("her own data (estimated): %.0f KB at the start of the counted minutes, %.0f KB at the end: grew %.1f KB (%.0f KB an hour); the saved variables %.0f -> %.0f KB: grew %.1f KB (%.0f KB an hour)",
	heap0.total / 1024, heap1.total / 1024, grew.total / 1024, grew.total / 1024 / hours, heap0.saved / 1024, heap1.saved / 1024, grew.saved / 1024, grew.saved / 1024 / hours))
print("| what grew | KB before | KB after | grew KB |")
print("|---|---|---|---|")
for i = 1, math.min(14, #rows) do
	local r = rows[i]
	if r.grew <= 0 then break end
	print(string.format("| %s | %.1f | %.1f | %.1f |", r.label, r.from / 1024, r.to / 1024, r.grew / 1024))
end
io.stderr:write(string.format("run: %.0f s CPU, %.0f MB\n", os.clock() - c0, collectgarbage("count") / 1024))
os.exit((M.errors > 0 or M.violations > 0) and 1 or 0)
