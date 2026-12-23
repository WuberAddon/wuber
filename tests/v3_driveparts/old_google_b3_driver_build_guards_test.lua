-- Cases taken out of tests/mutation/google_b3_driver_build_guards_test.lua when version 3 was split up: they look at the screens of the part "driveparts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- guards Wuber/UI/Driver/Build.lua:792 (negate if not IsWarlock() in welcome skip OnClick)
test("mutation b3 driver build: warlock clicking Just open the console on welcome marks welcomed and opens console", function()
	local w = T.newWorld()
	local a = T.rider(w, T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	T.openDrive(a)
	a.W.UI.ShowDrive("welcome")
	w:advance(1)
	local welcome = a.W.Driver.ui.welcome
	ok(welcome and welcome.skip, "control: welcome skip button exists")
	local ch = a.W.Char()
	ch.wizard, ch.welcomed, ch.drive = false, false, false -- (the page is up, and is clicked as a player does)
	a.W.SetAdvanced(true) -- (Simple shows a Warlock no way round the setup)
	a.W.Driver.RefreshNow()
	w:advance(1)
	a:clickOn(welcome.skip)
	w:advance(1)
	eq(a.W.Char().welcomed, true, "warlock clicking Just open the console sets welcomed = true")
	T.clean(w)
end)
