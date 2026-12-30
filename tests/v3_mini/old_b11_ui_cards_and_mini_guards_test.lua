-- Cases taken out of tests/mutation/b11_ui_cards_and_mini_guards_test.lua when version 3 was split up: they look at the screens of the part "mini" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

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
