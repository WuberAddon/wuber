-- 3.0.0: small gaps around a ride's end. The driver's word "paid" is there before the rider's gold has gone; something without gold is
-- traded while only the tip is open; a gift word comes after a removal; a blocked driver's late invite; which reason a booking gives.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local Rides = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T).Rides
local KEY = P.key(P.DRIVER)

-- the rider has landed and owes 1g; before: done while they are in the group
local function landed(order, before)
	local w = T.newWorld()
	w.tradeOrder = order
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	Rides.tradeWindow(r)
	r.W.db.tipPct, r.W.db.autoLeave = 0, false
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	if before then before(r) end
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	return w, d, r
end
local function trade(w, d, r, copper)
	ok(w:openTrade(r, d), "control: a trade")
	w:advance(1)
	if copper > 0 then w:typeTradeMoney(r.player, math.floor(copper / 10000), math.floor(copper % 10000 / 100), 0) end
	w:advance(0.2)
	w:tradeAccept(d)
	w:tradeAccept(r)
	ok(not r.player.trade, "control: the trade went through")
end
local function stage(w, r, word)
	w:inject(P.DRIVER, table.concat({ "S", "1", r.W.ride.id, word }, "~"), "WHISPER", r)
	w:advance(0.1)
end

for _, order in ipairs({ "recorded", "real" }) do
	test("the driver's \"paid\" comes before the rider's gold has gone, " .. order .. " order: fare and tip count all the same", function()
		local w, d, r = landed(order ~= "recorded" and order or nil, function(r) ok(r.W.SetBaller(true), "control: BALLER MODE") end)
		local W = r.W
		W.db.thankWhisper = true
		local ride, before, purse, late = W.ride, r.env.GetMoney(), r.env.GetMoney, true
		r.env.GetMoney = function() return late and before or purse() end -- stub: the rider's game knows of the gold a moment later
		trade(w, d, r, 60000)
		stage(w, r, "paid")
		eq(ride.state, "done", "control: over, by the driver's word")
		eq(ride.paid, nil, "control: no gold seen yet")
		late = false
		r:fire("PLAYER_MONEY")
		w:advance(1)
		eq(ride.paid, 60000, "what the rider gave")
		eq(ride.ballerPaid, true, "with the tip")
		eq(W.db.rides[#W.db.rides].baller, true, "the trip knows of it")
		ok(ride.thankSent, "the driver is thanked, once the gold is seen")
		r.player.money = r.player.money - 7000
		r:fire("PLAYER_MONEY")
		w:advance(5)
		eq(ride.paid, 60000, "what is bought later is no part of it")
		T.clean(w)
	end)
end

test("the driver's \"paid\" while the rider's trade is open, which is then shut: nothing counts", function()
	local w, d, r = landed()
	local ride = r.W.ride
	ok(w:openTrade(r, d), "control: a trade")
	w:advance(0.5)
	stage(w, r, "paid")
	w:tradeCancel(r.player)
	w:advance(6)
	r.player.money = r.player.money - 10000
	r:fire("PLAYER_MONEY")
	w:advance(1)
	eq(ride.paid, nil)
	eq(ride.moneyBefore, nil, "the purse of that trade is forgotten")
	T.clean(w)
end)

test("only the BALLER tip is open: a trade without gold and something small bought after it are no part of it, the whole tip is", function()
	local w, d, r = landed(nil, function(r) r.W.SetBaller(true) end)
	local ride = r.W.ride
	trade(w, d, r, 10000)
	w:advance(4)
	eq(ride.paid, 10000, "control: the fare")
	ok(not ride.ballerPaid, "control: the tip is not")
	trade(w, d, r, 0)
	w:advance(1)
	r.player.money = r.player.money - 3000
	r:fire("PLAYER_MONEY")
	w:advance(5)
	eq(ride.paidSoFar, 10000, "the thing bought")
	trade(w, d, r, 50000)
	w:advance(2)
	eq(ride.paidSoFar, 60000)
	eq(ride.ballerPaid, true, "the tip")
	T.clean(w)
end)

test("removed from the group before the summon: a gift word that comes late makes no ride of it", function()
	local w, d, r = landed()
	local W, ride = r.W, r.W.ride
	local n = W.Stats().rides
	-- the ride as it stands after a removal at the summon box (Net.Rides, ERR_UNINVITE_YOU)
	ride.state, ride.removed, ride.unpaid, ride.endedBy = "done", true, true, "removed"
	stage(w, r, "gift")
	eq(ride.gifted, nil, "no gift")
	eq(ride.unpaid, true)
	eq(W.Stats().rides, n, "and no ride more")
	T.clean(w)
end)

test("a ride ran out, then the rider blocked that driver: their late invite and late word bring nothing back", function()
	for _, blocked in ipairs({ false, true }) do
		local w = T.newWorld()
		local r = P.rider(w)
		w:addBot(P.DRIVER, { spot = P.SPOT, class = "WARLOCK" })
		T.settle(w)
		local W = r.W
		W.drivers[KEY] = { key = KEY, name = P.DRIVER, addr = P.DRIVER, dest = P.SPOT, price = 10000, state = "open", team = 3, crew = 3, queue = 0, heard = r.env.GetTime() }
		ok(W.RequestRide(KEY), "control: asked")
		W.ride.state, W.ride.changed = "timeout", r.env.GetTime()
		if blocked then W.HideDriver(KEY, true) end
		r:fire("PARTY_INVITE_REQUEST", P.DRIVER)
		w:advance(0.2)
		eq(W.RideActive() and true or false, not blocked, blocked and "blocked: the ride stays over" or "control: not blocked, it goes on")
		if blocked then
			w:inject(P.DRIVER, table.concat({ "A", "1", W.ride.id, "10000", "0" }, "~"), "WHISPER", r)
			w:advance(0.2)
			eq(W.ride.state, "timeout", "nor does a yes")
		end
		T.clean(w)
	end
end)

test("the usual driver is never one the rider has blocked: the next one takes that place", function()
	local w = T.newWorld()
	local r = P.rider(w)
	T.settle(w)
	local W = r.W
	for i = 1, 8 do
		local name = i <= 5 and "Mia Runner" or "Bob Stone"
		W.AddTrip({ id = "trip" .. i, at = W.Now() - 100 * i, driver = name, driverKey = P.key(name), dest = "Ratchet", price = 10000 })
	end
	eq(W.Usual().driverKey, "mia runner", "control")
	W.HideDriver("mia runner", true)
	eq(W.Usual().driverKey, "bob stone")
	eq(W.Usual(true).dest, "Ratchet", "the usual place counts every trip")
	W.HideDriver("mia runner", false)
	eq(W.Usual().driverKey, "mia runner", "shown again")
	T.clean(w)
end)

test("a ride on the house was clicked and its driver has just closed: nobody is there, whatever another one costs", function()
	local w = T.newWorld()
	local r = P.rider(w, nil, { money = 5000 })
	T.settle(w)
	local W = r.W
	W.drivers[KEY] = { key = KEY, name = P.DRIVER, addr = P.DRIVER, dest = P.SPOT, price = 10000, state = "open", team = 3, crew = 3, queue = 0, seats = 4, heard = r.env.GetTime() }
	eq((select(2, W.Booking.Start(P.SPOT, 100000))), "purse", "control: at a fare, not enough gold")
	eq((select(2, W.Booking.Start(P.SPOT, nil, "gone driver"))), "nobody")
	T.clean(w)
end)
