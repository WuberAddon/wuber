-- 3.0.0: the game says "trade closed" twice, and the second may come a frame after the first, while it still names the partner. The trade
-- with the rider's gold stays the last one, so the "Trade complete" line after it counts the fare.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

for _, later in ipairs({ 0, 0.02, 0.2 }) do
	test("v300 closed said twice, " .. later .. " s apart: the fare is counted once", function()
		local w = T.newWorld({ tradeOrder = "closeMoneyLine" })
		local d = P.driver(w)
		T.settle(w)
		P.open(w, d)
		d.W.Drive.SetOpt("autoTrade", false)
		local dan = w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
		w:botWhisper(DAN, d, "summon to Ratchet pls")
		P.wait(w, 40, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
		P.cast(w, d, DAN)
		P.portal(w, d.clickers[1], d.clickers[2])
		P.wait(w, 30, "Dan lands", function() return P.rowState(d, DAN) == "arrived" end)
		ok(w:openTrade(dan, d), "control: the trade is open")
		w:typeTradeMoney(dan, 1, 0, 0)
		w:tradeAccept(d)
		w:advance(0.3)
		-- the game still names the partner until the second "closed"
		local unitName, isPlayer = d.env.UnitName, d.env.UnitIsPlayer
		d.env.UnitName = function(u, ...) if u == "NPC" or u == "npc" then return DAN end return unitName(u, ...) end
		d.env.UnitIsPlayer = function(u, ...) if u == "NPC" or u == "npc" then return true end return isPlayer(u, ...) end
		w:tradeAccept(dan)
		if later > 0 then w:advance(later) end
		d:fire("TRADE_CLOSED")
		d.env.UnitName, d.env.UnitIsPlayer = unitName, isPlayer
		eq(d.W.Drive.lastTrade.money, 10000, "the last trade is the one with the gold")
		w:advance(4)
		eq(P.row(d, DAN).paid, 10000, "Dan paid")
		eq(d.W.Drive.Stats().copper, 10000, "one fare")
		T.clean(w)
	end)
end
