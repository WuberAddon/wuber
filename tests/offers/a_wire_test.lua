-- Offers in the app, step 1: the driver reads field 8 of R as the rider's offer (copper). Nothing sends it yet;
-- an R without it is read as before. Never trust the wire: a number clamped to 0..MAX_PRICE, anything else is no offer.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local BOB, CAL = T.BOB, T.CAL

-- a driver (net only) with an R from Cal; text is the whole R
local function incoming(text)
	local w = T.newWorld()
	local d = T.driver(w, BOB, { netOnly = true })
	T.settle(w)
	T.goOnline(d)
	w:inject(CAL, text, "WHISPER", d)
	w:advance(0.5)
	local r = d.W.incoming[1]
	return w, d, r
end

test("offers wire: heardRequest reads field 8 as ride.offer and drops a non-number", function()
	local base = "R~1~AbCdEf~Ratchet~10000~0~1~2.4.8"
	local w, d, r = incoming(base)
	ok(r ~= nil, "the request is listed")
	eq(r and r.offer, nil, "no field 8: no offer (an R as sent today)")
	T.clean(w)
	w, d, r = incoming(base .. "~~7000")
	ok(r ~= nil, "listed")
	eq(r and r.offer, 7000, "empty raincheck field, then the offer")
	eq(r and r.voucher, nil, "no raincheck")
	eq(r and r.price, 10000, "field 3 stays the price the rider saw")
	T.clean(w)
	w, d, r = incoming(base .. "~Ab12Cd34~7000")
	eq(r and r.offer, 7000, "with a raincheck")
	eq(r and r.voucher, "Ab12Cd34", "the raincheck is still read")
	T.clean(w)
	w, d, r = incoming(base .. "~~lots")
	ok(r ~= nil, "listed")
	eq(r and r.offer, nil, "text is no offer")
	T.clean(w)
	w, d, r = incoming(base .. "~~")
	eq(r and r.offer, nil, "empty is no offer")
	T.clean(w)
	w, d, r = incoming(base .. "~~100000000")
	eq(r and r.offer, 99999999, "a number over the highest price is clamped to it")
	T.clean(w)
	w, d, r = incoming(base .. "~~999999999999")
	ok(r ~= nil, "listed")
	ok(r and (r.offer == nil or r.offer == 99999999), "an absurd number is no offer or the highest price")
	T.clean(w)
	w, d, r = incoming(base .. "~~-5")
	eq(r and r.offer, nil, "a negative number is no offer")
	T.clean(w)
end)

test("offers wire: the worst-case R with an offer is at most 250 bytes", function()
	local w = T.newWorld()
	local d = T.driver(w, BOB, { netOnly = true })
	T.settle(w)
	local W = d.W
	local long = string.rep("W", 80)
	local text = W.Encode("R", "AbCdEf", long, 99999999, 3, 9999, "2.4.8-rc1", "Ab12Cd34", 99999999)
	ok(#text <= 250, "at most 250 bytes: " .. #text)
	local kind, _, f = W.Decode(text)
	eq(kind, "R", "reads back as R")
	eq(f and #f, 8, "eight fields")
	eq(f and f[8], "99999999", "the offer is intact")
	T.clean(w)
end)
