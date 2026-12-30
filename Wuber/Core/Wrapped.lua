-- Module: Core.Wrapped
-- Purpose: Azeroth Wrapped, the monthly recap's numbers (pure): rides, places, time and flights
--   saved, favourite driver, longest hop, new places, streak, tier, and the driver's month.
-- API: Core.Wrapped.Month, Core.Wrapped.Range, Core.Wrapped.MonthName, Core.Wrapped.Key,
--   Core.Wrapped.Week, Core.Wrapped.WeekRange, Core.Wrapped.WeekKey, Core.Wrapped.Due, Core.Wrapped.Months,
--   Core.Wrapped.MarkSeen, Core.Wrapped.Kept
-- Internals: monthRange, weekRange, tripsIn, scanRides, driverMonth, today, lastMonth
-- Uses: (none)
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/core/wrapped_test.lua
-- From: new in Wuber 2.3.0
--
-- Callers reach it through the handle:
--   local WrappedMod = W.Mod("Core.Wrapped")
--   WrappedMod.Month(year, month) -> { year, month, key ("2026-10"), name ("October"), rides,
--     places, topPlace, topDriver, topDriverN, saved (seconds), flightSaved (copper, exact
--     flight prices only), about (true when any time saved was worked out, not timed), spent, longestHop =
--     { from, to, yards } | nil, newPlaces (list; empty for the oldest month of a full 100-trip list, whose earlier visits are gone), streak (days in a row), tier (0, shown as nothing, when the full 100 kept cannot prove the level at the month's end), capped (the
--     trip list holds only the last 100 and this month may have more), driver = { rides, gold,
--     bestHour, helpers, riders } | nil } or nil without saved data. Month boundaries in local time.
--   (2.6.0, the weekly recap) WrappedMod.Week(at) -> the week holding `at` (Monday 00:00 to the next Monday 00:00,
--     local time): { key ("2026-11-30", its Monday), from, to, rides, saved (seconds), about, topDriver, topDriverN,
--     medals (names of the medals earned that week, oldest first), summons (payments the earnings log took),
--     riders (different riders among them), gold (copper taken), empty (true: no ride, medal or summon) } or nil without saved data.
--     WeekRange(at) -> that week's first second and the next week's; WeekKey(at) -> its key.
--   (3.0.0) WrappedMod.Due() -> year, month, recap: the month whose card is due now (the month before, in the first 10
--     days of a month, 3 rides or more, not seen yet), else nil. Months() -> the last 6 months with rides or driving, newest
--     first: { { year, month, recap } }. MarkSeen(year, month): its card was shown, never again for that month.
--     Kept() -> what is saved about the recaps: W.db.wrapped = { seen = "2026-10", shared = { [key] = time } }.
-- Reads W.db.rides (the rider's trips, newest last) and W.db.drive.log (the driver's lines
-- "time,copper,name,dest,how,price" and, from 2.3.0, log.cut shift entries). Every reading here stores nothing;
-- only MarkSeen and Kept write (W.db.wrapped).

local _, W = ...
local Mod = W.Module("Core.Wrapped", {})

local MONTHS = W.LWords(function() return { W.L["January"], W.L["February"], W.L["March"], W.L["April"], W.L["May"], W.L["June"], W.L["July"], W.L["August"], W.L["September"],
	W.L["October"], W.L["November"], W.L["December"] } end)

local function num(v) return type(v) == "number" and v or tonumber(v) end

-- "2026-10"
function Mod.Key(year, month)
	return string.format("%04d-%02d", year, month)
end

function Mod.MonthName(month) return MONTHS[month] or "" end

-- Local-time bounds of a month: first second, first second of the next month.
local function monthRange(year, month)
	if type(time) ~= "function" then return nil end
	local ny, nm = year, month + 1
	if nm > 12 then ny, nm = year + 1, 1 end
	local ok1, a = pcall(time, { year = year, month = month, day = 1, hour = 0, min = 0, sec = 0 })
	local ok2, b = pcall(time, { year = ny, month = nm, day = 1, hour = 0, min = 0, sec = 0 })
	if not (ok1 and ok2 and num(a) and num(b)) then return nil end
	return a, b
end
Mod.Range = monthRange

local function placeKey(dest)
	if type(W.PlaceKey) == "function" then
		local ok, k = pcall(W.PlaceKey, dest)
		if ok and type(k) == "string" then return k end
	end
	return tostring(dest or ""):lower()
end

local function placeName(dest)
	local p = type(W.ExactPlace) == "function" and W.ExactPlace(tostring(dest or "")) or nil
	return p and p.name or dest
end

-- A place's world position (continent, x, y) or nil.
local function worldOf(name)
	if type(W.PlaceWorld) ~= "function" or type(W.ExactPlace) ~= "function" then return nil end
	local ok, p = pcall(W.ExactPlace, tostring(name or ""))
	if not ok or type(p) ~= "table" then return nil end
	local ok2, c, x, y = pcall(W.PlaceWorld, p)
	if not ok2 or not (num(c) and num(x) and num(y)) then return nil end
	return c, x, y
end

local function dayOf(at)
	if type(W.DayInfo) == "function" then
		local ok, d = pcall(W.DayInfo, at)
		if ok and num(d) then return d end
	end
	return math.floor(at / 86400)
end

-- the paid trips in [a, b), oldest first
local function tripsIn(list, a, b)
	local out = {}
	for _, t in ipairs(list) do
		local at = type(t) == "table" and num(t.at)
		if at and at >= a and at < b and not t.unpaid then out[#out + 1] = t end
	end
	table.sort(out, function(x, y) return num(x.at) < num(y.at) end)
	return out
end

-- the most frequent key of a count map (ties: alphabetical)
local function top(count)
	local best, bn
	for k, n in pairs(count) do
		if not best or n > bn or (n == bn and tostring(k) < tostring(best)) then best, bn = k, n end
	end
	return best, bn
end

-- (2.8.2) The payments in [a, b) from the log's ride lines: { rides, gold, bestHour, riders }, remembered while the
-- log is unchanged. The Trips page asks for six months on each refresh and the log keeps up to 10,000 lines (one read
-- of them all for each month was about 50 ms a refresh). The log only grows at its end and is trimmed at its front
-- (merges sort it whole and change its length), so its table, its length and its first and last lines tell a change;
-- a guild ride's line rewritten in place when its tip comes is told by Drive.Log's count of such edits.
local SCAN_MEMO_MAX = 32
local scanMemo, scanMemoN = {}, 0
local function scanRides(list, a, b, reset)
	local n = #list
	local D = W.Drive
	local edits = type(D) == "table" and type(D.RidesEdits) == "function" and D.RidesEdits() or 0
	local rsig = type(reset) == "table" and (tostring(reset.at or "") .. ":" .. tostring(reset.ridesN or "")) or ""
	local sig = (n > 0 and (n .. "\n" .. tostring(list[1]) .. "\n" .. tostring(list[n])) or "0") .. "\n" .. edits .. "\n" .. rsig
	local key = a .. "-" .. b
	-- (3.0.0) more gold for a ride another line began is no second ride (Drive.Log; a new table when a crew mate's line changes it)
	local goOn = type(D) == "table" and type(D.MoreGold) == "function" and D.MoreGold()[list] or nil
	local m = scanMemo[key]
	if m and m.list == list and m.sig == sig and m.goOn == goOn then return m end
	local rides, gold, byHour, riders, seenRider = 0, 0, {}, 0, {}
	local rn = type(reset) == "table" and num(reset.ridesN) or nil
	local rat = type(reset) == "table" and num(reset.at) or nil
	for idx, line in ipairs(list) do
		local at, copper, who = tostring(line):match("^(%d+),(%d+),([^,]*)")
		at, copper = num(at), num(copper)
		if at and at >= a and at < b then
			local preReset = false
			if rn ~= nil then preReset = idx <= rn elseif rat ~= nil then preReset = at <= rat end
			local more = goOn and goOn[idx]
			if more then copper = copper - more.cover else rides = rides + 1 end
			if preReset then copper = 0 end
			gold = gold + (copper or 0)
			-- (2.6.0) the riders served: different names among the payments (a line without one counts as nobody new)
			local rk = who and who ~= "" and (W.Key and W.Key(who) or who:lower()) or nil
			if rk and not seenRider[rk] then seenRider[rk] = true riders = riders + 1 end
			if (copper or 0) > 0 then
				local hour = 0
				if type(date) == "function" then
					local ok, h = pcall(date, "%H", at)
					hour = ok and num(h) or 0
				end
				byHour[hour] = (byHour[hour] or 0) + copper
			end
		end
	end
	if not m then
		if scanMemoN >= SCAN_MEMO_MAX then scanMemo, scanMemoN = {}, 0 end
		scanMemoN = scanMemoN + 1
	end
	m = { list = list, sig = sig, goOn = goOn, rides = rides, gold = gold, bestHour = (top(byHour)), riders = riders }
	scanMemo[key] = m
	return m
end

-- The driver's month from the earnings log: rides taken, gold, the best hour (most gold), and
-- the helpers thanked (people with clicks in the shift splits).
local function driverMonth(a, b)
	local d = W.db and W.db.drive
	local l = type(d) == "table" and d.log or nil
	if type(l) ~= "table" or type(l.rides) ~= "table" then return nil end
	local s = scanRides(l.rides, a, b, l.earningsReset)
	if s.rides == 0 then return nil end
	local helpers, seen = 0, {}
	if type(l.cut) == "table" then
		for _, c in ipairs(l.cut) do
			local at = type(c) == "table" and num(c.at)
			if at and at >= a and at < b and type(c.clicks) == "table" then
				for who, n in pairs(c.clicks) do
					if not seen[who] and (num(n) or 0) > 0 then seen[who] = true helpers = helpers + 1 end
				end
			end
		end
	end
	return { rides = s.rides, gold = s.gold, bestHour = s.bestHour, helpers = helpers, riders = s.riders }
end

-- One month's recap (see the header).
function Mod.Month(year, month)
	year, month = num(year), num(month)
	if not (year and month) or month < 1 or month > 12 or type(W.db) ~= "table" then return nil end
	local a, b = monthRange(year, month)
	if not a then return nil end
	local all = type(W.db.rides) == "table" and W.db.rides or {}
	local list = tripsIn(all, a, b)
	local out = { year = year, month = month, key = Mod.Key(year, month), name = MONTHS[month], rides = #list,
		places = 0, saved = 0, flightSaved = 0, spent = 0, about = false, newPlaces = {}, streak = 0, tier = 0 }
	-- what was seen before this month (new places)
	-- with the full 100 kept and no trip kept from before this month, older visits are gone: a place
	-- cannot be called new (a later month still has earlier kept trips to compare with)
	local older = false
	local before = {}
	for _, t in ipairs(all) do
		local at = type(t) == "table" and num(t.at)
		if at and at < a then
			older = true
			if not t.unpaid then before[placeKey(t.dest)] = true end
		end
	end
	local cut = #all >= 100 and not older
	local placeN, driverN, driverName, seenPlace = {}, {}, {}, {}
	local lastDay, run = nil, 0
	local hop
	for _, t in ipairs(list) do
		local pk = placeKey(t.dest)
		placeN[pk] = (placeN[pk] or 0) + 1
		if not seenPlace[pk] then
			seenPlace[pk] = placeName(t.dest)
			out.places = out.places + 1
			if not before[pk] and not cut then out.newPlaces[#out.newPlaces + 1] = seenPlace[pk] end
		end
		local dk = t.driverKey or (t.driver and W.Key and W.Key(t.driver))
		if dk then
			driverN[dk] = (driverN[dk] or 0) + 1
			driverName[dk] = t.driver or driverName[dk]
		end
		local saved = num(t.saved) or 0
		if saved > 0 then
			out.saved = out.saved + saved
			if t.savedHow ~= "own" and t.savedHow ~= "shared" then out.about = true end
		end
		if num(t.flightCost) and num(t.flightExact) == 1 then out.flightSaved = out.flightSaved + num(t.flightCost) end
		out.spent = out.spent + math.max(0, num(t.price) or 0)
		-- the longest hop: from the zone booked in to the destination, by world distance
		local c1, x1, y1 = worldOf(t.fromZone)
		local c2, x2, y2 = worldOf(t.dest)
		if c1 and c2 and c1 == c2 then
			local yards = math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
			if yards > 0 and (not hop or yards > hop.yards) then hop = { from = t.fromZone, to = placeName(t.dest), yards = math.floor(yards + 0.5) } end
		end
		-- the longest run of days in a row
		local day = dayOf(num(t.at))
		if lastDay == day then
		elseif lastDay and day == lastDay + 1 then
			run = run + 1
		else
			run = 1
		end
		lastDay = day
		if run > out.streak then out.streak = run end
	end
	out.longestHop = hop
	local tp = top(placeN)
	out.topPlace = tp and seenPlace[tp] or nil
	local td, tn = top(driverN)
	out.topDriver = td and driverName[td] and (W.Short and W.Short(driverName[td]) or driverName[td]) or nil
	out.topDriverN = tn
	-- the level at the month's end
	local paid = 0
	for _, t in ipairs(all) do
		local at = type(t) == "table" and num(t.at)
		if at and at < b and not t.unpaid then paid = paid + 1 end
	end
	out.tier = type(W.Tier) == "function" and (num(W.Tier(paid)) or 0) or 0
	-- with the full 100 kept, rides before the oldest kept one are gone: the count is a lower bound, so
	-- the level is only known when it is already the top one; otherwise it is hidden (0 shows nothing)
	local topAt = type(W.TIERS) == "table" and W.TIERS[#W.TIERS] and num(W.TIERS[#W.TIERS].at) or nil
	if #all >= 100 and not (topAt and paid >= topAt) then out.tier = 0 end
	-- only the last 100 trips are kept: an older month may be cut short
	local first = all[1]
	out.capped = #all >= 100 and type(first) == "table" and (num(first.at) or 0) > a or false
	out.driver = driverMonth(a, b)
	return out
end

---------------------------------------------------------------------------
-- (3.0.0) Which month's card is due, and which months can be opened (was in UI.Rider.Wrapped)
---------------------------------------------------------------------------

local DUE_DAYS, DUE_RIDES, OPEN_MONTHS = 10, 3, 6

local function today()
	if type(date) ~= "function" then return nil end
	local ok, t = pcall(date, "*t")
	if ok and type(t) == "table" and t.year then return t end
	return nil
end

local function lastMonth(y, m)
	if m <= 1 then return y - 1, 12 end
	return y, m - 1
end

function Mod.Due()
	local t = today()
	if not t or t.day > DUE_DAYS or type(W.db) ~= "table" then return nil end
	local y, m = lastMonth(t.year, t.month)
	local seen = type(W.db.wrapped) == "table" and W.Str(W.db.wrapped.seen) or nil
	if seen and seen >= Mod.Key(y, m) then return nil end
	local r = Mod.Month(y, m)
	if not r or r.rides < DUE_RIDES then return nil end
	return y, m, r
end

function Mod.Months()
	local t = today()
	local out = {}
	if not t then return out end
	local y, m = t.year, t.month
	for _ = 1, OPEN_MONTHS do
		y, m = lastMonth(y, m)
		local r = Mod.Month(y, m)
		if r and (r.rides > 0 or r.driver) then out[#out + 1] = { year = y, month = m, recap = r } end
	end
	return out
end

function Mod.Kept()
	if type(W.db) ~= "table" then return nil end
	if type(W.db.wrapped) ~= "table" then W.db.wrapped = {} end
	if type(W.db.wrapped.shared) ~= "table" then W.db.wrapped.shared = {} end
	return W.db.wrapped
end

function Mod.MarkSeen(year, month)
	local d = Mod.Kept()
	if d then d.seen = Mod.Key(year, month) end
end

---------------------------------------------------------------------------
-- (2.6.0) The weekly recap's numbers: a week runs from Monday 00:00 to the next Monday 00:00, local time
---------------------------------------------------------------------------

-- Local-time bounds of the week holding `at`: its Monday's first second, the next Monday's (both from the calendar, so a
-- clock change inside the week moves nothing)
local function weekRange(at)
	at = num(at)
	if not at or type(date) ~= "function" or type(time) ~= "function" then return nil end
	local ok, t = pcall(date, "*t", at)
	if not ok or type(t) ~= "table" or not num(t.year) then return nil end
	local back = ((num(t.wday) or 2) + 5) % 7 -- Monday 0 .. Sunday 6
	local ok1, a = pcall(time, { year = t.year, month = t.month, day = t.day - back, hour = 0, min = 0, sec = 0 })
	local ok2, b = pcall(time, { year = t.year, month = t.month, day = t.day - back + 7, hour = 0, min = 0, sec = 0 })
	if not (ok1 and ok2 and num(a) and num(b)) then return nil end
	return a, b
end
Mod.WeekRange = weekRange

-- "2026-11-30": the date of the week's Monday
function Mod.WeekKey(at)
	local a = weekRange(at)
	if not a then return nil end
	local ok, k = pcall(date, "%Y-%m-%d", a)
	return ok and type(k) == "string" and k or nil
end

-- One week's recap (see the header). Reads only what Wuber already keeps: the trips, the medals' earn times and the
-- earnings log.
function Mod.Week(at)
	if type(W.db) ~= "table" then return nil end
	local a, b = weekRange(at)
	if not a then return nil end
	local list = tripsIn(type(W.db.rides) == "table" and W.db.rides or {}, a, b)
	local out = { key = Mod.WeekKey(a), from = a, to = b, rides = #list, saved = 0, about = false, medals = {}, summons = 0, riders = 0, gold = 0 }
	local driverN, driverName = {}, {}
	for _, t in ipairs(list) do
		local saved = num(t.saved) or 0
		if saved > 0 then
			out.saved = out.saved + saved
			if t.savedHow ~= "own" and t.savedHow ~= "shared" then out.about = true end
		end
		local dk = t.driverKey or (t.driver and W.Key and W.Key(t.driver))
		if dk then
			driverN[dk] = (driverN[dk] or 0) + 1
			driverName[dk] = t.driver or driverName[dk]
		end
	end
	local td, tn = top(driverN)
	out.topDriver = td and driverName[td] and (W.Short and W.Short(driverName[td]) or driverName[td]) or nil
	out.topDriverN = tn
	-- the medals earned that week (W.db.milestones[id] = when; 0 = caught up with unknown date, ignored), oldest first
	local got = {}
	if type(W.db.milestones) == "table" then
		for id, stamp in pairs(W.db.milestones) do
			stamp = num(stamp)
			if stamp and stamp > 0 and stamp >= a and stamp < b then got[#got + 1] = { id = id, at = stamp } end
		end
	end
	table.sort(got, function(x, y)
		if x.at ~= y.at then return x.at < y.at end
		return tostring(x.id) < tostring(y.id)
	end)
	for _, g in ipairs(got) do
		local info = type(W.MilestoneInfo) == "function" and W.MilestoneInfo(g.id) or nil
		if type(info) == "table" and type(info.name) == "string" then out.medals[#out.medals + 1] = info.name end
	end
	local dr = driverMonth(a, b)
	if dr then out.summons, out.riders, out.gold = dr.rides, dr.riders, dr.gold end
	out.empty = out.rides == 0 and #out.medals == 0 and out.summons == 0
	return out
end
