-- Real-click probes (via Client:clickOn) for WhatsNew, Minimap, Bug, Driver Build,
-- Driver Mini (uncovered toast/reopen paths), and Driver Demand (unfolded Wanted nearby card).
-- Note: Wuber/UI/Rider/SeaRoute.lua has no clickable controls of its own (lines and FontString only).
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
-- 1. Wuber/UI/WhatsNew.lua
---------------------------------------------------------------------------

test("buttons b17 WhatsNew: Read more expands card and Got it closes and marks seen", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local WN = W.Mod("UI.WhatsNew")
	local ver = WN.Version() or "2.4.7"
	W.db.newsSeen = nil
	ok(WN.Show(ver, false), "WhatsNew card shown collapsed")
	w:advance(0.4)
	local card = WN.Card()
	ok(isVisible(card) and isVisible(card.got), "Read more button is visible")
	eq(card.expanded, false, "card starts collapsed")

	c:clickOn(card.got)
	w:advance(0.3)
	eq(card.expanded, true, "clicking Read more expanded the card")
	ok(isVisible(card.text), "notes text is visible after expanding")
	ok(not isVisible(card.linkSlot), "Not now link is hidden after expanding")

	c:clickOn(card.got)
	w:advance(0.5)
	ok(not isShown(card), "clicking Got it closed the card")
	eq(W.db.newsSeen, ver, "Got it recorded newsSeen")
	eq(WN.Pending(), nil, "Pending cleared after Got it")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b17 WhatsNew: the small card has no Not now; Close button closes it and marks seen", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local WN = W.Mod("UI.WhatsNew")
	local ver = WN.Version() or "2.4.7"

	-- (2.8.0) the small card: no Not now link; its x closes it
	W.db.newsSeen = nil
	ok(WN.Show(ver, false), "WhatsNew card shown collapsed")
	w:advance(0.4)
	local card = WN.Card()
	ok(not isVisible(card.notNow), "no Not now link on the small card")
	ok(isVisible(card.close), "the x is there")
	c:clickOn(card.close)
	w:advance(0.5)
	ok(not isShown(card), "clicking the x closed the small card")
	eq(W.db.newsSeen, ver, "the x recorded newsSeen")

	-- Close (x) button
	W.db.newsSeen = nil
	ok(WN.Show(ver, true), "WhatsNew card shown expanded")
	w:advance(0.4)
	ok(isVisible(card.close), "Close button is visible")
	c:clickOn(card.close)
	w:advance(0.5)
	ok(not isShown(card), "clicking Close closed the card")
	eq(W.db.newsSeen, ver, "Close recorded newsSeen")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 2. Wuber/UI/Minimap.lua
---------------------------------------------------------------------------

test("buttons b17 Minimap: left-click toggles window, right-click opens Drive, Shift-right-click pauses", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local b = c.env.WuberMinimapButton
	ok(isVisible(b), "WuberMinimapButton is visible")

	-- Ensure window starts closed
	if W.UI.IsShown() then W.UI.Toggle(false) w:advance(0.4) end
	eq(W.UI.IsShown(), false, "window starts closed")

	-- Left-click opens window
	c:clickOn(b, "LeftButton")
	w:advance(0.4)
	eq(W.UI.IsShown(), true, "left-click opened Wuber window")

	-- Left-click again closes window
	c:clickOn(b, "LeftButton")
	w:advance(0.4)
	eq(W.UI.IsShown(), false, "second left-click closed Wuber window")

	-- Right-click opens Drive tab
	c:clickOn(b, "RightButton")
	w:advance(0.4)
	eq(W.UI.IsShown(), true, "right-click opened Wuber window")
	eq(W.UI.state.tab, "Drive", "right-click selected Drive tab")

	-- Shift-right-click while open toggles pause
	W.Drive.SetOpen(true)
	w:advance(0.3)
	eq(W.Drive.IsPaused(), false, "driver starts unpaused")
	local origShift = c.env.IsShiftKeyDown
	c.env.IsShiftKeyDown = function() return true end
	c:clickOn(b, "RightButton")
	w:advance(0.3)
	eq(W.Drive.IsPaused(), true, "Shift-right-click paused driver")
	c:clickOn(b, "RightButton")
	w:advance(0.3)
	eq(W.Drive.IsPaused(), false, "second Shift-right-click resumed driver")
	c.env.IsShiftKeyDown = origShift
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 3. Wuber/UI/Bug.lua
---------------------------------------------------------------------------

test("buttons b17 Bug: Select all highlights report and Close button closes sheet", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.UI.Toggle(true)
	W.UI.EndSplash()
	w:advance(0.4)
	ok(W.UI.Bug.Open(), "Bug report sheet opened")
	w:advance(0.4)
	local f = W.UI.Bug.frame
	ok(f and W.UI.Bug.Shown(), "Bug sheet is shown")
	ok(isVisible(f.select), "Select all button is visible")
	ok(isVisible(f.close), "Close button is visible")

	-- Clear focus first, then click Select all
	pcall(f.copy.edit.ClearFocus, f.copy.edit)
	local highlighted = 0
	local origHi = f.copy.edit.HighlightText
	f.copy.edit.HighlightText = function(self, ...)
		highlighted = highlighted + 1
		if origHi then return origHi(self, ...) end
	end
	c:clickOn(f.select)
	w:advance(0.2)
	ok(highlighted >= 1, "clicking Select all highlighted report text")
	f.copy.edit.HighlightText = origHi

	-- Click Close (x) button
	c:clickOn(f.close)
	w:advance(0.5)
	eq(W.UI.Bug.Shown(), false, "clicking Close closed Bug sheet")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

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

test("buttons b17 Driver Build: Your business rows open their screens", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.advanced = true
	local v = openDriveConsole(ctx)
	v.scroll:ScrollTo(999, true)
	w:advance(0.3)

	local targets = {
		{ key = "crew", screen = "crew" },
		{ key = "messages", screen = "messages" },
		{ key = "blocked", screen = "blocked" },
		{ key = "earnings", screen = "earnings" },
		{ key = "customers", screen = "customers" },
	}
	for _, t in ipairs(targets) do
		v.scroll:ScrollTo(999, true)
		w:advance(0.2)
		local row = v.links and v.links[t.key]
		ok(isVisible(row), "Your business row '" .. t.key .. "' is visible")
		c:clickOn(row)
		w:advance(0.3)
		eq(W.Driver.CurrentScreen(), t.screen, "clicking '" .. t.key .. "' opened " .. t.screen)
		W.Driver.ShowScreen("console")
		w:advance(0.2)
	end
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b17 Driver Build: Welcome screen Set up driving and Just open the console", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.Char().wizard = nil
	W.Char().welcomed = nil
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	w:advance(0.5)
	local wel = W.Driver.ui and W.Driver.ui.welcome
	ok(wel and isVisible(wel) and isVisible(wel.go) and isVisible(wel.skip), "Welcome screen buttons are visible")

	-- Set up driving opens wizard
	c:clickOn(wel.go)
	w:advance(0.4)
	eq(W.Driver.CurrentScreen(), "wizard", "clicking Set up driving opened wizard")

	-- Return to Welcome and click Just open the console
	W.Driver.ShowScreen("console")
	w:advance(0.3)
	ok(isVisible(wel.skip), "Just open the console pill is visible")
	c:clickOn(wel.skip)
	w:advance(0.4)
	eq(W.Char().welcomed, true, "clicking Just open the console set welcomed = true")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5. Wuber/UI/Driver/Mini.lua (uncovered toast click paths)
---------------------------------------------------------------------------

test("buttons b17 Driver Mini: DRIVE_BLOCKED toast click unblocks rider", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local unblocked
	local origUn = W.Drive.Unblacklist
	W.Drive.Unblacklist = function(name)
		unblocked = name
		if origUn then return origUn(name) end
	end
	W.Fire("DRIVE_BLOCKED", "Bob Stone", "test", false)
	w:advance(0.3)
	local toastFrame
	for _, ch in ipairs({ c.env.UIParent:GetChildren() }) do
		if ch:IsVisible() and ch.GetName and tostring(ch:GetName() or ""):find("WuberToast", 1, true) then
			toastFrame = ch
			break
		end
	end
	if not toastFrame then
		for _, f in ipairs(c.frames) do
			if f:IsVisible() and f.tip and tostring(f.tip):find("unblock them", 1, true) then
				toastFrame = f
				break
			end
		end
	end
	ok(isVisible(toastFrame), "DRIVE_BLOCKED toast is visible")
	c:clickOn(toastFrame)
	w:advance(0.3)
	eq(unblocked, "Bob Stone", "clicking DRIVE_BLOCKED toast unblocked Bob Stone")
	W.Drive.Unblacklist = origUn
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 6. Wuber/UI/Driver/Demand.lua (unfolded Wanted nearby card)
---------------------------------------------------------------------------

test("buttons b17 Driver Demand: unfolded Wanted nearby card Serve it opens price sheet", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.Bounty = W.Bounty or {}
	W.Bounty.Demand = function()
		return { { place = "Undercity", riders = 3, low = 5000, high = 10000, newest = 20 } }
	end
	W.Char().wizard = true
	W.Char().welcomed = true
	W.db.fold = { v = 1, pages = {}, narrow = false }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(false) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	w:advance(0.5)
	if W.Driver and W.Driver.RefreshNow then W.Driver.RefreshNow() end

	local v = W.Driver.ui and W.Driver.ui.console
	local card = v and (v.wanted or v.demandCard)
	if not (card and isVisible(card)) then
		-- Fallback: locate DemandCard via UI.Fold / side pane if stored elsewhere
		for _, f in ipairs(c.frames) do
			if f:IsVisible() and f.rows and f.rows[1] and f.rows[1].serve and f.head and f.head.GetText and f.head:GetText() == "Places right now" then
				card = f
				break
			end
		end
	end
	ok(card and isVisible(card), "Places right now card is visible on unfolded Drive console")
	local row = card.rows and card.rows[1]
	ok(row and isVisible(row.serve), "Serve it pill is visible on Wanted nearby card")
	c:clickOn(row.serve)
	w:advance(0.4)
	local ps = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.sheet
	ok(ps and ps.frame and ps.frame.open == true, "clicking Serve it on Wanted nearby card opened price and place sheet")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
