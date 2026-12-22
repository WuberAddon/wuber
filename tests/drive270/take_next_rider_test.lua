-- Item 4: Drivers: "Take the next rider while one is on the way"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Stone", "Dan Reed", "Eve Moss"

local function setupWorld()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", allowMissing = true })
	local h1 = w:addBot("Click One", { spot = "Undercity" })
	local h2 = w:addBot("Click Two", { spot = "Undercity" })
	w:invite(a, "Click One")
	w:invite(a, "Click Two")
	w:advance(1)
	local b = w:addClient(BEA, { spot = "Orgrimmar", class = "WARRIOR" })
	local c = w:addClient(CAL, { spot = "Orgrimmar", class = "MAGE" })
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "ROGUE" })
	local e = w:addClient(EVE, { spot = "Orgrimmar", class = "PRIEST" })
	w:advance(15)
	a.W.Drive.SetOpt("autoInvite", true)
	a.W.Drive.SetOpt("autoTrade", false)
	a.W.Drive.SetOpt("maxGroup", 10)
	a.W.Drive.SetOpen(true)
	w:advance(5)
	return w, a, b, c, d, e, h1, h2, a.W.Drive
end

test("takeNextRider OFF: byte-for-byte today behaviour (busy on 1st rider, no D field 28)", function()
	local w, a, b, _, _, _, _, _, DR = setupWorld()
	DR.SetOpt("takeNextRider", false)
	eq(DR.Opt("takeNextRider"), false, "switched off")

	local b0 = DR.NetBeacon()
	eq(b0.state, "open", "driver starts open")
	eq(b0.ahead, nil, "no ahead field when open and idle")
	local Beacons = a.W.Mod("Net.Beacons")
	local args0 = { Beacons.beaconArgs(b0) }
	eq(args0[28], nil, "D field 28 is nil when off")

	local ride1 = b.W.RequestRide("ana smith")
	ok(ride1, "rider 1 books")
	w:advance(1)
	b.env.AcceptGroup()
	w:advance(1)

	local b1 = DR.NetBeacon()
	eq(b1.state, "busy", "driver is busy with 1st rider when setting is off")
	eq(b1.ahead, nil, "ahead is nil when setting is off")
	local args1 = { Beacons.beaconArgs(b1) }
	eq(args1[28], nil, "D field 28 stays nil when setting is off")

	w:advance(10)
	local bd = b.W.drivers["ana smith"]
	ok(bd ~= nil, "rider sees driver")
	eq(bd.state, "busy", "rider sees driver busy")
	eq(bd.ahead, nil, "rider sees nil ahead")

	T.clean(w)
end)

test("takeNextRider ON: 2 riders book back to back, both invited, big button summons 2nd right after 1st ritual", function()
	local w, a, b, c, d, _, _, _, DR = setupWorld()
	a.W.Drive.SetOpt("takeNextRider", true)
	eq(DR.Opt("takeNextRider"), true, "takeNextRider enabled")

	-- Rider 1 books and joins
	local ride1 = b.W.RequestRide("ana smith")
	ok(ride1, "rider 1 books")
	w:advance(1)
	b.env.AcceptGroup()
	w:advance(1)

	local b1 = DR.NetBeacon()
	eq(b1.state, "open", "driver stays open with 1 rider on the way")
	eq(b1.ahead, 1, "beacon ahead is 1")
	local Beacons = a.W.Mod("Net.Beacons")
	local args1 = { Beacons.beaconArgs(b1) }
	eq(args1[28], 1, "D field 28 is 1")

	-- Rider 2 books while Rider 1 is on the way
	w:advance(6)
	local ride2 = c.W.RequestRide("ana smith")
	ok(ride2, "rider 2 books")
	w:advance(1)
	c.env.AcceptGroup()
	w:advance(1)

	local b2 = DR.NetBeacon()
	eq(b2.state, "open", "driver stays open with 2 riders ahead")
	eq(b2.ahead, 2, "beacon ahead is 2")
	local args2 = { Beacons.beaconArgs(b2) }
	eq(args2[28], 2, "D field 28 is 2")

	-- Both riders are in the group; big button picks Rider 1 first in booking order
	local up1 = DR.NextSummon()
	ok(up1 and up1.key == "bea jones", "NextSummon picks Rider 1 first")

	-- Start 1st ritual for Rider 1 (cast + channel)
	local plan1 = DR.Plan()
	ok(plan1 and plan1.up and plan1.up.key == "bea jones", "Plan targets Rider 1")
	a:clickOn(a.env.WuberDriveButton)
	w:advance(6)
	eq(DR.customers["bea jones"].state, "summoning", "Rider 1 is summoning")

	-- 1st ritual ends -> Rider 1 becomes waiting -> NextSummon immediately picks Rider 2
	w:advance(5)
	ok(DR.customers["bea jones"].state ~= "joined", "Rider 1 no longer joined after ritual")
	local up2 = DR.NextSummon()
	ok(up2 and up2.key == "cal stone", "NextSummon immediately picks Rider 2 after 1st ritual ends")

	-- Rider 3 books -> now 3 riders are ahead/active -> driver hits limit and becomes busy
	local ride3 = d.W.RequestRide("ana smith")
	ok(ride3, "rider 3 books")
	w:advance(1)
	local b3 = DR.NetBeacon()
	eq(b3.state, "busy", "driver becomes busy at limit (3 riders ahead/active)")
	eq(b3.ahead, nil, "ahead omitted when busy")

	T.clean(w)
end)

test("takeNextRider ON: full group shows busy even with 1 ahead", function()
	local w, a, b, _, _, _, _, _, DR = setupWorld()
	a.W.Drive.SetOpt("takeNextRider", true)
	-- Driver + 2 helpers = 3 in group; maxGroup = 4 means 1 free seat before Rider 1 joins
	a.W.Drive.SetOpt("maxGroup", 4)
	w:advance(1)

	local ride1 = b.W.RequestRide("ana smith")
	ok(ride1, "rider 1 books")
	w:advance(1)
	b.env.AcceptGroup()
	w:advance(1)

	eq(DR.FreeSeats(), 0, "group is full (4/4)")
	local b1 = DR.NetBeacon()
	eq(b1.state, "busy", "full group shows busy even with 1 ahead")

	T.clean(w)
end)

test("takeNextRider ON: queued rider who leaves is dropped cleanly", function()
	local w, a, b, c, d, _, _, _, DR = setupWorld()
	a.W.Drive.SetOpt("takeNextRider", true)
	a.W.Drive.SetOpt("autoInvite", false) -- keep riders queued

	b.W.RequestRide("ana smith")
	c.W.RequestRide("ana smith")
	d.W.RequestRide("ana smith")
	w:advance(1)
	eq(DR.AheadCount(), 3, "3 riders queued")
	eq(DR.NetBeacon().state, "busy", "busy with 3 ahead")

	-- Rider 2 cancels/drops
	DR.Remove(DR.customers["cal stone"], "cancel")
	w:advance(1)
	eq(DR.AheadCount(), 2, "ahead count drops to 2")
	local b2 = DR.NetBeacon()
	eq(b2.state, "open", "driver becomes open again after queued rider leaves")
	eq(b2.ahead, 2, "ahead is 2")

	T.clean(w)
end)

test("takeNextRider: mixed old (<2.7.2) and new beacons, DriverList sort, Cards, Confirm, Booking UI", function()
	local w, a, b, _, _, _, _, _, DR = setupWorld()
	local Beacons = a.W.Mod("Net.Beacons")
	local DL = b.W.DriverList
	local Cards = b.W.Mod("UI.Rider.Cards")
	local Booking = b.W.Mod("UI.Rider.Booking")

	-- Simulate receiving a <2.7.2 beacon (no field 28) and two 2.7.2 beacons (ahead 1 and 2)
	local fOld = { "Undercity", "1458", "500", "500", "10000", "Fast Summons", "open", "3", "2", "H", "2.7.1", "", "0", "1", "TestRealm", "1" }
	Beacons.heardBeacon("OldDriver-TestRealm", "OldDriver", "olddriver", fOld, 1, "CHANNEL")
	-- Wait: heardBeacon was on a's Beacons; let's inject on b's Beacons!
	local bBeacons = b.W.Mod("Net.Beacons")
	bBeacons.heardBeacon("OldDriver-TestRealm", "OldDriver", "olddriver", fOld, 1, "CHANNEL")

	local f1 = { "Undercity", "1458", "500", "500", "10000", "Fast Summons", "open", "3", "2", "H", "2.7.2", "", "0", "1", "TestRealm", "1",
		"", "", "", "", "", "", "", "", "", "", "", "1" }
	bBeacons.heardBeacon("OneAhead-TestRealm", "OneAhead", "oneahead", f1, 1, "CHANNEL")

	local f2 = { "Undercity", "1458", "500", "500", "10000", "Fast Summons", "open", "3", "2", "H", "2.7.2", "", "0", "1", "TestRealm", "1",
		"", "", "", "", "", "", "", "", "", "", "", "2" }
	bBeacons.heardBeacon("TwoAhead-TestRealm", "TwoAhead", "twoahead", f2, 1, "CHANNEL")

	local dOld = b.W.drivers["olddriver"]
	local d1 = b.W.drivers["oneahead"]
	local d2 = b.W.drivers["twoahead"]
	eq(dOld.ahead, nil, "<2.7.2 beacon has nil ahead")
	eq(d1.ahead, 1, "2.7.2 beacon parsed ahead=1")
	eq(d2.ahead, 2, "2.7.2 beacon parsed ahead=2")

	-- DriverList puts drivers with nobody ahead first
	local sortedBest = DL.Sorted("best")
	local orderBest = {}
	for _, x in ipairs(sortedBest) do
		if x.key == "olddriver" or x.key == "oneahead" or x.key == "twoahead" then
			orderBest[#orderBest + 1] = x.key
		end
	end
	eq(orderBest[1], "olddriver", "best sort: nobody ahead first")
	eq(orderBest[2], "oneahead", "best sort: 1 ahead second")
	eq(orderBest[3], "twoahead", "best sort: 2 ahead third")

	local sortedReady = DL.Sorted("ready")
	local orderReady = {}
	for _, x in ipairs(sortedReady) do
		if x.key == "olddriver" or x.key == "oneahead" or x.key == "twoahead" then
			orderReady[#orderReady + 1] = x.key
		end
	end
	eq(orderReady[1], "olddriver", "ready sort: nobody ahead first")
	eq(orderReady[2], "oneahead", "ready sort: 1 ahead second")
	eq(orderReady[3], "twoahead", "ready sort: 2 ahead third")

	-- Cards.chipFor shows "1 ahead of you" / "2 ahead of you"
	local chipOld = Cards.chipFor(dOld)
	local chip1 = Cards.chipFor(d1)
	local chip2 = Cards.chipFor(d2)
	eq(chipOld, "Open", "old driver chip is Open")
	eq(chip1, "1 ahead of you", "1 ahead chip")
	eq(chip2, "2 ahead of you", "2 ahead chip")

	-- Booking.DialInfo sets ahead and suppresses waitKnown when ahead >= 1
	local info1 = Booking.DialInfo(d1, d1.price)
	ok(info1 ~= nil, "DialInfo returned for d1")
	eq(info1.ahead, 1, "DialInfo.ahead == 1")
	eq(info1.waitKnown, false, "DialInfo.waitKnown is false when ahead >= 1")

	T.clean(w)
end)
