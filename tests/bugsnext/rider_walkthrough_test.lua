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
	r.W.db.listButtons = true r.W.UI.Refresh(true) w:advance(0.2) -- (2.8.1) the Sort and Open now chips are off by default
	r:clickText("Open now")
	w:advance(0.2)

	local shown = T.list(r:visibleTexts())
	ok(not (shown:find("0 open", 1, true) and shown:find("1 online", 1, true) and shown:find("hidden", 1, true)),
		"header count still shows online drivers when Open now hides all rows: " .. shown)

	-- Turning Open now back off shows 0 open · 1 online again
	r.W.db.listButtons = true r.W.UI.Refresh(true) w:advance(0.2) -- (2.8.1) the Sort and Open now chips are off by default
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

test("rider walkthrough: login tip on Trips tab does not dismiss paid ride Done page",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000 })
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar", money = 500000 })
	r.W.freshInstall = false
	r.W.db.coach = true
	r.W.db.tipsOn = true
	local Tips = r.W.Mod("UI.Tips")
	T.goOnline(a)
	T.settle(w, 2)
	w:advance(15)

	-- Start a real ride
	r.W.UI.Toggle(true)
	w:advance(2.5)
	T.requestVia(r, a.player.name)
	local rideId = r.W.ride and r.W.ride.id
	ok(rideId ~= nil, "ride requested")
	w:advance(0.5)

	-- Rider switches to Trips and closes window while ride is under way
	r.W.UI.SelectTab("Trips")
	eq(r.W.UI.state.tab, "Trips", "control: tab switched to Trips")
	r.W.UI.Toggle(false)
	w:advance(0.5)

	-- Driver invites, rider accepts, driver casts summon, rider arrives and pays in real trade
	local DR = a.W.Drive
	if not r.W.InGroup() then
		w:invite(a, T.ANA)
		w:advance(0.5)
		r.env.AcceptGroup()
		w:advance(0.5)
	end
	DR.Do("CAST", T.ANA)
	w:advance(0.5)
	w:move(T.ANA, "Ratchet")
	DR.Do("ARRIVED", T.ANA)
	w:advance(2)
	ok(r.player.trade or w:openTrade(r, a), "trade opened")
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(a.player)
	w:advance(2)

	eq(r.W.ride and r.W.ride.state, "done", "paid ride reached done state")

	-- Rider is on Trips tab when reopening window (without clicking anything)
	r.W.UI.SelectTab("Trips")
	eq(r.W.UI.state.tab, "Trips", "control: tab is Trips before reopen")
	r.W.UI.Toggle(false)
	w:advance(0.5)

	-- Arm login tip, reopen window on Trips without clicking anything
	Tips.state.armed = true
	r.W.UI.Toggle(true)
	w:advance(3.5)

	eq(r.W.UI.state.tab, "Ride", "login tip moved to Ride tab")
	eq(r.W.UI.state.screen, "done", "login tip did not dismiss paid ride Done page")
	T.clean(w)
end)

test("rider walkthrough: login tip on Trips tab does not dismiss Sorry screen, explicit Home click still leaves it",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	T.netOnly(a)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	r.W.freshInstall = false
	r.W.db.coach = true
	r.W.db.tipsOn = true
	local Tips = r.W.Mod("UI.Tips")
	T.goOnline(a)
	T.settle(w, 2)
	w:advance(15)

	r.W.UI.Toggle(true)
	w:advance(2.5)
	local id = r.W.Booking.Start("Ratchet", 10000)
	ok(id ~= nil, "auto-booking started")
	w:advance(0.2)
	local rideId = r.W.ride and r.W.ride.id
	ok(rideId ~= nil, "rider has active ride id")
	a.W.DeclineRequest(rideId, "busy")
	w:advance(5)
	eq(r.W.UI.state.screen, "sorry", "rider is on sorry screen")

	r.W.UI.SelectTab("Trips")
	r.W.UI.Toggle(false)
	w:advance(0.5)

	Tips.state.armed = true
	r.W.UI.Toggle(true)
	w:advance(3.5)

	eq(r.W.UI.state.tab, "Ride", "login tip moved to Ride tab (why=" .. tostring(Tips.Why()) .. ", armed=" .. tostring(Tips.state.armed) .. ")")
	eq(r.W.UI.state.screen, "sorry", "login tip did not dismiss Sorry screen")

	-- Explicit rider click to Home still leaves Sorry
	r.W.UI.Show("home")
	w:advance(0.2)
	eq(r.W.UI.state.screen, "home", "explicit UI.Show('home') still leaves Sorry screen")
	T.clean(w)
end)

test("rider walkthrough: second booking from Next stop card while Sorry is up shows its own Sorry screen",
	function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	local b = T.driver(w, T.BOB, { spot = "Ratchet", price = 5000, lockEngine = true })
	local c = T.driver(w, T.CAL, { spot = "Gadgetzan", price = 5000, lockEngine = true })
	local d = T.driver(w, T.DAN, { spot = "Gadgetzan", price = 5000, lockEngine = true })
	T.netOnly(a)
	T.netOnly(b)
	T.netOnly(c)
	T.netOnly(d)

	local targetState = { target = { map = 1446, x = 0.515, y = 0.285, next = {} } }
	local onStepFn
	local r = T.rider(w, T.ANA, {
		spot = "Orgrimmar",
		prepare = function(env)
			local origLoaded = env.C_AddOns.IsAddOnLoaded
			local wrapped = function(n)
				if n == "Polestar" then return true, true end
				return origLoaded(n)
			end
			env.C_AddOns.IsAddOnLoaded = wrapped
			env.IsAddOnLoaded = wrapped
			env.Polestar = {
				API = { version = 1 },
				Nav = { API = { version = 1, minor = 1, Target = function() return targetState.target end } },
				On = function(ev, fn) if ev == "STEP_CHANGED" then onStepFn = fn end end,
			}
		end,
	})
	r.W.freshInstall = false
	r.W.db.coach = true

	T.goOnline(a)
	T.goOnline(b)
	T.goOnline(c)
	T.goOnline(d)
	T.settle(w, 2)
	w:advance(15)

	-- First booking to Ratchet fails -> Sorry screen
	r.W.UI.Toggle(true)
	w:advance(2.5)
	local id1 = r.W.Booking.Start("Ratchet", 10000)
	ok(id1 ~= nil, "first booking started")
	w:advance(0.2)
	local ride1 = r.W.ride and r.W.ride.id
	ok(ride1 ~= nil, "first ride id")
	local firstDrv = (r.W.ride.driver == a.player.name) and a or b
	local secondDrv = (firstDrv == a) and b or a
	T.goOffline(secondDrv)
	w:advance(0.5)
	firstDrv.W.DeclineRequest(ride1, "busy")
	w:advance(5)
	eq(r.W.UI.state.screen, "sorry", "first booking shows sorry screen")

	-- Close window without clicking Try another driver
	r.W.UI.Toggle(false)
	w:advance(3)

	-- Show Next stop card for Gadgetzan and click Summon me
	r.env.C_Map.GetBestMapForUnit = function(u) return u == "player" and 1413 or nil end
	r.env.C_Map.GetPlayerMapPosition = function(m, u)
		if u == "player" and m == 1413 then return { GetXY = function() return 0.5, 0.5 end } end
		return nil
	end
	if onStepFn then onStepFn() end
	local Bd = r.W.Mod("UI.Bird")
	local card = Bd.NextStopCard and Bd.NextStopCard()
	if not (card and T.H.visible(card)) and Bd.TryNextStop then
		Bd.TryNextStop(true)
		w:advance(0.1)
		card = Bd.NextStopCard()
	end
	ok(card and T.H.visible(card), "Next stop card is visible for Gadgetzan (why=" .. tostring(Bd.Why and Bd.Why()) .. ")")
	ok(card.summon and T.H.visible(card.summon), "Summon me button is visible")
	r:clickOn(card.summon, "LeftButton")
	w:advance(0.2)

	eq(r.W.UI.IsShown(), true, "Summon me opens Wuber window")
	eq(r.W.UI.state.screen, "confirm", "Summon me opens normal booking screen")
	eq(r.W.UI.state.placeName, "Gadgetzan", "booking screen targets Gadgetzan")
	eq(r.W.Booking.State().active, false, "Summon me does not auto-book")

	local reqBtn = r.env.WuberRequestButton
	ok(reqBtn and T.H.visible(reqBtn), "real WuberRequestButton is visible on booking screen")
	r:clickOn(reqBtn, "LeftButton")
	w:advance(0.2)

	local bs2 = r.W.Booking.State()
	ok(bs2 and bs2.active and bs2.place == "Gadgetzan", "second booking to Gadgetzan is active")

	-- Second booking also fails: one offline, one declines
	local ride2 = r.W.ride and r.W.ride.id
	ok(ride2 ~= nil, "second ride id")
	local firstDrv2 = (r.W.ride.driver == c.player.name) and c or d
	local secondDrv2 = (firstDrv2 == c) and d or c
	T.goOffline(secondDrv2)
	w:advance(0.5)
	firstDrv2.W.DeclineRequest(ride2, "busy")
	w:advance(5)
	local bsAfter = r.W.Booking.State()
	eq(bsAfter and bsAfter.status, "nobody", "second booking finished with nobody")
	eq(r.W.UI.state.dismissedBooking == bsAfter.list, false, "running second booking was not marked as dismissed")
	r.W.ClearRide()
	r.W.UI.RefreshNow()
	eq(r.W.UI.state.screen, "sorry", "second booking from Next stop card shows its own Sorry screen")
	T.clean(w)
end)
