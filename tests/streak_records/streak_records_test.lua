-- Proof tests for 2.6.3 step 08b: day streaks, "New best night!", and 10th/25th/50th rider praise.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function seedRide(c, at, copper, name, team)
	local l = c.W.db.drive.log
	if team then
		l.team[#l.team + 1] = string.format("%d,%d,%s,Orgrimmar,Lock1,Lock1", at, copper, name or "Rider")
	else
		l.rides[#l.rides + 1] = string.format("%d,%d,%s,Orgrimmar,t,%d", at, copper, name or "Rider", copper)
	end
end

local function clearLog(c)
	c.W.db.drive.log = { rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {}, ratings = {} }
end

test("streak_records: DR.Streak counts consecutive server days with a paid fare and restarts quietly", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local DR = d.W.Drive
	ok(type(DR.Streak) == "function", "DR.Streak exists")

	local nowSec = d.env.GetServerTime()
	clearLog(d)

	-- 1. Empty log -> 0, false
	local n, hasToday = DR.Streak()
	eq(n, 0, "empty log streak is 0")
	eq(hasToday, false, "empty log hasToday is false")

	-- 2. Free ride (0 copper) does not count
	seedRide(d, nowSec - 60, 0, "FreeRider")
	n, hasToday = DR.Streak()
	eq(n, 0, "0-copper ride does not count")
	eq(hasToday, false, "0-copper ride hasToday is false")

	-- 3. Single paid fare today -> 1, true
	seedRide(d, nowSec - 30, 5000, "RiderA")
	n, hasToday = DR.Streak()
	eq(n, 1, "one paid fare today -> 1")
	eq(hasToday, true, "hasToday true")

	-- 4. 4 consecutive server days ending today (mix of rides and crew team rides) -> 4, true
	seedRide(d, nowSec - 86400, 5000, "RiderB")
	seedRide(d, nowSec - 2 * 86400, 5000, "RiderC", true)
	seedRide(d, nowSec - 3 * 86400, 5000, "RiderD")
	n, hasToday = DR.Streak()
	eq(n, 4, "4 consecutive server days -> 4")
	eq(hasToday, true, "hasToday true on day 4")

	-- 5. 4 consecutive server days ending yesterday (none today) -> 4, false
	clearLog(d)
	for i = 1, 4 do
		seedRide(d, nowSec - i * 86400, 5000, "Prev" .. i)
	end
	n, hasToday = DR.Streak()
	eq(n, 4, "4 days ending yesterday -> 4")
	eq(hasToday, false, "hasToday false when none today")

	-- 6. Missed yesterday (fares 2, 3, 4 days ago) -> 0, false (quiet reset)
	clearLog(d)
	for i = 2, 4 do
		seedRide(d, nowSec - i * 86400, 5000, "Old" .. i)
	end
	n, hasToday = DR.Streak()
	eq(n, 0, "missed yesterday resets streak to 0")
	eq(hasToday, false, "missed yesterday hasToday false")

	-- 7. Paid fare today after missed yesterday -> restarts at 1, true
	seedRide(d, nowSec - 10, 5000, "Fresh")
	n, hasToday = DR.Streak()
	eq(n, 1, "restarts at 1 after missed day")
	eq(hasToday, true, "restarts hasToday true")

	T.clean(w)
end)

test("streak_records: console shows Day N, once-a-day keep-streak nudge only while open, and no loss line", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	local nowSec = d.env.GetServerTime()

	-- 1. Missed yesterday -> no streak line and no loss wording
	clearLog(d)
	for i = 2, 4 do seedRide(d, nowSec - i * 86400, 5000, "Old" .. i) end
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "streak"), "missed day shows no streak or loss line")
	ok(not hasText(d, "lost"), "missed day shows no 'lost' wording")

	-- 2. 4 days ending yesterday: CLOSED -> nudge does NOT show
	clearLog(d)
	for i = 1, 4 do seedRide(d, nowSec - i * 86400, 5000, "Prev" .. i) end
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "One fare today keeps your 4-day streak."), "nudge hidden while closed")

	-- 3. Open -> nudge shows once today
	T.goOnline(d)
	d.W.Driver.RefreshNow()
	ok(hasText(d, "One fare today keeps your 4-day streak."), "nudge shows while open")

	-- 4. Close and reopen on the SAME server day without a fare -> nudge does NOT show a second time
	d.W.Driver.SetOnline(false, nil, true)
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "One fare today keeps your 4-day streak."), "nudge hidden after closing")
	T.goOnline(d)
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "One fare today keeps your 4-day streak."), "nudge does not repeat a second time same day")

	-- 5. Take a paid fare today -> switches to "Day 5 of your streak."
	seedRide(d, d.env.GetServerTime(), 5000, "TodayRider")
	d.W.Driver.RefreshNow()
	ok(hasText(d, "Day 5 of your streak."), "shows Day 5 of your streak after fare")

	-- 6. Streak line sits ABOVE the line that counts the raid end card's 15 minutes (09b)
	local ch = d.W.Char()
	ch.shiftEndsAt, ch.shiftOnce = d.env.time() + 15 * 60, 15
	d.W.Driver.RefreshNow()
	local v = d.W.Driver.ui and d.W.Driver.ui.console
	ok(v and v.streakLine and v.streakLine:IsShown(), "streakLine widget shown")
	ok(v and v.shiftLine and v.shiftLine:IsShown(), "shiftLine widget shown")
	local sy = v.streakLine:GetTop() or 0
	local ty = v.shiftLine:GetTop() or 0
	ok(sy > ty, "streak line is above the line of the 15 minutes")

	-- 7. Switching to Raid mode hides streak line
	d.W.Drive.SetMode("raid")
	d.W.Driver.RefreshNow()
	ok(not (v.streakLine and v.streakLine:IsShown()), "streak line hidden in Raid mode")

	T.clean(w)
end)

test("streak_records: New best night shows once at shift end when tonight beats every prior night", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	local DR = d.W.Drive
	ok(type(DR.IsBestNight) == "function", "DR.IsBestNight exists")

	local nowSec = d.env.GetServerTime()
	clearLog(d)

	-- 1. No prior nights in log -> not a new best night
	seedRide(d, nowSec - 10, 5000, "R1")
	eq(DR.IsBestNight({ copper = 5000, crewCopper = 0, rides = 1, stop = nowSec }), false, "no prior night -> false")

	-- 2. Prior night had 10000c, tonight has 8000c -> false
	seedRide(d, nowSec - 86400, 10000, "PrevBest")
	eq(DR.IsBestNight({ copper = 8000, crewCopper = 0, rides = 1, stop = nowSec }), false, "tonight < prior best -> false")

	-- 3. Equal to prior best (10000c) -> false (must beat)
	seedRide(d, nowSec - 5, 5000, "R2") -- tonight total 10000c
	eq(DR.IsBestNight({ copper = 10000, crewCopper = 0, rides = 2, stop = nowSec }), false, "tie with prior best -> false")

	-- 4. Beats prior best (15000c > 10000c) -> true, shows on Shift complete card
	seedRide(d, nowSec - 2, 5000, "R3") -- tonight total 15000c
	eq(DR.IsBestNight({ copper = 15000, crewCopper = 0, rides = 3, stop = nowSec }), true, "tonight > prior best -> true")

	d.W.Driver.ShiftEnded({ rides = 3, copper = 15000, tips = 0, open = 1800, bestHour = 20, bestCopper = 15000, crewRides = 0, crewCopper = 0 })
	ok(hasText(d, "New best night!"), "Shift complete card shows New best night!")

	-- 5. Second shift ending on the SAME server day -> does NOT show New best night! a second time
	w:advance(60)
	seedRide(d, d.env.GetServerTime(), 5000, "R4")
	d.W.Driver.ShiftEnded({ rides = 1, copper = 5000, tips = 0, open = 600, bestHour = 20, bestCopper = 5000, crewRides = 0, crewCopper = 0 })
	ok(not hasText(d, "New best night!"), "New best night! shows at most once per night")

	T.clean(w)
end)

test("streak_records: praise at 10th/25th/50th rider tonight, 10-min cooldown, never shown with a card", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	clearLog(d)

	-- 1. 9 paid rides tonight -> no praise
	local nowSec = d.env.GetServerTime()
	for i = 1, 9 do seedRide(d, nowSec - i, 5000, "R" .. i) end
	d.W.Fire("DRIVE_LOG")
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "10th rider"), "9 rides -> no 10th rider praise")

	-- 2. 10th paid ride -> praise shows
	seedRide(d, d.env.GetServerTime(), 5000, "R10")
	d.W.Fire("DRIVE_LOG")
	d.W.Driver.RefreshNow()
	ok(hasText(d, "That's your 10th rider tonight."), "10th rider praise shows")

	-- 3. Never shows with a card (e.g. tenMore offer card active)
	local origTenMore = d.W.Driver.TenMoreInfo
	d.W.Driver.TenMoreInfo = function() return { mode = "offer", mins = 12 } end
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "That's your 10th rider tonight."), "praise hidden when a card is shown")
	d.W.Driver.TenMoreInfo = origTenMore
	d.W.Driver.RefreshNow()
	ok(hasText(d, "That's your 10th rider tonight."), "praise visible again when no card is shown")

	-- 4. 25th paid ride within 10 minutes (300s) -> blocked by 10-min cooldown
	w:advance(300)
	nowSec = d.env.GetServerTime()
	for i = 11, 25 do seedRide(d, nowSec, 5000, "R" .. i) end
	d.W.Fire("DRIVE_LOG")
	d.W.Driver.RefreshNow()
	ok(not hasText(d, "That's your 25th rider tonight."), "25th rider suppressed within 10-min cooldown")

	-- 5. Advance past 10 minutes (>600s since 10th) and hit 50th rider -> shows 50th praise
	w:advance(305)
	d.W.Driver.StayLine(true) -- riders were served during the 10 minutes, so not quiet
	nowSec = d.env.GetServerTime()
	for i = 26, 50 do seedRide(d, nowSec, 5000, "R" .. i) end
	d.W.Fire("DRIVE_LOG")
	d.W.Driver.RefreshNow()
	ok(hasText(d, "That's your 50th rider tonight."), "50th rider praise shows after 10-min cooldown")

	T.clean(w)
end)

test("streak_records: 25th rider praise shows when cooldown has elapsed", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	clearLog(d)

	local nowSec = d.env.GetServerTime()
	for i = 1, 25 do seedRide(d, nowSec - i, 5000, "R" .. i) end
	d.W.Fire("DRIVE_LOG")
	d.W.Driver.RefreshNow()
	ok(hasText(d, "That's your 25th rider tonight."), "25th rider praise shows when no cooldown active")

	T.clean(w)
end)

test("streak_records: DR.Streak and DR.TonightRides cache per day/log, clear on DRIVE_LOG, and skip pre-today entries", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local DR = d.W.Drive
	clearLog(d)

	local nowSec = d.env.GetServerTime()
	local today = DR.ServerDay(nowSec)
	local dayStart = today * 86400

	-- Seed yesterday + today rides (exact server-day boundary included)
	seedRide(d, dayStart - 1, 5000, "YestBoundary") -- yesterday (last second)
	seedRide(d, dayStart, 5000, "TodayBoundary") -- today (exact start)
	seedRide(d, dayStart + 60, 5000, "TodayLater", true) -- team ride today
	seedRide(d, dayStart + 86400, 5000, "Tomorrow") -- tomorrow (excluded)

	-- Prime both caches
	local s, hasToday = DR.Streak(nowSec)
	eq(s, 2, "initial streak is 2")
	eq(hasToday, true, "initial hasToday is true")
	eq(DR.TonightRides(nowSec), 2, "initial tonight rides counts exact boundary + team, skips yesterday/tomorrow")

	-- 1. Zero allocations on repeated cache hits for both DR.Streak and DR.TonightRides
	collectgarbage("collect")
	collectgarbage("stop")
	local memBefore = collectgarbage("count")
	for _ = 1, 50 do
		local s2, ht2 = DR.Streak(nowSec)
		eq(s2, 2, "cached streak stays 2")
		eq(ht2, true, "cached hasToday stays true")
		eq(DR.TonightRides(nowSec), 2, "cached tonight rides stays 2")
	end
	local memHit = collectgarbage("count") - memBefore
	collectgarbage("restart")
	eq(memHit, 0, "50 cached calls allocate 0 KB")

	-- 2. In-place mutation of an earlier entry (same #l.rides and last entry) hits cache until DRIVE_LOG clears it
	local l = d.W.db.drive.log
	l.rides[1] = string.format("%d,0,YestZeroed,Orgrimmar,t,0", dayStart - 1)
	l.rides[2] = string.format("%d,0,TodayZeroed,Orgrimmar,t,0", dayStart)
	local sCached, htCached = DR.Streak(nowSec)
	eq(sCached, 2, "DR.Streak returns cached result before DRIVE_LOG")
	eq(htCached, true, "DR.Streak hasToday stays cached before DRIVE_LOG")
	eq(DR.TonightRides(nowSec), 2, "DR.TonightRides returns cached result before DRIVE_LOG")

	d.W.Fire("DRIVE_LOG")
	local sAfter, htAfter = DR.Streak(nowSec)
	eq(sAfter, 1, "DRIVE_LOG invalidates streakCache")
	eq(htAfter, true, "DRIVE_LOG recomputes hasToday from remaining team ride")
	eq(DR.TonightRides(nowSec), 1, "DRIVE_LOG invalidates tonightCache")

	-- 3. Appending a new ride invalidates cache via #l.rides / last entry even without DRIVE_LOG
	seedRide(d, dayStart - 1, 5000, "YestRestored")
	local sApp, _ = DR.Streak(nowSec)
	eq(sApp, 2, "appending ride invalidates streakCache without DRIVE_LOG")
	seedRide(d, dayStart + 120, 5000, "TodayAdded")
	eq(DR.TonightRides(nowSec), 2, "appending ride invalidates tonightCache without DRIVE_LOG")

	-- 4. Server day rollover invalidates cache
	local nextDaySec = nowSec + 86400
	local sNext, htNext = DR.Streak(nextDaySec)
	eq(sNext, 3, "day rollover recomputes DR.Streak (includes tomorrow ride)")
	eq(htNext, true, "day rollover hasToday true for tomorrow ride")
	eq(DR.TonightRides(nextDaySec), 1, "day rollover recomputes DR.TonightRides")

	-- 5. DR.TonightRides passes since = today * 86400 so pre-today entries do not allocate parts tables on cache miss
	clearLog(d)
	for i = 1, 500 do
		seedRide(d, dayStart - i, 5000, "Old" .. i)
	end
	seedRide(d, dayStart + 10, 5000, "OnlyToday")
	d.W.Fire("DRIVE_LOG")
	collectgarbage("collect")
	collectgarbage("stop")
	local memStreakBefore = collectgarbage("count")
	DR.Streak(nowSec) -- scans all 500 pre-today entries with since = 0
	local memFull = collectgarbage("count") - memStreakBefore
	local memMissBefore = collectgarbage("count")
	eq(DR.TonightRides(nowSec), 1, "counts only today ride among 500 pre-today rides")
	local memMiss = collectgarbage("count") - memMissBefore
	collectgarbage("restart")
	ok(memMiss * 3 < memFull, "DR.TonightRides cache miss skips pre-today parts allocations (" .. string.format("%.1f vs %.1f KB", memMiss, memFull) .. ")")

	T.clean(w)
end)
