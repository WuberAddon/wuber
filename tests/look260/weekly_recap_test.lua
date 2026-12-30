-- (2.6.0) The weekly recap: a card with one week of the player's own numbers: for riders the rides taken, time saved, top driver and medals
-- earned; for drivers the summons done, riders served and title progress. Built only from what Wuber already keeps (the trips, the medals'
-- earn times, the earnings log) plus a small per-week bucket of the character's verified summons, kept for 8 weeks. The Show my week button on
-- the Trips tab opens it. (3.0.0) It never comes by itself. Nothing is sent.
-- The fake clock starts on Tuesday 17 November 2026 19:00 (H.EPOCH): this week began Monday 16 November, last week ran
-- from Monday 9 November to Sunday 15 November.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d, h, mi) return os.time({ year = y, month = m, day = d, hour = h or 12, min = mi or 0, sec = 0 }) end

local LAST = "2026-11-09"
local THIS = "2026-11-16"

-- saved data with two paid rides and a medal last week, one ride this week, an unpaid one last week
local function saved(extra)
	local db = {
		coach = true, newsSeen = "9.9.9",
		rides = {
			{ at = at(2026, 11, 3), dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000 },
			{ at = at(2026, 11, 10), dest = "Undercity", driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600, savedHow = "own" },
			{ at = at(2026, 11, 11), dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000, unpaid = true },
			{ at = at(2026, 11, 15, 23, 30), dest = "Gadgetzan", driver = "Mia Runner", driverKey = "mia runner", price = 6000, saved = 1200 },
			{ at = at(2026, 11, 16, 9), dest = "Moonglade", driver = "Bea Jones", driverKey = "bea jones", price = 9000, saved = 300, savedHow = "own" },
		},
		-- (the Bronze level was reached on the 3rd: saved, so the first load's backfill adds nothing this week)
		-- (2.6.0, the trophy shelf) the places medals the early rides earned (Ratchet a town, Undercity a capital), saved too
		milestones = { first = at(2026, 11, 3), tier1 = at(2026, 11, 3), rides5 = at(2026, 11, 12), explorer = at(2026, 11, 16, 9),
			town = at(2026, 11, 3), city = at(2026, 11, 3) },
		tierSeen = 1,
	}
	for k, v in pairs(extra or {}) do db[k] = v end
	return { Wuber = db }
end

local function world(extra, opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = saved(extra) })
	if opts and opts.before then opts.before(w, r) end
	T.settle(w)
	return w, r
end

local function mod(r) return r.W.Mod("UI.Weekly") end
local function cardUp(r)
	local m = mod(r)
	return m ~= nil and m.Shown() == true
end

test("weekly recap 1: the week's numbers (Monday to Monday, local time) from the trips, the medals and the earnings log", function()
	local w, r = world({ weeklyRecap = false })
	local CW = r.W.Mod("Core.Wrapped")
	ok(type(CW.Week) == "function" and type(CW.WeekRange) == "function" and type(CW.WeekKey) == "function", "Core.Wrapped.Week, WeekRange, WeekKey")
	local a, b = CW.WeekRange(at(2026, 11, 15, 23, 30))
	eq(a, at(2026, 11, 9, 0), "Sunday night belongs to the week that began on Monday the 9th")
	eq(b, at(2026, 11, 16, 0), "which ends at Monday 00:00")
	eq(CW.WeekKey(at(2026, 11, 16, 0, 30)), THIS, "Monday 00:30 is already this week")
	eq(CW.WeekKey(at(2026, 11, 22, 23)), THIS, "and Sunday the 22nd still is")
	r.W.db.drive = r.W.db.drive or {}
	r.W.db.drive.log = r.W.db.drive.log or {}
	r.W.db.drive.log.rides = {
		at(2026, 11, 8, 20) .. ",5000,Old Rider,Ratchet,t,5000",
		at(2026, 11, 10, 20) .. ",5000,Kim Lee,Ratchet,t,5000",
		at(2026, 11, 11, 20) .. ",6000,Kim Lee,Ratchet,t,5000",
		at(2026, 11, 14, 20) .. ",5000,Ola Berg,Ratchet,m,5000",
		at(2026, 11, 16, 1) .. ",5000,New Week,Ratchet,t,5000",
	}
	local wk = CW.Week(at(2026, 11, 12))
	eq(wk.key, LAST, "last week's key is its Monday")
	eq(wk.rides, 2, "two paid rides (the unpaid one and the neighbours left out)")
	eq(wk.saved, 1800, "time saved")
	eq(wk.about, true, "one time worked out, not timed: about")
	eq(wk.topDriver, "Mia", "top driver (short name)")
	eq(table.concat(wk.medals, ","), "5 Rides", "the medal earned that week, by name")
	eq(wk.summons, 3, "three payments the log took that week")
	eq(wk.riders, 2, "two different riders")
	eq(wk.empty, false, "not empty")
	local quiet = CW.Week(at(2026, 10, 20))
	eq(quiet.empty, true, "a week with nothing in it is empty")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 9: the first login of a new week: no card comes by itself, whatever the old switch says, and nothing is sent for it", function()
	local sent = {}
	for _, on in ipairs({ true, false }) do
		local w, r = world({ weeklyRecap = on })
		local before = r.sent or 0
		w:advance(20)
		sent[#sent + 1] = (r.sent or 0) - before
		w:advance(600)
		ok(not cardUp(r), "no card")
		T.clean(w)
	end
	eq(sent[1], sent[2], "the same number of addon messages")
end)

test("weekly recap 12: no free room beside Wuber's windows: Show my week still opens the card", function()
	local w, r = world({ weeklyRecap = false })
	r.W.UI.Toggle(true)
	w:advance(3)
	-- (3.0.0: a real small screen, the window open in the middle: no room on either side)
	local UIP, win = r.env.UIParent, r.W.UI.state.win
	UIP:SetSize(760, 768)
	win:ClearAllPoints()
	win:SetPoint("CENTER", UIP, "CENTER", 0, 0)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	local tr = r.W.UI.trips
	tr.scrollTarget = tr.scrollMax or 0
	w:advance(1)
	r:scrollIntoView(tr.week)
	w:advance(0.3)
	r:clickOn(tr.week)
	w:advance(1)
	ok(cardUp(r), "a real click on Show my week opens the card anyway")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
