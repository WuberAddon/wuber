-- Wuber Eats E4, the stars after a delivery (Wuber/Eats/Handover.lua; since 3.0.0 no page asks for them, older versions still send them): no rating before the
-- delivery; the rating t goes to the Mage only after this client saw the trade complete or the buyer tapped "I got it",
-- once per order; the Mage keeps a small tally (WuberDB.eats: no positions, no names); and an Eats order never counts as a
-- ride (W.AddTrip is never called by Eats: the ride totals, levels and streaks stay as they were).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats stars"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function have(c, name)
	local Eats = c.W.Eats
	local there = type(Eats) == "table" and type(Eats[name]) == "function"
	ok(there, "Eats." .. name .. " is there")
	return there
end

test("eats stars: contract (UI.Eats.Handover: registered, deps, header, public names)", function()
	local W, w = T.contract("UI.Eats.Handover", "tests/v3_slots_eats/trade_test.lua", { -- (3.0.0: the page asks for no stars; that file tests it)
		["W.Eats.TargetPill"] = "function", ["W.Eats.TargetMacro"] = "function", ["W.Eats.Rate"] = "function",
		["W.Eats.Rated"] = "function", ["W.Eats.HANDOVER_WORDS"] = "table",
	})
	T.clean(w)
end)

test("eats stars: no rating before the delivery", function()
	local w, m, b, id = E.accepted()
	if not (id and have(b, "Rate")) then T.clean(w) return end
	local Eb = b.W.Eats
	eq(Eb.Rate(id, 5), false, "no rating while the order is open")
	eq(#E.sent(w, BUYER, "t"), 0, "no t sent")
	if T.HAVE_UI then
		local card = E.card(b, 320)
		ok(card and not E.says(card, "Rate your delivery"), "no star prompt")
	end
	-- a trade that proves nothing (the counts are secret, the game's "trade complete" line unknown) allows no rating
	b:secret("GetItemCount")
	b.env.ERR_TRADE_COMPLETE = "(another text)"
	E.trade(w, m, b)
	eq(Eb.Rate(id, 5), false, "no rating: this client saw no delivery")
	eq(#E.sent(w, BUYER, "t"), 0, "still no t")
	T.clean(w)
end)

test("eats stars: after a trade this client saw: one rating, sent once; the Mage keeps the tally", function()
	local w, m, b, id = E.accepted()
	if not (id and have(b, "Rate")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	E.trade(w, m, b)
	if T.HAVE_UI then
		local card = E.card(b, 320)
		ok(card and not E.says(card, "Rate your delivery"), "nobody is asked for stars (3.0.0); a rating from an older version counts as before")
		ok(card and E.text(card.shop.holder.wuberStrip.again.label):find(b.W.L["Order again"], 1, true) == 1, "Order again")
	end
	eq(Eb.Rate(id, 4, 1), true, "the buyer rates 4 stars with a tag")
	eq(Eb.Rate(id, 5), false, "once per order")
	eq(Eb.Rated(id), 4, "the stars given")
	w:advance(1)
	local t = E.sent(w, BUYER, "t")
	eq(#t, 1, "one t")
	eq(t[1] and t[1][5], id, "for this order")
	eq(t[1] and t[1][6], "4", "4 stars")
	eq(t[1] and t[1][7], "1", "the tag")
	local tally = Em.Tally()
	eq(tally.delivered, 1, "the Mage: one delivered")
	eq(tally.verified, 1, "the Mage: one verified (its own client saw the trade)")
	eq(tally.stars, 4, "the stars' sum")
	eq(tally.rated, 1, "one rating")
	eq(Eb.Tally().got, 1, "the buyer: one received")
	-- what is saved: counts and pairs only (no positions, no order ids)
	for _, k in ipairs(E.keys(m.W.db.eats)) do
		ok(k == "delivered" or k == "verified" or k == "stars" or k == "rated" or k == "got" or k == "pairs" or k:sub(1, 6) == "pairs.", "only counts and pairs are saved: " .. k)
	end
	T.clean(w)
end)

test("eats stars: after I got it: rating allowed; the Mage counts it verified once it is rated", function()
	local w, m, b, id = E.accepted()
	if not (id and have(b, "Rate")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	eq(Eb.GotIt(id), true, "I got it (nothing traded that the client could read)")
	w:advance(1)
	eq((Em.Tally().verified or 0), 0, "I got it alone does not verify")
	eq(Eb.Rate(id, 5), true, "then a rating")
	w:advance(1)
	eq(Em.Tally().verified, 1, "I got it plus a rating verifies (design section 9)")
	eq(Em.Tally().delivered, 1, "one delivered")
	-- a second t for the same order counts nothing
	Eb.Send(MAGE, "t", { id = id, stars = 5 })
	w:advance(1)
	eq(Em.Tally().rated, 1, "one rating per order")
	T.clean(w)
end)

test("eats stars: an Eats order never counts as a ride (W.AddTrip never called; W.Stats unchanged)", function()
	local w, m, b, id = E.accepted()
	if not (id and have(b, "Rate")) then T.clean(w) return end
	local calls = 0
	for _, c in ipairs({ m, b }) do
		local orig = c.W.AddTrip
		c.W.AddTrip = function(...) calls = calls + 1 return orig(...) end
	end
	local ridesB, ridesM = b.W.Stats().rides, m.W.Stats().rides
	E.trade(w, m, b)
	b.W.Eats.Rate(id, 5)
	w:advance(2)
	eq((b.W.Eats.Order(id) or {}).state, "delivered", "the order was delivered")
	eq(calls, 0, "W.AddTrip never called by Eats")
	eq(b.W.Stats().rides, ridesB, "the buyer's rides unchanged")
	eq(m.W.Stats().rides, ridesM, "the Mage's rides unchanged")
	T.clean(w)
end)

test("eats stars: Order again places the same order with the same Mage", function()
	local w, m, b, id = E.accepted()
	if not (id and have(b, "Rate")) then T.clean(w) return end
	E.trade(w, m, b)
	if not T.HAVE_UI then T.clean(w) return end
	local card = E.card(b, 320)
	local strip = card and card.shopHolder and card.shopHolder.wuberStrip
	ok(strip and strip.again and H.visible(strip.again), "Order again shows")
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	w:advance(31)
	if strip and strip.again then b:click(strip.again) end -- direct-click: the console/card is built in a bare test holder (stacked copies at CENTER); the test pins the button's own OnClick
	w:advance(1)
	local o = b.W.Eats.MyOrder() or {}
	ok(o.id ~= id and o.state == "waiting", "a new order waits on the Mage")
	eq(o.mage, b.W.Key(MAGE), "the same Mage")
	T.clean(w)
end)
