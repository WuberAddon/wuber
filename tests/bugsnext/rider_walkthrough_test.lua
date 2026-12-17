-- Rider walkthrough proof tests (expected failures on origin/main; un-pend as each issue is fixed).
local T = ...
local pending, ok, eq = T.pending, T.ok, T.eq

pending("rider walkthrough: auto-booking shows sorry screen when last remaining driver goes unavailable",
	"#1024: auto-booking snaps back to home instead of sorry when last driver goes unavailable",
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
end)

pending("rider walkthrough: second summon after CANCEL_SUMMON updates rider state to summoning",
	"#1025: CANCEL_SUMMON leaves stageSeen at portal and drops retry summoning stage",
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

	-- Summon expires / is cancelled
	r:fire("CANCEL_SUMMON")
	w:advance(0.2)
	ok(r.W.ride.state == "ingroup" or r.W.ride.state == "accepted", "rider reverted after CANCEL_SUMMON")

	-- Driver starts a second summon
	a.W.SendStage(rideId, "summoning")
	w:advance(0.2)
	eq(r.W.ride.state, "summoning", "second summon should advance rider state back to summoning")
end)

pending("rider walkthrough: declining invite with autoAccept off does not claim Wuber accepted it",
	"#1026: declining invite with autoAccept off shows Wuber accepted spinner",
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
	ok(not shown:find("Joining ", 1, true), "should not show Joining spinner after invite declined: " .. shown)
	ok(not shown:find("Wuber accepted", 1, true), "should not claim Wuber accepted invite: " .. shown)
end)

pending("rider walkthrough: Simple mode Where-to count matches bookable-under-cap tiles",
	"#1027: Simple mode Where-to header counts over-cap drivers while tile says no driver yet",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 150000 }) -- 15g
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar", simple = true })
	r.W.db.bookMaxGold = 10
	T.goOnline(a)
	T.settle(w, 2)
	r.W.UI.Toggle(true)
	w:advance(2.5)

	local shown = T.list(r:visibleTexts())
	ok(shown:find("Ratchet", 1, true), "Ratchet tile shown: " .. shown)
	ok(not (shown:find("1 driver open", 1, true) and shown:find("no driver yet", 1, true)),
		"header count contradicts tile sub: " .. shown)
end)

pending("rider walkthrough: Simple mode Where-to does not arm Summon me for rider current city",
	"#1028: Simple mode Where-to arms Summon me for the city the rider is already in",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar", price = 5000 })
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar", simple = true })
	T.goOnline(a)
	T.settle(w, 2)
	r.W.UI.Toggle(true)
	w:advance(2.5)

	local armed = r.W.UI.state.armedPlace and r.W.UI.state.armedPlace.place
	local shown = T.list(r:visibleTexts())
	ok(not (armed == "Orgrimmar" and shown:find("Summon me", 1, true)),
		"should not arm active Summon me button for current city Orgrimmar: " .. shown)
end)

pending("rider walkthrough: Advanced mode header count reflects Open now filter",
	"#1029: Advanced mode header count ignores Open now filter",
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
end)
