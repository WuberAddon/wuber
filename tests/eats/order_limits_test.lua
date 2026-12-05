-- Wuber Eats E3, the order limits (EATS in Wuber/Eats/Net.lua, used by Wuber/Eats/Order.lua): one live order per buyer,
-- EATS.CANCEL_WAIT after the buyer's own cancel, at most EATS.ORDERS_PER_10MIN orders in 10 minutes, at most
-- EATS.WAITING_PER_MAGE orders waiting on one Mage (the next one is told "busy"), and after orders to EATS.SILENT_MAGES
-- different Mages with no answer: "Orders aren't getting through on this client", with nothing ever resent.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats order limits"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function deliver(w, m)
	m:setBag(5350, 200)
	m:setBag(5349, 200)
	local Em = m.W.Eats
	if type(Em) == "table" and type(Em.SignUp) == "function" then
		Em.SignUp()
		Em.SetDelivering(true)
	end
end

local function ready(c)
	local there = type(c.W.Eats) == "table" and type(c.W.Eats.PlaceOrder) == "function"
	ok(there, "Eats.PlaceOrder is there")
	return there
end

local ROWS = { { item = "w", stacks = 1 } }

test("eats order limits: a second live order is refused; 30 s after a cancel; the fifth in 10 minutes", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	deliver(w, m)
	w:advance(3)
	if not ready(b) then T.clean(w) return end
	local Eb, key = b.W.Eats, b.W.Key(MAGE)
	local id = Eb.PlaceOrder(key, ROWS)
	ok(type(id) == "string", "the first order")
	w:advance(1)
	local no, why = Eb.PlaceOrder(key, ROWS)
	eq(no, nil, "a second live order is refused")
	eq(why, "live", "why")
	Eb.CancelOrder(id)
	w:advance(1)
	no, why = Eb.PlaceOrder(key, ROWS)
	eq(no, nil, "refused right after a cancel")
	eq(why, "wait", "why")
	w:advance(Eb.EATS.CANCEL_WAIT + 1)
	local n = 1
	for i = 2, Eb.EATS.ORDERS_PER_10MIN do
		local idi = Eb.PlaceOrder(key, ROWS)
		ok(type(idi) == "string", "order " .. i)
		if idi then n = n + 1 end
		w:advance(1)
		Eb.CancelOrder(idi)
		w:advance(Eb.EATS.CANCEL_WAIT + 1)
	end
	eq(n, 4, "four orders went out")
	no, why = Eb.PlaceOrder(key, ROWS)
	eq(no, nil, "the fifth in 10 minutes is refused")
	eq(why, "limit", "why")
	w:advance(600)
	ok(type(Eb.PlaceOrder(key, ROWS)) == "string", "ten minutes later it goes")
	T.clean(w)
end)

test("eats order limits: the fourth order waiting on one Mage is told busy", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local names = { T.BEA, T.CAL, "Dorna", "Elsbet" }
	local buyers = {}
	for i, name in ipairs(names) do buyers[i] = T.rider(w, name, { class = "WARRIOR" }) end
	T.settle(w)
	deliver(w, m)
	w:advance(3)
	if not ready(buyers[1]) then T.clean(w) return end
	local ids = {}
	for i, b in ipairs(buyers) do
		ids[i] = b.W.Eats.PlaceOrder(b.W.Key(MAGE), ROWS)
		w:advance(1)
	end
	eq(#m.W.Eats.Offers(), m.W.Eats.EATS.WAITING_PER_MAGE, "three wait on the Mage")
	for i = 1, 3 do eq((buyers[i].W.Eats.Order(ids[i]) or {}).state, "waiting", "buyer " .. i .. " waits") end
	local b4 = buyers[4]
	eq((b4.W.Eats.Order(ids[4]) or {}).state, "busy", "the fourth is told busy")
	T.clean(w)
end)

test("eats order limits: three silent Mages: 'Orders aren't getting through on this client', nothing resent", function()
	local w = T.newWorld()
	local mages = {}
	for i, name in ipairs({ T.ANA, T.CAL, "Mirelle" }) do mages[i] = E.mage(w, name) end
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	for _, m in ipairs(mages) do deliver(w, m) end
	w:advance(3)
	if not ready(b) then T.clean(w) return end
	local Eb = b.W.Eats
	-- the Mages never answer (to the buyer it looks the same as the design's U2: whispers that never arrive)
	local NAMES = { T.ANA, T.CAL, "Mirelle" }
	for i in ipairs(mages) do
		eq(Eb.Silent(), false, "not yet after " .. (i - 1))
		local id = Eb.PlaceOrder(b.W.Key(NAMES[i]), ROWS)
		ok(type(id) == "string", "order " .. i)
		w:advance(Eb.EATS.ANSWER_WAIT + 1)
		eq((Eb.Order(id) or {}).state, "noanswer", "no answer " .. i)
		w:advance(Eb.EATS.CANCEL_WAIT + 1)
	end
	eq(Eb.Silent(), true, "three silent Mages")
	eq(Eb.SilentText(), b.W.L["Orders aren't getting through on this client"], "the line")
	local os = 0
	for _, e in ipairs(T.msgs(w, "O", BUYER)) do if T.fields(e)[3] == "o" then os = os + 1 end end
	eq(os, 3, "three orders, nothing resent")
	w:advance(600)
	os = 0
	for _, e in ipairs(T.msgs(w, "O", BUYER)) do if T.fields(e)[3] == "o" then os = os + 1 end end
	eq(os, 3, "still three ten minutes later: no loop")
	T.clean(w)
end)
