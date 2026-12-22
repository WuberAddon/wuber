-- Red team (trade and money): the Customers page works out a rider's tip from the logged payments. A rider who pays the fare
-- and then tips in a second trade (or pays the fare in two trades and a little too much) tipped: the earnings count it as
-- a tip, so the customer's own page must too, not say "no tip".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

test("rt b: a tip paid in a second trade after the fare is in the rider's tip facts", function()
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
	w:openTrade(d, r) w:tradeMoney(r, 10000) w:tradeAccept(d) w:tradeAccept(r) w:advance(2)
	w:openTrade(d, r) w:tradeMoney(r, 1000) w:tradeAccept(d) w:tradeAccept(r) w:advance(2)
	eq(d.W.db.drive.stats.tips, 1000, "control: the earnings count the 10s as a tip")
	local f = DR.CustomerFacts(TESTCHAR)
	eq(f.tipTotal, 1000, "the rider's tip facts: 10s tipped in all")
	eq(f.lastTip, 1000, "the rider's last ride: a 10s tip")
	ok(d.W.Driver.CustomerFacts(TESTCHAR):find("tipped 10s", 1, true), "the customer line says tipped: " .. d.W.Driver.CustomerFacts(TESTCHAR))
	T.clean(w)
end)

test("rt b: a fare paid in two trades that together pass the price carries the extra as a tip", function()
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local now = a.env.GetServerTime()
	local rides = a.W.db.drive.log.rides
	rides[#rides + 1] = (now - 3600) .. ",4000,Zed Return,Orgrimmar,t,5000"
	rides[#rides + 1] = (now - 3590) .. ",2000,Zed Return,Orgrimmar,t,5000"
	local f = a.W.Drive.CustomerFacts("Zed Return")
	eq(f.rides, 1, "control: one ride")
	eq(f.tipTotal, 1000, "40s then 20s for a 50s fare: 10s over")
	T.clean(w)
end)
