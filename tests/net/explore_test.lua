-- Tests of Net.Explore. Loaded by tests/run.lua with its helper table T.
-- Who can take a rider to a flight master they don't have yet, and the honest floor under the ride there.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function world(faction)
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = faction == "Alliance" and "Stormwind" or "Thunder Bluff", faction = faction })
	T.settle(w)
	return w, r, r.W
end

local function node(W, name, side)
	for id, n in pairs(W.TAXI.nodes) do
		if n[1] == name and n[5]:find(side, 1, true) then return id end
	end
	error("no node " .. name)
end

local function driver(W, key, dest, extra)
	local d = { key = key, name = key, short = key, addr = key, dest = dest, state = "open", price = 20000, heard = W.Now() }
	for k, v in pairs(extra or {}) do d[k] = v end
	W.drivers[key] = d
	return d
end

local function only(W, list)
	W.DriverList.OpenFor = function(place)
		local out = {}
		for _, d in ipairs(list) do if d.dest == place then out[#out + 1] = d end end
		return out
	end
	W.DriverList.Sorted = function(_, filter)
		local out = {}
		for _, d in ipairs(list) do if filter(d) then out[#out + 1] = d end end
		return out
	end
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
	only(W, {})
	eq(W.Explore.For(id).tier, 3)
	only(W, { driver(W, "Zappi", "Crossroads") })
	local e = W.Explore.For(id)
	eq(e.tier, 1)
	eq(e.drivers[1].byPlace, true)
	eq(e.drivers[1].d.key, "Zappi")
	T.clean(w)
end)

test("net.explore: the flight masters whose town is filed under another name (Rut'theran, Moonglade)", function()
	local w, r, W = world("Alliance")
	local ruttheran = node(W, "Rut'theran Village", "A")
	eq(W.Explore.PlaceOf(ruttheran), "Darnassus")
	eq(W.Explore.PlaceOf(node(W, "Moonglade", "A")), "Nighthaven")
	only(W, { driver(W, "Zappi", "Darnassus") })
	local e = W.Explore.For(ruttheran)
	eq(e.tier, 1)
	eq(e.drivers[1].byPlace, true)
	only(W, { driver(W, "Velka", "Rut'theran Village") })
	e = W.Explore.For(ruttheran)
	eq(e.tier, 1, "a driver to the town of the flight master itself")
	eq(e.drivers[1].byPlace, true)
	T.clean(w)
end)

test("net.explore: a driver near the flight master is tier 2 with the yards; a far one is nobody", function()
	local w, r, W = world()
	local id = node(W, "Freewind Post", "H")
	local n = W.TAXI.nodes[id]
	local function at(yards)
		W.WorldPos = function(mapID) if mapID == 9999 then return n[2], n[3] + yards, n[4] end return nil end
		only(W, { driver(W, "Velka", nil, { mapID = 9999, x = 0.5, y = 0.5 }) })
		return W.Explore.For(id)
	end
	local e = at(600)
	eq(e.tier, 2)
	eq(math.floor(e.drivers[1].yards + 0.5), 600)
	eq(at(100).tier, 1, "within 150 yards")
	eq(at(1600).tier, 3, "beyond 1,500 yards")
	T.clean(w)
end)

test("net.explore: a paused driver is nobody", function()
	local w, r, W = world()
	local id = node(W, "Crossroads", "H")
	W.drivers = {}
	local d = driver(W, "Zappi", "Ratchet", { state = "paused" })
	W.DriverList.OpenFor = function() return {} end
	W.DriverList.Sorted = function(_, filter) return filter(d) and { d } or {} end
	eq(W.Explore.For(id).tier, 3)
	T.clean(w)
end)

test("net.explore: the floor names its start, is floored, and is never under 2 minutes", function()
	local w, r, W = world()
	local id, from = node(W, "Freewind Post", "H"), node(W, "Crossroads", "H")
	local n, m = W.TAXI.nodes[id], W.TAXI.nodes[from]
	local yards = math.sqrt((n[3] - m[3]) ^ 2 + (n[4] - m[4]) ^ 2)
	W.MyPosition = function() return nil end
	eq(W.Explore.Floor(id), nil, "no flight path here: nothing to ride from")
	W.FlightKnown.Is = function(k) return k == from end
	local minutes, name = W.Explore.Floor(id)
	eq(minutes, math.floor(yards / 14 / 60))
	eq(name, "Crossroads")
	n[3], n[4] = m[3] + 14 * 119, m[4]
	eq(W.Explore.Floor(id), nil, "under two minutes")
	n[3] = m[3] + 14 * 121
	eq((W.Explore.Floor(id)), 2)
	-- standing nearer than any flight path: "at least" from one would not be true
	W.MyPosition = function() return 1, 0.5, 0.5 end
	W.WorldPos = function() return n[2], n[3] + 10, n[4] end
	eq(W.Explore.Floor(id), nil)
	T.clean(w)
end)

test("net.explore: nothing is sent", function()
	local w, r, W = world()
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
