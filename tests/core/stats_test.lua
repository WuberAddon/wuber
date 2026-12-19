-- Core/Stats.lua medals. 2.9.0: GLOW UP's two driving medals (First Light, Supernova) and their silent backfill.
-- lua5.1 tests/run.lua "stats medals"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld(glowMedalsFor)
	local w = T.newWorld()
	local d = T.driver(w, T.TESTCHAR)
	T.settle(w)
	d.W.db.milestones = {}
	d.W.db.driveMedalsFor = "2.6.4"
	d.W.db.glowMedalsFor = glowMedalsFor
	d.events = {}
	d.W.Listen("MILESTONE", function(main, ids) d.events[#d.events + 1] = ids end)
	return w, d
end

local function row(W, id)
	for _, m in ipairs(W.MILESTONES) do if m.id == id then return m end end
	return nil
end

test("stats medals: First Light and Supernova are driving medals with their words", function()
	local w, d = driverWorld("2.9.0")
	local W = d.W
	local a, b = row(W, "firstlight"), row(W, "supernova")
	ok(a, "First Light is a medal")
	ok(b, "Supernova is a medal")
	eq(a and a.group, "driving", "First Light: driving")
	eq(b and b.group, "driving", "Supernova: driving")
	eq(a and a.name, "First Light", "name")
	eq(a and a.desc, "Have a rider's tip light you up.", "how")
	eq(b and b.name, "Supernova", "name")
	eq(b and b.desc, "Reach SUPERNOVA.", "how")
	T.clean(w)
end)

test("stats medals: DR.MedalStats reads glow.top; First Light at LIT, Supernova at SUPERNOVA, each with its moment", function()
	local w, d = driverWorld("2.9.0")
	local W = d.W
	W.Char().glow = nil
	eq(W.Drive.MedalStats().glowTop, 0, "never lit: 0")
	W.CheckMilestones()
	ok(not W.db.milestones.firstlight, "never lit: no First Light")
	W.Char().glow = { bars = 1, road = 0, seen = 0, top = 1, novas = 0 }
	eq(W.Drive.MedalStats().glowTop, 1, "top 1")
	W.CheckMilestones()
	ok(W.db.milestones.firstlight, "LIT once: First Light")
	ok(not W.db.milestones.supernova, "no Supernova yet")
	eq(#d.events, 1, "one MILESTONE moment")
	W.Char().glow.top = 4
	W.CheckMilestones()
	ok(W.db.milestones.supernova, "SUPERNOVA reached: Supernova")
	-- the glow cooling later takes nothing away
	W.Char().glow = { bars = 0, road = 0, seen = 0, top = 4, novas = 1 }
	W.CheckMilestones()
	ok(W.db.milestones.firstlight and W.db.milestones.supernova, "kept")
	T.clean(w)
end)

test("stats medals: the first check on 2.9.0 marks a glow reached before without a pop-up (the driveMedalsFor way)", function()
	local w, d = driverWorld(nil)
	local W = d.W
	W.Char().glow = { bars = 10, road = 0, seen = 0, top = 4, novas = 1, nova = 600 }
	W.CheckMilestones()
	eq(W.db.glowMedalsFor, W.GLOW.VER, "marked as backfilled")
	eq(W.db.milestones.firstlight, 0, "First Light marked, date unknown (0)")
	eq(W.db.milestones.supernova, 0, "Supernova marked, date unknown (0)")
	for _, ids in ipairs(d.events) do
		for _, id in ipairs(ids) do
			ok(id ~= "firstlight" and id ~= "supernova", "no moment for the past: " .. id)
		end
	end
	T.clean(w)
end)
