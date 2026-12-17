-- Wuber Eats next (#1052 item 3): Waive the 30s cancel wait when a Mage stops responding mid-delivery
-- (courier beacon expired past COURIER_TTL or pin hit PIN_HIDE), and return the buyer to the Mage list.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats silent cancel"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE1, MAGE2, BUYER = T.ANA, T.CAL, T.BEA
local ROWS = { { item = "w", stacks = 1 } }

local function setupTwoMages()
	local w = T.newWorld()
	local m1 = E.mage(w, MAGE1, { level = 60, spells = { 5504 } })
	local m2 = E.mage(w, MAGE2, { level = 60, spells = { 5504 } })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	for _, m in ipairs({ m1, m2 }) do
		m:setBag(5350, 40)
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
	end
	w:advance(3)
	return w, m1, m2, b
end

test("eats silent cancel: active accepted Mage still enforces 30s cancel wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(1)
	ok(Eb.CancelOrder(id), "buyer cancelled active order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "active Mage cancel still enforces wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: waiting order (not accepted) still enforces 30s cancel wait", function()
	local w, _, _, b = setupTwoMages()
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(Eb.CancelOrder(id), "buyer cancelled waiting order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "waiting order cancel still enforces wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: Mage switching Delivering off while still sending positions keeps 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(2)
	m1.W.Eats.SetDelivering(false)
	w:advance(1)
	ok(Eb.CancelOrder(id), "buyer cancelled order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Mage still sending positions keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: Mage without position but fresh beacons for 200s keeps 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(200)
	ok(Eb.CancelOrder(id), "buyer cancelled order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Mage with fresh beacons keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: real logout for 200s waives 30s wait and opens folded card to Mage list", function()
	if not T.HAVE_UI then return end
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local card = E.card(b, 320)
	b:clickOn(card.tap)
	w:advance(0.1)
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(1)
	b:clickOn(card.tap) -- fold card shut
	w:advance(0.1)
	w:logout(m1)
	w:advance(200)
	b:clickOn(card.shop.cancel)
	w:advance(0.1)
	eq(card.isOpen, true, "folded card opens on silent cancel")
	eq(card.shop.st.mode, "list", "Shop returns to Mage list after silent-Mage cancel")
	eq(card.shop.st.dismissed, id, "cancelled silent order is dismissed")
	local id2, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	ok(type(id2) == "string", "immediate order to MAGE2 succeeds after real logout cancel (got " .. tostring(why) .. ")")
	T.clean(w)
end)

test("eats silent cancel: Mage without position switching Delivering off keeps 30s wait (3s later)", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(2)
	m1.W.Eats.SetDelivering(false)
	w:advance(3)
	ok(Eb.CancelOrder(id), "buyer cancelled order 3s after Delivering off")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Mage without position switching Delivering off keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: Mage without position switching Delivering off after 200s keeps 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(200)
	m1.W.Eats.SetDelivering(false)
	w:advance(3)
	ok(Eb.CancelOrder(id), "buyer cancelled order 3s after Delivering off at 200s")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Delivering off message after 200s keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: Mage without position real logout for 200s waives 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(2)
	w:logout(m1)
	w:advance(200)
	ok(Eb.CancelOrder(id), "buyer cancelled order after 200s real logout")
	local id2, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	ok(type(id2) == "string", "immediate order to MAGE2 succeeds after real logout without position (got " .. tostring(why) .. ")")
	T.clean(w)
end)
