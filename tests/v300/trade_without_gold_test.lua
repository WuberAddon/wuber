-- 3.0.0: the rider trades the driver something, but no gold, and buys something small in the next seconds: that is no part of the fare. Gold
-- for the whole fare always counts, whatever the game said about the trade.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local Rides = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T).Rides
local FULL = "Your bags are full."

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

-- a trade with the driver in which the rider gives this much (copper); the last to accept is the rider
local function trade(w, d, r, copper)
	ok(w:openTrade(r, d), "control: a trade")
	w:advance(1)
	if copper > 0 then w:typeTradeMoney(r.player, math.floor(copper / 10000), math.floor(copper % 10000 / 100), 0) end
	w:advance(0.2)
	w:tradeAccept(d)
	w:tradeAccept(r)
	ok(not r.player.trade, "control: the trade went through")
end
local function buys(w, r, copper)
	r.player.money = r.player.money - copper
	r:fire("PLAYER_MONEY")
	w:advance(0.3)
end

for _, order in ipairs({ "recorded", "real" }) do
	local way = order ~= "recorded" and order or nil

	test("trade without gold, " .. order .. " order: a flight a second later is no part of the fare, which is then paid whole", function()
		local w, d, r = landed(way)
		trade(w, d, r, 0)
		w:advance(1)
		buys(w, r, 5000)
		eq(r.W.ride.paidSoFar, nil, "the flight")
		buys(w, r, 6000)
		eq(r.W.ride.paidSoFar, nil, "and another one: together more than the fare")
		w:advance(5)
		trade(w, d, r, 10000)
		w:advance(1)
		eq(r.W.ride.paid, 10000, "the fare, once")
		eq(d.W.Drive.session.rides, 1, "control: paid in the driver's window")
		T.clean(w)
	end)

	test("trade without gold, " .. order .. " order: the fare in the next trade straight after it, whole or in two parts", function()
		for _, parts in ipairs({ { 10000 }, { 4000, 6000 } }) do
			local w, d, r = landed(way)
			trade(w, d, r, 0)
			w:advance(0.3)
			for _, copper in ipairs(parts) do trade(w, d, r, copper) w:advance(0.3) end
			w:advance(1)
			eq(r.W.ride.paid, 10000, #parts .. ": the fare")
			T.clean(w)
		end
	end)
end

test("a client that does not tell the gold in the trade, or always says none: the fare counts as ever", function()
	for _, says in ipairs({ "no such call", "none" }) do
		local w, d, r = landed()
		r.env.GetPlayerTradeMoney = function() return 0 end
		if says == "no such call" then rawset(r.env, "GetPlayerTradeMoney", false) end
		trade(w, d, r, 10000)
		w:advance(1)
		eq(r.W.ride.paid, 10000, says .. ": the fare is paid")
		T.clean(w)
	end
end)
