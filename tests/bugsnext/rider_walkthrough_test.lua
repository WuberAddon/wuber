-- Rider walkthrough proof tests (expected failures on origin/main; un-pend as each issue is fixed).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("rider walkthrough: auto-booking shows sorry screen when last remaining driver goes unavailable",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	local b = T.driver(w, T.BOB, { spot = "Ratchet", price = 5000, lockEngine = true })
	T.netOnly(a)
	T.netOnly(b)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	T.goOnline(a)
	T.goOnline(b)
	T.settle(w, 2)
	r.W.UI.Toggle(true)
	w:advance(2.5)

	local id = r.W.Booking.Start("Ratchet", 10000)
	ok(id ~= nil, "auto-booking started")
	w:advance(0.2)
	eq(r.W.UI.state.screen, "finding", "rider is on finding screen")

	-- Second driver goes offline while rider is waiting on first driver
	T.goOffline(b)
	w:advance(0.5)

	-- First driver declines as busy
	local rideId = r.W.ride and r.W.ride.id
	ok(rideId ~= nil, "rider has active ride id")
	a.W.DeclineRequest(rideId, "busy")
	w:advance(5)

	eq(r.W.UI.state.screen, "sorry", "rider should see sorry screen instead of snapping back to home")

	local btn = r.W.UI.state.screens.sorry and r.W.UI.state.screens.sorry.again
	ok(btn and btn:IsShown(), "Try another driver button is visible")
	r:clickOn(btn, "LeftButton")
	w:advance(2)
	eq(r.W.UI.state.screen, "home", "clicking Try another driver returns to home (2s)")
	w:advance(30)
	eq(r.W.UI.state.screen, "home", "clicking Try another driver stays on home (30s)")
end)

test("rider walkthrough: after sorry screen, close/reopen and book another city does not return old result",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	local c = T.driver(w, T.CAL, { spot = "Booty Bay", price = 5000, lockEngine = true })
	T.netOnly(a)
	T.netOnly(c)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	T.goOnline(a)
	T.goOnline(c)
	T.settle(w, 2)
	r.W.UI.Toggle(true)
	w:advance(2.5)

	local id = r.W.Booking.Start("Ratchet", 10000)
	ok(id ~= nil, "first auto-booking started")
	w:advance(0.2)
	local rideId = r.W.ride and r.W.ride.id
	ok(rideId ~= nil, "rider has active ride id")
	a.W.DeclineRequest(rideId, "busy")
	w:advance(5)
	eq(r.W.UI.state.screen, "sorry", "first booking ends on sorry screen")

	-- Close and reopen without clicking Try another driver, or after dismissing
	r:clickOn(r.W.UI.state.screens.sorry.again, "LeftButton")
	w:advance(0.5)
	eq(r.W.UI.state.screen, "home", "dismissed to home")
	r.W.UI.Toggle(false)
	w:advance(0.2)
	r.W.UI.Toggle(true)
	w:advance(0.5)
	eq(r.W.UI.state.screen, "home", "reopened window stays on home, not old sorry")

	local id2 = r.W.Booking.Start("Booty Bay", 10000)
	ok(id2 ~= nil, "second auto-booking to another city started")
	w:advance(0.2)
	eq(r.W.UI.state.screen, "finding", "second booking moves to finding, not old sorry")
end)

test("rider walkthrough: second summon after CANCEL_SUMMON updates rider state to summoning",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	T.netOnly(a)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	T.goOnline(a)
	T.settle(w, 2)

	T.requestVia(r, a.player.name)
	local rideId = r.W.ride and r.W.ride.id
	ok(rideId ~= nil, "ride requested")
	a.W.AcceptRequest(rideId)
	w:advance(0.2)
	w:group(a, r)
	a.W.SendStage(rideId, "ingroup")
	w:advance(0.2)
	a.W.SendStage(rideId, "summoning")
	w:advance(0.2)
	a.W.SendStage(rideId, "portal")
	r:fire("CONFIRM_SUMMON")
	w:advance(0.2)
	eq(r.W.ride.state, "portal", "first summon reached portal")

	-- Summon expires / is cancelled (also clears stale summon-sent ritual card)
	r.W.ride.ritual = { phase = "s" }
	r:fire("CANCEL_SUMMON")
	w:advance(0.2)
	ok(r.W.ride.state == "ingroup" or r.W.ride.state == "accepted", "rider reverted after CANCEL_SUMMON")
	eq(r.W.ride.ritual, nil, "CANCEL_SUMMON clears stale ritual phase s")

	-- Driver starts a second summon
	a.W.SendStage(rideId, "summoning")
	w:advance(0.2)
	eq(r.W.ride.state, "summoning", "second summon should advance rider state back to summoning")
end)

test("rider walkthrough: declining invite with autoAccept off does not claim Wuber accepted it",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	T.netOnly(a)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	r.W.db.autoAccept = false
	T.goOnline(a)
	T.settle(w, 2)

	T.requestVia(r, a.player.name)
	local rideId = r.W.ride and r.W.ride.id
	r:chatEvent("CHAT_MSG_ADDON", "Wuber", "A~" .. rideId, "WHISPER", a.player.name)
	w:advance(0.2)
	r:fire("PARTY_INVITE_REQUEST", a.player.name)
	w:advance(0.2)
	eq(r.W.ride.state, "invited", "ride is in invited state")

	-- Rider declines / closes Blizzard invite popup
	r.env.StaticPopup_Hide("PARTY_INVITE")
	w:advance(0.2)
	if r.W.UI and r.W.UI.Refresh then r.W.UI.Refresh() end

	local shown = T.list(r:visibleTexts())
	ok(not shown:find("Joining ", 1, true), "should not show Joining text/spinner after invite declined: " .. shown)
	ok(not shown:find("Wuber accepted", 1, true), "should not claim Wuber accepted invite: " .. shown)
end)

test("rider walkthrough: auto-accepting invite with autoAccept on shows Joining spinner and Wuber accepted tip",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	T.netOnly(a)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	r.W.db.autoAccept = true
	T.goOnline(a)
	T.settle(w, 2)

	T.requestVia(r, a.player.name)
	local rideId = r.W.ride and r.W.ride.id
	r:chatEvent("CHAT_MSG_ADDON", "Wuber", "A~" .. rideId, "WHISPER", a.player.name)
	w:advance(0.2)
	r:fire("PARTY_INVITE_REQUEST", a.player.name)
	w:advance(0.2)
	eq(r.W.ride.state, "invited", "ride is in invited state")
	ok(r.W.ride.autoAccepted == true, "ride marked autoAccepted")

	local shown = T.list(r:visibleTexts())
	ok(shown:find("Wuber accepted", 1, true), "autoAccepted invite shows Wuber accepted tip: " .. shown)
end)

test("rider walkthrough: Simple mode Where-to count matches bookable-under-cap tiles",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 150000 }) -- 15g
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar", simple = true })
	r.W.db.bookMaxGold = 10
	T.goOnline(a, { price = 150000 })
	T.settle(w, 2)
	r.W.UI.Toggle(true)
	w:advance(2.5)

	local shown = T.list(r:visibleTexts())
	ok(shown:find("Ratchet", 1, true), "Ratchet tile shown: " .. shown)
	ok(not shown:find("1 driver open", 1, true),
		"header count should not count over-cap driver as open: " .. shown)
end)

test("rider walkthrough: Advanced mode header count reflects Open now filter",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000 })
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	r.W.db.advanced = true
	T.goOnline(a)
	T.settle(w, 2)
	a.W.Drive.SetPaused(true)
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r:clickText("Open now")
	w:advance(0.2)

	local shown = T.list(r:visibleTexts())
	ok(not (shown:find("0 open", 1, true) and shown:find("1 online", 1, true) and shown:find("hidden", 1, true)),
		"header count still shows online drivers when Open now hides all rows: " .. shown)

	-- Turning Open now back off shows 0 open · 1 online again
	r:clickText("Open now")
	w:advance(0.2)
	local shownAll = T.list(r:visibleTexts())
	ok(shownAll:find("0 open", 1, true) and shownAll:find("1 online", 1, true),
		"header count shows 0 open · 1 online when Open now is off: " .. shownAll)
end)

local function reachSorryWithoutRide()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	local b = T.driver(w, T.BOB, { spot = "Ratchet", price = 5000, lockEngine = true })
	local c = T.driver(w, T.CAL, { spot = "Booty Bay", price = 5000, lockEngine = true })
	T.netOnly(a)
	T.netOnly(b)
	T.netOnly(c)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	T.goOnline(a)
	T.goOnline(b)
	T.goOnline(c)
	T.settle(w, 2)
	r.W.UI.Toggle(true)
	w:advance(2.5)

	local id = r.W.Booking.Start("Ratchet", 10000)
	ok(id ~= nil, "auto-booking started")
	w:advance(0.2)
	T.goOffline(b)
	w:advance(0.5)
	local rideId = r.W.ride and r.W.ride.id
	ok(rideId ~= nil, "rider has active ride id")
	a.W.DeclineRequest(rideId, "busy")
	w:advance(5)
	eq(r.W.UI.state.screen, "sorry", "rider is on sorry screen")
	-- Ensure ride is cleared so only the finished booking remains
	eq(r.W.ride, nil, "no active ride remains on sorry screen")
	return w, r, c
end

test("rider walkthrough: /wuber Booty Bay from sorry screen without clicking Try another driver opens Booty Bay",
	function()
	local w, r = reachSorryWithoutRide()
	r.env.SlashCmdList.WUBER("Booty Bay")
	w:advance(0.2)
	eq(r.W.UI.state.screen, "confirm", "/wuber Booty Bay from sorry opens place page")
	eq(r.W.UI.state.placeName, "Booty Bay", "place page is Booty Bay")
	T.clean(w)
end)

test("rider walkthrough: /wuber Booty Bay after closing and reopening sorry screen opens Booty Bay",
	function()
	local w, r = reachSorryWithoutRide()
	r.W.UI.Toggle(false)
	w:advance(0.2)
	r.W.UI.Toggle(true)
	w:advance(0.2)
	eq(r.W.UI.state.screen, "sorry", "reopening still shows sorry before leaving")
	r.env.SlashCmdList.WUBER("Booty Bay")
	w:advance(0.2)
	eq(r.W.UI.state.screen, "confirm", "/wuber Booty Bay after reopen opens place page")
	eq(r.W.UI.state.placeName, "Booty Bay", "place page is Booty Bay")
	T.clean(w)
end)

test("rider walkthrough: opening a driver card, search, or Home from sorry screen leaves sorry",
	function()
	local w, r, c = reachSorryWithoutRide()
	local calKey = r.W.Key(c.player.name)
	r.W.UI.Show("confirm", calKey)
	w:advance(0.2)
	eq(r.W.UI.state.screen, "confirm", "opening driver card from sorry shows confirm")
	eq(r.W.UI.state.confirmKey, calKey, "confirmKey is the chosen driver")
	T.clean(w)

	local w2, r2 = reachSorryWithoutRide()
	r2.W.UI.Show("book", "Booty Bay")
	w2:advance(0.2)
	eq(r2.W.UI.state.screen, "home", "opening search from sorry shows home")
	T.clean(w2)

	local w3, r3 = reachSorryWithoutRide()
	r3.W.UI.Show("home")
	w3:advance(0.2)
	eq(r3.W.UI.state.screen, "home", "opening Home from sorry shows home")
	T.clean(w3)
end)
