-- Tests of 2.6.3 step 06a: "Can't fly to %s? %s summons there · %s." in UI.Bird
-- and the "no flight" mark on unreachable flight-map price tags in UI.FlightPins.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))() -- (3.0.0) all the words of the card, top to bottom, the fare last
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function addDriver(r, key, opts)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = opts.name or key,
		key = key,
		dest = opts.dest,
		price = opts.price or 10000,
		state = opts.state or "open",
		team = opts.team or 3,
		service = opts.service,
		heard = r.env.GetTime(),
	}
end

test("cant_fly: W.FlightUnreachable distinguishes CURRENT, REACHABLE, DISTANT, off-map, and closed map", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W

	eq(W.FlightUnreachable("Gadgetzan"), false, "false when no flight map is open")

	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	eq(W.FlightUnreachable("Thunder Bluff"), false, "false for CURRENT node")
	eq(W.FlightUnreachable("Orgrimmar"), false, "false for REACHABLE node")
	eq(W.FlightUnreachable("Gadgetzan"), true, "true for undiscovered DISTANT node on this map")
	eq(W.FlightUnreachable("Undercity"), false, "false for place not on this continent's map")

	w:closeTaxiMap(r)
	eq(W.FlightUnreachable("Gadgetzan"), false, "false again after flight map closes")
	T.clean(w)
end)

test("cant_fly: UI.Bird shows Can't fly card once for unreachable node; reachable keeps today's card", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Gadgetzan", price = 10000, service = "Mia's Rides" })

	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "card shows for unreachable node")
	eq(said(c), "Can't fly to Gadgetzan? Mia summons there · 1g", "uses 263-D23 shorter wording")
	local _, words = said(c):gsub("%S+", "")
	ok(words <= 12, "the whole card stays within the 12-word budget: " .. words)
	eq(Mod.Show(), false, "shown at most once per open")

	-- clicking Book / Mod.Open opens Confirm and keeps flight map open
	Mod.Open()
	w:advance(0.5)
	eq(W.UI.state.confirmKey, "mia runner", "opens Confirm for Mia")
	ok(r.env.TaxiFrame:IsShown(), "flight map stays open")

	-- reachable node keeps today's "Summon ... Fly ..." card
	w:closeTaxiMap(r)
	W.drivers["mia runner"] = nil
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Orgrimmar", price = 5000, service = "Bob's Rides" })
	W.FlightCost = function() return 50, 1 end
	W.FlightTime = function() return 420, "est" end
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	c = Mod.Card()
	ok(c and H.visible(c), "card shows for reachable node")
	ok(c.text.wuberText:find("^Summon ") ~= nil, "reachable node keeps today's Summon/Fly wording")
	T.clean(w)
end)

test("cant_fly: UI.Bird stays silent with no open driver, in combat, with switch off, or on a ride", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	-- no open driver
	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Gadgetzan", price = 10000, state = "closed" })
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "no card when driver is closed")
	w:closeTaxiMap(r)

	-- open driver, but in combat
	W.drivers["mia runner"].state = "open"
	r.player.combat = true
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "no card in combat")
	w:closeTaxiMap(r)
	r.player.combat = false

	-- switch off
	W.db.birdTip = false
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "no card when Flight offers switch is off")
	w:closeTaxiMap(r)
	W.db.birdTip = true

	-- during an active ride
	W.ride = { id = "r1", driver = "Bea Jones", driverKey = "bea jones", dest = "Orgrimmar", price = 5000, state = "accepted", at = r.env.GetTime() }
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "no card during an active ride")
	w:closeTaxiMap(r)
	W.ride = nil
	T.clean(w)
end)

test("cant_fly: UI.FlightPins marks only unreachable places with no flight", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local Mod = r.W.Mod("UI.FlightPins")

	addDriver(r, "anita lift", { name = "Anita Lift", dest = "Orgrimmar", price = 5000 })
	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Gadgetzan", price = 10000 })
	addDriver(r, "cal north", { name = "Cal North", dest = "Thunder Bluff", price = 3000 })

	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)

	local pins = Mod.Pins()
	eq(#pins, 3, "all three open drivers on the map get pins")
	ok(#r:findText("^50s$") > 0, "reachable Orgrimmar keeps plain price tag 50s")
	ok(#r:findText("^30s$") > 0, "CURRENT Thunder Bluff keeps plain price tag 30s")
	ok(#r:findText("1g.* · no flight") > 0, "unreachable Gadgetzan shows no flight mark")

	local byNode = {}
	for _, p in ipairs(pins) do byNode[p.node] = p end
	eq(byNode["Orgrimmar, Durotar"].cantFly, false, "Orgrimmar cantFly is false")
	eq(byNode["Thunder Bluff, Mulgore"].cantFly, false, "Thunder Bluff cantFly is false")
	eq(byNode["Gadgetzan, Tanaris"].cantFly, true, "Gadgetzan cantFly is true")

	-- clicking the no flight tag opens Confirm for Mia
	local gTag = byNode["Gadgetzan, Tanaris"].tag
	ok(gTag and H.visible(gTag), "Gadgetzan tag is visible")
	r:clickOn(gTag)
	w:advance(0.5)
	eq(r.W.UI.state.confirmKey, "mia runner", "clicking no flight tag opens Confirm for Mia")
	ok(r.env.TaxiFrame:IsShown(), "flight map stays open")
	T.clean(w)
end)
