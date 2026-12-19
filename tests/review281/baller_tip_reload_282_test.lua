-- 2.8.2 sweep, finding 3: a BALLER rider pays the fare without the +5g tip and /reloads inside the tip window
-- (W.BALLER_TIP_WINDOW). The window survives the /reload: the tip in a second trade still earns the award (and marks the
-- kept trip), and a window that ends without it still clears BALLER (the driver's shades go).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setup()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local RW, DW = rider.W, driver.W
	local c = { name = TESTCHAR, key = DW.Key(TESTCHAR), state = "arrived", price = 5000, paid = 0, at = DW.Now(),
		source = "wuber", wuberRide = "balRel" }
	DW.Drive.customers[c.key] = c
	RW.db.tipPct = 0
	local wall = (rider.env.time and rider.env.time()) or RW.Now()
	RW.ride = { id = "balRel", driver = BOB, addr = BOB, driverKey = RW.Key(BOB), service = BOB, dest = "Undercity",
		price = 5000, state = "arrived", at = wall, acceptedAt = wall - 60, arrivedAt = wall - 5 }
	RW.Fire("RIDE", RW.ride)
	RW.SetBaller(true)
	w:advance(0.5)
	local s = { w = w, rider = rider, driver = driver, DW = DW, purse = { v = 200000 } }
	function s.hook()
		s.rider.env.GetMoney = function() return s.purse.v end
		s.rider.env.UnitName = function(u) return u == "npc" and BOB or TESTCHAR end
	end
	function s.trade(copper)
		local r = s.rider
		r:fire("TRADE_SHOW")
		r:fire("TRADE_ACCEPT_UPDATE", 1, 1)
		s.purse.v = s.purse.v - copper
		r:fire("TRADE_CLOSED")
		r:fire("PLAYER_MONEY")
		w:advance(0.5)
	end
	s.hook()
	return s
end

local function lastTrip(RW)
	local list = RW.db.rides or {}
	return list[#list]
end

test("sweep282 baller tip: fare, /reload, then the +5g tip in the window -> BALLER award", function()
	local s = setup()
	s.trade(5000)
	eq(s.rider.W.ride.state, "done", "the fare ends the ride")
	eq(s.rider.W.HasBallerBadge(), false, "no award for the fare alone")
	s.w:advance(20)
	s.rider = s.w:reload(s.rider)
	s.hook()
	s.w:advance(10)
	local RW = s.rider.W
	ok(RW.ride and RW.ride.id == "balRel", "the paid, unrated ride is picked up again")
	s.trade(RW.BALLER_TIP or 50000)
	eq(RW.HasBallerBadge(), true, "the tip after the /reload earns the award")
	eq(s.DW.BallerMarked(TESTCHAR), true, "the driver sees the shades")
	local trip = lastTrip(RW)
	eq(trip and trip.baller, true, "the kept trip is marked BALLER")
	T.clean(s.w)
end)

test("sweep282 baller tip: fare, /reload, no tip -> BALLER cleared when the window ends", function()
	local s = setup()
	s.trade(5000)
	s.w:advance(20)
	s.rider = s.w:reload(s.rider)
	s.hook()
	s.w:advance(10)
	local RW = s.rider.W
	eq(s.DW.BallerMarked(TESTCHAR), true, "the driver still sees the shades inside the window")
	s.w:advance(RW.BALLER_TIP_WINDOW or 180)
	ok(not (RW.ride and RW.ride.baller), "BALLER cleared once the window ends")
	eq(s.DW.BallerMarked(TESTCHAR), false, "the driver's shades go")
	eq(RW.HasBallerBadge(), false, "no award")
	T.clean(s.w)
end)
