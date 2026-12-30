-- Tests of Drive.Trade after a /reload (03r, D1: an already-open trade is picked up on its first event).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local RIDER_KEY = (TESTCHAR:lower():gsub("[%s%-]+", " "))

local function setupArrivedTrade()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 200000 })
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested")
	w:advance(1)
	ok(d.W.AcceptRequest(ride.id, 5), "driver accepted")
	w:advance(1)
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then
		r.env.AcceptGroup()
		w:advance(1)
	end
	w:move(TESTCHAR, "Orgrimmar")
	d.W.Drive.Do("ARRIVED", TESTCHAR)
	w:advance(1)
	ok(w:openTrade(r, d), "trade opened between rider and driver")
	w:advance(0.5)
	ok(d.W.Drive.trade ~= nil, "control: driver has DR.trade before reload")
	return w, d, r
end

test("drive.trade: arrived, driver /reload with trade open picks up trade and counts fare once", function()
	local w, d, r = setupArrivedTrade()
	local d2 = w:reload(d)
	w:advance(1)
	local DR = d2.W.Drive
	eq(DR.trade, nil, "control: DR.trade is nil right after reload before any trade event")
	local paidEvents = 0
	d2.W.Listen("DRIVE_PAID", function() paidEvents = paidEvents + 1 end)

	w:typeTradeMoney(r.player, 5, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d2.player)
	w:advance(2)

	eq(paidEvents, 1, "driver recorded exactly one DRIVE_PAID")
	eq(DR.Stats().copper, 50000, "driver earnings log has 5g (50000c) from the rider")
	local c = DR.customers[RIDER_KEY]
	eq(c and c.state, "paid", "rider row shows paid on the driver's list")
	T.clean(w)
end)

test("drive.trade: D1 never records a vendor as NPC or a trade during a raid", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	local DR = d.W.Drive

	-- Vendor or non-trade NPC: UnitName("NPC") returns a name and UnitIsPlayer("NPC") is false
	local origUnitName, origUnitIsPlayer = d.env.UnitName, d.env.UnitIsPlayer
	d.env.UnitName = function(u)
		if u == "NPC" then return "Innkeeper Gryshka" end
		return origUnitName(u)
	end
	d.env.UnitIsPlayer = function(u)
		if u == "NPC" then return false end
		return origUnitIsPlayer(u)
	end
	d:fire("TRADE_MONEY_CHANGED")
	d:fire("TRADE_ACCEPT_UPDATE", 0, 0)
	eq(DR.trade, nil, "vendor NPC on trade event never creates DR.trade")
	d.env.UnitName = function(u)
		if u == "NPC" then return nil end
		return origUnitName(u)
	end
	d:fire("TRADE_MONEY_CHANGED")
	eq(DR.trade, nil, "missing NPC name on trade event never creates DR.trade")
	d.env.UnitName, d.env.UnitIsPlayer = origUnitName, origUnitIsPlayer

	-- In a raid run, trade events record nothing (raidMode() == true)
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar", money = 200000 })
	T.settle(w)
	DR.Mode = function() return "raid" end
	ok(w:openTrade(r, d), "trade opened in raid mode")
	w:advance(0.5)
	eq(DR.trade, nil, "in raid mode TRADE_SHOW records no trade")
	w:typeTradeMoney(r.player, 5, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d.player)
	w:advance(2)
	eq(DR.trade, nil, "in raid mode trade events never record a trade")
	eq(DR.Stats().copper, 0, "in raid mode no fare is recorded")
	T.clean(w)
end)

test("drive.trade: rider enters gold and accepts before driver /reload, driver accepts last on real client", function()
	local w, d, r = setupArrivedTrade()
	w.tradeOrder = "real"
	w:typeTradeMoney(r.player, 5, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)

	local d2 = w:reload(d)
	w:advance(1)
	local DR = d2.W.Drive
	eq(DR.trade, nil, "control: DR.trade is nil right after reload before any trade event")
	local paidEvents = 0
	d2.W.Listen("DRIVE_PAID", function() paidEvents = paidEvents + 1 end)

	w:tradeAccept(d2.player)
	w:advance(2)

	eq(paidEvents, 1, "driver recorded exactly one DRIVE_PAID when accepting last after reload")
	eq(DR.Stats().copper, 50000, "driver earnings log has 5g (50000c) from the rider")
	local c = DR.customers[RIDER_KEY]
	eq(c and c.state, "paid", "rider row shows paid on the driver's list")
	T.clean(w)
end)

test("drive.trade: the rider accepted before the driver's /reload and no event follows: the trade is found, the fare counts once", function()
	local w, d, r = setupArrivedTrade()
	w:typeTradeMoney(r.player, 5, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	local d2 = w:reload(d)
	local DR = d2.W.Drive
	local paidEvents = 0
	d2.W.Listen("DRIVE_PAID", function() paidEvents = paidEvents + 1 end)
	w:advance(3)
	local t = DR.trade
	ok(t ~= nil, "the open trade is found without an event")
	eq(t.key .. "|" .. t.money .. "|" .. t.mine .. "|" .. t.theirs .. "|" .. tostring(t.ready), RIDER_KEY .. "|50000|0|1|true", "with its rider, the gold in it and who has accepted")
	w:advance(20)
	eq(d2.player.trade ~= nil and paidEvents, 0, "nothing accepts it or counts it by itself")
	w:tradeAccept(d2.player)
	w:advance(3)
	eq(paidEvents, 1, "one payment")
	eq(DR.Stats().copper, 50000, "of the gold that was in the trade")
	eq(DR.trade, nil, "and no trade is left open")
	T.clean(w)
end)

test("drive.trade: a trade the server closed during the driver's /reload is not found again, nor is anybody else's window", function()
	for _, case in ipairs({ "closed", "vendor", "stranger" }) do
		local w, d, r = setupArrivedTrade()
		w:typeTradeMoney(r.player, 5, 0, 0)
		w:tradeAccept(r.player)
		w:advance(0.3)
		if case == "closed" then
			d.W.On("PLAYER_LOGOUT", function() d.player.trade, r.player.trade = nil, nil end) -- (saved as open; the close is never heard)
		end
		local d2 = w:reload(d)
		local name, isPlayer = d2.env.UnitName, d2.env.UnitIsPlayer
		if case == "vendor" then d2.env.UnitIsPlayer = function(u) if u == "NPC" then return false end return isPlayer(u) end end
		if case == "stranger" then d2.env.UnitName = function(u) if u == "NPC" then return "Somebody" end return name(u) end end
		if case == "closed" then
			eq(d2.player.trade, nil, "control: the trade is gone")
			d2.env.UnitName = function(u) if u == "NPC" then return TESTCHAR end return name(u) end
			d2.env.UnitIsPlayer = function(u) if u == "NPC" then return true end return isPlayer(u) end
			d2.W.Drive.opts().autoTrade = false
		end
		w:advance(15)
		eq(d2.W.Drive.trade, nil, case .. ": no trade is noted")
		eq(d2.W.Drive.Stats().copper, 0, case .. ": and no fare")
		T.clean(w)
	end
end)

test("drive.trade: late pick-up preserves pre-reload accept state and TRADE_CLOSED prefers savedTrade over NPC", function()
	-- 1. Driver accepts first before reload, rider enters gold after reload -> openTradeRecord(true) keeps mine == 1
	local w, d, r = setupArrivedTrade()
	w:tradeAccept(d.player)
	w:advance(0.3)
	eq(d.W.Drive.trade.mine, 1, "control: driver accept recorded before reload")
	local d2 = w:reload(d)
	w:advance(1)
	eq(d2.W.Drive.trade, nil, "control: DR.trade is nil right after reload")
	w:typeTradeMoney(r.player, 5, 0, 0)
	ok(d2.W.Drive.trade ~= nil, "DR.trade picked up on money change")
	eq(d2.W.Drive.trade.mine, 1, "pre-reload mine=1 preserved on late pick-up")
	T.clean(w)

	-- 2. TRADE_CLOSED with UnitName("NPC") still resolving uses savedTrade instead of post-trade openTradeRecord(true)
	local w2, d3, r2 = setupArrivedTrade()
	w2.tradeOrder = "real"
	w2:typeTradeMoney(r2.player, 5, 0, 0)
	w2:tradeAccept(r2.player)
	w2:advance(0.3)
	local d4 = w2:reload(d3)
	w2:advance(1)
	local origUnitName, origUnitIsPlayer = d4.env.UnitName, d4.env.UnitIsPlayer
	d4.env.UnitName = function(u)
		if u == "NPC" then return TESTCHAR end
		return origUnitName(u)
	end
	d4.env.UnitIsPlayer = function(u)
		if u == "NPC" then return true end
		return origUnitIsPlayer(u)
	end
	w2:tradeAccept(d4.player)
	w2:advance(2)
	d4.env.UnitName, d4.env.UnitIsPlayer = origUnitName, origUnitIsPlayer
	eq(d4.W.Drive.Stats().copper, 50000, "TRADE_CLOSED used savedTrade pre-reload money even when NPC still resolved")
	T.clean(w2)
end)

test("drive.trade: duplicate TRADE_CLOSED at same timestamp does not overwrite DR.lastTrade", function()
	local w, d, r = setupArrivedTrade()
	w:typeTradeMoney(r.player, 5, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)

	local d2 = w:reload(d)
	w:advance(1)
	local DR = d2.W.Drive
	eq(DR.trade, nil, "control: DR.trade is nil right after reload")

	local origUnitName, origUnitIsPlayer = d2.env.UnitName, d2.env.UnitIsPlayer
	local origGetTargetTradeMoney = d2.env.GetTargetTradeMoney
	d2.env.UnitName = function(u)
		if u == "NPC" then return TESTCHAR end
		return origUnitName(u)
	end
	d2.env.UnitIsPlayer = function(u)
		if u == "NPC" then return true end
		return origUnitIsPlayer(u)
	end
	d2.env.GetTargetTradeMoney = function() return 0 end

	-- Real client fires TRADE_CLOSED twice at the same millisecond for completed trades
	d2:fire("TRADE_CLOSED")
	d2:fire("TRADE_CLOSED")
	d2.env.UnitName, d2.env.UnitIsPlayer = origUnitName, origUnitIsPlayer
	d2.env.GetTargetTradeMoney = origGetTargetTradeMoney

	ok(DR.lastTrade ~= nil, "DR.lastTrade is set after TRADE_CLOSED")
	eq(DR.lastTrade and DR.lastTrade.money, 50000, "duplicate TRADE_CLOSED did not overwrite DR.lastTrade with zeroed record")

	d2:fire("UI_INFO_MESSAGE", 0, d2.env.ERR_TRADE_COMPLETE)
	w:advance(0.5)
	eq(DR.Stats().copper, 50000, "UI_INFO_MESSAGE after duplicate TRADE_CLOSED still counts pre-reload 5g")
	T.clean(w)
end)

test("#792 gifted summon before arrival skips trade, reminder, and nonpayment; future ride still billed", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 200000 })
	T.settle(w)
	T.goOnline(d)
	local DR = d.W.Drive
	DR.opts().autoTrade = true
	DR.opts().remindPay = true

	-- Control: non-gifted arrived rider triggers InitiateTrade
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested")
	w:advance(1)
	ok(d.W.AcceptRequest(ride.id, 5), "driver accepted")
	w:advance(1)
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then
		r.env.AcceptGroup()
		w:advance(1)
	end
	local c = DR.customers[RIDER_KEY]
	ok(c ~= nil, "rider record exists")
	c.tries = 1
	c.price = 50000
	c.paid = 0
	c.caster = d.W.myKey
	DR.SetState(c, "summoning")

	local tradesOpened = 0
	local origInitiate = d.env.InitiateTrade
	local origCID = d.env.CheckInteractDistance
	d.env.InitiateTrade = function() tradesOpened = tradesOpened + 1 end
	d.env.CheckInteractDistance = function(_, dist)
		if dist == 2 then return true end
		return origCID and origCID(_, dist) or false
	end

	-- Positive control: without gifted flag, arrival triggers trade
	c.arrivedAt = d.W.Now() - 30
	DR.SetState(c, "arrived")
	DR.PumpTrade()
	eq(tradesOpened, 1, "control: non-gifted arrived rider triggers InitiateTrade")

	-- Reset trade tries and mark gifted while summoning before arrival
	c.tradeTries = 0
	c.tradeAt = nil
	tradesOpened = 0
	DR.SetState(c, "summoning")
	ok(DR.GiftRide(c, true) == true, "the driver gives the ride")
	eq(c.gifted, true, "current ride is marked gifted")
	eq(DR.Due(c), 0, "due is 0 for a gifted summon")

	-- Arrive: trade must NOT open
	c.arrivedAt = d.W.Now() - 30
	DR.SetState(c, "arrived")
	DR.PumpTrade()
	eq(tradesOpened, 0, "gifted summon does not auto-open trade on arrival")

	-- The row and its tooltip say they were gifted, never that they owe or pay
	local what, right = d.W.Driver.Describe(c)
	eq(what, "Gifted", "row words")
	eq(right, "", "no amount beside them")
	c.payeeBlind = true
	what, right = d.W.Driver.Describe(c)
	eq(what .. "|" .. right, "Gifted|", "no 'paid? ask' for a gift either")
	local tip = d.W.Driver.RowTip(c)
	ok(not tip:find("Pays ", 1, true) and not tip:find("they paid", 1, true), "tooltip asks for no gold: " .. tip)
	c.payeeBlind = nil

	-- A gifted rider who has landed is finished: the driver is not held busy
	eq(DR.Busy(), false, "gifted arrived rider does not keep the driver busy")
	c.gifted = nil
	eq(DR.Busy(), true, "control: an unpaid arrived rider does")
	c.gifted = true

	-- No pay or "short" whisper is owed
	c.short, c.shortTold = true, nil
	c.wantsPrice, c.priceTold, c.reminded = true, nil, nil
	for _, e in ipairs(DR.Pending()) do
		ok(e.c ~= c or (e.kind ~= "pay" and e.kind ~= "short"), "no " .. tostring(e.kind) .. " whisper for a gift")
	end
	c.short, c.wantsPrice = nil, nil

	-- Nonpayment: the gifted rider really leaves the party; nothing is owed and nobody is reported
	local nonPayerCalls = 0
	local origNonPayer = DR.NonPayer
	DR.NonPayer = function() nonPayerCalls = nonPayerCalls + 1 end
	w:leave(TESTCHAR)
	w:advance(5)
	eq(DR.customers[RIDER_KEY], nil, "control: the rider left and left(c) took them off the list")
	eq(DR.owing[RIDER_KEY], nil, "gifted rider is not added to DR.owing")
	eq(nonPayerCalls, 0, "gifted rider never triggers DR.NonPayer")
	DR.NonPayer = origNonPayer

	-- Future ride: ResetRide clears c.gifted and restores normal billing
	DR.ResetRide(c)
	eq(c.gifted, nil, "ResetRide clears c.gifted for the next ride")
	ok(DR.Due(c) > 0, "future ride for previously gifted customer is still billed")

	d.env.InitiateTrade = origInitiate
	d.env.CheckInteractDistance = origCID
	T.clean(w)
end)
