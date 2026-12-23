-- Tests of 2.7.6 "offers where they were missing": W.PlaceAt knows the 2.7.0 towns, the three crossings the dock card lacked,
-- RestedXP's travel steps, and a far place in the player's own zone. Real arrows' events and the real cards throughout.
local T = ...
local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))() -- (3.0.0) all the words of the card, top to bottom, the fare last
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- Bounds of the new towns' zone maps in the WoW Forever client (UiMapAssignment, build 1.60.1):
-- continent, world x from, to, world y from, to
local ZONE = {
	[1413] = { 1, -5143.75, 1612.5, -7510.417, 2622.917 }, [1417] = { 0, -2533.333, -133.333, -4466.667, -866.667 },
	[1419] = { 0, -12800, -10566.667, -4591.667, -1241.667 }, [1421] = { 0, -1133.333, 1666.667, -750, 3450 },
	[1422] = { 0, 500, 3366.667, -3883.333, 416.667 }, [1425] = { 0, -1100, 1466.667, -5425, -1575 },
	[1428] = { 0, -8983.333, -7031.25, -3195.833, -266.667 }, [1431] = { 0, -11516.667, -9716.667, -1866.667, 833.333 },
	[1432] = { 0, -6327.083, -4487.5, -4752.083, -1993.75 }, [1433] = { 0, -10022.917, -8575, -3852.083, -1681.25 },
	[1436] = { 0, -11733.333, -9400, -483.333, 3016.667 }, [1438] = { 1, 8437.5, 11831.25, -1277.083, 3814.583 },
	[1440] = { 1, 829.167, 4672.917, -4066.667, 1700 }, [1442] = { 1, -339.583, 2916.667, -1637.5, 3245.833 },
	[1443] = { 1, -2545.833, 452.083, -262.5, 4233.333 }, [1444] = { 1, -7000, -2366.667, -1508.333, 5441.667 },
	[1447] = { 1, 1960.417, 5341.667, -8347.917, -3277.083 }, [1448] = { 1, 3300, 7133.333, -4108.333, 1641.667 },
	[2482] = { 1, 3989.583, 6304.167, -4395.833, -922.917 }, [2548] = { 0, -9700, -6466.667, -6741.667, -1891.667 },
}

-- the fake game has no map for some zones: lend it these for one test, and take them back whatever happens
local function withMaps(maps, fn)
	local was = {}
	for id, m in pairs(maps) do was[id] = H.MAPS[id] or false H.MAPS[id] = m end
	local good, err = pcall(fn)
	for id in pairs(maps) do H.MAPS[id] = was[id] or nil end
	if not good then error(err, 0) end
end

local function stand(r, mapID, x, y, subzone, zone)
	local p = r.player
	p.mapID, p.x, p.y, p.subzone, p.zone = mapID, x, y, subzone or "", zone or ""
end

local function openDriver(r, dest, state)
	r.W.drivers = { ["mia runner"] = { name = "Mia Runner", addr = "Mia Runner", key = "mia runner", dest = dest, price = 5000,
		state = state or "open", team = 3, service = "Mia's Rides", heard = r.env.GetTime() } }
end

local function newTowns(W)
	local out = {}
	for _, p in ipairs(W.PLACES) do if p.since == "2.7.0" then out[#out + 1] = p end end
	return out
end

---------------------------------------------------------------------------
-- The towns
---------------------------------------------------------------------------

test("offers_missing: every 2.7.0 town's spot is its flight master's on its own zone map", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local towns, without = newTowns(r.W), {}
	eq(#towns, 27, "27 towns came in 2.7.0")
	for _, p in ipairs(towns) do
		if not p.at then
			without[#without + 1] = p.name
		else
			local z = ZONE[p.at[1]]
			ok(z ~= nil, p.name .. ": a zone map this test knows")
			local near = math.huge
			for _, id in ipairs(p.taxi) do
				local n = r.W.TAXI.nodes[id]
				eq(n[2], z[1], p.name .. ": the flight master's continent")
				local wx, wy = z[3] - p.at[3] * (z[3] - z[2]), z[5] - p.at[2] * (z[5] - z[4])
				near = math.min(near, math.sqrt((wx - n[3]) ^ 2 + (wy - n[4]) ^ 2))
			end
			ok(near < 100, p.name .. ": " .. near .. " yards from its flight master")
		end
		eq(p.mapID, nil, p.name .. ": still no map pin")
	end
	eq(table.concat(without, ","), "Tidegear Coast", "only the town whose zone map is not known has no spot")
	T.clean(w)
end)

test("offers_missing: W.PlaceAt finds a new town by the old distance, its own side only, and never takes an old town's spot", function()
	for _, side in ipairs({ "H", "A" }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = side == "H" and "Orgrimmar" or "Stormwind", faction = side == "H" and "Horde" or "Alliance" })
		T.settle(w)
		local W, seen = r.W, 0
		for _, p in ipairs(newTowns(W)) do
			if p.at then
				seen = seen + 1
				local mine = p.side == nil or p.side == side
				local got = W.PlaceAt(p.at[1], p.at[2], p.at[3])
				eq(got and got.name, mine and p.name or nil, side .. " at " .. p.name)
				eq(W.PlaceAt(p.at[1], p.at[2], p.at[3], true), nil, p.name .. ": not for a beacon's or a driver's own spot")
				local far = W.PlaceAt(p.at[1], p.at[2], p.at[3] > 0.5 and p.at[3] - 0.081 or p.at[3] + 0.081)
				ok(far ~= p, p.name .. ": not from farther than the other towns' distance")
			end
		end
		eq(seen, 26, "26 towns checked")
		for _, p in ipairs(W.PLACES) do
			if not p.since and p.mapID and p.kind ~= "zone" then eq(W.PlaceAt(p.mapID, p.x, p.y), p, p.name .. " is still itself") end
		end
		eq(W.ValidDest("nonsense", 1440, 0.345, 0.480), "Unknown", "a heard beacon is named as before")
		T.clean(w)
	end
end)

test("offers_missing: Tidegear Coast is known by its flight master's world position, to the Alliance only", function()
	for _, c in ipairs({ { "Alliance", "Stormwind", "Tidegear Coast" }, { "Horde", "Orgrimmar" } }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = c[2], faction = c[1] })
		T.settle(w)
		local wx, wy = -4375.7, 864.8
		r.W.WorldPos = function() return 0, wx, wy end
		local p = r.W.PlaceAt(1426, 0.19, 0.152)
		eq(p and p.name, c[3], c[1])
		wx = wx + 260
		eq(r.W.PlaceAt(1426, 0.19, 0.152), nil, c[1] .. ": not from 260 yards")
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- The docks
---------------------------------------------------------------------------

local DARKSHORE = { [1439] = { "Darkshore", 3, 1414, { 3500, 1100, 1000, 1400 } } }
local DOCKS = {
	{ "H", 1420, 0.6178, 0.5918, "Grom'gol", "Skip the zeppelin? Mia summons to Grom'gol · 50s" },
	{ "H", 1434, 0.3154, 0.2936, "Undercity", "Skip the zeppelin? Mia summons to Undercity · 50s" },
	{ "A", 1439, 0.3331, 0.3982, "Rut'theran Village", "Skip the boat? Mia summons to Rut'theran Village · 50s" },
	{ "A", 1438, 0.5479, 0.9717, "Auberdine", "Skip the boat? Mia summons to Auberdine · 50s" },
	{ "A", 1444, 0.4313, 0.4276, "Feathermoon Stronghold", "Skip the boat? Mia summons to Feathermoon Stronghold · 50s" },
}

local function dockCard(side, d, state, dx)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = side == "H" and "Orgrimmar" or "Stormwind", faction = side == "H" and "Horde" or "Alliance", screenW = 1365, screenH = 768 })
	T.settle(w)
	openDriver(r, d[5], state)
	stand(r, d[2], d[3] + (dx or 0), d[4], "Dock", "Zone")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = r.W.Mod("UI.Bird").Card()
	local text = c and H.visible(c) and said(c) or nil
	T.clean(w)
	return text
end

test("offers_missing: the dock card comes at the new docks, for the side whose boat it is, with an open driver only", function()
	withMaps(DARKSHORE, function()
		for _, d in ipairs(DOCKS) do
			eq(dockCard(d[1], d), d[6], d[5] .. ": the card")
			eq(dockCard(d[1] == "H" and "A" or "H", d), nil, d[5] .. ": not the other side")
			eq(dockCard(d[1], d, "closed"), nil, d[5] .. ": not a closed driver")
			eq(dockCard(d[1], d, "open", 0.1), nil, d[5] .. ": not away from the dock")
		end
		-- Feathermoon's own dock: nobody can drive to the Forgotten Coast, and a driver at Feathermoon is where the player stands
		eq(dockCard("A", { "A", 1444, 0.3101, 0.3951, "Feathermoon Stronghold" }), nil, "never a ride to where the player stands")
	end)
end)

---------------------------------------------------------------------------
-- RestedXP's travel steps
---------------------------------------------------------------------------

local ORG = { zone = 1454, x = 45, y = 64 } -- Orgrimmar's flight master: where a travel step's arrow points

-- A rider in Orgrimmar with RestedXP's arrow; returns step(elements, arrow, secs) -> the Next stop card's text or nil
local function rxp(opts)
	opts = opts or {}
	local arrow = { shown = false }
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = opts.spot or "Orgrimmar", faction = opts.faction or "Horde", screenW = 1365, screenH = 768, prepare = function(env)
		local orig = env.C_AddOns.IsAddOnLoaded
		local loaded = function(n) if n == "RXPGuides" then return true, true end return orig(n) end
		env.C_AddOns.IsAddOnLoaded, env.IsAddOnLoaded = loaded, loaded
		env.RXPG_ARROW = { IsShown = function() return arrow.shown end }
	end })
	w:advance(15)
	if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
	local function hear(secs)
		for _ = 1, secs / 10 do
			w:advance(10)
			for _, d in pairs(r.W.drivers) do d.heard = r.env.GetTime() end
			r.W.Fire("DRIVERS")
		end
		w:advance(6)
	end
	openDriver(r, opts.dest, opts.state)
	hear(30)
	return function(elements, at)
		at = at or ORG
		table.insert(elements, 1, { tag = "goto" })
		arrow.shown = true
		r.env.RXPG_ARROW.element = { arrow = true, zone = at.zone, x = at.x, y = at.y, step = { active = true, elements = elements } }
		hear(30)
		local c = r.W.Mod("UI.Bird").NextStopCard()
		return c and H.visible(c) and said(c) or nil
	end, w, r
end

local function once(opts, elements, at, want, why)
	local step, w, r = rxp(opts)
	if opts.before then opts.before(r) end
	eq(step(elements, at), want, why)
	T.clean(w)
end

local EVERLOOK = "Next stop Everlook? Mia · 30 sec · 50s"

test("offers_missing: a RestedXP zone step offers the zone's one town, never where its arrow points", function()
	once({ dest = "Everlook" }, { { tag = "zone", map = 1452 } }, nil, EVERLOOK, "travel to Winterspring")
	once({ dest = "Bloodvenom Post" }, { { tag = "zone", map = 1448 } }, nil, "Next stop Bloodvenom Post? Mia · 30 sec · 50s", "a 2.7.0 town")
	once({ dest = "Undercity" }, { { tag = "zone", map = 1458 } }, nil, "Next stop Undercity? Mia · 30 sec · 50s", "a city's own map")
	once({ dest = "Crossroads" }, { { tag = "zone", map = 1413 } }, nil, nil, "the Barrens have several Horde towns: the goal is not known")
	once({ dest = "Talonbranch Glade" }, { { tag = "zone", map = 1448 } }, nil, nil, "the other side's town")
	once({ dest = "Everlook", state = "closed" }, { { tag = "zone", map = 1452 } }, nil, nil, "a closed driver")
	once({ dest = "Everlook" }, { { tag = "zone" } }, nil, nil, "no zone number")
	-- the arrow at the flight master the trip leaves from, with a driver there
	once({ dest = "Crossroads", spot = "Durotar" }, { { tag = "zone", map = 1452 } }, { zone = 1413, x = 51.7, y = 30 }, nil, "never the departure")
	-- already in that zone
	once({ dest = "Everlook", before = function(r) stand(r, 1452, 0.1, 0.9, "", "Winterspring") end }, { { tag = "zone", map = 1452 } }, nil, nil, "already in the zone")
end)

test("offers_missing: a RestedXP fly step offers only when the one zone it ends in is on the step", function()
	once({ dest = "Everlook" }, { { tag = "fly" }, { tag = "zoneskip", map = { 1452 } } }, nil, EVERLOOK, "fly, skipped in Winterspring")
	once({ dest = "Everlook" }, { { tag = "fly" } }, nil, nil, "only the arrow at the flight master")
	once({ dest = "Everlook" }, { { tag = "fly" }, { tag = "zoneskip", map = { 1452, 1448 } } }, nil, nil, "two zones")
	once({ dest = "Everlook" }, { { tag = "fly" }, { tag = "zoneskip", map = { 1452 }, reverse = true } }, nil, nil, "skipped outside the zone says where it starts")
	once({ dest = "Everlook" }, { { tag = "fly" }, { tag = "zoneskip", map = { 1452, "Winterspring" } } }, nil, nil, "a zone that could not be read")
	once({ dest = "Everlook" }, { { tag = "zoneskip", map = { 1452 } } }, nil, nil, "a skip rule alone is no trip")
	once({ dest = "Crossroads", spot = "Durotar" }, { { tag = "fly" } }, { zone = 1413, x = 51.7, y = 30 }, nil, "never the flight master you leave from")
end)

test("offers_missing: a RestedXP hearthstone step offers home only while the hearthstone is not ready; a death skip never", function()
	local function bound(left)
		return function(r)
			r.env.GetBindLocation = function() return "Everlook" end
			local s = r.env.GetTime()
			r.env.GetItemCooldown = function() if left <= 0 then return 0, 0, 1 end return s, left + 30, 1 end
		end
	end
	once({ dest = "Everlook", before = bound(1800) }, { { tag = "hs" } }, nil, EVERLOOK, "30 minutes left")
	once({ dest = "Everlook", before = bound(0) }, { { tag = "hs" } }, nil, nil, "ready: the hearthstone is free")
	once({ dest = "Everlook", before = bound(60) }, { { tag = "hs" } }, nil, nil, "ready in a minute")
	once({ dest = "Gadgetzan", before = bound(1800) }, { { tag = "hs" } }, nil, nil, "a driver somewhere else")
	once({ dest = "Everlook" }, { { tag = "deathskip" }, { tag = "zoneskip", map = { 1452 } } }, nil, nil, "death skip")
end)

---------------------------------------------------------------------------
-- A far place in the player's own zone
---------------------------------------------------------------------------

-- a guide's step (Polestar) at x, y in the player's own zone (2.9.5: the player's own pin brings no card, a guide's step does)
local function stepCard(x, y, dest, px, py, state)
	local target, changed
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Crossroads", faction = "Horde", screenW = 1365, screenH = 768, prepare = function(env)
		local orig = env.C_AddOns.IsAddOnLoaded
		local loaded = function(n) if n == "Polestar" then return true, true end return orig(n) end
		env.C_AddOns.IsAddOnLoaded, env.IsAddOnLoaded = loaded, loaded
		env.Polestar = { API = { version = 1 }, Nav = { API = { version = 1, minor = 1, Target = function() return target end } },
			On = function(ev, fn) if ev == "STEP_CHANGED" then changed = fn end end }
	end })
	w:advance(15)
	if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
	stand(r, 1413, px, py, "", "The Barrens")
	w:advance(30)
	openDriver(r, dest, state)
	local saved = r.W.TravelSaved(dest)
	target = { map = 1413, x = x, y = y, kind = "quest", next = {} }
	changed()
	w:advance(6)
	local c = r.W.Mod("UI.Bird").NextStopCard()
	local text = c and H.visible(c) and said(c) or nil
	T.clean(w)
	return text, saved
end

test("offers_missing: a guide's step in the player's own zone gives the card when the summon saves two minutes, else nothing", function()
	local text, saved = stepCard(0.490, 0.940, "Razorfen Downs", 0.517, 0.300)
	ok(saved and saved >= 120, "far: " .. tostring(saved))
	eq(text, "Next stop Razorfen Downs? Mia · 30 sec · 50s", "the far end of the Barrens")
	eq(stepCard(0.490, 0.940, "Razorfen Downs", 0.517, 0.300, "closed"), nil, "a closed driver")
	text, saved = stepCard(0.490, 0.940, "Razorfen Downs", 0.490, 0.850)
	ok(not saved or saved < 120, "near: " .. tostring(saved))
	eq(text, nil, "a short walk")
	eq((stepCard(0.490, 0.940, "Razorfen Downs", 0.495, 0.930)), nil, "already there")
end)

test("offers_missing: in the player's own zone a guide's far flag or seconds never stand in for time saved", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Crossroads", faction = "Horde", prepare = function(env)
		local orig = env.C_AddOns.IsAddOnLoaded
		local loaded = function(n) if n == "Polestar" then return true, true end return orig(n) end
		env.C_AddOns.IsAddOnLoaded, env.IsAddOnLoaded = loaded, loaded
		env.Polestar = { Nav = { API = { version = 1, minor = 1, Target = function() return { map = 1413, x = 0.49, y = 0.94, kind = "quest", next = {} } end } } }
	end })
	T.settle(w)
	stand(r, 1413, 0.490, 0.850, "", "The Barrens")
	eq(#r.W.Heading.Targets(), 0, "near: none, whatever the guide says")
	stand(r, 1413, 0.517, 0.300, "", "The Barrens")
	w:advance(11)
	eq(r.W.Heading.Targets()[1].place, "Razorfen Downs", "far: one")
	T.clean(w)
end)
