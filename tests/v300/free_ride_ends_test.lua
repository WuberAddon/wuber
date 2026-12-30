-- 3.0.0: rides without a fare on the rider's side: a crew ride is taken at the driver's word also when another fare was waited for, a guild
-- ride that ends by itself is not kept as unpaid, and a ride that becomes a gift after it ended unpaid counts, once, and costs nothing.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local FARE = 10000

local function scene()
	local w = T.newWorld()
	local d = P.driver(w)
	local r = P.rider(w)
	T.settle(w)
	P.open(w, d)
	d.W.Drive.SetOpt("autoTrade", false)
	P.knows(w, r, P.DRIVER)
	return w, d, r
end
local function lands(w, d, r)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.takeSummon(w, r)
	eq(P.state(r), "arrived", "control: landed")
end

test("v300 crew ride: asked at a lower fare than usual, the driver's word that it is a crew ride is the yes", function()
	local w, d, r = scene()
	ok(d.W.Drive.AddPlainHelper(P.RIDER), "control: in the crew")
	d.W.Drive.SetOpt("autoInvite", false) -- (no invite follows at once: the driver clicks it)
	w.drop = { A = 9 } -- (their yes is lost on the way)
	ok(r.W.RequestRide(P.key(P.DRIVER), 5000), "asked at 50s")
	eq(r.W.ride.fareToCome, 5000, "control: that fare is waited for")
	w:advance(4)
	eq(r.W.ride.crewRide, true, "control: a crew ride")
	ok(P.state(r) ~= "requesting", "it is taken")
	w:advance(30)
	ok(r.W.RideActive(), "and is not called off: " .. tostring(P.state(r)))
	T.clean(w)
end)

test("v300 guild ride: a trade is opened and closed with nothing in it, and the ride ends by itself: nothing was owed", function()
	local w, d, r = scene()
	P.request(w, r, P.DRIVER)
	lands(w, d, r)
	-- (as the driver's word "a guild ride" leaves it, with a tip promised that never came)
	local ride = r.W.ride
	ride.gifted, ride.guildRide, ride.price, ride.baller = true, true, 0, true
	ok(w:openTrade(d, r), "control: a trade")
	w:advance(1)
	w:tradeCancel(r)
	w:advance(1)
	eq(ride.state, "paying", "control: at the pay step")
	P.idle(w, r.W.RIDE_LIMITS.paying[1] + 5)
	eq(ride.state, "done", "control: over")
	eq(ride.doneByTimeout, true, "control: by itself")
	eq(ride.unpaid, nil, "not unpaid")
	eq(ride.baller, nil, "the promise is gone with it")
	local trip = r.W.db.rides[#r.W.db.rides]
	eq(trip.unpaid, nil, "nor in the trips")
	T.clean(w)
end)

test("v300 a ride with a fare that ends by itself is kept as unpaid, as before", function()
	local w, d, r = scene()
	P.request(w, r, P.DRIVER)
	lands(w, d, r)
	local ride = r.W.ride
	P.idle(w, r.W.RIDE_LIMITS.arrived[1] + 5)
	eq(ride.unpaid, true)
	T.clean(w)
end)

test("v300 gift after the rider ended the ride unpaid: the trip counts once, at no cost", function()
	local w, d, r = scene()
	P.request(w, r, P.DRIVER)
	lands(w, d, r)
	r.W.EndRide("rider")
	w:advance(1)
	eq(r.W.Stats().rides, 0, "control: kept as unpaid, counted for nothing")
	local before = r.W.Stats().spent
	ok(d.W.Drive.GiftRide(P.row(d, P.RIDER)), "the driver gives it")
	w:advance(8)
	local trip = r.W.db.rides[#r.W.db.rides]
	eq(trip.gift, true, "control: heard")
	eq(trip.unpaid, nil)
	eq(r.W.Stats().rides, 1, "one ride")
	eq(r.W.Stats().spent, before, "nothing spent")
	ok(r.W.db.milestones.first, "the first ride's medal")
	T.clean(w)
end)

test("v300 BALLER MODE: a gift takes the promised tip back on both sides", function()
	local w, d, r = scene()
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	ok(r.W.SetBaller(true), "promised")
	w:advance(2)
	eq(P.row(d, P.RIDER).baller, true, "control: the driver's row has it")
	ok(d.W.Drive.GiftRide(P.row(d, P.RIDER)), "a gift")
	w:advance(3)
	eq(r.W.ride.baller, nil, "the rider's side")
	ok(not P.row(d, P.RIDER).baller, "the driver's row")
	T.clean(w)
end)
