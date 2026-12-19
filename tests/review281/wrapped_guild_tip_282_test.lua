-- 2.8.2 sweep, finding 4: a guild ride's line in the driver's log is rewritten in place when its tip comes (Drive.Log
-- logGuildRide). With another ride logged after it, the log's length and its first and last lines stay the same, so the
-- recap's memory of the log (Core.Wrapped scanRides) must still see the change: the tip's gold is counted.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("sweep282 wrapped: a guild ride's tip written into its line in place is counted", function()
	local w = T.newWorld()
	local c = T.driver(w)
	local W = c.W
	local DR = W.Drive
	local Mod = W.Mod("Core.Wrapped")
	W.db.rides = W.db.rides or {}
	local guildie = { name = "Guildie", key = W.Key("Guildie") }
	DR.LogRide(2000, "Amy", "t", 2000) -- (a ride before it: the guild line is neither the first nor the last)
	w:advance(5)
	ok(DR.LogGuildRide(guildie, 0), "the guild ride is logged at 0g when the rider lands")
	w:advance(5)
	DR.LogRide(1000, "Zed", "t", 1000)
	local t = c.env.date("*t", c.env.time())
	local d1 = Mod.Month(t.year, t.month).driver
	ok(d1 ~= nil, "the month has the driver's rides")
	local gold1 = d1 and d1.gold or 0
	ok(DR.LogGuildRide(guildie, 50000), "the tip rewrites the guild ride's line")
	local d2 = Mod.Month(t.year, t.month).driver
	eq(d2 and d2.gold, gold1 + 50000, "the tip's gold is counted in the recap")
	T.clean(w)
end)
