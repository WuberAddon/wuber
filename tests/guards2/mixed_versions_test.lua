-- Guard and mutation tests for 2.4.9 version and mixed-version crew rides.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local SRC = dofile(T.dir .. "/lib/srctext.lua") -- (anchors) the version from Wuber/Core/Base.lua, never a literal
local ANITA, ANA, BEA, CAL, BOB, TESTCHAR = T.ANITA, T.ANA, T.BEA, T.CAL, T.BOB, T.TESTCHAR

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

-- guards Wuber/Core/Base.lua:33
test("guards2 b20 mixver 1: W.VERSION is the files' own", function()
	local w = T.newWorld()
	w.asBuilt = true -- (the files' own version, also in a transcript run on a stamped tree)
	local r = T.rider(w, TESTCHAR)
	w:advance(6)
	eq(r.W.VERSION, SRC.version(), "shipped version is the one Wuber/Core/Base.lua says")
	T.clean(w)
end)

-- guards mixed-version ride interaction with 2.4.8/2.4.9 crew disconnect rules (Wuber/Drive/Net.lua:228, 234, 531; Wuber/Drive/Service.lua:105, 129)
test("guards2 b20 mixver 2: 2.4.9 crew driver finishes a 2.4.7 rider's ride after crew disconnect while declining a new 2.4.8 rider", function()
	local w = T.newWorld()
	local crew = {
		{ name = BEA, role = "helper", app = false },
		{ name = CAL, role = "helper", app = false },
	}
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew, price = 5000 } }
	local d = w:addClient(ANA, { spot = "Ratchet", class = "WARLOCK", version = "2.4.9", saved = { Wuber = { chars = chars } } })
	d.crewRule = true
	w:addBot(BEA, { spot = "Ratchet", class = "MAGE" })
	w:addBot(CAL, { spot = "Ratchet", class = "MAGE" })
	local rOld = T.rider(w, TESTCHAR, { spot = "Orgrimmar", version = "2.4.7" })
	local rMid = T.rider(w, BOB, { spot = "Orgrimmar", version = "2.4.8" })
	T.settle(w)
	local g = w:group({ ANA, BEA, CAL })
	w:advance(2)

	rOld.W.db.autoAccept = false
	ok(d.W.Drive.SetOpen(true), "2.4.9 driver opens with 2 helpers")
	w:advance(4)

	-- 2.4.7 rider sees 2.4.9 driver as open and requests a ride
	local seenOld = rOld.W.drivers[key(ANA)]
	ok(seenOld ~= nil and seenOld.state == "open", "2.4.7 rider sees 2.4.9 driver open")
	rOld.W.RequestRide(key(ANA))
	w:advance(1)
	T.take(d)
	w:advance(1)
	rOld.W.UI.Toggle(true)
	w:advance(2.5)
	rOld:clickText("Accept invite")
	w:advance(1)
	eq(T.rideState(rOld), "ingroup", "2.4.7 rider joined the 2.4.9 driver's group")

	-- CAL disconnects mid-ride: driver auto-pauses for crew, keeps paused beacon for active ride, declines 2.4.8 rider
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(2)
	eq(d.W.Drive.AutoPauseReason(), "crew", "2.4.9 driver auto-paused on CAL disconnect")
	local bMid = d.W.Drive.NetBeacon()
	eq(bMid and bMid.state, "paused", "active ride keeps paused beacon so 2.4.7 rider does not lose driver")

	-- 2.4.8 rider tries to request while driver's crew member is disconnected: declined closed
	rMid.W.drivers[key(ANA)] = { name = ANA, key = key(ANA), dest = "Ratchet", price = 5000, state = "open", seen = rMid.env.GetTime() }
	rMid.W.RequestRide(key(ANA))
	w:advance(2)
	eq(d.W.Drive.customers[key(BOB)], nil, "new 2.4.8 rider is not accepted while crew is disconnected")

	-- 2.4.7 rider still gets summoned, arrives, trades 1g and finishes cleanly
	w:summon(d, TESTCHAR)
	w:advance(1)
	rOld:clickText("Accept summon")
	w:advance(4)
	ok(({ arrived = true, paying = true })[T.rideState(rOld)], "2.4.7 rider arrived") -- (or the trade is open already: Wuber opens it a second after they land)
	w:openTrade(d, rOld)
	w:tradeMoney(rOld, 10000)
	w:tradeAccept(d)
	w:tradeAccept(rOld)
	w:advance(2)
	eq(T.rideState(rOld), "done", "2.4.7 rider ride completed and paid")
	T.clean(w)
end)
