-- Real-click probes (via Client:clickOn) for Settings Find, Driver Crew and Screens,
-- Rider WorldMap, Share, and Coach.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 1. Wuber/UI/Settings/Find.lua
---------------------------------------------------------------------------

local function openSettingsFolded(ctx)
	local W = ctx.W
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.OpenSettings()
	ctx.w:advance(0.5)
	return W.Mod("UI.Settings.Rows").st
end

test("buttons b16 Settings Find: section card, Help card, and Report a bug card open their destinations", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local st = openSettingsFolded(ctx)
	local f = st.find
	ok(f and isVisible(f.home), "Settings home is visible")

	local ridingCard
	for _, b in ipairs(f.cards) do
		if b.key == "riding" then ridingCard = b break end
	end
	ok(isVisible(ridingCard), "Riding section card is visible")
	c:clickOn(ridingCard)
	ctx.w:advance(0.3)
	eq(st.view, "section", "clicking Riding card opened section view")
	eq(st.sec, "riding", "active section is riding")

	-- Return to Settings home, scroll to bottom, and click Help card
	W.Mod("UI.Settings.Panel").back()
	ctx.w:advance(0.3)
	f.home:ScrollTo(999, true)
	ctx.w:advance(0.2)
	ok(isVisible(f.help), "Help card is visible on Settings home")
	c:clickOn(f.help)
	ctx.w:advance(0.3)
	ok(W.UI.state.helpOpen == true or (W.UI.state.help and isVisible(W.UI.state.help)), "clicking Help card opened Help")

	-- Close Help, return to Settings home, and click Report a bug card
	if W.UI.CloseHelp then W.UI.CloseHelp(true) end
	ctx.w:advance(0.3)
	f.home:ScrollTo(999, true)
	ctx.w:advance(0.2)
	ok(isVisible(f.bug), "Report a bug card is visible on Settings home")
	c:clickOn(f.bug)
	ctx.w:advance(0.3)
	local bug = W.UI.Bug
	ok(bug and ((bug.IsOpen and bug.IsOpen()) or isVisible(bug.frame) or isVisible(bug.win)), "clicking Report a bug card opened Bug report")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b16 Settings Find: quick switch toggles setting and syncs", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local st = openSettingsFolded(ctx)
	local f = st.find
	local advQuick = f.advQuick
	ok(advQuick and isVisible(advQuick.switch), "Advanced mode quick switch is visible")
	local before = W.db.advanced == true
	c:clickOn(advQuick.switch)
	ctx.w:advance(0.3)
	local after = W.db.advanced == true
	ok(after ~= before, "clicking Advanced mode quick switch toggled W.db.advanced")
	eq(advQuick.switch.on, after, "quick switch state matches W.db.advanced")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b16 Settings Find: search match opens section, clear buttons clear query", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local st = openSettingsFolded(ctx)
	local f = st.find
	local Panel = W.Mod("UI.Settings.Panel")

	-- Search for a matching term and click the clear x button
	Panel.search("sound")
	ctx.w:advance(0.3)
	ok(isVisible(f.box.clear), "search box clear button is visible")
	ok(isVisible(f.items[1]), "first search match is visible")
	c:clickOn(f.box.clear)
	ctx.w:advance(0.3)
	eq(st.query or "", "", "clicking search box clear emptied query")
	eq(st.view, "home", "clearing search returned to home view")

	-- Search again and click the first result item
	Panel.search("sound")
	ctx.w:advance(0.3)
	ok(isVisible(f.items[1]), "first search match is visible again")
	local expectedSection = f.items[1].m and f.items[1].m.key
	c:clickOn(f.items[1])
	ctx.w:advance(0.3)
	eq(st.view, "section", "clicking search match opened section view")
	eq(st.sec, expectedSection, "opened the matched setting's section")

	-- Search for a non-matching term and click the "No settings match" Clear pill
	Panel.search("zzzznonexistent")
	ctx.w:advance(0.3)
	ok(isVisible(f.none) and isVisible(f.none.clear), "No settings match Clear pill is visible")
	c:clickOn(f.none.clear)
	ctx.w:advance(0.3)
	eq(st.query or "", "", "clicking No settings match Clear pill emptied query")
	eq(st.view, "home", "clearing empty search returned to home view")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 2. Wuber/UI/Driver/Crew.lua & 3. Wuber/UI/Driver/Screens.lua
---------------------------------------------------------------------------

local function openDriverCrew(ctx)
	local W = ctx.W
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.Driver.ShowScreen("crew")
	ctx.w:advance(0.5)
	return W.Mod("UI.Driver.Screens").st.screens.crew
end

test("buttons b16 Driver Screens: Back button returns to console and respects custom onBack", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local s = openDriverCrew(ctx)
	ok(isVisible(s.back), "Crew screen Back button is visible")

	-- Custom onBack intercepts the click
	local intercepted = 0
	s.onBack = function()
		intercepted = intercepted + 1
		return true
	end
	c:clickOn(s.back)
	ctx.w:advance(0.3)
	eq(intercepted, 1, "custom onBack was called")
	eq(W.Driver.CurrentScreen(), "crew", "custom onBack kept crew screen open")

	-- Default Back returns to console
	s.onBack = nil
	c:clickOn(s.back)
	ctx.w:advance(0.3)
	eq(W.Driver.CurrentScreen(), "console", "clicking Back returned to driver console")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b16 Driver Crew: Remove member, Add group mate, Fair split toggle, and Run setup again", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	W.db.advanced = true
	-- Seed one crew member and one non-crew group mate
	local removedName
	local offeredName
	local crewList = {
		{ name = "Helper One", key = "helper one", role = "helper", here = true },
	}
	local origRemove = W.Drive.RemoveCrew
	W.Drive.RemoveCrew = function(name)
		removedName = name
		crewList = {}
		if origRemove then pcall(origRemove, name) end
	end
	W.Drive.Crew = function() return crewList end
	W.Drive.IsCaptain = function() return true end
	W.Drive.OfferCrew = function(name)
		offeredName = name
		return true
	end
	local s = openDriverCrew(ctx)
	s.extra = { { name = "Mia Runner", key = "mia runner", class = "WARLOCK" } }
	s.update()
	ctx.w:advance(0.2)
	local memberRow = s.members.list and s.members.list[1]
	ok(memberRow and isVisible(memberRow.btn), "crew member Remove button is visible")
	c:clickOn(memberRow.btn)
	ctx.w:advance(0.3)
	eq(removedName, "Helper One", "clicking Remove called RemoveCrew for Helper One")

	-- Group mate Add button
	local otherRow = s.others.list and s.others.list[1]
	ok(otherRow and isVisible(otherRow.btn), "group mate Add button is visible")
	c:clickOn(otherRow.btn)
	ctx.w:advance(0.3)
	eq(offeredName, "Mia Runner", "clicking Add called OfferCrew for Mia Runner")

	-- Fair split segmented control ("By clicks" / "Equal")
	ok(isVisible(s.cutSeg), "Fair split segmented control is visible")
	local equalBtn = s.cutSeg.buttons and s.cutSeg.buttons[2]
	ok(isVisible(equalBtn), "Equal segment button is visible")
	c:clickOn(equalBtn)
	ctx.w:advance(0.3)
	eq(s.cutSeg.value, "equal", "clicking Equal set cutSeg value to equal")
	ok(not isShown(s.cutCasterRow), "clicking Equal hid Casters' part slider row")

	-- Run the setup again pill
	s.scroll:ScrollTo(999, true)
	ctx.w:advance(0.2)
	ok(isVisible(s.wizard), "Run the setup again pill is visible")
	c:clickOn(s.wizard)
	ctx.w:advance(0.3)
	eq(W.Driver.CurrentScreen(), "wizard", "clicking Run the setup again opened wizard")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b16 Driver Crew: Leave this crew arms on first click and leaves on second click", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local left = false
	W.Drive.IsCaptain = function() return false end
	W.Drive.Captain = function() return "Mia Runner" end
	W.Drive.LeaveCrew = function() left = true end

	local s = openDriverCrew(ctx)
	ok(isVisible(s.leave), "Leave this crew pill is visible for non-captain")
	c:clickOn(s.leave)
	ctx.w:advance(0.2)
	ok(not left, "first click only arms confirmation")
	eq(s.sure, true, "first click set confirmation flag")

	c:clickOn(s.leave)
	ctx.w:advance(0.3)
	ok(left, "second click called LeaveCrew")
	eq(W.Driver.CurrentScreen(), "console", "leaving crew returned to console")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 4. Wuber/UI/Rider/WorldMap.lua
---------------------------------------------------------------------------

local function openUnfoldedHome(ctx)
	local W = ctx.W
	W.db.coach = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	W.db.fold = { v = 1, pages = { home = true, ride = true }, narrow = false }
	W.db.mapView = "world"
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	if W.UI.Fold and not W.UI.Fold.IsUnfolded() and W.UI.Fold.Toggle then W.UI.Fold.Toggle() end
	W.UI.Refresh(true)
	ctx.w:advance(0.5)
	return W.Mod("UI.Rider.WorldMap").cache.last
end

test("buttons b16 WorldMap: Here/World segmented control switches map mode", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local wm = openUnfoldedHome(ctx)
	ok(wm and isVisible(wm.seg), "WorldMap Here/World control is visible")
	eq(wm.mode, "world", "starts in world mode")

	local hereBtn = wm.seg.buttons and wm.seg.buttons[1]
	local worldBtn = wm.seg.buttons and wm.seg.buttons[2]
	ok(isVisible(hereBtn) and isVisible(worldBtn), "Here and World buttons are visible")

	c:clickOn(hereBtn)
	ctx.w:advance(0.3)
	eq(wm.mode, "here", "clicking Here switched to here mode")
	eq(W.db.mapView, "here", "saved mapView = here")

	c:clickOn(worldBtn)
	ctx.w:advance(0.3)
	eq(wm.mode, "world", "clicking World switched back to world mode")
	eq(W.db.mapView, "world", "saved mapView = world")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b16 WorldMap: driver pin opens confirm screen and own pin switches to Drive tab", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local mapID = c.env.C_Map.GetBestMapForUnit("player")
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		short = "Mia",
		dest = "Orgrimmar",
		price = 5000,
		state = "open",
		team = 3,
		heard = c.env.GetTime(),
	}
	W.DriverBeacon = function()
		return { mapID = mapID, x = 0.52, y = 0.65, dest = "Undercity", price = 5000 }
	end
	local wm = openUnfoldedHome(ctx)
	local pin = wm and wm.pins and wm.pins[1]
	ok(isVisible(pin), "driver pin is visible on WorldMap")
	c:clickOn(pin)
	ctx.w:advance(0.3)
	eq(W.UI.state.screen, "confirm", "clicking WorldMap driver pin opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")

	-- Return to Home and click own "You" pin
	W.UI.Show("home")
	ctx.w:advance(0.3)
	local ownPin = wm and wm.ownPin
	ok(isVisible(ownPin), "own You pin is visible on WorldMap")
	c:clickOn(ownPin)
	ctx.w:advance(0.3)
	eq(W.UI.state.tab, "Drive", "clicking own You pin switched to Drive tab")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5. Wuber/UI/Share.lua
---------------------------------------------------------------------------

test("buttons b16 Share: clicking registered share pill via secure overlay fires onShared and toasts", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	W.InGroup = function() return true end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	ctx.w:advance(0.5)

	local sharedLine
	local pill = W.Theme.Pill(W.UI.state.win, "Share", "primary", 96, 30)
	pill:SetPoint("CENTER", W.UI.state.win, "CENTER", 0, 0)
	pill:SetFrameLevel(W.UI.state.win:GetFrameLevel() + 50)
	W.UI.Share.Register(pill, function()
		return sharedLine and nil or "Summoned to Orgrimmar in 12s"
	end, {
		label = "Share",
		onShared = function(line) sharedLine = line end,
	})
	W.UI.Refresh(true)
	ctx.w:advance(0.3)
	ok(isVisible(pill), "registered share pill is visible")

	c:clickOn(pill)
	ctx.w:advance(0.3)
	eq(sharedLine, "Summoned to Orgrimmar in 12s", "clicking share pill invoked onShared with the shared line")
	local vis = table.concat(c:visibleTexts(), " | ")
	ok(vis:find("Shared with your party", 1, true) ~= nil, "toast confirms shared with party")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 6. Wuber/UI/Coach.lua
---------------------------------------------------------------------------

local function startCoach(ctx)
	local W = ctx.W
	W.db.coach = false
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.MayOpen = function() return true end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	W.UI.ReplayCoach()
	ctx.w:advance(1.0)
	return W.UI.state.coach
end

test("buttons b16 Coach: Next pill advances through steps and Got it finishes coaching", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local b = startCoach(ctx)
	ok(isVisible(b) and isVisible(b.next), "Coach card and Next pill are visible")
	local startStep = W.UI.state.coachStep
	eq(startStep, 1, "starts on step 1")

	c:clickOn(b.next)
	ctx.w:advance(0.3)
	ok((W.UI.state.coachStep or 0) > startStep, "clicking Next advanced coachStep")

	-- Advance to the final step and click "Got it"
	local guard = 0
	while W.UI.state.coaching and guard < 10 do
		guard = guard + 1
		c:clickOn(b.next)
		ctx.w:advance(0.3)
	end
	eq(W.db.coach, true, "clicking through to Got it marked coach done")
	ok(not W.UI.state.coaching, "coaching ended")
	ok(not isShown(b), "Coach card hid after Got it")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b16 Coach: Skip tips pill ends coaching immediately", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local b = startCoach(ctx)
	ok(isVisible(b) and isVisible(b.skip), "Coach card and Skip tips pill are visible")

	c:clickOn(b.skip)
	ctx.w:advance(0.3)
	eq(W.db.coach, true, "clicking Skip tips marked coach done")
	ok(not W.UI.state.coaching, "coaching ended")
	ok(not isShown(b), "Coach card hid after Skip tips")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
