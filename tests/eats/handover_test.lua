-- Wuber Eats E4, the hand-over by hand and the delivery proof (Wuber/Eats/Handover.lua, Wuber/UI/Eats/Handover.lua), two
-- windows with the trade events in the "real" order: the by-hand lines on both sides (the Mage: "Right-click %s's
-- portrait, then Trade."; the buyer: "Type %s" with the fee; Wuber never touches the money box), the ticks for the rows
-- the trade window can read, the delivery proof (the trade with the order's other party completed by the game's own
-- line with goods in it, or closed with the bag count changed), the buyer's "I got it" when nothing can be read, MarkDelivered once per order id, and the refused trade
-- (design U8: "The game refused the trade" with Try again / Cancel, the Mage's only).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats handover"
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

test("eats handover: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Handover", "tests/eats/handover_test.lua", {
		["W.Eats.ByHandText"] = "function", ["W.Eats.TradeTicks"] = "function", ["W.Eats.GotIt"] = "function",
		["W.Eats.Refused"] = "function", ["W.Eats.ClearRefused"] = "function", ["W.Eats.TradeOpenable"] = "function",
		["W.Eats.Tally"] = "function", ["W.Eats.PROVEN_BUILDS"] = "table",
	})
	T.clean(w)
end)

test("eats handover: the by-hand lines on both sides (Mage: right-click the portrait; buyer: type the fee)", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "ByHandText")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	eq(Em.ByHandText(Em.Order(id)), m.W.Lf("Right-click %s's portrait, then Trade.", BUYER), "the Mage's line")
	eq(Eb.ByHandText(Eb.Order(id)), b.W.Lf("Type %s", b.W.Money(5000)), "the buyer's line: the fee to type")
	if T.HAVE_UI then
		local con = E.console(m)
		ok(con and con.handover and H.visible(con.handover), "the hand-over shows on the Mage's console")
		ok(con and E.says(con.handover, m.W.Lf("Right-click %s's portrait, then Trade.", BUYER)), "the Mage's line on the console")
		local card = E.card(b, 320)
		ok(card and E.says(card, b.W.Lf("Type %s", b.W.Money(5000))), "the buyer's card says what to type")
		ok(card and E.says(card, b.W.L["I got it"]), "and has I got it")
	end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: ticks for the rows the trade window can read; nothing readable = no ticks, no error", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "TradeTicks")) then T.clean(w) return end
	local Em = m.W.Eats
	w:openTrade(m, b)
	w:advance(0.2)
	eq(table.concat((function() local o = {} for i, v in ipairs(Em.TradeTicks(id) or {}) do o[i] = tostring(v) end return o end)(), ","), "false,false", "nothing in the trade yet")
	w:tradeItem(m, 1, 5350, 20)
	w:advance(0.1)
	local t = Em.TradeTicks(id) or {}
	eq(t[1], false, "one water stack of two: not ticked")
	w:tradeItem(m, 2, 5350, 20)
	w:advance(0.1)
	t = Em.TradeTicks(id) or {}
	eq(t[1], true, "two water stacks: the water row ticked")
	eq(t[2], false, "no food yet")
	w:tradeItem(m, 3, 5349, 20)
	w:advance(0.1)
	t = Em.TradeTicks(id) or {}
	eq(t[2], true, "the food row ticked")
	m:probeFail("GetTradePlayerItemInfo", "error")
	w:advance(0.1)
	eq(Em.TradeTicks(id), nil, "the read fails: no ticks")
	m:probeFail("GetTradePlayerItemInfo", nil)
	w:tradeCancel(m)
	w:advance(1)
	eq(Em.TradeTicks(id), nil, "the window closed: no ticks")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: delivery proof = the trade with the order's other party closed and the bags changed", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "GotIt")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	E.trade(w, m, b)
	eq((Eb.Order(id) or {}).state, "delivered", "delivered on the buyer's side")
	eq((Em.Order(id) or {}).state, "delivered", "delivered on the Mage's side")
	local n, how = E.firedFor(b, "delivered", id)
	eq(n, 1, "EATS delivered once on the buyer's side")
	eq(how, "trade", "by the trade")
	n, how = E.firedFor(m, "delivered", id)
	eq(n, 1, "EATS delivered once on the Mage's side")
	eq(#E.sent(w, BUYER, "g"), 1, "the buyer's client tells the Mage (g) once")
	-- a second trade pair after the delivery counts nothing more
	E.trade(w, m, b, { { 5350, 20 } })
	eq((E.firedFor(b, "delivered", id)), 1, "still once on the buyer's side")
	eq((E.firedFor(m, "delivered", id)), 1, "still once on the Mage's side")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: a completed trade with unknown item ids delivers", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "GotIt")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	-- the stacks carry an id outside Eats.ITEMS (a wrong id, or "Ready now" by hand): the bag count reads 0 before and
	-- after on both sides, so only the game's own "trade complete" proves the hand-over
	m:setBag(99999, 40)
	E.trade(w, m, b, { { 99999, 20 }, { 99999, 20 } })
	eq((Eb.Order(id) or {}).state, "delivered", "delivered on the buyer's side")
	eq((Em.Order(id) or {}).state, "delivered", "delivered on the Mage's side")
	local n, how = E.firedFor(b, "delivered", id)
	eq(n, 1, "EATS delivered once on the buyer's side")
	eq(how, "trade", "by the trade")
	eq((E.firedFor(m, "delivered", id)), 1, "EATS delivered once on the Mage's side")
	eq(Em.Tally().verified, 1, "the Mage's verified tally counts it")
	eq(#E.sent(w, BUYER, "g"), 1, "the buyer's client tells the Mage (g) once")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: a cancelled trade with goods in it proves nothing", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "GotIt")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	w:openTrade(m, b)
	w:advance(0.2)
	w:tradeItem(m, 1, 5350, 20)
	w:advance(0.2)
	w:tradeCancel(b)
	w:advance(6)
	eq((Eb.Order(id) or {}).state, "accepted", "the buyer's order is still open")
	eq((Em.Order(id) or {}).state, "accepted", "the Mage's too")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: no proof without a bag change, nor with someone else", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "GotIt")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	-- a trade with nothing in it: closed, but the bags did not change
	E.trade(w, m, b, {})
	eq((Eb.Order(id) or {}).state, "accepted", "the buyer's order is still open")
	eq((Em.Order(id) or {}).state, "accepted", "the Mage's too")
	-- the buyer trades with a stranger: not the order's Mage
	local s = E.mage(w, "Sela Stranger")
	T.settle(w)
	s:setBag(5350, 40)
	E.trade(w, s, b, { { 5350, 20 } })
	eq((Eb.Order(id) or {}).state, "accepted", "a trade with someone else proves nothing")
	eq((E.firedFor(b, "delivered", id)), 0, "nothing counted")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: nothing readable -> the buyer taps I got it; the Mage hears it", function()
	local w, m, b, id = E.accepted()
	if not (id and have(b, "GotIt")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	b:secret("GetItemCount")
	m:secret("GetItemCount")
	-- nor the game's "trade complete" line (an unknown client text)
	m.env.ERR_TRADE_COMPLETE, b.env.ERR_TRADE_COMPLETE = "(another text)", "(another text)"
	E.trade(w, m, b)
	eq((Eb.Order(id) or {}).state, "accepted", "the machine counts nothing it could not read")
	eq((E.firedFor(b, "delivered", id)), 0, "no delivery by the machine")
	eq(Em.GotIt(id), false, "the Mage has no I got it")
	eq(Eb.GotIt(id), true, "the buyer taps I got it")
	w:advance(1)
	local n, how = E.firedFor(b, "delivered", id)
	eq(n, 1, "delivered once on the buyer's side")
	eq(how, "buyer", "by the buyer")
	n, how = E.firedFor(m, "delivered", id)
	eq(n, 1, "the Mage's order is delivered too")
	eq(how, "buyer", "by the buyer's word")
	eq(Eb.GotIt(id), false, "only once")
	eq(#E.sent(w, BUYER, "g"), 1, "one g")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: an I got it from someone else is ignored", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "GotIt")) then T.clean(w) return end
	local s = T.rider(w, "Sela Stranger", { class = "WARRIOR" })
	T.settle(w)
	s.W.Eats.Send(MAGE, "g", { id = id })
	w:advance(1)
	eq((m.W.Eats.Order(id) or {}).state, "accepted", "only the order's buyer can say it arrived")
	T.clean(w)
end)

test("eats handover: the game refused the trade -> Try again / Cancel on the Mage's console", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "Refused")) then T.clean(w) return end
	local Em, Eb = m.W.Eats, b.W.Eats
	local L = m.W.L
	m.env.ERR_TRADE_TARGET_BAG_FULL = m.env.ERR_TRADE_TARGET_BAG_FULL or "Trade failed, target doesn't have enough inventory space."
	w:openTrade(m, b)
	w:advance(0.2)
	m:fire("UI_ERROR_MESSAGE", 0, m.env.ERR_TRADE_TARGET_BAG_FULL)
	w:advance(0.1)
	eq(Em.Refused(id), true, "the refusal is noted")
	eq(Eb.Refused(id), false, "the buyer has no refused sheet")
	m:fire("UI_ERROR_MESSAGE", 0, "Something else went wrong.")
	if T.HAVE_UI then
		local con = E.console(m)
		ok(con and E.says(con.handover, L["The game refused the trade"]), "the line")
		ok(con and E.says(con.handover, L["Try again"]), "Try again")
		ok(con and E.says(con.handover, L["Cancel"]), "Cancel")
	end
	Em.ClearRefused(id)
	eq(Em.Refused(id), false, "Try again clears it")
	m:fire("UI_ERROR_MESSAGE", 0, m.env.ERR_TRADE_TARGET_BAG_FULL)
	w:advance(0.1)
	eq(Em.Refused(id), true, "refused again")
	if T.HAVE_UI then
		local con = E.console(m)
		local h = con and con.handover and con.handover.wuberHandover
		ok(h and h.cancel and H.visible(h.cancel), "the Cancel button shows")
		if h and h.cancel then m:click(h.cancel) end -- direct-click: the console/card is built in a bare test holder (stacked copies at CENTER); the test pins the button's own OnClick
		w:advance(1)
		eq((Eb.Order(id) or {}).state, "mcancel", "Cancel ends the order")
	end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: a refused trade with someone else is not marked on the Mage's order", function()
	local w, m, b, id = E.accepted()
	if not (id and have(m, "Refused")) then T.clean(w) return end
	local Em = m.W.Eats
	m.env.ERR_TRADE_TARGET_BAG_FULL = m.env.ERR_TRADE_TARGET_BAG_FULL or "Trade failed, target doesn't have enough inventory space."
	local s = T.rider(w, "Sela Stranger", { class = "WARRIOR" })
	T.settle(w)
	w:openTrade(m, s)
	w:advance(0.2)
	m:fire("UI_ERROR_MESSAGE", 0, m.env.ERR_TRADE_TARGET_BAG_FULL)
	w:advance(0.1)
	eq(Em.Refused(id), false, "the refusal belongs to the trade with the stranger")
	w:tradeCancel(m)
	w:advance(1)
	-- no window, the target is the stranger: still not this order
	m.player.target = s.player
	m:fire("UI_ERROR_MESSAGE", 0, m.env.ERR_TRADE_TARGET_BAG_FULL)
	eq(Em.Refused(id), false, "the stranger as the target: not this order")
	-- no window, the target is the order's buyer: this order
	m.player.target = b.player
	m:fire("UI_ERROR_MESSAGE", 0, m.env.ERR_TRADE_TARGET_BAG_FULL)
	eq(Em.Refused(id), true, "the buyer as the target: this order")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: ranked ticks need the ordered item; wrong item or too-high level warns the buyer", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE, { level = 60 })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	b.player.level = 37
	T.settle(w)
	m:setBag(8077, 40) -- Conjured Mineral Water (rank 5, min level 35)
	m:setBag(8079, 40) -- Conjured Crystal Water (rank 7, min level 55)
	m:setBag(5350, 40) -- Conjured Water (rank 1, min level 1)
	local Em, Eb = m.W.Eats, b.W.Eats
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local id = Eb.PlaceOrder(b.W.Key(MAGE), { { item = 8077, stacks = 1 } })
	ok(id ~= nil, "ranked order placed")
	w:advance(1)
	ok(Em.AcceptOrder(id), "accepted")
	w:advance(1)
	m:probeFail("C_Container.PickupContainerItem", "missing") -- (all by hand here: Wuber cannot take anything out of the bags)
	w:openTrade(m, b)
	w:advance(0.2)
	-- Mage puts in Conjured Crystal Water (level 55+, wrong item for level 37 buyer who ordered Mineral Water)
	w:tradeItem(m, 1, 8079, 20)
	w:advance(0.2)
	local ticks = Em.TradeTicks(id) or {}
	eq(ticks[1], false, "wrong rank does not tick")
	local warn = type(Eb.TradeWarning) == "function" and Eb.TradeWarning(id) or nil
	ok(type(warn) == "string" and warn:find("Conjured Crystal Water", 1, true) and warn:find("55", 1, true), "buyer warning names too-high item and level: " .. tostring(warn))
	ok(type(warn) == "string" and warn:find("Conjured Mineral Water", 1, true), "buyer warning names ordered item: " .. tostring(warn))
	if T.HAVE_UI then
		local card = E.card(b, 320)
		ok(card and E.says(card, warn), "buyer card shows trade warning")
	end
	-- Mage swaps to Conjured Water (rank 1, usable at level 37, still wrong item)
	w:tradeItem(m, 1, 5350, 20)
	w:advance(0.2)
	ticks = Em.TradeTicks(id) or {}
	eq(ticks[1], false, "lower wrong rank does not tick")
	warn = type(Eb.TradeWarning) == "function" and Eb.TradeWarning(id) or nil
	ok(type(warn) == "string" and warn:find("Conjured Mineral Water", 1, true), "wrong usable rank still warns what was ordered: " .. tostring(warn))
	-- Mage swaps to the exact ordered item (8077, Conjured Mineral Water)
	w:tradeItem(m, 1, 8077, 20)
	w:advance(0.2)
	ticks = Em.TradeTicks(id) or {}
	eq(ticks[1], true, "exact ordered item ticks")
	warn = type(Eb.TradeWarning) == "function" and Eb.TradeWarning(id) or nil
	eq(warn, nil, "exact ordered item clears warning")
	w:tradeCancel(m)
	w:advance(1)
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: unreadable trade window on buyer side shows no warning and counts no Eats error", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE, { level = 60 })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	b.player.level = 37
	T.settle(w)
	m:setBag(8077, 40)
	m:setBag(8079, 40)
	local Em, Eb = m.W.Eats, b.W.Eats
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local id = Eb.PlaceOrder(b.W.Key(MAGE), { { item = 8077, stacks = 1 } })
	w:advance(1)
	Em.AcceptOrder(id)
	w:advance(1)
	w:openTrade(m, b)
	w:advance(0.2)
	w:tradeItem(m, 1, 8079, 20)
	w:advance(0.2)
	ok(type(Eb.TradeWarning) == "function", "Eats.TradeWarning exists")
	for _, how in ipairs({ "missing", "secret", "error" }) do
		b:probeFail("GetTradeTargetItemInfo", how)
		eq(Eb.TradeWarning(id), nil, "unreadable (" .. how .. ") shows no warning")
	end
	b:probeFail("GetTradeTargetItemInfo", nil)
	b:probeFail("GetTradeTargetItemLink", "error")
	-- even if link fails, name fallback or clean nil must not error
	local _ = type(Eb.TradeWarning) == "function" and Eb.TradeWarning(id)
	b:probeFail("GetTradeTargetItemLink", nil)
	eq(Eb.errors or 0, 0, "no Eats error counted")
	eq(#w.errors, 0, "no Lua error")
	w:tradeCancel(m)
	w:advance(1)
	T.clean(w)
end)

test("eats handover: two accepted orders: panel and tracker follow the open trade and targeted buyer", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE)
	local b1 = T.rider(w, T.BEA, { class = "WARRIOR" })
	local b2 = T.rider(w, T.CAL, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 400)
	m:setBag(5349, 400)
	local Em = m.W.Eats
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local id1 = b1.W.Eats.PlaceOrder(b1.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(Em.AcceptOrder(id1), "accepted 1")
	w:advance(1)
	local id2 = b2.W.Eats.PlaceOrder(b2.W.Key(MAGE), { { item = "f", stacks = 1 } })
	w:advance(1)
	ok(Em.AcceptOrder(id2), "accepted 2")
	w:advance(1)
	-- E3: without trade/target, second accepted buyer's hand-over line is shown too
	if T.HAVE_UI then
		local con = E.console(m, 340)
		Em.RefreshConsole()
		local words = table.concat(E.words(con), " | ")
		ok(words:find(T.BEA, 1, true), "first buyer's hand-over line shown")
		ok(words:find("Right-click " .. T.CAL, 1, true), "second accepted buyer's hand-over line is shown too: " .. words:sub(1, 300))
		-- B10: trading with the second buyer: panel shows the second order and its ticks
		w:openTrade(m, b2)
		w:advance(0.2)
		w:tradeItem(m, 1, 5349, 20)
		w:advance(0.2)
		Em.RefreshConsole()
		local h = con.handover and con.handover.wuberHandover
		eq(h and h.id, id2, "hand-over panel follows open trade with second buyer")
		local tr = con.track and con.track.wuberEatsTrack
		eq(tr and tr.id, id2, "tracker follows open trade with second buyer")
		local ticks2 = Em.TradeTicks(id2) or {}
		eq(ticks2[1], true, "second order's row ticked")
		ok(h and h.ticks and h.ticks[1] and H.visible(h.ticks[1]) and tostring(h.ticks[1]:GetText() or ""):find("ReadyCheck-Ready", 1, true), "second order's row ticked on panel")
		w:tradeCancel(m)
		w:advance(0.5)
		-- targeting the second buyer without an open trade also follows them
		m.player.target = b2.player
		m:fire("PLAYER_TARGET_CHANGED")
		w:advance(0.2)
		eq(h and h.id, id2, "hand-over panel follows targeted second buyer")
		eq(tr and tr.id, id2, "tracker follows targeted second buyer")
	end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats handover: a cancelled trade then the Mage drinking is not a delivery", function()
	local w, m, b, id = E.accepted({ rows = { { item = "w", stacks = 1 } } })
	ok(id ~= nil, "order")
	w:openTrade(m, b)
	w:advance(0.2)
	w:tradeItem(m, 1, 5350, 20)
	w:advance(0.2)
	w:tradeCancel(b)
	w:advance(1)
	-- the Mage drinks one stack after the trade fell through (no trade completed)
	m:setBag(5350, 20)
	w:advance(3)
	eq(m.W.Eats.Order(id).state, "accepted", "the Mage's order is still open: the trade never completed")
	eq(m.W.Eats.Tally().verified, 0, "nothing verified")
	T.clean(w)
end)

test("eats handover: a 1-item stack does not tick off a whole ordered stack", function()
	local w, m, b, id = E.accepted({ rows = { { item = "w", stacks = 2 } } })
	ok(id ~= nil, "order")
	w:openTrade(m, b)
	w:advance(0.2)
	w:tradeItem(m, 1, 5350, 1)
	w:advance(0.2)
	w:tradeItem(m, 2, 5350, 1)
	w:advance(0.2)
	local ticks = m.W.Eats.TradeTicks(id)
	ok(ticks ~= nil, "ticks readable")
	eq(ticks and ticks[1], false, "two single waters are not two stacks of 20")
	T.clean(w)
end)

test("eats handover: real-client bag fallback works for first accepter (1,0 only) and ignores cancelled one-sided accept", function()
	-- default tradeOrder = nil matches recorded real client (first accepter sees only (1,0), cancel fires TRADE_REQUEST_CANCEL)
	local w, m, b, id = E.accepted({ world = {}, rows = { { item = "w", stacks = 1 } } })
	ok(id ~= nil, "order")
	local Em, Eb = m.W.Eats, b.W.Eats
	-- 1. Mage accepts first (1,0), buyer cancels -> TRADE_REQUEST_CANCEL -> Mage drinks -> NOT delivered
	w:openTrade(m, b)
	w:advance(0.2)
	w:tradeItem(m, 1, 5350, 20)
	w:advance(0.2)
	w:tradeAccept(m)
	w:advance(0.1)
	w:tradeCancel(b)
	w:advance(0.5)
	m:setBag(5350, 20)
	w:advance(2)
	eq(Em.Order(id).state, "accepted", "one-sided accept then cancel + drink is not a delivery")
	eq(Em.Tally().verified, 0, "still not verified")
	-- 2. Real completed trade with unknown ERR_TRADE_COMPLETE: buyer accepts first (sees only 1,0), Mage accepts second
	m:setBag(5350, 40)
	m.env.ERR_TRADE_COMPLETE, b.env.ERR_TRADE_COMPLETE = "(another text)", "(another text)"
	E.trade(w, m, b, { { 5350, 20 } })
	eq(Eb.Order(id).state, "delivered", "first accepter still proves delivery via bag-count fallback")
	eq(Em.Order(id).state, "delivered", "second accepter proves delivery via bag-count fallback")
	T.clean(w)
end)

test("eats handover: mixed unranked and ranked rows of the same kind do not double-count one stack", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE, { level = 60 })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(8077, 40)
	local Em, Eb = m.W.Eats, b.W.Eats
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local id = Eb.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 }, { item = 8077, stacks = 1 } })
	ok(id ~= nil, "order")
	w:advance(1)
	ok(Em.AcceptOrder(id), "accepted")
	w:advance(1)
	w:openTrade(m, b)
	w:advance(0.2)
	w:tradeItem(m, 1, 8077, 20)
	w:advance(0.2)
	local ticks = Em.TradeTicks(id) or {}
	eq(ticks[1], false, "unranked row cannot reuse the stack claimed by the ranked row")
	eq(ticks[2], true, "ranked row claims the single stack of 8077")
	w:tradeCancel(m)
	w:advance(0.5)
	T.clean(w)
end)
