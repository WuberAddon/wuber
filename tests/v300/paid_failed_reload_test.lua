-- A ride that was paid in full and then failed is not forgotten over a /reload: the gold was given. For half an hour the rider's own Wuber
-- still has the ride, with when it was paid and when it ended (saved by every version since 2.3.0).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local P = S.P

local function failed(w)
	local d, r = P.driver(w, nil, { price = S.FARE }), P.rider(w)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(8)
	w:move(P.DRIVER, "Orgrimmar") -- (the driver comes to the rider for the gold and goes back)
	w:advance(0.3)
	ok(w:openTrade(d, r), "control: the trade opens")
	w:advance(0.5)
	w:typeTradeMoney(r.player, 0, S.FARE / 100, 0)
	w:tradeAccept(r)
	w:advance(0.2)
	w:tradeAccept(d)
	w:advance(0.3)
	w:move(P.DRIVER, P.SPOT)
	w:advance(1)
	eq(P.state(r), "ingroup", "control: not summoned yet")
	local ride = r.W.ride
	eq(ride.paid, S.FARE, "control: paid in full")
	ok(ride.paidAt, "and when")
	d.W.SendTo(P.RIDER, "N", ride.id, "busy")
	w:advance(1)
	eq(ride.state, "declined", "control: it failed")
	return r, ride
end

test("v300 a paid ride that failed: after a /reload it is still there, with when it was paid and when it ended", function()
	local w = T.newWorld()
	local r, ride = failed(w)
	local id, paidAt, endedAt = ride.id, ride.paidAt, ride.endedAt
	ok(endedAt and endedAt >= paidAt, "it says when it ended")
	r = w:reload(r)
	w:advance(5)
	local again = r.W.ride
	ok(again and again.id == id, "the ride is remembered")
	eq(again.state, "declined") eq(again.paid, S.FARE) eq(again.paidAt, paidAt) eq(again.endedAt, endedAt)
	ok(not r.W.RideActive(), "and it is over")
	T.clean(w)
end)

test("v300 a paid ride that failed: half an hour after the gold it is forgotten", function()
	local w = T.newWorld()
	local r = failed(w)
	r.W.db.ride.paidAt = r.W.db.ride.paidAt - 1801
	r = w:reload(r)
	w:advance(5)
	eq(r.W.ride, nil)
	T.clean(w)
end)
