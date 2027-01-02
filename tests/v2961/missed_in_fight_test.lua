-- 2.9.9, Wuber Eats: a Mage in a fight can neither accept nor decline (Eats.AcceptOrder, Eats.DeclineOrder), so an order that
-- runs out while she fights is not one she missed, whether her own clock or the buyer's word ends it. One that runs out with
-- no fight on is, as before (tests/v2961/missed_orders_test.lua, tests/eats/fixes_282_test.lua).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 missed in a fight"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local S = dofile(T.dir .. "/lib/strangers.lua")

local function setup()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	T.settle(w)
	m:setBag(5350, 200)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local n = 0
	local function order(name)
		if not w:player(name) then S.online(w, name) end
		n = n + 1
		local id = ("ORD%03d"):format(n)
		w:inject(name, "O~1~o~e1~" .. id .. "~1411~wx1", "WHISPER", m)
		eq((m.W.Eats.Order(id) or {}).state, "waiting", "setup: " .. name .. "'s order waits")
		return id
	end
	return w, m, order
end

test("2961 missed in a fight: two orders that run out on her own clock while she fights leave Delivering on", function()
	local w, m, order = setup()
	w:enterCombat(m)
	local a, b = order("Dorna"), order("Elsbet")
	eq(m.W.Eats.AcceptOrder(a), false, "setup: no answer is possible in a fight")
	w:advance(48)
	eq(m.W.Eats.Order(a).state, "noanswer", "the first ran out")
	eq(m.W.Eats.Order(b).state, "noanswer", "and the second")
	eq(m.W.Eats.Delivering(), true, "she is still delivering")
	T.clean(w)
end)

test("2961 missed in a fight: the same when the buyers' clocks run out first", function()
	local w, m, order = setup()
	w:enterCombat(m)
	for _, name in ipairs({ "Dorna", "Elsbet" }) do
		local id = order(name)
		w:advance(40)
		w:inject(name, "O~1~x~e1~" .. id .. "~t", "WHISPER", m)
		eq(m.W.Eats.Order(id).state, "noanswer", name .. "'s order ran out")
	end
	eq(m.W.Eats.Delivering(), true, "she is still delivering")
	T.clean(w)
end)

test("2961 missed in a fight: two that run out after the fight are two missed ones", function()
	local w, m, order = setup()
	w:enterCombat(m)
	order("Dorna")
	w:advance(48)
	w:leaveCombat(m)
	order("Dorna")
	w:advance(48)
	eq(m.W.Eats.Delivering(), true, "one missed since the fight")
	order("Elsbet")
	w:advance(48)
	eq(m.W.Eats.Delivering(), false, "two in a row: Delivering is off")
	ok(not m.W.InCombat(), "setup: no fight")
	T.clean(w)
end)
