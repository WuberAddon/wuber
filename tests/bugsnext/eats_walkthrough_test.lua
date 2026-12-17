-- Wuber Eats walkthrough proof tests (#1039-#1043).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats walkthrough"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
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

test("eats walkthrough: #1039 Order and Order again show a note when sending fails", function()
	local w = T.newWorld()
	local m, b = setupCourierAndBuyer(w, MAGE, BUYER)
	local card = E.card(b, 320)
	card.open(true)
	w:advance(0.1)
	local sh = card.shop
	b:clickOn(sh.rows[1])
	b:clickOn(sh.addWater)
	-- stub: W.SendTo returns false when the outbox refuses or SendAddonMessage fails (fake game always succeeds otherwise)
	b.W.SendTo = function() return false end
	b:clickOn(sh.order)
	ok(sh.note:IsShown() and E.text(sh.note) ~= "", "buyer sees a note when Order send fails")
	T.clean(w)
end)

test("eats walkthrough: #1039b Order again shows a note when sending fails", function()
	local w, m, b, id = E.accepted()
	b.W.Eats.GotIt(id)
	w:advance(0.1)
	local card = E.card(b, 320)
	card.open(true)
	w:advance(0.1)
	local strip = card.shop.holder.wuberStrip
	ok(strip and strip.again:IsShown(), "Order again is shown after delivery")
	-- stub: W.SendTo returns false when the outbox refuses or SendAddonMessage fails (fake game always succeeds otherwise)
	b.W.SendTo = function() return false end
	b:clickOn(strip.again)
	ok(strip.noteLine:IsShown() and E.text(strip.noteLine) ~= "", "buyer sees a note when Order again send fails")
	T.clean(w)
end)

test("eats walkthrough: #1040 After combat note clears when combat ends on Shop and Card", function()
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
	b:clickOn(card.tap)
	eq(E.text(card.noteLine), b.W.L["After combat"], "Card shows After combat during combat")
	w:leaveCombat(b)
	w:advance(0.2)
	ok(not sh.note:IsShown() or E.text(sh.note) == "", "Shop clears After combat when combat ends")
	ok(not card.noteLine:IsShown() or E.text(card.noteLine) == "", "Card clears After combat when combat ends")
	-- Mage offer holder combat note also clears on PLAYER_REGEN_ENABLED
	w:enterCombat(m)
	local cardM = E.card(m, 340)
	cardM.mageOpen = true
	m.W.Eats.RefreshCard()
	w:advance(0.1)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	local con = cardM.conHolder.wuberEatsConsole
	local slot = con.offer and con.offer.wuberOffers and con.offer.wuberOffers[1]
	ok(slot and slot.accept:IsShown(), "Mage sees Accept button")
	m:clickOn(slot.accept)
	eq(E.text(con.offer.wuberNoteLine), m.W.L["After combat"], "Mage offer shows After combat during combat")
	w:leaveCombat(m)
	w:advance(0.2)
	ok(not con.offer.wuberNoteLine:IsShown() or E.text(con.offer.wuberNoteLine) == "", "Mage offer clears After combat when combat ends")
	T.clean(w)
end)

test("eats walkthrough: #1041 Mage console shows The buyer cancelled the order after buyer cancels", function()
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
	-- toggling delivering off clears the stale cancel notice
	m.W.Eats.SetDelivering(false)
	w:advance(0.2)
	ok(not E.says(con, m.W.L["The buyer cancelled the order"]), "Mage console clears cancel notice when delivering turns off")
	T.clean(w)
end)

test("eats walkthrough: #1042 Mage tracker explains when buyer is in an instance without coordinates", function()
	local w = T.newWorld()
	local m, b = setupCourierAndBuyer(w, MAGE, BUYER, "Orgrimmar")
	-- normal buyer at t=0 right after accept: no false-positive warning before w arrives
	local idNormal = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	m.W.Eats.AcceptOrder(idNormal)
	local cardM0 = E.card(m, 340)
	cardM0.mageOpen = true
	m.W.Eats.RefreshCard()
	local con0 = cardM0.conHolder.wuberEatsConsole
	local tr0 = con0.track and con0.track.wuberEatsTrack
	ok(not (tr0 and tr0.status:IsShown() and E.text(tr0.status) == m.W.L["Position not shared by the game here"]),
		"Mage tracker does not falsely warn at t=0 before buyer position arrives")
	b.W.Eats.CancelOrder(idNormal)
	w:advance(31)

	-- stub: W.MyPosition returns map with nil coordinates to simulate an instance where Blizzard hides player coords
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

test("eats walkthrough: #1043 Mage console shows all accepted orders even with 3 waiting offers", function()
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
