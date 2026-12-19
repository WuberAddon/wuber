-- Tests for Stow.SettingsOpen in Wuber/UI/Stow/Card.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeRow(c, startH, startY, endH)
	local r = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	r:SetHeight(startH)
	r.group = {
		nextY = startY,
		layouts = 0,
		Layout = function(self)
			self.layouts = self.layouts + 1
			r:SetHeight(endH)
		end,
	}
	return r
end

test("Stow.SettingsOpen returns 0, nil for invalid or already-populated rows", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local Stow = c.W.Mod("Stow.Core")

	local extra, open = Stow.SettingsOpen(nil)
	eq(extra, 0, "nil row returns 0")
	eq(open, nil, "nil row returns nil button")

	extra, open = Stow.SettingsOpen({})
	eq(extra, 0, "row without group returns 0")
	eq(open, nil, "row without group returns nil button")

	local withBelow = { group = { nextY = 0, Layout = function() end }, below = true }
	extra, open = Stow.SettingsOpen(withBelow)
	eq(extra, 0, "row with below returns 0")
	eq(open, nil, "row with below returns nil button")

	T.clean(w)
end)

test("Stow.SettingsOpen attaches below, lays out group, advances nextY, and runs once", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local Stow = c.W.Mod("Stow.Core")
	local r = makeRow(c, 40, 10, 70)

	local extra, open = Stow.SettingsOpen(r)
	ok(open ~= nil, "returns the Open button")
	ok(r.below ~= nil, "attaches container frame to r.below")
	eq(r.group.layouts, 1, "calls group:Layout once")
	eq(extra, 30, "returns height gained from Layout")
	eq(r.group.nextY, 40, "advances group.nextY by extra height")

	local extra2, open2 = Stow.SettingsOpen(r)
	eq(extra2, 0, "second call returns 0")
	eq(open2, nil, "second call returns nil button")
	eq(r.group.layouts, 1, "second call does not re-layout group")

	T.clean(w)
end)

test("Stow.SettingsOpen dims the Open button alpha when Stow.State is off", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local Stow = c.W.Mod("Stow.Core")
	local origState = Stow.State

	Stow.State = function() return "off" end
	local _, openOff = Stow.SettingsOpen(makeRow(c, 40, 0, 70))
	ok(openOff ~= nil, "returns button when off")
	eq(openOff:GetAlpha(), 0.4, "dims button alpha to 0.4 when off")

	Stow.State = function() return "on" end
	local _, openOn = Stow.SettingsOpen(makeRow(c, 40, 0, 70))
	ok(openOn ~= nil, "returns button when on")
	eq(openOn:GetAlpha(), 1, "sets button alpha to 1 when on")

	Stow.State = origState
	T.clean(w)
end)
