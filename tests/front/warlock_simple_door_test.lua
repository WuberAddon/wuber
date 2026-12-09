-- 2.6.3 step 11b: Simple-mode Warlock with no crew always lands on the front door welcome card,
-- and Open without a crew leads to the welcome card instead of only a toast.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("warlock simple door: Simple-mode Warlock with no crew sees welcome on second open even after welcomed or wizard", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W
	local D = W.Driver
	if W.SetAdvanced then W.SetAdvanced(false) end

	-- First open: welcome
	local c = W.Char()
	c.frontDoor = true
	c.welcomed = true
	W.UI.Toggle(true)
	w:advance(0.2)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	eq(D.Mode(), "welcome", "Simple-mode Warlock with no crew and welcomed=true still sees welcome")
	ok(D.ui.welcome and D.ui.welcome:IsShown(), "welcome card is visible on second open")

	-- Close Wuber, mark wizard=true (still no crew), reopen Drive tab
	W.UI.Toggle(false)
	w:advance(0.2)
	c.wizard = true
	W.UI.Toggle(true)
	w:advance(0.2)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	eq(D.Mode(), "welcome", "Simple-mode Warlock with no crew and wizard=true still sees welcome")
	ok(D.ui.welcome and D.ui.welcome:IsShown(), "welcome card is visible after closing and reopening")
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
	eq(D2.Mode(), "welcome", "Advanced-mode Warlock with no crew and not welcomed/wizard sees welcome")
	c2.welcomed = true
	eq(D2.Mode(), "console", "Advanced-mode Warlock with no crew and welcomed=true sees console")
	c2.welcomed = false
	c2.wizard = true
	eq(D2.Mode(), "console", "Advanced-mode Warlock with no crew and wizard=true sees console")

	T.clean(w)
	T.clean(w2)
end)

test("warlock simple door: SetOnline(true) with no crew in Simple mode leads to the welcome card", function()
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
	ok(D.ui and D.ui.welcome and D.ui.welcome:IsShown(), "leads to the welcome card instead of only a toast")
	T.clean(w)
end)

test("warlock simple door: welcome card hides dead Just open the console button in Simple mode for Warlocks, shows it in Advanced and for non-Warlocks", function()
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
	local wel = D.ui and D.ui.welcome
	ok(wel and wel:IsShown(), "welcome card is visible for Simple-mode Warlock")
	eq(wel.skip:IsShown(), false, "Simple-mode Warlock welcome hides dead Just open the console button")

	-- Turning Advanced on shows Just open the console and clicking it opens the console
	W.SetAdvanced(true)
	w:advance(0.2)
	D.RefreshNow()
	eq(wel.skip:IsShown(), true, "Advanced-mode Warlock welcome shows Just open the console button")

	-- Turning Simple back on hides it again
	W.SetAdvanced(false)
	w:advance(0.2)
	D.RefreshNow()
	eq(wel.skip:IsShown(), false, "returning to Simple hides Just open the console again")

	-- Clicking it in Advanced actually leaves welcome for console
	W.SetAdvanced(true)
	w:advance(0.2)
	D.RefreshNow()
	r:clickOn(wel.skip)
	w:advance(0.2)
	eq(W.Char().welcomed, true, "Advanced click marks welcomed")
	eq(D.Mode(), "console", "Advanced click opens console")
	T.clean(w)

	-- Non-Warlock in Simple mode still sees Just help a friend's summons
	local w2 = T.newWorld()
	local m = T.rider(w2, T.BEA, { class = "MAGE", simple = true })
	T.settle(w2)
	local W2 = m.W
	local D2 = W2.Driver
	if W2.SetAdvanced then W2.SetAdvanced(false) end
	W2.Char().frontDoor = true
	W2.Char().driveTab = true
	W2.UI.Toggle(true)
	w2:advance(0.2)
	W2.UI.SelectTab("Drive")
	w2:advance(0.2)
	local wel2 = D2.ui and D2.ui.welcome
	ok(wel2 and wel2:IsShown(), "welcome card is visible for Simple-mode non-Warlock")
	eq(wel2.skip:IsShown(), true, "Simple-mode non-Warlock still sees Just help a friend's summons")
	T.clean(w2)
end)

test("warlock simple door: Simple-mode Warlock in raid mode with no crew reaches the raid console instead of welcome", function()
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

	-- Sell mode, closed, no crew -> welcome
	ok(DR.SetMode("sell") ~= false, "sell mode")
	eq(D.Mode(), "welcome", "Simple-mode Warlock in sell mode with no crew sees welcome")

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
	eq(D.Mode(), "console", "fresh Simple-mode Warlock in raid mode is not trapped on Sell summons welcome")

	-- Switching back to sell mode returns to welcome
	ok(DR.SetMode("sell") ~= false, "back to sell mode")
	eq(D.Mode(), "welcome", "returning to sell mode with no crew returns to welcome")
	T.clean(w)
end)
