-- 3.0.0: what a payment and a buyer's ask cost does not grow with every ride a driver has ever given, once no medal needs those rides.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local M = dofile(T.dir .. "/lib/runmeter.lua")(T.H)

local function world(rides, had)
	local w = T.newWorld()
	local d = T.driver(w, T.TESTCHAR)
	T.settle(w)
	local l = d.W.Drive.Log()
	local t0 = d.env.time() - 40 * 86400
	for i = 1, rides do
		l.rides[i] = table.concat({ t0 + i * 300, 10000, "Rider " .. (i % 200), "Orgrimmar", "t", 10000, "1" }, ",")
	end
	d.W.db.milestones = {}
	if had then
		for _, id in ipairs({ "firstfare", "firstshift", "fiveshift", "firsttip", "tenriders", "nightshift", "farpost", "pathfinder", "rushhour" }) do
			d.W.db.milestones[id] = 0
		end
	end
	d.W.db.glowMedalsFor, d.W.db.driveMedalsFor = d.W.GLOW.VER, "2.6.4"
	return w, d, d.W.Drive
end
local function cost(d, what, fn)
	local sess = M.open(d)
	local r = sess:run(what, fn)
	sess:close()
	return r.ops
end

test("mend crew: writing a paid ride costs the same after 50 rides and after 3,000", function()
	local ops = {}
	for i, n in ipairs({ 50, 3000 }) do
		local w, d, DR = world(n, true)
		DR.LogRide(10000, "Rider 7", "t", 10000, "1")
		ops[i] = cost(d, "paid", function() DR.LogRide(10000, "Rider 8", "t", 10000, "1") end)
		T.clean(w)
	end
	ok(ops[2] < ops[1] + 20000, "instructions: " .. ops[1] .. " and " .. ops[2])
end)

test("mend crew: a medal that needs the rides is still earned from them", function()
	local w, d, DR = world(50, true)
	d.W.db.milestones.firsttip = nil
	DR.LogRide(15000, "Rider 7", "t", 10000, "1")
	ok(d.W.db.milestones.firsttip, "a tip: First Tip")
	d.W.Char().glow = { bars = 1, road = 0, seen = 0, top = 1, novas = 0 }
	d.W.CheckMilestones()
	ok(d.W.db.milestones.firstlight, "with all of those had, the ones beside the log are earned as before")
	T.clean(w)
end)

test("mend crew: a buyer's ask in chat does not make the next count of a rider's rides read the log again", function()
	local w, d, DR = world(500, true)
	local real, lines = DR.RideAt, 0 -- (asked once for every line that is read)
	DR.RideAt = function(...) lines = lines + 1 return real(...) end
	DR.LogRide(10000, "Rider 7", "t", 10000, "1")
	w:advance(1)
	eq(DR.RideCount("Rider 7"), 4, "control: their rides, with the one just now")
	ok(lines >= 1, "control: a new line was read: " .. lines) -- (3.0.3: only this rider's lines, not the 501 of the log)
	lines = 0
	DR.LogAsk("match", "Pat Buyer", "LF summon org", true)
	w:advance(1)
	eq(DR.RideCount("Rider 7"), 4)
	eq(lines, 0, "no ride line changed, none is read")
	T.clean(w)
end)
