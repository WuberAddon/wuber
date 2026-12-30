-- Cases taken out of tests/mutation/b13_driver_sheets_messages_guards_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- guards Wuber/UI/Settings/Pages.lua:73 (if cond negated: mayTravel returns false when not wasShown or wide)
-- guards Wuber/UI/Settings/Pages.lua:77 (return true->false: mayTravel returns true when folded and shown)
test("mutation b13 driver settings pages: mayTravel is true only when folded and already shown", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(1)
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	w:advance(1)
	local Pages = W.Mod("UI.Settings.Pages")
	eq(Pages.mayTravel(W.UI.state, false), false, "false when window was not shown")
	eq(Pages.mayTravel(W.UI.state, true), true, "true when folded and already shown")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Pages.lua:170 (drop statement: options page shows combat warning and does not open settings)
-- guards Wuber/UI/Settings/Pages.lua:175 (drop statement: options page sets overOptions when clicked out of combat)
test("mutation b13 driver settings pages: options page button warns in combat and opens settings out of combat", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local Pages = W.Mod("UI.Settings.Pages")
	local f = Pages.optionsFrame()
	ok(f ~= nil and f.openBtn ~= nil, "options page and its Open button exist")
	f:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	f:Show()
	w:enterCombat(r)
	r:clickOn(f.openBtn)
	eq(plain(f.status:GetText()), "In combat. Try again when it ends.", "combat message shown")
	eq(W.UI.IsShown(), false, "window stays closed in combat")
	w:leaveCombat(r)
	r:clickOn(f.openBtn)
	w:advance(1)
	eq(plain(f.status:GetText()), "", "status cleared out of combat")
	eq(W.UI.state.overOptions, true, "overOptions set")
	ok(W.UI.IsShown(), "settings window opened")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Pages.lua:259 (local n: creditsText formats pioneer drivers and riders)
-- guards Wuber/UI/Settings/Pages.lua:263 (return -> nil: creditsText returns formatted credits)
test("mutation b13 driver settings pages: creditsText formats pioneer names and returns nil when empty", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local Pages = W.Mod("UI.Settings.Pages")
	local origPioneers = W.PioneerNames
	W.PioneerNames = function() return { drivers = { "Alpha" }, riders = { "Beta" } } end
	local txt = plain(Pages.creditsText())
	ok(txt and txt:find("Drivers: Alpha", 1, true), "drivers listed in credits")
	ok(txt and txt:find("Riders: Beta", 1, true), "riders listed in credits")
	W.PioneerNames = function() return { drivers = {}, riders = {} } end
	eq(Pages.creditsText(), nil, "nil when both lists are empty")
	W.PioneerNames = origPioneers
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Pages.lua:280 (if cond negated: sectionRanges includes only shown sections)
test("mutation b13 driver settings pages: sectionRanges returns shown sections in order", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.UI.OpenSettings("window")
	w:advance(1)
	local Pages = W.Mod("UI.Settings.Pages")
	local ranges = Pages.sectionRanges()
	ok(#ranges >= 3, "at least 3 sections shown")
	local hasRiding, hasDriving = false, false
	for _, sec in ipairs(ranges) do
		if sec.key == "riding" then hasRiding = true end
		if sec.key == "driving" then hasDriving = true end
		ok(sec.bottom >= sec.top, "section bottom >= top for " .. tostring(sec.key))
	end
	ok(hasRiding, "riding section included")
	ok(not hasDriving, "driving section hidden for non-warlock rider")
	T.clean(w)
end)
