-- Red team (trade and money): after part of the fare is paid, the pay action must judge the purse against what is LEFT to pay,
-- not against the whole fare. A rider who paid 20s of a 50s fare and holds 35s has enough for the 30s left; Wuber must not tell
-- them "You need 50s."
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

test("rt b: part paid, the purse covers what is left: the pay action does not say you need the whole fare", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w) T.goOnline(d) w:advance(5)
	d.W.Drive.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true) w:advance(2.5)
	r:clickText("Accept invite") w:advance(1)
	d.W.Drive.Do("CAST", TESTCHAR) w:advance(1)
	w:summon(d, TESTCHAR) w:advance(1)
	r:clickText("Accept summon") w:advance(3)
	eq(r.W.ride.state, "arrived", "control: arrived")
	w:openTrade(d, r) w:tradeMoney(r, 2000) w:tradeAccept(d) w:tradeAccept(r) w:advance(2)
	eq(r.W.ride.paidSoFar, 2000, "control: 20s of the 50s are paid")
	r.player.money = 3500
	w:advance(1)
	eq(r.env.GetMoney(), 3500, "control: the purse holds 35s")
	w:openTrade(d, r)
	T.H.state[r.env.TradeFrame].shown = true
	w:advance(1)
	local fine, line = r.W.PayFare()
	eq(fine, true, "30s are left and the purse holds 35s: " .. tostring(line))
	T.clean(w)
end)
