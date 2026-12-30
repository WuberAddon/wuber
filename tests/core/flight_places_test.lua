-- (2.7.0) Every flight master's town is a place, for the right faction (Core.Places, Net.DriverList, UI.Rider.Home).
--   1. every W.TAXI flight master of both factions, on both continents, has a place (W.FlightMasterPlace)
--   2. the 27 towns that were no places come after the 79 a 2.6.5 copy knows, each with its flight masters' faction
--   3. a place list a character sees (W.SearchPlaces, Where to?'s tiles, the place chips) never shows another
--      faction's own town; a lookup by name (W.FindPlace) still knows every place
--   4. standing at a flight master's town names it, in any language (its world position: no subzone text needed)
--   5. W.DriverList.AtFlightMaster, the flight map page's lookup: drivers at and near one flight master
-- lua tests/run.lua "flight places"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

local CONT_MAP = { [0] = 1415, [1] = 1414 }

-- a spot at a world position (yards) on its continent's map; sub "" = a client whose subzone text names no place
local function spotAt(cont, wx, wy, sub)
	local mapID = CONT_MAP[cont]
	local x, y = H.fromWorld(cont, wx, wy, mapID)
	return { mapID = mapID, x = x, y = y, zone = "Somewhere", sub = sub or "" }
end

local function nodeSpot(W, id, dx, sub)
	local n = W.TAXI.nodes[id]
	return spotAt(n[2], n[3] + (dx or 0), n[4], sub)
end

local function rider(faction, spot)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = faction, spot = spot })
	return w, r
end

test("flight places: every flight master of both factions, on both continents, has a place", function()
	local w, r = rider("Horde")
	local W = r.W
	local perCont, sides, n = {}, {}, 0
	for id, node in pairs(W.TAXI.nodes) do
		n = n + 1
		local p = W.FlightMasterPlace(id)
		ok(type(p) == "table", "flight master " .. id .. " (" .. tostring(node[1]) .. ") has a place")
		if p then
			ok(p.kind ~= "zone", node[1] .. ": a town or city, never a whole zone")
			perCont[node[2]] = (perCont[node[2]] or 0) + 1
			sides[node[5]] = true
		end
	end
	eq(n, 68, "the 68 flight masters of the client's table")
	ok((perCont[0] or 0) > 0 and (perCont[1] or 0) > 0, "both continents")
	ok(sides.H and sides.A and sides.HA, "Horde, Alliance and both")
	eq(W.FlightMasterPlace(41).name, "Feathermoon Stronghold", "an older place by its other name")
	eq(W.FlightMasterPlace(28).name, "Astranaar", "a new town")
	eq(W.FlightMasterPlace(3275).name, "Powderfuse Port", "one town for its two flight masters")
	eq(W.FlightMasterPlace(999999), nil, "no such flight master")
	T.clean(w)
end)

test("flight places: the 27 new towns come after the 79 places of 2.6.5, each with its flight masters' faction", function()
	local w, r = rider("Alliance")
	local W = r.W
	eq(W.PLACES_WIRE_MAX, 79, "a 2.6.5 copy knows 79 places")
	eq(#W.PLACES, 79 + 27 + 29 + 3, "27 towns more, then the 29 places of 2.9.9 (tests/v297/places_new_test.lua) and the 3 raid doors of 3.0.0")
	for i = 79 + 27 + 1, #W.PLACES do eq(W.PLACES[i].since, i <= 79 + 27 + 29 and "2.9.9" or "3.0.0", W.PLACES[i].name .. " comes after the towns") end
	for i = 1, 79 do ok(W.PLACES[i].since == nil, W.PLACES[i].name .. " is an old place") end
	for i = 80, 79 + 27 do
		local p = W.PLACES[i]
		eq(p.since, "2.7.0", p.name .. " is new")
		eq(p.kind, "town", p.name .. " is a town")
		ok(type(p.taxi) == "table" and #p.taxi > 0, p.name .. " has its flight masters")
		local h, a = false, false
		for _, id in ipairs(p.taxi) do
			local s = W.TAXI.nodes[id][5]
			eq(W.TAXI.nodes[id][1]:gsub("^%s+", ""), p.name, p.name .. ": the flight master's own name")
			if s:find("H", 1, true) then h = true end
			if s:find("A", 1, true) then a = true end
		end
		local want = "A"
		if h and a then want = nil elseif h then want = "H" end
		eq(p.side, want, p.name .. "'s faction is its flight masters'")
		eq(W.ExactPlace(p.name), p, p.name .. " is found by its name")
		eq(W.FindPlace(p.name), p, p.name .. " is found by what a rider types")
	end
	eq(W.PlaceSide("Crossroads"), "H", "an older Horde town") eq(W.PlaceSide("Theramore"), "A", "an older Alliance town")
	eq(W.PlaceSide("Gadgetzan"), nil, "a neutral town") eq(W.PlaceSide("The Barrens"), nil, "a zone")
	T.clean(w)
end)

for _, f in ipairs({ { "Horde", "H", "A" }, { "Alliance", "A", "H" } }) do
	local fac, mine, theirs = f[1], f[2], f[3]
	test("flight places: a " .. fac .. " character's place lists never show an enemy-only place", function()
		local w, r = rider(fac)
		local W = r.W
		eq(W.Faction(), mine, "the character's faction")
		local shown = 0
		for _, p in ipairs(W.PLACES) do
			for _, hit in ipairs(W.SearchPlaces(p.name, 50)) do
				shown = shown + 1
				ok(hit.side ~= theirs, fac .. " searching " .. p.name .. " never gets " .. hit.name)
			end
			for _, a in ipairs(p.names) do
				for _, hit in ipairs(W.SearchPlaces(a, 50)) do ok(hit.side ~= theirs, fac .. ": " .. a .. " never gets " .. hit.name) end
			end
			if p.side == theirs then
				eq(#W.SearchPlaces(p.name, 1), 0, p.name .. " is not in the list")
				eq(W.PlaceUsable(p), false, p.name .. " is not for a " .. fac .. " character")
				ok(W.FindPlace(p.name) == p, p.name .. " is still found by name (its name is its identity)")
			else
				ok(W.PlaceUsable(p), p.name .. " is for a " .. fac .. " character")
			end
		end
		ok(shown > 50, "the lists were not empty: " .. shown)
		local mineNew = mine == "A" and "Astranaar" or "Camp Taurajo"
		eq(W.SearchPlaces(mineNew)[1] and W.SearchPlaces(mineNew)[1].name, mineNew, "my faction's new town is listed")
		eq(W.SearchPlaces("Summit of Eternity")[1].name, "Summit of Eternity", "a neutral new town too")
		eq(W.SearchPlaces("Gadgetzan")[1].name, "Gadgetzan", "and a neutral old one")
		-- Where to?'s tiles: this faction's capitals (an Alliance character got the Horde's before 2.7.0), never an enemy town
		local Home = W.Mod("UI.Rider.Home")
		ok(Home and Home.pickWhereTiles and Home.defaultWatchPlace, "the exports this check needs: without them it would check nothing")
		do
			local enemyTown = mine == "A" and "Crossroads" or "Astranaar"
			local all = { { key = "x1", name = "X One", dest = enemyTown, state = "open", price = 5000 } }
			local picks = Home.pickWhereTiles(all)
			ok(#picks > 0, "tiles shown")
			for _, p in ipairs(picks) do
				ok(W.PlaceSide(p.place) ~= theirs, "tile " .. tostring(p.place) .. " is not another faction's own town")
			end
			local caps = mine == "A" and { Stormwind = true, Ironforge = true, Darnassus = true } or { Orgrimmar = true, Undercity = true, ["Thunder Bluff"] = true }
			ok(caps[Home.defaultWatchPlace(nil)], "the watched capital is my faction's: " .. tostring(Home.defaultWatchPlace(nil)))
		end
		T.clean(w)
	end)
end

test("flight places: standing at a flight master's town names it, on both continents, in any language", function()
	for _, c in ipairs({ { "Alliance", 28, "Astranaar" }, { "Horde", 77, "Camp Taurajo" }, { "Alliance", 12, "Darkshire" },
		{ "Horde", 70, "Flame Crest" }, { "Horde", 559, "Summit of Eternity" }, { "Alliance", 3276, "Farholde Keep" } }) do
		local w, r = rider(c[1])
		local W = r.W
		w:placePlayer(w:player(T.TESTCHAR), nodeSpot(W, c[2], 60, ""))
		local name, p = W.DestHere()
		eq(name, c[3], c[1] .. " near the flight master of " .. c[3] .. " (no subzone text)")
		ok(p and p.name == c[3], "with its place")
		w:placePlayer(w:player(T.TESTCHAR), nodeSpot(W, c[2], 1200, ""))
		ok(W.DestHere() ~= c[3], "1200 yards away it is not " .. c[3])
		T.clean(w)
	end
end)

test("flight places: standing at an enemy-only town's flight master never names it; your own side's does", function()
	-- { flight master, its town, the town's own faction, the other one }
	for _, c in ipairs({ { 28, "Astranaar", "Alliance", "Horde" }, { 77, "Camp Taurajo", "Horde", "Alliance" } }) do
		for _, at in ipairs({ { c[3], true }, { c[4], false } }) do
			local w, r = rider(at[1])
			local W = r.W
			w:placePlayer(w:player(T.TESTCHAR), nodeSpot(W, c[1], 60, ""))
			local name, p = W.DestHere()
			if at[2] then
				eq(name, c[2], at[1] .. " at " .. c[2])
			else
				ok(name ~= c[2], at[1] .. " at " .. c[2] .. " is not told the enemy's town")
				ok(W.PlaceUsable(p or name), at[1] .. " is told a place of their own side or a neutral one: " .. tostring(name))
			end
			T.clean(w)
		end
	end
end)

test("flight places: a heard zone at a town of my side is that town again; never an enemy town, never another zone", function()
	local w, r = rider("Alliance")
	local W = r.W
	local s = nodeSpot(W, 28, 40)
	eq(W.PlaceFromBeacon("Ashenvale", s.mapID, s.x, s.y), "Astranaar", "Ashenvale said at Astranaar's flight master")
	eq(W.PlaceFromBeacon("Unknown", s.mapID, s.x, s.y), "Astranaar", "\"Unknown\" there too")
	eq(W.PlaceFromBeacon("The Barrens", s.mapID, s.x, s.y), "The Barrens", "another zone stays as said")
	eq(W.PlaceFromBeacon("Ratchet", s.mapID, s.x, s.y), "Ratchet", "a town stays as said")
	local far = nodeSpot(W, 28, 900)
	eq(W.PlaceFromBeacon("Ashenvale", far.mapID, far.x, far.y), "Ashenvale", "far from any town: as said")
	local z = nodeSpot(W, 58, 30) -- Zoram'gar Outpost, the Horde's
	eq(W.PlaceFromBeacon("Ashenvale", z.mapID, z.x, z.y), "Ashenvale", "a Horde town is never an Alliance rider's place")
	eq(W.PlaceFromBeacon("Ashenvale", z.mapID, z.x, z.y, "H"), "Zoram'gar Outpost", "a Horde rider's")
	T.clean(w)
end)

test("flight places: AtFlightMaster lists drivers at and near one flight master, nearest first, my side only", function()
	local w, r = rider("Alliance")
	local W = r.W
	T.settle(w)
	local heard = W.Mod("Net.Beacons").heardBeacon
	local function beacon(name, dest, spot)
		w:addBot(name, { spot = "Orgrimmar", faction = "Alliance" })
		heard(name, name, W.Key(name), { dest, tostring(spot.mapID), tostring(math.floor(spot.x * 1000 + 0.5)),
			tostring(math.floor(spot.y * 1000 + 0.5)), "10000", "", "open", "1", "3", "A", "2.7.0", "", "0" }, "2", "CHANNEL", false)
		return W.drivers[W.Key(name)]
	end
	local at = beacon("Aa Atone", "Ashenvale", nodeSpot(W, 28, 50))
	ok(at, "the driver at Astranaar is heard")
	eq(at and at.dest, "Astranaar", "her zone is Astranaar again")
	eq(at and at.destWire, "Ashenvale", "and the R names it as she sent it")
	beacon("Bb Btwo", "Ashenvale", nodeSpot(W, 28, 800))
	beacon("Cc Cthree", "Ashenvale", nodeSpot(W, 28, 400))
	beacon("Dd Dfour", "Ashenvale", nodeSpot(W, 28, 5000))
	local res = W.DriverList.AtFlightMaster(28)
	ok(res, "a list")
	eq(#res.at, 1, "one driver at the flight master") eq(res.at[1] and res.at[1].name, "Aa Atone", "the one there")
	eq(#res.near, 2, "two near, the far one left out")
	eq(res.near[1] and res.near[1].d.name, "Cc Cthree", "nearest first") eq(res.near[2] and res.near[2].d.name, "Bb Btwo", "then the next")
	ok(res.near[1] and res.near[1].yards >= 300 and res.near[1].yards <= 500, "her yards: " .. tostring(res.near[1] and res.near[1].yards))
	eq(W.DriverList.AtFlightMaster(77), nil, "a Horde flight master: nothing for an Alliance rider")
	eq(W.DriverList.AtFlightMaster(123456), nil, "no such flight master")
	-- the lookup sends nothing
	local before = #w:messages()
	W.DriverList.AtFlightMaster(28)
	eq(#w:messages(), before, "nothing sent")
	T.clean(w)
end)

local SIDES = dofile(T.dir .. "/lib/place_sides.lua") -- (typed from the game's facts, not read from the addon's lists)

test("flight places: every town and city of 2.6.5 is for the faction the game gives it", function()
	local wH, h = rider("Horde")
	local wA, a = rider("Alliance")
	eq(h.W.Faction(), "H", "the Horde character")
	eq(a.W.Faction(), "A", "the Alliance character")
	local seen = 0
	for i = 1, h.W.PLACES_WIRE_MAX do
		local p = h.W.PLACES[i]
		if p.kind == "town" or p.kind == "city" then
			local side = SIDES[p.name]
			ok(side, p.name .. " is not in tests/lib/place_sides.lua")
			if side then
				eq(h.W.PlaceUsable(p.name), side ~= "A", p.name .. " for a Horde character")
				eq(a.W.PlaceUsable(p.name), side ~= "H", p.name .. " for an Alliance character")
				seen = seen + 1
			end
		end
	end
	local typed = 0
	for _ in pairs(SIDES) do typed = typed + 1 end
	eq(seen, typed, "every town in the table is one of the 79 places")
	T.clean(wH) T.clean(wA)
end)

-- a spot in Ashenvale's own words, so many yards east of a flight master
local function ashenvale(W, id, dx)
	local s = nodeSpot(W, id, dx)
	s.zone = "Ashenvale"
	return s
end

-- the drivers' positions need the flight table before any client exists
local function table270()
	local w, r = rider("Alliance")
	local W = r.W
	T.clean(w)
	return W
end

local function driverAt(w, name, spot, price)
	local d = T.driver(w, name, { spot = spot, faction = "Alliance", version = "2.7.0", netOnly = true })
	T.settle(w)
	T.goOnline(d, { price = price })
	return d
end

test("flight places: at a flight master, a driver over my price cap, one I hid and myself are not listed", function()
	local N = table270()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", spot = "Stormwind", version = "2.7.0" })
	T.settle(w)
	-- all of them 800 yards from Astranaar's flight master: near it, not in the town
	driverAt(w, "Bea Jones", ashenvale(N, 28, 800), 5000)
	driverAt(w, "Cal Brown", ashenvale(N, 28, 700), 90000)
	driverAt(w, "Ana Smith", ashenvale(N, 28, 600), 5000)
	w:advance(30)
	local W = r.W
	local function near(cap)
		local res = W.DriverList.AtFlightMaster(28, cap)
		ok(res, "a list")
		local names = {}
		for _, d in ipairs(res.at) do names[#names + 1] = d.name end
		for _, e in ipairs(res.near) do names[#names + 1] = e.d.name end
		table.sort(names)
		return table.concat(names, ", ")
	end
	eq(near(), "Ana Smith, Bea Jones, Cal Brown", "all three are heard and near")
	eq(near(10000), "Ana Smith, Bea Jones", "the one over the price cap is not listed")
	W.HideDriver(W.Key("Ana Smith"))
	eq(near(10000), "Bea Jones", "the one I hid is not listed")
	T.clean(w)
end)

test("flight places: my own driver character is not listed to me at a flight master", function()
	local N = table270()
	local w = T.newWorld()
	local me = driverAt(w, "Ana Smith", ashenvale(N, 28, 600), 5000)
	local other = driverAt(w, "Bea Jones", ashenvale(N, 28, 700), 5000)
	w:advance(30)
	local res = me.W.DriverList.AtFlightMaster(28)
	ok(res, "a list")
	eq(#res.at, 0, "nobody in the town")
	eq(#res.near, 1, "one driver near: not myself")
	eq(res.near[1] and res.near[1].d.name, other.player.name, "the other one")
	T.clean(w)
end)

test("flight places: a flight master two places claim keeps the first name", function()
	local w, r = rider("Alliance")
	local W = r.W
	eq(W.Explore.PlaceOf(27), "Darnassus", "Rut'theran's flight master is shown under the city")
	eq(W.FlightMasterPlace(27).name, "Rut'theran Village", "and is a town of its own too")
	T.clean(w)
end)
