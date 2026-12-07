-- Wuber Eats 2.6.1 quick wins (C1, C2, C3, C4, C6):
--   C1: an order arriving raises one toast and the bell on the Mage's side; with Sound off, no bell.
--   C2: accept, decline and no answer each raise one toast on the buyer's side (existing status lines).
--   C3: /wuber eats on prints "Wuber Eats is on." once.
--   C4: Settings "Wuber Eats: on/off" has its description; tapping the "Wuber Eats is off (Settings)" card opens
--       Settings at the Eats row.
--   C6: Settings, Riding has "Deliver as a Mage" for Mage characters only (even with empty bags), never for another
--       class, and never makes a Mage a driver (never in W.drivers, map or counts).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats quick"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function spyToasts(c)
	local log = {}
	local orig = c.W.UI and c.W.UI.Toast
	if type(orig) == "function" then
		c.W.UI.Toast = function(text, kind, ...)
			log[#log + 1] = { text = text, kind = kind }
			return orig(text, kind, ...)
		end
	end
	return log
end

local function two()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	return w, m, b
end

test("eats quick C1: order arriving raises one toast and the bell; with Sound off, no bell", function()
	if not T.HAVE_UI then return end
	local w, m, b = two()
	local toasts = spyToasts(m)
	m.W.db.sound = true
	m.sounds = {}
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(type(id) == "string", "order sent")
	eq(#toasts, 1, "one toast on the Mage's side")
	eq(toasts[1] and toasts[1].text, m.W.Lf("%s ordered. Open Wuber to answer.", BUYER), "toast wording")
	ok(#m.sounds == 1, "one bell sound played with Sound on (got " .. #m.sounds .. ")")
	-- clean up first order and test with Sound off
	m.W.Eats.DeclineOrder(id)
	w:advance(b.W.Eats.EATS.CANCEL_WAIT + 1)
	m.W.db.sound = false
	m.sounds = {}
	local before = #toasts
	local id2 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(type(id2) == "string", "second order sent")
	eq(#toasts - before, 1, "one toast with Sound off")
	eq(#m.sounds, 0, "no bell sound when Sound is off")
	T.clean(w)
end)

test("eats quick C2: accept, decline and no answer each raise one toast on the buyer's side", function()
	if not T.HAVE_UI then return end
	local w, m, b = two()
	local Eb, Em = b.W.Eats, m.W.Eats
	local toasts = spyToasts(b)
	-- accept
	local id1 = Eb.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	Em.AcceptOrder(id1)
	w:advance(1)
	eq(#toasts, 1, "one toast on accept")
	eq(toasts[1] and toasts[1].text, Eb.StatusText(Eb.Order(id1)), "accept toast uses StatusText")
	-- finish and test decline
	Em.MarkDelivered(id1, "trade")
	Eb.MarkDelivered(id1, "trade")
	w:advance(1)
	local beforeD = #toasts
	local id2 = Eb.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	Em.DeclineOrder(id2)
	w:advance(1)
	eq(#toasts - beforeD, 1, "one toast on decline")
	eq(toasts[#toasts] and toasts[#toasts].text, Eb.StatusText(Eb.Order(id2)), "decline toast uses StatusText")
	-- test no answer
	w:advance(Eb.EATS.CANCEL_WAIT + 1)
	local beforeN = #toasts
	local id3 = Eb.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(Eb.EATS.ANSWER_WAIT + 1)
	eq(#toasts - beforeN, 1, "one toast on no answer")
	eq(toasts[#toasts] and toasts[#toasts].text, Eb.StatusText(Eb.Order(id3)), "noanswer toast uses StatusText")
	T.clean(w)
end)

test("eats quick C3: /wuber eats on prints Wuber Eats is on. once", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR, { saved = { Wuber = { eatsOff = true } } })
	T.settle(w)
	c.chatLines = {}
	c:slash("/wuber eats on")
	local hits = 0
	for _, line in ipairs(c.chatLines) do
		if tostring(line):find(c.W.L["Wuber Eats is on."], 1, true) then hits = hits + 1 end
	end
	eq(hits, 1, "/wuber eats on prints 'Wuber Eats is on.' once")
	T.clean(w)
end)

test("eats quick C4: Eats setting has description and off card tap opens Settings at Eats row", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR, { saved = { Wuber = { eatsOff = true } } })
	T.settle(w)
	local card = E.card(c, 320)
	ok(card and H.visible(card), "off card shows")
	ok(card and card.offTap and H.visible(card.offTap), "off card has a visible tap target")
	if card and card.offTap then c:clickOn(card.offTap) end
	w:advance(0.5)
	ok(c.W.UI.state and c.W.UI.state.settingsOpen == true, "Settings opened")
	local st = c.W.UI.settings
	eq(st and st.view, "section", "Settings is on a section")
	eq(st and st.sec, "riding", "Settings opened Riding section")
	local sw = st and st.controls and st.controls.eatsOff
	ok(sw and sw.row, "Eats switch row exists")
	ok(sw and sw.row and sw.row.sub and E.text(sw.row.sub) == c.W.L["Mages deliver conjured water and food to you."],
		"Eats row has description: " .. tostring(sw and sw.row and sw.row.sub and E.text(sw.row.sub)))
	T.clean(w)
end)

test("eats quick C6: Deliver as a Mage row in Settings Riding for Mage only, never a driver", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	-- Mage with NO conjured water or food in bags
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	-- Open Settings on Mage (at Eats row so the button is scrolled into view)
	m.W.UI.OpenSettings("eats")
	w:advance(0.5)
	local mCtl = m.W.UI.settings and m.W.UI.settings.controls and m.W.UI.settings.controls.eatsMage
	ok(mCtl ~= nil, "Mage sees Deliver as a Mage row in Settings Riding with empty bags")
	if mCtl then m:clickOn(mCtl) end
	w:advance(0.5)
	ok(not (m.W.UI.state and m.W.UI.state.settingsOpen), "clicking Deliver as a Mage closes Settings")
	local homeCard
	for _, f in ipairs(m.frames) do
		if type(f.wuberEatsCard) == "table" and f.wuberEatsCard.onHome then homeCard = f.wuberEatsCard break end
	end
	ok(homeCard and H.visible(homeCard), "Eats card shows on Ride home for Mage with empty bags")
	ok(homeCard and homeCard.mageOpen == true, "Mage console is open on the card")
	ok(homeCard and homeCard.conHolder and H.visible(homeCard.conHolder), "Mage console holder is visible")
	-- closing the console clears mageOpen and wantMage
	if homeCard and homeCard.mageBtn then m:clickOn(homeCard.mageBtn) end
	w:advance(0.5)
	eq(homeCard and homeCard.mageOpen, false, "clicking Deliver as a Mage again closes the console")
	-- when Eats is off, OpenMage refuses and Settings stays open
	m.W.Eats.SetOn(false)
	m.W.UI.OpenSettings("eats")
	w:advance(0.5)
	eq(m.W.Eats.OpenMage(), false, "OpenMage returns false when Eats is off")
	ok(m.W.UI.state and m.W.UI.state.settingsOpen == true, "Settings stays open when Eats is off")
	m.W.Eats.SetOn(true)
	-- Never makes the Mage a driver (never in W.drivers, map or counts)
	eq(m.W.drivers[m.W.Key(MAGE)], nil, "Mage is never in W.drivers")
	eq(b.W.drivers[b.W.Key(MAGE)], nil, "Mage is never in buyer's W.drivers")
	local cnt = 0
	for _ in pairs(m.W.drivers) do cnt = cnt + 1 end
	eq(cnt, 0, "driver count stays 0")
	-- Open Settings on Warrior (non-Mage): no eatsMage row
	b.W.UI.OpenSettings("riding")
	w:advance(0.5)
	local bCtl = b.W.UI.settings and b.W.UI.settings.controls and b.W.UI.settings.controls.eatsMage
	eq(bCtl, nil, "Warrior does not see Deliver as a Mage row")
	T.clean(w)
end)
