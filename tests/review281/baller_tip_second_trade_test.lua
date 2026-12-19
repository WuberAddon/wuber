-- Review of 2.8.1, note 2: a BALLER rider who pays the fare in one trade and the +5g tip (W.BALLER_TIP) in a second
-- trade with the driver, shortly after, gets the award exactly as one trade of fare + tip does (Wuber/Net/Rides.lua,
-- countPaid). Fare only: BALLER is cleared once the tip window ends, never before, and nothing is awarded.
-- A stranger's trade in the window never counts.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setup()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)
	local RW, DW, OW = rider.W, driver.W, obs.W
	local DR = DW.Drive
	local c = { name = TESTCHAR, key = DW.Key(TESTCHAR), state = "arrived", price = 5000, paid = 0, at = DW.Now(),
		source = "wuber", wuberRide = "balAbc" }
	DR.customers[c.key] = c
	RW.db.tipPct = 0
	local wall = (rider.env.time and rider.env.time()) or RW.Now()
	RW.ride = { id = "balAbc", driver = BOB, addr = BOB, driverKey = RW.Key(BOB), service = BOB, dest = "Undercity",
		price = 5000, state = "arrived", at = wall, acceptedAt = wall - 60, arrivedAt = wall - 5 }
	RW.Fire("RIDE", RW.ride)
	RW.SetBaller(true)
	w:advance(0.5)
	local purse = { v = 200000 }
	rider.env.GetMoney = function() return purse.v end
	local partner = { name = BOB }
	rider.env.UnitName = function(u) return u == "npc" and partner.name or TESTCHAR end
	-- one completed trade that takes `copper` from the purse
	local function trade(copper, who)
		partner.name = who or BOB
		rider:fire("TRADE_SHOW")
		rider:fire("TRADE_ACCEPT_UPDATE", 1, 1)
		purse.v = purse.v - copper
		rider:fire("TRADE_CLOSED")
		rider:fire("PLAYER_MONEY")
		w:advance(0.5)
		partner.name = BOB
	end
	return { w = w, rider = rider, driver = driver, RW = RW, DW = DW, OW = OW, c = c, trade = trade, r = RW.ride }
end

local function lastTrip(RW)
	local list = RW.db.rides or {}
	return list[#list]
end

test("review281 baller tip: fare then +5g tip in a second trade -> BALLER award", function()
	local s = setup()
	local RW = s.RW
	ok(RW.BALLER_TIP_WINDOW and RW.BALLER_TIP_WINDOW > 0, "the tip window is a named constant")
	s.trade(5000)
	eq(s.r.state, "done", "the fare alone ends the ride as before")
	eq(RW.HasBallerBadge(), false, "no award for the fare alone")
	eq(s.r.baller, true, "BALLER still on while the tip may follow")
	eq(s.DW.BallerMarked(TESTCHAR), true, "the driver still sees the shades in the window")
	s.w:advance(60)
	s.trade(RW.BALLER_TIP or 50000)
	eq(RW.HasBallerBadge(), true, "the second trade's tip earns the award")
	eq(RW.BallerMarked(TESTCHAR), true, "own shades for 10 minutes (the 2 mark)")
	eq(s.DW.BallerMarked(TESTCHAR), true, "the driver sees the 2 mark")
	eq(s.OW.BallerMarked(TESTCHAR), true, "an onlooker sees the 2 mark")
	local trip = lastTrip(RW)
	eq(trip and trip.baller, true, "the trip is kept as a BALLER ride")
	-- the window ends later: nothing is undone
	s.w:advance((RW.BALLER_TIP_WINDOW or 180) + 5)
	eq(s.DW.BallerMarked(TESTCHAR), true, "shades stay after the window (10 minutes)")
	eq(RW.HasBallerBadge(), true, "award kept")
	T.clean(s.w)
end)

test("review281 baller tip: fare only -> BALLER cleared after the window, no award", function()
	local s = setup()
	local RW = s.RW
	s.trade(5000)
	s.w:advance((RW.BALLER_TIP_WINDOW or 180) - 10)
	eq(s.r.baller, true, "still BALLER just before the window ends")
	s.w:advance(15)
	eq(s.r.baller, nil, "BALLER cleared once the window ends without the tip")
	eq(RW.HasBallerBadge(), false, "no award")
	eq(RW.BallerMarked(TESTCHAR), false, "own shades gone")
	eq(s.DW.BallerMarked(TESTCHAR), false, "the driver's shades gone")
	eq(s.OW.BallerMarked(TESTCHAR), false, "the onlooker's shades gone")
	local cNow = s.DW.Drive.customers[s.c.key]
	ok(cNow == nil or cNow.baller == nil, "the driver's customer (if still listed) is no longer BALLER")
	local trip = lastTrip(RW)
	ok(trip ~= nil and trip.baller == nil, "the trip is not kept as a BALLER ride")
	-- a trade after the window never counts
	s.trade(RW.BALLER_TIP or 50000)
	eq(RW.HasBallerBadge(), false, "a late tip after the window earns nothing")
	T.clean(s.w)
end)

test("review281 baller tip: one trade of fare + tip still awards at once", function()
	local s = setup()
	local RW = s.RW
	s.trade(5000 + (RW.BALLER_TIP or 50000))
	eq(s.r.state, "done", "ride done")
	eq(RW.HasBallerBadge(), true, "award at once")
	eq(s.DW.BallerMarked(TESTCHAR), true, "driver sees the 2 mark")
	local trip = lastTrip(RW)
	eq(trip and trip.baller, true, "trip kept as BALLER")
	T.clean(s.w)
end)

test("review281 baller tip: a stranger's trade in the window never counts toward the tip", function()
	local s = setup()
	local RW = s.RW
	s.trade(5000)
	s.trade(RW.BALLER_TIP or 50000, "Some Stranger")
	eq(RW.HasBallerBadge(), false, "a stranger's trade earns nothing")
	eq(s.r.baller, true, "still waiting for the tip from the driver")
	s.trade(RW.BALLER_TIP or 50000)
	eq(RW.HasBallerBadge(), true, "the driver's trade then counts")
	T.clean(s.w)
end)

test("review281 baller tip: fare, Done (ClearRide), then the tip in a second trade -> BALLER award", function()
	local s = setup()
	local RW = s.RW
	s.trade(5000)
	eq(s.r.state, "done", "the fare ends the ride")
	RW.ClearRide() -- the rider presses Done (UI.Dismiss) or switches screens (dismissEnded) before trade 2
	eq(RW.ride, nil, "the ride is forgotten")
	s.w:advance(30)
	s.trade(RW.BALLER_TIP or 50000)
	eq(RW.HasBallerBadge(), true, "the tip after Done still earns the award")
	eq(s.DW.BallerMarked(TESTCHAR), true, "the driver sees the 2 mark")
	eq(s.OW.BallerMarked(TESTCHAR), true, "an onlooker sees the 2 mark")
	local trip = lastTrip(RW)
	eq(trip and trip.baller, true, "the trip is kept as a BALLER ride")
	eq(RW.ride, nil, "the forgotten ride does not come back")
	eq(RW.db.ride, nil, "nor is it saved again for a /reload")
	s.w:advance((RW.BALLER_TIP_WINDOW or 180) + 5)
	eq(s.DW.BallerMarked(TESTCHAR), true, "shades stay after the window (10 minutes)")
	T.clean(s.w)
end)

test("review281 baller tip: after Done, a stranger's trade never counts; the window still ends BALLER", function()
	local s = setup()
	local RW = s.RW
	s.trade(5000)
	RW.ClearRide()
	s.trade(RW.BALLER_TIP or 50000, "Some Stranger")
	eq(RW.HasBallerBadge(), false, "a stranger's trade earns nothing")
	eq(RW.db.ride, nil, "nothing saved for the forgotten ride")
	s.w:advance((RW.BALLER_TIP_WINDOW or 180) + 5)
	eq(s.r.baller, nil, "BALLER cleared once the window ends")
	eq(s.DW.BallerMarked(TESTCHAR), false, "the driver's shades gone")
	eq(s.OW.BallerMarked(TESTCHAR), false, "the onlooker's shades gone")
	s.trade(RW.BALLER_TIP or 50000)
	eq(RW.HasBallerBadge(), false, "a late tip after the window earns nothing")
	T.clean(s.w)
end)
