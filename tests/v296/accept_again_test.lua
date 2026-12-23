-- 2.9.6, a second "accepted" for the same ride (a request sent again is answered again): it may only lower what is due. A raincheck
-- taken, a ride without a fare and the WUBER HOUR lock stay as the first one said.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 accept again"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- a rider whose request (ride "rideXa") waits for the driver's answer; more: fields of the ride
local function waiting(price, more)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Undercity" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W
	local t = W.Now()
	W.ride = { id = "rideXa", driver = ANITA, addr = ANITA, driverKey = W.Key(ANITA), service = ANITA, dest = "Undercity",
		price = price, state = "requesting", at = t, changed = t }
	for k, v in pairs(more or {}) do W.ride[k] = v end
	W.db.tipPct = 0
	return w, r, function(...) d.W.SendTo(TESTCHAR, "A", "rideXa", ...) w:advance(1) end
end
local function land(r) r.W.ride.state = "arrived" end

test("296 accept again: a raincheck that was taken stays taken", function()
	for _, cover in ipairs({ 30000, 20000 }) do
		local w, r, accept = waiting(30000, { voucher = "AAAAAAAA", voucherCover = cover })
		accept(30000, 5, "1")
		local due = 30000 - cover
		eq(r.W.ride.price, due, "the raincheck covers its part")
		accept(30000, 5, "1")
		eq(r.W.ride.price, due, "the same answer again changes nothing")
		land(r)
		accept(30000, 5)
		eq(r.W.ride.price, due, "nor does one without it")
		eq(r.W.ride.voucherTaken, true, "still taken")
		eq(r.W.ride.voucherRefused, nil, "and not refused")
		T.clean(w)
	end
end)

test("296 accept again: a raincheck refused at first and taken by a later answer lowers the fare", function()
	local w, r, accept = waiting(30000, { voucher = "AAAAAAAA", voucherCover = 30000 })
	accept(30000, 5)
	eq(r.W.ride.price, 30000, "refused: the whole fare")
	eq(r.W.ride.voucherRefused, true, "refused")
	accept(30000, 5, "1")
	eq(r.W.ride.price, 0, "taken after all")
	eq(r.W.ride.voucherTaken, true, "taken")
	T.clean(w)
end)

test("296 accept again: a ride without a fare stays without one", function()
	local w, r, accept = waiting(5000)
	accept(0, 5)
	eq(r.W.ride.price, 0, "covered by the driver")
	accept(5000, 5)
	eq(r.W.ride.price, 0, "still covered")
	T.clean(w)
end)

test("296 accept again: the WUBER HOUR lock stays, and the total the rider was shown with it", function()
	local w, r, accept = waiting(6700)
	accept(6700, 5, "", "1")
	eq(r.W.ride.wuberHour, true, "locked")
	land(r)
	r.W.SetBaller(true)
	local total = r.W.UI.PayTotal(r.W.ride)
	accept(6700, 5)
	eq(r.W.ride.wuberHour, true, "still locked")
	eq(r.W.UI.PayTotal(r.W.ride), total, "the same total")
	T.clean(w)
end)

test("296 accept again: a lower fare counts, a higher one does not; the first answer works as before", function()
	local w, r, accept = waiting(9000)
	accept(8000, 5)
	eq(r.W.ride.price, 8000, "the first answer may cut the asked price")
	eq(r.W.ride.wuberHour, nil, "no lock when none was sent")
	accept(7000, 5)
	eq(r.W.ride.price, 7000, "a later one too")
	accept(9000, 5)
	eq(r.W.ride.price, 7000, "but never back up")
	ok(r.W.ride.acceptedAt, "accepted")
	T.clean(w)
end)
