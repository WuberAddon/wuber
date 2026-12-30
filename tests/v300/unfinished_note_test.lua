-- 3.0.0: the rider's own note "ride did not finish" is about the driver: a ride that ended because the rider was in another group, left the
-- driver's or belongs to the driver's crew writes nothing. Gold paid for a ride that never came is written whatever ended it.
local T = ...
local test, eq = T.test, T.eq
local DRIVER = "Dan Miller"

test("v300 unfinished note: a ride the rider's own group ended writes nothing", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local N, key, n = r.W.Notes, r.W.Key(DRIVER), 0
	local function ends(reason, paid)
		n = n + 1
		local x = { id = "ride" .. n, driver = DRIVER, driverKey = key, dest = "Undercity", price = 10000, state = "accepted", startedAt = r.env.GetTime() }
		r.W.ride = x
		r.W.Fire("RIDE", x)
		x.state, x.reason = "declined", reason
		if paid then x.paid, x.paidSoFar = 10000, 10000 end
		r.W.Fire("RIDE", x)
		local g = N.Get(key)
		return g and #g.facts or 0
	end
	for _, why in ipairs({ "group", "left", "helper", "crew" }) do eq(ends(why), 0, why) end
	eq(ends("busy"), 1, "control: the driver's no after the yes")
	eq(ends("removed"), 2, "control: taken out of the group by the driver")
	eq(ends("left", true), 3, "paid, and no ride")
	eq(N.Get(key).facts[1].k, "paidnoarrive")
	T.clean(w)
end)
