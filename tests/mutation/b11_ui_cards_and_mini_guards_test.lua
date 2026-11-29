-- Mutation run guards for newest UI card and mini-console features:
-- Wuber/UI/Moments.lua (#158), Wuber/UI/Driver/Mini.lua (#227, #217),
-- Wuber/UI/Coach.lua (#217), Wuber/UI/WhatsNew.lua (#217), Wuber/UI/Window.lua (#217).
-- Loaded by tests/run.lua with its helper table T.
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

-- guards Wuber/UI/Driver/Mini.lua:302 (return -> nil: mapShown returns true only when WorldMapFrame is shown)
test("mutation b11 mini: WuberDriveMini shows when WorldMapFrame is hidden and hides when shown", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.BOB, { spot = "Orgrimmar" })
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(lead)
	lead.W.Drive.OfferCrew("Anita Lift")
	w:advance(2)
	d.W.Drive.AnswerOffer(lead.W.myKey, true)
	w:group({ lead.player.name, d.player.name })
	w:advance(2)
	d.W.UI.Toggle(false)
	w:advance(2)

	local wm = d.env.WorldMapFrame
	local mini = d.env.WuberDriveMini
	ok(wm and not wm:IsShown(), "WorldMapFrame starts hidden")
	ok(mini and mini:IsShown(), "WuberDriveMini is shown while WorldMapFrame is hidden")

	d.W.Map.Open(1414)
	w:advance(0.3)
	ok(wm:IsShown(), "WorldMapFrame is shown")
	ok(not mini:IsShown(), "WuberDriveMini hides while WorldMapFrame is shown")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Mini.lua:628 (cmp ==->~=: DR.button OnHide/OnShow hooks keep WuberDriveMini in sync)
test("mutation b11 mini: hiding and showing WuberDriveButton syncs WuberDriveMini", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.BOB, { spot = "Orgrimmar" })
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(lead)
	lead.W.Drive.OfferCrew("Anita Lift")
	w:advance(2)
	d.W.Drive.AnswerOffer(lead.W.myKey, true)
	w:group({ lead.player.name, d.player.name })
	w:advance(2)
	d.W.UI.Toggle(false)
	w:advance(2)

	local btn = d.env.WuberDriveButton
	local mini = d.env.WuberDriveMini
	ok(btn and btn:IsShown(), "WuberDriveButton is shown")
	ok(mini and mini:IsShown(), "WuberDriveMini is shown")

	btn:Hide()
	ok(not mini:IsShown(), "WuberDriveMini hides immediately when WuberDriveButton hides")
	btn:Show()
	ok(mini:IsShown(), "WuberDriveMini returns immediately when WuberDriveButton shows")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Mini.lua:518 (cmp ==->~=: MAYOPEN_CLOSED does not re-schedule a hidden crew offer)
test("mutation b11 mini: MAYOPEN_CLOSED does not reopen a crew offer that was already hidden", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, {
		saved = { Wuber = { coach = true, newsSeen = "99.0.0" } },
	})
	w:advance(15)
	c.W.Fire("DRIVE_OFFER", "CaptainOne", "Orgrimmar")
	w:advance(1)
	local offer = rawget(c.env, "WuberCrewOffer")
	ok(offer and offer:IsShown(), "crew offer is shown")

	-- Player or code hides the offer without clearing offer.from, then combat starts and ends
	offer:Hide()
	w:enterCombat(c)
	w:advance(1)
	w:leaveCombat(c)
	w:advance(3)
	ok(not offer:IsShown(), "hidden crew offer is not reopened after MAYOPEN_CLOSED")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Mini.lua:187 (IsVisible check: on-screen seconds accumulate to 60 total across resume)
test("mutation b11 mini: crew offer preserves elapsed on-screen seconds across cinematic resume and expires at 60s", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, {
		saved = { Wuber = { coach = true, newsSeen = "99.0.0" } },
	})
	w:advance(15)
	c.W.Fire("DRIVE_OFFER", "CaptainOne", "Orgrimmar")
	w:advance(1)
	local offer = rawget(c.env, "WuberCrewOffer")
	ok(offer and offer:IsShown(), "crew offer is shown")

	-- 20 seconds on screen
	w:advance(20)
	ok(offer.from == "CaptainOne", "still open at 20s on screen")

	-- Cinematic hides it for 30s; token bump stops the old timer so those 30s do not count
	-- and only one timer loop runs after resume
	c:fire("CINEMATIC_START")
	w:advance(30)
	c:fire("CINEMATIC_STOP")
	w:advance(2)
	ok(offer:IsShown() and offer.from == "CaptainOne", "reopens after cinematic with prior seen time intact")

	-- 25 more seconds on screen: total ~45s < 60s -> must still be open (fails if two timers run)
	w:advance(25)
	ok(offer.from == "CaptainOne", "still open at ~45s total on screen")

	-- 20 more seconds on screen: total ~65s >= 60s -> expires
	w:advance(20)
	eq(offer.from, nil, "expires after remaining on-screen seconds reach 60")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:435 (cmp ==->~=: MAYOPEN_CLOSED only hides What's new for cinematic)
test("mutation b11 whatsnew: MAYOPEN_CLOSED with non-cinematic reason does not hide What's new card", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "1.0.0" } } })
	w:advance(20)
	local news = rawget(c.env, "WuberNewsCard")
	ok(news and news:IsShown(), "What's new card is shown")

	c.W.Fire("MAYOPEN_CLOSED", "other")
	w:advance(0.5)
	ok(news:IsShown(), "non-cinematic MAYOPEN_CLOSED leaves What's new card shown")
	T.clean(w)
end)

-- guards Wuber/UI/Window.lua:765 (if cond negated: simpleNote is cleared without toast when Advanced mode is on)
test("mutation b11 window: simpler-now note is cleared without toast when Advanced mode is on", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, {
		saved = { Wuber = { coach = true, advanced = true, newsSeen = "99.0.0", simpleNote = true } },
	})
	w:advance(15)
	local UI = c.W.UI
	UI.Toggle(true)
	w:advance(2)
	ok(not UI.ToastShowing(), "no simpler-now toast when Advanced mode is enabled")
	eq(c.W.db.simpleNote, nil, "simpleNote flag is cleared")
	T.clean(w)
end)
