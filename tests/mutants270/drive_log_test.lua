-- Mutant-killing tests for Wuber/Drive/Log.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, d
end

test("m270 drive.log: AutoRecordText nil when 0, LogSince today vs N days, LogTotals since & tips", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	-- L761: AutoRecordText is nil when auto <= 0
	eq(DR.AutoRecordText(), nil, "no auto-invites -> AutoRecordText is nil")

	-- L779: LogSince("today") / LogSince(nil) returns midnight; LogSince(7) returns ~now - 7*86400
	local sToday = DR.LogSince("today")
	local sNil = DR.LogSince(nil)
	local s7 = DR.LogSince(7)
	eq(sToday, sNil, "LogSince('today') matches LogSince(nil)")
	ok(sToday > s7 + 5 * 86400, "LogSince(7) is ~7 days earlier than today")

	-- L789, L799, L800: LogTotals filters by since and computes tips = max(0, copper - price) when price > 0
	DR.LogRide(15000, T.BOB, "t", 10000) -- 5000c tip
	DR.LogRide(10000, T.ANA, "t", 0)     -- price 0 -> 0 tip
	local tot = DR.LogTotals(0)
	eq(tot.rides, 2, "two rides recorded")
	eq(tot.copper, 25000, "total copper is 25000")
	eq(tot.tips, 5000, "tips counts 5000c from priced ride and 0 from price=0 ride")

	-- Filtering by a future timestamp excludes both rides
	local future = DR.LogTotals(d.env.time() + 3600)
	eq(future.rides, 0, "future since excludes past rides")
	eq(future.copper, 0, "future since has 0 copper")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
