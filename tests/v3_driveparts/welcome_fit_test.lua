-- (3.0) The Drive welcome says all it has to say without a scroll, in every language, on the folded page: where a language's words are
-- longer its parts stand closer together and the title is a size smaller. In the shipped fonts' real letter widths.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "v3 drive parts: the welcome fits"
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local TL = dofile("tools/preview/textlayout.lua")

local function welcome(class, loc)
	local w = T.newWorld()
	local c = w:addClient("Anita", { spot = "Orgrimmar", class = class, locale = loc, languageOn = loc ~= "enUS", simple = false })
	T.settle(w)
	local ch = c.W.Char()
	ch.wizard, ch.welcomed = false, false
	c.W.UI.Toggle(true)
	w:advance(2.5)
	c.W.UI.SelectTab("Drive")
	w:advance(3)
	return w, c, c.W.Driver.ui.welcome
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
				local w, c, v = welcome(class, loc)
				ok(v:IsVisible() and v.skip:IsVisible() and v.art:IsVisible(), class .. ": the welcome, its link and its picture show")
				eq(v.column.scroll.max, 0, class .. ": nothing to scroll")
				local air = v.need:GetBottom() - v.go:GetTop()
				ok(air >= 8, ("%s: the last words end %.1f above the button (want 8 or more)"):format(class, air))
				eq(v.art:GetHeight(), 88, class .. ": the picture is whole")
				T.clean(w)
			end
		end)
	end)
end

test("v3 drive parts: the welcome's parts stand closer only while the words are too long for the page", function()
	real(function()
		local w, c, v = welcome("WARLOCK", "enUS")
		local L, D = c.W.L, c.W.Driver
		local usual, title = v.title:GetTop() - v.need:GetBottom(), v.title.wuberPx
		local Build = c.W.Mod("UI.Driver.Build")
		local home = v:GetHeight()
		v:SetHeight(home) -- (a page of its own height from here on)
		local function high(h)
			v:ClearAllPoints()
			v:SetPoint("TOPLEFT", v:GetParent(), "TOPLEFT", 0, 0)
			v:SetPoint("TOPRIGHT", v:GetParent(), "TOPRIGHT", 0, 0)
			v:SetHeight(h)
			Build.paintWelcome(v)
		end
		high(home)
		eq(v.title:GetTop() - v.need:GetBottom(), usual, "the same page, the same places")
		high(home - 40)
		ok(v.title:GetTop() - v.need:GetBottom() < usual, "a lower page: the parts stand closer")
		ok(v.title.wuberPx < title, "and the title is a size smaller")
		eq(v.column.scroll.max, 0, "nothing to scroll")
		high(home)
		eq(v.title:GetTop() - v.need:GetBottom(), usual, "high again: as before")
		eq(v.title.wuberPx, title, "the title too")
		high(home - 150)
		ok(v.column.scroll.max > 0 and v.column.cueLabel:IsVisible(), "far too low: it scrolls and says so")
		ok(v.column.scroll:GetBottom() >= v.go:GetTop() + 8, "its view ends over the button")
		T.clean(w)
	end)
end)
