-- Wuber Eats 2.6.4 step 09b: one counted Eats rating per (buyer, Mage) pair per day (Wuber/Eats/Handover.lua).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats rating limit"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, BUYER2, MAGE2 = T.ANA, T.BEA, "Cid", "Dan"

local function placeAndDeliver(w, m, b, byGotIt)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	w:advance(31)
	local id = b.W.Eats.PlaceOrder(b.W.Key(m.player.name), { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } })
	w:advance(1)
	ok(id, "order placed")
	ok(m.W.Eats.AcceptOrder(id), "order accepted")
	w:advance(1)
	if byGotIt then
		ok(b.W.Eats.GotIt(id), "buyer tapped I got it")
		w:advance(1)
	else
		E.trade(w, m, b)
	end
	return id
end

local function setClock(c, now)
	local realTime = c.env.time
	c.env.time = function(t)
		if t then return realTime(t) end
		return now
	end
end

test("eats rating limit: two delivered orders from same buyer on same day count once", function()
	local w, m, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	E.trade(w, m, b)
	eq(b.W.Eats.Rate(id1, 5), true, "first order rated 5")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 1, "first rating counted")
	eq(m.W.Eats.Tally().stars, 5, "first stars counted")

	local id2 = placeAndDeliver(w, m, b)
	eq(b.W.Eats.Rate(id2, 2), true, "buyer can still rate second order")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 1, "second rating same day ignored")
	eq(m.W.Eats.Tally().stars, 5, "stars unchanged")
	T.clean(w)
end)

test("eats rating limit: same buyer counts again the next day", function()
	local w, m, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	local now = m.env.time()
	setClock(m, now)
	E.trade(w, m, b)
	eq(b.W.Eats.Rate(id1, 4), true, "day 1 rated 4")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 1, "day 1 counted")

	now = now + 86400
	setClock(m, now)
	local id2 = placeAndDeliver(w, m, b)
	eq(b.W.Eats.Rate(id2, 5), true, "day 2 rated 5")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 2, "next day rating counted")
	eq(m.W.Eats.Tally().stars, 9, "stars summed across days")
	T.clean(w)
end)

test("eats rating limit: different buyer on same day counts", function()
	local w, m, b1, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	local b2 = T.rider(w, BUYER2, { class = "WARRIOR" })
	T.settle(w)
	m.W.Eats.SetDelivering(false)
	w:advance(1)
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	E.trade(w, m, b1)
	eq(b1.W.Eats.Rate(id1, 5), true, "buyer 1 rated 5")
	w:advance(1)

	local id2 = placeAndDeliver(w, m, b2)
	eq(b2.W.Eats.Rate(id2, 3), true, "buyer 2 rated 3")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 2, "both buyers counted same day")
	eq(m.W.Eats.Tally().stars, 8, "stars summed for both buyers")
	T.clean(w)
end)

test("eats rating limit: second Mage character on same account counts same buyer on same day", function()
	local w, m1, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	E.trade(w, m1, b)
	eq(b.W.Eats.Rate(id1, 5), true, "first Mage rated 5")
	w:advance(1)
	eq(m1.W.Eats.Tally().rated, 1, "first Mage counted")

	-- second Mage character on the same account (shares WuberDB)
	local sharedDB = m1.env.WuberDB
	local m2 = E.mage(w, MAGE2, { saved = { Wuber = sharedDB } })
	T.settle(w)
	m2:setBag(5350, 40)
	m2:setBag(5349, 20)
	m2.W.Eats.SignUp()
	m2.W.Eats.SetDelivering(true)
	w:advance(3)
	local id2 = placeAndDeliver(w, m2, b)
	eq(b.W.Eats.Rate(id2, 4), true, "second Mage rated 4")
	w:advance(1)
	eq(m2.W.Eats.Tally().rated, 2, "second Mage counted same buyer same day")
	eq(m2.W.Eats.Tally().stars, 9, "stars summed across both Mage characters")
	T.clean(w)
end)

test("eats rating limit: direct Eats.Send t for second order same day is ignored", function()
	local w, m, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	E.trade(w, m, b)
	eq(b.W.Eats.Rate(id1, 5), true, "first order rated 5")
	w:advance(1)

	local id2 = placeAndDeliver(w, m, b)
	ok(b.W.Eats.Send(MAGE, "t", { id = id2, stars = 1 }), "direct t sent")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 1, "direct t for second order ignored")
	eq(m.W.Eats.Tally().stars, 5, "stars unchanged")
	T.clean(w)
end)

test("eats rating limit: after /reload same pair on same day is still ignored", function()
	local w, m, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	E.trade(w, m, b)
	eq(b.W.Eats.Rate(id1, 5), true, "first order rated 5")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 1, "counted before reload")

	m = w:reload(m)
	T.settle(w)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)

	local id2 = placeAndDeliver(w, m, b)
	eq(b.W.Eats.Rate(id2, 2), true, "second order rated after reload")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 1, "same pair still ignored after reload")
	eq(m.W.Eats.Tally().stars, 5, "stars unchanged after reload")
	T.clean(w)
end)

test("eats rating limit: prunes entries older than 7 days and non-numbers; keeps 6-day-old entries", function()
	local w, m, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	local now = m.env.time()
	setClock(m, now)
	m.W.db.eats = {
		pairs = {
			["ana|old"] = now - 8 * 86400,
			["ana|recent"] = now - 6 * 86400,
			["ana|bad"] = "not-a-number",
		},
	}
	E.trade(w, m, b)
	eq(b.W.Eats.Rate(id1, 5), true, "rating sent")
	w:advance(1)

	local pairsTbl = m.W.db.eats and m.W.db.eats.pairs
	eq(type(pairsTbl), "table", "pairs table exists")
	eq(pairsTbl["ana|old"], nil, "8-day-old entry pruned")
	eq(pairsTbl["ana|bad"], nil, "non-number entry pruned")
	ok(type(pairsTbl["ana|recent"]) == "number", "6-day-old entry kept")
	ok(type(pairsTbl[m.W.Key(MAGE) .. "|" .. m.W.Key(BUYER)]) == "number", "new entry recorded")
	T.clean(w)
end)

test("eats rating limit: broken pairs value (string) causes no error and rating counts", function()
	local w, m, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	m.W.db.eats = { pairs = "broken" }
	E.trade(w, m, b)
	eq(b.W.Eats.Rate(id1, 4), true, "rating sent")
	w:advance(1)
	eq(m.W.Eats.Tally().rated, 1, "rating counted despite broken pairs")
	eq(m.W.Eats.Tally().stars, 4, "stars counted")
	eq(type(m.W.db.eats.pairs), "table", "broken pairs replaced with table")
	T.clean(w)
end)

test("eats rating limit: ignored rating prints nothing and still verifies delivery", function()
	local w, m, b, id1 = E.accepted()
	if not id1 then T.clean(w) return end
	E.trade(w, m, b)
	eq(b.W.Eats.Rate(id1, 5), true, "first order rated 5")
	w:advance(1)

	local id2 = placeAndDeliver(w, m, b, true)
	eq(m.W.Eats.Tally().verified, 1, "second order not yet verified before rating")
	local mPrintsBefore, bPrintsBefore = #m.chatLines, #b.chatLines
	local mSentBefore, bSentBefore = #T.msgs(w, "O", MAGE), #T.msgs(w, "O", BUYER)
	eq(b.W.Eats.Rate(id2, 2), true, "buyer rates second order")
	w:advance(1)

	eq(m.W.Eats.Tally().rated, 1, "second rating ignored")
	eq(m.W.Eats.Tally().stars, 5, "stars unchanged")
	eq(m.W.Eats.Tally().verified, 2, "delivery still counted as verified")
	eq(#m.chatLines, mPrintsBefore, "nothing printed on Mage")
	eq(#b.chatLines, bPrintsBefore, "nothing printed on buyer")
	eq(#T.msgs(w, "O", MAGE), mSentBefore, "Mage sends no reply")
	eq(#T.msgs(w, "O", BUYER), bSentBefore + 1, "buyer only sends the t message")
	T.clean(w)
end)
