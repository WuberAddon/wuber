-- Tests of W.Booking (2.6.3 step 02: booking engine core).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANITA, BOB, ANA, BEA, CAL = T.ANITA, T.BOB, T.ANA, T.BEA, T.CAL
-- (4.2.1) 1g 50s, 1g 60s and 1g 70s are close fares: whom a rider asks first among them is that rider's own order. Here Ana, then Bea, then Cal.
local turns = dofile(T.dir .. "/lib/turns.lua")(T)

local function makeDriver(w, name, dest, price)
	local d = T.driver(w, name, { spot = dest, netOnly = true })
	T.goOnline(d, { price = price })
	return d
end

local function rMsgsTo(w, fromName, toName)
	local out = {}
	for _, e in ipairs(T.msgs(w, "R", fromName)) do
		if not toName or e.target == toName then out[#out + 1] = e end
	end
	return out
end

local function cMsgsTo(w, fromName, toName)
	local out = {}
	for _, e in ipairs(T.msgs(w, "C", fromName)) do
		if not toName or e.target == toName then out[#out + 1] = e end
	end
	return out
end

test("booking: contract and switch on by default (03b); single ride untouched", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	eq(type(W.Booking), "table", "W.Booking table exists")
	eq(W.Booking.ON, true, "W.Booking.ON is true by default (03b)")
	eq(type(W.Booking.Start), "function", "W.Booking.Start exists")
	eq(type(W.Booking.Plan), "function", "W.Booking.Plan exists")
	eq(type(W.Booking.Cancel), "function", "W.Booking.Cancel exists")
	eq(type(W.Booking.State), "function", "W.Booking.State exists")
	local BaseMod = W.Mod("Net.Base")
	eq(BaseMod.NETK.BOOK_MAX, 3, "NETK.BOOK_MAX is 3")
	eq(BaseMod.NETK.BOOK_STEP, 20, "NETK.BOOK_STEP is 20")
	T.clean(w)
end)

test("booking: Plan picks up to 3 open drivers, favs first then best, sends nothing, excludes over-price/hidden/heard/group/busy/paused", function()
	local w = T.newWorld()
	local r = T.rider(w)
	makeDriver(w, ANA, "Ratchet", 19800)
	makeDriver(w, BEA, "Ratchet", 19000) -- (2.9.8: more than half as much again as BOB, or they would share the riders)
	makeDriver(w, CAL, "Ratchet", 18800)
	makeDriver(w, BOB, "Ratchet", 12000)
	makeDriver(w, "Dee-Realm", "Ratchet", 25000) -- above maxCopper
	makeDriver(w, "Eve-Realm", "Ratchet", 10000) -- hidden
	makeDriver(w, "Fay-Realm", "Ratchet", 11000) -- busy
	makeDriver(w, "Gus-Realm", "Ratchet", 11000) -- paused
	T.settle(w)

	-- Set fav on ANA (1g 98s, most expensive among <=2g, so favs-first puts ANA #1)
	r.W.ToggleFav(r.W.Key(ANA))
	-- Hide Eve
	r.W.HideDriver(r.W.Key("Eve-Realm"))
	-- Make Fay busy and Gus paused
	local fd = r.W.drivers[r.W.Key("Fay-Realm")]
	if fd then fd.state = "busy" end
	local gd = r.W.drivers[r.W.Key("Gus-Realm")]
	if gd then gd.state = "paused" end
	-- Add a heard seller in W.heardDrivers (must never appear)
	r.W.heardDrivers = r.W.heardDrivers or {}
	r.W.heardDrivers[r.W.Key("ChatSeller-Realm")] = { name = "ChatSeller", key = r.W.Key("ChatSeller-Realm"), dest = "Ratchet", price = 15000, state = "open" }

	local sentBefore = #w.addonLog
	local plan = r.W.Booking.Plan("Ratchet", 20000)
	eq(#w.addonLog, sentBefore, "Plan sends no addon messages")
	eq(plan.count, 4, "4 open drivers under 2g")
	eq(#plan.drivers, 3, "capped at 3 drivers")
	-- Order: ANA (fav), then best among BOB (1g 20s), CAL (1g 88s), BEA (1g 90s) -> BOB, CAL
	eq(plan.drivers[1].key, r.W.Key(ANA), "favourite first")
	eq(plan.drivers[2].key, r.W.Key(BOB), "cheapest/best second")
	eq(plan.drivers[3].key, r.W.Key(CAL), "third best")
	eq(plan.drivers[1].price, 19800, "driver 1 own price")
	eq(plan.drivers[2].price, 12000, "driver 2 own price")
	eq(plan.drivers[3].price, 18800, "driver 3 own price")

	-- Also exclude drivers when rider is in another group
	r.env.IsInGroup = function() return true end
	r.env.UnitInParty = function() return false end
	r.env.UnitInRaid = function() return false end
	local planGrouped = r.W.Booking.Plan("Ratchet", 20000)
	eq(planGrouped.count, 0, "drivers excluded when rider is in another group")
	eq(#planGrouped.drivers, 0, "no drivers picked when in another group")

	T.clean(w)
end)

test("booking: 3 drivers - 1st declines, 2nd silent 20s, 3rd accepts; 3 R, 1 C, active stays true", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d1 = makeDriver(w, ANA, "Ratchet", 15000)
	local d2 = makeDriver(w, BEA, "Ratchet", 16000)
	local d3 = makeDriver(w, CAL, "Ratchet", 17000)
	T.settle(w)
	turns(r, ANA, BEA, CAL)

	local endedSeen = false
	r.W.Listen("RIDE", function(ride)
		if ride and (ride.state == "declined" or ride.state == "timeout") then
			endedSeen = true
		end
	end)

	local plan = r.W.Booking.Plan("Ratchet", 20000)
	eq(#plan.drivers, 3, "Plan has 3 drivers")

	local okStart = r.W.Booking.Start("Ratchet", 20000)
	ok(okStart, "Booking.Start succeeded")
	eq(r.W.Booking.State().active, true, "booking active after Start")
	eq(r.W.Booking.State().asking.key, plan.drivers[1].key, "asking driver 1")
	w:advance(1)
	eq(#rMsgsTo(w, TESTCHAR, ANA), 1, "1st R sent to driver 1")

	-- Driver 1 declines
	local inc1 = d1.W.incoming[1]
	ok(inc1, "driver 1 received request")
	d1.W.DeclineRequest(inc1.id, "busy")
	w:advance(1)

	eq(endedSeen, false, "no ended ride shown between asks")
	eq(r.W.Booking.State().active, true, "booking still active after decline")
	eq(#cMsgsTo(w, TESTCHAR, ANA), 0, "no C sent after decline")
	eq(r.W.Booking.State().asking.key, plan.drivers[2].key, "moved to driver 2")
	eq(#rMsgsTo(w, TESTCHAR, BEA), 1, "2nd R sent to driver 2")

	-- Driver 2 is silent for 20s (NETK.BOOK_STEP)
	w:advance(20)
	eq(endedSeen, false, "no ended ride shown after 20s silence")
	eq(#cMsgsTo(w, TESTCHAR, BEA), 1, "C sent to driver 2 after silence")
	eq(r.W.Booking.State().active, true, "booking still active after silence")
	eq(r.W.Booking.State().asking.key, plan.drivers[3].key, "moved to driver 3")
	w:advance(1)
	eq(#rMsgsTo(w, TESTCHAR, CAL), 1, "3rd R sent to driver 3")

	-- Driver 3 accepts
	local inc3 = d3.W.incoming[1]
	ok(inc3, "driver 3 received request")
	d3.W.AcceptRequest(inc3.id)
	w:advance(1)

	eq(r.W.Booking.State().active, false, "booking no longer active after accept")
	eq(r.W.Booking.State().accepted.key, plan.drivers[3].key, "accepted driver 3")
	eq(r.W.ride.driverKey, plan.drivers[3].key, "ride is with driver 3")
	eq(r.W.ride.price, 17000, "ride price is driver 3's own price")

	-- Advancing past 20s after accept does nothing (timer stopped)
	w:advance(25)
	eq(r.W.ride.driverKey, plan.drivers[3].key, "ride still with driver 3 after 20s")
	eq(#cMsgsTo(w, TESTCHAR, CAL), 0, "no C sent to driver 3")

	T.clean(w)
end)

test("booking: accept above maxCopper is cancelled and next driver is asked", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d1 = makeDriver(w, ANA, "Ratchet", 15000)
	makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	local inc1 = d1.W.incoming[1]
	ok(inc1, "driver 1 got request")
	-- Driver 1 accepts with price above maxCopper (22000 > 20000)
	d1.W.AcceptRequest(inc1.id, 10, nil, 22000)
	w:advance(3)

	eq(#cMsgsTo(w, TESTCHAR, ANA), 1, "C sent to driver 1 for over-limit accept")
	eq(r.W.Booking.State().active, true, "booking still active")
	eq(r.W.Booking.State().asking.key, r.W.Key(BEA), "moved to driver 2")
	eq(#rMsgsTo(w, TESTCHAR, BEA), 1, "R sent to driver 2")

	T.clean(w)
end)

test("booking: late accept and late invite from moved-on driver", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d1 = makeDriver(w, ANA, "Ratchet", 15000)
	local d2 = makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	local declinedCalls = 0
	r.env.DeclineGroup = function() declinedCalls = declinedCalls + 1 end

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	local inc1 = d1.W.incoming[1]
	-- Wait 20s so booking moves to driver 2
	w:advance(20)
	w:advance(1)
	eq(r.W.Booking.State().asking.key, r.W.Key(BEA), "moved to driver 2")

	-- Driver 2 accepts
	local inc2 = d2.W.incoming[1]
	d2.W.AcceptRequest(inc2.id)
	w:advance(1)
	eq(r.W.ride.driverKey, r.W.Key(BEA), "ride is driver 2's")

	-- Late accept from driver 1
	local cBefore = #cMsgsTo(w, TESTCHAR, ANA)
	d1.W.SendTo(inc1.buyer, "A", inc1.id, 15000, 10)
	w:advance(3)
	eq(r.W.ride.driverKey, r.W.Key(BEA), "ride stays driver 2's after late accept")
	eq(#cMsgsTo(w, TESTCHAR, ANA), cBefore + 1, "late accept answered with C")

	-- Late invite from driver 1
	r:fire("PARTY_INVITE_REQUEST", ANA)
	eq(r.W.ride.driverKey, r.W.Key(BEA), "ride stays driver 2's after late invite")
	eq(r.W.ride.state, "accepted", "ride stage did not change")
	eq(declinedCalls, 1, "DeclineGroup called for late invite")
	eq(r.W.Booking.State().lateInvite, false, "lateInvite false when declined cleanly")

	-- If DeclineGroup is blocked, lateInvite flag is set
	r.W.db.blockedBuild = r.W.db.blockedBuild or {}
	r.W.db.blockedBuild[r.W.Build()] = { decline = true }
	r:fire("PARTY_INVITE_REQUEST", ANA)
	eq(declinedCalls, 1, "DeclineGroup not called when blocked")
	eq(r.W.Booking.State().lateInvite, true, "lateInvite set when decline blocked")

	T.clean(w)
end)

test("booking: CancelRide and Booking.Cancel during first ask stop whole booking", function()
	local w = T.newWorld()
	local r = T.rider(w)
	makeDriver(w, ANA, "Ratchet", 15000)
	makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	eq(#rMsgsTo(w, TESTCHAR, ANA), 1, "R sent to driver 1")

	r.W.CancelRide()
	w:advance(25)

	eq(r.W.Booking.State().active, false, "booking stopped on CancelRide")
	eq(#rMsgsTo(w, TESTCHAR, BEA), 0, "no R sent to driver 2 after CancelRide")
	eq(#cMsgsTo(w, TESTCHAR, ANA), 1, "C sent to driver 1")

	-- Also test W.Booking.Cancel()
	r.W.ClearRide()
	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	eq(r.W.Booking.Cancel(), true, "Booking.Cancel returns true when active")
	w:advance(25)
	eq(r.W.Booking.State().active, false, "booking stopped on Booking.Cancel")
	eq(#rMsgsTo(w, TESTCHAR, BEA), 0, "no R sent to driver 2 after Booking.Cancel")

	T.clean(w)
end)

test("booking: only two drivers open -> nobody after both fail", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d1 = makeDriver(w, ANA, "Ratchet", 15000)
	local d2 = makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	d1.W.DeclineRequest(d1.W.incoming[1].id, "busy")
	w:advance(1)
	eq(r.W.Booking.State().asking.key, r.W.Key(BEA), "asking driver 2")
	d2.W.DeclineRequest(d2.W.incoming[1].id, "busy")
	w:advance(1)

	eq(r.W.Booking.State().active, false, "booking inactive")
	eq(r.W.Booking.State().status, "nobody", "status is nobody")

	T.clean(w)
end)

test("booking: cantSend returns nil nonet", function()
	local w = T.newWorld()
	local r = T.rider(w)
	makeDriver(w, ANA, "Ratchet", 15000)
	T.settle(w)
	r.W.net.cantSend = true
	local okStart, err = r.W.Booking.Start("Ratchet", 20000)
	eq(okStart, nil, "Start returns nil on cantSend")
	eq(err, "nonet", "Start returns nonet")
	T.clean(w)
end)

test("booking: /reload during booking keeps current ask as single ride and drops rest", function()
	local w = T.newWorld()
	local r = T.rider(w)
	makeDriver(w, ANA, "Ratchet", 15000)
	makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	eq(r.W.Booking.State().active, true, "booking active before reload")

	local r2 = w:reload(r)
	eq(r2.W.RideActive(), true, "ask in progress restored as single ride")
	eq(r2.W.ride.driverKey, r2.W.Key(ANA), "restored ride is driver 1")
	eq(r2.W.Booking.State().active, false, "booking list dropped after reload")

	T.clean(w)
end)

test("booking: offline driver CHAT_MSG_SYSTEM advances booking instead of getting stuck active", function()
	local w = T.newWorld()
	local r = T.rider(w)
	makeDriver(w, ANA, "Ratchet", 15000)
	makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	eq(r.W.Booking.State().asking.key, r.W.Key(ANA), "asking driver 1")

	r:fire("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(ANA))
	w:advance(1)

	eq(r.W.Booking.State().active, true, "booking stays active and advances to driver 2")
	eq(r.W.Booking.State().asking.key, r.W.Key(BEA), "moved to driver 2 after offline driver 1")
	eq(#rMsgsTo(w, TESTCHAR, BEA), 1, "R sent to driver 2")

	r:fire("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(BEA))
	w:advance(1)
	eq(r.W.Booking.State().active, false, "booking ends when last driver is offline")
	eq(r.W.Booking.State().status, "nobody", "status is nobody")

	T.clean(w)
end)

test("booking: movedOn cleared on booking end, CancelRide, ClearRide, and TTL", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d1 = makeDriver(w, ANA, "Ratchet", 15000)
	local d2 = makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	local declinedCalls = 0
	r.env.DeclineGroup = function() declinedCalls = declinedCalls + 1 end

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	w:advance(20)
	w:advance(1)
	eq(r.W.Booking.State().asking.key, r.W.Key(BEA), "moved to driver 2")

	d2.W.AcceptRequest(d2.W.incoming[1].id)
	w:advance(1)
	r.W.CancelRide()
	r.W.ClearRide()

	r:fire("PARTY_INVITE_REQUEST", ANA)
	eq(declinedCalls, 0, "normal invite from previously moved-on driver not auto-declined after ride ends")

	-- TTL: movedOn expires after 120s even while next driver's ride is still active
	-- (2.9.6: who did not answer goes behind the others for 15 minutes; after that ANA is asked first again)
	w:advance(901)
	r.W.Booking.Start("Ratchet", 20000)

	w:advance(1)
	w:advance(20)
	w:advance(1)
	d2.W.AcceptRequest(d2.W.incoming[#d2.W.incoming].id)
	w:advance(1)
	d2.W.SendTo(TESTCHAR, "S", r.W.ride.id, "arrived")
	w:advance(1)
	w:advance(125)
	r:fire("PARTY_INVITE_REQUEST", ANA)
	eq(declinedCalls, 0, "movedOn invite not auto-declined after 120s TTL")

	T.clean(w)
end)

test("booking: all remaining drivers failing RequestRide fires RIDE event", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d1 = makeDriver(w, ANA, "Ratchet", 15000)
	makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)

	-- Driver 2 becomes paused during the wait
	r.W.drivers[r.W.Key(BEA)].state = "paused"

	local rideEvents = 0
	r.W.Listen("RIDE", function() rideEvents = rideEvents + 1 end)

	d1.W.DeclineRequest(d1.W.incoming[1].id, "busy")
	w:advance(1)

	eq(r.W.Booking.State().active, false, "booking inactive")
	eq(r.W.Booking.State().status, "nobody", "status is nobody")
	eq(r.W.ride, nil, "W.ride cleared")
	ok(rideEvents >= 1, "RIDE event fired when all remaining drivers fail RequestRide")

	T.clean(w)
end)

test("booking: invite or stage S before A clears booking.active", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d1 = makeDriver(w, ANA, "Ratchet", 15000)
	makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	r:fire("PARTY_INVITE_REQUEST", ANA)
	eq(r.W.ride.state, "invited", "ride advanced to invited")
	eq(r.W.Booking.State().active, false, "booking.active cleared on invite before A")
	eq(r.W.Booking.State().status, "accepted", "booking.status is accepted")

	r.W.CancelRide()
	r.W.ClearRide()

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	local inc = d1.W.incoming[#d1.W.incoming]
	ok(inc, "driver 1 got second request")
	d1.W.SendTo(inc.buyer, "S", inc.id, "summoning")
	w:advance(1)
	eq(r.W.ride.state, "summoning", "ride advanced to summoning on S")
	eq(r.W.Booking.State().active, false, "booking.active cleared on S before A")

	T.clean(w)
end)

test("booking: late invite hideInvitePopup timers do not hide accepted driver's popup", function()
	local w = T.newWorld()
	local r = T.rider(w)
	makeDriver(w, ANA, "Ratchet", 15000)
	local d2 = makeDriver(w, BEA, "Ratchet", 16000)
	T.settle(w)
	turns(r, ANA, BEA)

	local popupVisible = nil
	local hideCalls = 0
	r.env.StaticPopup_FindVisible = function(which)
		if which == "PARTY_INVITE" then return popupVisible end
		return nil
	end
	r.env.StaticPopup_Hide = function(which)
		if which == "PARTY_INVITE" then
			hideCalls = hideCalls + 1
			popupVisible = nil
		end
	end
	r.env.DeclineGroup = function() end
	r.W.db.autoAccept = false

	r.W.Booking.Start("Ratchet", 20000)
	w:advance(1)
	w:advance(20)
	w:advance(1)
	d2.W.AcceptRequest(d2.W.incoming[1].id)
	w:advance(1)

	-- Late invite from driver 1
	r:fire("PARTY_INVITE_REQUEST", ANA)
	w:advance(0.5)

	-- Accepted driver 2's invite arrives within 1s
	popupVisible = { inviteAccepted = nil }
	r:fire("PARTY_INVITE_REQUEST", BEA)
	w:advance(1)

	ok(popupVisible ~= nil, "accepted driver's PARTY_INVITE popup was not hidden")
	eq(hideCalls, 0, "StaticPopup_Hide not called on accepted driver's popup")

	T.clean(w)
end)
