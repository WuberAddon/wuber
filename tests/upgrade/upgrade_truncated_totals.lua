-- Saved data whose lifetime totals were cut short (paidOnly set, no drivers or places table) must not crash
-- W.Stats; the totals are counted again from the saved trips. Loaded by tests/run.lua with its helper table T.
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

for _, shape in ipairs({
	{ "no drivers table", { paidOnly = true } },
	{ "no places table", { paidOnly = true, rides = 2, spent = 12000, saved = 0, savedValue = 0, placeCount = 2, drivers = {} } },
	{ "drivers is not a table", { paidOnly = true, rides = 2, drivers = 7, places = {} } },
}) do
	test("saved totals with " .. shape[1] .. " do not crash W.Stats; they are counted again from the trips", function()
		local w, c = login({ progressReady = true, totals = shape[2], rides = trips() })
		eq(#w.errors, 0, "no Lua error at login (" .. tostring(w.errors[1]) .. ")")
		local okc, s = pcall(c.W.Stats)
		ok(okc, "W.Stats does not raise (" .. tostring(s) .. ")")
		if okc then
			eq(s.rides, 2, "both saved trips counted")
			eq(s.favouriteDriver, "Driverone", "favourite driver found")
			eq(s.places, 2, "two distinct places")
		end
	end)
end
