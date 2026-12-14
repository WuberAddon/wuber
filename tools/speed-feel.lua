-- tools/speed-feel.lua: how fast a rider sees the drivers, on the busy evening of tests/lib/real_load.lua, with paid rides,
-- one driver opening (minute 12) and one closing (minute 18), and 20 riders opening together (minute 25). It plays each
-- realm with no channel for anybody and, for comparison, with everybody on the channel, and prints the speed bar.
--   lua5.1 tools/speed-feel.lua [options]          (lua5.1 tools/speed-feel.lua --help)
-- Run it from the repository. tests/net/speed_feel_test.lua keeps a short form of it in the suite.
-- Options (defaults in brackets):
--   --addon-dir <folder>    the code under test is that Wuber folder [this checkout's]
--   --before-dir <folder>   also play that Wuber folder, and mark every row that got worse beyond the spread of its seeds
--   --sets T,R,U,F,F6,M [all] the realms (T the in-game check just after a ride, R release evening, U two in three
--                           updated, F all updated, F6 six drivers, M all updated but the drivers, on 2.6.4)
--   --seeds 1,2 [1,2]       --no-ref   leave out the runs with the channel
--   --parallel N [4]        this many runs at once (each takes about 1 GB of memory)
--   --data <folder> [a new folder in the system's temporary folder]   one file a run, kept
--   --reuse                 do not play a run whose file is already in --data
--   --out <file>            also write the tables there
--   --minutes N [30]        --warm N [10]    (a shorter run moves the open, close and burst times with it)
-- Exit 1: a run failed, or had a Lua error.
local here = (arg and arg[0] or "tools/speed-feel.lua"):gsub("\\", "/")
local root = here:match("^(.*)/tools/[^/]*$") or "."
local windows = package.config:sub(1, 1) == "\\"

local function fail(msg) io.stderr:write("speed-feel: " .. msg .. "\n") os.exit(2) end

local o = { sets = nil, seeds = { 1, 2 }, parallel = 4, minutes = 30, warm = 10, ref = true }
local child
do
	local i = 1
	local function value() i = i + 1 return arg[i] or fail("a value is missing after " .. arg[i - 1]) end
	local function folder() return (value():gsub("\\", "/"):gsub("/+$", "")) end
	local function list(s) local t = {} for v in s:gmatch("[^,]+") do t[#t + 1] = v end return t end
	while arg[i] do
		local a = arg[i]
		if a == "--help" or a == "-h" then
			for line in io.lines(here) do
				if not line:find("^%-%-") then break end
				print((line:gsub("^%-%- ?", "")))
			end
			os.exit(0)
		elseif a == "--addon-dir" then o.addonDir = folder()
		elseif a == "--before-dir" then o.beforeDir = folder()
		elseif a == "--sets" then o.sets = list(value())
		elseif a == "--seeds" then
			o.seeds = {}
			for _, s in ipairs(list(value())) do o.seeds[#o.seeds + 1] = tonumber(s) or fail("--seeds needs numbers") end
		elseif a == "--no-ref" then o.ref = false
		elseif a == "--parallel" then o.parallel = tonumber(value()) or fail("--parallel needs a number")
		elseif a == "--data" then o.data = folder()
		elseif a == "--reuse" then o.reuse = true
		elseif a == "--out" then o.out = value()
		elseif a == "--minutes" then o.minutes = tonumber(value()) or fail("--minutes needs a number")
		elseif a == "--warm" then o.warm = tonumber(value()) or fail("--warm needs a number")
		elseif a == "--child" then child = { realm = value(), channel = value() == "channel", seed = tonumber(value()), file = value() }
		else fail("unknown option " .. a .. " (--help lists them)") end
		i = i + 1
	end
end

package.path = root .. "/tests/?.lua;" .. package.path
arg[0] = root .. "/tests/run.lua" -- the harness finds the repository from the running script's path
local H = require("harness")
local Swarm = dofile(root .. "/tests/lib/swarm.lua")(H)
local RL = dofile(root .. "/tests/lib/real_load.lua")(H, Swarm)
o.sets = o.sets or RL.SPEED_SETS

local function releases()
	local dirs = {}
	for _, v in ipairs(RL.SPEED_VERSIONS) do
		local dir, why = RL.release(root, "v" .. v)
		if not dir then fail(tostring(why)) end
		dirs[v] = dir
	end
	return dirs
end

local function literal(v, out)
	if type(v) ~= "table" then out[#out + 1] = type(v) == "string" and string.format("%q", v) or tostring(v) return end
	out[#out + 1] = "{"
	for k, x in pairs(v) do
		out[#out + 1] = type(k) == "string" and ("[" .. string.format("%q", k) .. "]=") or ("[" .. tostring(k) .. "]=")
		literal(x, out)
		out[#out + 1] = ","
	end
	out[#out + 1] = "}"
end

-- one run, in its own process
if child and child.realm == "T" then
	local M = RL.stepsScene({ seed = child.seed, channel = child.channel, testDir = o.addonDir, oldDirs = releases() })
	local out = { "return " }
	literal({ speed = M.speed, errors = M.errors, violations = M.violations, firstError = M.firstErrors[1] or "" }, out)
	local f = assert(io.open(child.file, "wb"))
	f:write(table.concat(out))
	f:close()
	os.exit(0)
elseif child then
	local run = RL.speedRealm(child.realm, child.channel)
	run.seed, run.minutes, run.warm = child.seed, o.minutes, o.warm
	run.testDir, run.oldDirs = o.addonDir, releases()
	local scale = o.minutes / 30
	for _, k in ipairs({ "openAt", "closeAt", "burstAt" }) do run[k] = math.floor(run[k] * scale) end
	local c0 = os.clock()
	local M = RL.run(run)
	local out = { "return " }
	literal({ speed = M.speed, errors = M.errors, violations = M.violations, firstError = M.firstErrors[1] or "", cpu = math.floor(os.clock() - c0) }, out)
	local f = assert(io.open(child.file, "wb"))
	f:write(table.concat(out))
	f:close()
	os.exit(0)
end

releases() -- extracted once, before the runs start side by side
local data = o.data
if not data then
	local tmp = (os.getenv("TMPDIR") or os.getenv("TEMP") or os.getenv("TMP") or "/tmp"):gsub("\\", "/"):gsub("/+$", "")
	data = tmp .. "/wuber-speed-feel-" .. os.date("%Y%m%d-%H%M%S")
end
if windows then os.execute('mkdir "' .. data:gsub("/", "\\") .. '" 2>nul') else os.execute('mkdir -p "' .. data .. '"') end

local sides = { { id = "after", dir = o.addonDir } }
if o.beforeDir then table.insert(sides, 1, { id = "before", dir = o.beforeDir }) end

local jobs = {}
for _, side in ipairs(sides) do
	for _, realm in ipairs(o.sets) do
		for _, channel in ipairs(o.ref and { false, true } or { false }) do
			for _, seed in ipairs(o.seeds) do
				local word = channel and "channel" or "nochannel"
				jobs[#jobs + 1] = { side = side, realm = realm, channel = channel, seed = seed, word = word,
					file = data .. "/" .. side.id .. "-" .. realm .. "-" .. word .. "-" .. seed .. ".lua" }
			end
		end
	end
end

local function exists(path) local f = io.open(path, "rb") if f then f:close() return true end return false end
local function quote(s) return '"' .. s .. '"' end
local lua = arg[-1] or "lua5.1"
local running = {}
local function collect(n)
	while #running > n do
		local r = table.remove(running, 1)
		local text = r.pipe:read("*a")
		r.pipe:close()
		if not exists(r.job.file) then
			io.stderr:write("speed-feel: " .. r.job.file .. " was not written: " .. tostring(text):sub(-600) .. "\n")
		end
		io.stderr:write(string.format("speed-feel: done %s %s seed %d (%s)\n", r.job.realm, r.job.word, r.job.seed, r.job.side.id))
		io.stderr:flush()
	end
end
for _, j in ipairs(jobs) do
	if not (o.reuse and exists(j.file)) then
		collect(o.parallel - 1)
		os.remove(j.file)
		local cmd = quote(lua) .. " " .. quote(here) .. " --minutes " .. o.minutes .. " --warm " .. o.warm
			.. (j.side.dir and (" --addon-dir " .. quote(j.side.dir)) or "")
			.. " --child " .. j.realm .. " " .. j.word .. " " .. j.seed .. " " .. quote(j.file) .. " 2>&1"
		if windows then cmd = quote(cmd) end
		running[#running + 1] = { job = j, pipe = assert(io.popen(cmd)) }
	end
end
collect(0)

-- the tables
local bad = false
for _, j in ipairs(jobs) do
	local ok, result = pcall(dofile, j.file)
	if ok and type(result) == "table" then
		j.result = result
		if result.errors > 0 or result.violations > 0 then
			bad = true
			io.stderr:write("speed-feel: " .. j.file .. ": " .. result.errors .. " Lua errors, " .. result.violations .. " violations; " .. result.firstError .. "\n")
		end
	else
		bad = true
		io.stderr:write("speed-feel: no result in " .. j.file .. "\n")
	end
end

-- the figures of one side, realm and channel: the seeds pooled, and each seed by itself (for the spread)
local function figures(side, realm, channel)
	local pool, each = {}, {}
	for _, j in ipairs(jobs) do
		if j.side.id == side and j.realm == realm and j.channel == channel and j.result then
			RL.speedMerge(pool, j.result.speed)
			each[#each + 1] = RL.speedMerge({}, j.result.speed)
		end
	end
	if #each == 0 then return nil end
	local function get(r, P)
		if P.steps then return r.get(P) end
		if not (P.answer and P.answer.secs) then P.answer = P.answer or {} P.answer.secs = P.answer.secs or {} end
		P.burst = P.burst or {}
		P.burst.secs = P.burst.secs or {}
		return r.get(P)
	end
	local values, spread = {}, {}
	for _, r in ipairs(pool.steps and RL.STEPS_ROWS or RL.SPEED_ROWS) do
		values[r.id] = get(r, pool)
		local lo, hi
		for _, P in ipairs(each) do
			local v = get(r, P)
			if v then lo, hi = math.min(lo or v, v), math.max(hi or v, v) end
		end
		spread[r.id] = lo and (hi - lo) or 0
	end
	return { values = values, spread = spread, rows = pool.steps and RL.STEPS_ROWS or RL.SPEED_ROWS }
end

local function worse(r, before, after, spread)
	if before == nil or after == nil then return false end
	local least = r.kind == "s" and 3 or r.kind == "p" and 0.03 or math.max(1, before * 0.1)
	local allow = math.max(spread or 0, least)
	if r.higher then return after < before - allow end
	return after > before + allow
end

local lines = {}
local function say(s) lines[#lines + 1] = s end
say(string.format("Speed feel: %d counted minutes, seeds %s, the runs of a realm pooled. No channel for anybody unless the column says so.",
	o.minutes - o.warm, table.concat(o.seeds, ",")))
local failed, worseRows = {}, {}
for _, realm in ipairs(o.sets) do
	local after, before = figures("after", realm, false), o.beforeDir and figures("before", realm, false) or nil
	local ref = o.ref and figures("after", realm, true) or nil
	say("")
	say("Realm " .. realm .. ": " .. tostring(RL.SPEED_REALM_WORDS[realm]))
	say("")
	say("| Figure | Bar |" .. (before and " Before |" or "") .. " Now | Meets |" .. (before and " Worse |" or "") .. (ref and " With the channel |" or ""))
	say("|---|---|" .. (before and "---|" or "") .. "---|---|" .. (before and "---|" or "") .. (ref and "---|" or ""))
	for _, r in ipairs((after or before or ref or { rows = {} }).rows) do
		local v = after and after.values[r.id]
		if v ~= nil or (before and before.values[r.id] ~= nil) or (ref and ref.values[r.id] ~= nil) then
			local meets = RL.speedMeets(r, v)
			if meets == false then failed[#failed + 1] = realm .. " " .. r.id end
			local line = "| " .. r.what .. " | " .. (r.bar and ((r.higher and "at least " or "at most ") .. RL.speedText(r, r.bar)) or "no worse") .. " |"
			if before then line = line .. " " .. RL.speedText(r, before.values[r.id]) .. " |" end
			line = line .. " " .. RL.speedText(r, v) .. " | " .. (meets == nil and "-" or (meets and "yes" or "NO")) .. " |"
			if before then
				local w = worse(r, before.values[r.id], v, before.spread[r.id])
				if w then worseRows[#worseRows + 1] = realm .. " " .. r.id end
				line = line .. " " .. (w and "WORSE" or "-") .. " |"
			end
			if ref then line = line .. " " .. RL.speedText(r, ref.values[r.id]) .. " |" end
			say(line)
		end
	end
	if ref and after then
		for _, id in ipairs({ "S1m", "S2m" }) do
			local a, b = after.values[id], ref.values[id]
			if a and b then
				-- (a list already there when the window opens takes 0 s: a second is the least the comparison reads)
				local meets = math.max(a, 1) <= 1.5 * math.max(b, 1)
				if not meets then failed[#failed + 1] = realm .. " Ref " .. id end
				say(string.format("Ref %s: %s without the channel, %s with it (at most 1.5 times: %s)", id:sub(1, 2),
					a >= 999 and "never" or (a .. " s"), b >= 999 and "never" or (b .. " s"), meets and "yes" or "NO"))
			end
		end
	end
end
say("")
say("Rows below the bar: " .. (#failed > 0 and table.concat(failed, ", ") or "none"))
if o.beforeDir then say("Rows worse than before: " .. (#worseRows > 0 and table.concat(worseRows, ", ") or "none")) end
say("Run files: " .. data)
local text = table.concat(lines, "\n")
print(text)
if o.out then
	local f = assert(io.open(o.out, "wb"))
	f:write(text, "\n")
	f:close()
end
os.exit(bad and 1 or 0)
