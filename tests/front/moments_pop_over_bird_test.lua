-- Issue 158: what the player earned must take the click also while the Skip the bird card is up. Since 3.0.0 it is a line at the top of the
-- open window (UI/Moments.lua): the card beside the flight map never lies on it, and a click on it opens Trips.
-- Clicking through the fake game's hit order (Client:frameAt: strata, then level, then creation order).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local NODES = { { name = "Thunder Bluff, Mulgore", type = "CURRENT" }, { name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50 } }

local function inside(f, top)
	while f do
		if f == top then return true end
		f = f:GetParent()
	end
	return false
end

test("issue 158: with the Skip the bird card up the topmost frame at the milestone's line is the line, and a click on it opens Trips", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1920, screenH = 1080,
		saved = { Wuber = { coach = true, newsSeen = "2.3.4" } } })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3, service = "Wuber", heard = r.env.GetTime() }
	local Bird = W.Mod("UI.Bird")
	w:advance(5)
	W.UI.Toggle(true)
	w:advance(3)
	w:openTaxiMap(r, NODES)
	w:advance(1)
	W.UI.Celebrate("firstride", { "firstride" })
	w:advance(1)
	local c = Bird.Card()
	ok(c and H.visible(c), "the Skip the bird card shows")
	eq(W.UI.state.tab, "Ride", "setup: on the Ride tab")
	local pop = W.UI.state.pop
	ok(pop and H.visible(pop), "the milestone's line shows")
	local pr = H.rect(pop)
	local hit = r:frameAt(pr.l + pr.w / 2, pr.b + pr.h / 2)
	ok(hit and inside(hit, pop), "the topmost frame at the line's middle belongs to the line, not the bird card: "
		.. tostring(hit and (hit:GetName() or hit:GetObjectType())))
	r:clickOn(pop)
	w:advance(1)
	ok(W.UI.state.win and W.UI.state.win:IsShown(), "Wuber is open")
	eq(W.UI.state.tab, "Trips", "on the Trips tab")
	T.clean(w)
end)
