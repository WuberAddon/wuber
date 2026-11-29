-- Issue 158: the milestone pop card must take the click when the Skip the bird card sits where it is drawn.
-- The bird card rides in the TOOLTIP strata when it is lifted over another card; the pop card was in FULLSCREEN_DIALOG,
-- so the click at the pop card went to the bird card and Wuber did not open on the Trips tab.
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

test("issue 158: the Skip the bird card is over the milestone pop card, the topmost frame there is the pop card and a click opens Trips", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1920, screenH = 1080,
		saved = { Wuber = { coach = true, newsSeen = "2.3.4" } } })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3, service = "Wuber", heard = r.env.GetTime() }
	local Bird = W.Mod("UI.Bird")
	w:advance(5)
	-- the pop card is up first (a card waits while the map is open), then the player opens the flight map
	W.UI.Celebrate("firstride", { "firstride" })
	w:advance(1)
	w:openTaxiMap(r, NODES)
	w:advance(1)
	local c = Bird.Card()
	ok(c and H.visible(c), "the Skip the bird card shows")
	-- lifted over another card: the top strata, placed where the pop card is drawn (top middle of the screen)
	c:ClearAllPoints()
	c:SetPoint("TOP", r.env.UIParent, "TOP", 0, -84)
	c:SetFrameStrata("TOOLTIP")
	w:advance(0.5)
	local pop = W.UI.state.pop
	ok(pop and H.visible(pop), "the milestone pop card shows")
	local pr = H.rect(pop)
	local hit = r:frameAt(pr.l + pr.w / 2, pr.b + pr.h / 2)
	ok(hit and inside(hit, pop), "the topmost frame at the pop card's middle belongs to the pop card, not the bird card: "
		.. tostring(hit and (hit:GetName() or hit:GetObjectType())))
	r:clickOn(pop)
	w:advance(1)
	ok(W.UI.state.win and W.UI.state.win:IsShown(), "Wuber opens")
	eq(W.UI.state.tab, "Trips", "on the Trips tab")
	T.clean(w)
end)
