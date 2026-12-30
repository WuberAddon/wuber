-- Real-click probes (via Client:clickOn) for Minimap, Bug, Driver Build,
-- Driver Mini (uncovered toast/reopen paths), and Driver Demand (unfolded Wanted nearby card).
-- Note: Wuber/UI/Rider/SeaRoute.lua has no clickable controls of its own (lines and FontString only).
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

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

test("buttons b17 Driver Build: the Drive tab before a crew: its big button and the way back to the console", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.Char().wizard = nil
	W.Char().welcomed = nil
	W.SetAdvanced(true) -- (Simple: there is nothing behind the page)
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	w:advance(1)
	local v = W.Mod("UI.Driver.Wizard").view
	ok(v and isVisible(v.main) and isVisible(v.back), "the page's buttons are visible")

	-- the big button leads to the players who help
	eq(v.main.label:GetText(), "Invite a friend", "control: nobody is there")
	c:clickOn(v.main)
	w:advance(0.4)
	eq(c.chatBox, "/invite ", "clicking it filled in /invite")

	-- the way back
	W.UI.SelectTab("Drive")
	w:advance(1)
	ok(isVisible(v.back), "the page is still there, with its way back")
	c:clickOn(v.back)
	w:advance(0.4)
	eq(W.Char().welcomed, true, "clicking it set welcomed = true")
	eq(W.Driver.Mode(), "console", "and the console is there")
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
