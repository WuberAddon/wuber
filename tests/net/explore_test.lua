-- Tests of Net.Explore. Loaded by tests/run.lua with its helper table T.
-- Who can take a rider to a flight master they don't have yet, and the honest floor under the ride there.
-- Drivers here are real second clients that go online, and the rider reads what their messages told it: no test
-- replaces one of Wuber's functions or types a driver into its list.
local T = ...
local Old = dofile(T.dir .. "/lib/old_ways.lua")
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local CONT_MAP = { [0] = 1415, [1] = 1414 }

local function node(W, name, side)
	for id, n in pairs(W.TAXI.nodes) do
		if n[1] == name and n[5]:find(side, 1, true) then return id end
	end
	error("no node " .. name)
end

-- A spot `dy` yards from a flight master, with the zone and subzone text the game would show there.
local function near(W, id, dy, zone, sub)
	local n = W.TAXI.nodes[id]
	local mapID = CONT_MAP[n[2]]
	local x, y = H.fromWorld(n[2], n[3], n[4] + (dy or 0), mapID)
	return { mapID = mapID, x = x, y = y, zone = zone, sub = sub or "" }
end

local function world(faction)
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = faction == "Alliance" and "Stormwind" or "Orgrimmar", faction = faction })
	T.settle(w)
	return w, r, r.W
end

local function online(w, name, spot, faction)
	local d = T.driver(w, name, { spot = spot, faction = faction })
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(20)
	return d
end

-- The key of each offered driver, and the tier: "1:ana smith,bea jones"
local function offered(W, id)
	local e, keys = W.Explore.For(id), {}
	for i, row in ipairs(e.drivers) do keys[i] = row.d.key end
	table.sort(keys)
	return e.tier .. ":" .. table.concat(keys, ",")
end

-- Ana stands at the Crossroads (a driver to that town); Bea stands 600 yards from Freewind Post out in Thousand
-- Needles (near it, at no town). The two ways a driver gets onto the page.
local function twoDrivers()
	local w, r, W = world()
	local atId, nearId = node(W, "Crossroads", "H"), node(W, "Freewind Post", "H")
	local ana = online(w, T.ANA, "Crossroads")
	local bea = online(w, T.BEA, near(W, nearId, 600, "Thousand Needles"))
	local anaKey, beaKey = W.Key(T.ANA), W.Key(T.BEA)
	eq(offered(W, atId), "1:" .. anaKey, "the driver at the town")
	eq(offered(W, nearId), "2:" .. beaKey, "the driver near it")
	return w, r, W, { at = atId, near = nearId, ana = ana, bea = bea, anaKey = anaKey, beaKey = beaKey }
end

test("net.explore: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Net.Explore", "tests/net/explore_test.lua", {
		["W.Explore"] = "table", ["W.Explore.PlaceOf"] = "function", ["W.Explore.For"] = "function",
		["W.Explore.Floor"] = "function", ["W.Explore.RIDE_SPEED"] = "number",
	})
	eq(W.Explore.RIDE_SPEED, 14)
	T.clean(w)
end)

test("net.explore: a town that is a place is matched by name; tier 1 by destination, 3 with nobody", function()
	local w, r, W = world()
	local id = node(W, "Crossroads", "H")
	eq(W.Explore.PlaceOf(id), "Crossroads")
	eq(W.Explore.For(id).tier, 3)
	online(w, T.ANA, "Crossroads")
	local e = W.Explore.For(id)
	eq(e.tier, 1)
	eq(e.drivers[1].byPlace, true)
	eq(e.drivers[1].d.key, W.Key(T.ANA))
	T.clean(w)
end)

test("net.explore: the flight masters whose town is filed under another name (Rut'theran, Moonglade)", function()
	local w, r, W = world("Alliance")
	local ruttheran = node(W, "Rut'theran Village", "A")
	eq(W.Explore.PlaceOf(ruttheran), "Darnassus")
	eq(W.Explore.PlaceOf(node(W, "Moonglade", "A")), "Nighthaven")
	online(w, T.ANA, near(W, ruttheran, 2000, "Darnassus"), "Alliance")
	local e = W.Explore.For(ruttheran)
	eq(e.tier, 1, "a driver to Darnassus")
	eq(e.drivers[1].byPlace, true)
	online(w, T.BEA, near(W, ruttheran, 0, "Teldrassil", "Rut'theran Village"), "Alliance")
	e = W.Explore.For(ruttheran)
	eq(e.tier, 1, "a driver to the town of the flight master itself")
	local row
	for _, x in ipairs(e.drivers) do if x.d.key == W.Key(T.BEA) then row = x end end
	ok(row, "listed")
	eq(row.byPlace, true)
	T.clean(w)
end)

test("net.explore: a driver near the flight master is tier 2 with the yards; a far one is nobody", function()
	for _, c in ipairs({ { 600, 2 }, { 100, 1 }, { 1600, 3 } }) do
		local w, r, W = world()
		local id = node(W, "Freewind Post", "H")
		online(w, T.ANA, near(W, id, c[1], "Thousand Needles"))
		local e = W.Explore.For(id)
		eq(e.tier, c[2], c[1] .. " yards")
		if c[2] == 2 then
			-- (a beacon carries the position to a thousandth of a continent map: some tens of yards)
			ok(math.abs(e.drivers[1].yards - 600) < 40, "the yards: " .. e.drivers[1].yards)
		end
		T.clean(w)
	end
end)

test("net.explore: a driver on the other continent is never near", function()
	local w, r, W = world()
	local id = node(W, "Tarren Mill", "H")
	-- (Thunder Bluff's world numbers lie some 500 yards from Tarren Mill's, on the other continent)
	online(w, T.ANA, "Thunder Bluff")
	local d, n = W.drivers[W.Key(T.ANA)], W.TAXI.nodes[id]
	local cont, x, y = W.WorldPos(d.mapID, d.x, d.y)
	ok(cont ~= n[2] and math.sqrt((x - n[3]) ^ 2 + (y - n[4]) ^ 2) < 1500, "the case the test needs")
	eq(offered(W, id), "3:")
	T.clean(w)
end)

test("net.explore: a driver going to a zone is not named as a flight master's town", function()
	local w, r, W = world()
	local id = node(W, "Crossroads", "H")
	online(w, T.ANA, "Barrens")
	eq(W.drivers[W.Key(T.ANA)].dest, "The Barrens", "a zone is all her message names")
	local e = W.Explore.For(id)
	eq(e.place, "Crossroads")
	eq(e.tier, 2, "near the flight master by where she stands, not a driver to its town")
	eq(e.drivers[1].byPlace, nil)
	for nodeId, n in pairs(W.TAXI.nodes) do
		local p = W.FindPlace(W.Explore.PlaceOf(nodeId))
		ok(p and p.kind ~= "zone", n[1] .. " is filed under a town or city")
	end
	T.clean(w)
end)

-- Away (the game's own flag) pauses a driver by itself, and their messages say so.
local function away(d, on)
	d.player.afk = on
	d:fire("PLAYER_FLAGS_CHANGED", "player")
end

test("net.explore: a paused or busy driver is nobody", function()
	local w, r, W, s = twoDrivers()
	away(s.ana, true)
	away(s.bea, true)
	w:advance(30)
	eq(W.drivers[s.anaKey].state, "paused", "the rider heard the pause")
	eq(W.drivers[s.beaKey].state, "paused")
	eq(offered(W, s.at), "3:", "paused, at the town")
	eq(offered(W, s.near), "3:", "paused, near it")
	away(s.ana, false)
	away(s.bea, false)
	w:advance(30)
	eq(offered(W, s.at), "1:" .. s.anaKey, "open again")
	-- each takes a rider who whispers for a summon (the driver's own addon invites them): busy
	Old.switch(s.ana, false) -- (an older Wuber with it off: one ride makes a driver busy)
	Old.switch(s.bea, false)
	w:botWhisper(T.BOB, s.ana, "WTB Summon")
	w:botWhisper(T.CAL, s.bea, "WTB Summon")
	w:advance(30)
	eq(W.drivers[s.anaKey].state, "busy", "the rider heard the group")
	eq(W.drivers[s.beaKey].state, "busy")
	eq(offered(W, s.at), "3:", "busy, at the town")
	eq(offered(W, s.near), "3:", "busy, near it")
	T.clean(w)
end)

test("net.explore: a driver the player hid is not offered", function()
	local w, r, W, s = twoDrivers()
	W.HideDriver(s.anaKey, true)
	W.HideDriver(s.beaKey, true)
	eq(offered(W, s.at), "3:", "hidden, at the town")
	eq(offered(W, s.near), "3:", "hidden, near it")
	W.HideDriver(s.anaKey, false)
	eq(offered(W, s.at), "1:" .. s.anaKey, "shown again")
	T.clean(w)
end)

test("net.explore: a driver looking at the map is not offered themselves", function()
	local w, r, W, s = twoDrivers()
	eq(offered(s.ana.W, s.at), "3:", "her own town")
	eq(offered(s.bea.W, s.near), "3:", "where she stands")
	T.clean(w)
end)

test("net.explore: a rider in another group is offered none of the drivers outside it", function()
	local w, r, W, s = twoDrivers()
	w:addBot(T.BOB, { spot = "Orgrimmar" })
	w:group({ T.BOB, r.player.name })
	w:advance(5)
	eq(W.InGroup(), true)
	eq(offered(W, s.at), "3:", "at the town, but not this group's driver")
	eq(offered(W, s.near), "3:", "near it, but not this group's driver")
	w:leave(r.player.name)
	w:advance(5)
	eq(offered(W, s.at), "1:" .. s.anaKey, "out of the group again")
	eq(offered(W, s.near), "2:" .. s.beaKey)
	T.clean(w)
end)

-- A second-hand driver: the rider looks for Dire Maul, a driver tells it about herself and then about "Bea Jones".
test("net.explore: a driver only heard about from another driver is not offered", function()
	local w = T.newWorld({ seed = 51 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	local W = r.W
	T.settle(w)
	local teller, told, place = T.ANA, T.BEA, "Dire Maul"
	w:addBot(teller, { spot = "Ratchet" })
	w:addBot(told, { spot = "Ratchet" })
	W.Mod("Net.RingRider").want(place)
	W.UI.Toggle(true)
	w:advance(4)
	w:inject(teller, "D~1~" .. place .. "~1413~500~500~6000~~open~1~0~~" .. W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	w:advance(2)
	local fields = W.Mod("Net.RingList").buildM("f", place, { { name = told, state = "o", price = 6000, age = 5, mark = 1 } })
	w:inject(teller, W.Encode("M", unpack(fields)), "WHISPER", r)
	w:advance(2)
	local row = W.drivers[W.Key(told)]
	ok(row and row.told and row.dest == place and row.state == "open", "the second-hand row")
	eq(#W.DriverList.OpenFor(place), 1, "only the driver who spoke for herself")
	-- (Camp Mojache is 400 yards from Dire Maul: the near list; Dire Maul has no flight master of its own)
	eq(offered(W, node(W, "Camp Mojache", "H")), "2:" .. W.Key(teller))
	T.clean(w)
end)

test("net.explore: a second-hand driver is not offered as a driver to the flight master's town", function()
	local w = T.newWorld({ seed = 51 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	local W = r.W
	T.settle(w)
	local teller, told, place = T.ANA, T.BEA, "Crossroads"
	w:addBot(teller, { spot = "Ratchet" })
	w:addBot(told, { spot = "Ratchet" })
	W.Mod("Net.RingRider").want(place)
	W.UI.Toggle(true)
	w:advance(4)
	w:inject(teller, "D~1~" .. place .. "~1413~517~300~6000~~open~1~0~~" .. W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	w:advance(2)
	local fields = W.Mod("Net.RingList").buildM("f", place, { { name = told, state = "o", price = 6000, age = 5, mark = 1 } })
	w:inject(teller, W.Encode("M", unpack(fields)), "WHISPER", r)
	w:advance(2)
	ok(W.drivers[W.Key(told)] and W.drivers[W.Key(told)].told, "the second-hand row")
	eq(offered(W, node(W, "Crossroads", "H")), "1:" .. W.Key(teller))
	T.clean(w)
end)

-- A Horde character standing at Orgrimmar who has read the flight map at the Crossroads: that one flight path.
local function onlyCrossroads()
	local w, r, W = world()
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Crossroads"))
	w:advance(0.5)
	w:closeTaxiMap(r)
	w:advance(2)
	local from = node(W, "Crossroads", "H")
	eq(W.FlightKnown.Is(from), true)
	eq(W.FlightKnown.Gaps().known, 1)
	return w, r, W, from
end

test("net.explore: the floor names its start, is floored, and is never under 2 minutes", function()
	local w, r, W = world()
	local id = node(W, "Freewind Post", "H")
	eq(W.Explore.Floor(id), nil, "no flight path here: nothing to ride from")
	T.clean(w)
	local from
	w, r, W, from = onlyCrossroads()
	local n, m = W.TAXI.nodes[id], W.TAXI.nodes[from]
	local yards = math.sqrt((n[3] - m[3]) ^ 2 + (n[4] - m[4]) ^ 2)
	local minutes, name = W.Explore.Floor(id)
	eq(minutes, math.floor(yards / 14 / 60))
	eq(name, "Crossroads")
	-- standing nearer than any flight path: "at least" from one would not be true
	w:placePlayer(r.player, near(W, id, 10, "Thousand Needles"))
	eq(W.Explore.Floor(id), nil)
	w:placePlayer(r.player, "Orgrimmar")
	-- (no two real flight masters lie just either side of two minutes: this one is moved for the boundary)
	n[3], n[4] = m[3] + 14 * 119, m[4]
	eq(W.Explore.Floor(id), nil, "under two minutes")
	n[3] = m[3] + 14 * 121
	eq((W.Explore.Floor(id)), 2)
	T.clean(w)
end)

test("net.explore: a flight path on the other continent is no start for the floor", function()
	local w, r, W = onlyCrossroads()
	eq(W.Explore.Floor(node(W, "Tarren Mill", "H")), nil)
	T.clean(w)
end)

test("net.explore: nothing is sent", function()
	local w, r, W = twoDrivers()
	local function count() return #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) end
	local before = count()
	for id in pairs(W.TAXI.nodes) do
		W.Explore.For(id)
		W.Explore.Floor(id)
	end
	eq(count(), before)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)
