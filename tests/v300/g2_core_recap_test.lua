-- 3.0.0: the week and the month count again when a crew mate's line makes a payment part of a ride that has begun.
local T = ...
local test, eq = T.test, T.eq

test("v300 recap: a crew mate's earlier line for the same ride leaves one ride in the week and the month", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local W, DR = d.W, d.W.Drive
	local M, now = W.Mod("Core.Wrapped"), d.env.time()
	DR.LogRide(20000, "Dan Miller", "t", 0, "0")
	eq(M.Week(now).summons, 1, "one ride, as far as this window knows")
	local y, m = tonumber(os.date("%Y", now)), tonumber(os.date("%m", now))
	local function month() local o = M.Month(y, m) return o and o.driver and o.driver.rides or 0 end
	eq(month(), 1, "and in the month")
	DR.LogTeamRide(100000, "Dan Miller", "cal hart", "cal hart")
	local team = DR.db.log.team
	team[#team] = team[#team]:gsub("^%d+", tostring(now - 60)) -- (written before mine, heard after it)
	local more = DR.MoreGold()[DR.db.log.rides][1]
	eq(more ~= nil, true, "setup: my line goes on with that ride")
	eq(M.Week(now).summons, 0, "no second ride in the week")
	eq(month(), 0, "nor in the month")
	DR.LogRide(30000, "Eve Hill", "t", 30000)
	eq(M.Week(now).summons, 1, "a new ride counts")
	T.clean(w)
end)
