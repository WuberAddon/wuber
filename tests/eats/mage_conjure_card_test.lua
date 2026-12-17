-- Wuber Eats next (#1052 item 1): "Deliver as a Mage" / "Start delivering" shown on Ride home
-- to any Mage who knows Conjure Water or Conjure Food, even with empty bags.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats conjure card"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, WARRIOR = T.ANA, T.BEA

test("eats conjure card: Mage with empty bags who knows Conjure Water sees Start delivering on Ride home", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { level = 60, spells = { 5504 } })
	T.settle(w)
	local Em, L = m.W.Eats, m.W.L
	eq(Em.SignedUp(), false, "not signed up")
	eq(Em.Stock().byHand, true, "empty bags (byHand)")
	ok(Em.CanMake("water") > 0, "knows Conjure Water")
	local card = E.card(m, 320)
	ok(card and H.visible(card), "card shows on Ride home for Mage who knows Conjure Water")
	ok(card.mageBtn and H.visible(card.mageBtn), "Mage button is visible")
	eq(E.text(card.mageBtn.label), L["Start delivering"], "button reads Start delivering")
	T.clean(w)
end)

test("eats conjure card: Mage with empty bags who knows only Conjure Food sees Start delivering", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { level = 60, spells = { 587 } })
	T.settle(w)
	local Em = m.W.Eats
	eq(Em.CanMake("water"), 0, "no Conjure Water")
	ok(Em.CanMake("food") > 0, "knows Conjure Food")
	local card = E.card(m, 320)
	ok(card and H.visible(card), "card shows for Mage who knows Conjure Food")
	ok(card.mageBtn and H.visible(card.mageBtn), "Mage button is visible")
	T.clean(w)
end)

test("eats conjure card: Mage with empty bags and no Conjure spells does NOT see card when 0 couriers", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { level = 1, spells = {} })
	T.settle(w)
	local Em = m.W.Eats
	eq(Em.CanMake("water"), 0, "no Conjure Water")
	eq(Em.CanMake("food"), 0, "no Conjure Food")
	local card = E.card(m, 320)
	ok(not card or not H.visible(card), "card stays hidden when Mage knows no Conjure and 0 couriers")
	T.clean(w)
end)

test("eats conjure card: non-Mage with 0 couriers does NOT see card", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local r = T.rider(w, WARRIOR, { class = "WARRIOR" })
	T.settle(w)
	local card = E.card(r, 320)
	ok(not card or not H.visible(card), "card stays hidden for non-Mage with 0 couriers")
	T.clean(w)
end)

test("eats conjure card: late spellbook with card redraws does not error or disable Eats", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m2 = E.mage(w, "Cal Brown", { level = 60, spells = { 5504 } })
	T.settle(w)
	local m = E.mage(w, MAGE, { level = 60, spells = { 5504 }, spellbookLate = 9 })
	w:advance(1)
	m.W.UI.Show("home")
	w:advance(0.2)
	m2:setBag(5350, 40)
	m2.W.Eats.SignUp()
	for _ = 1, 3 do
		m2.W.Eats.SetDelivering(true)
		w:advance(0.5)
		m2.W.Eats.SetDelivering(false)
		w:advance(0.5)
	end
	w:advance(20)
	local st, why = m.W.Eats.State()
	eq(m.W.Eats.errors, 0, "no Eats errors while spellbook loads")
	eq(st, "on", "Eats stays on: " .. tostring(why))
	local card = E.card(m, 320)
	ok(card and H.visible(card) and card.mageBtn and H.visible(card.mageBtn), "Start delivering shows once spellbook loads")
	T.clean(w)
end)
