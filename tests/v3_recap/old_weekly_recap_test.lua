-- Cases taken out of tests/look260/weekly_recap_test.lua when version 3 was split up: they look at the screens of the part "recap" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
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
local function lineTexts(r)
	local c = mod(r).Card()
	local out = {}
	for _, l in ipairs(c.lines or {}) do out[#out + 1] = l.text end
	return out
end
local function has(list, s)
	for _, v in ipairs(list) do if v == s then return true end end
	return false
end

test("weekly recap 2: the first login of the week shows last week's card; closing it is seen for the week", function()
	local w, r = world()
	w:advance(8)
	local up = cardUp(r)
	ok(up, "the card shows a few seconds after login")
	local c = mod(r).Card()
	eq(c.heading and c.heading:GetText(), "Your week on Wuber", "its title")
	-- the pop-up first (title, See my week, Not now: the What's new card's two steps); a real click opens it
	eq(c.expanded, false, "the pop-up, not yet opened")
	eq(r:findText("Rides taken")[1], nil, "the numbers wait for See my week")
	ok(r:findText("See my week")[1] ~= nil, "its button says See my week")
	local left0, top0 = c:GetLeft(), c:GetTop()
	r:clickOn(c.got)
	w:advance(1)
	eq(c.expanded, true, "See my week opened it")
	-- placed again while up: it stays where it was (it never dodges itself), its top where it was
	eq(math.floor((c:GetLeft() or 0) + 0.5), math.floor((left0 or 0) + 0.5), "See my week keeps the card where it was")
	eq(math.floor((c:GetTop() or 0) + 0.5), math.floor((top0 or 0) + 0.5), "its top stays")
	local lines = lineTexts(r)
	ok(has(lines, "As a rider"), "the rider block: " .. T.list(lines, " | "))
	ok(has(lines, "Rides taken: 2"), "rides taken last week")
	ok(has(lines, "Time saved: about 30 min") or has(lines, "Time saved: about 30m") or tostring(table.concat(lines, "|")):find("Time saved: about", 1, true) ~= nil, "time saved (about)")
	ok(has(lines, "Top driver: Mia"), "top driver")
	ok(has(lines, "Medals earned: 5 Rides"), "the medal earned last week")
	ok(not has(lines, "As a driver"), "no driver block for a rider who never drove")
	ok(r:findText("Rides taken")[1] ~= nil and c.top.value:IsVisible(), "the words are on screen")
	eq(c.top.value:GetText(), "2", "the rides, large")
	eq(r.W.db.weekly and r.W.db.weekly.seen, nil, "not seen until the player closes it")
	r:clickOn(c.got)
	w:advance(1)
	ok(not cardUp(r), "Got it closes it")
	eq(r.W.db.weekly.seen, THIS, "seen for this week")
	eq(mod(r).Due(), nil, "not due again this week (a /reload or the next login)")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 3: never in combat or in an instance; held, and shown once it may", function()
	local w, r = world(nil, { before = function(w0, r0) w0:enterCombat(r0) end })
	w:advance(12)
	ok(not cardUp(r), "not in combat")
	w:leaveCombat(r)
	w:advance(12)
	ok(cardUp(r), "after the fight")
	w:enterCombat(r)
	w:advance(1)
	ok(not cardUp(r), "a fight puts it away, not seen")
	eq(r.W.db.weekly and r.W.db.weekly.seen, nil, "still not seen")
	r.player.instance = "party"
	w:leaveCombat(r)
	w:advance(25)
	ok(not cardUp(r), "not inside an instance")
	eq(mod(r).Block(), "instance", "held by the instance")
	r.player.instance = nil
	w:advance(25)
	ok(cardUp(r), "out of the instance it shows")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 4: a quiet week (or a new player) shows nothing and is marked seen quietly", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "9.9.9", rides = {
		{ at = at(2026, 11, 2), dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000 } } } } })
	T.settle(w)
	w:advance(10)
	ok(not cardUp(r), "no card for an empty week")
	eq(r.W.db.weekly and r.W.db.weekly.seen, THIS, "the week is marked seen")
	T.clean(w)
end)

test("weekly recap 6: setting off: no pop-up at login", function()
	local w, r = world({ weeklyRecap = false })
	w:advance(15)
	ok(not cardUp(r), "no card")
	T.clean(w)
end)

test("weekly recap 8: drivers: summons done, riders served and title progress; the per-week bucket keeps 8 weeks", function()
	local w, r = world({ weeklyRecap = false })
	local W = r.W
	local M = mod(r)
	local ch = W.Char()
	eq(ch.weeks, nil, "a character with no verified summon keeps no bucket")
	ch.rank = { n = 23, seen = {} }
	ch.weeks = {}
	for i = 1, 10 do ch.weeks[string.format("2026-%02d-%02d", 8, i)] = i end
	ch.weeks[LAST] = 18
	eq(M.Note(), 23, "this week's count recorded at login")
	local n = 0
	for _ in pairs(ch.weeks) do n = n + 1 end
	eq(n, 8, "8 weeks kept")
	eq(ch.weeks[THIS], 23, "this week kept")
	eq(ch.weeks[LAST], 18, "last week kept")
	eq(ch.weeks["2026-08-01"], nil, "the oldest dropped")
	W.db.drive = W.db.drive or {}
	W.db.drive.log = W.db.drive.log or {}
	W.db.drive.log.rides = {
		at(2026, 11, 10, 20) .. ",5000,Kim Lee,Ratchet,t,5000",
		at(2026, 11, 12, 20) .. ",5000,Kim Lee,Ratchet,t,5000",
		at(2026, 11, 13, 20) .. ",5000,Ola Berg,Ratchet,t,5000",
	}
	ok(M.Show("last"), "the card shows")
	local lines = lineTexts(r)
	ok(has(lines, "As a driver"), "the driver block: " .. T.list(lines, " | "))
	ok(has(lines, "Summons done: 3"), "summons done")
	ok(has(lines, "Riders served: 2"), "riders served")
	ok(has(lines, "Verified summons: 5"), "verified last week (23 now, 18 at its start)")
	ok(has(lines, "Title: Cabbie (23 of 50 verified summons for Black Cab)"), "title progress")
	M.Hide()
	ch.rank.n = 1200
	ok(M.Show("this"), "this week at rung 5")
	lines = lineTexts(r)
	ok(has(lines, "Title: Has The Knowledge (1200 of 2000 verified summons for Been Busy, Mate?)"), "rung 5 progress: " .. T.list(lines, " | "))
	ok(has(lines, "Verified summons: 1177"), "this week so far, from the bucket")
	M.Hide()
	ch.rank.n = 100200
	ok(M.Show("this"), "this week at top")
	lines = lineTexts(r)
	ok(has(lines, "Title: Literally Uber (the top title)"), "the top title: " .. T.list(lines, " | "))
	ok(has(lines, "Verified summons: 100177"), "this week so far, from the bucket")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 10: the card's close (x) is a real button on top: a click hides it", function()
	local w, r = world({ weeklyRecap = false })
	local M = mod(r)
	ok(M.Show("this"), "the card shows")
	w:advance(1)
	local c = M.Card()
	r:clickOn(c.close)
	w:advance(1)
	ok(not cardUp(r), "the x closes it")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 11: the pop-up's Not now is a real button: a click closes it, seen for the week", function()
	local w, r = world()
	w:advance(8)
	ok(cardUp(r), "the pop-up shows")
	local c = mod(r).Card()
	ok(c.notNow ~= nil and c.notNow:IsVisible(), "Not now is there")
	if not (c.notNow and c.notNow:IsVisible()) then T.clean(w) return end
	r:clickOn(c.notNow)
	w:advance(1)
	ok(not cardUp(r), "Not now closes it")
	eq(r.W.db.weekly.seen, THIS, "seen for this week")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 13 (B2): 2.5.3 catch-up stamps 0 so old medals never show as earned this week", function()
	local rides = {}
	for i = 1, 30 do
		local day = ((i - 1) % 20) + 1
		local dest = i == 1 and "Undercity" or "Ratchet"
		rides[#rides + 1] = { at = at(2026, 10, day, 12), dest = dest, driver = "Mia Runner", driverKey = "mia runner", price = 5000 }
	end
	local oct1 = rides[1].at
	local saved253 = {
		Wuber = {
			coach = true, newsSeen = "9.9.9", weeklyRecap = false, progressReady = true, tierSeen = 3,
			rides = rides,
			milestones = { first = oct1, rides5 = oct1, rides10 = oct1, rides25 = oct1, tier1 = oct1, tier2 = oct1, tier3 = oct1 },
		},
	}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = saved253 })
	T.settle(w)
	-- caught-up medals are earned, stamped 0
	eq(r.W.db.milestones.streak3, 0, "caught-up streak3 stamped 0")
	eq(r.W.db.milestones.city, 0, "caught-up city stamped 0")
	eq(r.W.db.milestones.town, 0, "caught-up town stamped 0")
	-- this week's card: Medals earned must be absent
	local M = mod(r)
	ok(M.Show("this"), "this week opens")
	local joined = table.concat(lineTexts(r), " | ")
	eq(joined:find("Medals earned", 1, true), nil, "no Medals earned on this week's card: " .. joined)
	M.Hide()
	-- a medal earned by a real ride this week still shows
	r.W.AddTrip({ at = at(2026, 11, 17, 19), dest = "Scarlet Monastery", driver = "Mia Runner", driverKey = "mia runner", price = 5000 })
	r.W.CheckMilestones()
	ok(M.Show("this"), "this week opens after a real ride")
	local lines = lineTexts(r)
	ok(has(lines, "Medals earned: First Dungeon"), "real new medal shows: " .. T.list(lines, " | "))
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("weekly recap 14 (B2): 2.6.1 one-time repair zeroes 2.6.0 login-stamped medals, keeps real ride and click medals, runs once", function()
	local rides = {}
	for i = 1, 29 do
		local day = ((i - 1) % 20) + 1
		local dest = i == 1 and "Undercity" or "Ratchet"
		rides[#rides + 1] = { at = at(2026, 10, day, 12), dest = dest, driver = "Mia Runner", driverKey = "mia runner", price = 5000 }
	end
	local realRideAt = at(2026, 11, 16, 14, 0)
	rides[#rides + 1] = { at = realRideAt, dest = "Scarlet Monastery", driver = "Mia Runner", driverKey = "mia runner", price = 5000 }
	local loginStamp = at(2026, 11, 16, 10, 0) -- 4 hours before the Monday ride: the 2.6.0 update login
	local clickStamp = at(2026, 11, 16, 15, 0) -- a real clicker medal (not from a ride)
	local oct1 = rides[1].at
	local db260 = {
		coach = true, newsSeen = "9.9.9", weeklyRecap = false, progressReady = true, tierSeen = 3,
		milestonesFor = "2.6.0",
		rides = rides,
		clicker = { n = 1, via = {} },
		milestones = {
			first = oct1, rides5 = oct1, rides10 = oct1, rides25 = oct1, tier1 = oct1, tier2 = oct1, tier3 = oct1,
			streak3 = loginStamp, city = loginStamp, town = loginStamp,
			dungeon = realRideAt + 1,
			click1 = clickStamp,
		},
	}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = db260 } })
	T.settle(w)
	eq(r.W.db.milestones.streak3, 0, "repaired streak3 to 0")
	eq(r.W.db.milestones.city, 0, "repaired city to 0")
	eq(r.W.db.milestones.town, 0, "repaired town to 0")
	eq(r.W.db.milestones.dungeon, realRideAt + 1, "real ride medal kept its date")
	eq(r.W.db.milestones.click1, clickStamp, "clicker medal kept its date")
	eq(r.W.db.milestones.first, oct1, "old ride medal kept its date")
	local M = mod(r)
	ok(M.Show("this"), "this week opens")
	local lines = lineTexts(r)
	ok(has(lines, "Medals earned: First Dungeon, First Click"), "only real medals this week: " .. T.list(lines, " | "))
	-- second load: repair runs once (a second load changes nothing)
	local savedAfter = r.W.db
	savedAfter.milestones.loyal = at(2026, 11, 16, 16, 0) -- synthetic stamp after repair marker is set
	T.clean(w)
	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { saved = { Wuber = savedAfter } })
	T.settle(w2)
	eq(r2.W.db.milestones.loyal, at(2026, 11, 16, 16, 0), "second load changes nothing (repair ran once)")
	eq(#w2.errors, 0, "no Lua errors")
	T.clean(w2)
end)
