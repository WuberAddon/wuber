-- 3.0.0: a trade of the ride went through, and before the game has taken its gold (a third of a second) another trade opens: of the crew
-- again, of a stranger, or one that is shut at once. The gold counts, whoever trades next, and what is paid in the next one counts too.
-- A trade that brought no gold is forgotten after a few seconds: what the rider buys later is no fare.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local Rides = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T).Rides
local BEA, CAL, EVE = "Bea Jones", "Cal Brown", "Eve Moss"

-- a crew of three Warlocks, and the rider has landed
local function landed(price, order)
	local w = T.newWorld()
	w.tradeOrder = order
	local cs = P.crew(w, { P.DRIVER, BEA, CAL }, {})
	cs[1].W.Drive.SetPrice(price)
	cs[1].W.Drive.SetSummoners({ P.DRIVER, BEA, CAL })
	cs[1].W.Drive.SetCaster("-")
	for _, c in ipairs(cs) do c.W.Drive.opts().autoTrade = false end -- (the next trade is opened by hand, at the worst moment)
	w:advance(3)
	local r = P.rider(w, P.RIDER, { money = 500000 })
	r.env.ERR_TRADE_CANCELLED = "Trade cancelled."
	Rides.tradeWindow(r)
	r.W.db.tipPct, r.W.db.autoLeave = 0, false
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(2)
	P.cast(w, cs[1], P.RIDER)
	P.portal(w, cs[2], cs[3])
	P.wait(w, 20, "the box", function() return r.player.pendingSummon end)
	r.env.C_SummonInfo.ConfirmSummon()
	P.reach(w, r, "arrived")
	w:advance(1)
	return w, cs, r
end

-- gold in a trade that is open: typed and accepted by both
local function pays(w, r, to, gold)
	if gold > 0 then w:typeTradeMoney(r.player, gold, 0, 0) end
	w:advance(0.2)
	w:tradeAccept(r)
	w:tradeAccept(to)
	ok(not r.player.trade, "control: the trade went through")
end

-- a trade with Cal, whose gold leaves the purse only when the function that comes back is called
local function paysCal(w, cs, r, gold)
	ok(w:openTrade(r, cs[3]), "control: a trade with Cal")
	w:advance(0.5)
	local before, purse, late = r.env.GetMoney(), r.env.GetMoney, true
	r.env.GetMoney = function() return late and before or purse() end
	pays(w, r, cs[3], gold)
	w:advance(0.05)
	return function()
		late = false
		r:fire("PLAYER_MONEY")
		w:advance(0.3)
	end
end

for _, order in ipairs({ "recorded", "real" }) do
	local way = order ~= "recorded" and order or nil
	local function case(name, fn) test("gold on its way, " .. order .. " order: " .. name, fn) end

	case("half the fare, and the rest in the trade that was open already", function()
		local w, cs, r = landed(20000, way)
		local comes = paysCal(w, cs, r, 1)
		ok(w:openTrade(cs[1], r), "control: Anita's trade opens")
		w:advance(0.2)
		comes()
		eq(r.W.ride.paidSoFar, 10000, "control: the first half")
		pays(w, r, cs[1], 1)
		w:advance(1)
		eq(r.W.ride.paid, 20000, "the whole fare")
		eq(r.W.ride.state, "done")
		T.clean(w)
	end)

	case("the fare, and BALLER MODE's tip in the trade that was open already", function()
		local w, cs, r = landed(10000, way)
		r.W.ride.baller = true
		local comes = paysCal(w, cs, r, 1)
		ok(w:openTrade(cs[1], r), "control: Anita's trade opens")
		w:advance(0.2)
		comes()
		eq(r.W.ride.paid, 10000, "control: the fare")
		pays(w, r, cs[1], 5)
		w:advance(1)
		eq(r.W.ride.ballerPaid, true, "the tip counts")
		T.clean(w)
	end)

	case("a stranger trades next: the fare counts, and the stranger's gold does not", function()
		local w, cs, r = landed(20000, way)
		w:addBot(EVE, { spot = "Ratchet", class = "MAGE" })
		w:advance(1)
		local comes = paysCal(w, cs, r, 1)
		ok(w:openTrade(w:player(EVE), r), "control: a stranger's trade opens")
		w:advance(0.15)
		comes()
		eq(r.W.ride.paidSoFar, 10000, "the driver's crew has that gold")
		pays(w, r, w:player(EVE), 1)
		w:advance(1)
		eq(r.W.ride.paidSoFar, 10000, "the stranger's is no fare")
		eq(r.W.ride.paid, nil)
		T.clean(w)
	end)

	case("a trade without gold, and a stranger trades next: what the stranger gets is no fare", function()
		local w, cs, r = landed(10000, way)
		w:addBot(EVE, { spot = "Ratchet", class = "MAGE" })
		w:advance(1)
		ok(w:openTrade(r, cs[3]), "control: a trade with Cal")
		w:advance(0.5)
		pays(w, r, cs[3], 0)
		w:advance(0.4)
		ok(w:openTrade(w:player(EVE), r), "control: a stranger's trade opens")
		w:advance(4)
		pays(w, r, w:player(EVE), 1)
		w:advance(1)
		eq(r.W.ride.paid, nil, "nothing is paid")
		eq(r.W.ride.paidSoFar, nil)
		T.clean(w)
	end)

	case("the fare of a ride that was ended too soon, and another of the crew trades next", function()
		local w, cs, r = landed(10000, way)
		ok(r.W.EndRide(), "control: ended")
		eq(r.W.ride.unpaid, true, "control: not paid")
		w:advance(1)
		local comes = paysCal(w, cs, r, 1)
		ok(w:openTrade(cs[1], r), "control: Anita's trade opens")
		w:advance(0.15)
		comes()
		eq(r.W.ride.paid, 10000, "the late fare counts")
		eq(r.W.ride.unpaid, nil)
		T.clean(w)
	end)

	case("the next trade is shut again before the gold goes: the fare counts, and a repair later does not", function()
		local w, cs, r = landed(20000, way)
		local comes = paysCal(w, cs, r, 1)
		ok(w:openTrade(cs[1], r), "control: Anita's trade opens")
		w:advance(0.05)
		w:tradeCancel(r)
		r:fire("UI_INFO_MESSAGE", 250, "Trade cancelled.")
		w:advance(0.1)
		comes()
		eq(r.W.ride.paidSoFar, 10000, "Cal has that gold")
		r.player.money = r.player.money - 10000
		r:fire("PLAYER_MONEY")
		w:advance(1)
		eq(r.W.ride.paidSoFar, 10000, "a repair is no fare")
		eq(r.W.ride.paid, nil)
		T.clean(w)
	end)
end

test("gold on its way: a trade without gold is forgotten: a flight half a minute later and a /reload make no fare of it", function()
	local w, cs, r = landed(10000)
	ok(w:openTrade(r, cs[3]), "control: a trade with Cal")
	w:advance(0.5)
	w:tradeAccept(cs[3])
	w:tradeAccept(r) -- (the last to accept)
	ok(not r.player.trade, "control: the trade went through")
	w:advance(30)
	r.player.money = r.player.money - 10000
	r:fire("PLAYER_MONEY")
	w:advance(1)
	eq(r.W.ride.paid, nil, "control: a flight is no fare")
	r = w:reload(r)
	w:advance(2)
	ok(r.W.ride, "control: the ride is still there")
	eq(r.W.ride.paid, nil, "nor after the /reload")
	eq(r.W.ride.state ~= "done", true, "the ride still waits for its fare")
	T.clean(w)
end)

test("gold on its way: a /reload straight after paying: the fare counts", function()
	local w, cs, r = landed(10000)
	paysCal(w, cs, r, 1)
	w:advance(0.5)
	eq(r.W.ride.paid, nil, "control: Wuber has not seen it go")
	r = w:reload(r)
	w:advance(4)
	eq(r.W.ride and r.W.ride.paid, 10000, "the fare is paid")
	T.clean(w)
end)
