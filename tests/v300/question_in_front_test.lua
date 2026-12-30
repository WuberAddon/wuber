-- The two questions Wuber asks in the game's own pop-up (invite public chat buyers; close with riders on the list) stand in front of
-- Wuber's window, also when the open world map has lifted the window. The pop-up is shared: it goes back as it was.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)

-- The game's pop-up, shown in the game's order (Blizzard_StaticPopup/StaticPopup.lua, StaticPopup_Show: strata DIALOG and the place, 135
-- under the top of the screen, then Show, which runs OnShow, then its own size).
local raisedTo = {} -- the level the game's own Raise gave it at this showing
local function gamePopup(d)
	local env = d.env
	local pop = H.createFrame(d, "Frame", "StaticPopup1", env.UIParent)
	pop:SetToplevel(true)
	pop:EnableMouse(true)
	pop.buttons, pop.which = {}, ""
	for i = 1, 3 do
		pop.buttons[i] = H.createFrame(d, "Button", "StaticPopup1Button" .. i, pop)
		pop.buttons[i]:SetSize(90, 22)
		pop.buttons[i]:SetPoint("BOTTOMLEFT", pop, "BOTTOMLEFT", 16 + (i - 1) * 98, 16)
	end
	pop:Hide()
	pop:HookScript("OnHide", function(self)
		local info = env.StaticPopupDialogs[self.which]
		if info.OnHide then info.OnHide(self, self.data) end
	end)
	pop:SetScript("OnShow", function(self)
		self:Raise()
		raisedTo[self] = self:GetFrameLevel()
		local info = env.StaticPopupDialogs[self.which]
		if info.OnShow then info.OnShow(self, self.data) end
	end)
	env.StaticPopup_Show = function(which, _, _, data)
		pop.which, pop.data = which, data
		pop:SetFrameStrata("DIALOG")
		pop:ClearAllPoints()
		pop:SetPoint("TOP", env.UIParent, "TOP", 0, -135)
		pop:Show()
		pop:SetSize(320, 130)
		return pop
	end
	env.StaticPopup_FindVisible = function(which) return pop:IsShown() and pop.which == which and pop or nil end
	return pop
end

-- the names of what is written on the frame: `had` are the names it had before
local function keysOf(t, had)
	local out = {}
	for k in pairs(t) do if type(k) == "string" and not (had and had[k]) then out[#out + 1] = k end end
	table.sort(out)
	return table.concat(out, " ")
end
local function copy(t) local out = {} for k in pairs(t) do out[k] = true end return out end

-- a driver at the Drive tab with one rider on the list
local function driver(map)
	local s = X.console({ open = true })
	s:riders("Dan Miller")
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1)
	s.pop = gamePopup(s.d)
	if map then
		s.env.WorldMapFrame:Show()
		s.w:advance(1)
		eq(s.env.WuberFrame:GetFrameStrata(), "FULLSCREEN_DIALOG", "control: the open map lifted the window")
	end
	return s
end

local ASKS = {
	{ name = "raid summons with riders", which = "WUBER_CLOSE_RIDERS", ask = function(s) return s.D.SetMode("raid") end },
	{ name = "public chat buyers", which = "WUBER_AUTO_PUBLIC", notes = "wuberBack wuberPublicOrig", left = "wuberBack",
		ask = function(s) return s.DR.SetAutoPublic(true) end },
}

for _, a in ipairs(ASKS) do
	for _, map in ipairs({ false, true }) do
		test("v300 question in front: " .. a.name .. (map and ", the map open" or ", no map"), function()
			local s = driver(map)
			local pop, win = s.pop, s.env.WuberFrame
			pop:SetFrameStrata("DIALOG")
			local had = copy(pop)
			a.ask(s)
			eq(pop:IsShown() and pop.which, a.which, "control: the question is up")
			ok(s.d:topAt(win) and pop:GetTop() > win:GetBottom() and pop:GetBottom() < win:GetTop(), "control: it lies over the window")
			for i, b in ipairs(pop.buttons) do eq(s.d:topAt(b), b, "button " .. i .. " of the question is what a click reaches") end
			eq(s.d:topAt(pop), pop, "its words are not covered")
			local held = keysOf(pop, had)
			pop:Hide()
			eq(pop:GetScale(), 1, "the size is put back")
			eq(pop:GetFrameStrata(), "DIALOG", "the layer is put back")
			eq(pop:GetFrameLevel(), raisedTo[pop], "the level is put back")
			-- (the question about public buyers has kept two notes on the pop-up since 2.3; nothing is added to them, the other writes none)
			eq(held, a.notes or "", "written on the game's frame while it is up")
			eq(keysOf(pop, had), a.left or "", "and after it")
			s:done()
		end)
	end
end
