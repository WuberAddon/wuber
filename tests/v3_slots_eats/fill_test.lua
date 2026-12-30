-- Version 3, slots-eats: a Mage opens the trade with the buyer of an accepted order, and Wuber puts the ordered stacks in (Eats/Handover.lua).
-- Only for that buyer, only conjured food and water out of the Mage's bags, never more than was ordered, once for each window; what did not go in
-- has a button. The fake game's cursor, bag slots and trade slots answer as the real ones: a stack leaves the cursor at once and stands in the
-- window a moment later, and a call can be refused (client.refuses). Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local TICK, WAIT, BUTTON = "ReadyCheck-Ready", "ReadyCheck-Waiting", "Fill the trade"
local WATER, FOOD = X.WATER, X.FOOD
local ORDER = { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } }

local function count(text, what) return select(2, text:gsub(what:gsub("%-", "%%-"), "")) end
-- an accepted order of these rows; opts as X.scene's
local function deal(rows, opts)
	local S = X.scene(opts)
	if opts and opts.stacks then S.m:setStacks(opts.stacks) end
	S.b.player.level = opts and opts.level or S.b.player.level
	local id = S.b.W.Eats.PlaceOrder(S.b.W.Key(S.m.player.name), rows or ORDER)
	S.w:advance(1)
	eq(S.m.W.Eats.AcceptOrder(id), true, "control: accepted")
	S.w:advance(1)
	S.id = id
	return S
end
-- a refusal is told to the game's own error handler (Core/Runtime.lua): expected here, and nothing else is
local function refused(S)
	local rest = {}
	for _, e in ipairs(S.w.errors) do if not tostring(e):find("the game blocked", 1, true) then rest[#rest + 1] = e end end
	ok(#rest < #S.w.errors, "control: the game refused something")
	S.w.errors = rest
end
-- the Mage's side of the open window: "5350x20 5350x20 - - - -"
local function inside(p)
	local t, out = p.player.trade, {}
	local mine = t and t.items and t.items[p.player.name] or {}
	for slot = 1, 7 do
		local it = mine[slot]
		if slot < 7 or it then out[#out + 1] = it and it.id .. "x" .. it.count or "-" end
	end
	return table.concat(out, " ")
end
local function calls(c) return (c.handCalls.PickupContainerItem or 0) + (c.handCalls.ClickTradeButton or 0) + (c.handCalls.ClearCursor or 0) end
local function open(S, by, secs)
	ok(S.w:openTrade(by or S.m, S.b), "control: the trade opens")
	S.w:advance(secs or 3)
end
local function none(S, c, text)
	eq(c.player.cursor, nil, "nothing on the cursor: " .. text)
	eq(#X.buttons(c, BUTTON), 0, "no button: " .. text)
end

test("v3 slots eats fill: the trade with the order's buyer gets the ordered stacks, one at a time, and the rest is the players' own", function()
	local S = deal()
	local m, b = S.m, S.b
	m:setBag(6948, 1)
	open(S, nil, 0.45)
	eq(inside(m), WATER .. "x20 - - - - -", "one stack first")
	eq(#X.buttons(m, BUTTON), 0, "no button while they go in")
	S.w:advance(2)
	eq(inside(m), WATER .. "x20 " .. WATER .. "x20 " .. FOOD .. "x20 - - -", "two water and one food, nothing else")
	eq(count(X.words(m), TICK), 2, "both rows ticked: " .. X.words(m))
	none(S, m, "all is in")
	eq(m.handCalls.PickupContainerItem, 3, "three stacks, three times taken")
	eq(calls(b), 0, "the buyer's Wuber moves nothing")
	local t = m.player.trade
	eq(t.money[m.player.name] + t.money[b.player.name], 0, "no gold typed")
	eq(t.accepted[m.player.name], 0, "Trade is not pressed")
	S.w:typeTradeMoney(b, 0, 50, 0)
	X.both(S)
	eq(X.state(b), "delivered") eq(X.state(m, S.id), "delivered")
	eq(b.player.bag[WATER], 40) eq(b.player.bag[FOOD], 20)
	-- the next order of the same buyer, and its own window
	S.w:advance(5)
	local id = b.W.Eats.PlaceOrder(b.W.Key(m.player.name), { { item = "f", stacks = 1 } })
	S.w:advance(1)
	eq(m.W.Eats.AcceptOrder(id), true, "control: the second order")
	S.w:advance(1)
	open(S)
	eq(inside(m), FOOD .. "x20 - - - - -", "the second order gets its own")
	X.done(S)
end)

test("v3 slots eats fill: nobody but the buyer of the accepted order gets anything", function()
	local S = X.scene({ buyers = 2, two = {} })
	local m = S.m
	local id = S.b.W.Eats.PlaceOrder(S.b.W.Key(m.player.name), ORDER)
	S.w:advance(1)
	-- not accepted yet
	open(S)
	eq(calls(m), 0, "an order that waits for an answer")
	S.w:tradeCancel(m)
	S.w:advance(1)
	eq(m.W.Eats.AcceptOrder(id), true, "control")
	S.w:advance(1)
	-- somebody else, and another Mage with the buyer
	S.w:openTrade(m, S.b2)
	S.w:advance(3)
	eq(calls(m), 0, "a trade with somebody else")
	none(S, m, "a trade with somebody else")
	S.w:tradeCancel(m)
	S.w:advance(1)
	open(S, S.m2)
	eq(calls(S.m2), 0, "a Mage without that order")
	S.w:tradeCancel(S.m2)
	S.w:advance(1)
	open(S)
	eq(count(X.words(m), TICK), 2, "control: the buyer gets it")
	X.done(S)
end)

test("v3 slots eats fill: too little in the bags: what is there goes in, the ticks show the rest, and new food has a button", function()
	local S = deal()
	local m = S.m
	m:setStacks({ { WATER, 7 }, { WATER, 20 }, { FOOD, 20 } })
	open(S)
	eq(inside(m), WATER .. "x20 " .. FOOD .. "x20 " .. WATER .. "x7 - - -", "the full stacks first, then the rest")
	eq(count(X.words(m), TICK), 1) eq(count(X.words(m), WAIT), 1, "the water is not complete")
	none(S, m, "the bags have no more")
	S.w:advance(5)
	-- 13 are missing: a stack of 20 would be more than was ordered, one of 13 is not
	m:setStacks({ { WATER, 7 }, { WATER, 20 }, { FOOD, 20 }, { WATER, 20 } })
	S.w:advance(1)
	none(S, m, "never more than was ordered")
	m:setStacks({ { WATER, 7 }, { WATER, 20 }, { FOOD, 20 }, { WATER, 20 }, { WATER, 13 } })
	S.w:advance(3)
	eq(count(X.words(m), WAIT), 1, "once for each window: it does not go in by itself")
	X.press(S, m, BUTTON)
	S.w:advance(1)
	eq(count(X.words(m), TICK), 2, "at the button it does: " .. inside(m))
	none(S, m, "all is in")
	X.done(S)
end)

test("v3 slots eats fill: a stack the player takes out stays out, and the player's own stacks count", function()
	local S = deal()
	local m = S.m
	open(S)
	m.env.ClickTradeButton(1)
	m.env.ClearCursor()
	local before = calls(m)
	S.w:advance(5)
	eq(inside(m), "- " .. WATER .. "x20 " .. FOOD .. "x20 - - -", "it stays out")
	eq(calls(m), before, "nothing tried")
	eq(#X.buttons(m, BUTTON), 1, "the button could put it back")
	S.w:tradeCancel(m)
	S.w:advance(1)
	-- taken out while the others still go in
	open(S, nil, 0.45)
	m.env.ClickTradeButton(1)
	m.env.ClearCursor()
	S.w:advance(4)
	eq(count(inside(m), tostring(WATER)), 1, "the first stays out here too: " .. inside(m))
	S.w:tradeCancel(m)
	S.w:advance(1)
	-- the player is faster with one of them
	S.w:openTrade(m, S.b)
	S.w:tradeItem(m, 4, WATER, 20)
	S.w:advance(3)
	eq(count(inside(m), tostring(WATER)), 2, "two water in all: " .. inside(m))
	eq(count(X.words(m), TICK), 2)
	X.done(S)
end)

test("v3 slots eats fill: what the player holds on the cursor is left alone", function()
	for _, hold in ipairs({ "item", "spell" }) do
		local S = deal()
		local m = S.m
		m:setBag(6948, 1)
		local own = { id = 6948, count = 1, from = 6 }
		if hold == "item" then m.player.cursor = own else m.player.cursorOther = "spell" end
		open(S)
		eq(calls(m), 0, hold .. ": nothing moved, nothing cleared")
		ok(hold == "item" and m.player.cursor == own or m.player.cursorOther == "spell", hold .. ": still in the hand")
		eq(inside(m), "- - - - - -")
		if hold == "item" then
			X.press(S, m, BUTTON)
			eq(m.player.cursor, own, "the button leaves it there too")
			eq(calls(m), 0)
		end
		m.player.cursor, m.player.cursorOther = nil, nil
		X.press(S, m, BUTTON)
		S.w:advance(1)
		eq(count(X.words(m), TICK), 2, hold .. ": with a free hand the button does it")
		X.done(S)
	end
end)

test("v3 slots eats fill: a call the game refuses is not tried again by itself on that build, and the button does it inside the click", function()
	for _, what in ipairs({ "PickupContainerItem", "ClickTradeButton" }) do
		for _, named in ipairs({ false, true }) do
			local S = deal()
			local m = S.m
			m.refuses, m.refusesNamed = { [what] = "click" }, named
			open(S)
			eq(m.handCalls[what], 1, what .. ": tried once")
			eq(m.player.cursor, nil, what .. ": nothing hangs on the cursor")
			eq(inside(m), "- - - - - -")
			eq(#X.buttons(m, BUTTON), 1, what .. ": the button: " .. X.words(m))
			X.press(S, m, BUTTON)
			S.w:advance(1)
			eq(inside(m), WATER .. "x20 " .. WATER .. "x20 " .. FOOD .. "x20 - - -", what .. ": one click, all of it")
			none(S, m, "all is in")
			-- the next window: not by itself
			S.w:tradeCancel(m)
			S.w:advance(1)
			local before = calls(m)
			open(S)
			eq(calls(m), before, what .. ": not tried again")
			eq(#X.buttons(m, BUTTON), 1, what .. ": the button is there at once")
			-- after a /reload the build is still known
			eq(m.W.IsBlocked("trade-item"), true, "kept for the build")
			eq(m.W.IsBlocked("trade-item-click"), false, "the click is another matter")
			refused(S)
			X.done(S)
		end
	end
end)

test("v3 slots eats fill: refused without a word it ends after a few tries, and where even a click may not the button goes", function()
	local S = deal()
	local m = S.m
	m.refuses = { PickupContainerItem = "silent" }
	open(S, nil, 6)
	eq(m.handCalls.PickupContainerItem, 3, "three tries")
	X.press(S, m, BUTTON)
	S.w:advance(1)
	eq(count(X.words(m), TICK), 2, "the button does it")
	S.w:tradeCancel(m)
	S.w:advance(1)
	m.refuses = { ClickTradeButton = "never" }
	open(S, nil, 4)
	X.press(S, m, BUTTON)
	S.w:advance(1)
	none(S, m, "a button that can do nothing")
	eq(inside(m), "- - - - - -")
	S.w:tradeItem(m, 1, WATER, 20)
	S.w:tradeItem(m, 2, WATER, 20)
	S.w:advance(0.5)
	eq(count(X.words(m), TICK), 1, "by hand it goes on as ever")
	refused(S)
	X.done(S)
end)

test("v3 slots eats fill: a stack that comes to the cursor late goes back into its bag, also after the last try", function()
	local S = deal()
	local m = S.m
	m.cursorLag = 0.05
	open(S)
	eq(m.handCalls.PickupContainerItem, 3, "three tries")
	eq(inside(m), "- - - - - -", "none of them reached the window")
	eq(m.player.cursor, nil, "and nothing is left in the hand")
	m.cursorLag = nil
	X.press(S, m, BUTTON)
	S.w:advance(1)
	eq(count(X.words(m), TICK), 2, "the button does it")
	X.done(S)
end)

test("v3 slots eats fill: a trade that is shut halfway, or goes to somebody else, stops it at once", function()
	local S = deal(nil, { buyers = 2 })
	local m = S.m
	open(S, nil, 0.45)
	eq(m.handCalls.PickupContainerItem, 1, "control: halfway")
	S.w:tradeCancel(S.b)
	S.w:openTrade(m, S.b2)
	S.w:advance(4)
	eq(m.handCalls.PickupContainerItem, 1, "nothing more")
	eq(inside(m), "- - - - - -", "nothing for the other player")
	none(S, m, "the other player")
	S.w:tradeCancel(m)
	S.w:advance(1)
	-- the next window with the buyer starts anew; the order taken back while it fills ends it
	open(S, nil, 0.45)
	eq(m.handCalls.PickupContainerItem, 2, "control: halfway again")
	m.W.Eats.CancelOrder(S.id, "c")
	S.w:advance(3)
	eq(m.handCalls.PickupContainerItem, 2, "no order, no goods")
	none(S, m, "no order")
	X.done(S)
end)

test("v3 slots eats fill: once the Mage has pressed Trade nothing is added", function()
	local S = deal()
	local m = S.m
	m:setBag(WATER, 0)
	open(S, nil, 0.2)
	m:setBag(WATER, 40)
	S.w:tradeAccept(m)
	S.w:advance(3)
	eq(calls(m), 0, "as the Mage left it")
	X.done(S)
end)

test("v3 slots eats fill: in a fight it waits, and goes on after it", function()
	local S = deal()
	local m = S.m
	S.w:enterCombat(m)
	open(S)
	eq(calls(m), 0, "nothing moves in a fight")
	S.w:leaveCombat(m)
	S.w:advance(3)
	eq(count(X.words(m), TICK), 2, "after it: " .. inside(m))
	S.w:tradeCancel(m)
	S.w:advance(1)
	-- the button in a fight
	m.refuses = { PickupContainerItem = "click" }
	open(S)
	local before = calls(m)
	S.w:enterCombat(m)
	X.press(S, m, BUTTON)
	eq(calls(m), before, "nor at the button")
	ok(X.says(m, "After combat"), "which says so: " .. X.words(m))
	-- a fight that outlasts the trade
	S.w:tradeCancel(m)
	S.w:leaveCombat(m)
	S.w:advance(3)
	eq(calls(m), before, "the trade is over: nothing moves")
	refused(S)
	X.done(S)
end)

test("v3 slots eats fill: any water is the best the buyer can drink, an ordered rank is that one and no other", function()
	local bags = { { 5350, 20 }, { 5350, 20 }, { 3772, 20 }, { 3772, 5 }, { 2136, 20 }, { 8079, 20 }, { 8079, 20 }, { 8079, 20 } }
	local S = deal({ { item = "w", stacks = 2 } }, { level = 26, stacks = bags })
	open(S)
	eq(inside(S.m), "3772x20 2136x20 - - - -", "level 26: the two best full stacks it can use")
	X.done(S)
	S = deal({ { item = 8079, stacks = 2 }, { item = "w", stacks = 1 } }, { level = 26, stacks = bags })
	open(S)
	eq(inside(S.m), "8079x20 8079x20 3772x20 - - -", "ordered by name, and the plain row beside it")
	X.done(S)
	S = deal({ { item = 8079, stacks = 2 } }, { stacks = bags })
	S.m:setStacks({ { 5350, 20 }, { 8078, 20 }, { 159, 20 } })
	open(S)
	eq(calls(S.m), 0, "no other rank and nothing else in its place")
	none(S, S.m, "the bags do not hold it")
	X.done(S)
end)

test("v3 slots eats fill: a slow server brings no stack twice, six slots are the most, and the seventh stays empty", function()
	local S = deal({ { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, { water = 200, food = 100 })
	S.w.tradeItemLag = 0.9
	open(S, nil, 10)
	eq(inside(S.m), ("5350x20 "):rep(4) .. "5349x20 5349x20", "six stacks, the seventh slot empty")
	eq(S.m.handCalls.PickupContainerItem, 6, "each taken once")
	S.w:tradeCancel(S.m)
	S.w:advance(1)
	-- something of the player's own lies in the window
	S.w.tradeItemLag = nil
	S.w:openTrade(S.m, S.b)
	S.w:tradeItem(S.m, 2, 6948, 1)
	S.w:advance(5)
	eq(inside(S.m), "5350x20 6948x1 5350x20 5350x20 5350x20 5349x20", "round it, and no more than fits")
	none(S, S.m, "no room")
	X.done(S)
end)
