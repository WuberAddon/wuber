local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("v292 pi Eats.Order: accepted order timed out by buyer ends as timeout on Mage", function()
	local w, m, b, id = E.accepted()
	if not id then ok(false, "an accepted order") T.clean(w) return end
	local o = m.W.Eats.Order(id)
	eq(o.state, "accepted", "order is accepted on Mage side")
	local mod = m.W.Mod("Eats.Order")
	mod.heardX({ id = id, why = "t" }, { name = o.buyerName, key = o.buyer })
	eq((m.W.Eats.Order(id) or {}).state, "timeout", "buyer timeout should end as timeout, not bcancel")
	T.clean(w)
end)

test("v292 pi Eats.Order: waiting order timed out by buyer still ends as noanswer on Mage", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, T.ANA)
	local b = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local id = b.W.Eats.PlaceOrder(b.W.Key(m.player.name), { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } })
	w:advance(1)
	if not id then ok(false, "a waiting order") T.clean(w) return end
	local o = m.W.Eats.Order(id)
	eq(o.state, "waiting", "order is waiting on Mage side")
	w:advance(m.W.Eats.TUNE.missedAfter) -- (2.9.7) "timed out" counts as no answer once the offer stood this long; sooner it was taken back
	eq((m.W.Eats.Order(id) or {}).state, "waiting", "and it still waits, a moment before it runs out")
	local mod = m.W.Mod("Eats.Order")
	w:advance(m.W.Eats.TUNE.missedAfter)
	mod.heardX({ id = id, why = "t" }, { name = o.buyerName, key = o.buyer })
	eq((m.W.Eats.Order(id) or {}).state, "noanswer", "waiting order timeout ends as noanswer")
	T.clean(w)
end)
