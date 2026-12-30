-- Wuber 2.4, part 6: W.OnTaxi, W.FlightLeft and dropping summoned flights. (3.0.0) No offer comes up in the air. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local UC_TM = {
	{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	{ name = "Hammerfall, Arathi", type = "REACHABLE", cost = 530 },
	{ name = "Kalimdor's Nowhere, Somewhere", type = "REACHABLE", cost = 100 },
}

local function setTime(r, secs)
	r.W.db.flights = r.W.db.flights or {}
	r.W.db.flights["H|undercity|tarren mill"] = { t = secs, tat = r.env.time(), tsrc = "own" }
end

local function setDriver(r, key, name, dest, price)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers[key] = {
		name = name,
		key = key,
		dest = dest,
		price = price or 5000,
		state = "open",
		team = 3,
		service = name .. "'s Rides",
		heard = r.env.GetTime(),
	}
end

local function setupRider(secs)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", screenW = 1365, screenH = 768 })
	T.settle(w)
	if secs then setTime(r, secs) end
	return w, r
end

test("v24 inflight: W.OnTaxi follows the taxi and W.FlightLeft counts down on a known route, nil otherwise", function()
	local w, r = setupRider(200)
	local W = r.W
	eq(W.OnTaxi(), false, "not on taxi before flight")
	eq(W.FlightLeft(), nil, "no flight: FlightLeft is nil")

	w:openTaxiMap(r, UC_TM)
	w:fly(r, 2, 200, "Tarren Mill")
	w:advance(11)
	eq(W.OnTaxi(), true, "on taxi during flight")
	local left1, dest1 = W.FlightLeft()
	ok(left1 and left1 >= 185 and left1 <= 195, "about 190 s left: " .. tostring(left1))
	eq(dest1, "Tarren Mill", "destination name returned as second value")

	w:advance(30)
	local left2, dest2 = W.FlightLeft()
	ok(left2 and left2 < left1 - 25 and left2 >= 155, "counted down by 30 s: " .. tostring(left2))
	eq(dest2, "Tarren Mill", "destination stays Tarren Mill")

	w:advance(170)
	eq(W.OnTaxi(), false, "off taxi after landing")
	eq(W.FlightLeft(), nil, "nil after landing")

	-- unknown route: FlightLeft is nil while OnTaxi is true
	w:openTaxiMap(r, UC_TM)
	w:fly(r, 4, 150, "Tarren Mill")
	w:advance(10)
	eq(W.OnTaxi(), true, "on taxi on unknown route")
	eq(W.FlightLeft(), nil, "unknown route: FlightLeft is nil")
	w:advance(150)
	eq(W.OnTaxi(), false, "off taxi after unknown route")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v24 inflight: summon offered mid-flight records no flight time; a normal flight still records", function()
	local w, r = setupRider()
	local W = r.W

	-- fast flight with a summon offered mid-flight: nothing saved
	w:openTaxiMap(r, UC_TM)
	w:fly(r, 2, 40, "Tarren Mill")
	w:advance(15)
	r:fire("CONFIRM_SUMMON")
	w:advance(30)
	local entry = W.db.flights and W.db.flights["H|undercity|tarren mill"]
	eq(entry and entry.t, nil, "no time recorded when summon offered mid-flight")

	-- normal flight records its real time
	w:openTaxiMap(r, UC_TM)
	w:fly(r, 2, 180, "Tarren Mill")
	w:advance(185)
	entry = W.db.flights and W.db.flights["H|undercity|tarren mill"]
	eq(entry and entry.t, 180, "normal flight records 180 s")

	-- another mid-flight summon leaves the saved time unchanged
	w:openTaxiMap(r, UC_TM)
	w:fly(r, 2, 30, "Tarren Mill")
	w:advance(10)
	r:fire("CONFIRM_SUMMON")
	w:advance(25)
	entry = W.db.flights and W.db.flights["H|undercity|tarren mill"]
	eq(entry and entry.t, 180, "saved flight time unchanged after mid-flight summon")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v24 inflight: nothing comes up in the air, with an open driver to where the flight goes, or after it", function()
	local w, r = setupRider(400)
	setDriver(r, "mia runner", "Mia Runner", "Tarren Mill", 5000)
	local function onScreen()
		local n = 0
		for _, kid in ipairs({ r.env.UIParent:GetChildren() }) do if H.visible(kid) then n = n + 1 end end
		return n
	end
	local before = onScreen()
	w:openTaxiMap(r, UC_TM)
	w:fly(r, 2, 400, "Tarren Mill")
	for _ = 1, 45 do
		w:advance(10)
		eq(onScreen(), before, "nothing comes up")
	end
	eq(r.env.WuberInFlight, nil, "the card is not made at all")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)
