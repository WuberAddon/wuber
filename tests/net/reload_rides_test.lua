-- Tests of Net.Rides after a /reload or logout (03r: R1, R2, R3, plus F2/F3 arrival logout guards).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, TESTCHAR = T.ANITA, T.BOB, T.TESTCHAR
local RIDER_KEY = (TESTCHAR:lower():gsub("[%s%-]+", " "))

local function countR(w)
	return #T.msgs(w, "R", TESTCHAR)
end

local function payInTrade(w, r, d, gold)
	ok(w:openTrade(r, d), "trade opened")
	w:advance(0.5)
	w:typeTradeMoney(r.player, gold, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d.player)
	w:advance(2)
end

test("net.rides: asked, rider /reload resends R once after 8 s and driver A makes it accepted (R1)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar", netOnly = true })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)

	-- Driver does not answer yet; rider reloads while requesting
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested")
	w:advance(1)
	local rBefore = countR(w)
	eq(rBefore, 1, "control: 1 R sent before reload")

	local r2 = w:reload(r)
	w:advance(1)
	ok(r2.W.ride and r2.W.ride.state == "requesting", "ride restored in requesting")
	eq(countR(w), rBefore, "no extra R immediately on reload")

	-- After 8 s (NETK.RESEND_AFTER), R1 resends R once
	w:advance(9)
	eq(countR(w), rBefore + 1, "R1: second R went out after 8 s")
	ok(r2.W.ride.resent == true, "resent marked true after resend")

	-- Driver accepts the repeated R -> rider becomes accepted
	ok(d.W.AcceptRequest(ride.id, 5), "driver accepted")
	w:advance(1)
	eq(r2.W.ride.state, "accepted", "ride is accepted after driver A arrives")
	T.clean(w)
end)

test("net.rides: asked, rider logout and invite still comes -> ingroup -> portal -> paid (R2)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 200000 })
	T.settle(w)
	T.goOnline(d)

	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested")

	-- Rider logs out before A arrives
	local saved = w:logout(r)
	w:advance(2)
	local r2 = w:addClient(TESTCHAR, { saved = saved, class = "MAGE", money = 200000 })
	w:advance(1)
	eq(r2.W.ride and r2.W.ride.state, "requesting", "restored in requesting")

	-- Driver invites rider; rider joins driver's group while still in requesting
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r2.W.InGroup() then
		r2.env.AcceptGroup()
		w:advance(1)
	end
	eq(r2.W.ride.state, "ingroup", "R2: joining driver's group moved restored requesting ride to ingroup")
	ok(r2.W.ride.acceptedAt ~= nil, "R2: acceptedAt set on promotion to ingroup")
	ok(d.W.SendTo(TESTCHAR, "G", ride.id, "t", 0, 2, ANITA, 0), "driver sends live G after R2 promotion")
	w:advance(0.5)
	eq(r2.W.ride.ritual and r2.W.ride.ritual.phase, "t", "R2: live G message accepted after promotion")

	-- Summon box -> portal -> arrive -> trade counts fare & trip is paid
	d.player.spells = { [698] = true }
	w:summon(d, TESTCHAR)
	w:advance(0.5)
	eq(r2.W.ride.state, "portal", "summon box moved ride to portal")
	r2.env.ConfirmSummon()
	w:advance(3)
	eq(r2.W.ride.state, "arrived", "rider arrived")

	payInTrade(w, r2, d, 5)
	eq(r2.W.ride.paid, 50000, "trip is paid")
	eq(d.W.Drive.Stats().copper, 50000, "driver counted the 5g fare")
	T.clean(w)
end)

test("net.rides: R2 never skips accepted when wasGrouped or when ride was never restored", function()
	-- Case 1: rider was already in a group when asking (wasGrouped = true)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar", netOnly = true })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then
		r.env.AcceptGroup()
		w:advance(1)
	end
	ok(r.W.InGroup(), "control: rider in driver's group before asking")
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested while grouped")
	ok(ride.wasGrouped == true, "control: wasGrouped is true")
	w:advance(0.5)
	local r2 = w:reload(r)
	w:advance(1)
	eq(r2.W.ride.state, "requesting", "wasGrouped restored ride does not skip accepted")
	T.clean(w)

	-- Case 2: ride was never restored, rider is in driver's group while requesting
	local w2 = T.newWorld()
	local d2 = T.driver(w2, ANITA, { spot = "Orgrimmar", netOnly = true })
	local r3 = T.rider(w2, TESTCHAR, { spot = "Ratchet" })
	T.settle(w2)
	T.goOnline(d2)
	local ride2 = r3.W.RequestRide("anita lift")
	ok(ride2, "ride requested")
	w2:invite(d2, TESTCHAR)
	w2:advance(0.5)
	if not r3.W.InGroup() then
		r3.env.AcceptGroup()
		w2:advance(1)
	end
	-- Hold the non-restored ride in requesting while in the driver's group (as r34_c_confirm_test does)
	r3.W.ride.state = "requesting"
	r3.W.CheckRide()
	r3:fire("GROUP_ROSTER_UPDATE")
	w2:advance(1)
	eq(r3.W.ride.state, "requesting", "non-restored ride in driver's group stays requesting")
	T.clean(w2)
end)

test("net.rides: invited, driver logout -> declined/closed, driver relogs and invites within 120 s -> paid (R3)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 200000 })
	T.settle(w)
	T.goOnline(d)

	-- Driver logs out right as rider requests -> whisper fails -> ride becomes declined/closed
	local saved = w:logout(d)
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested")
	w:advance(2)
	eq(r.W.ride.state, "declined", "control: ride declined while driver offline")
	eq(r.W.ride.reason, "closed", "control: reason is closed")

	-- Driver logs back in within 120 s and invites the rider
	local d2 = w:addClient(ANITA, { saved = saved, class = "WARLOCK", shards = 10 })
	T.settle(w)
	T.goOnline(d2)
	w:invite(d2, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then
		r.env.AcceptGroup()
		w:advance(1)
	end
	eq(r.W.ride.state, "ingroup", "R3: joining driver's group within 120 s revives ride to ingroup")

	w:summon(d2, TESTCHAR)
	w:advance(0.5)
	r.env.ConfirmSummon()
	w:advance(3)
	eq(r.W.ride.state, "arrived", "rider arrived")
	payInTrade(w, r, d2, 5)
	eq(r.W.ride.paid, 50000, "trip is paid")
	eq(d2.W.Drive.Stats().copper, 50000, "driver earnings log has the fare")
	T.clean(w)
end)

test("net.rides: R3 never revives after 120 s, on cancelled ride, on paid ride, or from another driver", function()
	-- 1. After 121 s: stays ended
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	local saved = w:logout(d)
	r.W.RequestRide("anita lift")
	w:advance(2)
	eq(r.W.ride.state, "declined", "control: declined/closed")
	w:advance(121)
	local d2 = w:addClient(ANITA, { saved = saved, class = "WARLOCK", shards = 10 })
	T.settle(w)
	w:invite(d2, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then r.env.AcceptGroup(); w:advance(1) end
	eq(r.W.ride.state, "declined", "after 121 s: ride stays declined")
	T.clean(w)

	-- 2. Cancelled by rider: never revived
	local w2 = T.newWorld()
	local d3 = T.driver(w2, ANITA, { spot = "Orgrimmar" })
	local r2 = T.rider(w2, TESTCHAR, { spot = "Ratchet" })
	T.settle(w2)
	T.goOnline(d3)
	r2.W.RequestRide("anita lift")
	w2:advance(1)
	r2.W.CancelRide()
	w2:advance(1)
	eq(r2.W.ride.state, "cancelled", "control: cancelled")
	w2:invite(d3, TESTCHAR)
	w2:advance(0.5)
	if not r2.W.InGroup() then r2.env.AcceptGroup(); w2:advance(1) end
	eq(r2.W.ride.state, "cancelled", "cancelled ride is never revived")
	T.clean(w2)

	-- 3. Paid ride that ended: never revived
	local w3 = T.newWorld()
	local d4 = T.driver(w3, ANITA, { spot = "Orgrimmar" })
	local r3 = T.rider(w3, TESTCHAR, { spot = "Ratchet" })
	T.settle(w3)
	T.goOnline(d4)
	r3.W.RequestRide("anita lift")
	w3:advance(1)
	r3.W.ride.paid = true
	r3.W.ride.state = "timeout"
	r3.W.ride.changed = r3.env.GetTime()
	w3:invite(d4, TESTCHAR)
	w3:advance(0.5)
	if not r3.W.InGroup() then r3.env.AcceptGroup(); w3:advance(1) end
	eq(r3.W.ride.state, "timeout", "paid ride is never revived")
	T.clean(w3)

	-- 4. Ended by another driver: never revived when joining Bob's group
	local w4 = T.newWorld()
	local d5 = T.driver(w4, ANITA, { spot = "Orgrimmar" })
	local db = T.driver(w4, BOB, { spot = "Orgrimmar" })
	local r4 = T.rider(w4, TESTCHAR, { spot = "Ratchet" })
	T.settle(w4)
	T.goOnline(d5)
	local saved5 = w4:logout(d5)
	r4.W.RequestRide("anita lift")
	w4:advance(2)
	eq(r4.W.ride.state, "declined", "control: declined for Anita")
	w4:invite(db, TESTCHAR)
	w4:advance(0.5)
	if not r4.W.InGroup() then r4.env.AcceptGroup(); w4:advance(1) end
	eq(r4.W.ride.state, "declined", "another driver's group never revives the ride")
	local _ = saved5
	T.clean(w4)
end)

test("net.rides: arrived, rider logout cancels trade and new trade after relog counts once (F2, F3)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 200000 })
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	d.W.AcceptRequest(ride.id, 5)
	w:advance(1)
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then r.env.AcceptGroup(); w:advance(1) end
	w:summon(d, TESTCHAR)
	w:advance(0.5)
	r.env.ConfirmSummon()
	w:advance(3)
	eq(r.W.ride.state, "arrived", "rider arrived")

	ok(w:openTrade(r, d), "trade opened")
	w:advance(0.5)
	local saved = w:logout(r)
	eq(d.player.trade, nil, "F2: driver's trade cancelled when rider logs out")
	w:advance(2)
	local r2 = w:addClient(TESTCHAR, { saved = saved, class = "MAGE", money = 200000 })
	w:advance(1)
	eq(r2.player.zone, "Orgrimmar", "rider still in Orgrimmar after login")
	ok(r2.W.ride.state == "arrived" or r2.W.ride.state == "paying", "rider ride still arrived/paying")

	payInTrade(w, r2, d, 5)
	eq(r2.W.ride.paid, 50000, "rider trip paid once")
	eq(d.W.Drive.Stats().copper, 50000, "driver counted fare once")
	T.clean(w)
end)

test("net.rides: arrived, driver logout cancels trade and new trade after relog counts once (F1, F2)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 200000 })
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	d.W.AcceptRequest(ride.id, 5)
	w:advance(1)
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then r.env.AcceptGroup(); w:advance(1) end
	w:summon(d, TESTCHAR)
	w:advance(0.5)
	r.env.ConfirmSummon()
	w:advance(3)
	eq(r.W.ride.state, "arrived", "rider arrived")

	ok(w:openTrade(r, d), "trade opened")
	w:advance(0.5)
	local saved = w:logout(d)
	eq(r.player.trade, nil, "F2: rider's trade cancelled when driver logs out")
	w:advance(2)
	local d2 = w:addClient(ANITA, { saved = saved, class = "WARLOCK", shards = 10 })
	T.settle(w)
	eq(d2.player.online, true, "F1: driver online again")

	if not r.player.trade then ok(w:openTrade(r, d2), "trade opened after driver relog") end
	w:advance(0.5)
	w:typeTradeMoney(r.player, 5, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d2.player)
	w:advance(2)
	eq(r.W.ride.paid, 50000, "rider trip paid once")
	eq(d2.W.Drive.Stats().copper, 50000, "driver counted fare once")
	T.clean(w)
end)
