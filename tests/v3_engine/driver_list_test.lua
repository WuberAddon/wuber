-- tests/v3_engine/driver_list_test.lua: the driver list's engine part (from the unfinished 2.9.x list): W.DriverList.PlaceGroups, the
-- drivers of a list gathered by place for a long list, and W.DriversSorted asking about VIG once a driver. No screen uses the groups yet.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	return w, r.W
end

local function driver(key, dest, state, price, more)
	local d = { key = key, name = key:gsub("^%l", string.upper), dest = dest, state = state, price = price, team = 3 }
	for k, v in pairs(more or {}) do d[k] = v end
	return d
end

local function places(groups)
	local out = {}
	for i, g in ipairs(groups) do out[i] = g.place end
	return table.concat(out, ", ")
end

test("v3 engine: place groups: somebody open first, then WUBER HOUR, more open drivers, the lower fare, the name", function()
	local w, W = world()
	local groups = W.DriverList.PlaceGroups({
		driver("shut one", "Everlook", "paused", 5000, { wuberHour = true }),
		driver("shut two", "Everlook", "busy", 5000),
		driver("under one", "Undercity", "open", 6000),
		driver("booty one", "Booty Bay", "open", 6000),
		driver("kar one", "Kargath", "open", 5500),
		driver("rat one", "Ratchet", "open", 9000), driver("rat two", "Ratchet", "open", 9500), driver("rat three", "Ratchet", "busy", 5000),
		driver("gad one", "Gadgetzan", "open", 6700, { wuberHour = true }),
	})
	eq(places(groups), "Gadgetzan, Ratchet, Kargath, Booty Bay, Undercity, Everlook", "the order")
	local by = {}
	for _, g in ipairs(groups) do by[g.place] = g end
	eq(by.Ratchet.count, 3, "every driver of the place is counted")
	eq(by.Ratchet.openCount, 2, "the open ones too")
	eq(by.Ratchet.minPrice, 9000, "the lowest fare of the open drivers, never a busy one's")
	eq(by.Gadgetzan.wuberHour, true, "an open driver in WUBER HOUR marks the place")
	eq(by.Everlook.wuberHour, false, "a paused one does not")
	eq(by.Everlook.openCount, 0, "nobody open there")
	eq(by.Everlook.minPrice, 5000, "the fare they asked")
	T.clean(w)
end)

test("v3 engine: place groups keep every driver: another spelling of a place, a place nobody knows, none at all", function()
	local w, W = world()
	local list = { driver("a one", "Orgrimmar", "open", 5000), driver("b two", "orgrimmar", "open", 6000), driver("c three", "My Garden", "open", 7000),
		driver("d four", nil, "open", 8000), driver("e five", "", "paused", 8000) }
	local groups = W.DriverList.PlaceGroups(list)
	local n, seen = 0, {}
	for _, g in ipairs(groups) do
		eq(#g.drivers, g.count, g.place .. ": as many as it counts")
		for _, d in ipairs(g.drivers) do n, seen[d] = n + 1, true end
	end
	eq(n, #list, "nobody dropped, nobody twice")
	for _, d in ipairs(list) do ok(seen[d], d.name .. " is there") end
	eq(groups[1].place, "Orgrimmar", "one place for both spellings")
	eq(groups[1].count, 2, "two drivers")
	eq(#W.DriverList.PlaceGroups({}), 0, "an empty list")
	eq(#W.DriverList.PlaceGroups(nil), 0, "no list")
	T.clean(w)
end)

test("v3 engine: place groups are places as a booking sees them: a name that only begins like a town is not that town", function()
	local w, W = world()
	eq(W.SamePlace("Everl", "Everlook"), false, "control: a booking for Everlook never asks a driver to Everl")
	local groups = W.DriverList.PlaceGroups({ driver("a one", "Everlook", "open", 6000), driver("b two", "Everl", "open", 5000) })
	eq(#groups, 2, "two places")
	for _, g in ipairs(groups) do
		for _, d in ipairs(g.drivers) do ok(W.SamePlace(d.dest, g.place), d.dest .. " is counted under " .. g.place) end
	end
	T.clean(w)
end)

test("v3 engine: a place group's fare is a driver's own fare: never made lower, and never 0 when it is not known", function()
	local w, W = world()
	local groups = W.DriverList.PlaceGroups({ driver("dear one", "Ratchet", "open", 100000, { wuberHour = true }) })
	eq(groups[1].minPrice, 100000, "what she asks, though WUBER HOUR is 67s at most: a click would ask her for that")
	groups = W.DriverList.PlaceGroups({ driver("a one", "Ratchet", "open", nil), driver("b two", "Ratchet", "open", 8000), driver("c three", "Everlook", "open", nil) })
	eq(groups[1].minPrice, 8000, "the fare that is known")
	eq(groups[2].place, "Everlook", "the place with no known fare after it")
	eq(groups[2].minPrice, nil, "and no number for it")
	T.clean(w)
end)

test("v3 engine: a place group names the driver who comes first in the order \"best\", with the usual time if it is known", function()
	local w, W = world()
	local g = W.DriverList.PlaceGroups({ driver("slow one", "Ratchet", "open", 5000, { avgSummon = 90 }), driver("quick two", "Ratchet", "open", 9000, { avgSummon = 30 }),
		driver("busy three", "Ratchet", "busy", 5000, { avgSummon = 5 }) })[1]
	eq(g.fastest.key, "quick two", "the quicker open one")
	eq(g.fastestSec, 30, "the usual seconds")
	g = W.DriverList.PlaceGroups({ driver("paused one", "Ratchet", "paused", 5000) })[1]
	eq(g.fastest.key, "paused one", "nobody open: the first of the list")
	eq(g.fastestSec, nil, "no time known")
	T.clean(w)
end)

test("v3 engine: a place group of the screens' own rows (UI.Drivers) names the driver a booking asks first, and that driver's time", function()
	local w, W = world()
	W.drivers = {
		["ann waits"] = driver("ann waits", "Ratchet", "open", 5000, { ahead = 1, avgSummon = 20 }),
		["bea free"] = driver("bea free", "Ratchet", "open", 5000, { ahead = 0, avgSummon = 90 }),
	}
	eq(W.DriverList.OpenFor("Ratchet")[1].key, "bea free", "control: a booking asks the one with nobody waiting")
	local rows = W.UI.Drivers()
	eq(#rows, 2, "control: two rows")
	local g = W.DriverList.PlaceGroups(rows)[1]
	eq(g.fastest.key, "bea free", "so does the group of the rows")
	eq(g.fastestSec, 90, "with her time")
	ok(g.fastest == rows[1] or g.fastest == rows[2], "what it names is the row it was given")
	T.clean(w)
end)

test("v3 engine: place groups say the same of the screens' rows as of the drivers behind them", function()
	local w, W = world()
	local x = 7
	local function roll(n) x = (x * 16807) % 2147483647 return x % n end
	local spots, states = { "Ratchet", "Everlook", "Gadgetzan" }, { "open", "open", "busy", "paused" }
	local compared = 0
	for round = 1, 8 do
		W.drivers = {}
		for i = 1, 30 do
			local key = ("drv %02d"):format(i)
			W.drivers[key] = driver(key, spots[roll(3) + 1], states[roll(4) + 1], roll(6) > 0 and 5000 + roll(3) * 500 or nil, { ahead = roll(3), queue = roll(2),
				team = roll(3) + 1, avgSummon = roll(3) > 0 and 20 + roll(4) * 10 or nil, rank = roll(4) * 5, wuberHour = roll(8) == 0 or nil, creator = roll(12) == 0 or nil })
		end
		local a, b = W.DriverList.PlaceGroups(W.DriversSorted()), W.DriverList.PlaceGroups(W.UI.Drivers())
		eq(places(b), places(a), "round " .. round .. ": the same places in the same order")
		for i, g in ipairs(a) do
			local at = "round " .. round .. ", " .. g.place .. ": "
			for _, f in ipairs({ "count", "openCount", "minPrice", "wuberHour" }) do eq(b[i][f], g[f], at .. f) end
			if g.openCount > 0 then -- (nobody open: the first of the list given, and the two lists have an order of their own)
				compared = compared + 1
				eq(b[i].fastest.key, g.fastest.key, at .. "the first driver")
				eq(b[i].fastestSec, g.fastestSec, at .. "that driver's time")
			end
		end
	end
	ok(compared > 15, "control: groups with somebody open (" .. compared .. ")")
	T.clean(w)
end)

test("v3 engine: an entry that is no driver is passed over: the others keep their places", function()
	local w, W = world()
	local groups = W.DriverList.PlaceGroups({ driver("a one", "Ratchet", "open", 5000), false, "junk", driver("b two", "Everlook", "open", 6000) })
	eq(places(groups), "Ratchet, Everlook", "both places")
	eq(groups[1].count + groups[2].count, 2, "both drivers")
	T.clean(w)
end)

-- The order W.DriversSorted has always had, written out here: VIG, an open driver in WUBER HOUR, the fare, WUBER HOUR, the founder, name, key.
local function reference(isVig)
	return function(a, b)
		local va, vb = isVig(a.key), isVig(b.key)
		if va ~= vb then return va end
		local woa, wob = (a.wuberHour == true and a.state == "open"), (b.wuberHour == true and b.state == "open")
		if woa ~= wob then return woa end
		if a.price ~= b.price then return a.price < b.price end
		local wa, wb = a.wuberHour == true, b.wuberHour == true
		if wa ~= wb then return wa end
		local ca, cb = a.creator == true, b.creator == true
		if ca ~= cb then return ca end
		if a.name:lower() ~= b.name:lower() then return a.name:lower() < b.name:lower() end
		return a.key < b.key
	end
end

test("v3 engine: W.DriversSorted has the order it had, with VIG drivers and without, and asks about VIG once a driver", function()
	local w, W = world()
	local vig, calls = {}, 0
	W.IsVig = function(key) calls = calls + 1 return vig[key] == true end
	local x = 11
	local function roll(n) x = (x * 16807) % 2147483647 return x % n end
	for round = 1, 6 do
		local want = {}
		W.drivers, vig = {}, {}
		for i = 1, 40 do
			local key = ("drv %02d"):format(i)
			local d = driver(key, "Ratchet", roll(3) == 0 and "busy" or "open", 5000 + roll(4) * 500, { wuberHour = roll(4) == 0 or nil, creator = roll(9) == 0 or nil })
			d.name = ("Lock %d"):format(roll(12))
			W.drivers[key], want[i] = d, d
			if round > 1 and roll(5) == 0 then vig[key] = true end
		end
		table.sort(want, reference(function(key) return vig[key] == true end))
		calls = 0
		local got = W.DriversSorted()
		eq(calls, 40, "one question a driver")
		eq(#got, 40, "all of them")
		for i = 1, 40 do eq(got[i].key, want[i].key, "round " .. round .. ", place " .. i) end
	end
	T.clean(w)
end)
