-- Wuber Eats walkthrough expected-failure proof tests (#1039-#1043).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats walkthrough"
local T = ...
local H, pending, eq, ok = T.H, T.pending, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function setupCourierAndBuyer(w, mageName, buyerName, spot)
	local m = E.mage(w, mageName or MAGE, { spot = spot or "Orgrimmar" })
	local b = T.rider(w, buyerName or BUYER, { class = "WARRIOR", spot = spot or "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	return m, b
end

pending("eats walkthrough: #1039 Order shows a note when sending fails", "#1039: note/againWhy return nil for 'send' (UI/Eats/Shop.lua, UI/Eats/Handover.lua); un-pend when fixed", function()
	local w = T.newWorld()
	local m, b = setupCourierAndBuyer(w, MAGE, BUYER)
	local card = E.card(b, 320)
	card.open(true)
	w:advance(0.1)
	local sh = card.shop
	b:clickOn(sh.rows[1])
	b:clickOn(sh.addWater)
	-- simulate addon message send failing (e.g. outbox or SendAddonMessage refuses)
	b.W.SendTo = function() return false end
	b:clickOn(sh.order)
	ok(sh.note:IsShown() and E.text(sh.note) ~= "", "buyer sees a note when Order send fails")
	T.clean(w)
end)

pending("eats walkthrough: #1040 After combat note clears when combat ends on Shop and Card", "#1040: UI/Eats/Shop.lua and UI/Eats/Card.lua do not clear combat note on PLAYER_REGEN_ENABLED; un-pend when fixed", function()
	local w = T.newWorld()
	local m, b = setupCourierAndBuyer(w, MAGE, BUYER)
	local card = E.card(b, 320)
	card.open(true)
	w:advance(0.1)
	local sh = card.shop
	b:clickOn(sh.rows[1])
	b:clickOn(sh.addWater)
	w:enterCombat(b)
	b:clickOn(sh.order)
	eq(E.text(sh.note), b.W.L["After combat"], "Shop shows After combat during combat")
	w:leaveCombat(b)
	w:advance(0.2)
	ok(not sh.note:IsShown() or E.text(sh.note) == "", "Shop clears After combat when combat ends")
	T.clean(w)
end)

pending("eats walkthrough: #1041 Mage console shows The buyer cancelled the order after buyer cancels", "#1041: Eats.Offers drops ended orders immediately so WORDS.bcancel never shows (Eats/Order.lua); un-pend when fixed", function()
	local w, m, b, id = E.accepted()
	local cardM = E.card(m, 340)
	cardM.mageOpen = true
	m.W.Eats.RefreshCard()
	w:advance(0.1)
	local con = cardM.conHolder.wuberEatsConsole
	ok(con and con.offer:IsShown(), "Mage console shows the accepted offer")
	b.W.Eats.CancelOrder(id)
	w:advance(1)
	ok(E.says(con, m.W.L["The buyer cancelled the order"]), "Mage console shows The buyer cancelled the order")
	T.clean(w)
end)

pending("eats walkthrough: #1042 Mage tracker explains when buyer is in an instance without coordinates", "#1042: UI/Eats/Tracker.lua DrawTrack leaves tr.status nil when buyer has no coordinates; un-pend when fixed", function()
	local w = T.newWorld()
	local m, b = setupCourierAndBuyer(w, MAGE, BUYER, "Orgrimmar")
	-- buyer is in a zone with a map id but nil coordinates (instance)
	b.W.MyPosition = function() return 1454, nil, nil end
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	local cardM = E.card(m, 340)
	cardM.mageOpen = true
	m.W.Eats.RefreshCard()
	w:advance(0.1)
	local con = cardM.conHolder.wuberEatsConsole
	local tr = con.track and con.track.wuberEatsTrack
	ok(tr and tr.status:IsShown() and E.text(tr.status) ~= "", "Mage tracker shows a status note when buyer has no coordinates")
	T.clean(w)
end)

pending("eats walkthrough: #1043 Mage console shows all accepted orders even with 3 waiting offers", "#1043: UI/Eats/Shop.lua DrawOffers caps at MAX_OFFERS=4 hiding accepted orders; un-pend when fixed", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = "Orgrimmar" })
	local buyers = {}
	for i = 1, 5 do
		buyers[i] = T.rider(w, "Buyer" .. i, { class = "WARRIOR", spot = "Orgrimmar" })
	end
	T.settle(w)
	m:setBag(5350, 120)
	m:setBag(5349, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	-- accept 2 orders first
	local id1 = buyers[1].W.Eats.PlaceOrder(buyers[1].W.Key(MAGE), { { item = "w", stacks = 1 } })
	local id2 = buyers[2].W.Eats.PlaceOrder(buyers[2].W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(m.W.Eats.AcceptOrder(id1), "accepted order 1")
	ok(m.W.Eats.AcceptOrder(id2), "accepted order 2")
	-- now 3 more waiting offers arrive (WAITING_PER_MAGE = 3)
	for i = 3, 5 do
		buyers[i].W.Eats.PlaceOrder(buyers[i].W.Key(MAGE), { { item = "w", stacks = 1 } })
	end
	w:advance(1)
	local cardM = E.card(m, 340)
	cardM.mageOpen = true
	m.W.Eats.RefreshCard()
	w:advance(0.1)
	local con = cardM.conHolder.wuberEatsConsole
	local slots = con.offer and con.offer.wuberOffers or {}
	local shownAccepted = 0
	for _, slot in ipairs(slots) do
		if slot.order and slot.order.state == "accepted" and slot.reach and slot.reach:IsShown() then
			shownAccepted = shownAccepted + 1
		end
	end
	eq(shownAccepted, 2, "both accepted orders remain visible with Can't reach them")
	T.clean(w)
end)
