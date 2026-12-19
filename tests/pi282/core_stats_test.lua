local T = ...
local test, eq = T.test, T.eq

test("pi282 Core.Stats: AddTrip preserves pre-2.6.0 bestStreak from saved rides", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local base = 1700049600
	local day5 = r.W.DayInfo(base + 5 * 86400)
	r.env.WuberDB.rides = {
		{ at = base, driver = "Anita Lift", driverKey = "anita lift", dest = "Ratchet", price = 500 },
		{ at = base + 86400, driver = "Anita Lift", driverKey = "anita lift", dest = "Ratchet", price = 500 },
		{ at = base + 2 * 86400, driver = "Anita Lift", driverKey = "anita lift", dest = "Ratchet", price = 500 },
		{ at = base + 5 * 86400, driver = "Anita Lift", driverKey = "anita lift", dest = "Ratchet", price = 500 },
	}
	r.env.WuberDB.totals = {
		paidOnly = true, rides = 4, spent = 2000, saved = 0, savedValue = 0,
		places = { ratchet = true }, placeCount = 1, drivers = {},
		lastDay = day5, streak = 1,
	}
	eq(r.W.Stats().bestStreak, 3, "pre-2.6.0 bestStreak is read from saved rides")
	r.W.AddTrip({ at = base + 7 * 86400, driver = "Anita Lift", driverKey = "anita lift", dest = "Ratchet", price = 500 })
	eq(r.W.Stats().bestStreak, 3, "new trip does not erase historical bestStreak")
	T.clean(w)
end)
