-- Tests of Core.FlightKnown. Loaded by tests/run.lua with its helper table T.
-- Which flight paths a character has: read from an open flight map and from landings, kept per
-- character, never taken back, never sent.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local KAL, EK = 1, 0

local function world(spot, faction)
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = spot or "Thunder Bluff", faction = faction })
	T.settle(w)
	return w, r, r.W
end

local function open(w, r, known, here, cont)
	w:openTaxiMap(r, H.realTaxi(cont or "Kalimdor", here or "Thunder Bluff", { known = known }))
	w:advance(0.5)
end

local function close(w, r) w:closeTaxiMap(r) w:advance(2) end

local function node(name, type) return { name = name, type = type, cost = 0 } end

test("core.flightknown: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Core.FlightKnown", "tests/core/flightknown_test.lua", {
		["W.FlightKnown"] = "table", ["W.FlightKnown.MapOpened"] = "function", ["W.FlightKnown.Landed"] = "function",
		["W.FlightKnown.Is"] = "function", ["W.FlightKnown.Gaps"] = "function", ["W.FLIGHTMAP_ON"] = "boolean",
	})
	ok(W.modules["Net.Explore"], "Net.Explore is in the file list")
	ok(W.modules["UI.Rider.FlightMap"], "UI.Rider.FlightMap is in the file list")
	eq(#W.MissingParts(), 0, table.concat(W.MissingParts(), ", "))
	T.clean(w)
end)

test("core.flightknown: Gaps counts 35 Horde and 37 Alliance flight paths from W.TAXI; nothing checked at first", function()
	for _, c in ipairs({ { "Horde", 35 }, { "Alliance", 37 } }) do
		local w, r, W = world(c[1] == "Horde" and "Thunder Bluff" or "Stormwind", c[1])
		local g = W.FlightKnown.Gaps()
		eq(g.total, c[2], c[1])
		eq(g.known, 0)
		for _, id in ipairs({ KAL, EK }) do
			eq(g.perContinent[id].checked, false)
			eq(#g.perContinent[id].missing, 0, "never opened: never missing")
		end
		eq(g.perContinent[KAL].total + g.perContinent[EK].total, c[2])
		T.clean(w)
	end
end)

test("core.flightknown: CURRENT and REACHABLE become known, DISTANT never; the other continent is not missing", function()
	local w, r, W = world()
	open(w, r, { "Orgrimmar" })
	local FK = W.FlightKnown
	eq(FK.Is(22), true, "CURRENT")
	eq(FK.Is(23), true, "REACHABLE")
	eq(FK.Is(40), false, "DISTANT")
	local g = FK.Gaps()
	eq(g.known, 2)
	eq(g.perContinent[KAL].checked, true)
	eq(g.perContinent[KAL].known, 2)
	eq(#g.perContinent[KAL].missing, g.perContinent[KAL].total - 2)
	eq(g.perContinent[EK].checked, false)
	eq(#g.perContinent[EK].missing, 0)
	ok(W.Char().fly.seen[KAL], "when it was seen")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("core.flightknown: known stays across a later map that shows DISTANT, and across a /reload", function()
	local w, r, W = world()
	open(w, r, { "Orgrimmar" })
	close(w, r)
	open(w, r, {}, "Crossroads")
	eq(W.FlightKnown.Is(23), true, "Orgrimmar DISTANT from here: still known")
	eq(W.FlightKnown.Is(25), true, "Crossroads, now CURRENT")
	close(w, r)
	local r2 = w:reload(r)
	T.settle(w)
	eq(r2.W.FlightKnown.Is(22), true)
	eq(r2.W.FlightKnown.Is(23), true)
	eq(r2.W.FlightKnown.Gaps().known, 3)
	eq(r2.W.FlightKnown.Gaps().perContinent[KAL].checked, true)
	T.clean(w)
end)

test("core.flightknown: a map with under half its rows readable is not checked", function()
	local w, r, W = world()
	w:openTaxiMap(r, { node("Thunder Bluff, Mulgore", "CURRENT"), node("Unknown One, Nowhere", "DISTANT"),
		node("Unknown Two, Nowhere", "DISTANT") })
	w:advance(0.5)
	eq(W.FlightKnown.Is(22), true, "the row Wuber can read is still true")
	eq(W.FlightKnown.Gaps().perContinent[KAL].checked, false)
	eq(#W.FlightKnown.Gaps().perContinent[KAL].missing, 0)
	close(w, r)
	w:openTaxiMap(r, { node("Thunder Bluff, Mulgore", "CURRENT"), node("Orgrimmar, Durotar", "DISTANT"),
		node("Unknown One, Nowhere", "DISTANT"), node("Unknown Two, Nowhere", "DISTANT") })
	w:advance(0.5)
	eq(W.FlightKnown.Gaps().perContinent[KAL].checked, true, "exactly half is enough")
	T.clean(w)
end)

test("core.flightknown: the leftover zzOLD row is ignored, a town under another name is not", function()
	local w, r, W = world("Undercity")
	w:openTaxiMap(r, { node("Undercity, Tirisfal", "CURRENT"), node("zzOLDPowderfuse Port, Riverglades", "REACHABLE"),
		node("Nighthaven, Moonglade", "REACHABLE") })
	w:advance(0.5)
	eq(W.FlightKnown.Is(11), true)
	eq(W.FlightKnown.Is(3274), false, "zzOLD is not Powderfuse Port")
	eq(W.FlightKnown.Is(69), true, "Nighthaven is the Moonglade flight path")
	eq(W.FlightKnown.Is(49), false, "not the Alliance one")
	eq(W.FlightKnown.Gaps().known, 2)
	T.clean(w)
end)

test("core.flightknown: on a German client the game's node list gives the id; rows with no id are left out", function()
	local w, r, W = world()
	local list = { { name = "Donnerfels, Mulgore", type = "CURRENT", nodeID = 22 },
		{ name = "Das Wegekreuz, Brachland", type = "REACHABLE", nodeID = 25 },
		{ name = "Gadgetzan, Tanaris", type = "DISTANT", nodeID = 40 } }
	list.mapID = 1414
	w:openTaxiMap(r, list) -- (the fake's GetTaxiMapID answers the open list's mapID)
	eq(r.env.GetTaxiMapID(), 1414)
	w:advance(0.5)
	eq(W.FlightKnown.Is(22), true)
	eq(W.FlightKnown.Is(25), true)
	eq(W.FlightKnown.Is(40), false)
	eq(W.FlightKnown.Gaps().perContinent[KAL].checked, true)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("core.flightknown: without the game's map id the node list is still found", function()
	local w, r, W = world()
	local list = { { name = "Donnerfels, Mulgore", type = "CURRENT", nodeID = 22 } }
	list.mapID = 1414
	w:openTaxiMap(r, list, { noMapID = true })
	eq(r.env.GetTaxiMapID(), nil)
	w:advance(0.5)
	eq(W.FlightKnown.Is(22), true)
	T.clean(w)
end)

test("core.flightknown: a landing marks the flight path, for this side only", function()
	local w, r, W = world("Undercity")
	local nodes = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0 },
		{ name = "Booty Bay, Stranglethorn", type = "REACHABLE", cost = 330 } }
	w:openTaxiMap(r, nodes)
	w:advance(0.5)
	W.Char().fly = nil -- (only the landing is under test)
	w:fly(r, 2, 95, "Booty Bay")
	w:advance(100)
	eq(W.FlightKnown.Is(18), true, "Horde Booty Bay")
	eq(W.FlightKnown.Is(19), false, "Alliance Booty Bay")
	eq(W.FlightKnown.Gaps().perContinent[EK].checked, false, "a landing checks no continent")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("core.flightknown: a character of the other side starts again; the code switch off reads nothing", function()
	local w, r, W = world()
	open(w, r, { "Orgrimmar" })
	close(w, r)
	W.Char().fly.side = "A"
	eq(W.FlightKnown.Is(23), false, "another side's record is not this character's")
	eq(W.FlightKnown.Gaps().known, 0)
	open(w, r, {}, "Crossroads")
	eq(W.Char().fly.side, "H")
	eq(W.FlightKnown.Is(25), true)
	eq(W.FlightKnown.Is(23), false, "reset")
	close(w, r)
	W.Char().fly = nil
	W.FLIGHTMAP_ON = false
	open(w, r, { "Orgrimmar" })
	W.FlightKnown.Landed("orgrimmar")
	eq(W.Char().fly, nil)
	T.clean(w)
end)

test("core.flightknown: reading the map and landing send nothing", function()
	local w, r, W = world()
	W.LearnFlights = function() end -- (the old price sharing is not what is tested)
	local before = #w.addonLog
	local list = H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } })
	r.env.NumTaxiNodes = function() return #list end
	r.env.TaxiNodeName = function(i) return list[i] and list[i].name end
	r.env.TaxiNodeGetType = function(i) return list[i] and list[i].type end
	W.FlightKnown.MapOpened()
	W.FlightKnown.Landed("orgrimmar")
	W.FlightKnown.Gaps()
	eq(W.FlightKnown.Gaps().known, 2)
	eq(#w.addonLog, before, "nothing sent")
	T.clean(w)
end)
