-- Wuber Eats: a second order right after the first, and the small badge beside the minimap when Eats has switched itself off.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function two()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" } })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40) m:setBag(5349, 20)
	m.W.Eats.SignUp() m.W.Eats.SetDelivering(true)
	w:advance(3)
	return w, m, b
end

test("v300 eats again: a buyer who orders once more at once leaves the Mage's group after the second order", function()
	local w, m, b = two()
	local function order()
		local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
		w:advance(1)
		ok(id and m.W.Eats.AcceptOrder(id), "accepted")
		w:advance(1)
		return id
	end
	local function done(id) m.W.Eats.MarkDelivered(id, "trade") b.W.Eats.MarkDelivered(id, "trade") end
	local first = order()
	w:advance(1)
	ok(w:player(BUYER).group, "control: in the Mage's group")
	done(first)
	local second = order()
	w:advance(4)
	ok(w:player(BUYER).group, "the group stays for the second order")
	done(second)
	w:advance(5)
	eq(w:player(BUYER).group, nil, "and is left after it")
	T.clean(w)
end)

test("v300 eats again: Eats that switched itself off takes its badge away", function()
	local w, m, b = two()
	local Offer = b.W.Mod("UI.Eats.Offer")
	Offer.RefreshMark()
	ok(Offer.Mark() and H.visible(Offer.Mark()), "control: a Mage is open, the badge shows")
	local log = b.W.Error
	b.W.Error = function() end
	for _ = 1, 6 do b.W.Eats.Safe("test", function() error("x") end) end
	b.W.Error = log
	ok(b.W.Eats.broken, "control: off for this session")
	w:advance(6)
	ok(not H.visible(Offer.Mark()), "no badge for what can't be ordered")
	b.W.lastError = nil
	T.clean(w)
end)

test("v300 eats again: the last stack is promised once, also when the first order named no kind of water", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" } })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = "Orgrimmar" })
	local s = T.rider(w, "Sela Stranger", { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 20)
	m.W.Eats.SignUp() m.W.Eats.SetDelivering(true) w:advance(3)
	local heard = {}
	local real = m.W.Eats.SendBeacon
	m.W.Eats.SendBeacon = function(t) heard[#heard + 1] = t return real(t) end
	local one = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(one and m.W.Eats.AcceptOrder(one), "control: the first is accepted") w:advance(1)
	m.W.Eats.CanMake = function() return 0 end -- (no more of it can be made)
	local two = s.W.Eats.PlaceOrder(s.W.Key(MAGE), { { item = 5350, stacks = 1 } })
	w:advance(1)
	if two then ok(not m.W.Eats.AcceptOrder(two), "not promised twice") end
	w:advance(120)
	ok(#heard > 0, "control: the Mage was heard")
	eq(heard[#heard].readyWater, 0, "nor called ready")
	T.clean(w)
end)
