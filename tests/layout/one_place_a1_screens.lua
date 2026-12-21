-- Layout scene for 2.9.2 A1 ("Choose place"): driver console when Choose is set to a place
-- the driver does not stand in ("You're listed where you stand: go to <place> to be listed there").
-- Uses "Feathermoon Stronghold" (the longest place name) on console_open to verify wrapping across
-- all 9 languages and named sizes. Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local K = L.PhotoKit
	local b
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_open" then b = s end end
	if not (b and type(b.run) == "function") then return added end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "console_choose_elsewhere",
		side = "driver",
		unfold = true,
		title = "Driver console: Choose set to a place the driver does not stand in",
		ready = b.ready,
		run = function(w)
			local r = b.run(w)
			if r ~= true then return r end
			local dr = w.Drive
			if type(dr) ~= "table" then return "no Drive" end
			local t = K and type(K.tour) == "function" and K.tour()
			if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
			K.stub(dr, "ChosenMismatch", function() return "Feathermoon Stronghold" end)
			if type(w.Driver) == "table" and type(w.Driver.RefreshNow) == "function" then w.Driver.RefreshNow() end
			local v = type(w.Driver) == "table" and type(w.Driver.ui) == "table" and w.Driver.ui.console
			if not (v and v.chosenNote and v.chosenNote:IsShown()) then
				return "chosenNote did not show"
			end
			return true
		end,
		afterShot = b.afterShot,
		hide = b.hide,
	}
	added[#added + 1] = "console_choose_elsewhere"
	return added
end

return X
