-- The extra shots of the part "setshell" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 90, install = function(L, W, X, added)
	-- (round 46 R, HUNT-108) Settings > Check my game with the longest heading: every game check passed and twelve
	-- driver lines need a look ("All 14 game checks passed. 12 driver lines need a look: see your Drive tab.")
	local settingsBase = X.shot(L, "settings")
	if settingsBase and type(settingsBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "settings_check_long", side = "settings", unfold = true,
			title = "Settings: Check my game, the longest heading (twelve driver lines need a look)",
			run = function(w)
				local r = settingsBase.run(w)
				if r ~= true then return r end
				local DR = w.Drive
				if type(DR) ~= "table" then return "no Drive" end
				-- the twelve stand-in lines only for the click: left in place they also fill the Drive console's own
				-- checklist, which no real driver has that long
				local keep = DR.Readiness
				DR.Readiness = function()
					local t = {}
					for i = 1, 12 do t[i] = { text = "Driver line number " .. i .. " needs a look", ok = false } end
					return t
				end
				local st = w.UI.settings
				if not (st and st.controls and st.controls.check) then DR.Readiness = keep return "no Check my game button" end
				st.controls.check:GetScript("OnClick")(st.controls.check, "LeftButton", false)
				DR.Readiness = keep
				if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
				local head = st.results and st.results.head and st.results.head:GetText() or ""
				-- (the client's own words: the heading for twelve driver lines, its game-check count any number)
				local want = w.Plural(12, "All %2$d game checks passed. %1$d driver line needs a look: see your Drive tab.", "All %2$d game checks passed. %1$d driver lines need a look: see your Drive tab.", 987654)
				want = want:gsub("%p", "%%%0"):gsub("987654", "%%d+")
				if not head:find("^" .. want .. "$") then return "heading is: " .. head end
				return true
			end }
		added[#added + 1] = "settings_check_long"
		-- (Regulars follow-up) the search "smaller payment": the tour's "price" search list is cut at the screen's height, and
		-- the Regulars rows push "Count a smaller payment as paid" off it; this screen shows that row so its click stays tested
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "settings_search_pay", side = "settings", unfold = true,
			title = "Settings search: \"smaller payment\"",
			run = function(w)
				local r = settingsBase.run(w)
				if r ~= true then return r end
				local okp, P = pcall(w.Mod, "UI.Settings.Panel")
				if not (okp and type(P) == "table" and type(P.search) == "function") then return "no settings search" end
				P.search("smaller payment")
				return true
			end }
		added[#added + 1] = "settings_search_pay"
		-- (2.6.3 17g) Settings > Sound page at both window widths, covering the Zensunim ping and Master channel switches
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "settings_sound", side = "settings", unfold = true,
			title = "Settings: Sound and effects",
			run = function(w)
				local r = settingsBase.run(w)
				if r ~= true then return r end
				w.UI.OpenSettings("sound")
				return true
			end }
		added[#added + 1] = "settings_sound"
	end
end }

-- (the remaining-work round) Simple mode, driver ranks and the merged Settings rows: the scenes' own file
TOUR[#TOUR + 1] = { at = 430, file = "rem_screens.lua" }

-- (2.6.4 step 04c) Pioneer Driver No. 7 console and 100-name scrolling credits
TOUR[#TOUR + 1] = { at = 690, file = "pioneer_names_screens.lua" }

TOUR[#TOUR + 1] = { at = 930, file = "size_screens.lua" }

return TOUR
