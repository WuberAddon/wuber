-- The ride's page with more on it than the window holds says that it scrolls, as the page after the ride does.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("v300 ride scroll: a ride page that is too full says \"Scroll for more\"", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.UI.Toggle(true) w:advance(3)
	W.ride = { id = "r1", driver = "Mia Runner", driverKey = "mia runner", dest = "Ratchet", price = 5000, state = "accepted", at = r.env.GetTime() }
	W.UI.Show("found") w:advance(1)
	local s = W.UI.state.screens.found
	ok(s and s.frame:IsVisible(), "control: the page")
	local function hint()
		for _, t in ipairs(r:visibleTexts()) do if t:find(W.L["Scroll for more"], 1, true) then return true end end
		return false
	end
	eq(hint(), false, "control: all of it fits")
	local part = r.env.CreateFrame("Frame", nil, s.column.body)
	part:SetSize(200, 500)
	s.column:Add(part) s.column:Layout() w:advance(0.1)
	eq(hint(), true)
	T.clean(w)
end)
