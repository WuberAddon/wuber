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

---------------------------------------------------------------------------
-- 2. Wuber/UI/Bird.lua
---------------------------------------------------------------------------

local function setupBirdCard(ctx)
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.birdTip = true
	W.UI.MayOpen = function() return true end
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		short = "Mia",
		dest = "Tarren Mill",
		price = 5000,
		state = "open",
		team = 3,
		heard = c.env.GetTime(),
	}
	W.db.flights = W.db.flights or {}
	W.db.flights["H|undercity|tarren mill"] = { t = 240, tat = c.env.time(), tsrc = "own" }
	local nodes = {
		{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
		{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	}
	w:openTaxiMap(c, nodes)
	w:advance(0.5)
	local Bird = W.Mod("UI.Bird")
	local card = Bird.Card()
	ok(card ~= nil and isShown(card), "Bird card is shown")
	return Bird, card
end

test("buttons b12 Bird: Book pill opens confirm screen and hides Bird card", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	ok(isVisible(card.open), "Book pill is visible")
	ctx.c:clickOn(card.open)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Book hid Bird card")
	eq(ctx.W.UI.state.screen, "confirm", "clicking Book opened confirm screen")
	eq(ctx.W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Bird: Close button hides Bird card", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	ok(isVisible(card.x), "Close button is visible")
	ctx.c:clickOn(card.x)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Close hid Bird card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Bird: the card has no Don't show again button, and Close leaves birdTip on", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	eq(card.never, nil, "no Don't show again button on the card")
	ctx.c:clickOn(card.x)
	ctx.w:advance(0.5)
	ok(ctx.W.db.birdTip ~= false, "birdTip stays on")
	ok(not isShown(card), "Close hid Bird card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Bird: clicking Bird card itself opens confirm screen and hides card", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	ctx.c:clickOn(card)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Bird card hid Bird card")
	eq(ctx.W.UI.state.screen, "confirm", "clicking Bird card opened confirm screen")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 3. Wuber/UI/Driver/Mini.lua
---------------------------------------------------------------------------

local function showCrewOffer(ctx, fromName)
	local W = ctx.W
	W.UI.CrewOffer(fromName or "Bob Stone", "Bob's Rides")
	ctx.w:advance(0.3)
	local f = W.Mod("UI.Driver.Mini").st and W.Mod("UI.Driver.Mini").st.offer
	if not f then
		-- offerCard is a module local; find it via visible children of UIParent
		for _, ch in ipairs({ ctx.c.env.UIParent:GetChildren() }) do
			if ch:IsShown() and ch.yes and ch.no and ch.never then f = ch break end
		end
	end
	ok(f ~= nil and isShown(f), "Crew offer card is shown")
	return f
end

test("buttons b12 Mini: Crew offer Yes pill accepts offer and hides card", function()
	local ctx = Lib.newWorld()
	local f = showCrewOffer(ctx, "Bob Stone")
	ok(isVisible(f.yes), "Yes pill is visible")
	ctx.c:clickOn(f.yes)
	ctx.w:advance(0.5)
	ok(not isShown(f), "clicking Yes hid crew offer card")
	local vis = table.concat(ctx.c:visibleTexts(), " | ")
	ok(vis:find("crew", 1, true) ~= nil, "toast confirms crew membership")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Mini: Crew offer No thanks pill declines offer and hides card", function()
	local ctx = Lib.newWorld()
	local f = showCrewOffer(ctx, "Bob Stone")
	ok(isVisible(f.no), "No thanks pill is visible")
	ctx.c:clickOn(f.no)
	ctx.w:advance(0.5)
	ok(not isShown(f), "clicking No thanks hid crew offer card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Mini: Crew offer Hide them button hides sender and hides card", function()
	local ctx = Lib.newWorld()
	local f = showCrewOffer(ctx, "Bob Stone")
	ok(isVisible(f.never), "Hide them button is visible")
	ctx.c:clickOn(f.never)
	ctx.w:advance(0.5)
	eq(ctx.W.db.hidden["bob stone"], true, "sender added to hidden list")
	ok(not isShown(f), "clicking Hide them hid crew offer card")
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
	ctx.w:advance(0.3)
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
-- 4. Wuber/UI/FlightPins.lua
---------------------------------------------------------------------------

test("buttons b12 FlightPins: clicking flight price tag opens confirm screen for driver", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.birdTip = false
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		short = "Mia",
		dest = "Tarren Mill",
		price = 5000,
		state = "open",
		team = 3,
		heard = c.env.GetTime(),
	}
	local nodes = {
		{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
		{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	}
	w:openTaxiMap(c, nodes)
	w:advance(0.5)
	local Mod = W.Mod("UI.FlightPins")
	local pins = Mod.Pins()
	ok(#pins >= 1, "at least one flight price tag is drawn")
	local tag = pins[1].tag
	ok(isVisible(tag), "flight price tag is visible")
	c:clickOn(tag)
	w:advance(0.5)
	eq(W.UI.state.screen, "confirm", "clicking flight price tag opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#w.errors, ctx.errors0, "no Lua errors")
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

---------------------------------------------------------------------------
-- 6. Wuber/UI/Rider/WorldMap.lua
---------------------------------------------------------------------------

local function showWorldMap(ctx)
	local W, c = ctx.W, ctx.c
	local Mod = W.Mod("UI.Rider.WorldMap")
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.Show("home")
	W.UI.Fold.IsUnfolded = function() return true end
	local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	holder:SetSize(360, 544)
	holder:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 20, -20)
	holder:SetFrameStrata("DIALOG")
	Mod.Build(holder)
	ok(Mod.Show("world"), "Mod.Show(world) succeeded")
	ctx.w:advance(0.5)
	return Mod
end

test("buttons b12 WorldMap: clicking driver pin opens confirm screen", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local Mod = showWorldMap(ctx)
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		dest = "Orgrimmar",
		price = 5000,
		state = "open",
		team = 3,
		heard = c.env.GetTime(),
	}
	ok(Mod.Show("world"), "WorldMap world view refreshed")
	w:advance(0.5)
	local pin
	for _, wm in pairs(Mod.cache.maps) do
		for _, p in ipairs(wm.pins or {}) do
			if p:IsShown() and p.key == "mia runner" then pin = p break end
		end
		if pin then break end
	end
	ok(pin ~= nil and isVisible(pin), "driver pin is visible on Rider WorldMap")
	c:clickOn(pin)
	w:advance(0.5)
	eq(W.UI.state.screen, "confirm", "clicking Rider WorldMap driver pin opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 WorldMap: clicking own driver pin switches to Drive tab", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local Mod = showWorldMap(ctx)
	W.Drive.SetOpen(true)
	w:advance(0.3)
	ok(Mod.Show("world"), "WorldMap world view refreshed with own driver pin")
	w:advance(0.5)
	local ownPin
	for _, wm in pairs(Mod.cache.maps) do
		if wm.ownPin and wm.ownPin:IsShown() then ownPin = wm.ownPin break end
	end
	ok(ownPin ~= nil and isVisible(ownPin), "own driver pin is visible on Rider WorldMap")
	c:clickOn(ownPin)
	w:advance(0.5)
	eq(W.UI.state.tab, "Drive", "clicking own driver pin switched to Drive tab")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
