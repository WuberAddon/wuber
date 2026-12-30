-- Tests of 2.6.3 step 06b: the crossings and their docks in W.CROSSINGS (Wuber/Core/Places.lua). (3.0.0) The card "Skip the boat" /
-- "Skip the zeppelin" at a dock is gone: a driver across the water is on Ride home, and nothing comes up.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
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

test("skip_boat: at a dock with an open driver across the water nothing comes up", function()
	for _, dock in ipairs({ { "Orgrimmar", "Horde", 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar", "Undercity" },
		{ "Ratchet", "Alliance", 1413, 0.6380, 0.3875, "Ratchet", "The Barrens", "Booty Bay" } }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = dock[1], faction = dock[2], screenW = 1365, screenH = 768 })
		T.settle(w)
		local function onScreen()
			local n = 0
			for _, kid in ipairs({ r.env.UIParent:GetChildren() }) do if H.visible(kid) then n = n + 1 end end
			return n
		end
		local before = onScreen()
		addDriver(r, "mia runner", { name = "Mia Runner", dest = dock[8], price = 10000 })
		setPos(r, dock[3], dock[4], dock[5], dock[6], dock[7])
		r:fire("ZONE_CHANGED")
		r:fire("ZONE_CHANGED_INDOORS")
		for _ = 1, 12 do
			w:advance(10)
			eq(onScreen(), before, dock[6] .. ": nothing comes up")
		end
		eq(r.W.Mod("UI.Bird").Card(), nil, "no card was made")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)
