-- tests/v3_engine/pure_reads_test.lua: a screen that asks what riders want (W.Bounty.Demand, W.BusyZones.Summary,
-- W.DriverList.PlaceSummary) changes nothing by asking: what ran out is left out of the answer, and the clock drops it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local BOB, CAL = "Bob Jones", "Cal Brown"

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	return w, d, d.W
end

local function count(t)
	local n = 0
	for _ in pairs(t or {}) do n = n + 1 end
	return n
end

test("v3 engine: a wish that ran out is dropped by the clock, which says so; asking only leaves it out", function()
	local w, d, W = driverWorld()
	local fac = W.Faction()
	w:inject(BOB, "W~1~Gadgetzan~6000~" .. fac .. "~30", "CHANNEL")
	w:inject(CAL, "W~1~Gadgetzan~8000~" .. fac .. "~30", "CHANNEL")
	local dem = W.Bounty.Demand()
	eq(#dem, 1, "control: one place wanted") eq(dem[1].riders, 2, "control: by two riders")
	local said = 0
	W.Listen("BOUNTY", function(kind) if kind == "demand" then said = said + 1 end end)
	local list = W.bounties["Gadgetzan"]
	eq(count(list), 2, "control: two wishes kept")
	for _, e in pairs(list) do if e.copper == 8000 then e.untilAt = d.env.GetTime() end end
	dem = W.Bounty.Demand()
	eq(dem[1].riders, 1, "the one that ran out is left out")
	eq(dem[1].high, 6000, "and so is its price")
	eq(count(W.bounties["Gadgetzan"]), 2, "asking dropped nothing")
	eq(said, 0, "and said nothing")
	w:advance(2)
	eq(count(W.bounties["Gadgetzan"]), 1, "the clock dropped it")
	eq(said, 1, "and told the screens, once")
	eq(W.Bounty.Demand()[1].riders, 1, "the same answer as before")
	T.clean(w)
end)

test("v3 engine: the riders heard: asking leaves out who is too old, the clock drops them", function()
	local w, _, W = driverWorld()
	local BZ = W.BusyZones
	BZ.Clear()
	BZ.Heard("bob jones", "Orgrimmar")
	BZ.Heard("cal brown", "Orgrimmar")
	w:advance(BZ.WINDOW - 1)
	BZ.Heard("cal brown", "Orgrimmar")
	eq(BZ.Summary().riders, 2, "control: both within the ten minutes")
	-- the clock's next look is held back: what a read does by itself
	local every, rows = W.Mod("Net.BusyZones").rows, nil
	rows = every()
	rows["bob jones"].at, rows["bob jones"].placeAt = rows["bob jones"].at - 5, rows["bob jones"].placeAt - 5
	local s = BZ.Summary()
	eq(s.riders, 1, "Bob's is too old") eq(s.asking, 1, "asking") eq(BZ.Summary("asking").asking, 1, "the short answer too")
	ok(rows["bob jones"], "asking dropped nothing")
	w:advance(BZ.CLOCK)
	eq(every()["bob jones"], nil, "the clock dropped him")
	ok(every()["cal brown"], "and kept Cal")
	T.clean(w)
end)

test("v3 engine: \"Places right now\" does not tidy the saved counts by being looked at; the clock does", function()
	local w, d, W = driverWorld()
	local BZ = W.BusyZones
	BZ.Clear()
	BZ.Heard("bob jones", "Orgrimmar")
	eq(BZ.HourByPlace()["Orgrimmar"], 1, "control: one ask in the last hour")
	eq(count(W.db.bzBuckets), 1, "control: one saved bucket")
	local real = d.env.time
	d.env.time = function(...) -- stub: two hours later, before the clock has looked
		if ... then return real(...) end
		return real() + 7200
	end
	eq(BZ.HourByPlace()["Orgrimmar"], nil, "over an hour old: left out")
	local askedHour = 0
	for _, e in ipairs(W.DriverList.PlaceSummary()) do askedHour = askedHour + (e.askedHour or 0) end
	eq(askedHour, 0, "on the board too")
	BZ.BucketRev()
	eq(count(W.db.bzBuckets), 1, "the saved counts are as they were")
	w:advance(BZ.CLOCK)
	eq(count(W.db.bzBuckets), 0, "the clock tidied them")
	d.env.time = real
	T.clean(w)
end)
