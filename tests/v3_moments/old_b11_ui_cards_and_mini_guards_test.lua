-- Cases taken out of tests/mutation/b11_ui_cards_and_mini_guards_test.lua when version 3 was split up: they look at the screens of the part "moments" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local NODES = {
	{ name = "Thunder Bluff, Mulgore", type = "CURRENT" },
	{ name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50 },
}

local function inside(f, top)
	while f do
		if f == top then return true end
		f = f:GetParent()
	end
	return false
end

-- guards Wuber/UI/Moments.lua:128 (drop statement: pop card sits in TOOLTIP strata)
-- guards Wuber/UI/Moments.lua:129 (drop statement: pop card uses frame level 900 so a higher-level bird card stays under)
test("mutation b11 moments: pop card stays on top of a higher-level bird card in TOOLTIP strata", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		spot = "Thunder Bluff",
		screenW = 1920,
		screenH = 1080,
		saved = { Wuber = { coach = true, newsSeen = "99.0.0" } },
	})
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["anita lift"] = {
		name = "Anita Lift",
		key = "anita lift",
		dest = "Orgrimmar",
		price = 5000,
		state = "open",
		team = 3,
		service = "Wuber",
		heard = r.env.GetTime(),
	}
	local Bird = W.Mod("UI.Bird")
	w:advance(5)
	W.UI.Celebrate("firstride", { "firstride" })
	w:advance(1)
	w:openTaxiMap(r, NODES)
	w:advance(1)
	local c = Bird.Card()
	ok(c and H.visible(c), "bird card is visible")
	c:ClearAllPoints()
	c:SetPoint("TOP", r.env.UIParent, "TOP", 0, -84)
	c:SetFrameStrata("TOOLTIP")
	c:SetFrameLevel(50)
	w:advance(0.5)
	local pop = W.UI.state.pop
	ok(pop and H.visible(pop), "milestone pop card is visible")
	local pr = H.rect(pop)
	local hit = r:frameAt(pr.l + pr.w / 2, pr.b + pr.h / 2)
	ok(hit and inside(hit, pop), "pop card wins hit-test over level-50 bird card in TOOLTIP strata")
	r:clickOn(pop)
	w:advance(1)
	ok(W.UI.state.win and W.UI.state.win:IsShown(), "clicking pop card opens Wuber")
	eq(W.UI.state.tab, "Trips", "clicking pop card opens Trips tab")
	T.clean(w)
end)
