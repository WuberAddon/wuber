-- Wuber Eats E8: after a buyer dismisses an ended order (Back) and no Mage is delivering,
-- the Ride home Eats card hides again instead of staying visible all session.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats card dismissed"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

test("eats card dismissed: after an ended order is dismissed and no Mage delivers the Ride home card hides", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local card = E.card(b, 320)
	ok(card and card:IsShown(), "card shows while a Mage delivers")
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	m.W.Eats.DeclineOrder(id)
	w:advance(1)
	b.W.Eats.RefreshCard()
	ok(card.shop and card.shop.back and T.H.visible(card.shop.back), "Back button visible on declined order")
	b:clickOn(card.shop.back)
	m.W.Eats.SetDelivering(false)
	w:advance(2)
	b.W.Eats.RefreshCard()
	eq(card:IsShown(), false, "no live order, dismissed, no Mage delivering: card is hidden")
	T.clean(w)
end)
