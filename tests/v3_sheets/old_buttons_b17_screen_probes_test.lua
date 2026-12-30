-- Cases taken out of tests/buttons/b17_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "sheets" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 4. The driver console (Wuber/UI/Driver/Build.lua; the fare, today's take and the mode bar: State.lua; Open, Pause, Advertise,
-- Warlocks: Console.lua)
---------------------------------------------------------------------------

local function openDriveConsole(ctx)
	local W = ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	ctx.w:advance(0.5)
	if W.Driver and W.Driver.RefreshNow then W.Driver.RefreshNow() end
	return W.Driver.ui.console
end

test("buttons b17 Driver Build: Open, Pause, Advertise (closed), Fare, and Today controls", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local v = openDriveConsole(ctx)
	ok(v and isVisible(v.open) and isVisible(v.pause) and isVisible(v.advert), "console controls are visible")

	-- Clicking Advertise while closed toasts
	eq(W.Drive.IsOpen(), false, "driver starts closed")
	c:clickOn(v.advert)
	w:advance(0.3)
	local vis = table.concat(c:visibleTexts(), " | ")
	ok(vis:find("Open first, then advertise", 1, true) ~= nil, "clicking Advertise while closed toasts")

	-- Clicking Open takes driver online
	c:clickOn(v.open)
	w:advance(0.4)
	eq(W.Drive.IsOpen(), true, "clicking Open took driver online")

	-- Clicking Pause toggles paused state
	c:clickOn(v.pause)
	w:advance(0.3)
	eq(W.Drive.IsPaused(), true, "clicking Pause paused driver")
	w:advance(0.7) -- (3.0.0) the button says Resume now: it takes no click in its first half second, so a double click never pauses and resumes in one go
	c:clickOn(v.pause)
	w:advance(0.3)
	eq(W.Drive.IsPaused(), false, "clicking Resume unpaused driver")

	-- Clicking Open (now Close) takes driver offline
	c:clickOn(v.open)
	w:advance(0.4)
	eq(W.Drive.IsOpen(), false, "clicking Close took driver offline")

	-- Clicking Fare button opens price and place sheet
	ok(isVisible(v.fare), "Fare button is visible")
	c:clickOn(v.fare)
	w:advance(0.4)
	local ps = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.sheet
	ok(ps and ps.frame and ps.frame.open == true, "clicking Fare opened price and place sheet")
	if ps and ps.frame and ps.frame.close then c:clickOn(ps.frame.close) w:advance(0.4) end

	-- Clicking Today frame opens Earnings screen
	ok(isVisible(v.today), "Today frame is visible")
	c:clickOn(v.today)
	w:advance(0.4)
	eq(W.Driver.CurrentScreen(), "earnings", "clicking Today opened Earnings screen")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b17 Driver Build: Mode bar switches Sell/Raid and Warlocks pill opens raidpick", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local v = openDriveConsole(ctx)
	ok(v and isVisible(v.modeBar), "mode bar is visible")
	local raidBtn = v.modeBar.buttons[2]
	local sellBtn = v.modeBar.buttons[1]
	ok(isVisible(raidBtn) and isVisible(sellBtn), "Sell and Raid mode buttons are visible")

	c:clickOn(raidBtn)
	w:advance(0.4)
	eq(W.Drive.Mode(), "raid", "clicking Raid summons switched to raid mode")
	ok(isVisible(v.pick), "Warlocks pill is visible in raid mode")

	w:advance(0.7) -- (3.0.0) Warlocks came up where Advertise was: it takes no click in its first half second
	c:clickOn(v.pick)
	w:advance(0.4)
	local rp = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.raidpick
	ok(rp and rp.frame and rp.frame.open == true, "clicking Warlocks pill opened raidpick sheet")
	if rp and rp.frame and rp.frame.close then c:clickOn(rp.frame.close) w:advance(0.4) end

	c:clickOn(sellBtn)
	w:advance(0.4)
	eq(W.Drive.Mode(), "sell", "clicking Sell summons switched back to sell mode")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
