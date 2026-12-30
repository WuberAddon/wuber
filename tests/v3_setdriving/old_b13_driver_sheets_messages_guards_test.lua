-- Cases taken out of tests/mutation/b13_driver_sheets_messages_guards_test.lua when version 3 was split up: they look at the screens of the part "setdriving" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- UI.Settings.Pages
---------------------------------------------------------------------------

-- (3.0.0) "My time is worth" is gone: its words for the gold an hour, its row, and the number it saved is read by no page of Settings
test("settings: no price for the player's own time: not a row, not in the search, not on the first page", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.SetAdvanced(true)
	W.db.timeValue, W.db.timeValueSet = 250000, true -- (saved by an older version)
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.OpenSettings("riding")
	w:advance(1)
	eq(W.Mod("UI.Settings.Pages").timeFormat, nil, "no words for it")
	eq(W.UI.settings.controls.timeValue, nil, "no slider")
	eq(#r:findText("My time is worth", false, true), 0, "no such words")
	local Find = W.Mod("UI.Settings.Find")
	eq(Find.summary("riding"), "Auto-accept on", "the first page says nothing of gold an hour")
	for _, m in ipairs(Find.match("worth")) do ok(m.label ~= "My time is worth", "nor does the search find it") end
	eq(W.db.timeValue, 250000, "what was saved stays saved")
	T.clean(w)
end)
