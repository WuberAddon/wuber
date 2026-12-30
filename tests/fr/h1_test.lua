-- Fix round 2.4, group h1: ING-09 (the steps clear of the words), the long welcome line, HUNT-138 (flight line wraps)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function payScreen(extra)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local ride = { id = "frh1", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides", flightCost = 2300, flightExact = 1 }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.db.tipPct = 20
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show("found")
	w:advance(3)
	return w, r, r.W.UI.state.screens.found
end

test("fr h1: the step marks stand clear of the words over and under them (ING-09)", function()
	local w, r, s = payScreen({ state = "accepted" })
	ok(H.visible(s.steps) and #s.steps == 5, "the five steps show")
	for _, part in ipairs({ s.sub, s.card, s.title }) do
		ok(H.visible(part), "control: the words show")
		ok(part:GetBottom() >= s.steps:GetTop() + 2 or part:GetTop() <= s.steps:GetBottom() - 2, "clear of: " .. tostring(part.wuberText or "the driver"))
	end
	T.clean(w)
end)

test("fr h1: pay look: the long welcome line wraps, whole, and nothing stands on it", function()
	local w, r, s = payScreen({ dest = "Feathermoon Stronghold", summoner = "Bea Jones" })
	ok(s.sub.wuberText:find("Welcome to Feathermoon Stronghold", 1, true), "the line")
	ok(H.truncation(s.sub, true) == nil, "nothing cut")
	ok(s.sub:GetBottom() >= s.card:GetTop() and s.sub:GetTop() <= s.title:GetBottom() + 0.5, "between the title and the driver")
	T.clean(w)
end)

test("fr h1: pay card: the flight line is whole, wrapped not cut (HUNT-138)", function()
	local w, r, s = payScreen()
	local fl = s.flight
	ok(fl and fl:IsShown(), "the flight line shows")
	ok(H.truncation(fl, true) == nil, "nothing cut: " .. tostring(fl and fl.wuberText))
	T.clean(w)
end)
