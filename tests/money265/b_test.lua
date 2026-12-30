-- Money tests, group B (2.6.5 review): a driver /reload and what the rider was promised.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local Old = dofile(T.dir .. "/lib/old_ways.lua")
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, TESTCHAR = "Ana Smith", "Wuber TestCharacter"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- A solo driver in Undercity and a Wuber rider with money. The driver's price is set before it opens.
local function scene(price)
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10 })
	local r = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	local s = { w = w, a = a, r = r }
	s.DR = a.W.Drive
	s.DR.SetPrice(price)
	s.DR.SetOpen(true)
	w:advance(8)
	return s
end

-- A rider asks at 10000; the driver invites her, then raises the public price to 20000 and reloads before she joins.
-- She does not auto-join (her own setting), so the invite waits for her click.
local function invited_then_reloaded()
	local s = scene(10000)
	local w, DR = s.w, s.DR
	s.r.W.db.autoAccept = false
	ok(s.r.W.RequestRide(key(ANA)), "requested")
	w:advance(8)
	local c = DR.customers[key(TESTCHAR)]
	ok(c and c.wuberRide, "the driver took the ride")
	eq(c.state, "invited", "invited, not joined yet")
	eq(c.price, 10000, "the fare agreed is 10000")
	s.ride = c.wuberRide
	DR.SetPrice(20000)
	w:advance(1)
	s.a2 = w:reload(s.a)
	w:advance(1)
	return s
end

test("money 265: a driver reload while a rider is invited keeps her booking and her agreed fare when she then joins", function()
	local s = invited_then_reloaded()
	local w = s.w
	s.r.env.AcceptGroup()
	w:advance(3)
	local c = s.a2.W.Drive.customers[key(TESTCHAR)]
	ok(c, "the driver has a card for her")
	eq(c and c.wuberRide, s.ride, "it is her booking (same ride id)")
	eq(c and c.price, 10000, "the fare agreed when she asked, not today's price")
	T.clean(w)
end)

test("money 265: a driver reload while a rider is invited leaves the driver a card to follow up when she does not join", function()
	local s = invited_then_reloaded()
	local w = s.w
	w:advance(5)
	local c = s.a2.W.Drive.customers[key(TESTCHAR)]
	ok(c, "the driver has a card for her")
	eq(c and c.wuberRide, s.ride, "it is her booking (same ride id)")
	eq(c and c.price, 10000, "the fare agreed when she asked")
	T.clean(w)
end)
