-- 2.9.9, Wuber Eats, the Mage's side: what counts as an order she missed, and how many orders one buyer may put in front of
-- her. An order the buyer takes back within its first half minute was never missed, whatever word it is taken back with; one
-- that stood its time is (tests/eats/fixes_282_test.lua). The Mage's own Wuber keeps the buyer's limit too: four orders in ten
-- minutes, the fifth is answered "busy" without a word to her. And the last of the three waiting places is for a buyer who did
-- not just take an order back here.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 missed orders"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local S = dofile(T.dir .. "/lib/strangers.lua")
local MAGE, BUYER = T.ANA, T.BEA
local ROWS = { { item = "w", stacks = 1 } }

-- how many offers were put in front of her
local function shown(m)
	local n = 0
	for _, f in ipairs(m.fired) do if f.name == "EATS" and f.args[1] == "offer" then n = n + 1 end end
	return n
end

-- a Mage who is delivering, a real buyer who lists her, and players who send their messages by hand
local function setup()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 200)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local c = { w = w, m = m, b = b, key = b.W.Key(MAGE), n = 0 }
	function c.order(name) -- an order of that player reaches her; returns its id
		if not w:player(name) then S.online(w, name) end
		c.n = c.n + 1
		local id = ("ORD%03d"):format(c.n)
		w:inject(name, "O~1~o~e1~" .. id .. "~1411~wx1", "WHISPER", m)
		return id
	end
	function c.back(name, id, why) w:inject(name, "O~1~x~e1~" .. id .. "~" .. (why or "c"), "WHISPER", m) end
	function c.state(id) return (m.W.Eats.Order(id) or {}).state end
	function c.answers(id)
		local out = {}
		for _, f in ipairs(E.sent(w, MAGE, "d")) do if f[5] == id then out[#out + 1] = f[6] end end
		return table.concat(out, ",")
	end
	return c
end

test("2961 missed orders: orders taken back at once never switch Delivering off", function()
	local c = setup()
	for i = 1, 3 do
		local id = c.order("Dorna")
		eq(c.state(id), "waiting", "setup: order " .. i .. " waits")
		c.w:advance(1)
		c.back("Dorna", id, "t")
		eq(c.state(id), "bcancel", "the buyer took it back")
		c.w:advance(1)
	end
	eq(c.m.W.Eats.Delivering(), true, "she is still delivering")
	c.w:advance(60)
	ok(c.b.W.Eats.PlaceOrder(c.key, ROWS), "and a buyer orders from her")
	T.clean(c.w)
end)

test("2961 missed orders: orders of two buyers, both taken back after ten seconds: still delivering", function()
	local c = setup()
	for _, name in ipairs({ "Dorna", "Elsbet", "Dorna", "Elsbet" }) do
		local id = c.order(name)
		c.w:advance(10)
		c.back(name, id, "t")
	end
	eq(c.m.W.Eats.Delivering(), true, "she is still delivering")
	T.clean(c.w)
end)

test("2961 missed orders: two orders that stood their time are two missed ones", function()
	local c = setup()
	ok(c.b.W.Eats.PlaceOrder(c.key, ROWS), "setup: a buyer's order")
	c.w:advance(48)
	c.order("Dorna") -- (3.0.0: of somebody else: the first one is not offered this Mage again so soon)
	c.w:advance(48)
	eq(c.m.W.Eats.Delivering(), false, "Delivering is off")
	T.clean(c.w)
end)

test("2961 missed orders: the buyer's own clock runs out a little before hers: that is a missed order too", function()
	local c = setup()
	for i = 1, 2 do
		local id = c.order("Dorna")
		c.w:advance(38)
		c.back("Dorna", id, "t")
		eq(c.state(id), "noanswer", "order " .. i .. " ran out")
		c.w:advance(3)
	end
	eq(c.m.W.Eats.Delivering(), false, "Delivering is off")
	T.clean(c.w)
end)

test("2961 missed orders: an order still open as she stops does not count for the next time she delivers", function()
	local c = setup()
	c.order("Dorna")
	c.w:advance(2)
	c.m.W.Eats.SetDelivering(false)
	c.w:advance(50)
	c.m.W.Eats.SetDelivering(true)
	c.order("Elsbet")
	c.w:advance(48)
	eq(c.m.W.Eats.Delivering(), true, "one missed order since she started again")
	T.clean(c.w)
end)

test("2961 missed orders: one buyer puts at most four orders in ten minutes in front of her", function()
	local c = setup()
	local ids = {}
	for i = 1, 12 do
		ids[i] = c.order("Dorna")
		c.w:advance(1)
		c.back("Dorna", ids[i])
		c.w:advance(4)
	end
	eq(shown(c.m), 4, "four offers with their sound and words")
	eq(c.answers(ids[4]), "", "the fourth was shown")
	eq(c.answers(ids[5]), "b", "the fifth hears busy")
	eq(c.m.W.Eats.Delivering(), true, "she is still delivering")
	local id = c.b.W.Eats.PlaceOrder(c.key, ROWS)
	c.w:advance(1)
	eq(c.state(id), "waiting", "another buyer's order comes through")
	c.w:advance(600)
	id = c.order("Dorna")
	eq(c.state(id), "waiting", "and ten minutes later theirs does")
	T.clean(c.w)
end)

test("2961 missed orders: a real buyer at their own limit is never told busy by hers", function()
	local c = setup()
	local Eb = c.b.W.Eats
	for round = 1, 2 do
		for i = 1, Eb.EATS.ORDERS_PER_10MIN do
			local id = Eb.PlaceOrder(c.key, ROWS)
			ok(id, "round " .. round .. ", order " .. i .. " goes")
			c.w:advance(1)
			eq(c.state(id), "waiting", "round " .. round .. ", order " .. i .. " is in front of her")
			Eb.CancelOrder(id)
			c.w:advance(Eb.EATS.CANCEL_WAIT)
		end
		eq(select(2, Eb.PlaceOrder(c.key, ROWS)), "limit", "their own Wuber says no to a fifth")
		c.w:advance(600 - Eb.EATS.ORDERS_PER_10MIN * (Eb.EATS.CANCEL_WAIT + 1) + 1)
	end
	T.clean(c.w)
end)

test("2961 missed orders: buyers who keep taking their orders back leave a place for the next one", function()
	local c = setup()
	local three, ids = { "Dorna", "Elsbet", "Mirelle" }, {}
	for _, name in ipairs(three) do ids[name] = c.order(name) end
	eq(#c.m.W.Eats.Offers(), 3, "setup: three wait")
	c.w:advance(20)
	for _, name in ipairs(three) do c.back(name, ids[name]) end
	c.w:advance(1)
	for _, name in ipairs(three) do ids[name] = c.order(name) end
	eq(#c.m.W.Eats.Offers(), 2, "two of them wait again")
	eq(c.answers(ids.Mirelle), "f", "the third hears busy")
	local id = c.b.W.Eats.PlaceOrder(c.key, ROWS)
	c.w:advance(1)
	eq(c.state(id), "waiting", "the place is there for the next buyer")
	T.clean(c.w)
end)

test("2961 missed orders: a buyer she has served orders again and gets the last place", function()
	local c = setup()
	local Em = c.m.W.Eats
	local first = c.order("Dorna")
	c.w:advance(2)
	ok(Em.AcceptOrder(first), "setup: accepted")
	ok(Em.MarkDelivered(first, "test"), "setup: delivered")
	c.order("Elsbet")
	c.order("Mirelle")
	local id = c.order("Dorna")
	eq(c.state(id), "waiting", "her next order waits beside the two others")
	T.clean(c.w)
end)
