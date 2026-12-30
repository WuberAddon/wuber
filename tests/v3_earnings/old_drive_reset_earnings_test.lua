-- Cases taken out of tests/drive/reset_earnings_test.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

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
	s.log = nil -- (3.0.0: the log of the bug report; it is no earnings figure)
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

test("reset earnings: Settings Driving row, search, Cancel no-op, Reset executes and refreshes UI (as drawn)", function()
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
	local earn = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.earnings
	if earn then
		earn.update()
		eq(earn.per:GetText(), "0g", "Earnings per-hour shows 0g after reset")
		ok(earn.numbers.cells.gold.words:GetText() == "0g", "Earnings stats shows 0g after reset")
		earn.range = "all"
		earn.update()
		eq(earn.hero.figure:GetText(), "0g", "Earnings All time shows 0g after reset")
		earn.range = "today"
		earn.update()
		ok(not earn.bestShift:IsShown(), "Earnings Best shift hidden after reset")
	end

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
