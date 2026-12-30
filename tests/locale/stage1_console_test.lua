-- Localisation stage 1: the Drive console's side pane (UI/Driver/Draw.lua) reads the client's language: the Crew
-- heading, the takings card and its tips, the title card's tip, the side chips' tips. The checks compare with W.L / W.Lf
-- (the shipped translation, whatever its words), so a native speaker's correction never breaks them; an English client
-- reads exactly the English it read before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function console(locale, list)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = locale, languageOn = true })
	w:advance(15)
	local W = a.W
	W.db.drive = W.db.drive or {}
	local s = {}
	for i, v in ipairs(list or {}) do s[i] = { total = v[1], cast = v[2] } end
	W.db.drive.summons = s
	a.wide = true
	W.db.coach = true
	W.UI.WindowWide(true)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	return w, a, W
end

local function card(a, W)
	local f = a:findText(W.Lf("Today's takings · %s", ""), false, true)[1]
	while f and not rawget(f, "avgHit") do f = f:GetParent() end
	return f
end

test("locale stage 1: a German driver's console side pane reads German (Crew, takings card, its tips)", function()
	local w, a, W = console("deDE", { { 40, 10 }, { 45, 20 }, { 50, 30 } })
	eq(W.Locale.Code(), "deDE", "the client's language is shown")
	ok(W.L["Crew"] ~= nil and W.L["Today's takings"] ~= "Today's takings", "deDE translates the takings heading")
	ok(#a:findText(W.L["Crew"], true, true) > 0, "the Crew heading in German: " .. table.concat(a:visibleTexts(), " | "))
	local c = card(a, W)
	ok(c, "the takings card, found by its German heading: " .. table.concat(a:visibleTexts(), " | "))
	if c then
		eq(c.wuberTip and c.wuberTip.title, W.L["Today's takings"], "the card's tip title")
		eq(c.wuberTip and c.wuberTip.text, W.L["What this character was paid since midnight. Earnings has the rest."], "the card's tip")
		local tip = c.avgHit and c.avgHit.wuberTip
		ok(tip, "the summons line's tip")
		eq(tip and tip.title, W.L["Your summons"], "its title")
		eq(tip and tip.text, W.Lf("Request to arrival, averaged over your last %d counted summons. Counted: no queue, arrived, paid by trade. Cast to arrival: %s.", 3, W.Lf("about %s", W.Lf("%d sec", 20))), "its text")
		ok(#a:findText(W.Lf("Your summons: %s", W.Lf("about %s", W.Lf("%d sec", 45))), true, true) > 0, "the summons line")
	end
	T.clean(w)
end)

test("locale stage 1: an English driver's console reads the same English as before", function()
	local w, a, W = console(nil, { { 40, 10 }, { 45, 20 }, { 50, 30 } })
	eq(W.Locale.Code(), "enUS")
	ok(#a:findText("Crew", true, true) > 0, "Crew")
	local c = card(a, W)
	ok(c, "the takings card")
	if c then
		eq(c.wuberTip and c.wuberTip.title, "Today's takings")
		eq(c.avgHit.wuberTip.text, "Request to arrival, averaged over your last 3 counted summons. Counted: no queue, arrived, paid by trade. Cast to arrival: about 20 sec.")
	end
	ok(#a:findText("Your summons: about 45 sec", true, true) > 0, "the summons line")
	T.clean(w)
end)
