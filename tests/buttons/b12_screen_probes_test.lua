-- Real-click probes (via Client:clickOn) for Demand, Bird, Mini, FlightPins, Pins, and WorldMap.
-- Note: Wuber/UI/Rider/Booking.lua has no clickable controls of its own; UI/Driver/State.lua's (the fare, today's take, the Sell / Raid
-- switch) are probed with the console's in b17_screen_probes_test.lua and probes/driver.lua.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function seedBounty(W, place)
	W.Bounty = W.Bounty or {}
	W.Bounty.Demand = function()
		return { { place = place, riders = 2, low = 5000, high = 5000, newest = 30 } }
	end
end

local function openDriveConsole(ctx)
	local W = ctx.W
	W.Char().wizard = true
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	ctx.w:advance(0.5)
	if W.Driver and W.Driver.RefreshNow then W.Driver.RefreshNow() end
end

---------------------------------------------------------------------------
-- 1. Wuber/UI/Driver/Demand.lua
---------------------------------------------------------------------------

test("buttons b12 Demand: console demand banner opens demand sheet", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	seedBounty(W, "Undercity")
	openDriveConsole(ctx)
	local v = W.Driver and W.Driver.ui and W.Driver.ui.console
	ok(v ~= nil and isVisible(v.demand), "demand banner is visible on Drive console")
	ctx.c:clickOn(v.demand)
	ctx.w:advance(0.5)
	local s = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.demand
	ok(s ~= nil and s.frame and s.frame.open == true, "clicking demand banner opened demand sheet")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Demand: Serve it pill when at demanded place opens price and place sheet", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	seedBounty(W, "Undercity")
	openDriveConsole(ctx)
	W.Driver.ShowSheet("demand")
	ctx.w:advance(0.5)
	local s = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.demand
	local row = s and s.rows and s.rows[1]
	ok(row ~= nil and isVisible(row.serve), "Serve it pill is visible on demand sheet")
	ctx.c:clickOn(row.serve)
	ctx.w:advance(0.5)
	local ps = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.sheet
	ok(ps ~= nil and ps.frame and ps.frame.open == true, "clicking Serve it when at place opened price and place sheet")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Demand: Serve it pill when elsewhere keeps demand sheet open and toasts", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	seedBounty(W, "Orgrimmar")
	openDriveConsole(ctx)
	W.Driver.ShowSheet("demand")
	ctx.w:advance(0.5)
	local s = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.demand
	local row = s and s.rows and s.rows[1]
	ok(row ~= nil and isVisible(row.serve), "Serve it pill is visible on demand sheet")
	ctx.c:clickOn(row.serve)
	ctx.w:advance(0.5)
	local ps = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.sheet
	ok(not (ps and ps.frame and ps.frame.open), "clicking Serve it when elsewhere did not open price sheet")
	ok(s.frame and s.frame.open == true, "demand sheet stays open")
	local vis = table.concat(ctx.c:visibleTexts(), " | ")
	ok(vis:find("Go to Orgrimmar to serve them", 1, true) ~= nil, "toast tells driver to go to Orgrimmar")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Mini: WuberDriveMini Pause and Close pills toggle paused and online state", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	W.Drive.SetOpen(true)
	ctx.w:advance(0.5)
	local mini = ctx.c.env.WuberDriveMini
	ok(mini ~= nil and isShown(mini), "WuberDriveMini is shown")
	ok(isVisible(mini.pause), "Pause pill is visible")
	ok(isVisible(mini.close), "Close pill is visible")

	ctx.c:clickOn(mini.pause)
	ctx.w:advance(0.6) -- (3.0.0: the second half of a double click is no click on Resume)
	eq(W.Drive.IsPaused(), true, "clicking Pause paused driver")

	ctx.c:clickOn(mini.pause)
	ctx.w:advance(0.3)
	eq(W.Drive.IsPaused(), false, "clicking Resume unpaused driver")

	ctx.c:clickOn(mini.close)
	ctx.w:advance(0.5)
	eq(W.Drive.IsOpen(), false, "clicking Close took driver offline")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5. Wuber/UI/Map/Pins.lua
---------------------------------------------------------------------------

test("buttons b12 Pins: clicking WorldMapFrame driver pin opens confirm screen", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local mapID = c.env.C_Map.GetBestMapForUnit("player")
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		spot = "Undercity",
		state = "open",
		seen = W.Now(),
		adAt = W.Now(),
		online = true,
		mapID = mapID,
		x = 0.5,
		y = 0.5,
	}
	W.Map.Open(mapID)
	w:advance(0.5)
	local pin
	local sc = c.env.WorldMapFrame and c.env.WorldMapFrame.ScrollContainer
	local roots = { c.env.WorldMapFrame, sc, sc and sc.Child }
	for _, root in ipairs(roots) do
		if root and root.GetChildren then
			for _, ch in ipairs({ root:GetChildren() }) do
				if ch:IsShown() and ch.key == "mia runner" then pin = ch break end
			end
		end
		if pin then break end
	end
	ok(pin ~= nil and isVisible(pin), "driver pin is visible on WorldMapFrame")
	c:clickOn(pin)
	w:advance(0.5)
	eq(W.UI.state.screen, "confirm", "clicking WorldMapFrame driver pin opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
