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

test("login lazy: seenBlock, custom tip picker, and driver queue rows stay unbuilt at login and build on demand", function()
	local w, r, UI = login()
	local homeEmpty = UI.state.screens.home.empty
	local found = UI.state.screens.found
	local D = r.W.Driver
	ok(homeEmpty.seenBlock.built == nil and #homeEmpty.seenBlock.rows == 0, "seenBlock children are not built at login")
	ok(found.pick.built == nil and #found.pick.keys == 0, "custom tip picker buttons are not built at login")
	eq(#D.ui.console.rows, 0, "driver queue rows are not pre-built at login")

	-- Seen-today block builds on demand when empty Home has seen-today drivers
	local nowT = r.env.time()
	r.W.db.seenDrivers = { ["anita lift"] = { name = "Anita Lift", place = "Orgrimmar", at = nowT - 600, ruleset = r.W.Ruleset and r.W.Ruleset() or nil } }
	r.W.db.coach = false
	UI.Toggle(true)
	w:advance(3)
	UI.EndCoach()
	w:advance(1)
	UI.RefreshNow()
	ok(homeEmpty.seenBlock.built == true and #homeEmpty.seenBlock.rows == 3 and H.visible(homeEmpty.seenBlock), "seenBlock builds on demand when shown")
	local rows = homeEmpty.seenBlock.rows
	UI.RefreshNow()
	ok(homeEmpty.seenBlock.rows == rows, "seenBlock is built only once")

	-- Custom tip picker builds on demand when an arrived ride shows on Found
	ok(found.pick.built == nil and #found.pick.keys == 0, "custom tip picker stays unbuilt while browsing Home")
	r.W.SetAdvanced(true)
	r.W.ride = { id = 1, state = "arrived", driver = "Anita Lift", driverKey = "anita lift", dest = "Orgrimmar", price = 5000 }
	r.W.db.tipPct = 0
	UI.Show("found")
	w:advance(2)
	ok(found.pick.built == true and #found.pick.keys == #UI.TIP_STOPS, "custom tip picker builds on demand for an arrived ride")
	r:clickOn(found.tipKeys[4])
	w:advance(1)
	ok(H.visible(found.pick), "custom tip picker shows when Custom is clicked")

	-- Driver queue rows build on demand when a rider enters the queue
	local w2 = T.newWorld()
	local d = T.driver(w2, T.ANITA)
	T.settle(w2)
	eq(#d.W.Driver.ui.console.rows, 0, "driver login also starts with 0 pre-built queue rows")
	local bob = { name = "Bob Stone", key = "bob stone", state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	d.W.Drive.Sorted = function() return { bob } end
	d.W.Drive.customers = { [bob.key] = bob }
	d.W.Drive.IsOpen = function() return true end
	T.openDrive(d)
	w2:advance(2)
	d.W.Driver.RefreshNow()
	ok(#d.W.Driver.ui.console.rows >= 1 and H.visible(d.W.Driver.ui.console.rows[1]), "driver queue row builds on demand for a rider")
	T.clean(w) T.clean(w2)
end)

test("login lazy: first build of seenBlock, custom tip picker, and driver queue rows succeeds in combat", function()
	local w, r, UI = login()
	local homeEmpty = UI.state.screens.home.empty
	local found = UI.state.screens.found
	ok(homeEmpty.seenBlock.built == nil and #homeEmpty.seenBlock.rows == 0, "seenBlock unbuilt before combat")
	ok(found.pick.built == nil and #found.pick.keys == 0, "custom tip picker unbuilt before combat")

	w:enterCombat(r)
	eq(r.env.InCombatLockdown(), true, "rider is in combat")

	-- 1. First build of seenBlock during combat
	local nowT = r.env.time()
	r.W.db.seenDrivers = { ["anita lift"] = { name = "Anita Lift", place = "Orgrimmar", at = nowT - 600, ruleset = r.W.Ruleset and r.W.Ruleset() or nil } }
	r.W.db.coach = false
	UI.Toggle(true)
	w:advance(3)
	UI.EndCoach()
	w:advance(1)
	UI.RefreshNow()
	ok(homeEmpty.seenBlock.built == true and #homeEmpty.seenBlock.rows == 3 and H.visible(homeEmpty.seenBlock), "seenBlock builds and shows cleanly in combat")

	-- 2. First build of Custom tip picker during combat
	ok(found.pick.built == nil and #found.pick.keys == 0, "custom tip picker still unbuilt before arrived ride in combat")
	r.W.SetAdvanced(true)
	r.W.ride = { id = 1, state = "arrived", driver = "Anita Lift", driverKey = "anita lift", dest = "Orgrimmar", price = 5000 }
	r.W.db.tipPct = 0
	UI.Show("found")
	w:advance(2)
	ok(found.pick.built == true and #found.pick.keys == #UI.TIP_STOPS, "custom tip picker builds cleanly in combat")
	r:clickOn(found.tipKeys[4])
	w:advance(1)
	ok(H.visible(found.pick), "custom tip picker shows cleanly in combat")

	eq(#w.violations, 0, "zero protected-frame violations on rider in combat: " .. T.list(w.violations))
	eq(#w.blocked, 0, "zero blocked actions on rider in combat")
	eq(#w.errors, 0, "zero Lua errors on rider in combat: " .. T.list(w.errors))

	-- 3. First build of driver queue row during combat
	local w2 = T.newWorld()
	local d = T.driver(w2, T.ANITA)
	T.settle(w2)
	eq(#d.W.Driver.ui.console.rows, 0, "driver queue rows unbuilt before combat")

	w2:enterCombat(d)
	eq(d.env.InCombatLockdown(), true, "driver is in combat")

	local bob = { name = "Bob Stone", key = "bob stone", state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	d.W.Drive.Sorted = function() return { bob } end
	d.W.Drive.customers = { [bob.key] = bob }
	d.W.Drive.IsOpen = function() return true end
	T.openDrive(d)
	w2:advance(2)
	d.W.Driver.RefreshNow()
	ok(#d.W.Driver.ui.console.rows >= 1 and H.visible(d.W.Driver.ui.console.rows[1]), "driver queue row builds and shows cleanly in combat")

	eq(#w2.violations, 0, "zero protected-frame violations on driver in combat: " .. T.list(w2.violations))
	eq(#w2.blocked, 0, "zero blocked actions on driver in combat")
	eq(#w2.errors, 0, "zero Lua errors on driver in combat: " .. T.list(w2.errors))

	T.clean(w) T.clean(w2)
end)
