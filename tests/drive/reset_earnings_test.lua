-- Tests of 2.9.2 "Reset my earnings": money-only zeroing, byte-for-byte preservation,
-- reload survival, same-second post-reset earnings, Settings UI confirm/cancel flow, zero network.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

local CONFIRM_TEXT = "Set your Wuber earnings back to 0? Your settings, badges, titles and trip count stay."

local function copy(v, seen)
	if type(v) ~= "table" then return v end
	seen = seen or {}
	if seen[v] then return seen[v] end
	local o = {}
	seen[v] = o
	for k, val in pairs(v) do o[copy(k, seen)] = copy(val, seen) end
	return o
end

local function serialize(v)
	local t = type(v)
	if t == "nil" then return "nil" end
	if t == "boolean" or t == "number" then return tostring(v) end
	if t == "string" then return string.format("%q", v) end
	if t ~= "table" then return "<" .. t .. ">" end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b)
		local ta, tb = type(a), type(b)
		if ta ~= tb then return ta < tb end
		if ta == "number" then return a < b end
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in ipairs(keys) do
		parts[#parts + 1] = "[" .. serialize(k) .. "]=" .. serialize(v[k])
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function stripMoney(db)
	local s = copy(db)
	s.log = nil -- (3.0.0: the log of the bug report writes a row for every click and login; it is no earnings figure and Reset leaves it alone)
	if type(s.drive) == "table" then
		if type(s.drive.stats) == "table" then
			s.drive.stats.copper = nil
			s.drive.stats.tips = nil
		end
		if type(s.drive.log) == "table" then
			s.drive.log.earningsReset = nil
			if type(s.drive.log.shift) == "table" and type(s.drive.log.shift.cut) == "table" then
				s.drive.log.shift.cut.gold = nil
			end
			if type(s.drive.log.cut) == "table" then
				for _, e in ipairs(s.drive.log.cut) do
					if type(e) == "table" then e.gold = nil end
				end
			end
		end
	end
	return s
end

local function seedDriver(savedExtras)
	local nowT = os.time()
	local d = os.date("*t", nowT)
	local todayMidnight = nowT - (d.hour * 3600 + d.min * 60 + d.sec)
	local yesterday = todayMidnight - 12 * 3600
	local twoDaysAgo = todayMidnight - 36 * 3600
	local saved = {
		sound = false,
		timeValue = 250000,
		ballerBadge = nowT - 86400,
		ballerRides = 4,
		ballerShadesUntil = nowT + 86400 * 2,
		favs = { ["mia runner"] = true },
		hidden = { ["old driver"] = true },
		milestones = { first = nowT - 90000, firstfare = nowT - 80000, firsttip = nowT - 70000, firstlight = nowT - 60000 },
		rides = {
			{ at = yesterday, dest = "Undercity", driver = "Mia Runner", driverKey = "mia runner",
				price = 5000, saved = 600, savedHow = "own", flightCost = 2300, flightExact = 1, fromZone = "Orgrimmar" },
			{ at = nowT - 3600, dest = "Gadgetzan", driver = "Mia Runner", driverKey = "mia runner",
				price = 7500, saved = 1200, savedHow = "own", flightCost = 4000, flightExact = 1, fromZone = "Orgrimmar" },
		},
		stats = {
			v = 1, rides = 2, spent = 12500, saved = 1800, savedValue = 12500,
			placeCount = 2, places = { undercity = true, gadgetzan = true },
			drivers = { ["mia runner"] = { n = 2, name = "Mia Runner" } },
			firstAt = yesterday, lastAt = nowT - 3600, lastDay = 100, streak = 2, bestStreak = 2,
		},
		chars = {
			["ana smith"] = {
				wizard = true, welcomed = true, price = 5000, goal = 500000, badge = "heart",
				rank = { n = 15, seen = { [2] = true } },
				glow = { top = 3, score = 40, untilAt = nowT + 3600 },
				vig = true,
			},
		},
		drive = {
			v = 1,
			opts = { target = 150000, autoInvite = true, guildHouse = true, cutRule = "clicks", cutCaster = 40 },
			blocklist = { ["bad rider"] = { reason = "unpaid", at = yesterday } },
			book = { ["dan"] = { note = "VIP regular", gift = true } },
			summons = { { total = 30, cast = 10 }, { total = 35, cast = 10 }, { total = 28, cast = 10 } },
			careful = { auto = 5, wrong = 1 },
			stats = { rides = 12, copper = 240000, tips = 35000 },
			log = {
				v = 1,
				wuberHour = true,
				rides = {
					twoDaysAgo .. ",10000,Dan,Booty Bay,t,5000",
					yesterday .. ",15000,Eve,Gadgetzan,t,10000",
					(nowT - 3600) .. ",20000,Dan,Undercity,t,10000",
					(nowT - 1800) .. ",25000,Fay,Ratchet,t,15000",
				},
				team = {
					yesterday .. ",8000,Gus,Undercity,bea jones,bea jones",
					(nowT - 900) .. ",12000,Dan,Undercity,bea jones,bea jones",
				},
				asks = { (nowT - 600) .. ",match,Ian,m,Undercity,wtb sum uc" },
				ratings = { (nowT - 600) .. ",5,ride-1,Dan" },
				thanks = { { at = nowT - 500, name = "Dan", text = "ty fast!" } },
				open = { [os.date("%Y%m%d%H", nowT - 3600)] = 45 },
				seen = { [os.date("%Y%m%d%H", nowT - 3600)] = 60 },
				wreq = { [os.date("%Y%m%d%H", nowT - 3600)] = 4 },
				wdec = { [os.date("%Y%m%d%H", nowT - 3600)] = 1 },
				rivals = { [os.date("%Y%m%d%H", nowT - 3600)] = 2 },
				raid = { [os.date("%Y%m%d%H", nowT - 3600)] = 3 },
				shift = {
					start = nowT - 7200, seen = nowT - 60, pausedSecs = 0,
					cut = {
						since = nowT - 7200, gold = 57000,
						casts = { ["ana smith"] = 3 }, clicks = { ["bea jones"] = 4 },
						names = { ["ana smith"] = "Ana Smith", ["bea jones"] = "Bea Jones" },
					},
				},
				cut = {
					{ at = yesterday, gold = 120000, casts = { ["Ana Smith"] = 2 }, clicks = { ["Bea Jones"] = 3 }, rule = "clicks", pct = 40 },
				},
			},
		},
	}
	if type(savedExtras) == "function" then savedExtras(saved, nowT) end
	local w = H.NewWorld({})
	local c = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", saved = { Wuber = saved } })
	c.W.VERSION = "2.9.2"
	c.W.Drive.session = { rides = 3, copper = 75000, tips = 15000 }
	c.W.Drive.CutTick()
	return w, c, nowT
end

local function spyNet(w, c)
	local count = { addon = 0, chat = 0, beacon = 0 }
	local env = c.env
	local origSAM = env.C_ChatInfo and env.C_ChatInfo.SendAddonMessage
	local origSAM2 = env.SendAddonMessage
	local origSCM = env.SendChatMessage
	local origBeacon = c.W.SendBeacon
	if env.C_ChatInfo and origSAM then
		env.C_ChatInfo.SendAddonMessage = function(...) count.addon = count.addon + 1; return origSAM(...) end
	end
	if origSAM2 then
		env.SendAddonMessage = function(...) count.addon = count.addon + 1; return origSAM2(...) end
	end
	if origSCM then
		env.SendChatMessage = function(...) count.chat = count.chat + 1; return origSCM(...) end
	end
	if origBeacon then
		-- stub: spies on SendBeacon calls (returns nil, delegates to real SendBeacon) to assert zero network sends on earnings reset
		c.W.SendBeacon = function(...) count.beacon = count.beacon + 1; return origBeacon(...) end
	end
	local origViol = #(w.violations or {})
	return function()
		return count.addon + count.chat + count.beacon + (#(w.violations or {}) - origViol)
	end
end

local function assertZeroMoney(W, expectedRides, expectedTeam)
	local DR, D = W.Drive, W.Driver
	local Wrapped = W.Mod("Core.Wrapped")
	local nowT = os.time()
	local d = os.date("*t", nowT)
	local month = Wrapped.Month(d.year, d.month)
	local week = Wrapped.Week(nowT)

	eq(W.db.drive.stats.copper, 0, "stats.copper is 0")
	eq(W.db.drive.stats.tips, 0, "stats.tips is 0")
	eq(DR.session.copper or 0, 0, "session.copper is 0")
	eq(DR.session.tips or 0, 0, "session.tips is 0")
	eq(W.db.drive.log.shift.cut.gold, 0, "shift.cut.gold is 0")
	eq(W.db.drive.log.cut[1].gold, 0, "log.cut[1].gold is 0")
	eq(DR.cut.gold, 0, "in-memory cut.gold is 0")

	local rows, _, cutInfo = DR.Cut()
	eq(cutInfo.gold, 0, "DR.Cut info.gold is 0")
	for _, r in ipairs(rows) do eq(r.share, 0, "DR.Cut row share is 0 for " .. tostring(r.name)) end
	eq(DR.CutText(), nil, "DR.CutText is nil when gold is 0")

	local life, sess = DR.Stats()
	eq(life.copper, 0, "DR.Stats life.copper is 0")
	eq(life.tips, 0, "DR.Stats life.tips is 0")
	eq(sess.copper, 0, "DR.Stats session.copper is 0")
	eq(sess.tips, 0, "DR.Stats session.tips is 0")

	local totMe = DR.LogTotals(0, "me")
	eq(totMe.copper, 0, "LogTotals me copper is 0")
	eq(totMe.tips, 0, "LogTotals me tips is 0")
	eq(totMe.rides, expectedRides, "LogTotals me rides preserved")
	local totCrew = DR.LogTotals(0, "crew")
	eq(totCrew.copper, 0, "LogTotals crew copper is 0")
	eq(totCrew.tips, 0, "LogTotals crew tips is 0")
	eq(totCrew.rides, expectedRides + expectedTeam, "LogTotals crew rides preserved")

	local recMe = DR.EarningsRecords("me")
	eq(recMe.copper, 0, "EarningsRecords me copper is 0")
	eq(recMe.bestCopper, 0, "EarningsRecords me bestCopper is 0")
	eq(recMe.bestAt, nil, "EarningsRecords me bestAt is nil")
	eq(recMe.rides, expectedRides, "EarningsRecords me rides preserved")
	local recCrew = DR.EarningsRecords("crew")
	eq(recCrew.copper, 0, "EarningsRecords crew copper is 0")
	eq(recCrew.bestCopper, 0, "EarningsRecords crew bestCopper is 0")
	eq(recCrew.bestAt, nil, "EarningsRecords crew bestAt is nil")

	for _, scope in ipairs({ "me", "crew" }) do
		local hrs = DR.Hours(30, scope)
		for h = 0, 23 do eq(hrs[h].copper, 0, "Hours " .. scope .. " h=" .. h .. " copper is 0") end
		local hm = DR.Heatmap(30, scope)
		eq(hm.copper, 0, "Heatmap " .. scope .. " copper is 0")
		eq(hm.max, 0, "Heatmap " .. scope .. " max is 0")
	end

	local sh = DR.ShiftSummary()
	eq(sh.copper, 0, "ShiftSummary copper is 0")
	eq(sh.tips, 0, "ShiftSummary tips is 0")
	eq(sh.crewCopper, 0, "ShiftSummary crewCopper is 0")
	eq(sh.bestCopper, 0, "ShiftSummary bestCopper is 0")
	eq(sh.bestHour, nil, "ShiftSummary bestHour is nil")

	eq(DR.IsBestNight(), false, "IsBestNight is false after reset")
	eq(DR.IsBestNight({ copper = 0, crewCopper = 0 }), false, "IsBestNight with 0 sum is false")

	local rr = DR.RecentRides("Dan")
	eq(rr.total, 3, "RecentRides total count preserved")
	for _, r in ipairs(rr.rides) do
		eq(r.paid, 0, "RecentRides paid is 0")
		eq(r.tip, nil, "RecentRides tip is nil")
	end
	eq(rr.avgTip, nil, "RecentRides avgTip is nil")

	local cf = DR.CustomerFacts("Dan")
	eq(cf.rides, 3, "CustomerFacts rides preserved")
	ok(cf.tipTotal == nil or cf.tipTotal == 0, "CustomerFacts tipTotal is 0/nil")
	ok(cf.lastTip == nil or cf.lastTip == 0, "CustomerFacts lastTip is 0/nil")

	ok(month and month.driver and month.driver.gold == 0, "Wrapped.Month driver gold is 0")
	eq(month.driver.bestHour, nil, "Wrapped.Month driver bestHour is nil")
	ok(week and week.gold == 0, "Wrapped.Week gold is 0")
	local Weekly = W.Mod("UI.Weekly")
	if Weekly and type(Weekly.Lines) == "function" then
		local wlines = Weekly.Lines(week, { label = "Black Cab", n = 15, nextAt = 50, nextLabel = "Chauffeur", gained = 2 })
		for _, l in ipairs(wlines) do
			ok(not tostring(l.text):find("Gold earned:", 1, true), "Weekly card hides Gold earned when 0")
		end
	end

	local _, todayCopper = D.Today()
	eq(todayCopper, 0, "D.Today copper is 0")
	if type(D.lastShift) == "table" then
		eq(D.lastShift.copper, 0, "D.lastShift.copper is 0")
		eq(D.lastShift.tips, 0, "D.lastShift.tips is 0")
		eq(D.lastShift.crewCopper, 0, "D.lastShift.crewCopper is 0")
		eq(D.lastShift.bestCopper, 0, "D.lastShift.bestCopper is 0")
		eq(D.lastShift.bestHour, nil, "D.lastShift.bestHour is nil")
		eq(D.lastShift.bestNight, false, "D.lastShift.bestNight is false")
		if type(D.lastShift.cut) == "table" then
			eq(D.lastShift.cut.text, nil, "D.lastShift.cut.text cleared")
			for _, r in ipairs(D.lastShift.cut.rows or {}) do
				eq(r.share, 0, "D.lastShift.cut row share is 0")
			end
		end
	end
	if type(D.lastHelperShift) == "table" then
		eq(D.lastHelperShift.share, 0, "D.lastHelperShift.share is 0")
	end
	if W.UI and type(W.UI.DriveSummary) == "function" then
		local sum = W.UI.DriveSummary()
		ok(sum == nil or not sum:find("[1-9]%d*[gsc]"), "DriveSummary shows no non-zero money: " .. tostring(sum))
	end

	local printed = {}
	local origPrint = W.Print
	-- stub: captures W.Print lines (returns nil; real W.Print writes to chat frame) to assert DR.LogReport prints 0c
	W.Print = function(msg) printed[#printed + 1] = tostring(msg) end
	DR.LogReport()
	W.Print = origPrint
	ok(#printed >= 2, "LogReport printed lines")
	ok(printed[1]:find("0c", 1, true) ~= nil, "LogReport today prints 0c: " .. tostring(printed[1]))
	ok(printed[2]:find("0c", 1, true) ~= nil, "LogReport 7 days prints 0c: " .. tostring(printed[2]))
end

test("reset earnings: zeroes all money, preserves every other field byte-for-byte, survives reload, zero network", function()
	local w, c = seedDriver()
	local W, DR, D = c.W, c.W.Drive, c.W.Driver
	ok(type(DR.ResetEarnings) == "function", "DR.ResetEarnings must exist")

	-- Prime every cache before reset
	local streakBefore, hasTodayBefore = DR.Streak()
	local tonightBefore = DR.TonightRides()
	local helpedBefore, helpedTonightBefore = DR.RidersHelped()
	local medalBefore = copy(DR.MedalStats())
	local rideCountBefore = DR.RideCount("Dan")
	local statsBefore = copy(W.Stats())
	local wrappedMod = W.Mod("Core.Wrapped")
	local dNow = os.date("*t", os.time())
	ok(DR.LogTotals(0, "me").copper > 0, "pre-reset LogTotals copper > 0")
	ok(DR.EarningsRecords("me").bestCopper > 0, "pre-reset bestCopper > 0")
	ok(DR.cut.gold > 0, "pre-reset cut.gold > 0")
	ok(DR.RecentRides("Dan").rides[1].paid > 0, "pre-reset RecentRides paid > 0")
	ok(DR.CustomerFacts("Dan").tipTotal > 0, "pre-reset CustomerFacts tipTotal > 0")
	ok(wrappedMod.Month(dNow.year, dNow.month).driver.gold > 0, "pre-reset Wrapped.Month gold > 0")
	D.lastShift = {
		rides = 2, copper = 45000, tips = 10000, crewRides = 1, crewCopper = 12000, open = 3600,
		bestHour = dNow.hour, bestCopper = 57000, bestNight = true, at = os.time(),
		cut = {
			rows = {
				{ key = "ana smith", name = "Ana Smith", casts = 3, clicks = 0, share = 22800 },
				{ key = "bea jones", name = "Bea Jones", casts = 0, clicks = 4, share = 34200 },
			},
			rule = "clicks", pct = 40, text = "Shift split: Bea Jones 3g 42s, Ana Smith 2g 28s",
		},
	}
	D.lastHelperShift = { clicks = 4, share = 15000, at = os.time() }

	-- Snapshot non-money saved data before reset
	local beforeStripped = serialize(stripMoney(W.db))
	local netCount = spyNet(w, c)

	DR.ResetEarnings()

	-- Zero network traffic
	eq(netCount(), 0, "zero network messages, chat, or beacons sent")

	-- Byte-for-byte preservation of every non-money field in WuberDB (checked immediately after reset)
	eq(serialize(stripMoney(W.db)), beforeStripped, "every non-money field in WuberDB unchanged byte-for-byte")

	-- Preserved counts, streaks, medals, rider stats (checked before ShiftSummary closes the idle shift)
	eq(W.db.drive.stats.rides, 12, "stats.rides preserved")
	eq(DR.session.rides, 3, "session.rides preserved")
	local streakAfter, hasTodayAfter = DR.Streak()
	eq(streakAfter, streakBefore, "DR.Streak preserved")
	eq(hasTodayAfter, hasTodayBefore, "DR.Streak hasToday preserved")
	eq(DR.TonightRides(), tonightBefore, "DR.TonightRides preserved")
	local helpedAfter, helpedTonightAfter = DR.RidersHelped()
	eq(helpedAfter, helpedBefore, "DR.RidersHelped total preserved")
	eq(helpedTonightAfter, helpedTonightBefore, "DR.RidersHelped tonight preserved")
	eq(DR.RideCount("Dan"), rideCountBefore, "DR.RideCount preserved")
	local medalAfter = DR.MedalStats()
	eq(serialize(medalAfter), serialize(medalBefore), "DR.MedalStats preserved")

	-- All money totals read 0
	assertZeroMoney(W, 4, 2)
	eq(D.lastShift.rides, 2, "D.lastShift.rides preserved")
	eq(D.lastShift.crewRides, 1, "D.lastShift.crewRides preserved")
	eq(D.lastShift.cut.rows[2].clicks, 4, "D.lastShift.cut clicks preserved")
	eq(D.lastHelperShift.clicks, 4, "D.lastHelperShift.clicks preserved")

	-- Rider stats & character flags preserved
	local statsAfter = W.Stats()
	eq(statsAfter.rides, statsBefore.rides, "rider trip count preserved")
	eq(statsAfter.saved, statsBefore.saved, "travel time saved preserved")
	eq(statsAfter.spent, statsBefore.spent, "rider spent preserved")
	eq(W.db.chars["ana smith"].rank.n, 15, "title progress preserved")
	eq(W.db.chars["ana smith"].glow.top, 3, "GLOW UP preserved")
	eq(W.db.chars["ana smith"].vig, true, "VIG preserved")

	-- Simulated /reload with saved WuberDB
	local savedAfter = copy(W.db)
	local reloadExpected = serialize(stripMoney(savedAfter))
	local w2 = H.NewWorld({})
	local c2 = w2:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", saved = { Wuber = savedAfter } })
	c2.W.VERSION = "2.9.2"
	c2.W.Drive.CutTick()
	assertZeroMoney(c2.W, 4, 2)
	eq(c2.W.db.drive.stats.rides, 12, "reload: stats.rides preserved")
	eq(c2.W.Drive.Streak(), streakBefore, "reload: DR.Streak preserved")
	eq(c2.W.Drive.TonightRides(), tonightBefore, "reload: DR.TonightRides preserved")
	eq((c2.W.Drive.RidersHelped()), helpedBefore, "reload: DR.RidersHelped preserved")
	eq(c2.W.Drive.RideCount("Dan"), rideCountBefore, "reload: DR.RideCount preserved")
	eq(serialize(c2.W.Drive.MedalStats()), serialize(medalBefore), "reload: DR.MedalStats preserved")
	eq(serialize(stripMoney(c2.W.db)), reloadExpected, "reload: WuberDB non-money fields unchanged")
	T.clean(w)
	T.clean(w2)
end)

test("reset earnings: new rides earned after reset in the SAME second still count", function()
	local w, c, nowT = seedDriver()
	local W, DR = c.W, c.W.Drive
	ok(type(DR.ResetEarnings) == "function", "DR.ResetEarnings must exist")
	local origTime = _G.time
	local frozen = nowT
	_G.time = function(t) if t then return origTime(t) end return frozen end
	-- Add a ride in the exact same second BEFORE reset
	DR.LogRide(30000, "Zed", "t", 10000)
	W.db.drive.stats.copper = W.db.drive.stats.copper + 30000
	W.db.drive.stats.tips = W.db.drive.stats.tips + 20000
	DR.ResetEarnings()
	eq(DR.LogTotals(0, "me").copper, 0, "pre-reset same-second ride zeroed")
	-- Add a ride in the exact same second AFTER reset
	DR.LogRide(15000, "Neo", "t", 10000)
	W.db.drive.stats.copper = W.db.drive.stats.copper + 15000
	W.db.drive.stats.tips = W.db.drive.stats.tips + 5000
	local tot = DR.LogTotals(0, "me")
	eq(tot.copper, 15000, "post-reset same-second ride counts")
	eq(tot.tips, 5000, "post-reset same-second tip counts")
	eq(DR.EarningsRecords("me").bestCopper, 15000, "post-reset bestCopper matches new ride")
	_G.time = origTime
	T.clean(w)
end)

test("reset earnings: Settings Driving row, search, Cancel no-op, Reset executes and refreshes UI", function()
	local w, c = seedDriver()
	local W, DR, D, UI = c.W, c.W.Drive, c.W.Driver, c.W.UI
	local st = UI.settings
	UI.OpenSettings("driving")
	local row = st.controls["drive.resetEarnings"]
	ok(row ~= nil, "Settings > Driving must have drive.resetEarnings Reset pill")
	ok(st.resetEarningsRow ~= nil, "Settings > Driving must expose st.resetEarningsRow")
	ok(st.resetEarningsConfirm ~= nil, "confirm frame must exist")
	eq(st.resetEarningsConfirm:IsShown(), false, "confirm starts hidden")

	-- Searchable in Settings search
	local FindMod = W.Mod("UI.Settings.Find")
	local matches = FindMod.match("reset earnings")
	local found = false
	for _, m in ipairs(matches) do
		if m.label == "Reset my earnings" then found = true break end
	end
	ok(found, "Settings search finds 'Reset my earnings'")

	-- Scroll Settings > Driving so the Reset row is visible in the clip
	local function scrollToRow()
		local ct = st.content and st.content:GetTop()
		local rb = st.resetEarningsRow and st.resetEarningsRow:GetBottom()
		local clipH = st.clip and st.clip:GetHeight() or 400
		if ct and rb then
			local target = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, (ct - rb) - clipH + 24))
			st.scrollTarget, st.scroll = target, target
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		end
	end

	-- Cancel leaves WuberDB byte-for-byte untouched
	local function allButLog() local s = copy(W.db) s.log = nil return serialize(s) end -- (a click writes a row in the bug report's log)
	local beforeRaw = allButLog()
	local netCount = spyNet(w, c)
	scrollToRow()
	ok(c:onScreen(row), "Reset row is on screen")
	c:clickOn(row)
	eq(st.resetEarningsConfirm:IsShown(), true, "clicking Reset opens confirm step")
	eq(st.resetEarningsText:GetText(), CONFIRM_TEXT, "exact confirm wording")
	ok(st.resetEarningsYes ~= nil and st.resetEarningsCancel ~= nil, "confirm has Reset and Cancel buttons")
	c:clickOn(st.resetEarningsCancel)
	eq(st.resetEarningsConfirm:IsShown(), false, "Cancel closes confirm step")
	eq(allButLog(), beforeRaw, "Cancel changes nothing in WuberDB")
	eq(netCount(), 0, "Cancel sends nothing")

	-- Build Earnings screen to verify UI refresh after Reset
	UI.ShowDrive("earnings")
	w:advance(0.5)
	local pageBefore = P.words(c, P.page(c))
	UI.OpenSettings("driving")
	w:advance(0.5)
	scrollToRow()
	ok(c:onScreen(row), "Reset row is on screen after reopening Settings")
	c:clickOn(row)
	eq(st.resetEarningsConfirm:IsShown(), true, "confirm opens again")
	local beforeStripped = serialize(stripMoney(W.db))
	c:clickOn(st.resetEarningsYes)
	eq(st.resetEarningsConfirm:IsShown(), false, "Reset closes confirm step")
	eq(netCount(), 0, "Reset sends nothing over network")
	eq(serialize(stripMoney(W.db)), beforeStripped, "UI Reset preserves every non-money field")
	eq(W.db.drive.stats.copper, 0, "UI Reset zeroes stats.copper")
	eq(DR.LogTotals(0, "me").copper, 0, "UI Reset zeroes LogTotals copper")
	eq(DR.cut.gold, 0, "UI Reset zeroes cut.gold")
	local _, todayCopper = D.Today()
	eq(todayCopper, 0, "D.Today reflects 0 after UI Reset")
	UI.CloseSettings(true)
	UI.ShowDrive("earnings")
	w:advance(0.5)
	-- every sum of money the page said before is gone from it, but for the ones she chose herself: what she asks for a ride, tonight's
	-- goal, the target an hour and the place of its slider
	local page = P.words(c, P.page(c))
	local still, was, own = P.sums(page), 0, { ["0g"] = true, ["10g"] = true }
	for _, copper in ipairs({ W.Char().price, W.Char().goal, W.db.drive.opts.target }) do own[W.Money(copper)] = true end
	for sum in pairs(P.sums(pageBefore)) do
		if not own[sum] then
			was = was + 1
			ok(not still[sum], "the Earnings page still says " .. sum .. ": " .. page)
		end
	end
	ok(was >= 3, "control: before the reset the page told of money: " .. pageBefore)
	ok(still["0g"], "and now it says 0g: " .. page)

	-- Closing Settings or switching sections hides an open confirm step and restores the row pill
	UI.OpenSettings("driving")
	w:advance(0.2)
	scrollToRow()
	c:clickOn(row)
	eq(st.resetEarningsConfirm:IsShown(), true, "confirm opens before section switch")
	eq(row:IsShown(), false, "row Reset pill hidden while confirm open")
	UI.OpenSettings("riding")
	w:advance(0.2)
	eq(st.resetEarningsConfirm:IsShown(), false, "switching Settings section hides confirm step")
	eq(row:IsShown(), true, "switching Settings section restores row Reset pill")
	UI.OpenSettings("driving")
	w:advance(0.2)
	scrollToRow()
	c:clickOn(row)
	eq(st.resetEarningsConfirm:IsShown(), true, "confirm opens before CloseSettings")
	UI.CloseSettings(true)
	w:advance(0.2)
	eq(st.resetEarningsConfirm:IsShown(), false, "closing Settings hides confirm step")
	eq(row:IsShown(), true, "closing Settings restores row Reset pill")
	T.clean(w)
end)

test("reset earnings: tenDone cache keeps rides and zeroes copper", function()
	local w, c = seedDriver()
	local W, DR, D = c.W, c.W.Drive, c.W.Driver
	W.Char().drive = true
	W.Drive.SetOpen(true)
	D.Refresh()
	local started = D.StartTenMore()
	eq(started, true, "StartTenMore succeeded")
	D.TenMoreTick(c.env.GetTime() + 700)
	local infoBefore = D.TenMoreInfo()
	ok(infoBefore and infoBefore.mode == "done", "tenDone populated")
	DR.ResetEarnings()
	local infoAfter = D.TenMoreInfo()
	ok(infoAfter and infoAfter.mode == "done", "tenDone stays present")
	eq(infoAfter.copper, 0, "tenDone copper zeroed")
	eq(infoAfter.rides, infoBefore.rides, "tenDone rides preserved")
	T.clean(w)
end)

test("reset earnings: non-driver Mage does not see Reset my earnings in Settings search", function()
	local w = H.NewWorld({})
	local c = w:addClient("Mina Mage", { spot = "Orgrimmar", class = "MAGE", saved = { Wuber = {} } })
	c.W.UI.OpenSettings("riding")
	local FindMod = c.W.Mod("UI.Settings.Find")
	local matches = FindMod.match("reset earnings")
	local found = false
	for _, m in ipairs(matches) do
		if m.label == "Reset my earnings" then found = true break end
	end
	eq(found, false, "Mage without driving role must not see Reset my earnings")
	T.clean(w)
end)

test("reset earnings: post-reset guild ride tip is counted after cutoff", function()
	local w, c = seedDriver()
	local W, DR = c.W, c.W.Drive
	local cust = { name = "Bob", guildHouse = true, price = 0 }
	eq(DR.LogGuildRide(cust, 0), true, "initial guild ride logged")
	DR.ResetEarnings()
	eq(DR.LogTotals(0, "me").copper, 0, "0 after reset")
	eq(DR.LogGuildRide(cust, 50000), true, "post-reset tip on pre-reset guild ride")
	eq(DR.LogTotals(0, "me").copper, 50000, "post-reset guild tip counts")
	eq(DR.LogTotals(0, "me").tips, 50000, "post-reset guild tip counts as tip")
	T.clean(w)
end)

test("reset earnings: trim() shifts earningsReset.ridesN accurately at MAX_LINES", function()
	local w, c, nowT = seedDriver()
	local W, DR = c.W, c.W.Drive
	local cap = DR.LOG_MAX_LINES.rides
	local rides = W.db.drive.log.rides
	-- Fill up to cap - 1 pre-reset lines so pushing 2 post-reset lines forces trim() over cap
	while #rides < cap - 1 do
		rides[#rides + 1] = (nowT - 7200) .. ",10000,Fill,Undercity,t,5000"
	end
	DR.ResetEarnings()
	eq(W.db.drive.log.earningsReset.ridesN, cap - 1, "ridesN recorded at cap - 1")
	eq(DR.LogTotals(0, "me").copper, 0, "all pre-reset rides masked to 0")
	DR.LogRide(12000, "Post1", "t", 10000) -- #rides == cap, no trim yet
	eq(W.db.drive.log.earningsReset.ridesN, cap - 1, "ridesN stays cap - 1 at cap lines")
	DR.LogRide(18000, "Post2", "t", 10000) -- #rides == cap + 1 -> trim drops 1 oldest line
	eq(#rides, cap, "rides trimmed to cap")
	eq(W.db.drive.log.earningsReset.ridesN, cap - 2, "trim decremented ridesN to cap - 2")
	local tot = DR.LogTotals(0, "me")
	eq(tot.copper, 30000, "only the 2 post-reset rides count after trim()")
	eq(tot.tips, 10000, "only the 2 post-reset tips count after trim()")
	T.clean(w)
end)
