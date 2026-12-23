local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, d
end

test("pitrickle earnings reset timer cancelled on second click", function()
	local w, d = driverWorld()
	-- Advanced Earnings shows the Reset stats button
	d.W.SetAdvanced(true)
	if d.W.UI.WindowWide then d.W.UI.WindowWide(true) end
	T.openDrive(d)
	d.W.UI.ShowDrive("earnings")
	local s = d.W.UI.drive.screens.earnings
	ok(s and s.reset, "Earnings screen has reset button")
	ok(d:scrollIntoView(s.reset), "Reset stats scrolls into view")

	local function asks() return s.reset.label.wuberText == d.W.L["Click again to reset"] end
	-- t=0: first click arms confirmation and starts a 4s timer
	d:clickOn(s.reset)
	eq(asks(), true, "first click arms reset confirmation")

	-- t=1: second click confirms reset (disarms it), stale timer still due at t=4
	w:advance(1)
	d:clickOn(s.reset)
	eq(asks(), false, "second click completes reset and takes the question back")

	-- t=3: third click arms a new confirmation (should stay armed until t=7)
	w:advance(2)
	d:clickOn(s.reset)
	eq(asks(), true, "third click re-arms reset confirmation")

	-- t=4.5: stale timer from t=0 has fired; new confirmation should still be armed
	w:advance(1.5)
	eq(asks(), true, "reset confirmation stays armed 1.5s after third click")
	eq(s.reset.label.wuberText, d.W.L["Click again to reset"], "reset label stays on confirm prompt")

	-- t=7.5: third click's own 4s timer fires and disarms confirmation
	w:advance(3)
	eq(asks(), false, "reset confirmation disarms after its full 4s window")
	eq(s.reset.label.wuberText, d.W.L["Reset stats"], "reset label returns to default after timeout")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
