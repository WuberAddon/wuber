-- Tests for Many Drivers (Design 2):
--   1. All 5 DL.PlaceGroups ordering rules (open > closed, WH > non-WH, more open > fewer,
--      lower minPrice > higher, alphabetical tie-break) with assertions that fail if any rule is removed.
--   2. Driver counts: 1 driver (flat), 5 drivers (flat), 40 drivers (place rows, scrollMax <= 64),
--      80 drivers (place rows, scrollMax <= 64).
--   3. Claude Note #1: WUBER HOUR driver (wuberHour = true, price = 100000 or 6700 or nil) shows 67s
--      on full card, compact row (when expanded), AND place summary ("from 67s").
--   4. Claude Note #2: Spy on UI.OpenDriverConfirm and UI.Show; click "Request fastest" AND click
--      that same driver's own card -> assert BOTH call the exact same function with the exact same
--      ("confirm", driver.key) arguments and open Confirm for that driver.
--   5. W.MANY_DRIVERS_ON = false restores flat list, and T.SetTheme("daylight") renders cleanly.
--   6. Opening a place row shows 3 full cards + toggle row ("Show all %d more" / "Show fewer"),
--      expanding compact rows (4..#list), and Back clears filter and restores place summary rows.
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
	}
end

local function seedDrivers(env, list)
	local now = env.GetTime()
	local map = {}
	for i, d in ipairs(list) do
		d.heard = (d.heard and d.heard > 0) and d.heard or now
		map[d.key] = d
	end
	return map
end

local function setupHome(opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		spot = "Orgrimmar",
		screenW = 1920,
		screenH = 1080,
		saved = { Wuber = { coach = true, advanced = true, suggestions = false, groupFinder = false, stowOff = true, flightMapCard = false, newsCard = false, weeklyRecap = false, tipsOn = false, whatsNewSeen = "9.9.9" } },
	})
	T.settle(w)
	local W, UI = r.W, r.W.UI
	if opts.flag ~= nil then W.MANY_DRIVERS_ON = opts.flag end
	W.Usual = function() return nil end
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
	return w, r, s, Kit and Kit.ui or nil
end

local function visibleIn(list)
	local out = {}
	for _, row in ipairs(list or {}) do
		if row and row.IsShown and row:IsShown() then out[#out + 1] = row end
	end
	return out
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

local function scrollIntoView(s, kui, frame)
	if not (s and s.content and s.clip and kui and frame) then return end
	local sm = kui.scrollMax or 0
	local pos = math.min(sm, 180)
	if pos > 0 then
		kui.scroll = pos
		kui.scrollTarget = pos
		s.content:ClearAllPoints()
		s.content:SetPoint("TOPLEFT", s.clip, "TOPLEFT", 0, pos)
	end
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
	eq(DL.MANY_THRESHOLD, 10, "MANY_THRESHOLD is 10")

	local now = r.env.GetTime()
	local list = {
		-- Closed place (must be LAST regardless of WH/count/price/name)
		makeDriver(1, "Alpha", { key = "c1", state = "closed", wuberHour = true, price = 100, heard = now }),
		makeDriver(2, "Alpha", { key = "c2", state = "closed", price = 100, heard = now }),
		-- Open, WH=true, 1 open, 67s (beats non-WH even with more open drivers)
		makeDriver(3, "Zul'Farrak", { key = "wh1", state = "open", wuberHour = true, price = 100000, heard = now }),
		-- Open, WH=false, 3 open (beats 2 open)
		makeDriver(4, "Ratchet", { key = "r1", state = "open", price = 9000, heard = now }),
		makeDriver(5, "Ratchet", { key = "r2", state = "open", price = 9500, heard = now }),
		makeDriver(6, "Ratchet", { key = "r3", state = "open", price = 10000, heard = now }),
		-- Open, WH=false, 1 open, cheaper (30s) beats 50s
		makeDriver(7, "Kargath", { key = "k1", state = "open", price = 3000, heard = now }),
		-- Open, WH=false, 1 open, same price (50s), alphabetical: "Booty Bay" before "Undercity"
		makeDriver(8, "Undercity", { key = "u1", state = "open", price = 5000, heard = now }),
		makeDriver(9, "Booty Bay", { key = "b1", state = "open", price = 5000, heard = now }),
	}
	local groups = DL.PlaceGroups(list)
	eq(#groups, 6, "all 6 distinct places kept")

	-- Rule 2: WH > non-WH
	eq(groups[1].place, "Zul'Farrak", "rule 2: WH group beats non-WH even with fewer drivers")
	eq(groups[1].wuberHour, true, "WH group flagged")
	eq(groups[1].minPrice, 6700, "Claude Note #1: WH minPrice capped at 67s (6700)")
	-- Rule 3: more open > fewer
	eq(groups[2].place, "Ratchet", "rule 3: 3 open beats 1 open")
	eq(groups[2].openCount, 3, "Ratchet openCount")
	-- Rule 4: lower minPrice > higher
	eq(groups[3].place, "Kargath", "rule 4: 30s beats 50s at same openCount")
	eq(groups[3].minPrice, 3000, "Kargath minPrice")
	-- Rule 5: alphabetical tie-break
	eq(groups[4].place, "Booty Bay", "rule 5: Booty Bay before Undercity alphabetically")
	eq(groups[5].place, "Undercity", "rule 5: Undercity after Booty Bay")
	-- Rule 1: open > closed
	eq(groups[6].place, "Alpha", "rule 1: closed group is last despite WH/count/price/name")
	eq(groups[6].openCount, 0, "Alpha openCount is 0")

	-- Verify DL.DisplayPrice handles nil, high WH price, normal WH price, non-WH price, non-table
	eq(DL.DisplayPrice(nil), 0, "DisplayPrice(nil) == 0")
	eq(DL.DisplayPrice({ wuberHour = true, price = 100000 }), 6700, "DisplayPrice caps WH 10g to 67s")
	eq(DL.DisplayPrice({ wuberHour = true, price = 6700 }), 6700, "DisplayPrice keeps WH 67s")
	eq(DL.DisplayPrice({ wuberHour = true, price = 4000 }), 4000, "DisplayPrice keeps WH below cap")
	eq(DL.DisplayPrice({ wuberHour = false, price = 100000 }), 100000, "DisplayPrice keeps non-WH 10g")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("many_drivers: 1 and 5 drivers stay flat; 40 and 80 use place summary rows with scrollMax <= 64", function()
	for _, count in ipairs({ 1, 5 }) do
		local w, r, s, kui = setupHome({ drivers = buildMany(count) })
		local placeVis = visibleIn(s and s.placeRows and s.placeRows.rows)
		eq(#placeVis, 0, count .. " drivers: no place summary rows")
		ok(s and s.rows and s.rows:IsShown(), count .. " drivers: flat driver rows shown")
		eq(#w.errors, 0, count .. " drivers: no Lua errors")
		T.clean(w)
	end

	for _, count in ipairs({ 40, 80 }) do
		local w, r, s, kui = setupHome({ drivers = buildMany(count) })
		local placeVis = visibleIn(s and s.placeRows and s.placeRows.rows)
		ok(#placeVis >= 4, count .. " drivers: place summary rows shown (" .. #placeVis .. ")")
		local sm = (kui and kui.scrollMax) or 0
		ok(sm <= 64, count .. " drivers: scrollMax <= 64 (got " .. tostring(sm) .. ")")
		eq(#w.errors, 0, count .. " drivers: no Lua errors")
		T.clean(w)
	end
end)

test("many_drivers: Claude Note #1 - WUBER HOUR driver shows 67s on place summary, full card, and compact row", function()
	local drivers = buildMany(40, "org05")
	for _, d in ipairs(drivers) do
		if d.dest == "Orgrimmar" then d.price = 100000 end
	end
	-- Put 3 WH drivers in positions 1..3 (full cards) and a 4th WH driver in position 6 (compact row 4+)
	for _, idx in ipairs({ 1, 2, 3 }) do
		drivers[idx].wuberHour = true
		drivers[idx].price = 100000
		drivers[idx].avgSummon = 25 + idx
	end
	drivers[1].name = "HourFull"
	drivers[6].wuberHour = true
	drivers[6].price = 100000
	drivers[6].name = "ZzzCompact"
	drivers[6].service = "ZzzCompact"
	drivers[6].avgSummon = 90

	local w, r, s, kui = setupHome({ drivers = drivers })
	local placeVis = visibleIn(s and s.placeRows and s.placeRows.rows)
	ok(#placeVis >= 1, "place summary rows visible")
	local foundFrom67 = false
	for _, row in ipairs(placeVis) do
		if textInside(row, "from 67s") or textInside(row, "67s") then foundFrom67 = true end
	end
	ok(foundFrom67, "place summary shows 'from 67s' for WUBER HOUR place")

	-- Open Orgrimmar
	local orgRow = placeVis[1]
	click(r, orgRow)
	w:advance(2)
	r.W.UI.RefreshNow()
	w:advance(1)

	-- Full card 1..3 should show 67s (not 10g)
	ok(textInside(s.rows, "67s"), "full card shows 67s for WH driver with price=100000")
	ok(not textInside(s.rows, "10g"), "full card does not show 10g for WH driver")

	-- Expand compact rows via toggle row
	local toggle = s and s.toggleRow
	ok(toggle and toggle:IsShown(), "toggle row ('Show all N more') is shown")
	scrollIntoView(s, kui, toggle)
	click(r, toggle)
	w:advance(1)
	r.W.UI.RefreshNow()
	w:advance(1)

	local compactVis = visibleIn(s and s.compactRows and s.compactRows.rows)
	ok(#compactVis > 0, "compact rows visible after expand")
	local foundCompact67 = false
	for _, crow in ipairs(compactVis) do
		if textInside(crow, "ZzzCompact") then
			ok(textInside(crow, "67s"), "compact WH row shows 67s")
			ok(not textInside(crow, "10g"), "compact WH row does not show 10g")
			foundCompact67 = true
		end
	end
	ok(foundCompact67, "found ZzzCompact in compact rows")

	-- Collapse back via toggle row ("Show fewer")
	scrollIntoView(s, kui, toggle)
	click(r, toggle)
	w:advance(1)
	r.W.UI.RefreshNow()
	eq(#visibleIn(s and s.compactRows and s.compactRows.rows), 0, "compact rows hidden after collapse")

	-- Back restores place summary rows
	ok(s.back and s.back:IsShown(), "Back button shown when viewing filtered place")
	click(r, s.back)
	w:advance(1)
	r.W.UI.RefreshNow()
	ok(#visibleIn(s and s.placeRows and s.placeRows.rows) >= 4, "Back restores place summary rows")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("many_drivers: Claude Note #2 - Request fastest and driver card call exact same OpenDriverConfirm(key)", function()
	local drivers = buildMany(40)
	local w, r, s, kui = setupHome({ drivers = drivers })
	local UI = r.W.UI
	ok(type(UI.OpenDriverConfirm) == "function", "UI.OpenDriverConfirm exists")

	local callsOpen, callsShow = {}, {}
	local origOpen = UI.OpenDriverConfirm
	local origShow = UI.Show
	UI.OpenDriverConfirm = function(key)
		callsOpen[#callsOpen + 1] = key
		return origOpen(key)
	end
	UI.Show = function(name, arg)
		callsShow[#callsShow + 1] = { name = name, arg = arg }
		return origShow(name, arg)
	end

	-- Click "Request fastest" CTA
	ok(s.main and s.main:IsShown(), "Request fastest button is shown")
	eq(s.main.mode, "fastest", "s.main.mode is 'fastest'")
	local fastestKey = s.main.driverKey
	ok(type(fastestKey) == "string" and fastestKey ~= "", "s.main.driverKey is set")
	click(r, s.main)
	w:advance(1)
	eq(#callsOpen, 1, "Request fastest called UI.OpenDriverConfirm once")
	eq(callsOpen[1], fastestKey, "Request fastest passed fastest driver key")
	eq(UI.state.screen, "confirm", "Confirm screen opened from Request fastest")
	local showFromMain = callsShow[#callsShow]
	eq(showFromMain and showFromMain.name, "confirm", "UI.Show called with 'confirm'")
	eq(showFromMain and showFromMain.arg, fastestKey, "UI.Show called with fastest key")

	-- Go back to home, open Orgrimmar, click that same driver's card
	UI.OpenDriverConfirm = origOpen
	UI.Show = origShow
	UI.Show("home")
	w:advance(1)
	UI.RefreshNow()
	local placeVis = visibleIn(s and s.placeRows and s.placeRows.rows)
	click(r, placeVis[1])
	w:advance(1)
	UI.RefreshNow()

	local card = kui and kui.cards and kui.cards[fastestKey]
	ok(card and card:IsShown(), "fastest driver's own card is shown")

	callsOpen, callsShow = {}, {}
	UI.OpenDriverConfirm = function(key)
		callsOpen[#callsOpen + 1] = key
		return origOpen(key)
	end
	UI.Show = function(name, arg)
		callsShow[#callsShow + 1] = { name = name, arg = arg }
		return origShow(name, arg)
	end

	click(r, card)
	w:advance(1)
	eq(#callsOpen, 1, "driver card called UI.OpenDriverConfirm once")
	eq(callsOpen[1], fastestKey, "driver card passed exact same key")
	eq(UI.state.screen, "confirm", "Confirm screen opened from driver card")
	local showFromCard = callsShow[#callsShow]
	eq(showFromCard and showFromCard.name, "confirm", "driver card UI.Show called with 'confirm'")
	eq(showFromCard and showFromCard.arg, fastestKey, "driver card UI.Show called with exact same key")

	UI.OpenDriverConfirm = origOpen
	UI.Show = origShow
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("many_drivers: W.MANY_DRIVERS_ON = false restores flat list; daylight theme renders cleanly", function()
	local w, r, s, kui = setupHome({ flag = false, drivers = buildMany(40) })
	eq(#visibleIn(s and s.placeRows and s.placeRows.rows), 0, "flag off: no place summary rows")
	eq(#visibleIn(s and s.compactRows and s.compactRows.rows), 0, "flag off: no compact rows")
	ok(not (s and s.toggleRow and s.toggleRow:IsShown()), "flag off: toggle row hidden")
	ok(s and s.rows and s.rows:IsShown(), "flag off: flat driver list shown")
	eq(#w.errors, 0, "flag off: no Lua errors")
	T.clean(w)

	local w2, r2, s2, kui2 = setupHome({ flag = true, drivers = buildMany(40) })
	local Theme = r2.W.Theme
	ok(Theme and type(Theme.SetTheme) == "function", "Theme.SetTheme exists")
	Theme.SetTheme("daylight")
	r2.W.UI.RefreshNow()
	w2:advance(1)
	local placeVis = visibleIn(s2 and s2.placeRows and s2.placeRows.rows)
	ok(#placeVis >= 4, "daylight: place rows still visible")
	click(r2, placeVis[1])
	w2:advance(1)
	r2.W.UI.RefreshNow()
	if s2 and s2.toggleRow and s2.toggleRow:IsShown() then
		scrollIntoView(s2, kui2, s2.toggleRow)
		click(r2, s2.toggleRow)
		w2:advance(1)
		r2.W.UI.RefreshNow()
	end
	ok(#visibleIn(s2 and s2.compactRows and s2.compactRows.rows) > 0, "daylight: compact rows render after expand")
	eq(#w2.errors, 0, "daylight: no Lua errors: " .. table.concat(w2.errors, "; "))
	T.clean(w2)
end)
