-- Layout scenes for Living Themes: the Quick Setup card (UI.QuickSetup.Open) and the 20 second effects showcase
-- (UI.ThemePicker.RunTest), each drawn in its real parent over the Rider home screen.
-- Installed by tests/layout/extra_screens.lua so it works alone (--screen living_quick_setup) and in a sweep.
-- Both are top-level frames outside Wuber's window, so the window's own reset does not take them away: a wrapper of
-- L.PhotoReset (the tour calls it before every screen and at its end; it never calls a scene's hide) closes the card and
-- stops the showcase, or they stay over every later screen of the sweep (the toasts, Messages, Simple mode).
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home" then base = s end end
	if not (base and type(base.run) == "function" and type(W.UI) == "table") then return added end
	local QS, TP = W.UI.QuickSetup, W.UI.ThemePicker
	-- the scenes before these in a sweep may leave Help or Settings over Home (the Send feedback sheet does): Home alone
	local function homeAlone(w)
		if type(w.UI.CloseHelp) == "function" then pcall(w.UI.CloseHelp, true) end
		if type(w.UI.CloseSettings) == "function" then pcall(w.UI.CloseSettings, true) end
	end
	local reset = L.PhotoReset
	L.PhotoReset = function(w, ...)
		if type(QS) == "table" and type(QS.IsShown) == "function" and QS.IsShown() and type(QS.Close) == "function" then pcall(QS.Close, false) end
		if type(TP) == "table" and type(TP.StopTest) == "function" then pcall(TP.StopTest) end
		if type(reset) == "function" then return reset(w, ...) end
	end
	if type(QS) == "table" and type(QS.Open) == "function" then
		-- (3.0.0) the card has four short steps: a scene for each
		for _, one in ipairs({ { "", "looks", "the look" }, { "_theme", "theme", "the theme" }, { "_skins", "skins", "a living skin" }, { "_motion", "motion", "motion level and colourblind-safe palette" } }) do
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "living_quick_setup" .. one[1], side = "rider", unfold = true,
				title = "Rider home with the Quick Setup card: " .. one[3],
				run = function(w)
					local r = base.run(w)
					if r ~= true then return r end
					homeAlone(w)
					w.UI.QuickSetup.Open(one[2])
					if not w.UI.QuickSetup.IsShown() then return "the Quick Setup card did not open" end
					return true
				end }
			added[#added + 1] = "living_quick_setup" .. one[1]
		end
	end
	if type(TP) == "table" and type(TP.RunTest) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "living_showcase", side = "rider", unfold = true,
			title = "Rider home with the 20 second theme effects showcase running",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				homeAlone(w)
				if type(QS) == "table" and type(QS.Close) == "function" then pcall(QS.Close, false) end
				w.UI.ThemePicker.RunTest()
				if not w.UI.ThemePicker.IsTesting() then return "the showcase did not start" end
				return true
			end }
		added[#added + 1] = "living_showcase"
	end
	-- Settings > This window scrolled to the Living skins row: the skin previews (made the first time the row shows), the
	-- particle intensity strip, the colourblind-safe switch and the showcase button, in the Settings page they live in
	local setBase
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "settings" then setBase = s end end
	if setBase and type(setBase.run) == "function" and type(TP) == "table" and type(TP.PreviewHost) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "settings_living_skins", side = "settings",
			title = "Settings: Look and size at Living skins: the skin previews, particle intensity and colourblind-safe palette",
			run = function(w)
				local r = setBase.run(w)
				if r ~= true then return r end
				w.UI.OpenSettings("window")
				local st = w.UI.settings
				local host = w.UI.ThemePicker.PreviewHost()
				local row = host and st and st.controls.skins and st.controls.skins.row
				if not (st and st.content and st.clip and row and host) then return "no Living skins row in Settings" end
				local cTop, rTop = tonumber(st.content:GetTop()), tonumber(row:GetTop())
				if not (cTop and rTop) then return "the Living skins row has no place yet" end
				st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, cTop - rTop - 8))
				st.scroll = st.scrollTarget
				st.content:ClearAllPoints()
				st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
				return true
			end }
		added[#added + 1] = "settings_living_skins"
		-- (3.0.0) the page is longer: the themes, and Size, are screens of their own
		for _, one in ipairs({ { "settings_window_themes", "theme", "the themes" }, { "settings_window_effects", "sizeChoice", "the size" } }) do
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = one[1], side = "settings", title = "Settings: Look and size at " .. one[3],
				run = function(w)
					local r = setBase.run(w)
					if r ~= true then return r end
					w.UI.OpenSettings("window")
					local st = w.UI.settings
					local row = st and st.controls and st.controls[one[2]] and st.controls[one[2]].row
					local cTop, rTop = st and tonumber(st.content:GetTop()), row and tonumber(row:GetTop())
					if not (cTop and rTop) then return "no such row in Settings: " .. one[2] end
					st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, cTop - rTop - 8))
					st.scroll = st.scrollTarget
					st.content:ClearAllPoints()
					st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
					return true
				end }
			added[#added + 1] = one[1]
		end
	end
	-- (2.9.1) Settings > This window under a living skin (Arcane Plasma), scrolled to the Glass slider: its name and the
	-- slider only (no line of explaining text), between Particle intensity and the colourblind-safe switch. The look is
	-- put back to the default at the scene's end (a wrapper of L.PhotoReset, as above), or every later screen of a
	-- sweep is drawn in the skin.
	if setBase and type(setBase.run) == "function" and type(TP) == "table" and type(W.Theme) == "table" and type(W.Theme.SetTheme) == "function" then
		local reset2 = L.PhotoReset
		local savedTheme, savedGlass
		L.PhotoReset = function(w, ...)
			if savedTheme ~= nil and type(w) == "table" and type(w.Theme) == "table" then
				if type(w.Theme.SetTheme) == "function" then pcall(w.Theme.SetTheme, savedTheme) end
				if savedGlass ~= nil and type(w.Theme.SetGlass) == "function" then pcall(w.Theme.SetGlass, savedGlass) end
				savedTheme, savedGlass = nil, nil
			end
			if type(reset2) == "function" then return reset2(w, ...) end
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "settings_living_glass", side = "settings",
			title = "Settings: Look and size under a living skin, at the Glass slider (0 to 40 percent)",
			run = function(w)
				local r = setBase.run(w)
				if r ~= true then return r end
				if savedTheme == nil then
					savedTheme = type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or "classic"
					savedGlass = type(w.Theme.GlassSetting) == "function" and w.Theme.GlassSetting() or 20
				end
				w.Theme.SetTheme("arcane_plasma")
				if type(w.Theme.SetGlass) == "function" then w.Theme.SetGlass(20) end
				w.UI.OpenSettings("window")
				local st = w.UI.settings
				local sl = st and st.controls and st.controls.glass
				local row = sl and sl.row
				if not (st and st.content and st.clip and row) then return "no Glass row in Settings" end
				if not row:IsShown() then return "the Glass row is hidden under a living skin" end
				local cTop, rTop = tonumber(st.content:GetTop()), tonumber(row:GetTop())
				if not (cTop and rTop) then return "the Glass row has no place yet" end
				st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, cTop - rTop - 120))
				st.scroll = st.scrollTarget
				st.content:ClearAllPoints()
				st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
				return true
			end }
		added[#added + 1] = "settings_living_glass"
	end
	return added
end

return X
