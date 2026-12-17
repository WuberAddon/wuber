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
