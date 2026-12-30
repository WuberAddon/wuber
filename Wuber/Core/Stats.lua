-- Module: Core.Stats
-- Purpose: trips, lifetime totals, W.Stats, rider tiers and milestones (data only).
-- API: W.DayInfo, W.PlaceKey, W.RebuildTotals, W.AddTrip, W.Stats, W.TIERS, W.Tier, W.TierName,
--   W.TierProgress, W.RiderLabel, W.RANKS, W.RankOf, W.TOP_RANK_RUNG, W.IsTopRank, W.MILESTONES, W.ListMedals, W.MilestoneInfo, W.CheckMilestones,
--   W.PlaceFamily, W.AddClick, W.ClickTotal, W.RodeWith
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: listens (none); fires MILESTONE
-- Standalone: no
-- Test: tests/core/stats_test.lua
-- From: Core.lua 275-529 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("Core.Stats", {})

---------------------------------------------------------------------------
-- Trips, lifetime totals, stats, rider levels and milestones (data only; UI draws them)
---------------------------------------------------------------------------
-- W.db.rides keeps the last 100 trips; W.db.totals keeps lifetime counts so levels and
-- milestones survive the cap:
--   { rides, spent, saved, savedValue, places = { [placeKey] = true }, placeCount,
--     drivers = { [driverKey] = { name, n } }, firstAt, lastAt, lastDay, streak,
--     nightOwl, weekend, satDay, bestStreak (2.6.0: the longest run of days in a row) }
-- W.db.clicker = { all = every portal click made }: a missing table reads as 0 clicks; saved data of 2.6.0 without `all` starts at its `n`.

-- A local calendar day number, the hour and the weekday (1 Sunday .. 7 Saturday) of a
-- time() value. Without date(): UTC days, no hour or weekday.
local function dayInfo(at)
	at = tonumber(at)
	if not at then return nil end
	if type(date) == "function" then
		local ok, t = pcall(date, "*t", at)
		if ok and type(t) == "table" and t.year then
			local noon
			if type(time) == "function" then
				local ok2, v = pcall(time, { year = t.year, month = t.month, day = t.day, hour = 12 })
				if ok2 and type(v) == "number" then noon = v end
			end
			return math.floor((noon or at) / 86400), t.hour, t.wday
		end
	end
	return math.floor(at / 86400), nil, nil
end
W.DayInfo = dayInfo

local function placeKey(dest)
	dest = tostring(dest or "")
	if W.ExactPlace then
		local p = W.ExactPlace(dest)
		if p then dest = p.name end
	end
	if W.NormPlace then return W.NormPlace(dest) end
	return dest:lower()
end
W.PlaceKey = placeKey

local function newTotals()
	return { paidOnly = true, rides = 0, spent = 0, saved = 0, savedValue = 0, places = {}, placeCount = 0, drivers = {} }
end

-- Adds one trip to the lifetime totals.
local function countTrip(t, trip)
	if type(trip) ~= "table" then return end
	-- a ride ended without paying (End ride, or ended by itself) counts for nothing: no ride,
	-- place, level, milestone or time saved
	if trip.unpaid then return end
	t.rides = t.rides + 1
	t.spent = t.spent + math.max(0, tonumber(trip.price) or 0)
	t.saved = t.saved + math.max(0, tonumber(trip.saved) or 0)
	t.savedValue = t.savedValue + math.max(0, tonumber(trip.savedValue) or 0)
	-- the flight costs a summon spared: only what a flight master showed (exact); a cost
	-- from before that rule is left out (review 2.2 #10: never a number we can't back)
	local fc = tonumber(trip.flightCost)
	if fc and fc > 0 and tonumber(trip.flightExact) == 1 then
		t.flightSaved = (t.flightSaved or 0) + fc
		t.flightRides = (t.flightRides or 0) + 1
	end
	local pk = placeKey(trip.dest)
	if pk ~= "" and not t.places[pk] then
		t.places[pk] = true
		t.placeCount = t.placeCount + 1
	end
	local dk = trip.driverKey or (W.Key and W.Key(trip.driver))
	if dk then
		local e = t.drivers[dk] or { name = trip.driver, n = 0 }
		e.n = e.n + 1
		e.name = trip.driver or e.name
		t.drivers[dk] = e
	end
	local at = tonumber(trip.at)
	if at then
		if not t.firstAt or at < t.firstAt then t.firstAt = at end
		if not t.lastAt or at > t.lastAt then t.lastAt = at end
		local day, hour, wday = dayInfo(at)
		if hour and hour < 5 then t.nightOwl = true end
		if wday == 7 then t.satDay = day end
		if wday == 1 and t.satDay == day - 1 then t.weekend = true end
		if t.lastDay == day then
			-- same day: the streak stands
		elseif t.lastDay == day - 1 then
			t.streak = (t.streak or 0) + 1
			t.lastDay = day
		elseif not t.lastDay or day > t.lastDay then
			t.streak = 1
			t.lastDay = day
		end
		-- (2.6.0) the longest run so far, for the streak milestones (the current one may have ended)
		if (t.streak or 0) > (t.bestStreak or 0) then t.bestStreak = t.streak end
	end
	if trip.wuberHour then t.wuberHour = true end
end

-- (2.6.0) A place's family: "city", "town" or "dungeon" (W.PLACES kind), or nil (a whole zone, or a place
-- Wuber does not know). Read from the place table only: no client call.
function W.PlaceFamily(dest)
	if not W.ExactPlace then return nil end
	local ok, p = pcall(W.ExactPlace, tostring(dest or ""))
	local kind = ok and type(p) == "table" and p.kind or nil
	if kind == "city" or kind == "town" or kind == "dungeon" then return kind end
	return nil
end

-- (2.6.0) Saved totals from before 2.6.0 load unchanged: what the new milestones need is read from them, never
-- written back. The families of the places ridden to (from totals.places, every place ever, kept past the 100
-- trips), worked out again only when the count of places changes.
local famMemo = { count = -1, places = nil, fams = {} }
local function familiesOf(t)
	if famMemo.places == t.places and famMemo.count == t.placeCount then return famMemo.fams end
	local fams = {}
	for key in pairs(t.places) do
		local fam = W.PlaceFamily(key)
		if fam then fams[fam] = true end
	end
	famMemo.places, famMemo.count, famMemo.fams = t.places, t.placeCount, fams
	return fams
end

-- The longest run of days in a row the saved trips show (the last 100), for totals saved before 2.6.0 kept no
-- bestStreak. Worked out again only when the trip list changes.
local runMemo = { n = -1, last = nil, best = 0 }
local function bestFromTrips()
	local list = W.db and W.db.rides
	if type(list) ~= "table" then return 0 end
	local lastTrip = list[#list]
	if runMemo.n == #list and runMemo.last == lastTrip then return runMemo.best end
	local scratch = { rides = 0, spent = 0, saved = 0, savedValue = 0, places = {}, placeCount = 0, drivers = {} }
	for _, trip in ipairs(list) do pcall(countTrip, scratch, trip) end
	runMemo.n, runMemo.last, runMemo.best = #list, lastTrip, scratch.bestStreak or 0
	return runMemo.best
end

-- Builds W.db.totals again from the saved trips (first load after the update).
function W.RebuildTotals()
	local db = W.db or W.InitDB()
	local t = newTotals()
	for _, trip in ipairs(db.rides) do countTrip(t, trip) end
	db.totals = t
	return t
end

local function totals()
	local db = W.db or W.InitDB()
	if type(db.totals) ~= "table" then return W.RebuildTotals() end
	return db.totals
end

-- (2.6.2) How many paid rides the rider has taken with this driver (key = W.Key(name)), or 0.
function W.RodeWith(key)
	if not key then return 0 end
	local drivers = totals().drivers
	if type(drivers) ~= "table" then return 0 end
	local e = drivers[key]
	if type(e) ~= "table" then return 0 end
	local n = tonumber(e.n) or 0
	if n < 1 then return 0 end
	return math.floor(n)
end

-- Saves a finished trip: { at = time(), driver, driverKey, dest, price, stars, saved
-- (seconds of flying saved, or nil), savedValue (copper, at the rate then), fromZone,
-- service }. Keeps the last 100 trips; the lifetime totals count every one.
function W.AddTrip(trip)
	local list = (W.db or W.InitDB()).rides
	local t = totals() -- built (from the trips so far) before this one is added: counted once
	-- totals saved before 2.6.0 kept no bestStreak: take it from the saved trips first, or this trip's streak replaces it
	if t.bestStreak == nil then t.bestStreak = math.max(tonumber(t.streak) or 0, bestFromTrips()) end
	trip.ruleset = trip.ruleset or W.Ruleset() -- whose drivers it may suggest later (W.SeenHere); stats count all
	if not trip.ruleset then trip.heardOn = W.ServerId() end
	list[#list + 1] = trip
	while #list > 100 do table.remove(list, 1) end
	countTrip(t, trip)
end

-- (3.0.0) A trip kept as unpaid is paid after all: it counts from now on, once. Whether it did.
function W.CountLateTrip(trip)
	if type(trip) ~= "table" or not trip.unpaid then return false end
	local t = totals() -- (built, if need be, while this trip still counts for nothing)
	if t.bestStreak == nil then t.bestStreak = math.max(tonumber(t.streak) or 0, bestFromTrips()) end -- (as W.AddTrip)
	trip.unpaid, runMemo.n = nil, -1
	countTrip(t, trip)
	return true
end

-- The rider's stats: { rides, places (distinct destinations), spent (copper), saved
-- (seconds), savedValue (copper), favouriteDriver (name), favouriteKey, favouriteCount,
-- firstAt, lastAt, streakDays (days in a row with a ride, up to today or yesterday),
-- nightOwl, weekend (booleans) }.
function W.Stats()
	local t = totals()
	local favKey, fav
	for k, e in pairs(t.drivers) do
		if not fav or e.n > fav.n or (e.n == fav.n and tostring(k) < tostring(favKey)) then favKey, fav = k, e end
	end
	local streak = 0
	if t.lastDay and type(time) == "function" then
		local ok, nowT = pcall(time)
		local today = ok and dayInfo(nowT)
		if today and today - t.lastDay <= 1 then streak = t.streak or 0 end
	end
	local best = math.max(tonumber(t.bestStreak) or 0, tonumber(t.streak) or 0)
	if not t.bestStreak then best = math.max(best, bestFromTrips()) end
	local fams = familiesOf(t)
	return {
		rides = t.rides, places = t.placeCount, spent = t.spent, saved = t.saved,
		savedValue = t.savedValue, favouriteDriver = fav and fav.name or nil, favouriteKey = favKey,
		favouriteCount = fav and fav.n or 0, firstAt = t.firstAt, lastAt = t.lastAt,
		streakDays = streak, nightOwl = t.nightOwl == true, weekend = t.weekend == true,
		flightSaved = t.flightSaved or 0, flightRides = t.flightRides or 0, flightAbout = false,
		-- (2.6.0) the longest run of days in a row, the place families ridden to, portal clicks
		bestStreak = best, city = fams.city == true, town = fams.town == true, dungeon = fams.dungeon == true,
		clicks = W.ClickTotal(),
		wuberHour = t.wuberHour == true,
	}
end

local function clickNum(v)
	return math.max(0, math.floor(tonumber(v) or 0))
end

-- (2.6.4) Every portal click this character has made (account-wide); old saved data without `all` reads `n`.
function W.ClickTotal()
	local c = W.db and W.db.clicker
	if type(c) ~= "table" then return 0 end
	local n = clickNum(c.n)
	if c.all == nil then return n end
	return math.max(n, clickNum(c.all))
end

-- One more portal click this character really made (UI.Clickers), and the medals for them.
function W.AddClick()
	local db = W.db or W.InitDB()
	local all = W.ClickTotal() + 1
	if type(db.clicker) ~= "table" then db.clicker = {} end
	db.clicker.all = all
	if W.CheckMilestones then W.Safe("milestones", W.CheckMilestones) end
	return all
end

-- Rider levels: Bronze from 3 rides, Silver from 10, Gold from 25.
W.TIERS = W.LWords(function() return { { name = W.L["Bronze"], at = 3 }, { name = W.L["Silver"], at = 10 }, { name = W.L["Gold"], at = 25 } } end)

-- The rider's level 0..3 (0: none yet), from `rides` or the lifetime total.
function W.Tier(rides)
	rides = tonumber(rides) or totals().rides
	local tier = 0
	for i, t in ipairs(W.TIERS) do
		if rides >= t.at then tier = i end
	end
	return tier
end

-- "Bronze", "Silver", "Gold"; "New rider" for 0.
function W.TierName(t)
	t = tonumber(t) or 0
	local e = W.TIERS[t]
	return e and e.name or W.L["New rider"]
end

-- For the level bar: tier, rides, rides where this level began, rides for the next (nil at Gold).
function W.TierProgress()
	local rides = totals().rides
	local tier = W.Tier(rides)
	local from = tier > 0 and W.TIERS[tier].at or 0
	local nextT = W.TIERS[tier + 1]
	return tier, rides, from, nextT and nextT.at or nil
end

-- What a driver sees about a rider: "Gold rider · 31 rides", "3 rides", or "" (round-one
-- riders send neither).
function W.RiderLabel(tier, rides)
	tier, rides = tonumber(tier) or 0, tonumber(rides)
	local parts = {}
	if tier >= 1 and tier <= 3 then parts[#parts + 1] = W.Lf("%s rider", W.TierName(tier)) end
	if rides and rides > 0 then parts[#parts + 1] = W.Plural(rides, "%s ride", "%s rides") end
	return table.concat(parts, " \194\183 ")
end

-- 2.8.1 BALLER MODE Silver Badge: earned on the rider's first completed BALLER ride.
function W.HasBallerBadge()
	local db = W.db
	return type(db) == "table" and db.ballerBadge ~= nil and db.ballerBadge ~= false
end

function W.AwardBallerBadge()
	local db = W.db or W.InitDB()
	local first = not (db.ballerBadge ~= nil and db.ballerBadge ~= false)
	if first then
		local stamp = 1
		if type(time) == "function" then
			local ok, v = pcall(time)
			if ok and type(v) == "number" and v > 0 then stamp = v end
		end
		db.ballerBadge = stamp
	end
	db.ballerRides = (tonumber(db.ballerRides) or 0) + 1
	W.Fire("BALLER_BADGE", first)
	return first
end

-- (2.8.2) The Gold Aviator Shades last W.BALLER_SHADES_SECS (3 days of real time) after a paid BALLER ride. The end is
-- saved account-wide (W.db.ballerShadesUntil, a time() value), so it survives /reload and logging out, and every
-- character on the account wears them until then. W.BallerShadesLeft(): whole seconds left, or nil (none, or over).
local function wallNow()
	if type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then return v end
	end
	return nil
end
W.WallNow = wallNow

function W.BallerShadesLeft()
	local db = W.db
	local untilAt = type(db) == "table" and tonumber(db.ballerShadesUntil) or nil
	local t = wallNow()
	if not untilAt or not t then return nil end
	local left = math.floor(untilAt - t)
	if left <= 0 then return nil end
	return left
end

-- "2 days 14 hours", "5 hours 20 minutes", "12 minutes" (the language's own words and plurals)
function W.ShadesLeftWords(sec)
	sec = math.max(0, math.floor(tonumber(sec) or 0))
	local d, h, m = math.floor(sec / 86400), math.floor((sec % 86400) / 3600), math.floor((sec % 3600) / 60)
	if d > 0 then
		local s = W.Plural(d, "%s day", "%s days") -- Tooltip words (the Silver Badge's tip)
		if h > 0 then s = s .. " " .. W.Plural(h, "%s hour", "%s hours") end -- Tooltip words
		return s
	end
	if h > 0 then
		local s = W.Plural(h, "%s hour", "%s hours") -- Tooltip words
		if m > 0 then s = s .. " " .. W.Plural(m, "%s minute", "%s minutes") end -- Tooltip words
		return s
	end
	return W.Plural(math.max(1, m), "%s minute", "%s minutes") -- Tooltip words
end

-- "Gold Aviator Shades: 2 days 14 hours left", or nil when the shades are over (or never earned).
function W.BallerShadesLine()
	local left = W.BallerShadesLeft()
	if not left then return nil end
	return W.Lf("Gold Aviator Shades: %s left", W.ShadesLeftWords(left))
end

-- Driver ranks (from verified summons): rung 1..16, title, nextAt (nil on the top rung).
-- (2.9.2) Eleven new tiers (rungs 6..16, 2,000..99,999) above Has The Knowledge; gold starts at rung 9 (5,000, Knows a Shortcut).
-- Stays within beacon field 22's 1..99999 cap; >= 99999 stays on rung 16 (Literally Uber) with nextAt = nil.
W.TOP_RANK_RUNG = 9
W.RANKS = W.LWords(function() return {
	{ at = 0, title = "Learner", label = W.L["Learner"] },
	{ at = 10, title = "Cabbie", label = W.L["Cabbie"] },
	{ at = 50, title = "Black Cab", label = W.L["Black Cab"] },
	{ at = 250, title = "Chauffeur", label = W.L["Chauffeur"] },
	{ at = 1000, title = "Has The Knowledge", label = W.L["Has The Knowledge"] },
	{ at = 2000, title = "Been Busy, Mate?", label = W.L["Been Busy, Mate?"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 3000, title = "2 Mins Away", label = W.L["2 Mins Away"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 4000, title = "Free Mints", label = W.L["Free Mints"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 5000, title = "Knows a Shortcut", label = W.L["Knows a Shortcut"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 10000, title = "Card Machine's Broken", label = W.L["Card Machine's Broken"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 20000, title = "High Mileage", label = W.L["High Mileage"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 30000, title = "Epic Wuber Driver", label = W.L["Epic Wuber Driver"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 40000, title = "The Dispatcher", label = W.L["The Dispatcher"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 50000, title = "Lord of the Rift", label = W.L["Lord of the Rift"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 75000, title = "Cosmic Cabbie", label = W.L["Cosmic Cabbie"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	{ at = 99999, title = "Literally Uber", label = W.L["Literally Uber"] }, -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
} end)

function W.RankOf(count)
	if type(count) ~= "number" or count ~= count or count < 0 then return nil end
	local rung = 1
	for i = 2, #W.RANKS do
		if count >= W.RANKS[i].at then rung = i end
	end
	local nxt = W.RANKS[rung + 1]
	return rung, W.RANKS[rung].title, nxt and nxt.at or nil
end

function W.IsTopRank(count)
	local rung = W.RankOf(count)
	return rung ~= nil and rung >= W.TOP_RANK_RUNG
end

-- Milestones: id, name, desc (how to earn it), icon (a Media file name: its white glyph, drawn on the round
-- tile of its family, UI.MilestoneTile), test(stats), group (2.6.0, the Trophy shelf's: "rides", "places", "time"
-- or "extras").
local function M(id, name, desc, icon, test, group, quiet)
	return { id = id, name = name, desc = desc, icon = icon, test = test, group = group, quiet = quiet }
end
local MEDALS = W.LWords(function() return {
	M("first", W.L["First Ride"], W.L["Take your first ride."], "ms_car", function(s) return s.rides >= 1 end, "rides"),
	M("rides5", W.L["5 Rides"], W.L["Take 5 rides."], "ms_5", function(s) return s.rides >= 5 end, "rides"),
	M("rides10", W.L["10 Rides"], W.L["Take 10 rides."], "ms_10", function(s) return s.rides >= 10 end, "rides"),
	M("rides25", W.L["25 Rides"], W.L["Take 25 rides."], "ms_25", function(s) return s.rides >= 25 end, "rides"),
	M("rides50", W.L["50 Rides"], W.L["Take 50 rides."], "ms_50", function(s) return s.rides >= 50 end, "rides"),
	M("rides100", W.L["100 Rides"], W.L["Take 100 rides."], "ms_100", function(s) return s.rides >= 100 end, "rides"),
	M("explorer", W.L["Explorer"], W.L["Ride to 5 different places."], "ms_pin", function(s) return s.places >= 5 end, "places"),
	M("globetrotter", W.L["Globetrotter"], W.L["Ride to 10 different places."], "ms_pin", function(s) return s.places >= 10 end, "places"),
	M("worldwalker", W.L["World Walker"], W.L["Ride to 20 different places."], "ms_pin", function(s) return s.places >= 20 end, "places"),
	M("hoursaver", W.L["Hour Saver"], W.L["Save an hour of flying in total."], "ms_hourglass", function(s) return s.saved >= 3600 end, "time"),
	M("daysaver", W.L["Day Saver"], W.L["Save a whole day of flying in total."], "ms_clock", function(s) return s.saved >= 86400 end, "time"),
	M("loyal", W.L["Loyal"], W.L["Take 5 rides with the same driver."], "ms_heart", function(s) return s.favouriteCount >= 5 end, "extras"),
	M("nightowl", W.L["Night Owl"], W.L["Take a ride between midnight and 5 am."], "ms_moon", function(s) return s.nightOwl end, "extras"),
	M("weekend", W.L["Weekend Warrior"], W.L["Ride on a Saturday and the Sunday after it."], "ms_calendar", function(s) return s.weekend end, "extras"),
	-- (2.6.0) ride streaks (local days, the longest run so far), the first ride to each family of place, and portal
	-- clicks (W.AddClick; 3.0.0: every one of them counts)
	M("streak3", W.L["Three in a Row"], W.L["Ride on 3 days in a row."], "ms_flame", function(s) return (s.bestStreak or 0) >= 3 end, "extras"),
	M("streak7", W.L["Week Streak"], W.L["Ride on 7 days in a row."], "ms_flame", function(s) return (s.bestStreak or 0) >= 7 end, "extras"),
	M("city", W.L["First City"], W.L["Take your first ride to a capital city."], "ms_pin", function(s) return s.city == true end, "places"),
	M("town", W.L["First Town"], W.L["Take your first ride to a town."], "ms_pin", function(s) return s.town == true end, "places"),
	M("dungeon", W.L["First Dungeon"], W.L["Take your first ride to a dungeon or raid."], "ms_pin", function(s) return s.dungeon == true end, "places"),
	M("click1", W.L["First Click"], W.L["Click a summoning portal."], "ms_portal", function(s) return (s.clicks or 0) >= 1 end, "extras"),
	M("click10", W.L["10 Clicks"], W.L["Click 10 summoning portals."], "ms_portal", function(s) return (s.clicks or 0) >= 10 end, "extras"),
	M("click50", W.L["50 Clicks"], W.L["Click 50 summoning portals."], "ms_portal", function(s) return (s.clicks or 0) >= 50 end, "extras"),
	M("firstfare", W.L["First Fare"], W.L["Complete your first paid summon."], "coin", function(s) return s.drive and s.drive.paidRides >= 1 end, "driving", true),
	M("firstshift", W.L["First Shift"], W.L["Finish a paid summon during a shift."], "summon", function(s) return s.drive and s.drive.hasShift end, "driving"),
	M("fiveshift", W.L["Five in a Shift"], W.L["Complete 5 paid summons in one shift."], "ms_5", function(s) return s.drive and s.drive.maxShift >= 5 end, "driving"),
	M("firsttip", W.L["First Tip"], W.L["Receive your first tip from a rider."], "heart", function(s) return s.drive and s.drive.hasTip end, "driving"),
	M("fivestars", W.L["First Five Stars"], W.L["Earn your first 5-star rider rating."], "trophy", function(s) return s.drive and s.drive.fiveStars end, "driving"),
	M("tenriders", W.L["Ten Riders"], W.L["Summon 10 different paying riders."], "ms_10", function(s) return s.drive and s.drive.riders >= 10 end, "driving"),
	M("nightshift", W.L["Night Shift"], W.L["Complete a paid summon between midnight and 5 am server time."], "ms_moon", function(s) return s.drive and s.drive.nightShift end, "driving"),
	M("farpost", W.L["Far Post"], W.L["Complete a paid summon outside the capital cities."], "ms_pin", function(s) return s.drive and s.drive.farPost end, "driving"),
	M("pathfinder", W.L["Pathfinder"], W.L["Complete paid summons at 5 different places."], "ride", function(s) return s.drive and s.drive.places >= 5 end, "driving"),
	M("rushhour", W.L["Rush Hour"], W.L["Complete 3 paid summons within 20 minutes."], "ms_clock", function(s) return s.drive and s.drive.rushHour end, "driving"),
	-- (2.9.0) GLOW UP (Drive.Glow): the first time a rider's tip lit this character, and the first SUPERNOVA
	M("firstlight", W.L["First Light"], W.L["Have a rider's tip light you up."], "ms_flame", function(s) return s.drive and (s.drive.glowTop or 0) >= 1 end, "driving"), -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	M("supernova", W.L["Supernova"], W.L["Reach SUPERNOVA."], "trophy", function(s) return s.drive and (s.drive.glowTop or 0) >= #W.GLOW.TIERS end, "driving"), -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	-- (2.9.1) WUBER HOUR: driving & riding medals
	M("wuberhour_rider", W.L["WUBER HOUR Rider"], W.L["Take a ride during WUBER HOUR."], "ms_wuberhour_ride", function(s) return s.wuberHour == true end, "extras"), -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
	M("wuberhour_driver", W.L["WUBER HOUR Driver"], W.L["Complete a summon during WUBER HOUR while opted in."], "ms_wuberhour_drive", function(s) return s.drive and s.drive.wuberHour == true end, "driving"), -- the shelf draws it as a row that wraps (Shelf.lua T.ParaFit)
} end)
-- The medals this player sees in the lists and counts. (3.0.0) A rider's Wuber asks for no stars any more, so the medal for them is
-- shown only to who has it. The stars of a rider with an older Wuber still earn it.
local function listMedals(list)
	local had = type(W.db) == "table" and type(W.db.milestones) == "table" and W.db.milestones.fivestars
	for i = #list, 1, -1 do list[i] = nil end
	for _, m in ipairs(MEDALS) do
		if m.id ~= "fivestars" or had then list[#list + 1] = m end
	end
	return list
end
W.MILESTONES = W.LWords(listMedals)
function W.ListMedals() listMedals(W.MILESTONES) end -- (W.InitDB: now it is known what this player has)

-- Name, how to earn and icon for any milestone id, including level-ups "tier1".."tier3".
function W.MilestoneInfo(id)
	for _, m in ipairs(MEDALS) do
		if m.id == id then return m end
	end
	local n = type(id) == "string" and tonumber(id:match("^tier(%d)$"))
	if n and W.TIERS[n] then
		return { id = id, name = W.Lf("%s rider", W.TIERS[n].name), icon = ({ "tier_bronze", "tier_silver", "tier_gold" })[n] or "badge",
			desc = W.Lf("Take %s rides.", W.TIERS[n].at) }
	end
	return nil
end

-- (3.0.0) What the driving medals ask (Drive.Log, DR.MedalStats). The rides of the log are read only while one of the medals that ask them is
-- still to be earned: it is up to 10,000 lines, at every payment.
local NOT_IN_RIDES = { fivestars = true, firstlight = true, supernova = true, wuberhour_driver = true }
local function driveFacts(db)
	local DR = W.Drive
	if not W.loggedIn or type(DR) ~= "table" or type(DR.MedalStats) ~= "function" then return nil end
	local all = true
	for _, m in ipairs(MEDALS) do
		if m.group == "driving" and not NOT_IN_RIDES[m.id] and not db.milestones[m.id] then all = false break end
	end
	return DR.MedalStats(all)
end

-- Marks newly earned milestones (W.db.milestones[id] = time()) and a new level
-- ("tier<n>"). Fires ONE "MILESTONE" event per call: (mainId, ids) - mainId is the level-up
-- if there is one, else the first milestone; ids lists every new one. silent: mark only,
-- no event, stamped 0 (date unknown: the first load backfill). Returns the list of new ids.
function W.CheckMilestones(silent)
	local db = W.db or W.InitDB()
	if not silent and W.loggedIn and db.driveMedalsFor ~= "2.6.4" and type(W.Drive) == "table" and type(W.Drive.MedalStats) == "function" then
		db.driveMedalsFor = "2.6.4"
		local okM, dm = pcall(W.Drive.MedalStats)
		if okM and type(dm) == "table" then
			local ds = { drive = dm }
			for _, m in ipairs(MEDALS) do
				if m.group == "driving" and not db.milestones[m.id] then
					local ok, earned = pcall(m.test, ds)
					if ok and earned then db.milestones[m.id] = 0 end
				end
			end
		end
	end
	-- (2.9.0) the GLOW UP medals the same way: what this character had reached before is marked without a pop-up (only
	-- these two rows: every other medal keeps its moment)
	if not silent and W.loggedIn and db.glowMedalsFor ~= W.GLOW.VER and type(W.Drive) == "table" and type(W.Drive.MedalStats) == "function" then
		db.glowMedalsFor = W.GLOW.VER
		local okM, dm = pcall(W.Drive.MedalStats)
		local top = okM and type(dm) == "table" and tonumber(dm.glowTop) or 0
		if top >= 1 and not db.milestones.firstlight then db.milestones.firstlight = 0 end
		if top >= #W.GLOW.TIERS and not db.milestones.supernova then db.milestones.supernova = 0 end
	end
	local s = W.Stats()
	s.drive = driveFacts(db)
	local stamp = 0
	if not silent and type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then stamp = v end
	end
	local new, announce, main = {}, {}, nil
	for _, m in ipairs(MEDALS) do
		if not db.milestones[m.id] then
			local ok, earned = pcall(m.test, s)
			if ok and earned then
				db.milestones[m.id] = stamp
				new[#new + 1] = m.id
				if not m.quiet then announce[#announce + 1] = m.id end
			end
		end
	end
	if #new > 0 then W.ListMedals() end
	local tier, seen = W.Tier(s.rides), tonumber(db.tierSeen) or 0
	if tier > seen then
		for n = seen + 1, tier do
			local id = "tier" .. n
			if not db.milestones[id] then
				db.milestones[id] = stamp
				table.insert(new, 1, id)
				table.insert(announce, 1, id)
			end
		end
		main = "tier" .. tier
		db.tierSeen = tier
	end
	if (main or #announce > 0) and not silent then W.Fire("MILESTONE", main or announce[1], announce) end
	return new
end
