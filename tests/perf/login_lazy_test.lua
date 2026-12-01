-- tests/perf/login_lazy_test.lua: Settings is built the first time the window opens, not at login.
-- The login memory budget (tests/fixtures/scene-budgets.lua) holds the saving; this file holds the behaviour:
-- nothing of Settings exists at login, the window's first open builds it once, and every way into Settings still works.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function kb()
	collectgarbage("collect") collectgarbage("collect")
	return collectgarbage("count")
end

local function login()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	return w, r, r.W.UI, r.W.Mod("UI.Settings.Rows").st
end

test("login lazy: Settings is not built at login and the window's first open builds it, once", function()
	local w, r, UI, st = login()
	ok(st.panel == nil, "no Settings panel at login")
	ok(not UI.SettingsShown(), "Settings is not showing")
	local before = kb()
	UI.Toggle(true)
	w:advance(3)
	local after = kb()
	ok(st.panel ~= nil, "the first open built the panel")
	ok(after - before > 3000, ("the first open pays the memory Settings holds: %.0f KB"):format(after - before))
	local panel, controls = st.panel, st.controls
	UI.Toggle(false) w:advance(1)
	UI.Toggle(true) w:advance(1)
	ok(st.panel == panel and st.controls == controls, "a second open builds nothing again")
	T.clean(w)
end)

test("login lazy: the cog, the slash command and a direct open still show the same Settings", function()
	local w, r, UI, st = login()
	UI.Toggle(true) w:advance(3)
	r:clickOn(UI.state.gear) w:advance(1)
	ok(UI.SettingsShown() and H.visible(st.panel), "the cog shows Settings")
	ok(st.controls.sound and st.controls.mapPins and st.controls.fx, "its switches are there")
	UI.CloseSettings(true) w:advance(1)
	ok(not UI.SettingsShown(), "closed")
	-- Settings asked for while the window was never opened (the game's Options button, a slash command)
	local w2, r2, UI2, st2 = login()
	ok(st2.panel == nil, "second login: no panel")
	ok(UI2.OpenSettings(), "OpenSettings answers true")
	w2:advance(2)
	ok(UI2.SettingsShown() and H.visible(st2.panel), "Settings shows although the window was never opened")
	T.clean(w) T.clean(w2)
end)
