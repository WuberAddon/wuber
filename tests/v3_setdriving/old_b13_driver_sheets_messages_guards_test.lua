-- Cases taken out of tests/mutation/b13_driver_sheets_messages_guards_test.lua when version 3 was split up: they look at the screens of the part "setdriving" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- UI.Settings.Pages
---------------------------------------------------------------------------

-- guards Wuber/UI/Settings/Pages.lua:32 (return -> nil: timeFormat rounds copper to whole gold per hour)
test("mutation b13 driver settings pages: timeFormat rounds copper to gold per hour", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Pages = r.W.Mod("UI.Settings.Pages")
	eq(Pages.timeFormat(25000), "3g / hour", "25000 copper rounds to 3g / hour")
	eq(Pages.timeFormat(120000), "12g / hour", "120000 copper is 12g / hour")
	T.clean(w)
end)
