-- The same messages as main: gold that must not go wrong. The driver's own button over a trade with too little in it, and a
-- landed rider who gives the fare to a stranger. What each window writes in its books is part of the comparison (X.record).
-- Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function landed(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r)
	return d, r
end

X.same("30s of a 50s fare in the trade: the driver's button does not take it; with 50s in it does", function(w)
	local d, r = landed(w)
	ok(r.player.trade or w:openTrade(d, r), "the trade")
	w:advance(1)
	w:typeTradeMoney(r.player, 0, 30, 0)
	w:tradeAccept(r)
	w:advance(1)
	for _ = 1, 3 do P.press(d) w:advance(1) end
	ok(d.player.trade and r.player.trade, "the trade is still open")
	eq(r.player.money, 500000, "no gold moved")
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:advance(0.5)
	w:tradeAccept(r)
	w:advance(0.5)
	P.wait(w, 10, "the button accepts the whole fare", function() if d.player.trade then P.press(d) end return not d.player.trade end)
	w:advance(3)
	eq(P.state(r), "done", "paid")
	eq(r.player.money, 495000, "50s, once")
	eq((d.W.Drive.Stats()).copper, 5000, "and so say the driver's books")
	P.idle(w, 20)
end, "R, A, S:arrived, S:paid, WUBERT.PAID", nil, {
	{ "the driver's button takes too little gold", "Drive/Trade.lua", "t.ready = t.money > 0 and not t.giving and (t.money >= t.due or opts().acceptUnder == true)", "t.ready = t.money > 0" },
	{ "no crew is ever complete, so nobody can open", "Drive/Service.lua", "return DR.CrewHere() < DR.CREW_NEED", "return true" },
	{ "every fare counts twice in the driver's books", "Drive/Log.lua", "st.copper + credit", "st.copper + credit * 2" },
})

X.same("a landed rider gives the fare to a stranger: the ride is not paid; then the driver gets it", function(w)
	local THIEF = "Sly Fox"
	w:addBot(THIEF, { spot = P.SPOT, class = "ROGUE" })
	local thief = w:player(THIEF)
	local d, r = landed(w)
	d.W.Drive.SetOpt("autoTrade", false) -- (or the driver's own trade window opens at once and hides what the rider's Wuber made of this one)
	if r.player.trade then w:tradeCancel(r) w:advance(1) end
	ok(w:openTrade(thief, r), "a stranger opens a trade")
	w:advance(1)
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:advance(0.5)
	w:tradeAccept(r)
	w:tradeAccept(thief)
	w:advance(3)
	eq(r.player.money, 495000, "the gold is gone")
	ok(P.state(r) ~= "done" and not r.W.ride.paid, "the ride is not paid by it")
	eq(P.rowState(d, P.RIDER), "arrived", "the driver still waits")
	P.pay(w, d, r, 5000)
	eq(P.state(r), "done", "paid now")
	eq(d.player.money, 1005000, "the driver has the fare")
	P.stars(w, r, 5)
	P.idle(w, 20)
end, "R, A, S:arrived, S:paid, T, WUBERT.PAID", nil, {
	{ "any player counts as the driver's crew", "Net/Rides.lua", "		if k == key then return true end\n	end\n	return false\nend\n\n-- Whether the trade open now", "		if k == key then return true end\n	end\n	return true\nend\n\n-- Whether the trade open now" },
})
