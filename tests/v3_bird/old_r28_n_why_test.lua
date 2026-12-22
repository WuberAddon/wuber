-- Cases taken out of tests/r28/r28_n_why_test.lua when version 3 was split up: they look at the screens of the part "bird" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

---------------------------------------------------------------------------
-- UI.Bird.Why: Skip the bird
---------------------------------------------------------------------------

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function bird()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime() }
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	return w, r, W, W.Mod("UI.Bird")
end
local function birdUp(Mod) return Mod.Card() and H.visible(Mod.Card()) end
local function openMap(w, r) w:openTaxiMap(r, NODES) w:advance(0.5) end

test("r28 REC-01: Skip the bird shows and Why says nothing; closed, already shown for this flight map", function()
	local w, r, W, Mod = bird()
	eq(Mod.Why(), "Skip the bird: no flight map is open.", "no map yet")
	openMap(w, r)
	ok(birdUp(Mod), "control: the card shows")
	eq(Mod.Why(), nil, "showing: nothing to say")
	Mod.Card().x:Click()
	w:advance(0.5)
	ok(not birdUp(Mod), "closed")
	eq(Mod.Why(), "Skip the bird: already shown for this flight map.", "the line")
	T.clean(w)
end)

test("r28 REC-01: Skip the bird off in Settings, in combat, during a ride: no card, Why names each", function()
	local w, r, W, Mod = bird()
	W.db.birdTip = false
	openMap(w, r)
	ok(not birdUp(Mod), "off: no card")
	eq(Mod.Why(), "Skip the bird: off. Turn Flight offers on in Settings, Riding.", "off")
	w:closeTaxiMap(r)
	W.db.birdTip = nil
	r.player.combat = true
	openMap(w, r)
	ok(not birdUp(Mod), "combat: no card")
	eq(Mod.Why(), "Skip the bird: not in combat.", "combat")
	w:closeTaxiMap(r)
	r.player.combat = false
	W.ride = { id = "b1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
	openMap(w, r)
	ok(not birdUp(Mod), "ride: no card")
	eq(Mod.Why(), "Skip the bird: your ride is waiting for its summon.", "ride")
	T.clean(w)
end)

test("r28 REC-01: Skip the bird with no open driver, an unknown flight, a short flight: no card, Why names each", function()
	local w, r, W, Mod = bird()
	W.drivers["mia runner"].state = "paused"
	openMap(w, r)
	ok(not birdUp(Mod), "nobody open: no card")
	eq(Mod.Why(), "Skip the bird: no driver is open.", "nobody open")
	w:closeTaxiMap(r)
	W.drivers["mia runner"].state = "open"
	W.FlightCost = function() return nil end
	openMap(w, r)
	ok(not birdUp(Mod), "unknown flight: no card")
	eq(Mod.Why(), "Skip the bird: Wuber does not know the flight from here to Tarren Mill yet.", "unknown")
	w:closeTaxiMap(r)
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 80, "own" end
	openMap(w, r)
	ok(not birdUp(Mod), "80 s flight (50 s back): no card")
	eq(Mod.Why(), "Skip the bird: the flight to Tarren Mill is about 1 min, so a summon gives under a minute back.", "short")
	w:closeTaxiMap(r)
	W.FlightTime = function() return 25, "own" end
	openMap(w, r)
	ok(not birdUp(Mod), "25 s flight: no card")
	eq(Mod.Why(), "Skip the bird: the flight to Tarren Mill is under a minute, shorter than a summon's wait.", "shorter than the wait")
	T.clean(w)
end)

test("r28 REC-01: Skip the bird with no room beside the map: no card, Why says no room", function()
	local w, r, W, Mod = bird()
	Mod.Place = function() return false end
	openMap(w, r)
	ok(not birdUp(Mod), "no room: no card")
	eq(Mod.Why(), "Skip the bird: no room beside the flight map.", "the line")
	T.clean(w)
end)
