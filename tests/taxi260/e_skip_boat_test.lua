-- Tests of 2.6.3 step 06b: "Skip the boat" / "Skip the zeppelin" dock card in UI.Bird
-- and dock coordinates in W.CROSSINGS (Wuber/Core/Places.lua).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))() -- (3.0.0) all the words of the card, top to bottom, the fare last
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function addDriver(r, key, opts)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = opts.name or key,
		key = key,
		dest = opts.dest,
		price = opts.price or 10000,
		state = opts.state or "open",
		team = opts.team or 3,
		service = opts.service,
		heard = r.env.GetTime(),
	}
end

local function setPos(r, mapID, x, y, subzone, zone)
	r.player.mapID = mapID
	r.player.x = x
	r.player.y = y
	if subzone ~= nil then r.player.subzone = subzone end
	if zone ~= nil then r.player.zone = zone end
end

test("skip_boat: W.CROSSINGS preserves first three fields and faction flags and adds dock spots", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W

	local expected = {
		{ "Orgrimmar", "Undercity", "by zeppelin", "H" },
		{ "Orgrimmar", "Grom'gol", "by zeppelin", "H" },
		{ "Ratchet", "Booty Bay", "by boat", "H" },
		{ "Theramore", "Menethil Harbor", "by boat", "A" },
		{ "Auberdine", "Menethil Harbor", "by boat", "A" },
		{ "Ratchet", "Booty Bay", "by boat", "A" },
		{ "Undercity", "Grom'gol", "by zeppelin", "H" },
		{ "Auberdine", "Rut'theran Village", "by boat", "A" },
		{ "Feathermoon Stronghold", "The Forgotten Coast", "by boat", "A" },
	}
	eq(#W.CROSSINGS, #expected, "nine crossings")
	for i, exp in ipairs(expected) do
		local c = W.CROSSINGS[i]
		eq(c[1], exp[1], "row " .. i .. " [1]")
		eq(c[2], exp[2], "row " .. i .. " [2]")
		eq(c[3], exp[3], "row " .. i .. " [3]")
		eq(c[exp[4]], true, "row " .. i .. " faction " .. exp[4])
		ok(type(c.a) == "table" and type(c.a.mapID) == "number" and type(c.a.x) == "number" and type(c.a.y) == "number" and type(c.a.r) == "number", "row " .. i .. " has dock spot a")
		ok(type(c.b) == "table" and type(c.b.mapID) == "number" and type(c.b.x) == "number" and type(c.b.y) == "number" and type(c.b.r) == "number", "row " .. i .. " has dock spot b")
	end
	T.clean(w)
end)

test("skip_boat: shows zeppelin card once per visit inside radius, hides on leave or 60s", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Undercity", price = 10000 })

	-- Orgrimmar -> Undercity zeppelin tower spot (map 1411, 0.5082, 0.1354)
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "zeppelin card shows inside radius with open driver to Undercity")
	eq(said(c), "Skip the zeppelin? Mia summons to Undercity · 1g", "uses 263-D23 zeppelin wording")
	local _, words = said(c):gsub("%S+", "")
	ok(words <= 12, "the whole card stays within the 12-word budget: " .. words)

	-- leaves radius -> card goes away
	setPos(r, 1411, 0.10, 0.10, "Zeppelin Tower", "Durotar")
	w:advance(1.5)
	ok(not H.visible(c), "card hides after leaving radius")

	-- same subzone visit: does not re-show when walking back in
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(5.5)
	ok(not H.visible(c), "once per visit: does not re-show in same subzone")

	-- new subzone then back -> new visit, shows again and auto-hides after 60s
	setPos(r, 1411, 0.50, 0.50, "Valley of Strength", "Orgrimmar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	ok(H.visible(c), "card shows again on new visit")

	w:advance(60.5)
	ok(not H.visible(c), "card hides after 60 seconds")
	T.clean(w)
end)

test("skip_boat: shows boat card at Ratchet dock and opens Confirm on Book click", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", faction = "Alliance", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Booty Bay", price = 5000 })

	setPos(r, 1413, 0.6380, 0.3875, "Ratchet", "The Barrens")
	r:fire("ZONE_CHANGED_INDOORS")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "boat card shows at Ratchet dock")
	eq(said(c), "Skip the boat? Bob summons to Booty Bay · 50s", "uses 263-D23 boat wording")

	r:clickOn(c.book)
	w:advance(0.5)
	eq(W.UI.state.confirmKey, "bob stone", "clicking Book opens Confirm for Bob")
	T.clean(w)
end)

test("skip_boat: silent outside radius, without matching driver, or for other faction", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Alliance", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Darnassus", price = 10000 })

	-- Alliance at Horde zeppelin tower -> silent
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "other faction crossing stays silent")

	-- Alliance at Theramore outside radius -> silent
	setPos(r, 1445, 0.20, 0.20, "Dustwallow Marsh", "Dustwallow Marsh")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "outside dock radius stays silent")

	-- Inside Theramore radius, but driver only goes to Darnassus (same continent, near side) -> silent
	setPos(r, 1445, 0.7173, 0.5666, "Theramore Isle", "Dustwallow Marsh")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "no open driver to far side stays silent")
	T.clean(w)
end)

test("skip_boat: TAXIMAP_CLOSED restarts dock polling in the same subzone", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", faction = "Alliance", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	-- In Ratchet subzone, outside dock radius
	setPos(r, 1413, 0.50, 0.50, "Ratchet", "The Barrens")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	-- Open and close the flight map while in the same subzone
	if r.env.TaxiFrame then r.env.TaxiFrame:Show() end
	r:fire("TAXIMAP_OPENED")
	w:advance(0.5)
	if r.env.TaxiFrame then r.env.TaxiFrame:Hide() end
	r:fire("TAXIMAP_CLOSED")
	w:advance(0.5)

	-- Now a driver opens and the player walks onto the dock (same subzone, no ZONE_CHANGED)
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Booty Bay", price = 5000 })
	setPos(r, 1413, 0.6380, 0.3875, "Ratchet", "The Barrens")
	w:advance(6.0)

	local c = Mod.Card()
	ok(c and H.visible(c), "dock card shows after opening and closing flight map in same subzone")
	T.clean(w)
end)

test("skip_boat: pollDock stops when birdTip is false", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", faction = "Alliance", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	W.db.birdTip = false
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Booty Bay", price = 5000 })
	setPos(r, 1413, 0.6380, 0.3875, "Ratchet", "The Barrens")

	local calls = 0
	local origShowDock = Mod.ShowDock
	Mod.ShowDock = function(...)
		calls = calls + 1
		return origShowDock(...)
	end

	r:fire("ZONE_CHANGED")
	w:advance(20.0)

	eq(calls, 0, "pollDock does not keep calling ShowDock when birdTip is false")
	T.clean(w)
end)
