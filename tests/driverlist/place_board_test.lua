-- tests/driverlist/place_board_test.lua: Phase 1 "Places right now" pure aggregation & per-place prices
-- Proves DL.PriceRange(place) and DL.PlaceSummary() (0 new wire messages, zero player names, Warlock drivers only).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local BASE = { "D", "1", "Kargath", "1418", "500", "500", "20000", "Svc", "open", "1", "4", "", "2.9.0", "", "0", "1", "", "1" }
-- o: dest, price, state, queue, ahead, seats
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 20000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	if o.ahead ~= nil then
		for i = #f + 1, 29 do f[i] = "" end
		f[30] = tostring(o.ahead)
	end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.2)
end

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	return w, d, d.W
end

test("place board: DL.PriceRange(place) isolates that place, excludes self/crew/busy/paused; nil arg stays global", function()
	local w, d, W = driverWorld()
	local DL = W.DriverList
	eq(DL.PriceRange("Kargath"), nil, "nobody in Kargath yet")
	eq(DL.PriceRange(), nil, "nobody anywhere yet")

	beacon(w, "Kar One", { dest = "Kargath", price = 20000 })
	beacon(w, "Kar Two", { dest = "Kargath", price = 30000 })
	beacon(w, "Kar Busy", { dest = "Kargath", price = 5000, state = "busy" })
	beacon(w, "Kar Paused", { dest = "Kargath", price = 90000, state = "paused" })
	beacon(w, "Tb One", { dest = "Thunder Bluff", price = 40000 })
	beacon(w, "Org One", { dest = "Orgrimmar", price = 15000 })

	-- Per-place isolation
	local lo, mid, hi, n = DL.PriceRange("Kargath")
	eq(lo, 20000, "Kargath lowest")
	eq(mid, 25000, "Kargath middle")
	eq(hi, 30000, "Kargath highest")
	eq(n, 2, "only open Kargath drivers")

	-- Canonical alias via W.SamePlace
	local olo, omid, ohi, on = DL.PriceRange("org")
	eq(olo, 15000, "org matches Orgrimmar")
	eq(omid, 15000, "single driver median")
	eq(ohi, 15000, "single driver highest")
	eq(on, 1, "one Orgrimmar driver")

	-- Excludes own crew
	local realCrew = W.Drive.IsCrewKey
	W.Drive.IsCrewKey = function(k) return k == "kar one" end
	local clo, cmid, chi, cn = DL.PriceRange("Kargath")
	eq(clo, 30000, "crew excluded from Kargath price range")
	eq(cn, 1, "one non-crew Kargath driver left")
	W.Drive.IsCrewKey = realCrew

	-- Nil arg stays global (all 4 open drivers across places)
	local glo, gmid, ghi, gn = DL.PriceRange()
	eq(glo, 15000, "global lowest")
	eq(ghi, 40000, "global highest")
	eq(gn, 4, "global count unchanged")

	T.clean(w)
end)

test("place board: DL.PlaceSummary ranks busy underserved places above crowded zero-wait hubs and merges bounties + 60m asks without duplicates", function()
	local w, d, W = driverWorld()
	local DL = W.DriverList
	ok(type(DL.PlaceSummary) == "function", "DL.PlaceSummary exists")

	-- 7 drivers in Kargath, 0 waiting
	for i = 1, 7 do
		beacon(w, "Kar" .. i .. " Lock", { dest = "Kargath", price = (i <= 3) and 20000 or 30000, queue = 0 })
	end
	-- 2 drivers in Thunder Bluff, 5 waiting total (queue + ahead)
	beacon(w, "Tb1 Lock", { dest = "Thunder Bluff", price = 20000, queue = 3, ahead = 0 })
	beacon(w, "Tb2 Lock", { dest = "Thunder Bluff", price = 30000, queue = 1, ahead = 1 })
	-- 1 driver in Winterspring, 2 waiting
	beacon(w, "Win1 Lock", { dest = "Winterspring", price = 30000, queue = 2 })
	-- 2 drivers in Undercity, 0 waiting, plus 6 asks in last hour via BusyZones
	beacon(w, "Uc1 Lock", { dest = "Undercity", price = 25000, queue = 0 })
	beacon(w, "Uc2 Lock", { dest = "Undercity", price = 40000, queue = 0 })
	for i = 1, 6 do
		W.BusyZones.Heard("ucask" .. i .. " rider", "Undercity")
	end
	-- Unserved bounty in Gadgetzan + bounty overlapping Undercity (must merge, never duplicate)
	W.Bounty.Demand = function()
		return {
			{ place = "Gadgetzan", riders = 3, low = 10000, high = 20000, newest = 90 },
			{ place = "Undercity", riders = 1, low = 20000, high = 20000, newest = 30 },
		}
	end
	W.Fire("BOUNTY", "demand")

	local sentBefore = #w.addonLog
	local list = DL.PlaceSummary()
	eq(#w.addonLog, sentBefore, "PlaceSummary sends 0 wire messages")
	eq(#list, 5, "5 distinct places (no duplicate Undercity row)")

	-- Find each place and its rank
	local rank, byPlace = {}, {}
	for i, e in ipairs(list) do
		rank[e.place] = i
		byPlace[e.place] = e
	end
	ok(rank["Thunder Bluff"] < rank["Kargath"], "Thunder Bluff (2 drivers, 5 waiting) ranks above Kargath (7 drivers, 0 waiting)")
	ok(rank["Gadgetzan"] < rank["Kargath"], "Gadgetzan (unserved bounty) ranks above crowded Kargath")
	ok(rank["Undercity"] < rank["Kargath"], "Undercity (6 asked this hour) ranks above crowded Kargath")

	local tb = byPlace["Thunder Bluff"]
	eq(tb.drivers, 2, "TB drivers")
	eq(tb.open, 2, "TB open")
	eq(tb.waiting, 5, "TB waiting = sum(queue) + sum(ahead)")
	eq(tb.lo, 20000, "TB lo")
	eq(tb.hi, 30000, "TB hi")
	eq(tb.status, "busy", "TB status is busy")

	local gz = byPlace["Gadgetzan"]
	eq(gz.drivers, 0, "Gadgetzan 0 drivers")
	eq(gz.bountyRiders, 3, "Gadgetzan 3 bounty riders")
	eq(gz.bountyLow, 10000, "Gadgetzan wish low")
	eq(gz.bountyHigh, 20000, "Gadgetzan wish high")
	eq(gz.status, "nodriver", "Gadgetzan status is nodriver")

	local uc = byPlace["Undercity"]
	eq(uc.drivers, 2, "Undercity drivers")
	eq(uc.askedHour, 6, "Undercity 6 asked this hour")
	eq(uc.bountyRiders, 1, "Undercity merged bounty without duplicate")

	local kar = byPlace["Kargath"]
	eq(kar.drivers, 7, "Kargath 7 drivers")
	eq(kar.waiting, 0, "Kargath 0 waiting")
	eq(kar.status, "crowded", "Kargath status is crowded")

	local win = byPlace["Winterspring"]
	eq(win.drivers, 1, "Winterspring 1 driver")
	eq(win.lo, 30000, "n == 1 driver price lo")
	eq(win.hi, 30000, "n == 1 driver price hi")
	eq(win.priceCount, 1, "n == 1 priceCount")

	-- Zero player names/keys or VIG markers anywhere in returned rows
	for _, e in ipairs(list) do
		for k, v in pairs(e) do
			ok(k ~= "name" and k ~= "key" and k ~= "vig" and k ~= "driversList", "no private/VIG field: " .. tostring(k))
			if type(v) == "string" then
				ok(not v:find("Lock", 1, true) and not v:lower():find("vig", 1, true), "no player name or VIG in string: " .. v)
			end
		end
	end

	T.clean(w)
end)

test("place board: excludes Mage/Eats beacons completely and memoizes with 0 idle allocations", function()
	local w, d, W = driverWorld()
	local DL = W.DriverList
	beacon(w, "Lock One", { dest = "Kargath", price = 20000 })
	-- Inject synthetic Mage / Eats / raid entries directly into W.drivers to prove strict exclusion
	W.drivers["mage eater"] = { key = "mage eater", name = "Mage Eater", dest = "Orgrimmar", state = "open", price = 10000, class = "MAGE", queue = 4 }
	W.drivers["eats chef"] = { key = "eats chef", name = "Eats Chef", dest = "Stormwind City", state = "open", price = 5000, eats = true, queue = 3 }
	W.drivers["eats svc"] = { key = "eats svc", name = "Eats Svc", dest = "Darnassus", state = "open", price = 5000, service = "eats", queue = 5 }
	W.drivers["raid lead"] = { key = "raid lead", name = "Raid Lead", dest = "Ironforge", state = "open", price = 5000, mode = "raid", queue = 6 }
	W.Fire("DRIVERS")

	local list = DL.PlaceSummary()
	eq(#list, 1, "only Warlock summon driver place included")
	eq(list[1].place, "Kargath", "Mage/Eats/raid places excluded")
	eq(DL.PriceRange("Orgrimmar"), nil, "Mage excluded from PriceRange")
	eq(DL.PriceRange("Darnassus"), nil, "service=eats excluded from PriceRange")
	eq(DL.PriceRange("Ironforge"), nil, "mode=raid excluded from PriceRange")

	-- Memoization: repeat call within TTL returns exact same cached table with 0 allocations
	local first = DL.PlaceSummary()
	local second = DL.PlaceSummary()
	ok(first == second, "memoized within TTL returns same table")

	local alloc = dofile(T.dir .. "/lib/alloc.lua")(T.H)
	local kb = alloc(function()
		for _ = 1, 50 do DL.PlaceSummary() end
	end)
	ok(kb < 1, ("0 idle allocations across 50 steady PlaceSummary calls (got %.2f KB)"):format(kb))

	-- Event invalidates cache immediately
	beacon(w, "Lock Two", { dest = "Thunder Bluff", price = 30000, queue = 2 })
	local after = DL.PlaceSummary()
	ok(after ~= first, "DRIVERS event invalidates memoized summary")
	eq(#after, 2, "new place appears immediately")

	-- TTL expiry invalidates cache even without events
	w:advance(5)
	local afterTtl = DL.PlaceSummary()
	ok(afterTtl ~= after, "TTL expiry refreshes cached summary")

	T.clean(w)
end)

test("place board: VIG drivers tie-break internally on equal-pressure places with zero public VIG exposure", function()
	local w, d, W = driverWorld()
	local DL = W.DriverList
	beacon(w, "Norm Lock", { dest = "Ratchet", price = 20000, queue = 1 })
	beacon(w, "Vig Lock", { dest = "Everlook", price = 20000, queue = 1 })
	local origVig = W.IsVig
	W.IsVig = function(k) return k == "vig lock" end
	W.Fire("DRIVERS")
	local list = DL.PlaceSummary()
	eq(list[1].place, "Everlook", "VIG-hosted equal-pressure place tie-breaks first internally")
	for _, row in ipairs(list) do
		for k, v in pairs(row) do
			ok(not tostring(k):lower():find("vig", 1, true), "zero VIG key exposed: " .. tostring(k))
			if type(v) == "string" then
				ok(not v:lower():find("vig", 1, true), "zero VIG value exposed: " .. v)
			end
		end
	end
	W.IsVig = origVig
	T.clean(w)
end)

-- (2.9.5) The driver's own beacon: "Blackrock Mountain, 0 drivers, Serve it" while serving it
test("place board 2.9.5: my own beacon counts as one driver at my place, never as a price, a new row or a crowd", function()
	local w, d, W = driverWorld()
	local DL = W.DriverList
	local own = { dest = "Undercity", state = "open", price = 12300, queue = 1, ahead = 1 }
	W.DriverBeacon = function() return own end -- stub: the real one follows the crew and the queue (played for real in the test below)
	local function at(place)
		W.Fire("DRIVERS")
		for _, e in ipairs(DL.PlaceSummary()) do if e.place == place then return e end end
	end
	eq(at("Undercity"), nil, "me alone is no row")
	W.BusyZones.Heard("ask one", "Undercity")
	local e = at("Undercity")
	eq(e.drivers, 1, "one driver: me")
	eq(e.waiting, 2, "my queue waits there")
	eq(e.status ~= "nodriver", true, "not 'No driver'")
	eq(e.mine, true, "marked as mine")
	eq(e.lo, nil, "my price is not another driver's")
	own.state = "busy"
	eq(at("Undercity").busy, 1, "busy counts too")
	own.state = "paused"
	eq(at("Undercity").drivers, 0, "paused does not")
	own.state, own.queue, own.ahead = "open", 0, nil
	W.drivers[W.myKey] = { key = W.myKey, name = "Me", dest = "Undercity", state = "open", price = 20000, queue = 0 }
	eq(at("Undercity").drivers, 1, "never counted twice")
	W.drivers[W.myKey] = nil
	for i = 1, 3 do beacon(w, "Uc" .. i .. " Lock", { dest = "Undercity" }) end
	e = at("Undercity")
	eq(e.drivers, 4, "three others and me")
	eq(e.status, "open", "my own count does not make it crowded")
	beacon(w, "Ucx Lock", { dest = "Undercity" })
	eq(at("Undercity").status, "crowded", "four others do")
	T.clean(w)
end)

test("place board 2.9.5: opening shows at once, and an idle board still makes nothing", function()
	local w, d, W = driverWorld()
	local DL = W.DriverList
	local isOpen = false
	W.Drive.IsOpen = function() return isOpen end
	W.DriverBeacon = function() return isOpen and { dest = "Undercity", state = "open", queue = 0 } or nil end
	W.BusyZones.Heard("ask one", "Undercity")
	W.Fire("DRIVERS")
	eq(DL.PlaceSummary()[1].drivers, 0, "closed: nobody")
	isOpen = true
	eq(DL.PlaceSummary()[1].drivers, 1, "open: me, with no wait")
	local kb = dofile(T.dir .. "/lib/alloc.lua")(T.H)(function() for _ = 1, 50 do DL.PlaceSummary() end end)
	ok(kb < 1, ("no garbage while idle (%.2f KB)"):format(kb))
	T.clean(w)
end)

test("place board 2.9.5: a real driver open with two clickers is the driver of the place riders ask for", function()
	local w = T.newWorld()
	local names = { T.ANA, "Bob Helper", "Cam Helper" }
	local ana = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	for i = 2, 3 do w:addClient(names[i], { spot = "Undercity", class = "MAGE" }) end
	T.settle(w)
	w:group(names)
	w:advance(3)
	for i = 2, 3 do ana.W.Drive.AddPlainHelper(names[i]) end
	local W = ana.W
	W.BusyZones.Heard("ask one", "Undercity")
	eq(W.DriverList.PlaceSummary()[1].status, "nodriver", "closed: nobody drives there")
	W.Drive.SetOpen(true)
	w:advance(5)
	local own = W.DriverBeacon()
	eq(own and own.state, "open", "setup: online for riders")
	local e = W.DriverList.PlaceSummary()[1]
	eq(e.place, "Undercity", "the place")
	eq(e.drivers, 1, "I am its driver")
	eq(e.mine, true, "and it is mine")
	eq(e.lo, nil, "without my price among the others")
	T.clean(w)
end)
