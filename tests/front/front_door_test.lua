-- 2.6.2 step 10a1: how a player finds out about driving: the welcome page with "What you need", the Drive tab that is there for
-- every class (3.0.0), the minimap's hover line. (The front-door cards that came with the first open went in 3.0.0.)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local MINIMAP_LINE = "Right-click: sell summons with Wuber"

-- the window opened for the first time, for a while: no card comes with it
local function openFresh(w, r)
	local W = r.W
	W.db.coach = true
	if W.SetAdvanced then W.SetAdvanced(false) end
	local c = W.Char()
	c.frontDoor, c.welcomed, c.wizard, c.driveTab = nil, nil, nil, nil
	W.UI.Toggle(true)
	w:advance(8)
	eq(r.env.WuberFrontDoorCard, nil, "no card")
	eq(W.UI.state.tab, "Ride", "on the Ride tab")
end

local function minimapLines(env)
	local b = env.WuberMinimapButton
	ok(b, "minimap button exists")
	local enter = b:GetScript("OnEnter")
	ok(type(enter) == "function", "minimap has OnEnter")
	enter(b)
	local lines = {}
	local tip = env.WuberTip
	if tip and tip.lines then
		for _, row in ipairs(tip.lines) do
			if row and row.GetText then
				local txt = row:GetText()
				if txt and txt ~= "" then lines[#lines + 1] = txt end
			end
		end
	end
	local leave = b:GetScript("OnLeave")
	if type(leave) == "function" then leave(b) end
	return lines
end

local function hasLine(lines, target)
	for _, s in ipairs(lines) do
		if s:find(target, 1, true) then return true end
	end
	return false
end

test("front door: a Simple-mode Warlock's first open brings no card; the Drive tab is the setup, which says what is needed", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W
	openFresh(w, r)
	eq(W.Mod("UI.Window").tabShown("Drive"), true, "the Drive tab is there for a Warlock")
	for _, tab in ipairs(W.UI.state.tabs) do if tab.name == "Drive" then r:clickOn(tab.button) end end
	w:advance(0.5)
	eq(W.UI.state.tab, "Drive", "on the Drive tab")
	local D = W.Driver
	eq(D.Mode(), "setup", "Simple-mode Warlock with no crew sees the setup, not the console")
	local v = W.Mod("UI.Driver.Wizard").view
	ok(v and v.main:IsVisible() and r:onScreen(v.main), "its one big button is on the screen")
	eq(v.head:GetText(), "You need 2 clickers", "and it says what is needed")
	eq(v.main.label:GetText(), "Invite a friend", "and does it")
	T.clean(w)
end)

test("front door: a Priest in Simple mode gets no card; the Drive tab is there from the first open on, for good", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { class = "PRIEST", simple = true })
	T.settle(w)
	local W = r.W
	local wm = W.Mod("UI.Window")
	openFresh(w, r)
	eq(wm.tabShown("Drive"), true, "the Drive tab is there for a Priest in Simple mode")
	eq(W.Char().driveTab, nil, "without any mark of its own")
	eq(hasLine(minimapLines(r.env), MINIMAP_LINE), true, "and the minimap's hover line says how to open it")

	W.UI.HomeView("list")
	w:advance(1)
	eq(#r:findText("Drive with Wuber"), 0, "no button beside it that only opens the tab")
	for _, tab in ipairs(W.UI.state.tabs) do if tab.name == "Drive" then r:clickOn(tab.button) end end
	w:advance(0.5)
	eq(W.UI.state.tab, "Drive", "a click opens it")
	ok(W.Driver.ui.root:IsVisible(), "and there is a page on it")

	W.UI.SelectTab("Ride")
	W.UI.Toggle(false)
	w:advance(0.5)
	W.UI.Toggle(true)
	w:advance(1)
	eq(wm.tabShown("Drive"), true, "it stays")
	T.clean(w)
end)
