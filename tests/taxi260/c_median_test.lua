-- Taxi ideas C (2.6.0): DR.SummonAvg is the median of the last 20 timed summons (total and cast), so one slow ride no
-- longer moves "Usually about 45 sec"; D field 21 keeps its format (plain whole seconds).
-- Loaded by tests/run.lua with its helper table T (tests/taxi260/ is found by name).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function seed(d, list)
	d.W.db.drive = d.W.db.drive or {}
	local out = {}
	for i, p in ipairs(list) do out[i] = { total = p[1], cast = p[2] } end
	d.W.db.drive.summons = out
end

local function driver()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w) T.goOnline(d) w:advance(5)
	return w, d
end

test("taxi C median: one slow ride does not move the usual time; an even count takes the two middle ones", function()
	local w, d = driver()
	local DR = d.W.Drive
	seed(d, { { 30, 10 }, { 32, 11 }, { 34, 12 }, { 36, 13 }, { 600, 500 } })
	local total, cast, n = DR.SummonAvg()
	eq(total, 34, "the middle of 30, 32, 34, 36, 600 (the mean would be 146)")
	eq(cast, 12, "the middle cast")
	eq(n, 5)
	seed(d, { { 20, 5 }, { 30, 10 }, { 41, 15 }, { 900, 800 } })
	total, cast, n = DR.SummonAvg()
	eq(total, 36, "(30 + 41) / 2 = 35.5: 36")
	eq(cast, 13, "(10 + 15) / 2 = 12.5: 13")
	eq(n, 4)
	T.clean(w)
end)

test("taxi C median: fewer than 3 timed summons: none; only the last 20 count; bad entries are skipped", function()
	local w, d = driver()
	local DR = d.W.Drive
	seed(d, { { 30, 10 }, { 40, 10 } })
	local total, cast, n = DR.SummonAvg()
	eq(total, nil) eq(cast, nil) eq(n, 2)
	local list = {}
	for i = 1, 5 do list[#list + 1] = { 900, 800 } end
	for i = 1, 20 do list[#list + 1] = { 30 + i, 10 } end
	seed(d, list)
	total, cast, n = DR.SummonAvg()
	eq(n, 20, "the last 20")
	eq(total, 41, "the middle of 31..50 = 40.5: 41")
	seed(d, { { 30, 10 }, { 0, 0 }, { 40, 50 }, { 35, 12 }, { 50, 20 } })
	total, cast, n = DR.SummonAvg()
	eq(n, 3, "a zero ride and a cast longer than the ride are skipped")
	eq(total, 35)
	T.clean(w)
end)

test("taxi C median: the beacon's field 21 carries the median as plain whole seconds", function()
	local w, d = driver()
	seed(d, { { 30, 10 }, { 32, 11 }, { 34, 12 }, { 36, 13 }, { 600, 500 } })
	w:advance(10)
	d.W.SendBeacon(true)
	w:advance(1)
	local list = T.msgs(w, "D", T.ANITA)
	ok(#list > 0, "control: the driver beacons")
	eq(T.fields(list[#list])[23], "34", "field 21 (after kind and protocol): the median")
	T.clean(w)
end)
