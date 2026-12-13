-- Money 265, group A: a free coupon ride and the coupon book size.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local DRIVER, RIDER = "Ana Smith", "Wuber TestCharacter"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function scene()
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK" })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	local s = { w = w, d = d, r = r, accepts = {} }
	local accept = d.W.AcceptRequest
	d.W.AcceptRequest = function(...)
		s.accepts[#s.accepts + 1] = { ... }
		return accept(...)
	end
	d.W.Drive.SetOpen(true)
	w:advance(8)
	return s
end

test("money 265: a free coupon ride is quoted at 0g to the rider", function()
	local s = scene()
	local w, DR = s.w, s.d.W.Drive
	if not DR.IssueCoupon then
		ok(true, "no coupons in this version")
		T.clean(w)
		return
	end
	ok(DR.IssueCoupon(RIDER), "coupon issued to the rider")
	ok(s.r.W.RequestRide(key(DRIVER)), "requested")
	w:advance(9)
	local c = DR.customers[key(RIDER)]
	ok(c and c.wuberRide, "the driver took the Wuber ride")
	eq(c.price, 0, "the driver's card shows nothing due")
	local a = s.accepts[#s.accepts]
	ok(a, "the driver accepted")
	local sent = a and a[4]
	local rp = s.r.W.ride and s.r.W.ride.price
	local msg = string.format("sent %s, rider shows %s", tostring(sent), tostring(rp))
	ok((tonumber(sent) or 0) == 0 or (tonumber(rp) or 0) == 0, "a free ride is not quoted at a fare: " .. msg)
	ok((tonumber(rp) or 0) == 0, "the rider sees a free ride: " .. msg)
	T.clean(w)
end)

-- The rider asks again (her R resent after 8 s, the first A late): the repeated A says free too.
test("money 265: a free coupon ride is still quoted at 0g when the rider asks again", function()
	local s = scene()
	local w, DR = s.w, s.d.W.Drive
	if not DR.IssueCoupon then
		ok(true, "no coupons in this version")
		T.clean(w)
		return
	end
	ok(DR.IssueCoupon(RIDER), "coupon issued to the rider")
	ok(s.r.W.RequestRide(key(DRIVER)), "requested")
	w:advance(9)
	local ride = s.r.W.ride
	ok(ride and ride.id, "the rider has the ride")
	eq(tonumber(ride and ride.price), 0, "the first quote is free")
	-- the same request again, as the rider's resend carries it
	s.r.W.SendTo(DRIVER, "R", ride.id, ride.destWire or ride.dest, ride.fare or 5000, 0, 0, s.r.W.VERSION)
	w:advance(3)
	eq(tonumber(s.r.W.ride and s.r.W.ride.price), 0, "the repeated quote is free too")
	T.clean(w)
end)

-- The shape a 2.6.5 driver now sends for a covered fare (A with price 0), sent raw by the driver
-- window: a rider of any version must take it without trouble (2.6.4 clamps it to the lowest fare;
-- 2.6.5 shows a free ride). Run on both versions.
test("money 265: a rider takes a covered-fare quote of 0 from a driver without error", function()
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK" })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	d.W.AcceptRequest = function(id, eta, buyer)
		return d.W.SendTo(RIDER, "A", id, 0, 5)
	end
	d.W.Drive.SetOpen(true)
	w:advance(8)
	ok(r.W.RequestRide(key(DRIVER)), "requested")
	w:advance(9)
	local ride = r.W.ride
	ok(ride and r.W.RideActive(), "the ride is on")
	local p = ride and tonumber(ride.price)
	ok(p == 0 or p == r.W.MIN_PRICE, "the quote is a free ride or the lowest fare, got " .. tostring(p))
	T.clean(w)
end)

-- The saved coupon list: a driver hands them out one at a time by hand, and every outstanding
-- coupon must be kept, so the 500 is a soft size: only redeemed coupons older than 90 days go.
test("money 265: the saved coupon list keeps every outstanding coupon and drops old redeemed ones", function()
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR = d.W.Drive
	if not DR.IssueCoupon then
		ok(true, "no coupons in this version")
		T.clean(w)
		return
	end
	local function nm(prefix, i)
		local s = ""
		repeat s = string.char(97 + i % 26) .. s i = math.floor(i / 26) until i == 0
		return prefix .. s
	end
	for i = 1, 40 do
		ok(DR.IssueCoupon(nm("Olda", i)), "old " .. i)
	end
	local list = DR.CouponList()
	for _, rec in pairs(list) do
		rec.state, rec.redeemedAt, rec.redeemedOn = "redeemed", 1, "r"
	end
	local n = 0
	for i = 1, 520 do
		if DR.IssueCoupon(nm("Newb", i)) then n = n + 1 end
	end
	local count, outstanding, oldLeft = 0, 0, 0
	for _, rec in pairs(DR.CouponList()) do
		count = count + 1
		if rec.state == "available" then outstanding = outstanding + 1 end
		if rec.state == "redeemed" and rec.redeemedAt == 1 then oldLeft = oldLeft + 1 end
	end
	eq(outstanding, n, "every outstanding coupon is still there")
	eq(oldLeft, 0, "redeemed coupons older than 90 days are gone once the list is over its size")
	T.clean(w)
end)
