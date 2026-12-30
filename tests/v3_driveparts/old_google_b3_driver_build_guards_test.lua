-- Cases taken out of tests/mutation/google_b3_driver_build_guards_test.lua when version 3 was split up: they look at the screens of the part "driveparts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- guards the way from the Drive tab's first page to the console (3.0.0: the crew setup's Back; before that a link on the welcome page)
test("mutation b3 driver build: a Warlock in Advanced mode who goes back from the first page is marked welcomed and gets the console", function()
	local w = T.newWorld()
	local a = T.rider(w, T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	a.W.SetAdvanced(true) -- (Simple shows no way round the setup)
	local ch = a.W.Char()
	ch.wizard, ch.welcomed = false, false
	T.openDrive(a)
	ch.wizard, ch.welcomed = false, false
	a.W.Driver.RefreshNow()
	w:advance(1)
	local v = a.W.Mod("UI.Driver.Wizard").view
	ok(v and v.back and v.back:IsVisible(), "control: the way back is there")
	ok(a.W.Char().welcomed ~= true, "control: not welcomed yet")
	a:clickOn(v.back)
	w:advance(1)
	eq(a.W.Char().welcomed, true, "it sets welcomed = true")
	ok(a.W.Driver.ui.console:IsVisible(), "and the console is up")
	T.clean(w)
end)
