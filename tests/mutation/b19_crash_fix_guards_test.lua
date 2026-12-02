-- Mutation run guards for the W.Stats crash fix (#320): saved lifetime totals cut short (no drivers or places table)
-- are counted again from the saved trips at login; whole totals are kept as they are.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function login(saved)
	local w = T.newWorld()
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", saved = { Wuber = saved }, simple = true, allowMissing = true })
	w:advance(20)
	return w, c
end

local function trips()
	return {
		{ at = 1762000000, driver = "Driverone", driverKey = "driverone", dest = "Ratchet", price = 5000, stars = 5 },
		{ at = 1762100000, driver = "Driverone", driverKey = "driverone", dest = "Undercity", price = 7000, stars = 5 },
	}
end

local function stats(w, c)
	eq(#w.errors, 0, "no Lua error at login (" .. tostring(w.errors[1]) .. ")")
	local okc, s = pcall(c.W.Stats)
	ok(okc, "W.Stats does not raise (" .. tostring(s) .. ")")
	return okc and s or {}
end

-- guards Wuber/Core/Base.lua:427 (and->or: a drivers table alone counts as whole totals)
-- guards Wuber/Core/Base.lua:460 (first load: cut-short totals are counted again)
test("mutation b19 crashfix first load with drivers but no places table counts again from the trips", function()
	local w, c = login({ totals = { paidOnly = true, rides = 9, drivers = {} }, rides = trips() })
	local s = stats(w, c)
	eq(s.rides, 2, "both saved trips counted")
	eq(s.places, 2, "two distinct places")
	eq(s.favouriteDriver, "Driverone", "favourite driver found")
	T.clean(w)
end)

-- guards Wuber/Core/Base.lua:427 (drivers check dropped: places table alone counts as whole totals)
-- guards Wuber/Core/Base.lua:462 (later load: cut-short totals are counted again)
test("mutation b19 crashfix later load with places but no drivers table counts again from the trips", function()
	local w, c = login({ progressReady = true, totals = { paidOnly = true, rides = 9, places = {} }, rides = trips() })
	local s = stats(w, c)
	eq(s.rides, 2, "both saved trips counted")
	eq(s.favouriteDriver, "Driverone", "favourite driver found")
	T.clean(w)
end)

-- guards Wuber/Core/Base.lua:427 (type check on places: a number is not a places table)
test("mutation b19 crashfix a places value that is a number is counted again", function()
	local w, c = login({ progressReady = true, totals = { paidOnly = true, rides = 9, drivers = {}, places = 5 }, rides = trips() })
	local s = stats(w, c)
	eq(s.rides, 2, "both saved trips counted")
	eq(s.places, 2, "two distinct places")
	T.clean(w)
end)

-- guards Wuber/Core/Base.lua:427 (totalsUsable always false: whole totals would be thrown away)
-- guards Wuber/Core/Base.lua:460 and 462 (whole paid-only totals are kept, not counted again)
for _, ready in ipairs({ false, true }) do
	test("mutation b19 crashfix whole paid-only totals are kept (progressReady " .. tostring(ready) .. ")", function()
		local whole = { paidOnly = true, rides = 40, spent = 400000, saved = 0, savedValue = 0, placeCount = 7,
			drivers = { driverone = { name = "Driverone", n = 40 } }, places = {} }
		local w, c = login({ progressReady = ready or nil, totals = whole, rides = trips() })
		local s = stats(w, c)
		eq(s.rides, 40, "lifetime rides kept")
		eq(s.places, 7, "lifetime places kept")
		eq(s.favouriteCount, 40, "driver count kept")
		T.clean(w)
	end)
end
