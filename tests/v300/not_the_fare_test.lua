-- 3.0.0: gold that leaves the rider's purse is the fare only when a trade with the driver went through. Not: gold for a stranger after a
-- trade with the driver was shut, nor what the rider buys after a trade that both had accepted and the game then refused (bags full).
-- And a driver's window opens the trade by itself twice at most when the rider shuts it each time.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local Rides = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T).Rides
local FULL, SAM = "Your bags are full.", "Sam Baker"

-- the rider has landed and owes 1g. auto: the driver's window opens the trade by itself
local function landed(order, auto)
	local w = T.newWorld()
	w.tradeOrder = order
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", auto == true)
	r.env.ERR_TRADE_CANCELLED, r.env.ERR_TRADE_BAG_FULL = "Trade cancelled.", FULL
	Rides.tradeWindow(r)
	r.W.db.tipPct, r.W.db.autoLeave = 0, false
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	return w, d, r
end

local function unpaid(r, what)
	eq(r.W.ride and r.W.ride.paid, nil, what)
	eq(r.W.ride.paidSoFar, nil, what .. " (nor a part of it)")
end

for _, order in ipairs({ "recorded", "real" }) do
	local way = order ~= "recorded" and order or nil

	test("not the fare, " .. order .. " order: the driver's trade is shut, then the rider gives a stranger 1g", function()
		local w, d, r = landed(way)
		w:addBot(SAM, { spot = P.SPOT, class = "MAGE" })
		ok(w:openTrade(r, d), "control: the driver's trade")
		w:advance(1)
		w:tradeCancel(r)
		w:advance(1)
		ok(w:openTrade(r, w:player(SAM)), "control: the stranger's trade")
		w:advance(0.5)
		w:typeTradeMoney(r.player, 1, 0, 0)
		local before = r.player.money
		w:tradeAccept(r)
		w:tradeAccept(w:player(SAM))
		w:advance(2)
		eq(r.player.money, before - 10000, "control: the gold is gone")
		unpaid(r, "the ride is not paid")
		T.clean(w)
	end)
end

test("not the fare: both accepted, the game refused the trade, and the rider buys something", function()
	local w, d, r = landed()
	ok(w:openTrade(r, d), "control: the driver's trade")
	w:advance(1)
	r:fire("TRADE_ACCEPT_UPDATE", 1, 1)
	r:fire("UI_ERROR_MESSAGE", 1, FULL)
	w:advance(0.5)
	r.player.money = r.player.money - 10000
	r:fire("PLAYER_MONEY")
	w:advance(1)
	unpaid(r, "the ride is not paid")
	T.clean(w)
end)

test("a rider who shuts the trade each time: the driver's window opens it twice, not more", function()
	local w, d, r = landed(nil, true)
	local opened, real = d.W.Drive.trade and 1 or 0, d.env.InitiateTrade -- (the first may be open already, a second after the landing)
	d.env.InitiateTrade = function(...) opened = opened + 1 return real(...) end
	for _ = 1, 100 do
		w:advance(1)
		if r.player.trade then w:tradeCancel(r) end
	end
	eq(opened, 2, "times it opened the trade")
	T.clean(w)
end)
