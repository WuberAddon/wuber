-- Module: UI.Wrapped.Data
-- Purpose: Year-in-review ("Wuber Wrapped") numbers and card list (read-only on W.db, no player names exposed).
-- API: Mod.Build, Mod.BuildNow, Mod.Forget, Mod.GameToday, Mod.WINDOW, Mod.IsWindow, Mod.FunTitle, Mod.FormatDuration, Mod.YEAR
-- Internals: yearRange, dayOf, formatDay, formatGold, bestStreakFromDays, calcRider, calcDriver, calcEats, buildCards
-- Uses: (none: Core via W)
-- Later: Core.Wrapped, Drive.Rank
-- Events: listens (none); fires (none)
-- Standalone: yes
-- Test: tests/ui/wrapped_data_test.lua
-- From: new in Wuber 2.8.2
--
-- Read-only on W.db: never mutates saved data, never sends anything, and never puts another
-- player's name into any returned field or card text (only counts such as topDriverCount and
-- uniqueRiders).

local _, W = ...
local Mod = W.Module("UI.Wrapped.Data", {})

Mod.YEAR = 2026

local function num(v)
	local n = type(v) == "number" and v or tonumber(v)
	if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
	return n
end

local function int(v)
	local n = num(v)
	if not n then return 0 end
	return math.floor(n)
end

local function plural(n, one, many)
	n = int(n)
	if n == 1 then return W.Lf(one, n) end
	return W.Lf(many, n)
end

-- Local-time bounds of a calendar year: [a, b).
local function yearRange(year)
	if type(time) ~= "function" then return nil, nil end
	local ok1, a = pcall(time, { year = year, month = 1, day = 1, hour = 0, min = 0, sec = 0 })
	local ok2, b = pcall(time, { year = year + 1, month = 1, day = 1, hour = 0, min = 0, sec = 0 })
	if not (ok1 and ok2 and num(a) and num(b)) then return nil, nil end
	return a, b
end

-- Today's date as the game shows it: the realm's calendar (C_DateAndTime.GetCurrentCalendarTime), else the server's
-- clock (GetServerTime) read as a date, else the PC's clock. Returns year, month, day or nil.
local function gameToday()
	local cdt = rawget(_G, "C_DateAndTime")
	if type(cdt) == "table" and type(cdt.GetCurrentCalendarTime) == "function" then
		local ok, t = pcall(cdt.GetCurrentCalendarTime)
		if ok and type(t) == "table" and num(t.year) and num(t.month) and num(t.monthDay) then
			return int(t.year), int(t.month), int(t.monthDay)
		end
	end
	if type(date) ~= "function" then return nil end
	local ts
	local gst = rawget(_G, "GetServerTime")
	if type(gst) == "function" then
		local ok, v = pcall(gst)
		if ok then ts = num(v) end
	end
	if not ts and type(time) == "function" then
		local ok, v = pcall(time)
		if ok then ts = num(v) end
	end
	if not ts then return nil end
	local ok, t = pcall(date, "*t", ts)
	if not (ok and type(t) == "table" and t.year) then return nil end
	return int(t.year), int(t.month), int(t.day)
end
Mod.GameToday = gameToday

-- The pop-up's dates, inclusive: 20 Dec 2026 to 15 Jan 2027 (the game's calendar day).
Mod.WINDOW = { from = 20261220, to = 20270115 }

-- True from 20 Dec 2026 through 15 Jan 2027. With nowTs: that moment's local date (tests); without: the game's date.
function Mod.IsWindow(nowTs)
	local y, m, d
	local ts = num(nowTs)
	if ts then
		if type(date) ~= "function" then return false end
		local ok, t = pcall(date, "*t", ts)
		if not (ok and type(t) == "table" and t.year) then return false end
		y, m, d = int(t.year), int(t.month), int(t.day)
	else
		y, m, d = gameToday()
	end
	if not (y and m and d) then return false end
	local stamp = y * 10000 + m * 100 + d
	return stamp >= Mod.WINDOW.from and stamp <= Mod.WINDOW.to
end

-- Local calendar day index for an epoch timestamp.
local function dayOf(at)
	if type(W.DayInfo) == "function" then
		local ok, d = pcall(W.DayInfo, at)
		if ok and num(d) then return math.floor(d) end
	end
	if type(date) == "function" and type(time) == "function" then
		local ok, t = pcall(date, "*t", at)
		if ok and type(t) == "table" and t.year then
			local ok2, noon = pcall(time, { year = t.year, month = t.month, day = t.day, hour = 12 })
			if ok2 and num(noon) then return math.floor(noon / 86400) end
		end
	end
	return math.floor(at / 86400)
end

local function formatDay(at)
	if not num(at) or type(date) ~= "function" then return nil end
	local ok, label = pcall(date, "%d %b", at)
	if ok and type(label) == "string" and label ~= "" then
		return label:gsub("^0", "")
	end
	return nil
end

-- Safe money formatter: never returns the word "free" for 0 copper.
local function formatGold(copper)
	local c = math.floor((num(copper) or 0) + 0.5)
	if c <= 0 then return "0g" end
	local g = math.floor(c / 10000)
	local s = math.floor((c % 10000) / 100)
	local r = c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. "g" end
	if s > 0 then parts[#parts + 1] = s .. "s" end
	if r > 0 then parts[#parts + 1] = r .. "c" end
	if #parts == 0 then return "0g" end
	return table.concat(parts, " ")
end

-- Human-readable duration (seconds -> "45s", "12m", "1h 25m", "2d 3h").
function Mod.FormatDuration(secs)
	local s = math.max(0, math.floor((num(secs) or 0) + 0.5))
	if s == 0 then return "0m" end
	if s < 60 then return s .. "s" end
	if s < 3600 then
		return math.floor(s / 60) .. "m"
	end
	if s < 86400 then
		local h = math.floor(s / 3600)
		local m = math.floor((s % 3600) / 60)
		if m > 0 then return h .. "h " .. m .. "m" end
		return h .. "h"
	end
	local d = math.floor(s / 86400)
	local h = math.floor((s % 86400) / 3600)
	if h > 0 then return d .. "d " .. h .. "h" end
	return d .. "d"
end

local function placeKey(dest)
	dest = tostring(dest or "")
	if dest == "" then return "" end
	if type(W.PlaceKey) == "function" then
		local ok, k = pcall(W.PlaceKey, dest)
		if ok and type(k) == "string" then return k end
	end
	if type(W.NormPlace) == "function" then
		local ok, k = pcall(W.NormPlace, dest)
		if ok and type(k) == "string" then return k end
	end
	return dest:lower()
end

local function placeName(dest)
	dest = tostring(dest or "")
	if dest == "" then return "" end
	if type(W.ExactPlace) == "function" then
		local ok, p = pcall(W.ExactPlace, dest)
		if ok and type(p) == "table" and type(p.name) == "string" and p.name ~= "" then
			return p.name
		end
	end
	return dest
end

local function riderKey(who)
	if type(who) ~= "string" or who == "" then return nil end
	if type(W.Key) == "function" then
		local ok, k = pcall(W.Key, who)
		if ok and type(k) == "string" and k ~= "" then return k end
	end
	return who:lower()
end

-- Longest run of consecutive integer days in a set { [day] = true }.
local function bestStreakFromDays(daySet)
	local days = {}
	for d in pairs(daySet) do days[#days + 1] = d end
	if #days == 0 then return 0 end
	table.sort(days)
	local best, run = 1, 1
	for i = 2, #days do
		if days[i] == days[i - 1] + 1 then
			run = run + 1
			if run > best then best = run end
		else
			run = 1
		end
	end
	return best
end

-- Most frequent key of a count map (ties: alphabetical).
local function topKey(map)
	local best, bn = nil, 0
	for k, n in pairs(map) do
		if n > bn or (n == bn and tostring(k) < tostring(best)) then
			best, bn = k, n
		end
	end
	return best, bn
end

local function calcRider(db, a, b)
	local allRides = type(db.rides) == "table" and db.rides or {}
	local totals = type(db.totals) == "table" and db.totals or nil
	local out = {
		rides2026 = 0,
		ridesLifetime = 0,
		capped = false,
		spent2026 = 0,
		saved2026 = 0,
		places2026 = 0,
		topPlace = nil,
		topPlaceCount = 0,
		topDriverCount = 0,
		busiestDayLabel = nil,
		busiestDayCount = 0,
		bestStreak = 0,
		ballerRides = 0,
		ballerTipCopper = 0,
		tier = 0,
		tierName = "",
		medals2026 = 0,
		medalsTotal = 0,
		clicks = 0,
	}

	local placeCount, placeLabel = {}, {}
	local driverCount = {}
	local dayCount, dayTs, daySet = {}, {}, {}
	local ballerInYear = 0

	for i = 1, #allRides do
		local r = allRides[i]
		if type(r) == "table" and not r.unpaid then
			local at = num(r.at)
			if at and at >= a and at < b then
				out.rides2026 = out.rides2026 + 1
				out.spent2026 = out.spent2026 + math.max(0, num(r.price) or 0)
				out.saved2026 = out.saved2026 + math.max(0, num(r.saved) or 0)

				local pk = placeKey(r.dest)
				if pk ~= "" then
					if not placeCount[pk] then
						placeCount[pk] = 0
						placeLabel[pk] = placeName(r.dest)
						out.places2026 = out.places2026 + 1
					end
					placeCount[pk] = placeCount[pk] + 1
				end

				local dk = r.driverKey or riderKey(r.driver)
				if dk and dk ~= "" then
					driverCount[dk] = (driverCount[dk] or 0) + 1
				end

				local d = dayOf(at)
				daySet[d] = true
				dayCount[d] = (dayCount[d] or 0) + 1
				if not dayTs[d] or at < dayTs[d] then dayTs[d] = at end

				if r.baller == true then ballerInYear = ballerInYear + 1 end
			end
		end
	end

	local first = allRides[1]
	if #allRides >= 100 and type(first) == "table" then
		local firstAt = num(first.at)
		if firstAt and firstAt >= a then out.capped = true end
	end

	local tp, tpn = topKey(placeCount)
	if tp then
		out.topPlace = placeLabel[tp]
		out.topPlaceCount = tpn
	end

	local _, tdn = topKey(driverCount)
	out.topDriverCount = tdn or 0

	local bd, bdn = topKey(dayCount)
	if bd and bdn > 0 then
		out.busiestDayCount = bdn
		out.busiestDayLabel = formatDay(dayTs[bd])
	end

	-- the year's own best run of days (from the trips kept); the lifetime streak is not this year's
	out.bestStreak = bestStreakFromDays(daySet)

	out.ridesLifetime = math.max(out.rides2026, totals and int(totals.rides) or 0)

	-- only the year's own BALLER trips (each saved trip carries baller = true since 2.8.1); W.db.ballerRides is lifetime
	out.ballerRides = ballerInYear
	local tipPer = num(W.BALLER_TIP) or 50000
	out.ballerTipCopper = out.ballerRides * tipPer

	if type(W.Tier) == "function" then
		local ok, t = pcall(W.Tier, out.ridesLifetime)
		if ok and num(t) then out.tier = int(t) end
	end
	if type(W.TierName) == "function" then
		local ok, tn = pcall(W.TierName, out.tier)
		if ok and type(tn) == "string" then out.tierName = tn end
	end
	if out.tierName == "" then out.tierName = W.L["New rider"] end

	if type(db.milestones) == "table" then
		for _, stamp in pairs(db.milestones) do
			local st = num(stamp)
			if stamp == true or (st and st >= 0) then
				out.medalsTotal = out.medalsTotal + 1
			end
			if st and st >= a and st < b then
				out.medals2026 = out.medals2026 + 1
			end
		end
	end

	if type(W.ClickTotal) == "function" then
		local ok, c = pcall(W.ClickTotal)
		if ok and num(c) then out.clicks = math.max(0, int(c)) end
	elseif type(db.clicker) == "table" then
		out.clicks = math.max(0, int(db.clicker.all), int(db.clicker.n))
	end

	return out
end

local function calcDriver(db, a, b)
	local out = {
		summons = 0,
		gold = 0,
		tips = 0,
		uniqueRiders = 0,
		topDest = nil,
		topDestCount = 0,
		busiestDayLabel = nil,
		busiestDayCount = 0,
		busiestHour = nil,
		busiestHourGold = 0,
		bestStreak = 0,
		helpers = 0,
		rankRung = 1,
		rankLabel = W.L["Learner"],
	}

	local d = type(db.drive) == "table" and db.drive or nil
	local l = d and type(d.log) == "table" and d.log or nil
	local rides = l and type(l.rides) == "table" and l.rides or nil

	if rides then
		local seenRider = {}
		local destCount, destLabel = {}, {}
		local dayCount, dayTs, daySet = {}, {}, {}
		local hourGold = {}

		for i = 1, #rides do
			local line = rides[i]
			if type(line) == "string" then
				local atStr, copperStr, rest = line:match("^(%d+),(%d+),(.*)$")
				local at = num(atStr)
				if at and at >= a and at < b then
					local copper = math.max(0, int(copperStr))
					local parts = {}
					for f in (rest .. ","):gmatch("([^,]*),") do
						parts[#parts + 1] = f
					end
					local who = parts[1] or ""
					local dest = parts[2] or ""
					local price = num(parts[4]) or 0

					out.summons = out.summons + 1
					out.gold = out.gold + copper
					if price > 0 and copper > price then
						out.tips = out.tips + (copper - math.floor(price))
					end

					local rk = riderKey(who)
					if rk and not seenRider[rk] then
						seenRider[rk] = true
						out.uniqueRiders = out.uniqueRiders + 1
					end

					if dest ~= "" then
						local pk = placeKey(dest)
						if pk ~= "" then
							if not destCount[pk] then
								destCount[pk] = 0
								destLabel[pk] = placeName(dest)
							end
							destCount[pk] = destCount[pk] + 1
						end
					end

					local day = dayOf(at)
					daySet[day] = true
					dayCount[day] = (dayCount[day] or 0) + 1
					if not dayTs[day] or at < dayTs[day] then dayTs[day] = at end

					local hour = 0
					if type(date) == "function" then
						local ok, h = pcall(date, "%H", at)
						if ok and num(h) then hour = int(h) % 24 end
					end
					hourGold[hour] = (hourGold[hour] or 0) + copper
				end
			end
		end

		local td, tdn = topKey(destCount)
		if td then
			out.topDest = destLabel[td]
			out.topDestCount = tdn
		end

		local bd, bdn = topKey(dayCount)
		if bd and bdn > 0 then
			out.busiestDayCount = bdn
			out.busiestDayLabel = formatDay(dayTs[bd])
		end

		if out.summons > 0 then
			local bh, bhg = topKey(hourGold)
			if bh ~= nil then
				out.busiestHour = bh
				out.busiestHourGold = bhg or 0
			end
		end

		out.bestStreak = bestStreakFromDays(daySet)
	end

	if l and type(l.cut) == "table" then
		local seenHelper = {}
		for i = 1, #l.cut do
			local c = l.cut[i]
			if type(c) == "table" then
				local at = num(c.at)
				if at and at >= a and at < b and type(c.clicks) == "table" then
					for who, n in pairs(c.clicks) do
						local hk = riderKey(tostring(who))
						if hk and not seenHelper[hk] and (num(n) or 0) > 0 then
							seenHelper[hk] = true
							out.helpers = out.helpers + 1
						end
					end
				end
			end
		end
	end

	-- the driver's title as the game shows it (DR.RankInfo: lifetime verified summons), else from the year's count
	local DR = W.Drive
	local function labelOf(rung, title)
		if type(W.RANKS) == "table" and W.RANKS[rung] and type(W.RANKS[rung].label) == "string" then
			return W.RANKS[rung].label
		end
		if type(title) == "string" and title ~= "" then
			return (type(W.L) == "table" and type(W.L[title]) == "string" and W.L[title]) or title
		end
		return nil
	end
	local done = false
	if out.summons > 0 and type(DR) == "table" and type(DR.RankInfo) == "function" then
		local ok, info = pcall(DR.RankInfo)
		if ok and type(info) == "table" and num(info.rung) then
			out.rankRung = int(info.rung)
			out.rankLabel = labelOf(out.rankRung, info.title) or out.rankLabel
			done = true
		end
	end
	if not done and out.summons > 0 and type(W.RankOf) == "function" then
		local ok, rung, title = pcall(W.RankOf, out.summons)
		if ok and num(rung) then
			out.rankRung = int(rung)
			out.rankLabel = labelOf(out.rankRung, title) or out.rankLabel
		end
	end

	return out
end

local function calcEats(db)
	local total = 0
	if type(db.chars) == "table" then
		for _, ch in pairs(db.chars) do
			if type(ch) == "table" and type(ch.eatsTitle) == "table" then
				local n = num(ch.eatsTitle.n)
				if n and n > 0 then total = total + math.floor(n) end
			end
		end
	end
	return { eatsDeliveries = total }
end

-- Deterministic fun title (no "VIP", "free", or "rewards").
function Mod.FunTitle(rider, driver)
	rider = type(rider) == "table" and rider or {}
	driver = type(driver) == "table" and driver or {}
	if int(rider.ballerRides) > 0 then
		return W.L["Gold Shades Legend"]
	end
	if int(driver.gold) >= 500000 then
		return W.Lf("Gold Rain Maker")
	end
	local bh = num(driver.busiestHour)
	if int(driver.summons) >= 10 and bh and bh >= 0 and bh <= 4 then
		return W.Lf("Night Shift Warlock")
	end
	if math.max(int(rider.bestStreak), int(driver.bestStreak)) >= 7 then
		return W.Lf("Streak Master")
	end
	if int(rider.places2026) >= 10 then
		return W.Lf("Portal Hopper")
	end
	if int(rider.rides2026) >= 20 then
		return W.Lf("Road Warrior")
	end
	if int(rider.rides2026) >= 5 then
		return W.Lf("Frequent Flyer")
	end
	return W.Lf("Summon Regular")
end

local function makeCard(id, role, kicker, title, heroNum, heroText, heroKind, sub, detail, accent)
	return {
		id = id,
		role = role,
		kicker = kicker or "",
		title = title or "",
		heroNum = heroNum,
		heroText = heroText or "",
		heroKind = heroKind or "text",
		sub = sub or "",
		detail = detail or "",
		accent = accent or "violet",
	}
end

local function buildCards(year, rider, driver, eats, funTitle, hasRider, hasDriver, hasEats, empty)
	local cards = {}
	if empty then
		cards[#cards + 1] = makeCard(
			"empty", "empty",
			W.Lf("%d IN REVIEW", year),
			W.L["Your story is just starting"],
			nil,
			W.L["No rides yet"],
			"text",
			W.L["Take a summon or open the queue to fill next year's recap."],
			W.L["Everything stays on this PC."],
			"violet"
		)
		return cards
	end

	cards[#cards + 1] = makeCard(
		"intro", "intro",
		W.Lf("WUBER WRAPPED %d", year),
		W.Lf("Your %d in Wuber", year),
		nil,
		funTitle,
		"text",
		W.L["Your rides, routes, and summons from the year."],
		rider.capped and W.Lf("Older trips beyond the last 100 are not in the trip log.") or "",
		"violet"
	)

	if hasRider then
		local rSub = W.Lf("Lifetime rides: %d", rider.ridesLifetime)
		if rider.tierName and rider.tierName ~= "" then
			rSub = rSub .. " \194\183 " .. rider.tierName
		end
		local rDetail = ""
		if rider.busiestDayLabel and rider.busiestDayCount > 0 then
			rDetail = W.Lf("Busiest day: %s (%d)", rider.busiestDayLabel, rider.busiestDayCount)
		elseif rider.topDriverCount > 0 then
			rDetail = (int(rider.topDriverCount) == 1 and W.Lf("Most rides with one driver: %d ride", int(rider.topDriverCount)) or W.Lf("Most rides with one driver: %d rides", int(rider.topDriverCount)))
		end
		cards[#cards + 1] = makeCard(
			"rider_rides", "rider",
			W.L["AS A RIDER"],
			W.L["Summons taken"],
			rider.rides2026,
			tostring(rider.rides2026),
			"int",
			rSub,
			rDetail,
			"violet"
		)

		cards[#cards + 1] = makeCard(
			"rider_time", "rider",
			W.L["TIME SAVED"],
			W.L["Travel skipped"],
			rider.saved2026,
			Mod.FormatDuration(rider.saved2026),
			"duration",
			W.L["Seconds spared instead of running or flying."],
			rider.bestStreak > 1 and W.Lf("Best streak: %d days", rider.bestStreak) or "",
			"violet"
		)

		local pSub = rider.topPlace and W.Lf("Top stop: %s (%d)", rider.topPlace, rider.topPlaceCount) or W.L["Different stops across Azeroth."]
		local pDetail = rider.topDriverCount > 0 and (int(rider.topDriverCount) == 1 and W.Lf("Favourite driver count: %d ride", int(rider.topDriverCount)) or W.Lf("Favourite driver count: %d rides", int(rider.topDriverCount))) or ""
		cards[#cards + 1] = makeCard(
			"rider_places", "rider",
			W.L["PLACES VISITED"],
			W.L["Unique destinations"],
			rider.places2026,
			tostring(rider.places2026),
			"int",
			pSub,
			pDetail,
			"violet"
		)

		cards[#cards + 1] = makeCard(
			"rider_spent", "rider",
			W.L["FARES PAID"],
			W.L["Total spent"],
			rider.spent2026,
			formatGold(rider.spent2026),
			"gold",
			W.Lf("Paid across %s.", (int(rider.rides2026) == 1 and W.Lf("%d ride", int(rider.rides2026)) or W.Lf("%d rides", int(rider.rides2026)))),
			"",
			"gold"
		)

		if rider.ballerRides > 0 then
			cards[#cards + 1] = makeCard(
				"rider_baller", "rider",
				W.L["BALLER MODE"],
				W.L["Gold shades trips"],
				rider.ballerRides,
				tostring(rider.ballerRides),
				"int",
				W.Lf("Extra tips: %s", formatGold(rider.ballerTipCopper)),
				W.L["Gold Shades legend."],
				"baller"
			)
		end

		if rider.medals2026 > 0 or rider.clicks > 0 then
			local mSub = W.Lf("Total medals: %d", rider.medalsTotal)
			local mDetail = rider.clicks > 0 and (int(rider.clicks) == 1 and W.Lf("Portal clicks: %d", int(rider.clicks)) or W.Lf("Portal clicks: %d", int(rider.clicks))) or ""
			cards[#cards + 1] = makeCard(
				"rider_medals", "rider",
				W.L["MILESTONES"],
				W.L["Medals earned"],
				rider.medals2026,
				tostring(rider.medals2026),
				"int",
				mSub,
				mDetail,
				"gold"
			)
		end
	end

	if hasDriver then
		local dSub = (int(driver.uniqueRiders) == 1 and W.Lf("%d unique rider", int(driver.uniqueRiders)) or W.Lf("%d unique riders", int(driver.uniqueRiders)))
		local dDetail = driver.topDest and W.Lf("Top stop: %s (%d)", driver.topDest, driver.topDestCount) or ""
		cards[#cards + 1] = makeCard(
			"driver_summons", "driver",
			W.L["AS A DRIVER"],
			W.L["Summons completed"],
			driver.summons,
			tostring(driver.summons),
			"int",
			dSub,
			dDetail,
			"gold"
		)

		local gSub = W.Lf("Tips included: %s", formatGold(driver.tips))
		local gDetail = driver.helpers > 0 and (int(driver.helpers) == 1 and W.Lf("%d helper thanked", int(driver.helpers)) or W.Lf("%d helpers thanked", int(driver.helpers))) or ""
		cards[#cards + 1] = makeCard(
			"driver_gold", "driver",
			W.L["DRIVER EARNINGS"],
			W.L["Gold earned"],
			driver.gold,
			formatGold(driver.gold),
			"gold",
			gSub,
			gDetail,
			"gold"
		)

		local hText = driver.busiestHour and string.format("%02d:00", driver.busiestHour) or "--:--"
		local hSub = driver.busiestHour and W.Lf("Best hour: %s", formatGold(driver.busiestHourGold)) or ""
		local hDetail = driver.rankLabel ~= "" and W.Lf("Rank: %s", driver.rankLabel) or ""
		if driver.bestStreak > 1 then
			hDetail = (hDetail ~= "" and (hDetail .. " \194\183 ") or "") .. W.Lf("Best streak: %d days", driver.bestStreak)
		end
		cards[#cards + 1] = makeCard(
			"driver_peak", "driver",
			W.L["PRIME TIME"],
			W.L["Peak hour"],
			nil,
			hText,
			"text",
			hSub,
			hDetail,
			"violet"
		)
	end

	if hasEats then
		cards[#cards + 1] = makeCard(
			"eats", "eats",
			W.L["WUBER EATS"],
			W.L["Verified deliveries"],
			eats.eatsDeliveries,
			tostring(eats.eatsDeliveries),
			"int",
			W.L["Lifetime verified deliveries across your characters."],
			"",
			"gold"
		)
	end

	local shareSub = ""
	if hasRider and hasDriver then
		shareSub = W.Lf("%d rides \194\183 %d summons", rider.rides2026, driver.summons)
	elseif hasRider then
		shareSub = (int(rider.rides2026) == 1 and W.Lf("%d ride taken", int(rider.rides2026)) or W.Lf("%d rides taken", int(rider.rides2026)))
	elseif hasDriver then
		shareSub = (int(driver.summons) == 1 and W.Lf("%d summon completed", int(driver.summons)) or W.Lf("%d summons completed", int(driver.summons)))
	elseif hasEats then
		shareSub = (int(eats.eatsDeliveries) == 1 and W.Lf("%d delivery", int(eats.eatsDeliveries)) or W.Lf("%d deliveries", int(eats.eatsDeliveries)))
	end
	cards[#cards + 1] = makeCard(
		"share", "share",
		W.Lf("WRAPPED %d", year),
		W.L["Your title"],
		nil,
		funTitle,
		"text",
		shareSub,
		W.L["Ready to share \194\183 no names included."],
		"gold"
	)

	return cards
end

-- A cheap fingerprint of what Build reads: the trip list and the earnings log (their lengths and newest entries),
-- the shift entries, the medals, the clicks, the Eats counts and the language. A big history is read once and kept
-- until one of these moves.
local cache = { key = nil, data = nil }
local function signature(db, year)
	local parts = { year, tostring(db) }
	local rides = type(db.rides) == "table" and db.rides or nil
	parts[#parts + 1] = rides and #rides or -1
	local lastTrip = rides and rides[#rides]
	parts[#parts + 1] = type(lastTrip) == "table" and tostring(lastTrip) or "-"
	parts[#parts + 1] = type(lastTrip) == "table" and tostring(lastTrip.at) or "-"
	local firstTrip = rides and rides[1]
	parts[#parts + 1] = type(firstTrip) == "table" and tostring(firstTrip) or "-"
	local d = type(db.drive) == "table" and db.drive or nil
	local l = d and type(d.log) == "table" and d.log or nil
	local lr = l and type(l.rides) == "table" and l.rides or nil
	parts[#parts + 1] = lr and #lr or -1
	parts[#parts + 1] = lr and tostring(lr[#lr]) or "-"
	parts[#parts + 1] = lr and tostring(lr[1]) or "-"
	parts[#parts + 1] = l and type(l.cut) == "table" and #l.cut or -1
	local medals = 0
	if type(db.milestones) == "table" then for _ in pairs(db.milestones) do medals = medals + 1 end end
	parts[#parts + 1] = medals
	local c = type(db.clicker) == "table" and db.clicker or nil
	parts[#parts + 1] = c and (tostring(c.all) .. "/" .. tostring(c.n)) or "-"
	local eats = 0
	if type(db.chars) == "table" then
		for _, ch in pairs(db.chars) do
			if type(ch) == "table" and type(ch.eatsTitle) == "table" then eats = eats + (num(ch.eatsTitle.n) or 0) end
		end
	end
	parts[#parts + 1] = eats
	parts[#parts + 1] = tostring(rawget(_G, "GetLocale") and pcall(GetLocale) and GetLocale() or "")
	parts[#parts + 1] = type(W.Drive) == "table" and type(W.Drive.RankCount) == "function" and tostring(select(2, pcall(W.Drive.RankCount))) or "-"
	return table.concat(parts, "|")
end

-- Forget the kept result (tests; a reset of saved data).
function Mod.Forget()
	cache.key, cache.data = nil, nil
end

-- Build the year-in-review dataset and structured cards (read-only on W.db). Kept until the saved data it reads moves.
function Mod.Build(year, nowTs)
	year = int(year)
	if year <= 0 then year = Mod.YEAR end
	local dbNow = type(W.db) == "table" and W.db or {}
	local okSig, key = pcall(signature, dbNow, year)
	if okSig and cache.key == key and cache.data then return cache.data end
	local data = Mod.BuildNow(year, nowTs)
	if okSig then cache.key, cache.data = key, data end
	return data
end

-- The same, worked out again every time (no cache).
function Mod.BuildNow(year, nowTs)
	year = int(year)
	if year <= 0 then year = Mod.YEAR end
	local a, b = yearRange(year)
	if not a or not b then
		local fallback = num(nowTs) or 0
		a, b = fallback, fallback + 365 * 86400
	end

	local db = type(W.db) == "table" and W.db or {}
	local rider = calcRider(db, a, b)
	local driver = calcDriver(db, a, b)
	local eats = calcEats(db)

	local hasRider = rider.rides2026 > 0
	local hasDriver = driver.summons > 0
	local hasEats = eats.eatsDeliveries > 0
	local empty = not (hasRider or hasDriver or hasEats)

	local funTitle = Mod.FunTitle(rider, driver)
	local cards = buildCards(year, rider, driver, eats, funTitle, hasRider, hasDriver, hasEats, empty)

	return {
		year = year,
		from = a,
		to = b,
		empty = empty,
		hasRider = hasRider,
		hasDriver = hasDriver,
		hasEats = hasEats,
		funTitle = funTitle,
		rider = rider,
		driver = driver,
		eats = eats,
		cards = cards,
	}
end
