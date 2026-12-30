-- Layout scenes for 2.9.0 GLOW UP, the driver's own screens and the settings (part D):
--   settings_glow   Settings, Riding: the two new rows "Show my GLOW UP" and "Show GLOW UP on other players", right
--                   under the two BALLER shades rows, scrolled into view
--   console_glow    the Drive tab's console with the GLOW UP chip ("GLOWING", no clock: only SUPERNOVA has minutes) and its
--                   tooltip open: the tier, the ten bars with the four tier marks, the progress line and the "Your bars
--                   never fade" line. LAST in this file: a
--                   scene that shows the console has a console_ id and comes last (tools/update-gates.sh)
-- The glow is stubbed for the shot (L.PhotoKit's shot stubs, undone after it): GLOWING at 4 bars, no minutes (DR.GlowInfo().left is set only at SUPERNOVA).
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end

	-- Settings, Riding: the two GLOW UP rows
	local settings = screen("settings")
	if settings and type(settings.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = "settings_glow",
			side = "settings",
			unfold = true,
			title = "Settings, Riding: Show my GLOW UP and Show GLOW UP on other players, under the BALLER shades rows",
			run = function(w)
				shotStub(w.db, "glowOthers", false) -- (3.0.0) its row stands for who switched it off
				local r = settings.run(w)
				if r ~= true then return r end
				w.UI.OpenSettings("riding")
				local st = w.UI.settings
				local c = st and st.controls and st.controls.glowMine
				local row = c and c.row
				if not row then return "no Show my GLOW UP row" end
				if not (st.controls.glowOthers and st.controls.glowOthers.row) then return "no Show GLOW UP on other players row" end
				-- scrolled so the BALLER shades rows and the two GLOW UP rows under them are in view
				local top, rowTop = st.content and tonumber(st.content:GetTop()), tonumber(row:GetTop())
				if top and rowTop then
					local want = (st.scroll or 0) + (top - rowTop) - 120
					local target = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, want))
					st.scrollTarget, st.scroll = target, target
					if st.content and st.clip then
						st.content:ClearAllPoints()
						st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
					end
				end
				return true
			end,
			post = function(w)
				local st = w.UI.settings
				local mine, others = st.controls.glowMine, st.controls.glowOthers
				if not (mine.row:IsVisible() and others.row:IsVisible()) then return "the GLOW UP rows are not in view" end
				local b = st.controls.ballerShades and st.controls.ballerShades.row
				if b and not ((tonumber(b:GetTop()) or 0) > (tonumber(mine.row:GetTop()) or 0)) then
					return "Show my GLOW UP is not under Show my BALLER shades"
				end
				return true
			end,
		}
		added[#added + 1] = "settings_glow"
	end

	-- LAST: the Drive tab's console with the chip and its tooltip open
	local console = screen("console_open")
	if console and type(console.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = "console_glow",
			side = "driver",
			unfold = true,
			title = "Driver console: the GLOW UP chip (GLOWING) with its tooltip open: the meter, the progress line, the never-fade line",
			run = function(w)
				local r = console.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if type(d.GlowChipInfo) ~= "function" then return "no GLOW UP chip (UI.Driver.Mini)" end
				local info = { tier = 2, bars = 4, toNext = 2 }
				if shotStub(dr, "GlowInfo", function() return info end) == false then return "no shot stub (L.PhotoKit)" end
				if shotStub(dr, "Selling", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				local progress = dr.GlowProgress
				shotStub(dr, "GlowProgress", function(i)
					local line = type(progress) == "function" and progress(i) or nil
					if type(line) == "string" and line ~= "" then return line end
					return w.Lf("You're %s: %s", w.L["GLOWING"], w.Plural(2, "1 more tipped ride to %s", "%d more tipped rides to %s", w.L["BLAZING"]))
				end)
				w.db.glowMine = true
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				local chip = d.ui and d.ui.console and d.ui.console.glowChip
				if not (chip and chip:IsShown()) then return "the GLOW UP chip does not show" end
				return true
			end,
			post = function(w)
				local d = w.Driver
				local chip = d.ui and d.ui.console and d.ui.console.glowChip
				if not (chip and chip:IsVisible()) then return "the GLOW UP chip is not in view" end
				if chip.text:IsTruncated() then return "the chip's words are cut" end
				chip.wuberTipShown = true
				w.Theme.RefreshTip(chip)
				if w.Theme.TipOwner() ~= chip then return "the chip's tooltip did not show" end
				return true
			end,
			afterShot = function() if W.Theme and type(W.Theme.TipHide) == "function" then pcall(W.Theme.TipHide) end end,
			hide = function() if W.Theme and type(W.Theme.TipHide) == "function" then pcall(W.Theme.TipHide) end end,
		}
		added[#added + 1] = "console_glow"
	end
	return added
end

return X
