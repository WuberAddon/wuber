-- Localisation stage 2: the Crew page (UI/Driver/Crew.lua) reads the client's language: its headings, the fair split
-- cards, the buttons and tips, the member lines and the toasts. The checks compare with W.L / W.Lf (the shipped
-- translation, whatever its words); an English client reads exactly the English it read before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function crewPage(locale)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = locale, languageOn = true })
	w:advance(15)
	local W = a.W
	T.openDrive(a)
	W.Driver.ShowScreen("crew")
	w:advance(1)
	local s = W.Mod("UI.Driver.Screens").st.screens.crew
	s.update()
	w:advance(1)
	return w, a, W, s
end

local function tip(b, field)
	local v = b.wuberTip and b.wuberTip[field]
	if type(v) == "function" then return v(b) end
	return v
end

test("locale stage 2: a German driver's Crew page reads German (headings, split cards, buttons, tips)", function()
	local w, a, W, s = crewPage("deDE")
	eq(W.Locale.Code(), "deDE")
	ok(W.L["Fair split"] ~= "Fair split" and W.L["Run the setup again"] ~= "Run the setup again", "deDE translates the page")
	eq(s.head1.title:GetText(), W.L["In your crew"], "the crew heading")
	eq(s.splitHead.title:GetText(), W.L["Fair split"], "the split heading")
	ok(#a:findText(W.L["How the shift's gold is split"], true, true) > 0 or #a:findText(W.L["How the shift's gold is split"], false, false) > 0, "the split card's title")
	eq(tip(s.wizard, "title"), W.L["Run the setup again"], "the setup pill's tip")
	W.Drive.IsCaptain = function() return false end
	s.update()
	eq(tip(s.leave, "text"), W.L["You stop helping this captain: no more portal calls, their invites aren't accepted for you. Click twice."], "the leave tip")
	local says = W.Lf("Crew is full (%d players)", 8)
	ok(says ~= "Crew is full (8 players)", "the full-crew toast in German: " .. says)
	T.clean(w)
end)

test("locale stage 2: an English driver's Crew page reads the same English as before", function()
	local w, a, W, s = crewPage(nil)
	eq(s.head1.title:GetText(), "In your crew")
	eq(s.splitHead.title:GetText(), "Fair split")
	eq(tip(s.wizard, "title"), "Run the setup again")
	eq(W.Lf("Crew is full (%d players)", 8), "Crew is full (8 players)")
	eq(W.Lf("You're in %s's crew: you get the call to click the portal, and their invites are accepted for you.", "Ana"), "You're in Ana's crew: you get the call to click the portal, and their invites are accepted for you.")
	T.clean(w)
end)
