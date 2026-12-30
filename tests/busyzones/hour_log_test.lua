-- tests/busyzones/hour_log_test.lua: the hour log (2.6.2, step 11a, M03): W.db.hourLog and W.HourLog.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, ANA, BEA = T.ANITA, T.BOB, T.ANA, T.BEA

local function hourKeyAt(t)
	return os.date("%Y%m%d%H", t)
end

local function countKeys(tbl)
	local n = 0
	for _ in pairs(tbl) do n = n + 1 end
	return n
end

test("hourlog: open driver beacons (including 2.6.1) count distinct per hour; paused drivers do not; asks without an open driver in 10 min count as found nobody", function()
	local w = T.newWorld()
	-- Start at a clean hour boundary: 20:00:00
	local base = T.H.EPOCH + math.floor(w.time)
	local dt = os.date("*t", base)
	local at20 = os.time({ year = dt.year, month = dt.month, day = dt.day, hour = 20, min = 0, sec = 0 })
	local delta = at20 - base
	if delta > 0 then w:advance(delta) end

	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	ok(type(W.HourLog) == "table", "W.HourLog exists")
	ok(type(W.HourLog.Hours) == "function", "W.HourLog.Hours exists")
	ok(type(W.HourLog.Yesterday) == "function", "W.HourLog.Yesterday exists")
	eq(W.HourLog.Yesterday().asks, 0, "empty Yesterday returns 0")

	-- 20:15: rider ask with no driver heard open in the last 10 minutes -> asks=1, nobody=1
	w:advance(15 * 60)
	local hk = hourKeyAt(r.env.time())
	w:inject(ANA, "Q~1", "CHANNEL")
	local b = W.db.hourLog[hk]
	ok(type(b) == "table", "bucket created for 20:00")
	eq(b.asks, 1, "one ask heard")
	eq(b.nobody, 1, "counted as found nobody")
	eq(b.drivers, 0, "no open driver yet")

	-- Paused driver beacon does not count as open
	w:inject(BOB, "D~1~Orgrimmar~1411~500~500~5000~~paused~1~0~~2.6.1", "CHANNEL")
	eq(b.drivers, 0, "paused driver not counted")

	-- 20:16: 2.6.1 driver heard open -> drivers=1
	w:advance(60)
	w:inject(ANITA, "D~1~Orgrimmar~1411~500~500~5000~~open~1~0~~2.6.1", "CHANNEL")
	eq(b.drivers, 1, "2.6.1 open driver counted")

	-- 20:20: rider ask within 10 minutes of open driver -> asks=2, nobody still 1
	w:advance(4 * 60)
	w:inject(BEA, "Q~1", "CHANNEL")
	eq(b.asks, 2, "second ask counted")
	eq(b.nobody, 1, "not found nobody when driver heard open 4 min ago")

	-- 20:40: same driver heard open again -> still distinct 1 driver in 20:00 bucket
	w:advance(20 * 60)
	w:inject(ANITA, "D~1~Orgrimmar~1411~500~500~5000~~open~1~0~~2.6.1", "CHANNEL")
	eq(b.drivers, 1, "same driver in same hour counted once")

	-- 20:55: 15 minutes after last open driver (> 10 min) -> ask counts as found nobody again
	w:advance(15 * 60)
	w:inject(ANA, "Q~1", "CHANNEL")
	eq(b.asks, 3, "third ask counted")
	eq(b.nobody, 2, "found nobody after 15 min without open driver")

	-- Verify no name or key appears anywhere in W.db.hourLog
	for k, entry in pairs(W.db.hourLog) do
		eq(type(k), "string", "bucket key is string")
		for fk, fv in pairs(entry) do
			ok(fk == "drivers" or fk == "asks" or fk == "nobody" or fk == "empty", "only count fields in bucket: " .. tostring(fk))
			eq(type(fv), "number", "count value is number")
		end
	end
	T.clean(w)
end)

test("hourlog: opening Home with no open driver marks empty; opening with an open driver does not", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local hk = hourKeyAt(r.env.time())

	-- Open Home with no open drivers (3.0.0: Home says "Searching..." until Wuber has listened long enough, W.NotListenedYet; only then is it empty)
	r.W.UI.Show("home")
	w:advance(95)
	local b = (W.db.hourLog or {})[hk]
	ok(type(b) == "table" and b.empty >= 1, "Home empty marked when no open driver")
	local before = b.empty

	-- Open driver arrives, reopen Home -> empty count does not increase
	w:inject(ANITA, "D~1~Orgrimmar~1411~500~500~5000~~open~1~0~~2.6.1", "CHANNEL")
	w:advance(0.2)
	r.W.UI.Show("settings")
	w:advance(0.1)
	r.W.UI.Show("home")
	w:advance(0.2)
	eq(b.empty, before, "Home with open driver does not mark empty")
	T.clean(w)
end)

test("hourlog: searching for a place with no matches while an open driver is online does not mark empty", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local hk = hourKeyAt(r.env.time())

	-- Open driver is online in Orgrimmar
	w:inject(ANITA, "D~1~Orgrimmar~1411~500~500~5000~~open~1~0~~2.6.1", "CHANNEL")
	w:advance(0.2)

	-- Search for an unserved place and open Home
	r.W.UI.SetSearch("Gadgetzan")
	r.W.UI.Show("home")
	w:advance(0.2)
	local b = W.db.hourLog[hk]
	eq(b and b.empty or 0, 0, "searching for an unserved place with an open driver online must not mark empty")
	T.clean(w)
end)

test("hourlog: old buckets (>35 days) are dropped on login, traffic cannot exceed 35*24 cap, and Hours/Yesterday sum counts", function()
	local w = T.newWorld()
	local nowEpoch = T.H.EPOCH + math.floor(w.time)
	local dt = os.date("*t", nowEpoch)
	local todayNoon = os.time({ year = dt.year, month = dt.month, day = dt.day, hour = 12, min = 0, sec = 0 })
	local yesterday20 = hourKeyAt(todayNoon - 86400 + 8 * 3600)
	local threeDaysAgo20 = hourKeyAt(todayNoon - 3 * 86400 + 8 * 3600)
	local oldBucket = hourKeyAt(todayNoon - 40 * 86400)

	local saved = {
		Wuber = {
			hourLog = {
				[oldBucket] = { drivers = 5, asks = 5, nobody = 5, empty = 5 },
				[yesterday20] = { drivers = 2, asks = 4, nobody = 1, empty = 3 },
				[threeDaysAgo20] = { drivers = 1, asks = 2, nobody = 0, empty = 1 },
			},
		},
	}
	local r = T.rider(w, T.TESTCHAR, { saved = saved })
	T.settle(w)
	local W = r.W

	eq(W.db.hourLog[oldBucket], nil, "40-day-old bucket dropped on login")
	ok(W.db.hourLog[yesterday20] ~= nil, "yesterday bucket kept")

	local yest = W.HourLog.Yesterday()
	eq(yest.drivers, 2, "Yesterday drivers")
	eq(yest.asks, 4, "Yesterday asks")
	eq(yest.nobody, 1, "Yesterday nobody")
	eq(yest.empty, 3, "Yesterday empty")

	local hrs = W.HourLog.Hours(7)
	eq(hrs[20].drivers, 3, "Hours(7) hour 20 drivers summed")
	eq(hrs[20].asks, 6, "Hours(7) hour 20 asks summed")
	eq(hrs[20].nobody, 1, "Hours(7) hour 20 nobody summed")
	eq(hrs[20].empty, 4, "Hours(7) hour 20 empty summed")

	-- Simulate 900 distinct hour buckets -> hard cap 35 * 24 = 840
	for i = 1, 900 do
		local k = string.format("2026%02d%02d%02d", 1 + math.floor(i / 672), 1 + (math.floor(i / 24) % 28), i % 24)
		W.db.hourLog[k] = { drivers = 1, asks = 0, nobody = 0, empty = 0 }
	end
	-- Triggering a new record or prune caps the table at 35 * 24
	w:inject(ANITA, "D~1~Orgrimmar~1411~500~500~5000~~open~1~0~~2.6.1", "CHANNEL")
	ok(countKeys(W.db.hourLog) <= 35 * 24, "hourLog never exceeds 35 * 24 buckets (got " .. countKeys(W.db.hourLog) .. ")")

	-- Hours(0) returns 0s; Hours() defaults to 35 days; invalid HeardDriver inputs are ignored
	local h0 = W.HourLog.Hours(0)
	eq(h0[20].drivers, 0, "Hours(0) returns zero counts")
	local hDef = W.HourLog.Hours()
	ok(hDef[20].drivers >= 3, "Hours() defaults to 35 days")
	W.HourLog.HeardDriver(nil)
	W.HourLog.HeardDriver("")
	T.clean(w)
end)
