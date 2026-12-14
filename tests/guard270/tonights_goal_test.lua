-- Guard tests for 2.6.5: Tonight's goal (Earnings, Drive console bar, Shift complete).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverSt(d)
	return d.W.Mod("UI.Driver.Screens").st
end

local function openEarnings(d, w)
	T.openDrive(d)
	d.W.SetAdvanced(false)
	d.W.UI.ShowDrive("earnings")
	if w then w:advance(1) end
	d.W.Driver.RefreshNow()
	return driverSt(d).screens.earnings
end

local function openConsole(d, w)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	if w then w:advance(0.5) end
	d.W.Driver.RefreshNow()
	return d.W.Driver.ui and d.W.Driver.ui.console
end

test("guard270: setting Tonight's goal on Earnings persists on this character and shows on the Drive console bar", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)

	local ear = openEarnings(d, w)
	ok(ear and ear.goalRow and ear.goalRow:IsShown(), "Earnings shows the Tonight's goal row")
	ok(ear.goalRow.btn and ear.goalRow.btn:IsShown(), "Earnings shows the Set goal button")
	eq(d.W.Driver.GoalCopper(), 0, "Tonight's goal starts off")

	-- Click Set goal on Earnings -> cycles to the first preset (2g = 20000c)
	d:clickOn(ear.goalRow.btn)
	w:advance(0.5)
	local goal = d.W.Driver.GoalCopper()
	ok(goal > 0, "clicking Set goal sets a positive gold goal")
	eq(d.W.Drive.char().goal, goal, "goal is saved on this character's local settings")

	local con = openConsole(d, w)
	ok(con and con.goalBar and con.goalBar:IsShown(), "Drive console shows the thin goal bar when a goal is set")
	eq(con.goalBar.goalCopper, goal, "Drive console goal bar tracks the configured goal")
	eq(con.goalBar.reached, false, "goal bar starts unreached with 0 earned")
	T.clean(w)
end)

test("guard270: Drive console goal bar updates progress as fares arrive and marks Goal reached at target", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)

	d.W.Driver.SetGoalCopper(20000) -- 2g
	local con = openConsole(d)
	ok(con and con.goalBar and con.goalBar:IsShown(), "goal bar is visible on Drive console")

	-- Halfway: 1g earned
	local stHalf = d.W.Driver.ShiftGoalState({ copper = 10000, crewCopper = 0 }, false)
	ok(stHalf ~= nil, "ShiftGoalState returns state when a goal is set")
	eq(stHalf.earned, 10000, "earned copper reflects shift takings")
	eq(stHalf.reached, false, "halfway to goal is not yet reached")
	ok(stHalf.fraction > 0.49 and stHalf.fraction < 0.51, "fraction is 0.5 at half goal")

	-- Record a 2g paid ride in the active shift and repaint the bar
	d.W.Drive.LogTick()
	w:advance(1)
	d.W.Drive.LogRide(20000, T.BOB, "t", 20000)
	d.W.Fire("DRIVE_LOG")
	d.W.Driver.RefreshNow()
	eq(con.goalBar.reached, true, "goal bar marks reached once shift takings meet the goal")
	eq(con.goalBar.fraction, 1, "goal bar fill fraction is 1 when reached")
	eq(con.goalBar.right:GetText(), d.W.L["Goal reached"], "goal bar right text says Goal reached")
	T.clean(w)
end)

test("guard270: Shift complete card shows tonight's goal progress and reached state", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)

	d.W.Driver.SetGoalCopper(20000) -- 2g
	d.W.Drive.Do("PAID", T.BOB, 25000) -- 2g 50s -> goal reached

	local txt, reached = d.W.Driver.ShiftGoalText({ copper = 25000, crewCopper = 0 })
	eq(reached, true, "ShiftGoalText reports reached when shift exceeds goal")
	eq(txt, d.W.L["Goal reached"], "ShiftGoalText returns Goal reached")

	-- Open Shift complete sheet with a shift summary
	T.openDrive(d)
	d.W.Driver.lastShift = { copper = 25000, rides = 1, tips = 0, open = 600, at = w.now }
	ok(d.W.Driver.ShowSheet("shift"), "Shift complete sheet opens")
	local sh = driverSt(d).screens.shift
	ok(sh and sh.goal and sh.goal:IsShown(), "Shift complete card displays the goal progress line")
	ok(tostring(sh.goal:GetText()):find(d.W.L["Goal reached"], 1, true) ~= nil,
		"Shift complete card goal line includes Goal reached")
	T.clean(w)
end)

test("guard270: clearing Tonight's goal hides the Drive console bar", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)

	d.W.Driver.SetGoalCopper(20000)
	local con = openConsole(d)
	ok(con and con.goalBar and con.goalBar:IsShown(), "setup: goal bar is shown")

	d.W.Driver.CycleGoalCopper(true) -- right-click clears goal
	eq(d.W.Driver.GoalCopper(), 0, "clearing sets goal back to 0")
	eq(d.W.Drive.char().goal, nil, "clearing removes saved goal from character settings")
	d.W.Driver.Refresh(true)
	ok(not con.goalBar:IsShown(), "Drive console goal bar hides when goal is cleared")
	T.clean(w)
end)
