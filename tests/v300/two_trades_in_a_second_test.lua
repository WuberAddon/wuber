-- 3.0.0: two trades end within a second. Each rider's fare is their own: a trade with no gold in it is not paid by the gold of the next.
-- And a trade whose gold was never read still counts by what the purse gained, also when the next trade is already open.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN, EVE = P.RIDER2, P.RIDER3

-- a driver with two riders who have landed and owe the fare
local function two(order)
	local w = T.newWorld({ tradeOrder = order })
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	d.W.Drive.SetOpt("autoTrade", false)
	local out = {}
	for i, n in ipairs({ DAN, EVE }) do
		out[i] = w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
		w:botWhisper(n, d, "summon to Ratchet pls")
		P.wait(w, 40, n .. " joins", function() return P.rowState(d, n) == "joined" end)
		P.cast(w, d, n)
		P.portal(w, d.clickers[1], d.clickers[2])
		P.wait(w, 30, n .. " lands", function() return P.rowState(d, n) == "arrived" end)
	end
	return w, d, out[1], out[2]
end

for _, order in ipairs({ "recorded", "real", "closeMoneyLine" }) do
	test("v300 two trades in a second, " .. order .. " order: the gold of the second is not the first rider's fare", function()
		local w, d, dan, eve = two(order ~= "recorded" and order or nil)
		ok(w:openTrade(dan, d), "control: a trade with Dan")
		w:advance(0.5)
		w:tradeAccept(dan)
		w:tradeAccept(d)
		w:advance(0.35)
		ok(w:openTrade(eve, d), "control: a trade with Eve")
		w:typeTradeMoney(eve, 1, 0, 0)
		w:tradeAccept(eve)
		w:advance(0.05)
		w:tradeAccept(d)
		w:advance(4)
		eq(P.row(d, DAN).paid or 0, 0, "Dan gave nothing")
		eq(P.rowState(d, DAN), "arrived", "Dan still has the fare to pay")
		eq(P.row(d, EVE).paid, 10000, "Eve paid")
		eq(d.W.Drive.Stats().copper, 10000, "one fare")
		T.clean(w)
	end)
end

test("v300 two trades in a second: gold never read in the first counts for its rider while the next trade is open", function()
	local w, d, dan, eve = two("real")
	ok(w:openTrade(dan, d), "control: a trade with Dan")
	w:advance(0.5)
	local real = d.env.GetTargetTradeMoney
	d.env.GetTargetTradeMoney = function() return 0 end
	w:typeTradeMoney(dan, 1, 0, 0)
	w:tradeAccept(dan)
	w:tradeAccept(d)
	w:advance(0.1)
	d.env.GetTargetTradeMoney = real
	ok(w:openTrade(eve, d), "control: a trade with Eve")
	w:advance(3)
	eq(P.row(d, DAN).paid, 10000, "Dan paid")
	eq(P.row(d, EVE).paid or 0, 0, "Eve has not paid yet")
	T.clean(w)
end)
