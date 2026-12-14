-- Layout scenes for Stowaways (2.7.0: UI.Stow.Card, Stage, List). The day's spots, what is picked up and the open
-- drivers are stubs for the shot only (L.PhotoReset puts them back), and the game pages show the demo creature, which is
-- never saved. Installed by tests/layout/extra_screens.lua at its end.
--   stow_shelf          the shelf: one here (Pick it up), the rare one and one across the sea (Find a summon, a driver)
--   stow_stage_lift     Give it a lift
--   stow_stage_address  Repeat the address
--   stow_payoff         the end of the payoff: picked up, the count, the joke
--   stow_list           the Passenger list: two picked up, six still shadows
--   stow_list_none      nothing picked up: the eight hints
--   stow_list_all       all eight picked up: the bios and the lines
--   stow_list_more_1..6 the list further down (all eight, then nobody), from a later creature
--   stow_shelf_why      the shelf's reasons (indoors, on a taxi, in a fight) and the three rarities, one spot the second one
--   stow_shelf_far      the shelf while the game is still finding you, and across the sea
--   stow_shelf_done     one spot today, picked up: all done, when the next one comes
--   stow_lines_1..8     the game's words and each creature's pickup and miss lines, in the payoff's own width and styles
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

local SPOTS = {
	{ id = "c1", creature = "s2", rarity = "common", place = "The Barrens", kind = "zone" },
	{ id = "r", creature = "s8", rarity = "rare", place = "Gadgetzan", kind = "town" },
	{ id = "c2", creature = "s1", rarity = "common", place = "Booty Bay", kind = "town" },
}

function X.install(L, W)
	local added = {}
	local okS, Stowaways = pcall(W.Mod, "Stow.Core")
	if not (okS and type(Stowaways) == "table" and type(Stowaways.OpenShelf) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function stage(w)
		w.db.coach = true
		local okc, Coach = pcall(w.Mod, "UI.Coach")
		if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
		for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly" }) do
			local okm, M = pcall(w.Mod, name)
			if okm and type(M) == "table" and type(M.Hide) == "function" then pcall(M.Hide) end
		end
		if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, true) end
		local S = w.Stow
		if type(S.HideDemo) == "function" then pcall(S.HideDemo) end
		shotStub(S, "IsOn", function() return true end)
		shotStub(S, "Spots", function(day, side)
			local out = {}
			for i, s in ipairs(SPOTS) do
				out[i] = { id = s.id, creature = s.creature, rarity = s.rarity, place = s.place, kind = s.kind,
					from = day * 86400, to = (day + 1) * 86400 }
			end
			return { day = day, side = side, slots = out }
		end)
		shotStub(S, "Got", function() return false end)
		shotStub(S, "Here", function(spot)
			if spot.place == "The Barrens" then return { here = true, bars = 5 } end
			if spot.place == "Gadgetzan" then return { here = false, bars = 3, yards = 2400 } end
			return { here = false, bars = 0, reason = "continent" }
		end)
		if type(w.DriverList) == "table" then
			shotStub(w.DriverList, "OpenFor", function() return { { name = "Zarandilel", price = 50000 } } end)
		end
	end
	local function scene(id, title, run)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "rider", title = title,
			run = function(w)
				local S = w.Stow
				if type(S) ~= "table" or type(S.OpenShelf) ~= "function" then return "Stowaways' screens are not there" end
				stage(w)
				return run(w, S)
			end,
			hide = function(w)
				local S = w and w.Stow
				if type(S) == "table" and type(S.HideDemo) == "function" then pcall(S.HideDemo) end
				if w and w.UI and type(w.UI.Show) == "function" then pcall(w.UI.Show, "home") end
			end }
		added[#added + 1] = id
	end
	scene("stow_shelf", "Stowaways: the shelf, one here and two elsewhere", function(_, S)
		if not S.OpenShelf() then return "the shelf did not open" end
		S.RefreshShelf()
		return true
	end)
	scene("stow_stage_lift", "Stowaways: Give it a lift", function(_, S)
		return S.ShowDemo("lift") and true or "the stage did not open"
	end)
	scene("stow_stage_address", "Stowaways: Repeat the address", function(_, S)
		return S.ShowDemo("address") and true or "the stage did not open"
	end)
	scene("stow_payoff", "Stowaways: picked up, the count and the joke", function(_, S)
		return S.ShowDemo("done") and true or "the stage did not open"
	end)
	scene("stow_list", "Stowaways: the Passenger list, two picked up", function(w, S)
		local got = {
			s1 = { n = 2, first = 1, where = "Ratchet", best = 75, clean = true },
			s2 = { n = 1, first = 1, where = "The Barrens", best = 90 },
		}
		shotStub(S, "Entry", function(id) return got[id] end)
		shotStub(S, "Count", function() return 2, 8 end)
		if not S.OpenList() then return "the list did not open" end
		return true
	end)
	local function listWith(entry, got)
		return function(_, S)
			shotStub(S, "Entry", entry)
			shotStub(S, "Count", function() return got, 8 end)
			if not S.OpenList() then return "the list did not open" end
			return true
		end
	end
	scene("stow_list_none", "Stowaways: the Passenger list, nobody yet", listWith(function() return nil end, 0))
	local function all() return { n = 1, first = 1, where = "Ratchet", best = 75 } end
	scene("stow_list_all", "Stowaways: the Passenger list, all eight", listWith(all, 8))
	-- the entries further down the list, brought to the top (the page scrolls)
	local more = { { 3, all, 8 }, { 4, all, 8 }, { 6, all, 8 }, { 7, all, 8 },
		{ 4, function() return nil end, 0 }, { 6, function() return nil end, 0 } }
	for part, m in ipairs(more) do
		local from = m[1]
		scene("stow_list_more_" .. part, "Stowaways: the Passenger list, from creature " .. from, function(w, S)
			local list = {}
			for i = from, #S.CREATURES do list[#list + 1] = S.CREATURES[i] end
			for i = 1, from - 1 do list[#list + 1] = S.CREATURES[i] end
			shotStub(S, "CREATURES", list)
			return listWith(m[2], m[3])(w, S)
		end)
	end

	-- the shelf with its own spots: here = the reason by place (nil: far away, on this continent)
	local function shelf(slots, why, got)
		return function(_, S)
			shotStub(S, "Spots", function(day, side)
				local out = {}
				for i, s in ipairs(slots) do
					out[i] = { id = s[1], creature = s[2], rarity = s[3], place = s[4], kind = "town", surprise = s[5],
						from = day * 86400, to = (day + 1) * 86400 }
				end
				return { day = day, side = side, slots = out }
			end)
			shotStub(S, "Visible", function(spots) return spots.slots end)
			shotStub(S, "Got", function() return got end)
			shotStub(S, "Here", function(spot) return { here = false, bars = 0, reason = why[spot.place] } end)
			if not S.OpenShelf() then return "the shelf did not open" end
			S.RefreshShelf()
			return true
		end
	end
	scene("stow_shelf_why", "Stowaways: the shelf, why not here", shelf(
		{ { "a", "s1", "common", "Ratchet" }, { "b", "s3", "uncommon", "Gadgetzan" }, { "c", "s8", "rare", "Booty Bay", true } },
		{ Ratchet = "instance", Gadgetzan = "taxi", ["Booty Bay"] = "busy" }, false))
	scene("stow_shelf_far", "Stowaways: the shelf, finding you", shelf(
		{ { "a", "s2", "common", "Ratchet" }, { "b", "s4", "common", "Gadgetzan" } },
		{ Ratchet = "finding", Gadgetzan = "continent" }, false))
	scene("stow_shelf_done", "Stowaways: the shelf, all picked up", shelf({ { "a", "s2", "common", "Ratchet" } }, {}, true))

	-- the lines that take turns: a few to a shot, each in a string of the payoff card's width in its own style
	local sheet = {}
	local function words(S)
		local L = W.L
		local out = { { "body", L["Hit!"] }, { "body", L["Perfect!"] }, { "body", L["Missed"] },
			{ "body", L["It giggles. Let's make it easier."] }, { "body", L["Paused: you are in a fight"] },
			{ "body", L["Click to carry on"] }, { "body", L["Wait. There is another one."] },
			{ "body", W.Plural(1, "%d Stowaway out today", "%d Stowaways out today") },
			-- the shelf row's small words
			{ "sub", L["Land first"] }, { "sub", L["Common"] }, { "sub", L["Uncommon"] }, { "sub", L["Rare"] } }
		for n = 1, 2 do
			for i = 1, 8 do out[#out + 1] = { "sub", S.PickedLine("s" .. i, n) } end
			for i = 1, 8 do out[#out + 1] = { "body", S.MissLine("s" .. i, n) } end
		end
		return out
	end
	local PER = 6
	for page = 1, 8 do
		scene("stow_lines_" .. page, "Stowaways: the lines that take turns, " .. page, function(w, S)
			local frame = S.ShowDemo("done")
			local s = frame and frame.wuberStage
			if not s then return "the stage did not open" end
			local card = s.card
			card.sticker:Hide()
			for _, key in ipairs({ "head", "joined", "count", "clean", "best", "said", "another", "pick", "list" }) do card[key]:Hide() end
			for _, by in ipairs(sheet) do for _, fs in pairs(by) do fs:Hide() end end
			local y, list = 8, words(S)
			for i = (page - 1) * PER + 1, math.min(page * PER, #list) do
				local at = i - (page - 1) * PER
				sheet[at] = sheet[at] or {}
				local px = list[i][1]
				local fs = sheet[at][px] or w.Theme.Para(card, px, px == "sub" and "glow" or "white", 324, "bold")
				sheet[at][px] = fs
				fs:SetJustifyH("CENTER")
				fs:ClearAllPoints()
				fs:SetPoint("TOP", card, "TOP", 0, -y)
				y = y + fs:SetPara(list[i][2]) + 6
				fs:Show()
			end
			return true
		end)
		-- the strings go with the shot
		local added_ = L.PHOTO_SCREENS[#L.PHOTO_SCREENS]
		local leave = added_.hide
		added_.hide = function(w)
			for _, by in ipairs(sheet) do for _, fs in pairs(by) do fs:Hide() end end
			leave(w)
		end
	end
	return added
end

return X
