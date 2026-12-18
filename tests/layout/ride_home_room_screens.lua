-- Layout scenes for 2.8.1 "more room on Ride home": the smaller map, and the map hidden under the sheet (the handle pulled
-- up: W.db.homeMapHidden). Each runs the sweep's own Rider home (its drivers, the real Home frame inside the window) and is
-- shot folded and unfolded (Wide: the map in its own pane, the handle hidden, the choice kept for the next fold).
-- Installed by tests/layout/extra_screens.lua. The Lab's Auto check has its own copy of each in AutoLayout2.lua (same ids
-- and titles).
--   home_map_small    Rider home, the map shown: the sheet starts at Kit's SHEET_TOP (120)
--   home_map_hidden   Rider home, the map hidden: the sheet starts at Kit's SHEET_HIDDEN (70), the list gets the room
local X = {}

local SCENES = {
	{ "home_map_small", false, "Rider home: the smaller map shown, the drivers' list under it" },
	{ "home_map_hidden", true, "Rider home: the map hidden under the sheet (the handle pulled up)" },
}

function X.install(L, W)
	local added = {}
	local K = L.PhotoKit
	local HomeMod = type(W.Mod) == "function" and W.Mod("UI.Rider.Home")
	if not (type(HomeMod) == "table" and type(HomeMod.SyncSheet) == "function") then return added end
	local b
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home" then b = s end end
	if not (b and type(b.run) == "function") then return added end
	for _, sc in ipairs(SCENES) do
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = sc[1], side = "rider", unfold = true, title = sc[3], ready = b.ready,
			run = function(w, view)
				local r = b.run(w, view)
				if r ~= true then return r end
				local t = K and type(K.tour) == "function" and K.tour()
				if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
				K.stub(w.db, "homeMapHidden", sc[2] or nil)
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				return true
			end,
			afterShot = b.afterShot, hide = b.hide }
		added[#added + 1] = sc[1]
	end
	return added
end

return X
