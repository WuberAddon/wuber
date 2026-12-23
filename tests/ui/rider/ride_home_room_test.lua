-- 2.8.1 "more room on Ride home" (UI.Rider.Home, UI.Kit, UI.Rider.Cards, UI.Rider.ListBar, Settings > Riding):
--   1. the map is smaller by default (the sheet starts at Kit's SHEET_TOP, 120, was 170) and at normal size the list's first
--      two driver rows show in full, with "Your usual" and the Ride again button too;
--   2. the handle is real: a click toggles the map, a drag moves the sheet and it slides to the nearer end on release; the
--      choice is ONE saved setting (W.db.homeMapHidden), never changed in combat; Wide has no handle and keeps the choice;
--   3. an older save (no homeMapHidden, no listButtons, a saved sort) opens with the map shown, no Sort and Open now chips and
--      the usual order;
--   4. the Sort and Open now chips are off by default; W.db.listButtons brings them back (the Settings switch: its click probe
--      is in tests/probes2/b20_settings_probes_test.lua);
--   5. "Where to?" is 38 high, the place chips are drawn 26 high in a 32 high click row, and their words fit in nine languages.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local LOCALES = { "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

local function drivers(r, n)
	local list = {
		{ "bob-test", "Bob", "Orgrimmar", 5000 }, { "vex-test", "Vex", "Gadgetzan", 10000 },
		{ "mia-test", "Mia", "Blackrock Mountain", 5000 }, { "ash-test", "Ash", "Undercity", 7000 },
		{ "kel-test", "Kel", "Booty Bay", 8000 },
	}
	local out = {}
	for i = 1, n or 3 do
		local d = list[i]
		if not d then d = { "sam" .. i, "Sam" .. i, "Ratchet", 8000 + i * 100 } end -- (3.0.0: ten and more rows fit)
		out[d[1]] = { name = d[2], key = d[1], dest = d[3], price = d[4], state = "open", team = 3, service = d[2], heard = r.env.GetTime() }
	end
	return out
end

-- Ride home at normal size (1920 x 1080, the window's own height), folded unless opts.wide, with 3 drivers (opts.n)
local function setup(opts)
	opts = opts or {}
	local w = T.newWorld()
	local saved = opts.saved or { coach = true, advanced = true, suggestions = false, groupFinder = false, newsCard = false, weeklyRecap = false, tipsOn = false }
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080, saved = { Wuber = saved },
		locale = opts.locale, languageOn = opts.locale ~= nil and opts.locale ~= "enUS" or nil })
	T.settle(w)
	local W, UI = r.W, r.W.UI
	W.drivers = drivers(r, opts.n)
	W.ForYou = function() return {} end -- stub: no suggestions (the real one reads quests, the hearthstone and guides the fake game has none of)
	if opts.usual then
		W.Usual = function() return { dest = "Undercity", driverKey = "ash-test" } end -- stub: a usual ride (the real one needs weeks of trips)
		W.drivers["ash-test"] = W.drivers["ash-test"] or drivers(r, 4)["ash-test"]
	else
		W.Usual = function() return nil end -- stub: no usual ride (the real one reads the saved trips)
	end
	UI.Toggle(true)
	w:advance(3)
	W.db.fold = { v = 1, pages = {}, narrow = not opts.wide }
	UI.Fold.Apply()
	w:advance(2)
	UI.state.homeList = true
	UI.Show("home")
	w:advance(2)
	UI.RefreshNow()
	w:advance(1)
	return w, r, UI.state.screens.home
end

local function sheetTop(s) return math.floor((s.frame:GetTop() - s.sheet:GetTop()) + 0.5) end

-- the driver rows drawn whole inside the list's clip, top to bottom
local function fullRows(s)
	local n, top, bottom = 0, s.clip:GetTop(), s.clip:GetBottom()
	for _, row in ipairs(s.rows and s.rows.rows or {}) do
		if row ~= s.mapHint and not row.off and row:IsShown() and H.visible(row) then
			local t, b = row:GetTop(), row:GetBottom()
			if t and b and t <= top + 0.5 and b >= bottom - 0.5 then n = n + 1 end
		end
	end
	return n
end

local function kit(r) return r.W.Mod("UI.Kit") end

local function grabPoint(s)
	local rc = H.rect(s.grab)
	return rc.l + rc.w / 2, rc.b + rc.h / 2
end

local function errText(w) local e = w.errors[1] return e and tostring(type(e) == "table" and (e.msg or e.message or e[1]) or e) or "none" end

test("2.8.1 ride home: the map is smaller by default and the first two driver rows show in full", function()
	for _, case in ipairs({ { name = "three drivers" }, { name = "Your usual and Ride again", usual = true } }) do
		local w, r, s = setup({ usual = case.usual })
		eq(kit(r).SHEET_TOP, 120, "the sheet's default top")
		eq(sheetTop(s), 120, case.name .. ": the sheet starts 120 down (the map shows 120, was 170)")
		ok(H.visible(s.grab), case.name .. ": the handle shows")
		if case.usual then ok(H.visible(s.usual) and H.visible(s.main), case.name .. ": Your usual and Ride again show") end
		local n = fullRows(s)
		ok(n >= 2, case.name .. ": at least two driver rows in full (" .. n .. ")")
		eq(#w.errors, 0, case.name .. ": no Lua errors")
	end
end)

test("2.8.1 ride home: a click on the handle hides the map and a second click brings it back, saved", function()
	local w, r, s = setup({ n = 20 })
	local W = r.W
	local shown = fullRows(s)
	local x, y = grabPoint(s)
	local top = r:frameAt(x, y)
	ok(top == s.grab, "the handle is on top at its centre: " .. tostring(top and top.GetDebugName and top:GetDebugName()))
	r:clickOn(s.grab)
	w:advance(0.5)
	eq(W.db.homeMapHidden, true, "saved: hidden (errors: " .. errText(w) .. ")")
	eq(sheetTop(s), kit(r).SHEET_HIDDEN, "the sheet slid up to the hidden top")
	ok(fullRows(s) > shown, "more rows in full with the map hidden (" .. fullRows(s) .. " > " .. shown .. ")")
	ok(H.visible(s.map.zone), "the place pill stays in view above the sheet")
	x, y = grabPoint(s)
	top = r:frameAt(x, y)
	local function desc(f)
		local out = {}
		while f and #out < 6 do
			local rr = H.rect(f)
			out[#out + 1] = tostring(f:GetDebugName()) .. "[" .. tostring(f:GetFrameStrata()) .. "/" .. tostring(f:GetFrameLevel()) .. (rr and (" " .. math.floor(rr.w) .. "x" .. math.floor(rr.h)) or "") .. (f == s.frame and " HOME" or "") .. (f == s.sheet and " SHEET" or "") .. (f == s.map and " MAP" or "") .. "]"
			f = f:GetParent()
		end
		return table.concat(out, " < ")
	end
	ok(top == s.grab, "hidden: the handle is still on top at its centre: " .. (top and desc(top) or "nil") .. " || grab " .. desc(s.grab))
	r:clickOn(s.grab)
	w:advance(0.5)
	eq(W.db.homeMapHidden, nil, "saved: shown (nothing kept)")
	eq(sheetTop(s), 120, "the sheet is back under the map")
	eq(#w.errors, 0, "no Lua errors")
end)

test("2.8.1 ride home: dragging the handle moves the sheet and it slides to the nearer end", function()
	local w, r, s = setup({ n = 5 })
	local W = r.W
	local x, y = grabPoint(s)
	local rs = H.rect(s.sheet)
	local top0 = rs.b + rs.h
	-- a long drag up: over half way, it ends hidden
	r:hold(x, y, 0.05, "LeftButton", function()
		r:moveMouse(x, y + 50)
		w:advance(0.1)
		local rn = H.rect(s.sheet)
		ok(math.abs((rn.b + rn.h) - (top0 + 50)) <= 1, "the sheet's edge follows the mouse while held (" .. (rn.b + rn.h - top0) .. " of 50)")
	end)
	w:advance(0.5)
	eq(W.db.homeMapHidden, true, "a drag up past half way hides the map")
	eq(sheetTop(s), kit(r).SHEET_HIDDEN, "it slid to the hidden top")
	-- a short drag down: under half way, it slides back up
	x, y = grabPoint(s)
	r:hold(x, y, 0.05, "LeftButton", function()
		r:moveMouse(x, y - 20)
		w:advance(0.1)
	end)
	w:advance(0.5)
	eq(W.db.homeMapHidden, true, "a short drag down keeps the map hidden")
	eq(sheetTop(s), kit(r).SHEET_HIDDEN, "back at the hidden top")
	-- a drag down past half way: shown again
	x, y = grabPoint(s)
	r:hold(x, y, 0.05, "LeftButton", function()
		r:moveMouse(x, y - 60)
		w:advance(0.1)
	end)
	w:advance(0.5)
	eq(W.db.homeMapHidden, nil, "a drag down past half way shows the map")
	eq(sheetTop(s), 120, "the sheet is back under the map")
	-- a wobble under 4 is a click
	x, y = grabPoint(s)
	r:hold(x, y, 0.05, "LeftButton", function()
		r:moveMouse(x, y + 2)
		w:advance(0.1)
	end)
	w:advance(0.5)
	eq(W.db.homeMapHidden, true, "a press that moved under 4 is a click: hidden")
	eq(#w.errors, 0, "no Lua errors")
end)

test("2.8.1 ride home: the handle does nothing in combat, and combat mid-drag puts the sheet back", function()
	local w, r, s = setup({})
	local W = r.W
	r.player.combat = true
	r:clickOn(s.grab)
	w:advance(0.5)
	eq(W.db.homeMapHidden, nil, "no change in combat")
	eq(sheetTop(s), 120, "the sheet stays")
	r.player.combat = false
	local x, y = grabPoint(s)
	r:hold(x, y, 0.05, "LeftButton", function()
		r:moveMouse(x, y + 30)
		w:advance(0.1)
		r.player.combat = true
		w:advance(0.1)
	end)
	w:advance(0.5)
	eq(W.db.homeMapHidden, nil, "combat mid-drag: nothing saved")
	eq(sheetTop(s), 120, "combat mid-drag: the sheet is back where it was")
	r.player.combat = false
	eq(#w.errors, 0, "no Lua errors")
end)

test("2.8.1 ride home: Wide has no handle and keeps the choice for the next fold", function()
	local w, r, s = setup({ wide = true, saved = { coach = true, advanced = true, suggestions = false, groupFinder = false, newsCard = false, weeklyRecap = false, tipsOn = false, homeMapHidden = true } })
	local W = r.W
	ok(s.wide, "the ride page is unfolded")
	ok(not H.visible(s.grab), "no handle in Wide")
	eq(sheetTop(s), 16, "Wide: the sheet starts at 16, the map in its own pane")
	ok(fullRows(s) >= 2, "Wide: two rows in full")
	eq(W.db.homeMapHidden, true, "the choice is kept")
	W.db.fold.narrow = true
	r.W.UI.Fold.Apply()
	w:advance(2)
	r.W.UI.RefreshNow()
	w:advance(0.5)
	ok(not s.wide and H.visible(s.grab), "folded again: the handle is back")
	eq(sheetTop(s), kit(r).SHEET_HIDDEN, "folded again: the map is still hidden")
	eq(#w.errors, 0, "no Lua errors")
end)

test("2.8.1 upgrade: a 2.8.0 save opens with the map shown, no Sort and Open now chips and the usual order", function()
	local old = { coach = true, advanced = true, suggestions = false, groupFinder = false, newsCard = false, weeklyRecap = false, tipsOn = false, ui = { driverSort = "best" } }
	local w, r, s = setup({ saved = old })
	local W = r.W
	local LB = W.Mod("UI.Rider.ListBar")
	eq(W.db.homeMapHidden, nil, "no map setting was made")
	eq(W.db.listButtons, nil, "no chips setting was made")
	eq(sheetTop(s), 120, "the map is shown, at the smaller size")
	ok(not (s.listBar and s.listBar:IsShown()), "no Sort and Open now chips")
	eq(LB.Order(), "best", "best while the chips are off")
	eq(W.db.ui.driverSort, "best", "the saved sort is kept for when they come back")
	-- the saved hidden map opens hidden after a reload
	local w2, r2, s2 = setup({ saved = { coach = true, advanced = true, suggestions = false, groupFinder = false, newsCard = false, weeklyRecap = false, tipsOn = false, homeMapHidden = true } })
	eq(sheetTop(s2), kit(r2).SHEET_HIDDEN, "a saved hidden map opens hidden")
	eq(#w.errors + #w2.errors, 0, "no Lua errors")
end)

test("2.8.1 ride home: Sort and Open now are off by default; W.db.listButtons brings them back", function()
	local w, r, s = setup({ n = 4 })
	local W, UI = r.W, r.W.UI
	local LB = W.Mod("UI.Rider.ListBar")
	ok(not (s.listBar and s.listBar:IsShown()), "off by default")
	eq(#r:findText("Sort:", false, true), 0, "no Sort chip on screen")
	LB.SetFreeOnly(true)
	W.drivers["bob-test"].state = "busy"
	W.drivers["bob-test"].queue = 2
	UI.RefreshNow()
	w:advance(0.5)
	eq(LB.FreeOnly(), false, "a hidden Open now never filters the list")
	ok(#r:findText("Bob", false, true) > 0, "the busy driver is still listed")
	W.db.listButtons = true
	UI.RefreshNow()
	w:advance(0.5)
	ok(s.listBar and s.listBar:IsShown(), "on: the chips show")
	ok(#r:findText("Sort: Best", false, true) > 0, "on: the Sort chip reads Sort: Best")
	ok(LB.FreeOnly(), "on: Open now (still on this session) filters again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("2.8.1 ride home: Where to? is 36 high, the place chips are drawn 26 in a 32 high row, and the words fit in nine languages", function()
	for _, loc in ipairs(LOCALES) do
		local w, r, s = setup({ locale = loc })
		eq(math.floor(s.search:GetHeight() + 0.5), 36, loc .. ": Where to? height")
		ok(not s.search.hint:IsTruncated(), loc .. ": the Where to? words fit")
		local shown = 0
		for _, c in ipairs(s.chips.list) do
			if c:IsShown() then
				shown = shown + 1
				ok(c:GetHeight() >= 32, loc .. ": a chip takes clicks over 32 (" .. c:GetHeight() .. ")")
				eq(math.floor(c.tag:GetHeight() + 0.5), 26, loc .. ": a chip is drawn 26 high")
				ok(not c.tag.label:IsTruncated(), loc .. ": the chip's words fit: " .. tostring(c.tag.label:GetText()))
				ok(c.tag.label:GetStringHeight() <= c.tag:GetHeight(), loc .. ": the chip's words fit its height")
			end
		end
		ok(shown >= 2, loc .. ": the place chips show (" .. shown .. ")")
		-- the chips end above the heading, the search above the chips
		ok(s.search:GetBottom() >= s.chips:GetTop() - 0.5, loc .. ": Where to? ends above the chips")
		ok(s.chips:GetBottom() >= s.header:GetTop() - 0.5, loc .. ": the chips end above the heading")
		eq(#w.errors, 0, loc .. ": no Lua errors")
	end
end)
