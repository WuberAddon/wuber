-- Cases taken out of tests/mutants270/eats_tracker_test.lua when version 3 was split up: they look at the screens of the part "eats" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("m270 eats.tracker: buyer pin tip, line hide/show & stacking, courier rank title, height return", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, { spot = { mapID = 1454, x = 0.25, y = 0.75, zone = "Orgrimmar", sub = "" } })
	local b = T.rider(w, T.BEA, { class = "WARRIOR", spot = { mapID = 1454, x = 0.50, y = 0.50, zone = "Orgrimmar", sub = "" } })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)

	local id = b.W.Eats.PlaceOrder(b.W.Key(T.ANA), { { item = "w", stacks = 1 } })
	w:advance(1)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)

	-- Give courier a rank so L112 matches c.key == o.mage
	local oldCouriers = b.W.Eats.Couriers
	b.W.Eats.Couriers = function() return { { key = b.W.Key(T.ANA), rank = 1 } } end

	local holder = b.env.CreateFrame("Frame", nil, b.env.UIParent)
	holder:SetSize(320, 400)
	local h = b.W.Eats.TrackerDraw(holder, 300, 0)
	-- L87 & L149: TrackerDraw returns positive height (> PANEL_H)
	ok(type(h) == "number" and h > 120, "TrackerDraw returns positive height")

	local tr = holder.wuberEatsTracker
	ok(tr ~= nil, "buyer tracker built")
	-- L112: the Mage's name and the title for rank 1. (3.0.0) Once, over the map: UI.Eats.Shop draws them on the order's card
	local card = E.card(b, 324)
	w:advance(0.5)
	local sh = card.shop
	ok(H.visible(sh.status) and E.text(sh.status):find(T.ANA, 1, true) ~= nil, "the headline has the Mage's name: " .. E.text(sh.status))
	ok(H.visible(sh.headSub) and E.text(sh.headSub):find(b.W.Eats.TitleName(1), 1, true) ~= nil, "the rank title stands under the name")
	b.W.Eats.Couriers = oldCouriers -- (both the map and the card read the rank from it)

	-- L49: hovering pin on buyer tracker calls PinTip and shows tooltip
	local tipShown = false
	local oldTip = b.W.Theme.TipShow
	b.W.Theme.TipShow = function(_, first, ...)
		if first then tipShown = true end
		return oldTip(_, first, ...)
	end
	local onEnter = tr.pin:GetScript("OnEnter")
	if onEnter then onEnter(tr.pin) end
	b.W.Theme.TipShow = oldTip
	eq(tipShown, true, "buyer pin OnEnter shows PinTip tooltip")

	-- L78: empty joke/status line is hidden
	ok(H.visible(tr.estimate) and not H.visible(tr.status), "the line with words is shown, the empty one is not")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
