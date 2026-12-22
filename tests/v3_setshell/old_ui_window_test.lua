-- Cases taken out of tests/ui/window_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("ui.window: direct UI.OpenSettings and UI.OpenHelp before first open build the window on demand", function()
	local w = T.newWorld({ screenW = 1920, screenH = 1080 })
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local UI = r.W.UI
	ok(not UI.state.winBuilt, "deferred at login")
	ok(UI.OpenSettings() ~= false, "UI.OpenSettings succeeds before first open")
	ok(UI.state.winBuilt and UI.SettingsShown(), "Settings built and shown")
	UI.CloseSettings(true)
	UI.Toggle(false)
	w:advance(1)
	T.clean(w)

	local w2 = T.newWorld({ screenW = 1920, screenH = 1080 })
	local r2 = T.rider(w2, T.TESTCHAR)
	w2:advance(15)
	local UI2 = r2.W.UI
	ok(not UI2.state.winBuilt, "deferred at login (help)")
	ok(UI2.OpenHelp() ~= false, "UI.OpenHelp succeeds before first open")
	ok(UI2.state.winBuilt and UI2.HelpShown(), "Help built and shown")
	eq(#w2.errors, 0, "zero Lua errors")
	T.clean(w2)
end)
