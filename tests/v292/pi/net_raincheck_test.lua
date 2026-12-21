-- 20261220-094442-H-Wuber-Net-Raincheck-lua
local T = ...
local test = T.test

local function paidFailedRide()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { netOnly = true })
	local r = T.rider(w, T.TESTCHAR, { money = 100000 })
	r.W.VERSION = "2.3.0"
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	assert(d.W.AcceptRequest(ride.id, 5), "accepted")
	w:group({ T.ANITA, T.TESTCHAR })
	w:advance(1)
	w:move(T.ANITA, "Orgrimmar")
	w:advance(1)
	assert(w:openTrade(w:player(T.ANITA), w:player(T.TESTCHAR)), "a trade opens")
	w:tradeMoney(w:player(T.TESTCHAR), ride.price)
	w:tradeAccept(w:player(T.ANITA))
	w:tradeAccept(w:player(T.TESTCHAR))
	w:advance(6)
	assert(r.W.CancelRide(), "the ride ends before arrival")
	w:advance(1)
	return w, d, r, ride
end

test("pitrickle Raincheck.Ask accepts a ride table like CanAsk", function()
	local w, d, r, ride = paidFailedRide()
	T.ok(r.W.Raincheck.CanAsk(ride), "CanAsk accepts the ride table")
	T.eq(r.W.Raincheck.Ask(ride), true, "Ask should accept the ride table too")
	T.clean(w)
end)
