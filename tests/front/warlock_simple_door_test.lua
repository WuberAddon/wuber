-- 2.6.3 step 11b: Simple-mode Warlock with no crew always lands on the page that says what is missing (3.0.0: the setup itself),
-- and Open without a crew leads there instead of only a toast.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the setup with its one big button is on the Drive tab
local function setupUp(W)
	local v = W.Mod("UI.Driver.Wizard").view
	return v ~= nil and v.main:IsVisible() and W.Driver.CurrentScreen() == "console"
end

test("warlock simple door: Simple-mode Warlock with no crew sees the setup on second open even after welcomed or wizard", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W
	local D = W.Driver
	if W.SetAdvanced then W.SetAdvanced(false) end

	-- First open: the setup
	local c = W.Char()
	c.frontDoor = true
	c.welcomed = true
	W.UI.Toggle(true)
	w:advance(0.2)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	eq(D.Mode(), "setup", "Simple-mode Warlock with no crew and welcomed=true still sees the setup")
	ok(setupUp(W), "it is on the screen on second open")

	-- Close Wuber, mark wizard=true (still no crew), reopen Drive tab
	W.UI.Toggle(false)
	w:advance(0.2)
	c.wizard = true
	W.UI.Toggle(true)
	w:advance(0.2)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	eq(D.Mode(), "setup", "Simple-mode Warlock with no crew and wizard=true still sees it")
	ok(setupUp(W), "it is on the screen after closing and reopening")
	T.clean(w)
end)

test("warlock simple door: Simple-mode Warlock with a crew sees console; Advanced mode keeps today's route both ways", function()
	local w = T.newWorld()
	local key = T.ANITA:lower()
	local saved = {
		Wuber = {
			chars = {
				[key] = {
					captain = "",
					wizard = false,
					welcomed = false,
					crew = {
						{ name = T.BEA, role = "helper", app = false },
						{ name = "Cal Brown", role = "helper", app = false },
					},
				},
			},
		},
	}
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", simple = true, saved = saved })
	T.settle(w)
	local W = d.W
	local D = W.Driver
	if W.SetAdvanced then W.SetAdvanced(false) end

	-- Simple mode with crew -> console
	eq(D.CrewCount(), 2, "has a crew")
	eq(D.Mode(), "console", "Simple-mode Warlock with a crew sees console")

	-- Advanced mode without crew: both ways
	local w2 = T.newWorld()
	local a = T.rider(w2, T.TESTCHAR, { class = "WARLOCK" })
	T.settle(w2)
	local W2 = a.W
	local D2 = W2.Driver
	W2.SetAdvanced(true)
	local c2 = W2.Char()
	c2.wizard = false
	c2.welcomed = false
	eq(D2.CrewCount(), 0, "no crew in Advanced test")
	eq(D2.Mode(), "setup", "Advanced-mode Warlock with no crew and not welcomed/wizard sees the setup")
	c2.welcomed = true
	eq(D2.Mode(), "console", "Advanced-mode Warlock with no crew and welcomed=true sees console")
	c2.welcomed = false
	c2.wizard = true
	eq(D2.Mode(), "console", "Advanced-mode Warlock with no crew and wizard=true sees console")

	T.clean(w)
	T.clean(w2)
end)

test("warlock simple door: SetOnline(true) with no crew in Simple mode leads to the setup", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", simple = true })
	d.crewRule = true
	T.settle(w)
	local W = d.W
	local D = W.Driver
	if W.SetAdvanced then W.SetAdvanced(false) end
	local c = W.Char()
	c.frontDoor = true
	c.welcomed = true

	-- Window closed (e.g. key binding or mini window)
	W.UI.Toggle(false)
	w:advance(0.2)
	local res = D.SetOnline(true)
	eq(res, false, "SetOnline refused when no crew")
	w:advance(0.2)
	eq(W.UI.IsShown(), true, "Wuber window opens")
	eq(W.UI.state.tab, "Drive", "switches to Drive tab")
	ok(setupUp(W), "leads to the setup instead of only a toast")
	T.clean(w)
end)

test("warlock simple door: the setup has no way back in Simple mode, where nothing is behind it; one in Advanced; another class none", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W
	local D = W.Driver
	if W.SetAdvanced then W.SetAdvanced(false) end
	W.Char().frontDoor = true
	W.UI.Toggle(true)
	w:advance(0.2)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	ok(setupUp(W), "the setup is up for a Simple-mode Warlock")
	local v = W.Mod("UI.Driver.Wizard").view
	eq(v.back:IsShown(), false, "Simple: no dead way back")

	-- Turning Advanced on shows it
	W.SetAdvanced(true)
	w:advance(0.2)
	D.RefreshNow()
	eq(v.back:IsShown(), true, "Advanced: back to the console")

	-- Turning Simple back on hides it again
	W.SetAdvanced(false)
	w:advance(0.2)
	D.RefreshNow()
	eq(v.back:IsShown(), false, "returning to Simple hides it again")

	-- Clicking it in Advanced actually leaves for the console
	W.SetAdvanced(true)
	w:advance(3)
	D.RefreshNow()
	r:clickOn(v.back)
	w:advance(0.2)
	eq(W.Char().welcomed, true, "remembered")
	eq(D.Mode(), "console", "the console is there")
	ok(not setupUp(W), "and the setup is not")
	T.clean(w)

	-- Another class in Simple mode: the same page with a button of its own, no way back
	local w2 = T.newWorld()
	local m = T.rider(w2, T.BEA, { class = "MAGE", simple = true })
	T.settle(w2)
	local W2 = m.W
	if W2.SetAdvanced then W2.SetAdvanced(false) end
	W2.Char().frontDoor = true
	W2.Char().driveTab = true
	W2.UI.Toggle(true)
	w2:advance(0.2)
	W2.UI.SelectTab("Drive")
	w2:advance(0.2)
	ok(setupUp(W2), "the setup is up for a Simple-mode Mage")
	local v2 = W2.Mod("UI.Driver.Wizard").view
	eq(v2.main.label:GetText(), "Invite a friend", "with what a Mage needs")
	eq(v2.back:IsShown(), false)
	T.clean(w2)
end)

test("warlock simple door: Simple-mode Warlock in raid mode with no crew reaches the raid console instead of the setup", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", simple = true })
	T.settle(w)
	local W = d.W
	local D = W.Driver
	local DR = W.Drive
	if W.SetAdvanced then W.SetAdvanced(false) end
	W.Char().frontDoor = true
	W.Char().welcomed = true
	eq(D.CrewCount(), 0, "no crew")

	-- Sell mode, closed, no crew -> the setup
	ok(DR.SetMode("sell") ~= false, "sell mode")
	eq(D.Mode(), "setup", "Simple-mode Warlock in sell mode with no crew sees the setup")

	-- Raid mode, closed, no crew -> console (both with welcomed=true and welcomed=false)
	ok(DR.SetMode("raid") ~= false, "raid mode")
	W.UI.Toggle(true)
	w:advance(0.2)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	D.RefreshNow()
	eq(D.Mode(), "console", "Simple-mode Warlock in raid mode with no crew reaches raid console")
	ok(D.ui and D.ui.console and D.ui.console:IsShown(), "raid console is visible")

	-- Also when welcomed and wizard are false in raid mode
	W.Char().welcomed = false
	W.Char().wizard = false
	eq(D.Mode(), "console", "fresh Simple-mode Warlock in raid mode is not trapped on the setup")

	-- Switching back to sell mode returns to the setup
	ok(DR.SetMode("sell") ~= false, "back to sell mode")
	eq(D.Mode(), "setup", "returning to sell mode with no crew returns to the setup")
	T.clean(w)
end)
