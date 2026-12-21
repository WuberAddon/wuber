-- Wuber Eats E3, one order end to end on both sides (Wuber/Eats/Order.lua), two windows: the buyer orders from a Mage it
-- heard (the o message carries the zone only, never a position), the Mage accepts or declines, no answer in
-- EATS.ANSWER_WAIT is "No answer from this Mage", either side cancels (x), Eats switched off on either side cancels
-- politely ("Your Mage switched Eats off"), a /reload mid-order ends it cleanly (orders live in memory only, nothing is
-- saved), and the contract for later Eats work: Eats.Order(id), EATS "accepted" / "ended" / "delivered" and
-- Eats.MarkDelivered(id, how) (once per order id). Loaded by tests/run.lua with its helper table T;
-- lua tests/run.lua "eats order flow"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

-- a Mage delivering with 40 water and 20 food, and a buyer (a Warrior) that heard its beacon
local function two()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	local Em = m.W.Eats
	if type(Em) == "table" and type(Em.SignUp) == "function" then
		Em.SignUp()
		Em.SetDelivering(true)
	end
	w:advance(3)
	return w, m, b
end

local function have(c, name)
	local Eats = c.W.Eats
	local there = type(Eats) == "table" and type(Eats[name]) == "function"
	ok(there, "Eats." .. name .. " is there")
	return there
end

-- the O messages of one sub-letter a player sent (field lists: f[3] the sub-letter, f[5] the order id)
local function sent(w, from, sub)
	local out = {}
	for _, e in ipairs(T.msgs(w, "O", from)) do
		local f = T.fields(e)
		if f[3] == sub then out[#out + 1] = f end
	end
	return out
end

local function order(w, m, b, rows)
	local id, why = b.W.Eats.PlaceOrder(b.W.Key(MAGE), rows or { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } })
	w:advance(1)
	return id, why
end

test("eats order flow: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Order", "tests/eats/order_flow_test.lua", {
		["W.Eats.PlaceOrder"] = "function", ["W.Eats.AcceptOrder"] = "function", ["W.Eats.DeclineOrder"] = "function",
		["W.Eats.CancelOrder"] = "function", ["W.Eats.Order"] = "function", ["W.Eats.MyOrder"] = "function",
		["W.Eats.Offers"] = "function", ["W.Eats.MarkDelivered"] = "function", ["W.Eats.Silent"] = "function",
	})
	T.clean(w)
end)

test("eats order flow: order -> accept: accepted on both sides; the o message carries the zone only", function()
	local w, m, b = two()
	if not have(b, "PlaceOrder") then T.clean(w) return end
	local Eb, Em = b.W.Eats, m.W.Eats
	local id = order(w, m, b)
	ok(type(id) == "string", "the order went out")
	local os = sent(w, BUYER, "o")
	eq(#os, 1, "one o message")
	local f = os[1] or {}
	eq(#f, 9, "o has id, zone, rows, level, rest: no position field")
	eq(f[6], tostring(b.env.C_Map.GetBestMapForUnit("player")), "the zone's map id")
	eq(f[7], "wx2,fx1", "the rows")
	local bo = Eb.Order(id) or {}
	eq(bo.state, "waiting", "the buyer waits")
	local offers = Em.Offers()
	eq(#offers, 1, "the Mage sees one offer")
	local mo = offers[1] or {}
	eq(mo.id, id, "the same id")
	eq(mo.buyer, m.W.Key(BUYER), "from the buyer (the sender the game reported)")
	eq(mo.fee, 5000, "the Mage's fee")
	eq(Em.AcceptOrder(id), true, "the Mage accepts")
	w:advance(1)
	eq(#sent(w, MAGE, "a"), 1, "one a message")
	bo = Eb.Order(id) or {}
	eq(bo.state, "accepted", "accepted on the buyer's side")
	ok(type(bo.acceptedAt) == "number", "acceptedAt on the buyer's side")
	eq(bo.mage, b.W.Key(MAGE), "the Mage's key")
	eq(bo.fee, 5000, "the fee the beacon said")
	eq((Em.Order(id) or {}).state, "accepted", "accepted on the Mage's side")
	local n, last = E.fired(b, "EATS")
	ok(n > 0, "EATS fired")
	local acc = false
	for _, x in ipairs(b.fired) do if x.name == "EATS" and x.args[1] == "accepted" and x.args[2] == id then acc = true end end
	ok(acc, "EATS accepted <id> fired on the buyer's side")
	-- delivered once per order id
	eq(Em.MarkDelivered(id, "trade"), true, "MarkDelivered")
	eq(Em.MarkDelivered(id, "trade"), false, "only once per id")
	local dn = 0
	for _, x in ipairs(m.fired) do if x.name == "EATS" and x.args[1] == "delivered" and x.args[2] == id then dn = dn + 1 end end
	eq(dn, 1, "EATS delivered fired once")
	T.clean(w)
end)

test("eats order flow: decline; no answer in 45 s is 'No answer from this Mage'", function()
	local w, m, b = two()
	if not have(b, "PlaceOrder") then T.clean(w) return end
	local Eb, Em = b.W.Eats, m.W.Eats
	local id = order(w, m, b)
	eq(Em.DeclineOrder(id), true, "the Mage declines")
	w:advance(1)
	eq((Eb.Order(id) or {}).state, "declined", "declined on the buyer's side")
	eq(#Em.Offers(), 0, "the offer is gone")
	w:advance(Eb.EATS.CANCEL_WAIT + 1)
	local id2 = order(w, m, b)
	ok(type(id2) == "string", "a new order after a decline")
	w:advance(Eb.EATS.ANSWER_WAIT + 1)
	eq((Eb.Order(id2) or {}).state, "noanswer", "no answer in 45 s")
	eq(Eb.StatusText and Eb.StatusText(Eb.Order(id2)), b.W.L["No answer from this Mage"], "the line")
	eq(#Em.Offers(), 0, "the Mage's offer went too")
	T.clean(w)
end)

test("eats order flow: cancel by the buyer and by the Mage", function()
	local w, m, b = two()
	if not have(b, "PlaceOrder") then T.clean(w) return end
	local Eb, Em = b.W.Eats, m.W.Eats
	local id = order(w, m, b)
	Em.AcceptOrder(id)
	w:advance(1)
	eq(Eb.CancelOrder(id), true, "the buyer cancels")
	w:advance(1)
	eq((Eb.Order(id) or {}).state, "cancelled", "cancelled on the buyer's side")
	eq((Em.Order(id) or {}).state, "bcancel", "the Mage hears it")
	eq(#sent(w, BUYER, "x"), 1, "one x")
	w:advance(Eb.EATS.CANCEL_WAIT + 1)
	local id2 = order(w, m, b)
	Em.AcceptOrder(id2)
	w:advance(1)
	eq(Em.CancelOrder(id2, "c"), true, "the Mage cancels")
	w:advance(1)
	eq((Eb.Order(id2) or {}).state, "mcancel", "the buyer hears it")
	eq(Eb.StatusText(Eb.Order(id2)), b.W.L["Your Mage cancelled the order"], "the line")
	T.clean(w)
end)

test("eats order flow: Eats off on either side mid-order cancels with the polite line", function()
	local w, m, b = two()
	if not have(b, "PlaceOrder") then T.clean(w) return end
	local Eb, Em = b.W.Eats, m.W.Eats
	local id = order(w, m, b)
	Em.AcceptOrder(id)
	w:advance(1)
	m:slash("/wuber eats off")
	w:advance(1)
	eq((Eb.Order(id) or {}).state, "off", "the buyer's order ended")
	eq(Eb.StatusText(Eb.Order(id)), b.W.L["Your Mage switched Eats off"], "the polite line")
	m:slash("/wuber eats on")
	Em.SetDelivering(true)
	w:advance(3)
	local id2 = order(w, m, b)
	ok(type(id2) == "string", "ordered again")
	Em.AcceptOrder(id2)
	w:advance(1)
	b:slash("/wuber eats off")
	w:advance(1)
	eq((Em.Order(id2) or {}).state, "bcancel", "the buyer switching off ends the Mage's order")
	T.clean(w)
end)

test("eats order flow: a /reload mid-order ends it cleanly; nothing about an order is saved", function()
	local w, m, b = two()
	if not have(b, "PlaceOrder") then T.clean(w) return end
	local id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	for _, k in ipairs(E.keys(b.W.db)) do ok(not k:lower():find("order"), "no order in WuberDB: " .. k) end
	b = w:reload(b)
	T.settle(w)
	eq(b.W.Eats.Order(id), nil, "not restored after a reload")
	eq(b.W.Eats.MyOrder(), nil, "no live order")
	-- the Mage's next message about it is answered with a cancel, and the Mage's order ends with a line
	m.W.Eats.Send(BUYER, "m", { id = id, stage = "r" })
	w:advance(2)
	eq((m.W.Eats.Order(id) or {}).state, "bcancel", "the Mage's order ends")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats order flow: ranked order accept rule (RANKS on) and B4 fee sync", function()
	local w, m, b = two()
	if not have(b, "PlaceOrder") then T.clean(w) return end
	local Eb, Em = b.W.Eats, m.W.Eats
	-- B4: change the fee, order 1 second later, both sides have the same fee
	Em.SetFee(10000)
	w:advance(1)
	local idFee = order(w, m, b)
	ok(type(idFee) == "string", "order after fee change")
	eq((Eb.Order(idFee) or {}).fee, 10000, "buyer sees new fee 10000")
	eq((Em.Order(idFee) or {}).fee, 10000, "Mage sees same fee 10000")
	Em.DeclineOrder(idFee)
	w:advance(Eb.EATS.CANCEL_WAIT + 1)

	-- Ranked order with Eats.RANKS = true: Mage has rank 1 (5350) in bags and knows rank 5 water (spell 10138), not rank 7 (10140)
	m.env.IsPlayerSpell = function(id) return id == 133 or id == 10138 end
	Em.RANKS = true
	-- Order rank 5 (8077) even though Mage only has rank 1 (5350) in bags: offered, not declined!
	local idOk = order(w, m, b, { { item = 8077, stacks = 1 } })
	ok(type(idOk) == "string", "ranked order sent")
	eq((Eb.Order(idOk) or {}).state, "waiting", "offered when Mage can make rank 5")
	eq(#Em.Offers(), 1, "Mage sees the ranked offer")
	Em.DeclineOrder(idOk)
	w:advance(Eb.EATS.CANCEL_WAIT + 1)

	-- Order rank 7 (8079) which Mage cannot make and does not have in bags: declined with "s"
	local idNo = order(w, m, b, { { item = 8079, stacks = 1 } })
	ok(type(idNo) == "string", "rank 7 order sent")
	eq((Eb.Order(idNo) or {}).state, "stock", "declined with s when Mage cannot make rank 7")

	-- Bag-only rank edge case: Mage holds 1 bottle of rank 7 (8079) they cannot conjure, buyer orders 2 stacks (40): declined with "s"
	w:advance(Eb.EATS.CANCEL_WAIT + 1)
	m:setBag(8079, 1)
	local idBag = order(w, m, b, { { item = 8079, stacks = 2 } })
	ok(type(idBag) == "string", "bag-only rank 7 multi-stack order sent")
	eq((Eb.Order(idBag) or {}).state, "stock", "declined with s when Mage only has 1 of bag-only rank 7")
	Em.RANKS = false
	T.clean(w)
end)
