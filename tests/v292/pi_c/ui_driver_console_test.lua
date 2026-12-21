local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261219-110054-H-Wuber-UI-Driver-Console-lua.lua
test("pitrickle switching Drive sub-screens while hidden does not leave the old screen stuck over the console", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(2)
	local D = c.W.Driver
	c.W.UI.Show("drive")
	w:advance(1)
	ok(D.ui and D.ui.root:IsVisible(), "Drive tab is visible")

	ok(D.ShowScreen("crew"), "open crew sub-screen")
	w:advance(1)
	ok(D.ui.subs.crew.frame:IsShown(), "crew sub-screen is shown")

	c.W.UI.state.win:Hide()
	ok(not D.ui.root:IsVisible(), "Drive tab is hidden")

	ok(D.ShowScreen("messages"), "switch to messages sub-screen while Drive tab is hidden")
	w:advance(1)

	c.W.UI.state.win:Show()
	w:advance(1)

	ok(D.ShowScreen("console"), "return to console")
	w:advance(1)
	eq(D.CurrentScreen(), "console", "current screen is console")
	ok(not D.ui.subs.messages.frame:IsShown(), "messages sub-screen is hidden")
	ok(not D.ui.subs.crew.frame:IsShown(), "previous crew sub-screen is hidden, not stuck over the console")
	T.clean(w)
end)
