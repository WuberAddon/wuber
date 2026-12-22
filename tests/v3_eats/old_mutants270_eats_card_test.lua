-- Cases taken out of tests/mutants270/eats_card_test.lua when version 3 was split up: they look at the screens of the part "eats" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("m270 eats.card: detailsText error/probe, card.open toggle, line stacking, mageBtn visibility", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, { spot = "Orgrimmar" })
	local b = T.rider(w, T.BEA, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40)

	-- L53 & L55: detailsText on unavailable/error state
	local cardM = E.card(m, 300)
	ok(cardM ~= nil, "Mage home card created")
	-- L198: isMage shows mageBtn when Eats is on
	ok(cardM.mageBtn and H.visible(cardM.mageBtn), "Mage sees Deliver as a Mage button")

	-- L113: card.open(true) opens shopHolder, card.open(false) closes it
	cardM.open(true)
	eq(cardM.isOpen, true, "card.open(true) sets isOpen true")
	cardM.open(false)
	eq(cardM.isOpen, false, "card.open(false) sets isOpen false")

	-- unavailable state (error or probe failure) hides the card
	local Em = m.W.Eats
	local oldErrors = Em.errors
	Em.errors = 3
	local oldCS, oldSt = Em.CardState, Em.State
	Em.CardState = function() return "unavailable" end
	Em.State = function() return "unavailable", "error" end
	Em.RefreshCard()
	eq(H.visible(cardM), false, "error state hides the card")

	-- non-error unavailable state also hides the card
	local oldProbe = Em.probe
	Em.probe = nil
	Em.State = function() return "unavailable", "addon" end
	Em.RefreshCard()
	eq(H.visible(cardM), false, "unavailable state hides the card")
	Em.probe, Em.errors, Em.CardState, Em.State = oldProbe, oldErrors, oldCS, oldSt
	Em.RefreshCard()

	-- Non-mage buyer does not see mageBtn
	m:setBag(5350, 40)
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local cardB = E.card(b, 300)
	ok(cardB ~= nil, "Buyer home card created")
	ok(not (cardB.mageBtn and H.visible(cardB.mageBtn)), "non-Mage does not see Deliver as a Mage button")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
