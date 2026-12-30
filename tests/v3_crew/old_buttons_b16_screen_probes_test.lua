-- Cases taken out of tests/buttons/b16_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "crew" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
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
	local intercepted, own = 0, s.onBack
	s.onBack = function()
		intercepted = intercepted + 1
		return true
	end
	c:clickOn(s.back)
	ctx.w:advance(0.3)
	eq(intercepted, 1, "custom onBack was called")
	eq(W.Driver.CurrentScreen(), "crew", "custom onBack kept crew screen open")

	-- Default Back returns to console
	s.onBack = own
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
	W.Drive.CrewEntry = function(k) return crewList[1] and crewList[1].key == k and crewList[1] or nil end
	W.Drive.IsCaptain = function() return true end
	W.Drive.OfferCrew = function(name)
		offeredName = name
		return true
	end
	local s = openDriverCrew(ctx)
	W.Mod("UI.Driver.Crew").page.extra = { { name = "Mia Runner", key = "mia runner", class = "WARLOCK" } }
	s.update()
	ctx.w:advance(0.6) -- (a row that has just come takes no click for half a second)
	local memberRow = s.members.list and s.members.list[1]
	ok(memberRow and isVisible(memberRow.btn), "crew member Remove button is visible")
	c:scrollIntoView(memberRow.btn)
	c:clickOn(memberRow.btn)
	ctx.w:advance(0.6)
	eq(removedName, "Helper One", "clicking Remove called RemoveCrew for Helper One")

	-- Group mate Add button
	local otherRow = s.others.list and s.others.list[1]
	ok(otherRow and isVisible(otherRow.btn), "group mate Add button is visible")
	c:scrollIntoView(otherRow.btn)
	c:clickOn(otherRow.btn)
	ctx.w:advance(0.3)
	eq(offeredName, "Mia Runner", "clicking Add called OfferCrew for Mia Runner")

	-- Fair split segmented control ("By clicks" / "Equal")
	ok(isVisible(s.split.seg), "Fair split segmented control is visible")
	local equalBtn = s.split.seg.buttons and s.split.seg.buttons[2]
	ok(isVisible(equalBtn), "Equal segment button is visible")
	c:scrollIntoView(equalBtn)
	c:clickOn(equalBtn)
	ctx.w:advance(0.3)
	eq(s.split.seg.value, "equal", "clicking Equal set cutSeg value to equal")
	ok(not isShown(s.split.slider.holder), "clicking Equal hid Warlocks' part slider row")

	-- Run the setup again pill
	s.scroll:ScrollTo(999, true)
	ctx.w:advance(0.2)
	ok(isVisible(s.wizard), "Run the setup again pill is visible")
	c:clickOn(s.wizard)
	ctx.w:advance(0.3)
	-- (3.0.0: with nobody left in the crew the Drive tab itself is the setup)
	eq(W.Driver.Mode(), "setup", "clicking Run the setup again opened the setup")
	ok(isVisible(W.Driver.ui.subs.wizard.main), "with its big button")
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
	ctx.w:advance(0.5) -- (sooner it would be a double click)
	ok(not left, "first click only arms confirmation")
	eq(s.leave.label:GetText(), "Click again to leave", "first click asks for the second one")

	c:clickOn(s.leave)
	ctx.w:advance(0.3)
	ok(left, "second click called LeaveCrew")
	eq(W.Driver.CurrentScreen(), "console", "leaving crew returned to console")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
