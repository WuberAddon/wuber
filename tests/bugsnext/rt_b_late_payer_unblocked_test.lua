-- Red team (trade and money): a rider who left the group before paying is blocked as a non-payer ("you left without
-- paying last time"). If that rider then pays the fare in a completed trade, the driver has been paid in full: the
-- rider must not stay on the blocked list with a reason that is no longer true.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function leftAndBlocked()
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
	local e = DR.BlockEntry(DR.Find(TESTCHAR) and DR.Find(TESTCHAR).key or "wuber testcharacter")
	ok(e and tostring(e.reason):find("left without paying", 1, true), "control: left owing, blocked as a non-payer")
	return w, d, r, DR
end

test("rt b: a blocked non-payer who then pays the whole fare by trade is no longer blocked", function()
	local w, d, r, DR = leftAndBlocked()
	w:openTrade(r, d)
	w:tradeMoney(r, 10000)
	w:tradeAccept(d) w:tradeAccept(r)
	w:advance(3)
	eq(DR.session.copper, 10000, "control: the fare was counted")
	local e = DR.BlockEntry("wuber testcharacter")
	eq(e, nil, "paid in full: still blocked for '" .. tostring(e and e.reason) .. "'")
	T.clean(w)
end)
