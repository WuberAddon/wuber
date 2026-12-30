-- (3.0) The Drive tab of somebody who drives for nobody yet says all it has to say without a scroll, in every language, on the folded page.
-- In the shipped fonts' real letter widths. That page is the crew setup (UI.Driver.Wizard); with nobody, one and two friends there it is
-- checked in tests/locale/welcome_skip_fit_test.lua, here with a full party, and on a page that is far too low.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "v3 drive parts: the welcome fits"
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local TL = dofile("tools/preview/textlayout.lua")
local FRIENDS = { "Mia Mage", "Wim Mage", "Zoe Lock", "Gus Mage" }

local function welcome(class, loc)
	local w = T.newWorld()
	local c = w:addClient("Anita", { spot = "Orgrimmar", class = class, locale = loc, languageOn = loc ~= "enUS", simple = true })
	for _, n in ipairs(FRIENDS) do w:addBot(n, { spot = "Orgrimmar", class = n:find("Lock") and "WARLOCK" or "MAGE" }) end
	T.settle(w)
	w:group({ "Anita", FRIENDS[1], FRIENDS[2], FRIENDS[3], FRIENDS[4] })
	local ch = c.W.Char()
	ch.wizard, ch.welcomed, ch.driveTab = false, false, true
	c.W.UI.Toggle(true)
	w:advance(2.5)
	c.W.UI.SelectTab("Drive")
	w:advance(3)
	return w, c, c.W.Mod("UI.Driver.Wizard").view
end
local function real(run)
	local old = H.textMetrics
	H.textMetrics = TL
	local good, err = pcall(run)
	H.textMetrics = old
	if not good then error(err, 0) end
end

for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 drive parts: the welcome fits without a scroll, " .. loc, function()
		real(function()
			for _, class in ipairs({ "WARLOCK", "MAGE" }) do
				local w, _, v = welcome(class, loc)
				ok(v.main:IsVisible() and v.hero:IsVisible(), class .. ": the page, its button and its picture show")
				eq(#v.people.list, 4, class .. ": four friends stand on it")
				eq(v.column.scroll.max, 0, class .. ": nothing to scroll")
				local air = v.people.list[4]:GetBottom() - v.main:GetTop()
				ok(air >= 8, ("%s: the last friend ends %.1f above the button (want 8 or more)"):format(class, air))
				eq(v.hero.portal:GetHeight(), 40, class .. ": the picture is a small one, and whole")
				T.clean(w)
			end
		end)
	end)
end

test("v3 drive parts: a page far too low for its parts scrolls, says so, and never lies over its button", function()
	real(function()
		local w, _, v = welcome("WARLOCK", "enUS")
		local home = v.frame:GetHeight()
		local function high(h)
			v.frame:ClearAllPoints()
			v.frame:SetPoint("TOPLEFT", v.frame:GetParent(), "TOPLEFT", 0, 0)
			v.frame:SetPoint("TOPRIGHT", v.frame:GetParent(), "TOPRIGHT", 0, 0)
			v.frame:SetHeight(h)
			v.paint()
			w:advance(0.5)
		end
		high(home)
		eq(v.column.scroll.max, 0, "the page's own height: nothing to scroll")
		high(home - 220)
		ok(v.column.scroll.max > 0 and v.column.cueLabel:IsVisible(), "far too low: it scrolls and says so")
		ok(v.column.scroll:GetBottom() >= v.main:GetTop(), "its view ends over the button")
		high(home)
		eq(v.column.scroll.max, 0, "high again: as before")
		T.clean(w)
	end)
end)
