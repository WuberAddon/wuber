-- tools/swarm.lua: hundreds of simulated Wuber players in the fake game, and the addon traffic they make, measured.
--   lua5.1 tools/swarm.lua [options]          (lua5.1 tools/swarm.lua --help)
-- Each player is the real network code of the addon (tests/lib/swarm.lua: light clients on a fast clock, seeded and
-- deterministic). It prints one Markdown table row per run (after one header) and, with --json, writes one JSON line per run.
-- Options (defaults in brackets):
--   --players N [600]  --minutes N [40]  --warm N [10, minutes not counted]  --seed N [1] or --seeds 1,2,3
--   --no-channel S [0.7, share of players who cannot hear the channel]  --mode silent|refused [silent]
--   --driver-share S [0.02]  --rider-share S [0.10]  --stay N [30, minutes a driver stays]  --look N [3]
--   --founder [off: one more player, a creator character, open all run]  --famous S [0.9]  --warlocks S [0.25]
--   --addon-dir <folder that holds Wuber.toc>  the code under test [this checkout's Wuber folder]
--   --old-dir <folder> --old-share S [0]  that share of the players load the addon from the old folder (mixed versions)
--   --old-as-built                        the old folder runs with its own switches (a release with Leylines on), floor lowered as for the new
--   --rings on|off|lists [off]  load the others with W.RINGS_ON = true (lists: and W.RINGS_LISTS_ON = true; off: both false); harmless on code
--   without the switches.  --set NAME=VALUE (repeatable)  any other switch: W.NAME = VALUE at the end of Core/Base.lua
--   --want S [0.5]  with --rings: this share of the riders look for their own place (RingRider.want), the rest for everything
--   --liars S [0]  with --rings lists: this share of the open drivers (at least one) answer list questions with lies
--   --packed on|off [on]  the packed list of 2.6.5 (kind Z) between the clients under test, as the release runs it; off: their
--   lists are pinned to the 2.6.4 message M (the baseline of a comparison). Harmless on code without the packed list.
--   --codes on|off [on]  the code list of 2.6.5 (kind I: a driver a rider holds goes as a short code) between the clients under
--   test; off: their lists stay packed (Z). Harmless on code without it.
--   --where on|off [off]  riders of every place look at a stand-in of the simple "Where to?" screen (told drivers of an empty
--   tile are asked, as in the game); the tile times are measured either way
--   --allow-no-ring  a run in which no ring forms is not an error (a realm of a few drivers on older versions)
--   --keep-floor  the version floors stay as built (the ring's and the packed list's); for a mix of real versions, with
--   --set VERSION=2.6.5 for the code under test
--   --realm founders|other|<name> [founders]  the realm every player is on: the founders' realm (the four founders are in every
--   starter list, offline unless --founder: their names bounce) or another realm (no founders in any list)
--   --full  full game windows instead of light clients (slow, 12 times the memory; for a check, not for hundreds)
--   --label TEXT  first cell of the row [the seed]   --json <file>  write the JSON lines there (refused inside the
--   repository except under tests/out)   --keep-log  keep the whole addon log (memory grows with the traffic)
-- Prints "run: N s CPU, N MB" on stderr after each run.
local here = (arg and arg[0] or "tools/swarm.lua"):gsub("\\", "/"):match("^(.*)/[^/]*$") or "."
local root = here .. "/.."

local function usage()
	local f = io.open(here .. "/swarm.lua", "rb")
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

local o = { seeds = { 1 }, rings = false, packed = true }
local jsonPath, label
do
	local i = 1
	local function value() i = i + 1 return arg[i] end
	local function num(name) local v = tonumber(value()) if not v then io.stderr:write("swarm: " .. name .. " needs a number\n") os.exit(2) end return v end
	while arg[i] do
		local a = arg[i]
		if a == "--help" or a == "-h" then usage() os.exit(0)
		elseif a == "--players" then o.players = num(a)
		elseif a == "--minutes" then o.minutes = num(a)
		elseif a == "--warm" then o.warm = num(a)
		elseif a == "--seed" then o.seeds = { num(a) }
		elseif a == "--seeds" then
			o.seeds = {}
			for s in tostring(value()):gmatch("[^,]+") do o.seeds[#o.seeds + 1] = tonumber(s) end
		elseif a == "--no-channel" then o.noChannel = num(a)
		elseif a == "--mode" then o.mode = value()
		elseif a == "--want" then o.wantShare = num(a)
		elseif a == "--liars" then o.liarShare = num(a)
		elseif a == "--driver-share" then o.driverShare = num(a)
		elseif a == "--rider-share" then o.riderShare = num(a)
		elseif a == "--stay" then o.stay = num(a)
		elseif a == "--look" then o.look = num(a)
		elseif a == "--founder" then o.founder = true
		elseif a == "--famous" then o.famous = num(a)
		elseif a == "--warlocks" then o.warlockShare = num(a)
		elseif a == "--addon-dir" then o.addonDir = (value():gsub("\\", "/"):gsub("/+$", ""))
		elseif a == "--old-dir" then o.oldDir = (value():gsub("\\", "/"):gsub("/+$", ""))
		elseif a == "--old-share" then o.oldShare = num(a)
		elseif a == "--old-as-built" then o.oldAsBuilt = true -- the old folder's own switches (a release that has Leylines on), not forced off
		elseif a == "--packed" then
			local v = value()
			if v ~= "on" and v ~= "off" then io.stderr:write("swarm: --packed is on or off\n") os.exit(2) end
			o.packed = v == "on"
		elseif a == "--codes" or a == "--where" then
			local v = value()
			if v ~= "on" and v ~= "off" then io.stderr:write("swarm: " .. a .. " is on or off\n") os.exit(2) end
			if a == "--codes" then o.codes = v == "on" else o.where = v == "on" end
		elseif a == "--allow-no-ring" then o.allowNoRing = true
		elseif a == "--keep-floor" then o.keepVersionFloor = true
		elseif a == "--rings" then
			local v = value()
			if v ~= "on" and v ~= "off" and v ~= "lists" then io.stderr:write("swarm: --rings is on, off or lists\n") os.exit(2) end
			o.rings = v == "on" and true or v
		elseif a == "--set" then
			local k, v = tostring(value()):match("^([%w_]+)=(.*)$")
			if not k then io.stderr:write("swarm: --set needs NAME=VALUE\n") os.exit(2) end
			o.set = o.set or {}
			if v == "true" then v = true elseif v == "false" then v = false elseif tonumber(v) then v = tonumber(v) end
			o.set[k] = v
		elseif a == "--tune" then
			-- --tune Net.RingList.SUB_KEEP=200 (repeatable): one number of a module's K table, set in every client of this
			-- folder (not the old-version clients) right after it is made; for measuring a timing change before writing it
			local m, k, v = tostring(value()):match("^([%w_]+%.[%w_]+)%.([%w_]+)=(.*)$")
			if not m then io.stderr:write("swarm: --tune needs Module.Name.KEY=VALUE\n") os.exit(2) end
			if v == "true" then v = true elseif v == "false" then v = false elseif tonumber(v) then v = tonumber(v) end
			o.tune = o.tune or {}
			o.tune[#o.tune + 1] = { mod = m, key = k, value = v }
		elseif a == "--realm" then o.realm = value()
		elseif a == "--full" then o.light = false
		elseif a == "--keep-log" then o.keepLog = true
		elseif a == "--label" then label = value()
		elseif a == "--json" then jsonPath = value()
		else io.stderr:write("swarm: unknown option " .. a .. " (--help lists them)\n") os.exit(2) end
		i = i + 1
	end
end
if o.tune then
	local tune = o.tune
	o.setup = function(_, c, info)
		if info and info.old then return end
		for _, t in ipairs(tune) do
			local mod = c.W and c.W.Mod and c.W.Mod(t.mod)
			if not (mod and type(mod.K) == "table" and mod.K[t.key] ~= nil) then error("swarm: --tune " .. t.mod .. "." .. t.key .. ": no such number", 0) end
			mod.K[t.key] = t.value
		end
	end
end
if o.mode and o.mode ~= "silent" and o.mode ~= "refused" then io.stderr:write("swarm: --mode is silent or refused\n") os.exit(2) end
if (o.oldShare or 0) > 0 and not o.oldDir then io.stderr:write("swarm: --old-share needs --old-dir\n") os.exit(2) end

-- the JSON file: never inside the repository, except tests/out
if jsonPath then
	local windows = package.config:sub(1, 1) == "\\"
	local function cwd()
		local p = io.popen(windows and "cd" or "pwd")
		local s = p and p:read("*l") or "."
		if p then p:close() end
		return (s:gsub("\\", "/"):gsub("/+$", ""))
	end
	local function absolute(path)
		path = path:gsub("\\", "/")
		if not (path:sub(2, 2) == ":" or path:find("^/")) then path = cwd() .. "/" .. path end
		local parts = {}
		for seg in path:gmatch("[^/]+") do
			if seg == ".." then parts[#parts] = nil elseif seg ~= "." then parts[#parts + 1] = seg end
		end
		local abs = table.concat(parts, "/")
		if path:find("^/") then abs = "/" .. abs end
		return windows and abs:lower() or abs
	end
	local repo, target = absolute(root), absolute(jsonPath)
	if (target .. "/"):sub(1, #repo + 1) == repo .. "/" and (target:sub(1, #repo + 11) ~= repo .. "/tests/out/") then
		io.stderr:write("swarm: refusing to write " .. jsonPath .. " inside the repository (only tests/out is allowed)\n")
		os.exit(2)
	end
end

package.path = root .. "/tests/?.lua;" .. package.path
arg[0] = root .. "/tests/run.lua" -- the harness finds the repository from the running script's path
local H = require("harness")
local Swarm = dofile(root .. "/tests/lib/swarm.lua")(H)

local out = jsonPath and assert(io.open(jsonPath, "wb")) or nil
print(Swarm.MARKDOWN_HEADER)
for _, seed in ipairs(o.seeds) do
	local run = {}
	for k, v in pairs(o) do run[k] = v end
	run.seeds, run.seed = nil, seed
	if run.warm == nil and run.minutes and run.minutes <= 10 then run.warm = 0 end
	run.progress = function(scn, k)
		if k % 5 == 0 then
			io.stderr:write(string.format("swarm: seed %d, minute %d of %d, %.0f s CPU, %.0f MB\n", seed, k, scn.p.minutes, os.clock(), collectgarbage("count") / 1024))
			io.stderr:flush()
		end
	end
	local c0 = os.clock()
	local M, scn = Swarm.simulate(run)
	local cpu = os.clock() - c0
	local bad = Swarm.check(scn.A)
	if #bad > 0 then io.stderr:write("swarm: the books do not add up: " .. bad[1] .. "\n") os.exit(1) end
	local rowLabel = label and (label .. " seed " .. seed) or ("seed " .. seed)
	print(Swarm.markdownRow(M, rowLabel))
	io.stdout:flush()
	if out then
		out:write(Swarm.toJson({ label = rowLabel, cpuSeconds = math.floor(cpu), memoryMB = math.floor(collectgarbage("count") / 1024), metrics = M }), "\n")
		out:flush()
	end
	io.stderr:write(string.format("run: %.0f s CPU, %.0f MB\n", cpu, collectgarbage("count") / 1024))
	io.stderr:flush()
	scn = nil
	H.release()
	collectgarbage("collect")
end
if out then out:close() end
