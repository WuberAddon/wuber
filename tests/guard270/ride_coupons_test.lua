-- Guard tests for 2.6.5: Ride coupons (issue, keep per account, marked paid on arrival).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("guard270: issuing a ride coupon stores it per account so another Warlock on the same account honours it", function()
	local w = T.newWorld()
	local d1 = T.driver(w, T.ANITA)
	T.settle(w)

	local issued, rec = d1.W.Drive.IssueCoupon(T.BOB)
	ok(issued, "IssueCoupon succeeds for a rider")
	eq(rec and rec.state, "available", "new coupon starts in available state")
	eq(d1.W.Drive.CouponState(T.BOB), "available", "CouponState reports available on issuing Warlock")

	-- Account-wide WuberDB.coupons is shared across characters on the same account
	local savedCoupons = d1.W.db.coupons
	ok(type(savedCoupons) == "table" and type(savedCoupons.list) == "table", "coupons ledger is stored in account-wide WuberDB.coupons")

	-- Second Warlock loads with the same account WuberDB.coupons
	local d2 = T.driver(w, T.ANA)
	T.settle(w)
	d2.W.db.coupons = savedCoupons
	eq(d2.W.Drive.CouponState(T.BOB), "available", "second Warlock on the same account sees the rider's available coupon")
	T.clean(w)
end)

test("guard270: a rider with an available coupon is quoted zero and marked paid automatically on arrival", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.BOB)
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(2)

	-- Issue coupon before the ride
	ok(d.W.Drive.IssueCoupon(T.BOB), "setup: issue coupon to Bob")
	eq(d.W.Drive.CouponState(T.BOB), "available", "setup: coupon is available")

	-- Rider requests and driver accepts
	T.requestVia(r, "anita lift")
	w:advance(6)

	local c = d.W.Drive.customers[key(T.BOB)]
	ok(c ~= nil, "setup: Bob is in the driver's queue")
	eq(c.price, 0, "coupon sets the due fare to 0 copper")
	eq(c.coupon, "available", "queue row records the available coupon")

	-- Rider arrives -> coupon auto-redeems and marks the ride paid at 0c
	d.W.Drive.SetState(c, "arrived")
	w:advance(1)
	eq(d.W.Drive.CouponState(T.BOB), "redeemed", "coupon transitions to redeemed on arrival")
	ok(c.state == "paid" or c.state == "done", "rider is automatically marked paid on arrival (state=" .. tostring(c.state) .. ")")
	T.clean(w)
end)

test("guard270: issuing a coupon on a current ride does not waive that same ride's fare", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.BOB)
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(2)

	T.requestVia(r, "anita lift")
	w:advance(6)
	local c = d.W.Drive.customers[key(T.BOB)]
	ok(c ~= nil, "setup: Bob is in the queue")
	local reqId = d.W.Drive.CouponReqId(c)

	-- Issue a coupon for their NEXT ride (passing skipReq = current reqId)
	ok(d.W.Drive.IssueCoupon(T.BOB, reqId), "issue coupon with skipReq for current ride")
	local dec = d.W.Drive.CouponDecide(d.W.Drive.CouponEntry(T.BOB), {
		surface = "queue", service = "summon", reqId = reqId, completed = true,
	})
	eq(dec.zeroDue, false, "coupon issued on the current ride does not waive this ride's fare")
	eq(dec.autoRedeem, false, "coupon issued on the current ride does not auto-redeem on this ride")
	T.clean(w)
end)

test("guard270: cancelling an available coupon restores the rider's full fare", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.BOB)
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(2)

	ok(d.W.Drive.IssueCoupon(T.BOB), "setup: issue coupon")
	T.requestVia(r, "anita lift")
	w:advance(6)

	local c = d.W.Drive.customers[key(T.BOB)]
	ok(c ~= nil, "setup: Bob is in queue")
	eq(c.price, 0, "setup: coupon zeroed the fare")

	ok(d.W.Drive.CancelCoupon(T.BOB), "CancelCoupon succeeds")
	eq(d.W.Drive.CouponState(T.BOB), nil, "cancelled coupon is removed from ledger")
	eq(c.price, 10000, "cancelling the coupon restores the full 1g fare on the live queue row")
	eq(c.coupon, nil, "queue row no longer shows a coupon")
	T.clean(w)
end)
