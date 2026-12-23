-- Wuber Eats fixes for 2.8.2 (bugs 5, 6, 7 and 8 of the "Does Wuber Eats work?" check). Each test failed before the fix:
--   5. A Mage the game marks Away was still offered to buyers and her orders died after 45 s; a Mage who let orders run
--      out stayed listed. Now Away pauses Delivering like a driver's automatic pause (the beacon says "on 0", an order is
--      answered busy), and 2 orders in a row left unanswered switch Delivering off with a line saying so.
--   6. A Mage who logged out mid-order left the buyer on "Your Mage is on the way" for 30 minutes. Now the game's
--      "No player named" answer to the buyer's next whisper ends the order at once and the buyer can order elsewhere.
--   7. The first-session cards (the first-open guide, the "Have a Warlock friend?" card) stood over Order and Accept.
--      Now they wait while an Eats offer or order is live, and step away when one arrives.
--   8. A Mage with no Conjure spell (and nothing conjured) could press Start delivering. Now it is off, with the reason.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats fixes 282"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, MAGE2 = T.ANA, T.BEA, T.CAL

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

-- a delivering Mage (40 water) and a buyer (a Warrior) who hears her
local function pair(opts)
	opts = opts or {}
	local w = T.newWorld(opts.world)
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR", saved = opts.buyerSaved })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	until_(w, 30, function() return b.W.Eats.OpenCourierCount() >= 1 end)
	return w, m, b
end

local function away(m, on)
	m.player.afk = on and true or nil
	m:fire("PLAYER_FLAGS_CHANGED", "player")
end

local function said(c, text)
	for _, line in ipairs(c.chatLines or {}) do
		if tostring(line):find(text, 1, true) then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Bug 5: Away
---------------------------------------------------------------------------

test("eats fixes 282: a Mage the game marks Away is not offered to buyers, and is again once she is back", function()
	local w, m, b = pair()
	eq(b.W.Eats.OpenCourierCount(), 1, "setup: the buyer hears the delivering Mage")
	away(m, true)
	w:advance(3)
	eq(m.W.Eats.Delivering(), true, "Delivering stays on while Away (paused, as a driver)")
	eq(m.W.Eats.PauseReason(), "away", "the pause says why")
	eq(b.W.Eats.OpenCourierCount(), 0, "Mages delivering in the buyer's list while the only Mage is Away")
	local id, why = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	eq(id, nil, "no order to an Away Mage")
	eq(why, "mage", "she is not a Mage to order from")
	away(m, false)
	ok(until_(w, 5, function() return b.W.Eats.OpenCourierCount() == 1 end) ~= nil, "back from Away: listed again within 5 s")
	T.clean(w)
end)

test("eats fixes 282: an order that reaches a Mage who just went Away is answered busy at once, not after 45 s", function()
	local w, m, b = pair()
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id ~= nil, "setup: the order went")
	m.player.afk = true -- (Away before the order arrives; the flag event has not come yet)
	local t = until_(w, 50, function() return (b.W.Eats.Order(id) or {}).state ~= "waiting" end)
	eq((b.W.Eats.Order(id) or {}).state, "busy", "the buyer reads busy")
	ok(t ~= nil and t < 10, "within seconds (took " .. tostring(t) .. " s)")
	T.clean(w)
end)

test("eats fixes 282: a Mage who lets 2 orders in a row run out has Delivering switched off and is told", function()
	local w, m, b = pair()
	local L = m.W.L
	local id1 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id1 ~= nil, "setup: first order")
	w:advance(48)
	eq((m.W.Eats.Order(id1) or {}).state, "noanswer", "the first offer ran out")
	eq(m.W.Eats.Delivering(), true, "one missed order: still delivering")
	local id2 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id2 ~= nil, "setup: second order")
	w:advance(48)
	eq((m.W.Eats.Order(id2) or {}).state, "noanswer", "the second offer ran out")
	eq(m.W.Eats.Delivering(), false, "two in a row: Delivering is off")
	local line = L["You missed %d orders in a row, so Delivering is off. Turn it on again when you're back."]:format(2)
	ok(said(m, line), "the Mage reads why in chat: " .. line)
	ok(until_(w, 5, function() return b.W.Eats.OpenCourierCount() == 0 end) ~= nil, "the buyer no longer lists her")
	T.clean(w)
end)

test("eats fixes 282: an answer in between starts the count again", function()
	local w, m, b = pair()
	local id1 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(48)
	eq((m.W.Eats.Order(id1) or {}).state, "noanswer", "setup: one missed")
	local id2 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(2)
	ok(m.W.Eats.DeclineOrder(id2), "the Mage answers the next one (decline)")
	w:advance(2)
	local id3 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id3 ~= nil, "setup: third order")
	w:advance(48)
	eq(m.W.Eats.Delivering(), true, "missed, answered, missed: still delivering")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Bug 6: the Mage logs out mid-order
---------------------------------------------------------------------------

test("eats fixes 282: the Mage logs out mid-order: the buyer is told within a minute and can order from another Mage", function()
	local w, m, b = pair()
	local m2 = E.mage(w, MAGE2)
	T.settle(w, 3)
	m2:setBag(5350, 40)
	m2.W.Eats.SignUp()
	m2.W.Eats.SetDelivering(true)
	until_(w, 70, function() return b.W.Eats.OpenCourierCount() >= 2 end)
	eq(b.W.Eats.OpenCourierCount(), 2, "setup: two Mages heard")
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(m.W.Eats.AcceptOrder(id), "setup: accepted")
	w:advance(1)
	eq((b.W.Eats.Order(id) or {}).state, "accepted", "setup: the buyer sees the accept")
	w:logout(m)
	local t = until_(w, 120, function() return (b.W.Eats.Order(id) or {}).state ~= "accepted" end)
	ok(t ~= nil and t <= 60, "the buyer was told within a minute (took " .. tostring(t) .. " s)")
	eq((b.W.Eats.Order(id) or {}).state, "gone", "the order ended: the Mage went offline")
	eq(b.W.Eats.StatusText(b.W.Eats.Order(id)), b.W.L["Your Mage went offline. The order ended."], "the buyer's line")
	for _, c in ipairs(b.W.Eats.Couriers()) do ok(c.key ~= b.W.Key(MAGE), "the offline Mage is not listed") end
	local id2, why = b.W.Eats.PlaceOrder(b.W.Key(MAGE2), { { item = "w", stacks = 1 } })
	ok(id2 ~= nil, "an order to the other Mage goes at once (" .. tostring(why) .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Bug 8: no Conjure spell
---------------------------------------------------------------------------

test("eats fixes 282: a Mage with no Conjure spell cannot press Start delivering on the card; the reason is there", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE) -- (the fake Mage knows Fireball only; empty bags)
	T.settle(w)
	local Em, L = m.W.Eats, m.W.L
	Em.SignUp()
	eq((Em.CanDeliver()), false, "Eats.CanDeliver says no")
	local card = E.card(m, 320)
	ok(card and card.mageBtn and H.visible(card.mageBtn), "Start delivering shows")
	eq(card.mageBtn.inactive, true, "the button is off")
	eq(E.text(card.noteLine), L["Learn Conjure Water or Conjure Food to deliver."], "the reason is under it")
	m:clickOn(card.mageBtn)
	w:advance(0.5)
	eq(Em.Delivering(), false, "the click does not start delivering")
	m:setBag(5350, 20) -- (conjured water in the bags: she can deliver it)
	Em.RefreshCard()
	w:advance(0.5)
	eq(card.mageBtn.inactive, false, "with water to deliver the button is on")
	m:clickOn(card.mageBtn)
	w:advance(0.5)
	eq(Em.Delivering(), true, "and starts delivering")
	T.clean(w)
end)

test("eats fixes 282: the console's Start delivering is off too for a Mage with no Conjure spell", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	T.settle(w)
	local Em, L = m.W.Eats, m.W.L
	local con = E.console(m, 320)
	ok(con and con.signup and H.visible(con.signup), "Start delivering shows in the console")
	eq(con.signup.disabled, true, "the button is off")
	eq(E.text(con.status), L["Learn Conjure Water or Conjure Food to deliver."], "the reason is on the console")
	con.signup:GetScript("OnClick")(con.signup) -- direct-click: the console is not placed in a window here; its click script runs as a press would
	w:advance(0.5)
	eq(Em.SignedUp(), false, "not signed up by the click")
	eq(Em.Delivering(), false, "not delivering")
	T.clean(w)
end)

test("eats fixes 282: the console's Delivering: off pill looks off for a Mage with no Conjure spell", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE) -- (the fake Mage knows Fireball only; empty bags)
	T.settle(w)
	local Em = m.W.Eats
	Em.SignUp()
	eq(Em.Delivering(), false, "setup: signed up, not delivering")
	eq((Em.CanDeliver()), false, "setup: Eats.CanDeliver says no")
	local con = E.console(m, 320)
	ok(con and con.deliver and H.visible(con.deliver), "Delivering: off shows in the console")
	eq(con.deliver.style, "off", "it is drawn off, as Start delivering is (its click does nothing)")
	eq(con.deliver.disabled, true, "the pill is off")
	m:setBag(5350, 20) -- (conjured water in the bags: she can deliver it)
	Em.RefreshConsole()
	w:advance(0.5)
	eq(con.deliver.style, "dark", "with water to deliver it is the usual pill again")
	eq(con.deliver.disabled, nil, "and on")
	con.deliver:GetScript("OnClick")(con.deliver) -- direct-click: the console is not placed in a window here; its click script runs as a press would
	w:advance(0.5)
	eq(Em.Delivering(), true, "a click starts delivering")
	eq(con.deliver.style, "violet", "Delivering: on")
	T.clean(w)
end)

test("eats fixes 282: a Mage who knows Conjure Water can start with empty bags", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spells = { 5504 } })
	T.settle(w)
	eq((m.W.Eats.CanDeliver()), true, "Eats.CanDeliver says yes")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Bug 7: the first-session cards
---------------------------------------------------------------------------

test("eats fixes 282: the first-open guide waits while a Mage has an Eats offer, and steps away when one arrives", function()
	if not T.HAVE_UI then return end
	local w, m, b = pair()
	local kit = m.W.Mod("UI.Kit")
	m.W.db.coach = nil
	m.W.UI.Show("home")
	ok(until_(w, 10, function() return kit.ui.coaching == true end) ~= nil, "setup: the guide shows on a first open")
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(until_(w, 5, function() return #m.W.Eats.Offers() == 1 end) ~= nil, "setup: the offer arrived")
	w:advance(1)
	ok(not kit.ui.coaching, "the guide stepped away for the offer")
	eq((m.W.UI.MayOpen("coach")), false, "and waits while the offer is live")
	ok(m.W.Eats.AcceptOrder(id), "the Mage can accept")
	w:advance(5)
	ok(not kit.ui.coaching, "still away while the order is accepted")
	ok(m.W.Eats.CancelOrder(id), "the order ends")
	ok(until_(w, 10, function() return kit.ui.coaching == true end) ~= nil, "the guide comes back once nothing is live")
	T.clean(w)
end)

test("eats fixes 282: the Have a Warlock friend card waits while the buyer's order is live", function()
	if not T.HAVE_UI then return end
	local w, m, b = pair()
	b.W.db.coach, b.W.db.helperNudgeOff = true, true -- (the first-open guide is done: the front-door card is next)
	b.W.Char().frontDoor = nil -- (the fake game marks it seen for its characters)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(m.W.Eats.AcceptOrder(id), "setup: accepted")
	w:advance(1)
	b.W.UI.Show("home")
	w:advance(5)
	local card = b.env.WuberFrontDoorCard
	ok(not (card and H.visible(card)), "no front-door card over the live order")
	eq((b.W.UI.MayOpen("frontDoor")), false, "it waits while the order is live")
	ok(m.W.Eats.CancelOrder(id), "the order ends")
	ok(until_(w, 10, function() local c = b.env.WuberFrontDoorCard return c ~= nil and H.visible(c) end) ~= nil, "the card comes once nothing is live")
	T.clean(w)
end)
