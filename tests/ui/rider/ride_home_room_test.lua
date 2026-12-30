-- "More room on Ride home" (2.8.1), asked again on the page of 3.0.0:
--   1. in the narrow window the list has the whole page: no map strip, no handle, whatever an older version saved about them
--      (W.db.homeMapHidden is not read any more); the first two driver rows show in full, with the Ride again button too;
--   2. in the wide window the map stands in a pane of its own beside the list;
--   3. an older save opens with no Sort and Open now chips and the usual order;
--   4. the Sort and Open now chips are off by default; W.db.listButtons brings them back (the Settings switch: its click probe
--      is in tests/probes2/b20_settings_probes_test.lua);
--   5. "Where to?" is 38 high, the place chips are drawn 26 high in a 32 high click row, and their words fit in nine languages.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local named = dofile(T.dir .. "/v3_home/named.lua") -- (what the parts of the list are called, before and after the new list is joined)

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
	local saved = opts.saved or { coach = true, advanced = true, suggestions = false, groupFinder = false, weeklyRecap = false, tipsOn = false }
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
	UI.state.screens.home.cards = UI.state.cards
	return w, r, UI.state.screens.home
end

-- the driver rows drawn whole inside the list's clip, top to bottom
local function fullRows(s)
	local n, top, bottom = 0, s.clip:GetTop(), s.clip:GetBottom()
	for _, d in ipairs(s.data.list) do
		local row = s.cards[d.key]
		if row and H.visible(row) then
			local t, b = row:GetTop(), row:GetBottom()
			if t and b and t <= top + 0.5 and b >= bottom - 0.5 then n = n + 1 end
		end
	end
	return n
end

-- the map of here, if it was ever made, shows nothing
local function noMap(s, when) ok(not (s.map and H.visible(s.map)), when .. ": no map on the page") end

test("2.8.1 ride home: the narrow list has the whole page, and the first two driver rows show in full", function()
	for _, case in ipairs({ { name = "three drivers" }, { name = "Ride again", usual = true } }) do
		local w, r, s = setup({ usual = case.usual })
		noMap(s, case.name)
		if case.usual then ok(H.visible(s.main) and s.main.mode == "usual", case.name .. ": Ride again shows") end
		local n = fullRows(s)
		ok(n >= 2, case.name .. ": at least two driver rows in full (" .. n .. ")")
		eq(#w.errors, 0, case.name .. ": no Lua errors")
	end
end)

test("2.8.1 ride home: what an older version saved about its map changes nothing, narrow or wide", function()
	for _, hidden in ipairs({ true, false }) do
		local w, r, s = setup({ wide = true, saved = { coach = true, advanced = true, suggestions = false, groupFinder = false,
			weeklyRecap = false, tipsOn = false, homeMapHidden = hidden or nil } })
		local W = r.W
		ok(s.wide, "the ride page is unfolded")
		W.Mod("UI.Rider.WorldMap").Show("here")
		w:advance(0.5)
		ok(H.visible(s.map), "Wide: the map of here stands in its own pane")
		ok(s.map:GetLeft() >= s.clip:GetRight() - 0.5, "beside the list, not over it")
		ok(fullRows(s) >= 2, "Wide: two rows in full")
		W.db.fold.narrow = true
		W.UI.Fold.Apply()
		w:advance(2)
		W.UI.RefreshNow()
		w:advance(0.5)
		ok(not s.wide, "folded again")
		noMap(s, "folded again")
		ok(fullRows(s) >= 2, "folded again: two rows in full")
		eq(#w.errors, 0, "no Lua errors")
	end
end)

test("2.8.1 upgrade: a 2.8.0 save opens with no Sort and Open now chips and the usual order", function()
	local old = { coach = true, advanced = true, suggestions = false, groupFinder = false, weeklyRecap = false, tipsOn = false, ui = { driverSort = "best" } }
	local w, r, s = setup({ saved = old })
	local W = r.W
	local LB = W.Mod("UI.Rider.ListBar")
	eq(W.db.homeMapHidden, nil, "no map setting was made")
	eq(W.db.listButtons, nil, "no chips setting was made")
	ok(not (s.listBar and s.listBar:IsShown()), "no Sort and Open now chips")
	eq(LB.Order(), "best", "best while the chips are off")
	eq(W.db.ui.driverSort, "best", "the saved sort is kept for when they come back")
	eq(#w.errors, 0, "no Lua errors")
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
	named(W)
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
		-- the heading, the search and the chips stand one under the other
		ok(s.search:GetBottom() >= s.chips:GetTop() - 0.5, loc .. ": Where to? ends above the chips")
		ok(s.header:GetBottom() >= s.search:GetTop() - 0.5, loc .. ": the heading ends above Where to?")
		named(r.W)
		ok(s.chips:GetBottom() >= s.rows:GetTop() - 0.5, loc .. ": the chips end above the drivers")
		eq(#w.errors, 0, loc .. ": no Lua errors")
	end
end)
