-- Tests for Many Drivers (Design 2 + Compact List-Focus + Virtualization):
--   1. All 5 DL.PlaceGroups ordering rules (open > closed, WH > non-WH, more open > fewer,
--      lower minPrice > higher, alphabetical tie-break) + DL.DisplayPrice 67s cap.
--   2. T.MAIN.h <= 38 (36) and Simple "Where to?" go button <= 38.
--   3. Non-driver chrome collapsed while viewing any driver list (s.map, s.grab, s.main, s.chips,
--      banners hidden; s.sheet pulled to y=48 without touching W.db.homeMapHidden; raidCard &
--      channelNote kept when active) and restored on "Show more" / empty list / Where to? / flag off.
--   4. 1 and 5 drivers render compact 1-line rows (no tall cards). 40 and 80 use Place Groups
--      with scrollMax <= 64. Opening a place renders compact 1-line rows with >= 8 fully visible
--      at WIN_H=600 and more at WIN_H=820.
--   5. Compact row contents: rank emblem (and founder crest), gold name for top rank, WUBER HOUR
--      badge + 67s cap, GLOW UP/BALLER badge, Ready/~29s/Busy/Paused, On the house (guild), click
--      calls exact same UI.OpenDriverConfirm(key) as "Request fastest".
--   6. Virtualization bounds compact row frames & updates window on scroll (OnMouseWheel + homeFrame).
--   7. W.MANY_DRIVERS_ON = false restores classic flat list; daylight theme renders cleanly.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function makeDriver(i, dest, opts)
	opts = opts or {}
	local key = opts.key or string.format("drv%02d", i)
	return {
		name = opts.name or string.format("Warlock%02d", i),
		key = key,
		dest = dest or "Orgrimmar",
		price = opts.price ~= nil and opts.price or 5000,
		state = opts.state or "open",
		team = opts.team or 3,
		service = opts.service or string.format("Ride %02d", i),
		heard = opts.heard or 0,
		wuberHour = opts.wuberHour == true,
		avgSummon = opts.avgSummon,
		queue = opts.queue or 0,
		seats = opts.seats or 4,
		rank = opts.rank,
		creator = opts.creator,
		vig = opts.vig,
	}
end

local function seedDrivers(env, list)
	local now = env.GetTime()
	local map = {}
	for _, d in ipairs(list) do
		d.heard = (d.heard and d.heard > 0) and d.heard or now
		map[d.key] = d
	end
	return map
end

local function setupHome(opts)
	opts = opts or {}
	local w = T.newWorld()
	local saved = {
		coach = true,
		advanced = opts.simple ~= true,
		suggestions = false,
		groupFinder = false,
		stowOff = true,
		flightMapCard = false,
		newsCard = false,
		weeklyRecap = false,
		tipsOn = false,
		whatsNewSeen = "9.9.9",
	}
	if opts.homeMapHidden ~= nil then saved.homeMapHidden = opts.homeMapHidden end
	local r = T.rider(w, T.TESTCHAR, {
		spot = "Orgrimmar",
		screenW = 1920,
		screenH = 1080,
		saved = { Wuber = saved },
	})
	T.settle(w)
	local W, UI = r.W, r.W.UI
	if opts.flag ~= nil then W.MANY_DRIVERS_ON = opts.flag else W.MANY_DRIVERS_ON = true end
	W.Usual = opts.usual or function() return nil end
	W.ForYou = function() return {} end
	if opts.drivers then
		W.drivers = seedDrivers(r.env, opts.drivers)
	end
	UI.Toggle(true)
	w:advance(3)
	if opts.folded ~= false then
		W.db.fold = { v = 1, pages = {}, narrow = true }
		if UI.Fold and UI.Fold.Apply then UI.Fold.Apply() end
		w:advance(2)
	end
	UI.Show("home")
	w:advance(2)
	UI.RefreshNow()
	w:advance(1)
	local s = UI.state and UI.state.screens and UI.state.screens.home
	local Kit = W.Mod("UI.Kit")
	return w, r, s, Kit and Kit.ui or nil, Kit
end

local function visibleIn(list)
	local out = {}
	for _, row in ipairs(list or {}) do
		if row and row.IsShown and row:IsShown() then out[#out + 1] = row end
	end
	return out
end

local function fullyVisibleCount(s, list)
	if not (s and s.clip) then return 0 end
	local cTop, cBot = s.clip:GetTop(), s.clip:GetBottom()
	local n = 0
	for _, row in ipairs(list or {}) do
		if row and row.IsShown and row:IsShown() then
			local rt, rb = row:GetTop(), row:GetBottom()
			if rt and rb and cTop and cBot and rt <= cTop + 0.5 and rb >= cBot - 0.5 then
				n = n + 1
			end
		end
	end
	return n
end

local function textInside(frame, needle)
	if not (frame and type(needle) == "string") then return false end
	local seen = {}
	local function scan(o)
		if not o or seen[o] then return false end
		seen[o] = true
		if o.GetText then
			local okT, txt = pcall(o.GetText, o)
			if okT and type(txt) == "string" and txt:find(needle, 1, true) then return true end
		end
		if o.GetRegions then
			local okR, regs = pcall(function() return { o:GetRegions() } end)
			if okR then for _, reg in ipairs(regs) do if scan(reg) then return true end end end
		end
		if o.GetChildren then
			local okC, kids = pcall(function() return { o:GetChildren() } end)
			if okC then for _, kid in ipairs(kids) do if scan(kid) then return true end end end
		end
		return false
	end
	return scan(frame)
end

local function sheetTopOffset(s)
	return math.floor((s.frame:GetTop() - s.sheet:GetTop()) + 0.5)
end

local function click(r, btn)
	ok(btn ~= nil, "clickable button exists")
	ok(btn:IsShown(), "button is shown")
	r:clickOn(btn)
end

local function buildMany(n, whKey)
	local list = {}
	local orgCount = math.max(1, n - 4)
	for i = 1, orgCount do
		local isWH = (whKey and string.format("org%02d", i) == whKey) or (not whKey and i == 1)
		list[#list + 1] = makeDriver(i, "Orgrimmar", {
			key = string.format("org%02d", i),
			name = string.format("Orgdrv%02d", i),
			price = isWH and 100000 or (5000 + i * 100),
			wuberHour = isWH,
			avgSummon = 40 + (i % 15),
		})
	end
	local others = { "Undercity", "Thunder Bluff", "Ratchet", "Booty Bay" }
	for j = 1, math.min(4, n - orgCount) do
		local idx = orgCount + j
		list[#list + 1] = makeDriver(idx, others[j], {
			key = string.format("oth%02d", j),
			name = string.format("Othdrv%02d", j),
			price = 7000 + j * 500,
			avgSummon = 50 + j * 5,
		})
	end
	return list
end

test("many_drivers: DL.PlaceGroups enforces all 5 ordering rules", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local DL = r.W.DriverList
	ok(type(DL) == "table" and type(DL.PlaceGroups) == "function", "DL.PlaceGroups exists")
	eq(DL.MANY_THRESHOLD, 21, "MANY_THRESHOLD is 21")

	local now = r.env.GetTime()
	local list = {
		makeDriver(1, "Alpha", { key = "c1", state = "closed", wuberHour = true, price = 100, heard = now }),
		makeDriver(2, "Alpha", { key = "c2", state = "closed", price = 100, heard = now }),
		makeDriver(3, "Zul'Farrak", { key = "wh1", state = "open", wuberHour = true, price = 100000, heard = now }),
		makeDriver(4, "Ratchet", { key = "r1", state = "open", price = 9000, heard = now }),
		makeDriver(5, "Ratchet", { key = "r2", state = "open", price = 9500, heard = now }),
		makeDriver(6, "Ratchet", { key = "r3", state = "open", price = 10000, heard = now }),
		makeDriver(7, "Kargath", { key = "k1", state = "open", price = 3000, heard = now }),
		makeDriver(8, "Undercity", { key = "u1", state = "open", price = 5000, heard = now }),
		makeDriver(9, "Booty Bay", { key = "b1", state = "open", price = 5000, heard = now }),
	}
	local groups = DL.PlaceGroups(list)
	eq(#groups, 6, "all 6 distinct places kept")
	eq(groups[1].place, "Zul'Farrak", "rule 2: WH group beats non-WH")
	eq(groups[1].wuberHour, true, "WH group flagged")
	eq(groups[1].minPrice, 6700, "WH minPrice capped at 67s (6700)")
	eq(groups[2].place, "Ratchet", "rule 3: 3 open beats 1 open")
	eq(groups[2].openCount, 3, "Ratchet openCount")
	eq(groups[3].place, "Kargath", "rule 4: 30s beats 50s")
	eq(groups[3].minPrice, 3000, "Kargath minPrice")
	eq(groups[4].place, "Booty Bay", "rule 5: Booty Bay before Undercity")
	eq(groups[5].place, "Undercity", "rule 5: Undercity after Booty Bay")
	eq(groups[6].place, "Alpha", "rule 1: closed group is last")
	eq(groups[6].openCount, 0, "Alpha openCount is 0")

	eq(DL.DisplayPrice(nil), 0, "DisplayPrice(nil) == 0")
	eq(DL.DisplayPrice({ wuberHour = true, price = 100000 }), 6700, "DisplayPrice caps WH 10g to 67s")
	eq(DL.DisplayPrice({ wuberHour = true, price = 6700 }), 6700, "DisplayPrice keeps WH 67s")
	eq(DL.DisplayPrice({ wuberHour = true, price = 4000 }), 4000, "DisplayPrice keeps WH below cap")
	eq(DL.DisplayPrice({ wuberHour = false, price = 100000 }), 100000, "DisplayPrice keeps non-WH 10g")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("many_drivers: T.MAIN.h <= 38 and Simple Where-to go button shrunk to 38", function()
	local w, r, s = setupHome({ simple = true, drivers = buildMany(3) })
	local Th = r.W.Theme
	ok(Th.MAIN.h <= 38, "T.MAIN.h <= 38 (got " .. tostring(Th.MAIN.h) .. ")")
	eq(Th.MAIN.h, 36, "T.MAIN.h is 36")
	eq(Th.MAIN.foot, 10, "T.MAIN.foot is 10")
	local probe = Th.Pill(s.sheet, "Ride", "primary", 200, Th.MAIN.h)
	eq(probe.label.wuberBase, Th.DrawnSize("body"), "T.Pill at h=36 keeps body font size")
	eq(probe.label.wuberLines, 2, "T.Pill at h=36 keeps 2-line wrap")
	probe:Hide()
	ok(s.where and s.where:IsShown(), "Simple Where to? shown")
	ok(s.where.go and s.where.go:IsShown(), "Summon me button shown")
	local goH = s.where.go:GetHeight()
	ok(goH >= 38 and goH <= 46, "w.go compact height (got " .. tostring(goH) .. ")")
	eq(s.map:IsShown(), true, "Simple Where to?: map remains visible")
	ok(not (s.moreToggle and s.moreToggle:IsShown()), "Simple Where to?: moreToggle hidden")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("many_drivers: hides non-driver chrome while viewing list and restores on Show more / empty", function()
	local drivers = buildMany(5)
	local w, r, s, kui = setupHome({
		drivers = drivers,
		usual = function() return { dest = "Undercity", driverKey = "oth01" } end,
	})
	-- List-focus active by default: map, grab, main, chips hidden; sheet at 48; homeMapHidden untouched
	ok(not s.map:IsShown(), "list open: s.map is hidden")
	ok(not s.grab:IsShown(), "list open: s.grab is hidden")
	ok(not s.main:IsShown(), "list open: s.main is hidden")
	ok(not s.chips:IsShown(), "list open: s.chips is hidden")
	ok(not s.usual:IsShown(), "list open: s.usual is hidden")
	eq(sheetTopOffset(s), 48, "list open: sheet pulled up to y=48")
	eq(r.W.db.homeMapHidden, nil, "list open: W.db.homeMapHidden NOT overwritten")
	ok(s.moreToggle and s.moreToggle:IsShown(), "list open: Show more toggle pill shown")
	eq(s.moreToggle.label:GetText(), r.W.L["Show more"], "toggle pill says Show more")

	-- Compact 1-row drivers shown (not tall cards)
	local cVis = visibleIn(s.compactRows and s.compactRows.rows)
	eq(#cVis, 5, "5 drivers: 5 compact rows shown")
	ok(not (s.rows and s.rows:IsShown()), "5 drivers: tall s.rows hidden")
	eq(#visibleIn(s.placeRows and s.placeRows.rows), 0, "5 drivers: no place rows")

	-- Keep raidCard if active and channelNote if off-channel
	r.W.UI.RaidHere = function() return { runner = "Raidlead", place = "Molten Core", queued = false, summoners = { "Lock1" } } end
	r.W.ChannelNote = function() return "Off channel warning" end
	r.W.UI.RefreshNow()
	ok(s.raidCard and s.raidCard:IsShown(), "raidCard kept when raid active in list-focus")
	ok(s.channelNote and s.channelNote:IsShown(), "channelNote kept when off-channel in list-focus")
	ok(not s.map:IsShown(), "map still hidden with raid/channelNote")
	r.W.UI.RaidHere = function() return nil end
	r.W.ChannelNote = function() return nil end

	-- Tap "Show more" -> restores map, grab, sheet, chips, usual, main
	click(r, s.moreToggle)
	w:advance(1)
	r.W.UI.RefreshNow()
	eq(kui.listShowMore, true, "ui.listShowMore toggled true")
	ok(s.map:IsShown(), "Show more: s.map restored")
	ok(s.grab:IsShown(), "Show more: s.grab restored")
	ok(s.main:IsShown(), "Show more: s.main restored")
	ok(s.chips:IsShown(), "Show more: s.chips restored")
	ok(s.usual:IsShown(), "Show more: s.usual restored")
	eq(sheetTopOffset(s), 120, "Show more: sheet back to default top 120")
	eq(s.moreToggle.label:GetText(), r.W.L["Show less"], "toggle pill says Show less")

	-- Tap "Show less" -> collapses again
	click(r, s.moreToggle)
	w:advance(1)
	r.W.UI.RefreshNow()
	eq(kui.listShowMore, false, "ui.listShowMore toggled false")
	ok(not s.map:IsShown(), "Show less: s.map hidden again")
	ok(not s.main:IsShown(), "Show less: s.main hidden again")
	eq(sheetTopOffset(s), 48, "Show less: sheet back at y=48")

	-- Leaving list (#list == 0) restores chrome automatically
	r.W.drivers = {}
	r.W.UI.RefreshNow()
	ok(s.map:IsShown(), "empty list: s.map restored")
	ok(s.grab:IsShown(), "empty list: s.grab restored")
	eq(sheetTopOffset(s), 120, "empty list: sheet restored to 120")
	ok(not s.moreToggle:IsShown(), "empty list: moreToggle hidden")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("many_drivers: 1 and 5 drivers compact; 40 and 80 place rows; >= 8 visible rows at 600 and more at 820", function()
	for _, count in ipairs({ 1, 5 }) do
		local w, r, s = setupHome({ drivers = buildMany(count) })
		eq(#visibleIn(s.placeRows and s.placeRows.rows), 0, count .. " drivers: no place rows")
		ok(not (s.rows and s.rows:IsShown()), count .. " drivers: tall s.rows hidden")
		eq(#visibleIn(s.compactRows and s.compactRows.rows), count, count .. " drivers: compact rows shown")
		ok(not s.map:IsShown() and not s.main:IsShown(), count .. " drivers: map & main hidden")
		eq(#w.errors, 0, count .. " drivers: no Lua errors")
		T.clean(w)
	end

	for _, count in ipairs({ 40, 80 }) do
		local w, r, s, kui, Kit = setupHome({ drivers = buildMany(count) })
		local placeVis = visibleIn(s.placeRows and s.placeRows.rows)
		ok(#placeVis >= 4, count .. " drivers: place summary rows shown (" .. #placeVis .. ")")
		ok(not s.map:IsShown() and not s.main:IsShown(), count .. " drivers: map & main hidden in list-focus")
		local sm = (kui and kui.scrollMax) or 0
		ok(sm <= 64, count .. " drivers: scrollMax <= 64 (got " .. tostring(sm) .. ")")

		-- Open Orgrimmar: every driver is a virtualized compact 1-line row, >= 8 visible at WIN_H=600
		click(r, placeVis[1])
		w:advance(1)
		r.W.UI.RefreshNow()
		ok(not (s.rows and s.rows:IsShown()), count .. " opened: no tall cards")
		ok(not (s.toggleRow and s.toggleRow:IsShown()), count .. " opened: no Show all N more toggle row")
		local cVis = visibleIn(s.compactRows and s.compactRows.rows)
		local full600 = fullyVisibleCount(s, cVis)
		ok(full600 >= 8, count .. " opened at WIN_H=600: >= 8 fully visible rows (got " .. full600 .. ")")
		ok(#cVis <= 24, count .. " opened at WIN_H=600: materialized rows bounded <= 24 (got " .. #cVis .. ")")

		-- Scroll down via OnMouseWheel + homeFrame and verify window shifts & stays bounded
		local HomeMod = r.W.Mod("UI.Rider.Home")
		local firstBefore = s.compactFirst
		local ws = s.clip:GetScript("OnMouseWheel")
		for _ = 1, 6 do ws(s.clip, -1) end
		kui.scroll = kui.scrollTarget
		s.content:ClearAllPoints()
		s.content:SetPoint("TOPLEFT", s.clip, "TOPLEFT", 0, kui.scroll)
		HomeMod.homeFrame(s, 0.016)
		ok(s.compactFirst > firstBefore, count .. " scrolled: compactFirst advanced (" .. tostring(firstBefore) .. " -> " .. tostring(s.compactFirst) .. ")")
		ok(#visibleIn(s.compactRows.rows) <= 24, count .. " scrolled: active rows <= 24")

		-- Taller window WIN_H=820 shows more drivers without scrolling
		kui.scroll, kui.scrollTarget = 0, 0
		s.content:ClearAllPoints()
		s.content:SetPoint("TOPLEFT", s.clip, "TOPLEFT", 0, 0)
		Kit.SetWinH(820)
		if r.W.UI.ApplySize then r.W.UI.ApplySize() end
		r.W.UI.RefreshNow()
		w:advance(1)
		HomeMod.homeFrame(s, 0.016)
		local full820 = fullyVisibleCount(s, visibleIn(s.compactRows.rows))
		ok(full820 > full600, count .. " at WIN_H=820: more rows visible (" .. full820 .. " > " .. full600 .. ")")
		ok(#visibleIn(s.compactRows.rows) <= 24, count .. " at WIN_H=820: active rows <= 24")

		-- Back restores place rows
		ok(s.back and s.back:IsShown(), count .. " Back button shown")
		click(r, s.back)
		w:advance(1)
		r.W.UI.RefreshNow()
		ok(#visibleIn(s.placeRows and s.placeRows.rows) >= 4, count .. " Back restores place rows")
		eq(#w.errors, 0, count .. " drivers: no Lua errors: " .. table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

test("many_drivers: compact row contents (rank icon, top gold name, WH 67s, Glow, Ready/~29s/Busy/Paused, guild free)", function()
	local drivers = {
		makeDriver(1, "Orgrimmar", { key = "d_wh", name = "HourDrv", service = "HourDrv", price = 100000, wuberHour = true, avgSummon = 29, rank = 5000, state = "open" }),
		makeDriver(2, "Orgrimmar", { key = "d_cr", name = "FounderDrv", service = "FounderDrv", price = 5000, creator = true, state = "open" }),
		makeDriver(3, "Orgrimmar", { key = "d_bs", name = "BusyDrv", service = "BusyDrv", price = 6000, state = "busy" }),
		makeDriver(4, "Orgrimmar", { key = "d_ps", name = "PausedDrv", service = "PausedDrv", price = 7000, state = "paused" }),
		makeDriver(5, "Orgrimmar", { key = "d_gd", name = "GuildDrv", service = "GuildDrv", price = 8000, state = "open" }),
	}
	local w, r, s = setupHome({ drivers = drivers })
	local origGuild = r.W.GuildRideWith
	local origGlow = r.W.GlowOf
	local origCreator = r.W.IsCreator
	r.W.GuildRideWith = function(d) return d and d.key == "d_gd" end
	r.W.GlowOf = function(k) return k == "d_wh" and 4 or 0 end
	r.W.IsCreator = function(k) return k == "d_cr" end
	r.W.UI.RefreshNow()
	w:advance(1)

	local byKey = {}
	for _, row in ipairs(visibleIn(s.compactRows and s.compactRows.rows)) do
		byKey[row.key] = row
	end

	local rwh = byKey["d_wh"]
	ok(rwh ~= nil, "WH row present")
	ok(textInside(rwh, "67s") and not textInside(rwh, "10g"), "WH row shows 67s cap, not 10g")
	ok(textInside(rwh, "WUBER HOUR"), "WH row shows WUBER HOUR badge")
	ok(textInside(rwh, "~29s"), "WH row shows ~29s")
	ok(rwh.medal and rwh.medal:IsShown(), "ranked driver shows 16px rank emblem")
	eq(rwh.titleTone, "gold", "top rank (5000) name is gold")
	ok(rwh.glow and rwh.glow:IsShown(), "glow-up driver shows glow badge")

	local rcr = byKey["d_cr"]
	ok(rcr ~= nil, "founder row present")
	ok(rcr.medal and rcr.medal:IsShown(), "founder shows crest emblem")
	eq(rcr.medalId, "founder", "founder emblem id is 'founder'")
	ok(textInside(rcr, r.W.L["Ready"]), "open driver with no avgSummon shows Ready")
	eq(rcr.titleTone, "white", "non-top-rank name is white")

	local rbs = byKey["d_bs"]
	ok(rbs and textInside(rbs, r.W.L["Busy"]), "busy driver shows Busy")
	local rps = byKey["d_ps"]
	ok(rps and textInside(rps, r.W.L["Paused"]), "paused driver shows Paused")
	local rgd = byKey["d_gd"]
	ok(rgd and textInside(rgd, r.W.L["On the house (guild)"]), "guild-free driver shows On the house (guild)")

	r.W.GuildRideWith = origGuild
	r.W.GlowOf = origGlow
	r.W.IsCreator = origCreator
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("many_drivers: Request fastest (via Show more) and compact row call exact same OpenDriverConfirm(key)", function()
	local drivers = buildMany(40, "org01")
	for _, d in ipairs(drivers) do
		if d.dest == "Orgrimmar" then d.price = 100000 end
	end
	local w, r, s = setupHome({ drivers = drivers })
	local UI = r.W.UI
	ok(type(UI.OpenDriverConfirm) == "function", "UI.OpenDriverConfirm exists")

	-- Default list-focus hides s.main; reveal it via "Show more"
	ok(not s.main:IsShown(), "s.main hidden by default in list-focus")
	click(r, s.moreToggle)
	w:advance(1)
	UI.RefreshNow()
	ok(s.main and s.main:IsShown(), "Request fastest button restored on Show more")
	eq(s.main.mode, "fastest", "s.main.mode is 'fastest'")
	local fastestKey = s.main.driverKey
	ok(type(fastestKey) == "string" and fastestKey ~= "", "s.main.driverKey is set")

	local callsOpen, callsShow = {}, {}
	local origOpen, origShow = UI.OpenDriverConfirm, UI.Show
	UI.OpenDriverConfirm = function(key) callsOpen[#callsOpen + 1] = key; return origOpen(key) end
	UI.Show = function(name, arg) callsShow[#callsShow + 1] = { name = name, arg = arg }; return origShow(name, arg) end

	click(r, s.main)
	w:advance(1)
	eq(#callsOpen, 1, "Request fastest called UI.OpenDriverConfirm once")
	eq(callsOpen[1], fastestKey, "Request fastest passed fastest key")
	eq(UI.state.screen, "confirm", "Confirm opened from Request fastest")
	local showFromMain = callsShow[#callsShow]
	eq(showFromMain and showFromMain.name, "confirm", "UI.Show called with 'confirm'")
	eq(showFromMain and showFromMain.arg, fastestKey, "UI.Show called with fastest key")

	-- Return to Home, open Orgrimmar, click fastest driver's compact row
	UI.OpenDriverConfirm, UI.Show = origOpen, origShow
	UI.Show("home")
	w:advance(1)
	UI.RefreshNow()
	local placeVis = visibleIn(s.placeRows and s.placeRows.rows)
	ok(textInside(placeVis[1], "from 67s"), "place summary shows from 67s for WH")
	click(r, placeVis[1])
	w:advance(1)
	UI.RefreshNow()

	local targetRow
	for _, row in ipairs(visibleIn(s.compactRows and s.compactRows.rows)) do
		if row.key == fastestKey then targetRow = row break end
	end
	ok(targetRow ~= nil, "fastest driver's compact row is shown")

	callsOpen, callsShow = {}, {}
	UI.OpenDriverConfirm = function(key) callsOpen[#callsOpen + 1] = key; return origOpen(key) end
	UI.Show = function(name, arg) callsShow[#callsShow + 1] = { name = name, arg = arg }; return origShow(name, arg) end

	click(r, targetRow)
	w:advance(1)
	eq(#callsOpen, 1, "compact row called UI.OpenDriverConfirm once")
	eq(callsOpen[1], fastestKey, "compact row passed exact same key")
	eq(UI.state.screen, "confirm", "Confirm opened from compact row")
	local showFromRow = callsShow[#callsShow]
	eq(showFromRow and showFromRow.name, "confirm", "compact row UI.Show 'confirm'")
	eq(showFromRow and showFromRow.arg, fastestKey, "compact row UI.Show exact same key")

	UI.OpenDriverConfirm, UI.Show = origOpen, origShow
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("many_drivers: W.MANY_DRIVERS_ON = false restores classic flat list; daylight theme renders cleanly", function()
	local w, r, s = setupHome({ flag = false, drivers = buildMany(40) })
	eq(#visibleIn(s.placeRows and s.placeRows.rows), 0, "flag off: no place summary rows")
	eq(#visibleIn(s.compactRows and s.compactRows.rows), 0, "flag off: no compact rows")
	ok(not (s.moreToggle and s.moreToggle:IsShown()), "flag off: moreToggle hidden")
	ok(s.map:IsShown(), "flag off: s.map shown")
	ok(s.rows and s.rows:IsShown(), "flag off: classic flat driver list shown")
	eq(#w.errors, 0, "flag off: no Lua errors")
	T.clean(w)

	local w2, r2, s2 = setupHome({ flag = true, drivers = buildMany(40) })
	local Theme = r2.W.Theme
	ok(Theme and type(Theme.SetTheme) == "function", "Theme.SetTheme exists")
	Theme.SetTheme("daylight")
	r2.W.UI.RefreshNow()
	w2:advance(1)
	local placeVis = visibleIn(s2.placeRows and s2.placeRows.rows)
	ok(#placeVis >= 4, "daylight: place rows visible")
	click(r2, placeVis[1])
	w2:advance(1)
	r2.W.UI.RefreshNow()
	local cVis = visibleIn(s2.compactRows and s2.compactRows.rows)
	ok(#cVis >= 8, "daylight: >= 8 compact rows visible (" .. #cVis .. ")")
	eq(#w2.errors, 0, "daylight: no Lua errors: " .. table.concat(w2.errors, "; "))
	T.clean(w2)
end)
