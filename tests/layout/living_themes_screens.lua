-- Layout scenes for Living Themes: the Quick Setup card (UI.QuickSetup.Open) and the 20 second effects showcase
-- (UI.ThemePicker.RunTest), each drawn in its real parent over the Rider home screen.
-- Installed by tests/layout/extra_screens.lua so it works alone (--screen living_quick_setup) and in a sweep.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home" then base = s end end
	if not (base and type(base.run) == "function" and type(W.UI) == "table") then return added end
	local QS, TP = W.UI.QuickSetup, W.UI.ThemePicker
	if type(QS) == "table" and type(QS.Open) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "living_quick_setup", side = "rider", unfold = true,
			title = "Rider home with the Quick Setup card: skins, motion level and colourblind-safe palette",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				w.UI.QuickSetup.Open()
				if not w.UI.QuickSetup.IsShown() then return "the Quick Setup card did not open" end
				return true
			end,
			hide = function()
				if type(QS.Close) == "function" then pcall(QS.Close, false) end
				if type(base.hide) == "function" then pcall(base.hide) end
			end }
		added[#added + 1] = "living_quick_setup"
	end
	if type(TP) == "table" and type(TP.RunTest) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "living_showcase", side = "rider", unfold = true,
			title = "Rider home with the 20 second theme effects showcase running",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				if type(QS) == "table" and type(QS.Close) == "function" then pcall(QS.Close, false) end
				w.UI.ThemePicker.RunTest()
				if not w.UI.ThemePicker.IsTesting() then return "the showcase did not start" end
				return true
			end,
			hide = function()
				if type(TP.StopTest) == "function" then pcall(TP.StopTest) end
				if type(base.hide) == "function" then pcall(base.hide) end
			end }
		added[#added + 1] = "living_showcase"
	end
	return added
end

return X
