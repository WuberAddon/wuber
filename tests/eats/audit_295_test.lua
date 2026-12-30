-- Wuber Eats checked from end to end after 2.9.5. Each fix has a test that failed before it:
--   1. A Mage inside a dungeon, raid or battleground stayed in every buyer's list (with "?" for the zone: the game gives
--      no map there) and an order could be sent to a Mage who cannot come. A driver pauses there; now Delivering does too.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats audit 295"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

-- a delivering Mage (40 water) and a buyer who hears the beacon, on the network the game runs
local function pair()
	local w = T.newWorld({ seed = 2 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local m = E.mage(w, MAGE, { level = 60 })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w, 30)
	m:setBag(5350, 40)
	m.W.UI.Show("home")
	w:advance(3)
	m.W.Eats.SignUp()
	eq(m.W.Eats.SetDelivering(true), true, "setup: Delivering: on")
	b.W.UI.Show("home")
	ok(until_(w, 90, function() return b.W.Eats.OpenCourierCount() == 1 end) ~= nil, "setup: the buyer lists the Mage")
	return w, m, b
end

for _, kind in ipairs({ "party", "raid", "pvp" }) do
	test("eats audit 295: a Mage inside an instance (" .. kind .. ") is not offered to buyers, and is again once outside", function()
		local w, m, b = pair()
		m.player.instance = kind
		m:fire("PLAYER_ENTERING_WORLD", false, false)
		w:advance(5)
		eq(m.W.Eats.Delivering(), true, "Delivering stays on (paused, as a driver)")
		eq(m.W.Eats.PauseReason(), "instance", "the pause says why")
		eq(b.W.Eats.OpenCourierCount(), 0, "Mages the buyer lists while the only one is inside")
		m.W.UI.Show("home")
		w:advance(1)
		m.W.Eats.OpenMage()
		w:advance(1)
		ok(table.concat(E.words(E.console(m)), " / "):find("Paused: in an instance", 1, true) ~= nil,
			"the Mage's console says why: " .. table.concat(E.words(E.console(m)), " / "))
		m.player.instance = nil
		m:fire("PLAYER_ENTERING_WORLD", false, false)
		-- (the beacon that says "on" again falls into the quiet after a loading screen; the direct ask, EATS.DIRECT_AFTER, tells the
		-- buyers at once. Without it the next beacon does, a minute later.)
		local limit = m.W.Eats.EATS.DIRECT_AFTER and 8 or m.W.Eats.EATS.BEACON_EVERY + 5
		ok(until_(w, limit, function() return b.W.Eats.OpenCourierCount() == 1 end) ~= nil, "outside again: listed within " .. limit .. " s")
		T.clean(w)
	end)
end

test("eats audit 295: an order that reaches a Mage who just went inside is answered busy at once", function()
	local w, m, b = pair()
	m.player.instance = "party"
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id ~= nil, "setup: the order went")
	local t = until_(w, 50, function() return (b.W.Eats.Order(id) or {}).state ~= "waiting" end)
	eq((b.W.Eats.Order(id) or {}).state, "busy", "the buyer reads busy")
	ok(t ~= nil and t < 10, "within seconds (took " .. tostring(t) .. " s)")
	T.clean(w)
end)

test("eats audit 295: an accepted order goes on while the Mage is inside for a moment", function()
	local w, m, b = pair()
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(id), true, "setup: accepted")
	w:advance(2)
	m.player.instance = "party"
	w:advance(30)
	eq((b.W.Eats.Order(id) or {}).state, "accepted", "the buyer's order")
	m.player.instance = nil
	w:advance(3)
	eq((m.W.Eats.Order(id) or {}).state, "accepted", "the Mage's order")
	T.clean(w)
end)

-- 2. The list of Mages stopped at 6 with no sign that there were more: with 7 or more delivering, a buyer's friend could
--    be heard and never be listed.
test("eats audit 295: with 8 Mages delivering the list shows all 8", function()
	local w, _, b = pair()
	w.channelLimit = 40
	for i = 1, 7 do
		w:inject("Mage N" .. ("abcdefg"):sub(i, i), "E~1~e1~1~H~40~20~5000~1411~0", "CHANNEL", nil, "WUBER", b.W.CHANNEL)
	end
	w:advance(1)
	eq(b.W.Eats.OpenCourierCount(), 8, "setup: Mages the buyer hears")
	eq(b.W.Eats.OpenOrder(nil), true, "setup: the list opens")
	w:advance(1)
	local seen, rows = {}, 0
	for _, s in ipairs(b:visibleTexts()) do
		s = tostring(s)
		for _, c in ipairs(b.W.Eats.Couriers()) do
			if s:find(tostring(c.name), 1, true) and not seen[c.key] then seen[c.key], rows = true, rows + 1 end
		end
	end
	eq(rows, 8, "Mages with a row on screen")
	T.clean(w)
end)
