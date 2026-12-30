-- Layout scene: the Drive tab of a character who is not a Warlock and drives for nobody yet: the crew setup with "You need a Warlock" and
-- "Invite a friend". A Warlock's is start_page_screens.lua.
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
		title = "Drive tab, not a Warlock: You need a Warlock, and the button that finds one",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			-- the shot before may have left a page pushed (the languages pass shoots messages_edit just before this):
			-- console_closed's way back to the console then slides, and while a page slides the Drive tab's refresh
			-- leaves the console / setup as they were; the slide ends now, so the setup shows whatever came before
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
			local v = w.Mod("UI.Driver.Wizard").view
			if not (v and v.main and v.main:IsVisible()) then return "the setup did not show" end
			if v.head:GetText() ~= w.L["You need a Warlock"] then return "the setup says: " .. tostring(v.head:GetText()) end
			if not v.text:IsVisible() then return "its line did not show" end
			-- the words end at least 8 px above the big button, and the portal stays whole at 88 px
			local function num(f, m) local ok, x = pcall(f[m], f) return ok and tonumber(x) or nil end
			local under, top = num(v.text, "GetBottom"), num(v.main, "GetTop")
			if under and top and under < top + 8 then
				return ("the words end %d px above the big button (want 8 or more)"):format(math.floor(under - top))
			end
			local high = v.hero and v.hero.portal and num(v.hero.portal, "GetHeight")
			if high and high < 88 then return ("the portal is drawn at %d px, not its whole 88"):format(math.floor(high)) end
			return true
		end,
	}
	added[#added + 1] = "welcome_notlock"
	return added
end

return X
