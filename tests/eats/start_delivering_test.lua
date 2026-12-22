-- Wuber Eats 2.6.4 step 09c: one "Start delivering" button for Mages on the card and in the console.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats start delivering"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

-- SendChatMessage counted on a client (before Wuber loads, so any copy Wuber keeps is the spy)
local function spyChat(counter)
	return function(env)
		local real = env.SendChatMessage
		env.SendChatMessage = function(...)
			counter.n = counter.n + 1
			if real then return real(...) end
		end
	end
end

local function newMage(opts)
	opts = opts or {}
	local chat = { n = 0 }
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { prepare = spyChat(chat), saved = opts.saved })
	local b = T.rider(w, BUYER, { class = "WARRIOR", prepare = spyChat(chat) })
	T.settle(w)
	return w, m, b, chat
end

local function homeCard(c)
	for _, f in ipairs(c.frames) do
		if type(f.wuberEatsCard) == "table" and f.wuberEatsCard.onHome then return f.wuberEatsCard end
	end
	return nil
end

test("eats start delivering: new Mage with conjured water sees Start delivering; one click signs up, turns Delivering on and opens console", function()
	if not T.HAVE_UI then return end
	local w, m, _, chat = newMage()
	m:setBag(5350, 20)
	local Em, L = m.W.Eats, m.W.L
	local card = E.card(m, 320)
	ok(card and H.visible(card), "card shows for Mage with conjured water")
	ok(card.mageBtn and H.visible(card.mageBtn), "Mage button shows")
	eq(E.text(card.mageBtn.label), L["Start delivering"], "card button reads Start delivering")
	eq(Em.SignedUp(), false, "not signed up before click")
	eq(Em.Delivering(), false, "not delivering before click")
	eq(card.mageOpen, nil, "console closed before click")
	m:clickOn(card.mageBtn)
	w:advance(0.5)
	eq(Em.SignedUp(), true, "signed up after one click")
	eq(Em.Delivering(), true, "delivering after one click")
	eq(card.mageOpen, true, "console opened after one click")
	ok(card.conHolder and H.visible(card.conHolder), "console holder visible")
	ok(not H.visible(card.mageBtn), "no card button once delivering (2.8.0, the V4 design: the console is the screen once open; no 'Deliver as a Mage' button on the card)")
	eq(chat.n, 0, "nothing posted in chat")
	T.clean(w)
end)

test("eats start delivering: signed-up Mage after reload turns Delivering on with one click", function()
	if not T.HAVE_UI then return end
	local w, m, _, chat = newMage()
	m:setBag(5350, 20)
	m.W.Eats.SignUp()
	m = w:reload(m)
	T.settle(w)
	m:setBag(5350, 20)
	local Em, L = m.W.Eats, m.W.L
	eq(Em.SignedUp(), true, "still signed up after reload")
	eq(Em.Delivering(), false, "delivering is off after reload")
	local card = E.card(m, 320)
	eq(E.text(card.mageBtn.label), L["Start delivering"], "card button reads Start delivering after reload")
	m:clickOn(card.mageBtn)
	w:advance(0.5)
	eq(Em.Delivering(), true, "delivering is on after one click")
	eq(card.mageOpen, true, "console opened")
	ok(not H.visible(card.mageBtn), "no card button once delivering (2.8.0, the V4 design: the console is the screen once open; no 'Deliver as a Mage' button on the card)")
	eq(chat.n, 0, "nothing posted in chat")
	T.clean(w)
end)

-- (2.8.0, the V4 design: the console is the screen once open; no 'Deliver as a Mage' button on the card): the old toggle button is gone; the console's Delivering pill switches it off, and the console stays
test("eats start delivering: while delivering, the console stays open and its Delivering pill switches it off", function()
	if not T.HAVE_UI then return end
	local w, m, _, chat = newMage()
	m:setBag(5350, 20)
	local Em, L = m.W.Eats, m.W.L
	local card = E.card(m, 320)
	m:clickOn(card.mageBtn)
	w:advance(0.5)
	eq(Em.Delivering(), true, "delivering on")
	eq(card.mageOpen, true, "console open")
	ok(not H.visible(card.mageBtn), "no Deliver as a Mage button")
	local con = card.conHolder and card.conHolder.wuberEatsConsole
	ok(con and con.deliver and H.visible(con.deliver), "the Delivering pill shows in the console")
	m:clickOn(con.deliver)
	w:advance(0.5)
	eq(Em.Delivering(), false, "the pill switches Delivering off")
	ok(card.conHolder and H.visible(card.conHolder), "the console stays")
	eq(E.text(con.deliver.label), L["Delivering: off"], "the pill reads Delivering: off")
	eq(chat.n, 0, "nothing posted in chat")
	T.clean(w)
end)

test("eats start delivering: in console, unsigned Mage sees Start delivering and one click signs up and delivers", function()
	if not T.HAVE_UI then return end
	local w, m, _, chat = newMage()
	m:setBag(5350, 20) -- (2.8.2) something to deliver: a Mage with no Conjure spell and nothing conjured cannot start (fixes_282_test.lua)
	local Em, L = m.W.Eats, m.W.L
	local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	holder:SetSize(360, 700)
	holder:SetPoint("CENTER")
	local con = Em.Console(holder, 340)
	con:ClearAllPoints()
	con:SetPoint("TOPLEFT", holder, "TOPLEFT", 10, -10)
	ok(con and con.signup and H.visible(con.signup), "console signup button visible")
	eq(E.text(con.signup.label), L["Start delivering"], "console button reads Start delivering")
	m:clickOn(con.signup)
	w:advance(0.5)
	eq(Em.SignedUp(), true, "signed up")
	eq(Em.Delivering(), true, "delivering on")
	ok(not H.visible(con.signup), "signup button hidden after sign-up")
	ok(con.deliver and H.visible(con.deliver), "Delivering toggle visible")
	eq(E.text(con.deliver.label), L["Delivering: on"], "Delivering toggle reads Delivering: on")
	eq(chat.n, 0, "nothing posted in chat")
	T.clean(w)
end)

test("eats start delivering: Settings Show opens console and does NOT switch Delivering on", function()
	if not T.HAVE_UI then return end
	local w, m, _, chat = newMage()
	local Em, L = m.W.Eats, m.W.L
	m.W.UI.OpenSettings("eats")
	w:advance(0.5)
	local mCtl = m.W.UI.settings and m.W.UI.settings.controls and m.W.UI.settings.controls.eatsMage
	ok(mCtl ~= nil, "Settings Deliver as a Mage row exists")
	if mCtl then m:clickOn(mCtl) end
	w:advance(0.5)
	local card = homeCard(m)
	ok(card and H.visible(card), "card shows on Ride home")
	eq(card.mageOpen, true, "console opened by Show")
	eq(Em.SignedUp(), false, "Show does not sign up")
	eq(Em.Delivering(), false, "Show does not start Delivering")
	ok(not H.visible(card.mageBtn), "no card button while the console is open (2.8.0, the V4 design: the console is the screen once open; no 'Deliver as a Mage' button on the card)")
	local con = card.conHolder and card.conHolder.wuberEatsConsole
	ok(con and con.signup and H.visible(con.signup), "Start delivering button waiting inside console")
	eq(E.text(con.signup.label), L["Start delivering"], "console button reads Start delivering")
	eq(chat.n, 0, "nothing posted in chat")
	T.clean(w)
end)

test("eats start delivering: in combat, neither signed up nor delivering and After combat shows", function()
	if not T.HAVE_UI then return end
	local w, m, _, chat = newMage()
	m:setBag(5350, 20)
	local Em, L = m.W.Eats, m.W.L
	local card = E.card(m, 320)
	w:enterCombat(m)
	m:clickOn(card.mageBtn)
	w:advance(0.5)
	eq(Em.SignedUp(), false, "in combat: not signed up")
	eq(Em.Delivering(), false, "in combat: not delivering")
	ok(not card.mageOpen, "in combat: console stays closed")
	eq(E.text(card.mageBtn.label), L["After combat"], "in combat: the button says After combat")
	w:leaveCombat(m)
	w:advance(0.5)
	-- Also test in-combat click on console's Start delivering button
	local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	holder:SetSize(360, 700)
	holder:SetPoint("CENTER")
	local con = Em.Console(holder, 340)
	con:ClearAllPoints()
	con:SetPoint("TOPLEFT", holder, "TOPLEFT", 10, -10)
	w:enterCombat(m)
	m:clickOn(con.signup)
	w:advance(0.5)
	eq(Em.SignedUp(), false, "console in combat: not signed up")
	eq(Em.Delivering(), false, "console in combat: not delivering")
	eq(E.text(con.status), L["After combat"], "console in combat: shows After combat")
	eq(chat.n, 0, "nothing posted in chat")
	T.clean(w)
end)

test("eats start delivering: non-Mage never sees the button", function()
	if not T.HAVE_UI then return end
	local w, m, b = newMage()
	m:setBag(5350, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	-- Buyer (Warrior) sees the card because a Mage is delivering, but never sees mageBtn
	local card = E.card(b, 320)
	ok(card and H.visible(card), "buyer sees the Eats card")
	ok(not (card.mageBtn and H.visible(card.mageBtn)), "non-Mage never sees the Mage button")
	T.clean(w)
end)
