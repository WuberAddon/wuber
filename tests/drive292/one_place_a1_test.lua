-- Proof tests for 2.9.2 A1 ("Choose place"): a chosen place (ch.dest) is only listed
-- and accepted while the driver's own summoner stands in it (reusing Drive/Queue.lua's
-- same-zone-or-town rule and Core/Places.lua's map-name match).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA = T.ANA
local RIDER = T.TESTCHAR

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

local function makeSoloDriver(spot, opts)
	local w = T.newWorld()
	local a = T.driver(w, ANA, { spot = spot or "Orgrimmar", shards = 10 })
	T.settle(w)
	local DR = a.W.Drive
	DR.SetPrice(10000)
	if not opts or opts.open ~= false then
		ok(DR.SetOpen(true), "driver open")
	end
	w:advance(2)
	return w, a, a.W, DR
end

local function makeRider(w, spot)
	local r = T.rider(w, RIDER, { spot = spot or "Orgrimmar", money = 500000 })
	w:advance(1)
	return r
end

local function declinedFor(w, from)
	local hits = {}
	for _, e in ipairs(T.msgs(w, "N", from)) do hits[#hits + 1] = e end
	return hits
end

local function acceptedFor(w, from)
	local hits = {}
	for _, e in ipairs(T.msgs(w, "A", from)) do hits[#hits + 1] = e end
	return hits
end

test("one_place_a1: choosing a far place lists where driver stands, declines chosen, accepts standing", function()
	local w, a, W, DR = makeSoloDriver("Orgrimmar")
	local r = makeRider(w, "Orgrimmar")
	DR.SetDest("Ratchet")
	w:advance(2)

	local b = DR.NetBeacon()
	ok(b ~= nil, "beacon is non-nil while standing in Orgrimmar")
	eq(b.dest, "Orgrimmar", "beacon lists Orgrimmar, not chosen Ratchet")

	-- Direct ride request for chosen far place (Ratchet) must be declined "closed"
	DR.ENGINE.onRequest({ id = "AAAAAA", buyer = RIDER, dest = "Ratchet", price = 10000, riderVer = W.VERSION })
	w:advance(1)
	eq(DR.customers[key(RIDER)], nil, "request for Ratchet is not queued")
	ok(#declinedFor(w, ANA) >= 1, "request for Ratchet gets a decline (N)")

	-- Direct ride request for actual standing place (Orgrimmar) must be accepted
	DR.ENGINE.onRequest({ id = "BBBBBB", buyer = RIDER, dest = "Orgrimmar", price = 10000, riderVer = W.VERSION })
	w:advance(5)
	ok(DR.customers[key(RIDER)] ~= nil, "request for Orgrimmar is queued")
	eq(DR.net.rides[key(RIDER)] and DR.net.rides[key(RIDER)].id, "BBBBBB", "Orgrimmar ride recorded in NET.rides")
	ok(#acceptedFor(w, ANA) >= 1, "request for Orgrimmar gets accepted (A)")
	T.clean(w)
end)

test("one_place_a1: same-zone-or-town (inn beside town) keeps chosen place listed and accepted", function()
	-- Case 1: Chosen Orgrimmar while standing at Razor Hill inn in Durotar
	local w, a, W, DR = makeSoloDriver("Durotar")
	w:placePlayer(w:player(ANA), { mapID = 1411, x = 0.515, y = 0.415, zone = "Durotar", sub = "Razor Hill" })
	makeRider(w, "Durotar")
	DR.SetDest("Orgrimmar")
	w:advance(2)

	local b = DR.NetBeacon()
	ok(b ~= nil, "beacon stays non-nil in Durotar")
	eq(b.dest, "Orgrimmar", "Razor Hill (Durotar) keeps chosen Orgrimmar listed")
	DR.ENGINE.onRequest({ id = "CCCCCC", buyer = RIDER, dest = "Orgrimmar", price = 10000, riderVer = W.VERSION })
	w:advance(1)
	ok(DR.customers[key(RIDER)] ~= nil, "request for Orgrimmar accepted from Durotar")
	T.clean(w)

	-- Case 2: Chosen Ratchet while standing out in The Barrens (not another town)
	local w2, a2, W2, DR2 = makeSoloDriver("Barrens")
	makeRider(w2, "Barrens")
	DR2.SetDest("Ratchet")
	w2:advance(2)
	eq(DR2.NetBeacon().dest, "Ratchet", "The Barrens keeps chosen Ratchet listed")
	DR2.ENGINE.onRequest({ id = "DDDDDD", buyer = RIDER, dest = "Ratchet", price = 10000, riderVer = W2.VERSION })
	w2:advance(1)
	ok(DR2.customers[key(RIDER)] ~= nil, "request for Ratchet accepted from The Barrens")
	T.clean(w2)

	-- Case 3: Chosen Ratchet while standing at Crossroads (a different town in the same zone)
	local w3, a3, W3, DR3 = makeSoloDriver("Crossroads")
	makeRider(w3, "Crossroads")
	DR3.SetDest("Ratchet")
	w3:advance(2)
	eq(DR3.NetBeacon().dest, "Crossroads", "Crossroads does not keep chosen Ratchet listed")
	T.clean(w3)

	-- Case 4: Chosen Stormwind while standing at Goldshire inn in Elwynn Forest (lifted from a1-neon)
	local w4, a4, W4, DR4 = makeSoloDriver("Stormwind")
	w4:placePlayer(w4:player(ANA), { mapID = 1429, x = 0.42, y = 0.65, zone = "Elwynn Forest", sub = "Goldshire" })
	DR4.SetDest("Stormwind")
	w4:advance(2)
	eq(DR4.NetBeacon().dest, "Stormwind", "Goldshire (Elwynn Forest) keeps chosen Stormwind listed")
	T.clean(w4)
end)

test("one_place_a1: non-PLACES map name with optional 'the' prefix keeps chosen place", function()
	local w, a, W, DR = makeSoloDriver("Durotar")
	local origGetMapInfo = a.env.C_Map.GetMapInfo
	a.env.C_Map.GetMapInfo = function(id)
		if id == 1411 then return { mapID = 1411, name = "The Quiet Meadow", mapType = 3 } end
		return origGetMapInfo(id)
	end
	local origZone, origReal, origSub = a.env.GetZoneText, a.env.GetRealZoneText, a.env.GetSubZoneText
	a.env.GetZoneText = function() return "Meadow Inn" end
	a.env.GetRealZoneText = function() return "Meadow Inn" end
	a.env.GetSubZoneText = function() return "Meadow Inn" end
	DR.SetDest("Quiet Meadow")
	w:advance(2)
	eq(DR.NetBeacon().dest, "Quiet Meadow", "map name match with optional 'the' keeps chosen place")
	DR.SetDest("Other Place")
	w:advance(2)
	-- (3.0.0) this map is Durotar's by its number, whatever its zone is called in the client's language: that is the standing place
	eq(DR.NetBeacon().dest, "Durotar", "different non-PLACES name falls back to standing place")
	-- on a map Wuber does not know, the name the game gives is all there is
	w:placePlayer(w:player(ANA), { mapID = 9411, x = 0.5, y = 0.5, zone = "Meadow Inn", sub = "Meadow Inn" })
	DR.SetDest("Somewhere Else")
	w:advance(2)
	eq(DR.NetBeacon().dest, "Meadow Inn", "and to its name where the map is not known")
	a.env.C_Map.GetMapInfo = origGetMapInfo
	a.env.GetZoneText, a.env.GetRealZoneText, a.env.GetSubZoneText = origZone, origReal, origSub
	T.clean(w)
end)

test("one_place_a1: Sheets Choose tooltip states it is only listed while standing there", function()
	local src = assert(T.readFile(T.dir .. "/../Wuber/UI/Driver/Sheets.lua"))
	ok(src:find("Pick a place by name: only listed while you stand there.", 1, true) ~= nil, "updated tooltip text present")
	eq(src:find("it stays the same wherever you stand.", 1, true), nil, "old misleading tooltip text removed")
end)

test("one_place_a1: Unknown or wide map returns nil beacon unless rideGoing() is true", function()
	local w, a, W, DR = makeSoloDriver("Orgrimmar")
	DR.SetDest("Ratchet")
	w:advance(2)

	-- Unknown location (no zone text, no mapID)
	local origBest = a.env.C_Map.GetBestMapForUnit
	local origZone, origReal, origSub = a.env.GetZoneText, a.env.GetRealZoneText, a.env.GetSubZoneText
	local origInfo = a.env.C_Map.GetMapInfo
	a.env.C_Map.GetBestMapForUnit = function() return nil end
	a.env.GetZoneText = function() return "" end
	a.env.GetRealZoneText = function() return "" end
	a.env.GetSubZoneText = function() return "" end
	eq(DR.NetBeacon(), nil, "Unknown spot without active ride returns nil beacon")

	-- Active ride keeps beacon alive (paused, never silently dropped, never claims Ratchet)
	for _, st in ipairs({ "invited", "joined", "waiting", "arrived" }) do
		DR.customers = { [key(RIDER)] = { name = RIDER, key = key(RIDER), state = st } }
		local b = DR.NetBeacon()
		ok(b ~= nil, "Unknown spot with " .. st .. " ride keeps beacon non-nil")
		eq(b.state, "paused", "Unknown spot with " .. st .. " ride is paused")
		ok(b.dest ~= "Ratchet", "Unknown spot with " .. st .. " ride never claims Ratchet")
	end

	-- Queued Wuber ride also counts as rideGoing() and preserves booked rider's real place on paused beacon
	DR.customers = { [key(RIDER)] = { name = RIDER, key = key(RIDER), state = "queued", forPlace = "Orgrimmar" } }
	DR.net.rides[key(RIDER)] = { id = "r1", buyer = RIDER, stage = 0, price = 10000, at = W.Now() }
	local bq = DR.NetBeacon()
	ok(bq ~= nil, "Unknown spot with queued Wuber ride keeps beacon non-nil")
	eq(bq.state, "paused", "Unknown spot with queued Wuber ride is paused")
	eq(bq.dest, "Orgrimmar", "paused beacon keeps booked rider's real place, never far chosen place")
	DR.net.rides[key(RIDER)] = nil

	-- Inactive states do not keep beacon alive
	DR.customers = { [key(RIDER)] = { name = RIDER, key = key(RIDER), state = "lead" } }
	eq(DR.NetBeacon(), nil, "Unknown spot with only a lead returns nil beacon")
	DR.customers = {}

	-- Wide map (Kalimdor, mapType 2, no zone text)
	a.env.C_Map.GetBestMapForUnit = function() return 1414 end
	a.env.C_Map.GetMapInfo = function(id)
		if id == 1414 then return { mapID = 1414, name = "Kalimdor", mapType = 2 } end
		return origInfo(id)
	end
	eq(DR.NetBeacon(), nil, "wide map without active ride returns nil beacon")

	DR.customers = { [key(RIDER)] = { name = RIDER, key = key(RIDER), state = "joined" } }
	local bw = DR.NetBeacon()
	ok(bw ~= nil, "wide map with active ride keeps beacon non-nil")
	eq(bw.state, "paused", "wide map with active ride is paused")

	-- Where I stand (ch.dest empty) on Unknown spot also returns nil without active ride
	DR.customers = {}
	DR.SetDest("")
	a.env.C_Map.GetBestMapForUnit = function() return nil end
	eq(DR.NetBeacon(), nil, "Where I stand on Unknown spot returns nil beacon")

	a.env.C_Map.GetBestMapForUnit = origBest
	a.env.C_Map.GetMapInfo = origInfo
	a.env.GetZoneText, a.env.GetRealZoneText, a.env.GetSubZoneText = origZone, origReal, origSub
	T.clean(w)
end)

test("one_place_a1: Drive screen shows notice when Choose differs from standing place (outside raid mode)", function()
	local w, a, W, DR = makeSoloDriver("Orgrimmar")
	local D = W.Driver
	T.openDrive(a)
	D.ShowScreen("console")
	local v = D.ui.console

	-- No chosen place: notice hidden
	D.RefreshNow()
	ok(not (v.chosenNote and v.chosenNote:IsShown()), "no notice when Where I stand is active")

	-- Far chosen place (Ratchet while in Orgrimmar): notice shown with exact wording
	DR.SetDest("Ratchet")
	D.RefreshNow()
	ok(v.chosenNote and v.chosenNote:IsShown(), "notice shown when choosing Ratchet from Orgrimmar")
	eq(v.chosenNote.wuberText, "You're listed where you stand: go to Ratchet to be listed there", "exact notice text")

	-- Same zone (Durotar for Orgrimmar): notice hidden
	DR.SetDest("Orgrimmar")
	w:move(ANA, "Durotar")
	w:advance(1)
	D.RefreshNow()
	ok(not (v.chosenNote and v.chosenNote:IsShown()), "notice hidden in same zone as chosen place")

	-- Raid mode: notice hidden even when chosen differs
	w:move(ANA, "Orgrimmar")
	DR.SetDest("Ratchet")
	DR.SetMode("raid")
	w:advance(1)
	D.RefreshNow()
	ok(not (v.chosenNote and v.chosenNote:IsShown()), "notice hidden in raid mode")

	-- Back to sell mode: hidden while closed, shown once open
	DR.SetMode("sell")
	w:advance(1)
	D.RefreshNow()
	ok(not (v.chosenNote and v.chosenNote:IsShown()), "notice hidden while closed in sell mode")
	ok(DR.SetOpen(true), "reopen in sell mode")
	w:advance(1)
	D.RefreshNow()
	ok(v.chosenNote and v.chosenNote:IsShown(), "notice returns when open in sell mode")

	-- Clear chosen place: notice hidden
	DR.SetDest("")
	D.RefreshNow()
	ok(not (v.chosenNote and v.chosenNote:IsShown()), "notice hidden after clearing chosen place")
	T.clean(w)
end)

test("one_place_a1: non-Warlock runner lists where its own summoner stands, not a far chosen place", function()
	local w = T.newWorld()
	local SUMMONER = "Locky Summon"
	local runner = w:addClient(ANA, { spot = "Ratchet", class = "WARRIOR", saved = { Wuber = { chars = {
		[key(ANA)] = { captain = "", wizard = true, crew = { { name = SUMMONER, role = "lock", app = true } }, summoners = { SUMMONER } },
	} } } })
	local lock = w:addClient(SUMMONER, { spot = "Orgrimmar", class = "WARLOCK", shards = 10, saved = { Wuber = { chars = {
		[key(SUMMONER)] = { captain = ANA, wizard = true, crew = {} },
	} } } })
	T.settle(w)
	w:group({ ANA, SUMMONER })
	w:advance(2)
	local DR = runner.W.Drive
	DR.SetOpen(true)
	DR.SetDest("Ratchet")
	w:advance(2)
	local b = DR.NetBeacon()
	ok(b ~= nil, "non-Warlock runner has a beacon while its summoner is in Orgrimmar")
	eq(b.dest, "Orgrimmar", "listed where the summoner stands (Orgrimmar), not where the runner chose (Ratchet)")
	T.clean(w)
end)
