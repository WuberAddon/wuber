-- Layout scenes for 2.9.2 Part A "Places right now" (Idea 1, Phase 1).
-- Installed by tests/layout/extra_screens.lua (X.install), so each works alone (--screen places_) and in a sweep.
--   places_folded_open_busy  Folded Drive tab (Open, Simple mode, 2 riders): compact Places pill below active riders
--   places_unfolded_side     Unfolded Drive tab (Open): unified "Places right now" side-pane card (5 mixed rows)
--   places_screen_daylight   Pushed "Places right now" screen with sort chips + 5 rows in Daylight Deluxe
--   places_screen_empty      Pushed "Places right now" screen calm empty state
--   places_sheet_price       Price and place sheet with per-place going prices ("Open drivers in Kargath now (5)...")
local X = {}

local SAMPLE_PLACES = {
	{ place = "Thunder Bluff", open = 2, busy = 0, drivers = 2, waiting = 5, askedHour = 0, bountyRiders = 0, lo = 20000, mid = 25000, hi = 30000, priceCount = 2, status = "busy", pressure = 5.0 },
	{ place = "Gadgetzan", open = 0, busy = 0, drivers = 0, waiting = 0, askedHour = 0, bountyRiders = 3, bountyLow = 10000, bountyHigh = 20000, priceCount = 0, status = "nodriver", pressure = 4.0 },
	{ place = "Undercity", open = 2, busy = 0, drivers = 2, waiting = 0, askedHour = 6, bountyRiders = 0, lo = 25000, mid = 32500, hi = 40000, priceCount = 2, status = "busy", pressure = 2.7 },
	{ place = "Winterspring", open = 1, busy = 0, drivers = 1, waiting = 2, askedHour = 0, bountyRiders = 0, lo = 30000, mid = 30000, hi = 30000, priceCount = 1, status = "open", pressure = 2.67 },
	{ place = "Kargath", open = 7, busy = 0, drivers = 7, waiting = 0, askedHour = 0, bountyRiders = 0, lo = 20000, mid = 25000, hi = 30000, priceCount = 7, status = "crowded", pressure = -0.07 },
}

local DAYLIGHT_PLACES = {
	SAMPLE_PLACES[1],
	{ place = "Booty Bay", open = 0, busy = 0, drivers = 0, waiting = 0, askedHour = 0, bountyRiders = 1, bountyLow = 10000, bountyHigh = 10000, priceCount = 0, status = "nodriver", pressure = 3.0 },
	SAMPLE_PLACES[3],
	SAMPLE_PLACES[5],
}

function X.install(L, W)
	local added = {}
	if not (type(W) == "table" and type(W.DriverList) == "table" and type(W.DriverList.PlaceSummary) == "function") then return added end
	local byId = {}
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do byId[s.id] = s end
	if not (byId.console_open and byId.console_closed) then return added end

	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end

	local function add(spec)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = spec
		added[#added + 1] = spec.id
	end

	local function refresh(w)
		local D = w.Driver
		if type(D) == "table" and type(D.RefreshNow) == "function" then D.RefreshNow()
		elseif type(D) == "table" and type(D.Refresh) == "function" then D.Refresh(true) end
	end

	add({ id = "places_folded_open_busy", side = "driver", unfold = false,
		title = "Drive console folded (Open, Simple, 2 riders): compact Places pill below active riders (2.9.2)",
		run = function(w)
			local r = byId.console_open.run(w)
			if r ~= true then return r end
			shotStub(w, "Advanced", function() return false end)
			shotStub(w, "DestHere", function() return "Kargath" end)
			shotStub(w.DriverList, "PlaceSummary", function() return SAMPLE_PLACES end)
			refresh(w)
			local v = w.Driver and w.Driver.ui and w.Driver.ui.console
			if not (v and v.placesPill and v.placesPill:IsShown()) then return "compact Places pill did not show" end
			return true
		end })

	add({ id = "places_unfolded_side", side = "driver", only = "unfolded",
		title = "Drive console unfolded: unified Places right now side-pane card with 5 mixed rows (2.9.2)",
		run = function(w)
			local r = byId.console_open.run(w)
			if r ~= true then return r end
			shotStub(w, "DestHere", function() return "Orgrimmar" end)
			shotStub(w.DriverList, "PlaceSummary", function() return SAMPLE_PLACES end)
			refresh(w)
			return true
		end,
		post = function(w)
			refresh(w)
			local v = w.Driver and w.Driver.ui and w.Driver.ui.console
			if not (v and v.wanted and v.wanted:IsShown()) then return "unified Places right now card did not show" end
			return true
		end })

	local prevTheme
	add({ id = "places_screen_daylight", side = "driver", unfold = false,
		title = "Places right now pushed screen with sort chips and 4 places in Daylight Deluxe (2.9.2)",
		run = function(w)
			local r = byId.console_closed.run(w)
			if r ~= true then return r end
			shotStub(w, "DestHere", function() return "Kargath" end)
			shotStub(w.DriverList, "PlaceSummary", function() return DAYLIGHT_PLACES end)
			if w.Theme and type(w.Theme.ThemeId) == "function" and type(w.Theme.SetTheme) == "function" then
				prevTheme = w.Theme.ThemeId()
				pcall(w.Theme.SetTheme, "daylight_deluxe")
			end
			if not (w.Driver and w.Driver.ShowScreen and w.Driver.ShowScreen("places", { notePlace = "Thunder Bluff" })) then
				return "Places right now screen did not open"
			end
			local ps = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.places
			if not (ps and ps.frame and ps.frame:IsShown() and #ps.rows >= 4) then return "Places screen rows missing" end
			return true
		end,
		afterShot = function(w)
			if prevTheme and w.Theme and type(w.Theme.SetTheme) == "function" then
				pcall(w.Theme.SetTheme, prevTheme)
			end
			prevTheme = nil
			if w.Driver and type(w.Driver.ShowScreen) == "function" then pcall(w.Driver.ShowScreen, "console") end
		end })

	add({ id = "places_screen_empty", side = "driver", unfold = false,
		title = "Places right now pushed screen: calm empty state when no demand is heard (2.9.2)",
		run = function(w)
			local r = byId.console_closed.run(w)
			if r ~= true then return r end
			shotStub(w.DriverList, "PlaceSummary", function() return {} end)
			if not (w.Driver and w.Driver.ShowScreen and w.Driver.ShowScreen("places")) then
				return "Places right now empty screen did not open"
			end
			local ps = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.places
			if not (ps and ps.empty and ps.empty:IsShown()) then return "Places empty message did not show" end
			return true
		end,
		afterShot = function(w)
			if w.Driver and type(w.Driver.ShowScreen) == "function" then pcall(w.Driver.ShowScreen, "console") end
		end })

	add({ id = "places_sheet_price", side = "driver", unfold = false,
		title = "Price and place sheet: per-place going prices for Kargath (2.9.2)",
		run = function(w)
			local r = byId.console_open.run(w)
			if r ~= true then return r end
			shotStub(w.DriverList, "PriceRange", function(place)
				if place and w.SamePlace and w.SamePlace(place, "Kargath") then return 20000, 30000, 30000, 5 end
				return 20000, 30000, 40000, 10
			end)
			if not (w.Driver and w.Driver.ShowSheet and w.Driver.ShowSheet("sheet", { dest = "Kargath" })) then
				return "Price and place sheet did not open"
			end
			local sh = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.sheet
			if not (sh and sh.market and (sh.market:GetText() or "") ~= "") then return "per-place market line is empty" end
			return true
		end })

	return added
end

return X
