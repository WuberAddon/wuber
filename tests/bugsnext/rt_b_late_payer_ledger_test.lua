-- Red team (trade and money): the ledger must agree with itself. A rider who left the group a moment before paying and then paid
-- the whole fare is counted as a ride in this session, with its gold, in the earnings log and in the lifetime gold: the
-- lifetime ride count must count it too, or the gold and the rides drift apart for good (the count feeds the driver's rank).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

test("rt b: a fare paid just after the rider left the group is one ride in the session and in the lifetime counts", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w) T.goOnline(d) w:advance(5)
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true) w:advance(2.5)
	r:clickText("Accept invite") w:advance(1)
	DR.Do("CAST", TESTCHAR) w:advance(1)
	w:summon(d, TESTCHAR) w:advance(1)
	r:clickText("Accept summon") w:advance(3)
	eq(DR.Find(TESTCHAR).state, "arrived", "control: the rider landed")
	r.env.C_PartyInfo.LeaveParty()
	w:advance(4)
	w:openTrade(r, d)
	w:tradeMoney(r, 10000)
	w:tradeAccept(d) w:tradeAccept(r)
	w:advance(3)
	local life, session = DR.Stats()
	eq(session.rides, 1, "control: this session counts the ride")
	eq(life.copper, 10000, "control: the lifetime gold counts the fare")
	eq(life.rides, 1, "the lifetime rides count the ride whose gold it holds")
	T.clean(w)
end)
