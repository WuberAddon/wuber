-- Does Wuber Eats work? (2.8.2) One order end to end between two game windows, the way the game runs it: the 2.6.5
-- channel walk and slots ON (every older Eats test runs on the one-name network of 2.6.4), both windows shut most of the
-- time, the buttons pressed inside the real Wuber window (the older screen tests draw the card in a plain holder), and
-- Simple mode, where every player starts (the fake game starts a window in Advanced unless the test asks).
--   Buyer orders -> the order reaches the Mage by addon whisper -> chat line, toast and sound -> Accept -> both sides
--   share their spot -> the trade -> delivered, counted and rated on both sides; then the ways it can go wrong: no answer,
--   decline, cancel, the 30-minute limit, a Mage who reloads or logs out, a Mage too low to conjure, the buyer changing
--   zone, a second Mage, a rider without Wuber, Eats switched off, both factions and every sender spelling.
-- The two fixes this file proves (Wuber/UI/Eats/Card.lua; the tests named below failed before):
--   1. Simple mode: Ride home opened on the "Where to?" tiles with no Eats card, so a buyer found no Order and a Mage no
--      Start delivering and no Accept (cardPage; the three "Simple mode" tests).
--   2. A card with nothing to show when Ride home was drawn (no Mage heard yet) had no place on the page when the first
--      beacon arrived (slot; "the whole order by the buttons a player presses").
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats works"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, MAGE2 = T.ANA, T.BEA, T.CAL

-- the network as the game runs it since 2.6.5: the channel name walk and the slot plan on
local function realWorld(seed, opts)
	opts = opts or {}
	opts.seed = seed
	local w = T.newWorld(opts)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

-- the Ride home Eats card of a client (inside the window), nil while Ride home has not placed one
local function homeCard(c)
	for _, fr in ipairs(c.frames) do
		if type(fr.wuberEatsCard) == "table" and fr.wuberEatsCard.onHome then return fr.wuberEatsCard end
	end
	return nil
end

-- the shown button under f whose label says text
local function button(f, text)
	local found
	local function walk(x)
		if found or type(x) ~= "table" or type(x.GetChildren) ~= "function" then return end
		if H.visible(x) and type(x.label) == "table" and E.text(x.label) == text then found = x return end
		for _, kid in ipairs({ x:GetChildren() }) do walk(kid) end
	end
	walk(f)
	return found
end

-- A new player's first session: the first-open tips card stands over the lower part of the window, and once it is
-- skipped the "Have a Warlock friend?" card comes up in the same place (UI.Coach; neither waits for an Eats order). The
-- player presses Skip and Later, as a player does before anything under them can be clicked.
local function firstRun(c)
	for _ = 1, 4 do
		local did = false
		for _, fr in ipairs(c.frames) do
			if H.visible(fr) and type(fr.skip) == "table" and H.visible(fr.skip) and (type(fr.ring) == "table" or type(fr.go) == "table") then
				c:clickOn(fr.skip)
				did = true
				break
			end
		end
		c.world:advance(3)
		if not did then break end
	end
end

-- the buyer's star buttons (UI.Eats.Handover's strip) under f
local function stars(f)
	local found
	local function walk(x)
		if found or type(x) ~= "table" or type(x.GetChildren) ~= "function" then return end
		if type(x.stars) == "table" and type(x.stars[5]) == "table" then found = x.stars return end
		for _, kid in ipairs({ x:GetChildren() }) do walk(kid) end
	end
	walk(f)
	return found
end

-- the Mage's first waiting offer row on her Ride home console (Accept / Decline), or nil
local function offerRow(m)
	local card = homeCard(m)
	local con = card and card.conHolder and card.conHolder.wuberEatsConsole
	local rows = con and con.offer and con.offer.wuberOffers
	return rows and rows[1] or nil
end

-- the Mage opens Wuber once (her channel name is joined), signs up and starts delivering with water and food in the bags
local function deliver(w, m)
	m:setBag(5350, 60)
	m:setBag(5349, 40)
	m.W.UI.Show("home")
	ok(until_(w, 90, function() return m.W.OnNetwork() end) ~= nil, "setup: the Mage holds a channel name of ours")
	eq(m.W.Eats.SignUp(), true, "setup: signed up")
	eq(m.W.Eats.SetDelivering(true), true, "setup: Delivering on")
end

-- a delivering Mage and a buyer (a Warrior) who opened Wuber and heard her
local function pair(seed, buyerOpts, worldOpts)
	local w = realWorld(seed, worldOpts)
	local m = E.mage(w, MAGE)
	local bo = buyerOpts or {}
	bo.class = bo.class or "WARRIOR"
	local b = T.rider(w, BUYER, bo)
	T.settle(w, 30)
	deliver(w, m)
	b.W.UI.Show("home")
	local t = until_(w, 120, function() return #b.W.Eats.Couriers() >= 1 end)
	ok(t ~= nil, "setup: the buyer hears the Mage's beacon within two minutes of opening Wuber")
	return w, m, b, t
end

local function accepted(seed)
	local w, m, b = pair(seed)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(id), true, "setup: the Mage accepts")
	w:advance(1)
	eq((b.W.Eats.Order(id) or {}).state, "accepted", "setup: accepted on the buyer's side")
	return w, m, b, id
end

local function state(c, id) return (c.W.Eats.Order(id) or {}).state end

---------------------------------------------------------------------------
-- The order, end to end, on the network the game runs
---------------------------------------------------------------------------

test("eats works: with the 2.6.5 channel walk on, an order runs end to end with both windows shut: beacon, order, the Mage's alert, accept, spots, the trade, delivered, counted and rated", function()
	local w = realWorld(2)
	local m = E.mage(w, MAGE)
	T.settle(w, 30)
	deliver(w, m)
	m.W.UI.Toggle(false)
	w:advance(200) -- (the Mage delivers with her window shut, past the two-minute tail a rider's channel name has)
	ok(m.W.OnNetwork(), "a delivering Mage keeps her channel name with the window shut")
	ok(#T.msgs(w, "E", MAGE, "CHANNEL") >= 3, "her beacon goes out about once a minute")
	-- the buyer logs in and opens Wuber
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	w:advance(20)
	b.W.UI.Show("home")
	local t = until_(w, 120, function() return #b.W.Eats.Couriers() >= 1 end)
	ok(t ~= nil, "the buyer lists the Mage within two minutes of opening Wuber")
	if not t then T.clean(w) return end
	eq(m.W.CHANNEL, b.W.CHANNEL, "both in the same channel name of the faction")
	local c = b.W.Eats.Couriers()[1]
	eq(c.fee, 5000, "the fee the beacon said (50s)")
	eq(c.water, 60, "her water")
	-- the order
	m.sounds = {}
	local id, why = b.W.Eats.PlaceOrder(c.key, { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } })
	ok(type(id) == "string", "the order went out (" .. tostring(why) .. ")")
	w:advance(2)
	eq(#E.sent(w, BUYER, "o"), 1, "one o message, by addon whisper")
	eq(#m.W.Eats.Offers(), 1, "the Mage's client holds the offer")
	ok(#m.sounds >= 1, "the Mage hears a sound, window shut")
	ok(m:said("ordered food or water"), "and reads the chat line")
	ok(#m.W.UI.ToastFrames() >= 1, "and sees the toast, window shut")
	-- accept, then both wait with their windows shut while the Mage travels
	eq(m.W.Eats.AcceptOrder(id), true, "the Mage accepts")
	w:advance(2)
	eq(state(b, id), "accepted", "accepted on the buyer's side")
	b.W.UI.Toggle(false)
	w:advance(300)
	eq(state(b, id), "accepted", "five minutes on, windows shut: the buyer's order is still on")
	eq(state(m, id), "accepted", "and the Mage's")
	ok(#E.sent(w, BUYER, "w") >= 1, "the buyer's spot went to the Mage")
	ok(#E.sent(w, MAGE, "m") >= 1, "the Mage's spot went to the buyer")
	-- the hand-over in the game's trade window
	E.trade(w, m, b)
	eq(state(b, id), "delivered", "delivered on the buyer's side")
	eq(state(m, id), "delivered", "delivered on the Mage's side")
	eq(b.W.Eats.Seen(id), "trade", "the buyer's client saw the trade")
	eq(m.W.Eats.Seen(id), "trade", "the Mage's client saw the trade")
	eq(b.W.Eats.Rate(id, 5), true, "the buyer rates")
	w:advance(2)
	local tm, tb = m.W.Eats.Tally(), b.W.Eats.Tally()
	eq(tm.delivered, 1, "the Mage's count: delivered")
	eq(tm.verified, 1, "verified")
	eq(tm.rated, 1, "rated")
	eq(tm.stars, 5, "five stars")
	eq(tb.got, 1, "the buyer's count: got")
	eq(type(m.W.db.eats), "table", "the counts are saved (WuberDB.eats)")
	eq(m.W.Eats.Stock().water, 20, "40 of the Mage's 60 water went")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats works: the whole order by the buttons a player presses inside the Wuber window: Start delivering, Order water, Order, Accept, a star", function()
	if not T.HAVE_UI then return end
	local w = realWorld(3)
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w, 30)
	m:setBag(5350, 60)
	m.W.UI.Show("home")
	ok(until_(w, 90, function() return m.W.OnNetwork() end) ~= nil, "setup: the Mage holds a channel name")
	w:advance(2)
	local mc = homeCard(m)
	ok(mc ~= nil and H.visible(mc), "a Mage sees the Eats card on Ride home")
	local start = mc and button(mc, m.W.L["Start delivering"])
	ok(start ~= nil, "with Start delivering")
	if not start then T.clean(w) return end
	m:clickOn(start)
	w:advance(2)
	eq(m.W.Eats.Delivering(), true, "one press: signed up and delivering")
	-- the buyer's window is open before any Mage is heard (a rider hears the Mages only with the window open): the card
	-- has nothing to show at first and comes with the first beacon (before 2.8.2 it then had no place on the page)
	b.W.UI.Show("home")
	ok(until_(w, 120, function() return #b.W.Eats.Couriers() >= 1 end) ~= nil, "the buyer hears her")
	w:advance(2)
	local bc = homeCard(b)
	ok(bc ~= nil and H.visible(bc), "the buyer sees the Eats card on Ride home two seconds after the first beacon")
	local ow = bc and button(bc, b.W.L["Order water"])
	ok(ow ~= nil, "with Order water")
	if not ow then T.clean(w) return end
	firstRun(b)
	firstRun(m)
	b:clickOn(ow)
	w:advance(2)
	local order = bc.shop and bc.shop.order
	ok(order ~= nil and H.visible(order), "the order screen with Order")
	if not (order and H.visible(order)) then T.clean(w) return end
	b:clickOn(order)
	w:advance(2)
	local mine = b.W.Eats.MyOrder() or {}
	eq(mine.state, "waiting", "Order sent the order")
	local row = offerRow(m)
	ok(row ~= nil and H.visible(row.accept), "the Mage's console shows Accept")
	if not (row and H.visible(row.accept)) then T.clean(w) return end
	m:clickOn(row.accept)
	w:advance(2)
	eq(state(b, mine.id), "accepted", "Accept: accepted on the buyer's side")
	ok(E.says(bc, b.W.Lf("Type %s", b.W.Money(5000))), "the buyer reads the fee to type into the trade")
	ok(button(bc, b.W.L["I got it"]) ~= nil, "and has I got it")
	E.trade(w, m, b, { { 5350, 20 } })
	w:advance(1)
	eq(state(b, mine.id), "delivered", "the trade: delivered")
	local st = stars(bc)
	ok(st ~= nil and H.visible(st[5]), "the stars are up")
	if st and H.visible(st[5]) then
		b:clickOn(st[5])
		w:advance(2)
		eq(b.W.Eats.Rated(mine.id), 5, "a press on the fifth star rates")
		eq(m.W.Eats.Tally().stars, 5, "and the Mage's client counts five stars")
	end
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Simple mode, where every player starts (these failed before 2.8.2: no Eats card on Ride home at all)
---------------------------------------------------------------------------

test("eats works: Simple mode buyer: asking for Wuber Eats (the minimap mark, a food or water card) opens Ride home on the Eats card, and Order sends the order", function()
	if not T.HAVE_UI then return end
	local w, m, b = pair(4, { simple = true })
	eq(b.W.Advanced(), false, "setup: the buyer is in Simple mode")
	eq(b.W.Eats.OpenOrder({ water = true }), true, "Eats.OpenOrder (what the mark and the cards call)")
	w:advance(2)
	local card = homeCard(b)
	ok(card ~= nil and H.visible(card), "the Eats card is on Ride home")
	if not (card and H.visible(card)) then T.clean(w) return end
	local order = card.shop and card.shop.order
	ok(order ~= nil and H.visible(order), "with the order screen and its Order button")
	if not (order and H.visible(order)) then T.clean(w) return end
	b:clickOn(order)
	w:advance(2)
	eq((b.W.Eats.MyOrder() or {}).state, "waiting", "Order sent the order")
	eq(#m.W.Eats.Offers(), 1, "and it reached the Mage")
	-- Back on the page leads to the tiles, as after See all drivers
	local home = b.W.UI.state.screens.home
	ok(home.back ~= nil and H.visible(home.back), "the page has its Back")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats works: Simple mode Mage: Deliver as a Mage (Settings, the Mage tip) opens the card with Start delivering; an order's toast opens Ride home on Accept", function()
	if not T.HAVE_UI then return end
	local w = realWorld(5)
	local m = T.rider(w, MAGE, { class = "MAGE", simple = true })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w, 30)
	eq(m.W.Advanced(), false, "setup: the Mage is in Simple mode")
	m:setBag(5350, 60)
	eq(m.W.Eats.OpenMage(), true, "Eats.OpenMage (Settings' Show and the Mage tip's Set it up)")
	w:advance(3)
	local card = homeCard(m)
	ok(card ~= nil and H.visible(card), "the Eats card is on Ride home")
	local start = card and button(card, m.W.L["Start delivering"])
	ok(start ~= nil, "with Start delivering")
	if not start then T.clean(w) return end
	ok(until_(w, 90, function() return m.W.OnNetwork() end) ~= nil, "setup: the Mage holds a channel name")
	m:clickOn(start)
	w:advance(2)
	eq(m.W.Eats.Delivering(), true, "one press: delivering")
	-- she goes back to the tiles and shuts the window; then an order comes
	local home = m.W.UI.state.screens.home
	ok(home.back ~= nil and H.visible(home.back), "setup: the page's Back")
	if home.back and H.visible(home.back) then m:clickOn(home.back) end
	w:advance(2)
	ok(not H.visible(card), "setup: Back leads to the tiles (no card there)")
	m.W.UI.Toggle(false)
	w:advance(2)
	b.W.UI.Show("home")
	ok(until_(w, 120, function() return #b.W.Eats.Couriers() >= 1 end) ~= nil, "the buyer hears her")
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	local toast = m.W.UI.ToastFrames()[1]
	ok(toast ~= nil, "the Mage gets the toast")
	if not toast then T.clean(w) return end
	m:clickOn(toast) -- ("... Open Wuber to answer.")
	w:advance(2)
	ok(m.W.UI.IsShown(), "a press on the toast opens Wuber")
	local row = offerRow(m)
	ok(row ~= nil and H.visible(row.accept), "on the page with Accept")
	if not (row and H.visible(row.accept)) then T.clean(w) return end
	m:clickOn(row.accept)
	w:advance(2)
	eq(state(b, id), "accepted", "Accept: accepted on the buyer's side, inside the 45 seconds")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats works: Simple mode buyer back on the tiles: the Mage's accept brings Ride home to the card (the fee to type, I got it)", function()
	if not T.HAVE_UI then return end
	local w, m, b = pair(6, { simple = true })
	b.W.Eats.OpenOrder({ water = true })
	w:advance(2)
	local card = homeCard(b)
	local order = card and card.shop and card.shop.order
	ok(order ~= nil and H.visible(order), "setup: the order screen")
	if not (order and H.visible(order)) then T.clean(w) return end
	b:clickOn(order)
	w:advance(1)
	local id = (b.W.Eats.MyOrder() or {}).id
	local home = b.W.UI.state.screens.home
	if home.back and H.visible(home.back) then b:clickOn(home.back) end
	w:advance(2)
	ok(not H.visible(card), "setup: back on the tiles, no card")
	eq(m.W.Eats.AcceptOrder(id), true, "the Mage accepts")
	w:advance(2)
	ok(H.visible(card), "the card is back on screen")
	ok(E.says(card, b.W.Lf("Type %s", b.W.Money(5000))), "with the fee to type")
	ok(button(card, b.W.L["I got it"]) ~= nil, "and I got it")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The ways an order can go wrong
---------------------------------------------------------------------------

test("eats works: no answer in 45 s, one live order at a time, a second Mage takes the next one and the first Mage's late accept is refused", function()
	local w = realWorld(9)
	local m1 = E.mage(w, MAGE)
	local m2 = E.mage(w, MAGE2)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w, 30)
	deliver(w, m1)
	deliver(w, m2)
	b.W.UI.Show("home")
	ok(until_(w, 120, function() return #b.W.Eats.Couriers() >= 2 end) ~= nil, "the buyer lists both Mages")
	local id1 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	local id2, why2 = b.W.Eats.PlaceOrder(b.W.Key(MAGE2), { { item = "w", stacks = 1 } })
	eq(id2, nil, "no second order while one waits: two Mages can never hold the same order")
	eq(why2, "live", "the reason")
	w:advance(b.W.Eats.EATS.ANSWER_WAIT + 1)
	eq(state(b, id1), "noanswer", "45 s with no answer: No answer from this Mage")
	eq(state(m1, id1), "noanswer", "the first Mage's offer went too")
	local id3 = b.W.Eats.PlaceOrder(b.W.Key(MAGE2), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m2.W.Eats.AcceptOrder(id3), true, "the second Mage accepts the next order")
	eq(m1.W.Eats.AcceptOrder(id1), false, "the first Mage's late accept does nothing")
	w:advance(2)
	eq((b.W.Eats.MyOrder() or {}).mage, b.W.Key(MAGE2), "the buyer's order is with the second Mage")
	-- cancel by the buyer, then (after the 30 s wait) a decline and a cancel by the Mage
	eq(b.W.Eats.CancelOrder(id3), true, "the buyer cancels")
	w:advance(1)
	eq(state(m2, id3), "bcancel", "the Mage reads: the buyer cancelled")
	w:advance(b.W.Eats.EATS.CANCEL_WAIT + 1)
	local id4 = b.W.Eats.PlaceOrder(b.W.Key(MAGE2), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m2.W.Eats.DeclineOrder(id4), true, "the Mage declines")
	w:advance(1)
	eq(state(b, id4), "declined", "declined on the buyer's side")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats works: the buyer changes zone mid-order and the Mage's client follows; nobody trades: the order ends on both sides at the 30-minute limit", function()
	local w, m, b, id = accepted(8)
	w:advance(20)
	local tr = m.W.Eats.TrackOf(id) or {}
	eq(tr.peer and tr.peer.map, 1454, "the Mage's client knows the buyer is in Orgrimmar")
	w:move(BUYER, "Thunder Bluff")
	w:advance(40)
	tr = m.W.Eats.TrackOf(id) or {}
	eq(tr.peer and tr.peer.map, 1456, "the buyer moved to Thunder Bluff: the Mage's client knows")
	eq(state(b, id), "accepted", "the order is still on")
	w:advance(m.W.Eats.TUNE.orderMax)
	eq(state(b, id), "timeout", "the buyer: The order ran out of time")
	eq(state(m, id), "timeout", "the Mage too")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats works: a Mage who reloads mid-order: the buyer's order ends within a minute; a Mage who switches Eats off is dropped from the list at once", function()
	local w, m, b, id = accepted(5)
	m = w:reload(m)
	local t = until_(w, 60, function() return state(b, id) ~= "accepted" end)
	ok(t ~= nil, "the buyer's order ended within a minute of the Mage's reload")
	eq(state(b, id), "mcancel", "Your Mage cancelled the order")
	eq(m.W.Eats.Delivering(), false, "after a reload Delivering is off (it is never saved)")
	-- she opens Wuber and starts again (a fresh beacon reaches the buyer), then switches Eats off
	local sentE = #T.msgs(w, "E", MAGE, "CHANNEL")
	m.W.UI.Show("home")
	ok(until_(w, 90, function() return m.W.OnNetwork() end) ~= nil, "after the reload she holds a channel name again")
	eq(m.W.Eats.SetDelivering(true), true, "she starts delivering again")
	ok(until_(w, 90, function() return #T.msgs(w, "E", MAGE, "CHANNEL") > sentE end) ~= nil, "her beacon goes out again")
	w:advance(2)
	eq(#b.W.Eats.Couriers(), 1, "the buyer lists her")
	m:slash("/wuber eats off")
	w:advance(3)
	eq(#b.W.Eats.Couriers(), 0, "Eats off on the Mage's side: her row goes at once")
	local id2, why2 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	eq(id2, nil, "no order to a Mage who is not delivering")
	eq(why2, "mage", "the reason")
	b:slash("/wuber eats off")
	eq(b.W.Eats.OpenOrder(nil), false, "Eats off on the buyer's side: no order screen")
	eq(select(2, b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })), "off", "and no order")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats works: a Mage who logged out: the order to her ends at once (she went offline); a rider without Wuber trades with a Mage and nothing is counted", function()
	local w, m, b = pair(10)
	-- a player without Wuber whispers and trades: no order, no count, no error
	w:addBot("Bob Nowuber", { class = "WARRIOR", spot = "Orgrimmar" })
	w:botWhisper("Bob Nowuber", m, "water pls")
	w:advance(1)
	E.trade(w, m, w:player("Bob Nowuber"), { { 5350, 20 } })
	eq(m.W.Eats.Tally().delivered, 0, "a trade with a player who has no order counts nothing")
	eq(#m.W.Eats.Offers(), 0, "and makes no order")
	-- the Mage logs out; her row is still listed for a while
	w:logout(m)
	w:advance(5)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(type(id) == "string", "the order goes to the row still listed")
	w:advance(3)
	-- (2.8.2) the game answers the order's whisper with "No player named": the order ends there, not after 45 s
	eq(state(b, id), "gone", "Your Mage went offline, at once (was: No answer from this Mage, after 45 s)")
	ok(not b:said("No player named"), "the game's 'No player named' line is kept out of the buyer's chat")
	eq(#b.W.Eats.Couriers(), 0, "her row goes with it (was: 150 s after her last beacon)")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("eats works: a Mage too low to conjure is never offered to buyers; a level 60 Mage with empty bags is (made to order)", function()
	local w = realWorld(11)
	local lo = E.mage(w, MAGE, { level = 3, spells = { 133 } })
	local hi = E.mage(w, MAGE2, { level = 60, spells = { 133, 5504, 5505, 5506, 6127, 10138, 10139, 10140, 587, 597 } })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w, 30)
	b.W.UI.Show("home") lo.W.UI.Show("home") hi.W.UI.Show("home")
	ok(until_(w, 90, function() return lo.W.OnNetwork() and hi.W.OnNetwork() end) ~= nil, "setup: both Mages hold a channel name")
	eq(lo.W.Eats.CanMake("water"), 0, "level 3 with no Conjure spell: no water")
	eq(hi.W.Eats.CanMake("water"), 7, "level 60: every water rank")
	lo.W.Eats.SignUp() lo.W.Eats.SetDelivering(true)
	hi.W.Eats.SignUp() hi.W.Eats.SetDelivering(true)
	ok(until_(w, 130, function() return #b.W.Eats.Couriers() >= 2 end) ~= nil, "both beacons arrive")
	eq(b.W.Eats.OpenCourierCount(), 1, "only the Mage who can conjure counts as delivering")
	local open = b.W.Eats.OpenCouriers()
	eq(open[1] and open[1].key, b.W.Key(MAGE2), "the level 60 one")
	local best = b.W.Eats.BestRank("water", 60, 7)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE2), { { item = best.id, stacks = 1 } })
	w:advance(2)
	eq(state(b, id), "waiting", "an order for water she has to conjure first is taken (made to order)")
	eq(hi.W.Eats.AcceptOrder(id), true, "and she can accept it")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

for _, fmt in ipairs({ "hyphen", "realm" }) do
	test("eats works: the sender spelled the game's other ways (" .. fmt .. "): order, accept and the trade still pair up", function()
		local w, m, b = pair(3, nil, { senderFormat = fmt })
		local c = b.W.Eats.Couriers()[1]
		eq(c.key, b.W.Key(MAGE), "one key for the Mage whatever the spelling")
		local id = b.W.Eats.PlaceOrder(c.key, { { item = "w", stacks = 1 } })
		w:advance(2)
		eq(m.W.Eats.AcceptOrder(id), true, "the Mage accepts")
		w:advance(2)
		eq(state(b, id), "accepted", "accepted on the buyer's side")
		E.trade(w, m, b, { { 5350, 20 } })
		eq(state(b, id), "delivered", "delivered on the buyer's side")
		eq(state(m, id), "delivered", "and the Mage's")
		eq(#w.errors, 0, "no Lua error")
		T.clean(w)
	end)
end

test("eats works: Alliance orders from Alliance; a Horde buyer never lists an Alliance Mage", function()
	local w = realWorld(4)
	local m = w:addClient(MAGE, { spot = "Stormwind", class = "MAGE", faction = "Alliance", money = 100000, allowMissing = not T.HAVE_UI })
	local b = T.rider(w, BUYER, { class = "WARRIOR", faction = "Alliance", spot = "Stormwind" })
	local h = T.rider(w, T.TESTCHAR, { class = "WARRIOR" })
	T.settle(w, 30)
	b.W.UI.Show("home")
	h.W.UI.Show("home")
	deliver(w, m)
	ok(until_(w, 120, function() return #b.W.Eats.Couriers() >= 1 end) ~= nil, "the Alliance buyer lists the Alliance Mage")
	w:advance(120)
	eq(#h.W.Eats.Couriers(), 0, "the Horde buyer does not")
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "f", stacks = 1 } })
	w:advance(2)
	eq(#m.W.Eats.Offers(), 1, "the Alliance order reaches the Mage")
	eq(m.W.Eats.AcceptOrder(id), true, "and is accepted")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)
