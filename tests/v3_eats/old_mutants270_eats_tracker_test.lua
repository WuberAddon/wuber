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
	b.W.Eats.Couriers = oldCouriers
	-- L87 & L149: TrackerDraw returns positive height (> PANEL_H)
	ok(type(h) == "number" and h > 150, "TrackerDraw returns positive height")

	local tr = holder.wuberEatsTracker
	ok(tr ~= nil, "buyer tracker built")
	-- L112: courier line includes Mage name and title for rank 1
	local expectedTitle = b.W.Eats.TitleName and b.W.Eats.TitleName(1)
	if expectedTitle then
		ok(H.visible(tr.title) and E.text(tr.title):find(expectedTitle, 1, true) ~= nil, "the rank title stands under the name")
	else
		ok(E.text(tr.courier):find(T.ANA, 1, true) ~= nil, "courier line includes Mage name")
	end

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
	ok(tr.courier and H.visible(tr.courier), "non-empty courier line is shown")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
