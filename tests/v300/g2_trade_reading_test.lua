-- 3.0.0: whose fare a trade is, when two trades follow each other, when the driver has closed or gone over to raid summons, and when the
-- purse is late. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN, EVE = P.RIDER2, P.RIDER3
local DONE, STOPPED = "Trade complete.", "Trade cancelled."

-- a driver with riders who have landed and owe 1g each; the game's trade lines come only from here (line)
local function scene(names, order)
	local w = T.newWorld({ tradeOrder = order })
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	local bots = {}
	for i, n in ipairs(names) do
		bots[i] = w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
		w:botWhisper(n, d, "summon to Ratchet pls")
		P.wait(w, 40, n .. " joins", function() return P.rowState(d, n) == "joined" end)
		P.cast(w, d, n)
		P.portal(w, d.clickers[1], d.clickers[2])
		P.wait(w, 30, n .. " lands", function() return P.rowState(d, n) == "arrived" end)
	end
	d.env.ERR_TRADE_CANCELLED = STOPPED
	local fire = d.fire
	local function line(text) fire(d, "UI_INFO_MESSAGE", 0, text) end
	d.fire = function(self, event, a, b, ...)
		if event == "UI_INFO_MESSAGE" and (b == DONE or b == STOPPED) then return end
		return fire(self, event, a, b, ...)
	end
	return w, d, DR, bots, line
end

test("v300 trade: 'complete' of the trade before is not for the one that is open now", function()
	local w, d, DR, b, line = scene({ DAN, EVE })
	ok(w:openTrade(b[1], d), "control: Dan's trade")
	w:typeTradeMoney(b[1], 1, 0, 0)
	w:tradeAccept(d) -- (first to accept: this window never sees both sides accepted)
	w:tradeAccept(b[1])
	w:advance(0.1)
	ok(w:openTrade(b[2], d), "control: Eve's trade")
	w:typeTradeMoney(b[2], 1, 0, 0)
	line(DONE)
	w:advance(1)
	eq(P.row(d, EVE).paid or 0, 0, "Eve has not accepted anything")
	w:tradeCancel(b[2])
	w:advance(4)
	eq(P.rowState(d, EVE), "arrived", "Eve still owes")
	eq(P.row(d, DAN).paid, 10000, "Dan paid")
	eq(DR.session.copper, 10000)
	T.clean(w)
end)

test("v300 trade: 'complete' said while the window is still open counts once it has closed", function()
	local w, d, DR, b, line = scene({ DAN })
	ok(w:openTrade(b[1], d))
	w:typeTradeMoney(b[1], 1, 0, 0)
	w:tradeAccept(d)
	line(DONE)
	w:advance(1)
	eq(P.row(d, DAN).paid or 0, 0, "still open")
	w:tradeAccept(b[1])
	w:advance(2)
	eq(P.row(d, DAN).paid, 10000)
	T.clean(w)
end)

test("v300 trade: an event that follows the close makes no second trade", function()
	local w, d, DR, b = scene({ DAN })
	ok(w:openTrade(b[1], d))
	w:typeTradeMoney(b[1], 1, 0, 0)
	w:tradeAccept(b[1])
	w:tradeAccept(d)
	local unitName, isPlayer = d.env.UnitName, d.env.UnitIsPlayer
	d.env.UnitName = function(u, ...) if u == "NPC" or u == "npc" then return DAN end return unitName(u, ...) end
	d.env.UnitIsPlayer = function(u, ...) if u == "NPC" or u == "npc" then return true end return isPlayer(u, ...) end
	d:fire("TRADE_UPDATE")
	d.env.UnitName, d.env.UnitIsPlayer = unitName, isPlayer
	eq(DR.trade, nil, "no trade is open")
	w:advance(3)
	eq(P.row(d, DAN).paid, 10000)
	T.clean(w)
end)

test("v300 trade: the amount was never read and the purse is late: counted all the same", function()
	local w, d, DR, b, line = scene({ DAN })
	d.env.GetTargetTradeMoney = function() return 0 end
	local purse, late = d.env.GetMoney, nil
	d.env.GetMoney = function() return late or purse() end
	ok(w:openTrade(b[1], d))
	w:typeTradeMoney(b[1], 1, 0, 0)
	w:tradeAccept(d)
	late = purse()
	w:tradeAccept(b[1])
	line(DONE)
	w:advance(0.5)
	late = nil
	w:advance(3)
	eq(P.row(d, DAN).paid, 10000)
	T.clean(w)
end)

-- Dan has landed, left and was put down as not paid; the driver has closed, or runs raid summons now
for _, how in ipairs({ "closed", "raid" }) do
	for _, wait in ipairs({ 1, 20 }) do
		test("v300 trade: landed, left, and paid " .. wait .. " s later (" .. how .. "): counted, and nothing is held against them", function()
			local w, d, DR, b = scene({ DAN })
			local key = P.key(DAN)
			DR.DriverDecides = function() return false end -- (nobody else was about who may have taken the gold)
			if how == "raid" then ok(DR.SetMode("raid")) w:advance(1) end
			w:leave(DAN)
			w:advance(wait)
			if how == "closed" then ok(DR.SetOpen(false)) w:advance(0.5) end
			if wait > 10 then ok(DR.BlockEntry(key), "control: put down as not paid") end
			ok(w:openTrade(b[1], d))
			w:typeTradeMoney(b[1], 1, 0, 0)
			w:tradeAccept(b[1])
			w:tradeAccept(d)
			w:advance(20)
			eq(DR.session.copper, 10000, "the gold is counted")
			eq(DR.BlockEntry(key), nil, "not blocked")
			eq(DR.LeftUnpaidList()[1], nil)
			eq(DR.MailRecord(DAN), nil, "nothing by mail")
			T.clean(w)
		end)
	end
end

test("v300 trade: raid summons: a raider's trade says nothing about the fare trade before it", function()
	local w, d, DR, b, line = scene({ DAN })
	local lea = w:addBot("Lea Dorn", { spot = "Ratchet", class = "WARRIOR" })
	ok(DR.SetMode("raid"))
	w:advance(1)
	ok(w:openTrade(b[1], d))
	w:typeTradeMoney(b[1], 1, 0, 0)
	w:tradeAccept(b[1])
	w:tradeCancel(b[1])
	line(STOPPED)
	w:advance(0.5)
	ok(w:openTrade(lea, d))
	eq(DR.trade, nil, "control: not read")
	w:tradeAccept(lea)
	w:tradeAccept(d)
	line(DONE)
	w:advance(3)
	eq(P.row(d, DAN).paid or 0, 0, "Dan took his gold back")
	-- and a fare that was paid stays paid when the raider's trade is stopped
	ok(w:openTrade(b[1], d))
	w:typeTradeMoney(b[1], 1, 0, 0)
	w:tradeAccept(b[1])
	w:tradeAccept(d)
	w:advance(0.2)
	ok(w:openTrade(lea, d))
	w:tradeCancel(lea)
	line(STOPPED)
	w:advance(3)
	eq(P.row(d, DAN).paid, 10000, "Dan paid")
	T.clean(w)
end)

test("v300 trade: summoned, here, and paid before this window noted the landing: the ride is paid and counted", function()
	local w, d, DR, b = scene({ DAN })
	local c = P.row(d, DAN)
	c.state, c.caster, c.wuberVer = "joined", nil, "3.0.0" -- (as after a /reload in the middle of the summon)
	local rides = DR.session.rides
	c.paid = 10000
	DR.Settle(c)
	eq(c.state, "paid")
	eq(DR.session.rides, rides + 1)
	-- not summoned yet: they are still to be summoned
	c.state, c.tries, c.paid = "joined", 0, 10000
	DR.Settle(c)
	eq(c.state, "joined")
	eq(c.prepaid, true)
	T.clean(w)
end)

test("v300 trade: the price of a Mage's food is no fare handed back", function()
	local w, d, DR, b = scene({ DAN })
	local c = P.row(d, DAN)
	c.paid = 5000
	local real = d.W.Eats.IsOrderMage
	d.W.Eats.IsOrderMage = function(k) return k == P.key(DAN) end
	local function pay()
		ok(w:openTrade(d, b[1]))
		w:typeTradeMoney(d.player, 0, 20, 0)
		w:tradeAccept(b[1])
		w:tradeAccept(d)
		w:advance(4)
	end
	d.player.money = 100000
	pay()
	eq(c.paid, 5000, "food")
	d.W.Eats.IsOrderMage = real
	pay()
	eq(c.paid, 3000, "control: gold handed back")
	T.clean(w)
end)
