-- Local trust notes, step 1: facts from the rider's own rides (Net.Notes listens to the RIDE message). Only what the
-- rider's own Wuber saw is written: "paid and did not arrive" and "ride did not finish". When it cannot tell, nothing.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DRIVER = "Dan Miller"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	return w, r
end

-- A ride in a state, as Net.Rides keeps it (the table and the RIDE message are what the store reads).
local function ride(r, id, fields)
	local x = { id = id, driver = DRIVER, driverKey = key(DRIVER), dest = "Undercity", price = 5000, state = "accepted",
		service = "Dan's Rides", startedAt = r.env.GetTime() }
	for k, v in pairs(fields or {}) do x[k] = v end
	r.W.ride = x
	return x
end

local function step(r, x, state, fields)
	x.state = state
	for k, v in pairs(fields or {}) do x[k] = v end
	r.W.Fire("RIDE", x)
end

test("notes ride: paid in full and never arrived writes \"paid and did not arrive\" with the amount", function()
	local w, r = rider()
	local x = ride(r, "r1")
	step(r, x, "accepted")
	step(r, x, "summoning")
	step(r, x, "summoning", { paid = 5000, paidSoFar = 5000 })
	eq(r.W.Notes.Get(key(DRIVER)), nil, "nothing while the ride is still going")
	step(r, x, "failed", { reason = "timeout" })
	local g = r.W.Notes.Get(key(DRIVER))
	ok(g, "a note was kept")
	eq(g.facts[1].k, "paidnoarrive", "the fact")
	eq(g.facts[1].n, 5000, "the amount paid")
	eq(g.name, DRIVER, "the driver's name")
	step(r, x, "failed")
	eq(#r.W.Notes.Get(key(DRIVER)).facts, 1, "the same ride says it once, however often it is announced")
	T.clean(w)
end)

test("notes ride: a ride the rider cancelled writes nothing", function()
	local w, r = rider()
	local x = ride(r, "r2")
	step(r, x, "accepted")
	step(r, x, "invited")
	step(r, x, "cancelled")
	eq(r.W.Notes.Get(key(DRIVER)), nil, "a cancelled ride leaves no fact")
	local y = ride(r, "r3", { paid = 5000, paidSoFar = 5000 })
	step(r, y, "accepted")
	step(r, y, "failed", { endedBy = "rider" })
	eq(r.W.Notes.Get(key(DRIVER)), nil, "nor does one the rider ended")
	local z = ride(r, "r4")
	step(r, z, "declined")
	step(r, z, "timeout")
	eq(r.W.Notes.Get(key(DRIVER)), nil, "nor a request nobody accepted")
	T.clean(w)
end)

test("notes ride: one unfinished ride is a fact, and the second inside 30 days can be counted", function()
	local w, r = rider()
	local N = r.W.Notes
	local x = ride(r, "r5")
	step(r, x, "accepted")
	step(r, x, "summoning")
	step(r, x, "failed")
	eq(N.Get(key(DRIVER)).facts[1].k, "unfinished", "an accepted ride that never arrived and was not cancelled")
	eq(N.Get(key(DRIVER)).facts[1].n, 0, "no amount")
	eq(N.Count(key(DRIVER), "unfinished", N.NOTES.UNFINISHED_DAYS * 86400), 1, "one inside 30 days")
	ok(N.Count(key(DRIVER), "unfinished", 30 * 86400) < N.NOTES.UNFINISHED_SHOW, "below the number that shows a mark")
	local y = ride(r, "r6")
	step(r, y, "accepted")
	step(r, y, "failed")
	eq(N.Count(key(DRIVER), "unfinished", N.NOTES.UNFINISHED_DAYS * 86400), 2, "two inside 30 days")
	ok(N.Count(key(DRIVER), "unfinished", 30 * 86400) >= N.NOTES.UNFINISHED_SHOW, "enough to show a mark")
	T.clean(w)
end)

test("notes ride: a ride that arrived writes nothing", function()
	local w, r = rider()
	local x = ride(r, "r7", { paid = 5000, paidSoFar = 5000 })
	step(r, x, "summoning")
	step(r, x, "arrived", { arrivedAt = r.env.time() })
	step(r, x, "done", { endedBy = "rider" })
	eq(r.W.Notes.Get(key(DRIVER)), nil, "a normal ride leaves nothing")
	local y = ride(r, "r8", { paid = 5000, paidSoFar = 5000 })
	step(r, y, "arrived", { arrivedAt = r.env.time() })
	step(r, y, "done")
	eq(r.W.Notes.Get(key(DRIVER)), nil, "nor does one that finished by itself after arriving")
	T.clean(w)
end)

test("notes ride: removed from the group while the summon box was up, paid, is paid and did not arrive", function()
	local w, r = rider()
	local x = ride(r, "r9", { paid = 5000, paidSoFar = 5000 })
	step(r, x, "portal")
	step(r, x, "done", { removed = true, endedBy = "removed" })
	local g = r.W.Notes.Get(key(DRIVER))
	ok(g and g.facts[1].k == "paidnoarrive", "paid and removed before arriving")
	T.clean(w)
end)

test("notes ride: a part-paid fare, a free ride and a ride with no driver key write no paid fact", function()
	local w, r = rider()
	local x = ride(r, "r10", { paidSoFar = 2500 })
	step(r, x, "accepted")
	step(r, x, "failed")
	eq(r.W.Notes.Get(key(DRIVER)).facts[1].k, "unfinished", "part paid is not paid in full")
	r.W.Notes.Clear()
	local y = ride(r, "r11", { price = 0, paid = 0, paidSoFar = 0 })
	step(r, y, "accepted")
	step(r, y, "summoning")
	step(r, y, "failed")
	eq(r.W.Notes.Get(key(DRIVER)).facts[1].k, "unfinished", "a free ride is not a paid fare")
	r.W.Notes.Clear()
	local z = ride(r, "r12", { driverKey = false })
	step(r, z, "accepted")
	step(r, z, "failed")
	eq(#r.W.Notes.All(), 0, "no key, no fact")
	T.clean(w)
end)

test("notes ride: a ride with the driver in the player's own crew writes nothing", function()
	local w, r = rider()
	r.W.db.chars[key(DRIVER)] = { crew = {} }
	local x = ride(r, "r13", { paid = 5000, paidSoFar = 5000 })
	step(r, x, "failed")
	eq(r.W.Notes.Get(key(DRIVER)), nil, "not for the player's own character")
	T.clean(w)
end)

test("notes wire: facts and notes send no message", function()
	local w, r = rider()
	local before = #w.addonLog
	local x = ride(r, "r14", { paid = 5000, paidSoFar = 5000 })
	step(r, x, "accepted")
	step(r, x, "failed")
	r.W.Notes.SetText(key(DRIVER), DRIVER, "a typed note")
	r.W.Notes.Remove(key(DRIVER))
	eq(#w.addonLog, before, "nothing was sent")
	T.clean(w)
end)
