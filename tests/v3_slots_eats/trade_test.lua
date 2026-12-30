-- Version 3, slots-eats: the handover. The trade is the players' own: Wuber says who, what and how much, and sees what was handed over. That it
-- also puts the ordered stacks in is fill_test.lua's; where a case here is about goods put in by hand, Wuber cannot take anything out of
-- the bags (byHand). Every click is the player's own, on the words they read. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local TICK, WAIT = "ReadyCheck-Ready", "ReadyCheck-Waiting"

local function byHand(m) m:probeFail("C_Container.PickupContainerItem", "missing") end
local function count(text, what) return select(2, text:gsub(what:gsub("%-", "%%-"), "")) end
-- ordered: two stacks of water and one of food for 70s
local function onTheWay(more)
	local S = X.scene({ fee = 7000, two = more and { fee = 3000 } })
	X.sheet(S)
	X.press(S, S.b, "+", 1)
	X.press(S, S.b, "+", 2)
	X.press(S, S.b, "Order \194\183")
	S.w:advance(1)
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "control: on the way")
	S.id = S.b.W.Eats.MyOrder().id
	return S
end

test("v3 slots eats trade: each side reads its half, the right stacks put in by hand get their ticks, and only the players' own hands move gold", function()
	local S = onTheWay()
	byHand(S.m)
	local w, m, b = S.w, S.m, S.b
	ok(X.says(b, "Type 70s"), "the buyer reads the sum to type: " .. X.words(b))
	ok(X.says(m, "Right-click Bea Jones's portrait, then Trade."), "the Mage reads how: " .. X.words(m))
	ok(w:openTrade(m, b), "control: the trade opens")
	w:advance(0.5)
	eq(count(X.words(m), WAIT), 2, "nothing in yet: two rows wait")
	w:tradeItem(m, 1, X.WATER, 20)
	w:advance(0.3)
	eq(count(X.words(m), TICK), 0, "one of two stacks of water is not all of it")
	w:tradeItem(m, 2, X.WATER, 20)
	w:advance(0.3)
	eq(count(X.words(m), TICK), 1, "both: ticked")
	w:tradeItem(m, 3, X.FOOD, 5)
	w:advance(0.3)
	eq(count(X.words(m), TICK), 1, "five muffins are no stack")
	w:tradeItem(m, 3, X.FOOD, 20)
	w:advance(0.3)
	eq(count(X.words(m), TICK), 2, "all in: all ticked")
	w:tradeItem(m, 1, nil)
	w:advance(0.3)
	eq(count(X.words(m), TICK), 1, "taken out again: no tick")
	w:tradeItem(m, 1, X.WATER, 20)
	eq(m.player.trade.money[b.player.name], 0, "Wuber put no gold in")
	eq(m.player.trade.money[m.player.name], 0, "on neither side")
	w:typeTradeMoney(b, 0, 70, 0)
	local gold, had = m.player.money, b.player.money
	X.both(S)
	eq(X.state(b), "delivered", "delivered for the buyer")
	eq(X.state(m, S.id), "delivered", "and for the Mage")
	eq(m.player.money - gold, 7000, "the Mage got what the buyer typed")
	eq(had - b.player.money, 7000, "and the buyer paid that once")
	eq(b.player.bag[X.WATER], 40, "forty water")
	eq(b.player.bag[X.FOOD], 20, "twenty muffins")
	X.done(S)
end)

test("v3 slots eats trade: goods that were not ordered are told to the buyer before anything is accepted", function()
	local S = onTheWay()
	local w, b = S.w, S.b
	S.m:setBag(2288, 20)
	w:openTrade(S.m, b)
	w:advance(0.2)
	w:tradeItem(S.m, 1, 2288, 20)
	w:advance(0.3)
	ok(X.words(b):find("You ordered ", 1, true), "said while the trade is open: " .. X.words(b))
	local strip = b.W.Mod("UI.Eats.Card").page.frame.shop.strip
	local said, deal = H.rect(strip.warnLine), H.rect(strip.deal)
	ok(H.visible(strip.warnLine) and H.visible(strip.deal) and said.b >= deal.b + deal.h, "over the picture of the trade, not under it, where a long page hides it")
	eq(count(X.words(S.m), TICK), 0, "no tick for the Mage either")
	w:tradeItem(S.m, 1, X.WATER, 20)
	w:advance(0.3)
	ok(not X.says(b, "You ordered "), "the right one: nothing to say")
	w:tradeCancel(b)
	w:advance(2)
	eq(X.state(b), "accepted", "a trade that is shut again delivers nothing")
	eq(X.state(S.m, S.id), "accepted", "on neither side")
	X.done(S)
end)

test("v3 slots eats trade: a trade with somebody else, or an empty one, delivers nothing", function()
	local S = onTheWay(true)
	local w, m, b = S.w, S.m, S.b
	-- the other Mage gives the buyer water
	X.trade(S, { { X.WATER, 20 }, { X.WATER, 20 }, { X.FOOD, 20 } }, 7000, S.m2)
	eq(count(X.words(m), TICK) + count(X.words(m), WAIT), 0, "no ticks for a trade that is not the Mage's")
	X.both(S, S.m2)
	eq(X.state(b), "accepted", "a stranger's water is not the order")
	-- the Mage gives the other Mage water
	w:openTrade(m, S.m2)
	w:advance(0.2)
	w:tradeItem(m, 1, X.WATER, 20)
	w:advance(0.3)
	eq(count(X.words(m), TICK) + count(X.words(m), WAIT), 0, "no ticks for somebody who ordered nothing")
	w:tradeAccept(m)
	w:tradeAccept(S.m2)
	w:advance(2)
	eq(X.state(m, S.id), "accepted", "somebody else's water is not the order")
	-- the right two, but nothing in the window
	byHand(m)
	X.trade(S, {}, 7000)
	X.both(S)
	eq(X.state(b), "accepted", "gold alone is no delivery")
	eq(X.state(m, S.id), "accepted", "on neither side")
	X.done(S)
end)

test("v3 slots eats trade: I got it ends it once on both sides, also with a double click, and neither rates nor orders again", function()
	for _, gap in ipairs({ 0.05, 0.35 }) do
		local S = onTheWay()
		X.near(S)
		X.twice(S, S.b, "I got it", 1, gap)
		S.w:advance(1)
		eq(X.state(S.b), "delivered", gap .. " s: the buyer's order is done")
		eq(X.state(S.m, S.id), "delivered", gap .. " s: the Mage's too")
		eq(#X.sent(S, S.b, "g"), 1, gap .. " s: said once")
		eq(#X.sent(S, S.b, "t"), 0, gap .. " s: no star given by it")
		eq(#X.sent(S, S.b, "o"), 1, gap .. " s: no new order by it")
		X.done(S)
	end
end)

test("v3 slots eats trade: one stack of three counts as delivered today, and missing gold is only for the players to see", function()
	-- (the audit of 22 December: known and accepted. If this changes, the plan's point 11 is open again)
	local S = onTheWay()
	X.trade(S, { { X.WATER, 20 } }, nil)
	local gold = S.m.player.money
	X.both(S)
	eq(S.m.player.money, gold, "control: the buyer typed nothing")
	eq(X.state(S.b), "delivered", "one stack of three, unpaid: the order is over all the same")
	X.done(S)
end)
