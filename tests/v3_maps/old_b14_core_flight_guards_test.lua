-- Cases taken out of tests/mutation/b14_core_flight_guards_test.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/FlightPins.lua guards
---------------------------------------------------------------------------

local function addDriver(r, key, opts)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = opts.name or key,
		key = key,
		dest = opts.dest,
		price = opts.price or 5000,
		state = opts.state or "open",
		team = opts.team or 3,
		service = opts.service,
		heard = r.env.GetTime(),
	}
end

-- guards Wuber/UI/FlightPins.lua:328 (if cond negated: Refresh hides pins and returns 0 when flightOffers is false)
-- guards Wuber/UI/FlightPins.lua:577 (if cond negated: Why explains flightOffers off in Settings)
test("mutation b14 flight FlightPins hides pins and reports Why when flightOffers is false", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.FlightPins")
	addDriver(r, "driver one", { name = "Driver One", dest = "Orgrimmar", price = 5000, state = "open" })

	W.db.flightOffers = false
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	eq(Mod.Refresh(), 0, "Refresh returns 0 when flightOffers is false")
	eq(#Mod.Pins(), 0, "no pins shown when flightOffers is false")
	ok(type(Mod.Why()) == "string" and Mod.Why():find("off in Settings", 1, true) ~= nil, "Why explains flightOffers off")
	T.clean(w)
end)

-- guards Wuber/UI/FlightPins.lua:353 (if cond negated: Refresh skips closed drivers and own beacon)
-- guards Wuber/UI/FlightPins.lua:358 (if cond negated: Refresh picks cheapest open driver per place)
test("mutation b14 flight FlightPins picks cheapest open driver and skips closed or own beacon", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.FlightPins")
	local me = W.Mod("UI.Kit").myKey()
	addDriver(r, me, { name = T.TESTCHAR.name, dest = "Orgrimmar", price = 100, state = "open" })
	addDriver(r, "cheap closed", { name = "Cheap Closed", dest = "Orgrimmar", price = 200, state = "closed" })
	addDriver(r, "pricy open", { name = "Pricy Open", dest = "Orgrimmar", price = 8000, state = "open" })
	addDriver(r, "best open", { name = "Best Open", dest = "Orgrimmar", price = 3000, state = "open" })

	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	local pins = Mod.Pins()
	eq(#pins, 1, "one pin for Orgrimmar")
	eq(pins[1].driver, "best open", "cheapest open driver wins over pricier, closed, and self")
	eq(pins[1].price, 3000, "cheapest price shown")

	-- Clicking the tag via clickOn opens Confirm for that driver
	ok(pins[1].tag, "tag exists")
	r:clickOn(pins[1].tag)
	eq(W.UI.state.screen, "confirm", "clicking price tag opens Confirm screen")
	T.clean(w)
end)

-- guards Wuber/UI/FlightPins.lua:397 (if cond negated: Refresh ignores 0,0 or out-of-bounds TaxiNodePosition)
-- guards Wuber/UI/FlightPins.lua:408 (if cond negated: Refresh deduplicates multiple taxi nodes for same place)
test("mutation b14 flight FlightPins ignores zero positions and deduplicates same place", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.FlightPins")
	addDriver(r, "org driver", { name = "Org Driver", dest = "Orgrimmar", price = 4000, state = "open" })
	addDriver(r, "rat driver", { name = "Rat Driver", dest = "Ratchet", price = 4500, state = "open" })

	w:openTaxiMap(r, {
		{ name = "Thunder Bluff, Mulgore", type = "CURRENT", cost = 0, x = 0.4, y = 0.5 },
		{ name = "Ratchet, The Barrens", type = "REACHABLE", cost = 200, x = 0, y = 0 },
		{ name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 200, x = 0.7, y = 0.4 },
		{ name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 200, x = 0.75, y = 0.42 },
	})
	-- Remove TaxiButton2 so node 2 falls back to TaxiNodePosition (0, 0)
	local b2 = r.env.TaxiButton2
	if b2 then b2:Hide() end
	w:advance(0.5)
	local pins = Mod.Pins()
	eq(#pins, 1, "duplicate place nodes yield only one pin")
	T.clean(w)
end)

-- guards Wuber/UI/FlightPins.lua:455 (drop statement: close pins shrink ring size)
-- guards Wuber/UI/FlightPins.lua:481 (local value -> nil: tiny ring below ringMinInner is hidden)
-- guards Wuber/UI/FlightPins.lua:482 (if cond negated: marker overlapping Wuber window is hidden)
test("mutation b14 flight FlightPins hides ring when pins are too close or under Wuber window", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.FlightPins")
	addDriver(r, "d1", { name = "Driver One", dest = "Orgrimmar", price = 4000, state = "open" })
	addDriver(r, "d2", { name = "Driver Two", dest = "Ratchet", price = 5000, state = "open" })

	-- Place Orgrimmar and Ratchet only 10px apart (< ringChrome 24 + ringMinInner 4 = 28)
	w:openTaxiMap(r, {
		{ name = "Thunder Bluff, Mulgore", type = "CURRENT", cost = 0, x = 0.2, y = 0.5 },
		{ name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 200, x = 0.50, y = 0.50 },
		{ name = "Ratchet, The Barrens", type = "REACHABLE", cost = 200, x = 0.51, y = 0.50 },
	})
	w:advance(0.5)
	local pins = Mod.Pins()
	eq(#pins, 2, "two pins placed")
	ok(not H.visible(pins[1].marker) and not H.visible(pins[2].marker), "markers hidden when pins are closer than ringChrome + ringMinInner")
	T.clean(w)
end)

-- guards Wuber/UI/FlightPins.lua:583 (swap or->and: Why reports unknown flight map when no node placed)
-- guards Wuber/UI/FlightPins.lua:584 (return -> nil: Why reports no open driver on this flight map)
test("mutation b14 flight FlightPins Why distinguishes unknown map from no matching open driver", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.FlightPins")

	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(0.5)
	local whyNoDriver = Mod.Why()
	ok(type(whyNoDriver) == "string" and whyNoDriver:find("no open driver", 1, true) ~= nil, "Why reports no open driver")

	-- Now hide all TaxiButtons and make TaxiNodePosition return 0,0 so no node is placed
	local origPos = r.env.TaxiNodePosition
	r.env.TaxiNodePosition = function() return 0, 0 end
	for i = 1, 20 do
		local b = r.env["TaxiButton" .. i]
		if b then b:Hide() end
	end
	local whyUnknown = Mod.Why()
	ok(type(whyUnknown) == "string" and whyUnknown:find("not one Wuber knows", 1, true) ~= nil, "Why reports unknown flight map")
	r.env.TaxiNodePosition = origPos
	T.clean(w)
end)
