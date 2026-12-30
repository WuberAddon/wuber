-- Cases taken out of tests/mutants270/eats_shop_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("m270 eats.shop: refusal notes (combat/live/wait/mage) and put hide/show", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, { spot = "Orgrimmar" })
	local b = T.rider(w, T.BEA, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)

	local card = E.card(b, 300)
	card.open(true)
	local shop = card.shop
	ok(shop ~= nil, "Shop built inside buyer card")
	-- Click first mage row to open sheet
	ok(shop.rows and shop.rows[1] and H.visible(shop.rows[1]), "Mage row shown in list")
	shop.rows[1]:Click() -- direct-click: mutant guard invokes row pill OnClick on standalone test holder
	eq(shop.st.mode, "sheet", "clicking Mage row opens order sheet")
	-- Add 1 water stack so Order button is active
	shop.addWater:Click() -- direct-click: mutant guard invokes stepper OnClick on standalone test holder

	-- L60: combat refusal note
	local oldPlace = b.W.Eats.PlaceOrder
	b.W.Eats.PlaceOrder = function() return nil, "combat" end
	shop.order:Click() -- direct-click: mutant guard invokes order pill OnClick on standalone test holder
	eq(E.text(shop.note), b.W.Eats.SHOP_WORDS.combat, "combat why shows After combat")

	-- L61: live refusal note
	b.W.Eats.PlaceOrder = function() return nil, "live" end
	shop.order:Click() -- direct-click: mutant guard invokes order pill OnClick on standalone test holder
	ok(E.text(shop.note):find("already have an order", 1, true) ~= nil, "live why shows already have an order")

	-- L62: wait refusal note with default secs fallback
	b.W.Eats.PlaceOrder = function() return nil, "wait", nil end
	shop.order:Click() -- direct-click: mutant guard invokes order pill OnClick on standalone test holder
	ok(E.text(shop.note):find("30", 1, true) ~= nil, "wait why with nil secs defaults to 30")

	-- L65: mage refusal note
	b.W.Eats.PlaceOrder = function() return nil, "mage" end
	shop.order:Click() -- direct-click: mutant guard invokes order pill OnClick on standalone test holder
	ok(E.text(shop.note):find("delivering", 1, true) ~= nil, "mage why shows not delivering")

	-- L128: clearing note hides the note fontstring
	b.W.Eats.PlaceOrder = oldPlace
	shop.st.note = nil
	b.W.Eats.RefreshCard()
	ok(not H.visible(shop.note), "empty note is hidden by put()")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
