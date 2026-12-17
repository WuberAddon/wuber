-- Layout scenes for 2.6.5 step 05b (Riders are looking, 265-D17 + 12 Dec named places):
--   tip_riders_looking     minimap gold dot and minimap hover naming 5 long places + "and 1 more" (window closed)
--   riders_looking_toast   quiet toast naming 3 long places + "and 3 more" with [Open up] and [Not now] (window closed)
--   where_to_drive(_wish)  (2.8) the Drive page of a Warlock who is not open: "Where to drive now"
--   riders_looking_seehow  open window showing Drive tab gold mark and count-only [See how] / [Not now] toast
-- Installed by tests/layout/extra_screens.lua.
local X = {}

local LONG_PLACES = {
	{ place = "Feathermoon Stronghold", riders = 6 },
	{ place = "Light's Hope Chapel", riders = 5 },
	{ place = "Brackenwall Village", riders = 4 },
	{ place = "Splintertree Post", riders = 3 },
	{ place = "Blackrock Mountain", riders = 2 },
	{ place = "Gadgetzan", riders = 1 },
}

local function formatPlaces(w, limit)
	local parts = {}
	local n = math.min(#LONG_PLACES, limit)
	for i = 1, n do
		parts[i] = string.format("%s (%d)", w.PlaceLabel(LONG_PLACES[i].place), LONG_PLACES[i].riders)
	end
	local listText = table.concat(parts, ", ")
	if #LONG_PLACES > limit then
		listText = listText .. " " .. w.Lf("and %d more", #LONG_PLACES - limit)
	end
	return w.Lf("Drivers wanted: %s. Nobody is open there.", listText)
end

function X.install(L, W)
	local added = {}
	local baseSearch
	for _, s in ipairs(L.PHOTO_SCREENS) do
		if s.id == "home_search" then baseSearch = s end
	end
	if not (baseSearch and type(baseSearch.run) == "function" and type(W.UI) == "table" and type(W.UI.Toast) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local env = getfenv and getfenv(W.UI.Toast) or _G
	local realToast = W.UI.Toast
	local up = {}
	local hoveredMm = nil
	local function drop(w)
		for _, t in ipairs(up) do
			local click = t.GetScript and t:GetScript("OnClick") -- direct-click: layout shot cleanup dismisses the toast after shooting
			if click and t:IsShown() then pcall(click, t, "LeftButton", false) end
		end
		up = {}
		if hoveredMm then
			local leave = hoveredMm.GetScript and hoveredMm:GetScript("OnLeave")
			if leave then pcall(leave, hoveredMm) end
			hoveredMm = nil
		end
		if type(w) == "table" and type(w.Theme) == "table" and type(w.Theme.TipHide) == "function" then
			pcall(w.Theme.TipHide)
		end
	end

	local function closeWinAndFloats(w)
		if w.UI and w.UI.Toggle and w.UI.IsShown and w.UI.IsShown() then w.UI.Toggle(false) end
		if w.UI and w.UI.state then
			if w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
		end
		for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
			local f = env[name]
			if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
		end
	end

	local function stubClosedWarlockWanted(w, places, keepDrivers)
		shotStub(w, "IsWarlock", function() return true end)
		if type(w.Drive) == "table" then
			shotStub(w.Drive, "IsOpen", function() return false end)
			shotStub(w.Drive, "IsCaptain", function() return true end)
			shotStub(w.Drive, "Lock", function() return nil end)
			shotStub(w.Drive, "Mode", function() return "sell" end)
		end
		if not keepDrivers then shotStub(w.UI, "Drivers", function() return {} end) end
		if type(w.Bounty) == "table" then shotStub(w.Bounty, "Demand", function() return places end) end
		if type(w.BusyZones) == "table" then shotStub(w.BusyZones, "Summary", function() return nil end) end
		if w.db then shotStub(w.db, "ridersWaiting", true) end
		if w.UI.RefreshMinimap then w.UI.RefreshMinimap() end
		if w.UI.RefreshNow then w.UI.RefreshNow() end
	end

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "tip_riders_looking", side = "driver", noWin = true,
		title = "Closed Warlock minimap hover: gold dot and 5 long place names with and 1 more",
		run = function(w)
			closeWinAndFloats(w)
			stubClosedWarlockWanted(w, LONG_PLACES, false)
			return true
		end,
		post = function(w)
			stubClosedWarlockWanted(w, LONG_PLACES, false)
			local mm = (w.UI and w.UI.state and w.UI.state.minimap) or env.WuberMinimapButton
			local enter = mm and mm.GetScript and mm:GetScript("OnEnter")
			if not enter then return "WuberMinimapButton has no OnEnter" end
			hoveredMm = mm
			enter(mm)
			if w.Theme and w.Theme.TipOwner and w.Theme.TipOwner() ~= mm then return "minimap hover tip did not show" end
			local tour = K and type(K.tour) == "function" and K.tour()
			if tour then tour.tip = mm end
			return true
		end,
		afterShot = drop }
	added[#added + 1] = "tip_riders_looking"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "riders_looking_toast", side = "driver", noWin = true,
		title = "Closed Warlock toast: 3 long place names with and 3 more, Open up and Not now",
		run = function(w)
			closeWinAndFloats(w)
			stubClosedWarlockWanted(w, LONG_PLACES, false)
			return true
		end,
		post = function(w)
			local sunk = w.UI.Toast
			w.UI.Toast = realToast
			local t = realToast(formatPlaces(w, 3), "offer", function() end, true, {
				{ label = w.L["Open up"], fn = function() end },
				{ label = w.L["Not now"], fn = function() end },
			})
			w.UI.Toast = sunk
			if type(t) ~= "table" then return "the riders-looking toast did not show" end
			t.tip = w.L["Click to open your driver console."]
			up[#up + 1] = t
			return true
		end,
		afterShot = drop }
	added[#added + 1] = "riders_looking_toast"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "riders_looking_seehow", side = "driver", noWin = true,
		title = "Closed Warlock toast (never drove): 2 riders looking with See how and Not now",
		run = function(w)
			closeWinAndFloats(w)
			stubClosedWarlockWanted(w, {}, false)
			return true
		end,
		post = function(w)
			local sunk = w.UI.Toast
			w.UI.Toast = realToast
			local text = w.Plural(2, "%d riders are looking for a ride. Nobody is open.", "%d riders are looking for a ride. Nobody is open.")
			local t = realToast(text, "offer", function() end, true, {
				{ label = w.L["See how"], fn = function() end },
				{ label = w.L["Not now"], fn = function() end },
			})
			w.UI.Toast = sunk
			if type(t) ~= "table" then return "the See how toast did not show" end
			t.tip = w.L["Click to open Wuber."]
			up[#up + 1] = t
			return true
		end,
		afterShot = drop }
	added[#added + 1] = "riders_looking_seehow"

	-- (2.8) "Where to drive now" on the Drive page of a Warlock who is not open: riders' asks (the whole line), and pinned
	-- bounties folded (the bounty line above it names the place, so only how recent)
	for _, sc in ipairs({
		{ "where_to_drive", "Driver console, closed: where to drive now, from riders' asks", true },
		{ "where_to_drive_wish", "Driver console, closed: where to drive now under the bounty line", false },
	}) do
		local b
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_closed" then b = s end end
		if b then
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = sc[1], side = "driver", unfold = sc[3], title = sc[2], ready = b.ready, run = function(w)
				local r = b.run(w)
				if r ~= true then return r end
				local asks = sc[3]
				stubClosedWarlockWanted(w, asks and {} or { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = 240 } }, false)
				if asks and type(w.BusyZones) == "table" then
					shotStub(w.BusyZones, "Summary", function()
						local s = { riders = 12, asking = 12, checking = 0, zones = { { zone = "Feralas", riders = 12 } }, byKey = {}, ageByKey = {} }
						for i = 1, 12 do s.byKey["rider " .. i], s.ageByKey["rider " .. i] = "Feathermoon Stronghold", 60 * i end
						return s
					end)
				end
				if type(w.Driver.RefreshNow) == "function" then w.Driver.RefreshNow() end
				local v = type(w.Driver.ui) == "table" and w.Driver.ui.console
				if not (v and v.where and v.where:IsShown()) then return "the console does not say where to drive" end
				return true
			end, afterShot = b.afterShot, hide = b.hide }
			added[#added + 1] = sc[1]
		end
	end

	return added
end

return X
