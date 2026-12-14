-- tools/real-load.lua: the real-load scene from the command line (tests/lib/real_load.lua has the scene, its knobs and the
-- real figures; tests/net/real_load_test.lua keeps it calibrated).
--   lua5.1 tools/real-load.lua [options]          (lua5.1 tools/real-load.lua --help)
-- One founder's driver, open on a realm as a real one was on the evening of 11 December 2026: about 300 clients of older
-- versions around her, each the released code of its version. It plays the scene twice, with the driver on the release the
-- recording was made with (2.6.4: the figures should match the real ones, and the table says whether each is within a fifth)
-- and with the driver on this checkout's code (what the same evening would look like with it), and prints the real figures
-- beside both.
-- Options (defaults in brackets):
--   --seeds 1,2,3 [1]   --minutes N [30]   --warm N [10, minutes not counted]
--   --only release|here      play one of the two
--   --release TAG [v2.6.4]   the release the recording was made with
--   --addon-dir <folder>     the code under test is that Wuber folder [this checkout's]
--   --old VERSION=<folder>   (repeatable) a Wuber folder for the old clients of that version, instead of its tag (v<VERSION>)
--   --set KNOB=VALUE         (repeatable) a number knob of the scene (clients, noChannel, knowDriver, gonePool, churnEvery,
--                            ownDirectory, ownWindow ...)
--   --json <file>            one JSON line per run (refused inside the repository except under tests/out)
-- The old versions come from the tags of this clone (extracted once into the system's temporary folder); a clone without
-- tags needs --old for each version of the mix, or plays them all with the first one's code.
-- Prints "run: N s CPU" on stderr after each run. Exit 1: a Lua error in a run, or a version that cannot be found.
local here = (arg and arg[0] or "tools/real-load.lua"):gsub("\\", "/"):match("^(.*)/[^/]*$") or "."
local root = here .. "/.."

local function usage()
	local f = io.open(here .. "/real-load.lua", "rb")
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

local o = { seeds = { 1 }, release = "v2.6.4", old = {}, set = {} }
local jsonPath
do
	local i = 1
	local function value() i = i + 1 return arg[i] end
	local function fail(msg) io.stderr:write("real-load: " .. msg .. "\n") os.exit(2) end
	while arg[i] do
		local a = arg[i]
		if a == "--help" or a == "-h" then usage() os.exit(0)
		elseif a == "--seeds" or a == "--seed" then
			o.seeds = {}
			for s in tostring(value()):gmatch("[^,]+") do o.seeds[#o.seeds + 1] = tonumber(s) end
			if #o.seeds == 0 then fail("--seeds needs numbers") end
		elseif a == "--minutes" then o.minutes = tonumber(value()) or fail("--minutes needs a number")
		elseif a == "--warm" then o.warm = tonumber(value()) or fail("--warm needs a number")
		elseif a == "--only" then
			o.only = value()
			if o.only ~= "release" and o.only ~= "here" then fail("--only is release or here") end
		elseif a == "--release" then o.release = value()
		elseif a == "--addon-dir" then o.addonDir = (value():gsub("\\", "/"):gsub("/+$", ""))
		elseif a == "--old" then
			local k, v = tostring(value()):match("^([%d%.]+)=(.+)$")
			if not k then fail("--old needs VERSION=<folder>") end
			o.old[k] = (v:gsub("\\", "/"):gsub("/+$", ""))
		elseif a == "--set" then
			local k, v = tostring(value()):match("^([%w_]+)=(.*)$")
			if not k or not tonumber(v) then fail("--set needs KNOB=NUMBER") end
			o.set[k] = tonumber(v)
		elseif a == "--json" then jsonPath = value()
		else fail("unknown option " .. a .. " (--help lists them)") end
		i = i + 1
	end
end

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
		io.stderr:write("real-load: refusing to write " .. jsonPath .. " inside the repository (only tests/out is allowed)\n")
		os.exit(2)
	end
end

package.path = root .. "/tests/?.lua;" .. package.path
arg[0] = root .. "/tests/run.lua" -- the harness finds the repository from the running script's path
local H = require("harness")
local Swarm = dofile(root .. "/tests/lib/swarm.lua")(H)
local RL = dofile(root .. "/tests/lib/real_load.lua")(H, Swarm)

-- the folders of the old clients' versions, and of the release the recording was made with
local oldDirs = {}
for _, e in ipairs(RL.KNOBS.mix) do
	local ver = e[1]
	local dir, why = o.old[ver], nil
	if not dir then dir, why = RL.release(root, "v" .. ver) end
	if dir then
		oldDirs[ver] = dir
	elseif ver == RL.KNOBS.mix[1][1] then
		io.stderr:write("real-load: " .. tostring(why) .. "; give --old " .. ver .. "=<its Wuber folder>\n")
		os.exit(1)
	else
		io.stderr:write("real-load: " .. tostring(why) .. ": the clients of " .. ver .. " run the code of " .. RL.KNOBS.mix[1][1] .. "\n")
	end
end
local sides = {}
if o.only ~= "here" then
	local dir, why = RL.release(root, o.release)
	if not dir then io.stderr:write("real-load: " .. tostring(why) .. "\n") os.exit(1) end
	sides[#sides + 1] = { label = o.release:gsub("^v", ""), dir = dir, verdict = true }
end
if o.only ~= "release" then sides[#sides + 1] = { label = o.addonDir and "the code under test" or "this checkout", dir = o.addonDir } end

local out
if jsonPath then
	local f, err = io.open(jsonPath, "wb")
	if not f then
		io.stderr:write("real-load: cannot write " .. jsonPath .. " (" .. tostring(err) .. ")\n")
		os.exit(2)
	end
	out = f
end
local bad = false
for _, side in ipairs(sides) do
	side.runs = {}
	for _, seed in ipairs(o.seeds) do
		local run = { seed = seed, minutes = o.minutes, warm = o.warm, testDir = side.dir, oldDirs = oldDirs }
		for k, v in pairs(o.set) do run[k] = v end
		run.progress = function(minute, of)
			io.stderr:write(string.format("real-load: %s, seed %d, minute %d of %d, %.0f s CPU, %.0f MB\n", side.label, seed, minute, of, os.clock(), collectgarbage("count") / 1024))
			io.stderr:flush()
		end
		local c0 = os.clock()
		local M = RL.run(run)
		side.runs[#side.runs + 1] = M
		if M.errors > 0 or M.violations > 0 then
			bad = true
			io.stderr:write("real-load: " .. side.label .. ", seed " .. seed .. ": " .. M.errors .. " Lua errors, " .. M.violations .. " violations; first: " .. tostring(M.firstErrors[1]) .. "\n")
		end
		if out then
			out:write(Swarm.toJson({ label = side.label, seed = seed, cpuSeconds = math.floor(os.clock() - c0), metrics = M }), "\n")
			out:flush()
		end
		io.stderr:write(string.format("run: %.0f s CPU, %.0f MB\n", os.clock() - c0, collectgarbage("count") / 1024))
		io.stderr:flush()
		H.release()
		collectgarbage("collect")
	end
	side.rows = RL.compare(RL.average(side.runs))
end
if out then out:close() end

-- one table: the real figure, then each side with its verdict
local head, rule = "| Figure | Real |", "|---|---|"
for _, side in ipairs(sides) do
	-- the verdict belongs to the release of the recording; the code under test is the prediction, read beside it
	head = head .. " Driver on " .. side.label .. " |" .. (side.verdict and (" Within " .. math.floor(RL.TOLERANCE * 100) .. "%? |") or "")
	rule = rule .. "---|" .. (side.verdict and "---|" or "")
end
print(string.format("Real load, %d counted minutes, seeds %s (the mean of the runs)", (o.minutes or RL.KNOBS.minutes) - (o.warm or RL.KNOBS.warm), table.concat(o.seeds, ",")))
print(head)
print(rule)
for i, r in ipairs(sides[1].rows) do
	local real = r.lo and (r.lo == r.hi and RL.num(r.lo, r.share) or (RL.num(r.lo, r.share) .. " to " .. RL.num(r.hi, r.share))) or "not recorded"
	local line = "| " .. r.what .. " | " .. real .. " |"
	for _, side in ipairs(sides) do
		local x = side.rows[i]
		line = line .. " " .. RL.num(x.sim, r.share) .. " |" .. (side.verdict and (" " .. (x.ok == nil and "-" or (x.ok and "yes" or "NO")) .. " |") or "")
	end
	print(line)
end
os.exit(bad and 1 or 0)
