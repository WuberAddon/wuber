-- Layout scene: Drive's first screen for a character who is not a Warlock and never set up driving
-- ("Run a summoning service", its line under the title and the three points). Before this scene only the Warlock
-- welcome (the 25-click nudge) was in the layout check; the non-Warlock welcome had no shot of its own.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_closed" then base = s break end end
	if not (base and type(base.run) == "function") then return added end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "welcome_notlock",
		side = "driver",
		title = "Drive welcome, not a Warlock: Run a summoning service, its line and points",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			-- the shot before may have left a page pushed (the languages pass shoots messages_edit just before this):
			-- console_closed's way back to the console then slides, and while a page slides the Drive tab's refresh
			-- leaves the console / welcome as they were; the slide ends now, so the welcome shows whatever came before
			if w.Theme and w.Theme.Animate and type(w.Theme.Animate.StopPage) == "function" then pcall(w.Theme.Animate.StopPage) end
			local dr, d = w.Drive, w.Driver
			if shotStub(w, "IsWarlock", function() return false end) == false then return "no shot stub (L.PhotoKit)" end
			if type(dr.IsWarlock) == "function" then shotStub(dr, "IsWarlock", function() return false end) end
			shotStub(w, "Advanced", function() return false end)
			shotStub(dr, "IsOpen", function() return false end)
			shotStub(dr, "Crew", function() return {} end)
			if type(d.CrewCount) == "function" then shotStub(d, "CrewCount", function() return 0 end) end
			local ch = type(w.Char) == "function" and w.Char()
			if type(ch) == "table" then
				shotStub(ch, "wizard", false)
				shotStub(ch, "welcomed", false)
				shotStub(ch, "drive", false)
				shotStub(ch, "rank", nil)
			end
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			local v = type(d.ui) == "table" and d.ui.welcome
			if not (v and v.IsVisible and v:IsVisible()) then return "welcome card did not show" end
			if not (v.sub and v.sub.IsVisible and v.sub:IsVisible()) then return "welcome line did not show" end
			-- the words and the What you need card end at least 8 px above the main button (Set up driving), the room
			-- the welcome's own layout keeps there, and the logo stays whole at 88 px (Russian's longer lines came close)
			local function num(f, m) local ok, x = pcall(f[m], f) return ok and tonumber(x) or nil end
			if v.need and v.go and v.need:IsVisible() and v.go:IsVisible() then
				local nb, gt = num(v.need, "GetBottom"), num(v.go, "GetTop")
				-- (3.0) a page too long even with its parts drawn close (German) scrolls: it must say so, its view ends as far above the
				-- button, and the words are measured where they stand at the end of the scroll
				local list = v.column and v.column.scroll
				local left = list and (tonumber(list.max) or 0) - (tonumber(list.offset) or 0) or 0
				if nb and left > 0 then
					local cue, edge = v.column.cueLabel, num(list, "GetBottom")
					if not (cue and cue:IsVisible()) then return "the welcome scrolls and does not say so" end
					if not edge or edge < gt + 8 then return ("the welcome's view ends %d px above the main button (want 8 or more)"):format(math.floor((edge or gt) - gt)) end
					nb = nb + left
				end
				if nb and gt and nb < gt + 8 then
					return ("welcome words end %d px above the main button (want 8 or more)"):format(math.floor(nb - gt))
				end
			end
			if v.art and v.art:IsVisible() then
				local ah = num(v.art, "GetHeight")
				if ah and ah < 88 then return ("welcome logo drawn at %d px, not its whole 88"):format(math.floor(ah)) end
			end
			return true
		end,
	}
	added[#added + 1] = "welcome_notlock"
	return added
end

return X
