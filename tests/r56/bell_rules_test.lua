-- 2.6.3 step 10d: The bell rules (rules 1, 2, 3, 6) and W.WatchEnded(place).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function countHits(r)
	local n, places = 0, {}
	r.W.Listen("WATCH_HIT", function(d)
		n = n + 1
		places[#places + 1] = tostring(d and d.dest)
	end)
	return function() return n, table.concat(places, ",") end
end

local function makeOnline(w, d, price, spot)
	T.goOnline(d, { price = price or 5000, spot = spot })
	w:advance(5)
end

local function makeOffline(w, d)
	d.W.Driver.SetOnline(false)
	w:advance(1)
	-- Expire the driver on the rider immediately so the place is empty without waiting 150s
	-- (or advance past TTL). Let's clear via normal TTL or ExpireDrivers if needed.
end

test("10d bell rule 1: rings once on nobody to somebody, never for a second driver", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local d2 = T.driver(w, T.BOB, { spot = "Ratchet" })
	T.settle(w)
	local hits = countHits(r)
	r.W.ToggleWatch("Ratchet")
	makeOnline(w, d1, 5000, "Ratchet")
	eq(hits(), 1, "first driver rings once")
	makeOnline(w, d2, 4000, "Ratchet")
	eq(hits(), 1, "second driver at already-served place does not ring")
	T.clean(w)
end)

test("10d bell rule 1: does not ring for a second driver when place already had an open driver", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local d2 = T.driver(w, T.BOB, { spot = "Ratchet" })
	T.settle(w)
	makeOnline(w, d1, 5000, "Ratchet")
	local hits = countHits(r)
	r.W.ToggleWatch("Ratchet")
	makeOnline(w, d2, 4000, "Ratchet")
	eq(hits(), 0, "no ring when place already had an open driver before watch")
	T.clean(w)
end)

test("10d bell rule 2: quiet after ring until empty for 15 minutes", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local d2 = T.driver(w, T.BOB, { spot = "Ratchet" })
	T.settle(w)
	local now = 1700000000
	r.env.time = function() return now end
	local hits = countHits(r)
	r.W.ToggleWatch("Ratchet")
	makeOnline(w, d1, 5000, "Ratchet")
	eq(hits(), 1, "initial ring")
	-- Driver goes offline (place becomes empty now)
	makeOffline(w, d1)
	-- Re-opens after 14 minutes empty (< 15 min)
	now = now + 840
	makeOnline(w, d2, 5000, "Ratchet")
	eq(hits(), 1, "quiet before 15 minutes empty")
	-- Goes offline again, empty for 15 minutes (900s)
	makeOffline(w, d2)
	now = now + 900
	makeOnline(w, d1, 5000, "Ratchet")
	eq(hits(), 2, "rings again after 15 minutes empty")
	T.clean(w)
end)

test("10d bell rule 3: watch ends when rider rides there and WatchEnded reports it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	eq(r.W.WatchEnded(""), false, "WatchEnded false for empty place")
	eq(r.W.WatchEnded("Ratchet"), false, "WatchEnded false before watching")
	r.W.ToggleWatch("Ratchet")
	ok(r.W.IsWatched("Ratchet"), "watch is active")
	eq(r.W.WatchEnded("Ratchet"), false, "WatchEnded false while watching")
	-- A cancelled ride to Ratchet does not end the watch
	r.W.Fire("RIDE", { dest = "Ratchet", state = "cancelled" })
	ok(r.W.IsWatched("Ratchet"), "cancelled ride does not end watch")
	eq(r.W.WatchEnded("Ratchet"), false, "WatchEnded still false after cancelled ride")
	-- A completed ride to Booty Bay does not end the Ratchet watch
	r.W.Fire("RIDE", { dest = "Booty Bay", state = "done" })
	ok(r.W.IsWatched("Ratchet"), "ride elsewhere does not end watch")
	-- A ride arriving at Ratchet ends the watch
	r.W.Fire("RIDE", { dest = "Ratchet", state = "arrived" })
	eq(r.W.IsWatched("Ratchet"), false, "watch ends when rider arrives there")
	eq(r.W.WatchEnded("Ratchet"), true, "WatchEnded true after riding there")
	-- Watching again clears WatchEnded
	r.W.ToggleWatch("Ratchet")
	ok(r.W.IsWatched("Ratchet"), "watch active again")
	eq(r.W.WatchEnded("Ratchet"), false, "WatchEnded cleared when watching again")
	T.clean(w)
end)

test("10d bell rule 3: watch ends after 24 hours", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local now = 1700000000
	r.env.time = function() return now end
	r.W.ToggleWatch("Ratchet")
	now = now + 86399
	ok(r.W.IsWatched("Ratchet"), "still watched 1s before 24h")
	eq(r.W.WatchEnded("Ratchet"), false, "not ended 1s before 24h")
	now = now + 1
	eq(r.W.IsWatched("Ratchet"), false, "watch ended at 24h")
	eq(r.W.WatchEnded("Ratchet"), true, "WatchEnded true at 24h")
	T.clean(w)
end)

test("10d bell rule 6: no ring over price limit, for hidden driver, in combat, instance, raid, or ride", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local d2 = T.driver(w, T.BOB, { spot = "Booty Bay" })
	local d3 = T.driver(w, T.CAL, { spot = "Orgrimmar" })
	local d4 = T.driver(w, T.ANA, { spot = "Orgrimmar" })
	local d5 = T.driver(w, T.BEA, { spot = "Undercity" })
	T.settle(w)
	r.W.db.bookMaxGold = 5
	local hits = countHits(r)
	r.W.ToggleWatch("Ratchet")
	r.W.ToggleWatch("Booty Bay")
	-- Over price limit (6g > 5g)
	makeOnline(w, d1, 60000, "Ratchet")
	eq(hits(), 0, "no ring over price limit")
	-- Hidden driver
	r.W.HideDriver(T.BOB, true)
	makeOnline(w, d2, 50000, "Booty Bay")
	eq(hits(), 0, "no ring for hidden driver")
	r.W.HideDriver(T.BOB, false)
	makeOffline(w, d2)
	w:advance(160)
	r.W.ExpireDrivers()
	-- In combat: no ring while in combat
	w:enterCombat(r)
	makeOnline(w, d2, 50000, "Booty Bay")
	eq(hits(), 0, "no ring during combat")
	w:leaveCombat(r)
	w:advance(1)
	eq(hits(), 1, "rings once combat ends")
	-- In instance
	r.W.ToggleWatch("Orgrimmar")
	r.env.IsInInstance = function() return true, "party" end
	makeOnline(w, d3, 50000, "Orgrimmar")
	eq(hits(), 1, "no ring in an instance")
	r.env.IsInInstance = function() return false, "none" end
	-- In raid group
	r.env.IsInRaid = function() return true end
	makeOnline(w, d4, 50000, "Orgrimmar")
	eq(hits(), 1, "no ring in a raid group")
	r.env.IsInRaid = function() return false end
	-- During a ride
	r.W.ToggleWatch("Undercity")
	r.W.ride = { id = "r1", state = "accepted", dest = "Orgrimmar" }
	makeOnline(w, d5, 50000, "Undercity")
	eq(hits(), 1, "no ring during a ride")
	r.W.ride = nil
	-- At price limit (5g <= 5g) outside combat/instance/raid/ride
	d1.W.Driver.SetOnline(false)
	w:advance(1)
	makeOnline(w, d1, 50000, "Ratchet")
	local n, gotPlaces = hits()
	eq(n, 2, "rings at price limit when eligible (got: " .. gotPlaces .. ")")
	T.clean(w)
end)

test("10d bell fix #1a: delayed stagger skips if watch ended during delay", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local d2 = T.driver(w, T.BOB, { spot = "Undercity" })
	T.settle(w)
	local hits = countHits(r)
	r.W.ToggleWatch("Ratchet")
	r.W.ToggleWatch("Undercity")
	-- Both go online together: Ratchet (40s) fires at t+4s, Undercity (50s) is staggered +6s to t+10s
	T.goOnline(d1, { price = 4000, spot = "Ratchet", wait = 0.5 })
	T.goOnline(d2, { price = 5000, spot = "Undercity", wait = 0.5 })
	w:advance(4)
	eq(hits(), 1, "first place fires at flush")
	-- End the watch on Undercity during the 6s stagger
	r.W.ToggleWatch("Undercity")
	w:advance(8)
	eq(hits(), 1, "staggered hit skipped when watch ended during delay")
	T.clean(w)
end)

test("10d bell fix #1b: delayed stagger skips if driver went offline during delay and does not block next driver", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local d2 = T.driver(w, T.BOB, { spot = "Undercity" })
	local d3 = T.driver(w, T.CAL, { spot = "Undercity" })
	T.settle(w)
	local hits = countHits(r)
	r.W.ToggleWatch("Ratchet")
	r.W.ToggleWatch("Undercity")
	T.goOnline(d1, { price = 4000, spot = "Ratchet", wait = 0.5 })
	T.goOnline(d2, { price = 5000, spot = "Undercity", wait = 0.5 })
	w:advance(4)
	eq(hits(), 1, "first place fires at flush")
	-- d2 goes offline during the 6s stagger
	makeOffline(w, d2)
	w:advance(8)
	eq(hits(), 1, "staggered hit skipped when driver went offline during delay")
	-- A new driver opening at Undercity right away should still ring (watchRung was not set)
	makeOnline(w, d3, 5000, "Undercity")
	eq(hits(), 2, "new driver rings after earlier staggered hit was skipped")
	T.clean(w)
end)

test("10d bell fix #2: lowering price into bookMaxGold triggers the bell", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local d1 = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	r.W.db.bookMaxGold = 5
	local hits = countHits(r)
	r.W.ToggleWatch("Ratchet")
	-- Driver opens above budget (6g > 5g): no ring
	makeOnline(w, d1, 60000, "Ratchet")
	eq(hits(), 0, "no ring while driver is over bookMaxGold")
	-- Same driver stays open and lowers price into budget (4g <= 5g): must ring
	d1.W.Char().price = 40000
	d1.W.SendBeacon()
	w:advance(5)
	eq(hits(), 1, "rings when already-open driver lowers price into budget")
	-- Lowering price again while already in budget does not ring a second time
	d1.W.Char().price = 30000
	d1.W.SendBeacon()
	w:advance(5)
	eq(hits(), 1, "no second ring on further price drop while already eligible")
	T.clean(w)
end)
