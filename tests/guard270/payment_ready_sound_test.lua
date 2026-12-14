-- Guard tests for 2.6.5: Payment-ready sound once per trade.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function watchTradeSound(d)
	local hits = 0
	local orig = d.W.Sound
	d.W.Sound = function(name, ...)
		if name == "trade" then hits = hits + 1 end
		return orig(name, ...)
	end
	return function() return hits end
end

local function setupArrived(priceCopper)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, T.BOB, { spot = "Ratchet", money = 500000 })
	T.settle(w)
	T.goOnline(d, { price = priceCopper })
	w:advance(2)
	T.requestVia(r, "anita lift")
	w:advance(6)
	w:move(T.BOB, "Orgrimmar")
	local c = d.W.Drive.customers[d.W.Key(T.BOB)]
	ok(c ~= nil, "setup: Bob is in queue")
	d.W.Drive.SetState(c, "arrived")
	w:advance(1)
	return w, d, r, c
end

test("guard270: payment-ready sound plays once when a rider's trade holds at least the fare", function()
	local w, d, r = setupArrived(10000)
	local hits = watchTradeSound(d)

	-- Open trade with Bob and put the full 1g fare in
	ok(w:openTrade(r, d), "trade opened")
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	d.W.Drive.Button.Refresh()
	eq(hits(), 1, "payment-ready sound plays when trade gold meets the fare")

	-- Repeated refreshes / ticks during the same trade must not replay the sound
	d.W.Drive.Button.Refresh()
	w:advance(1)
	d.W.Drive.Button.Refresh()
	eq(hits(), 1, "payment-ready sound plays only once per trade")
	T.clean(w)
end)

test("guard270: payment-ready sound stays silent when driverSounds is off or trade gold is below the fare", function()
	local w, d, r = setupArrived(10000)
	local hits = watchTradeSound(d)

	-- Trade holds less than the 1g fare -> no sound
	ok(w:openTrade(r, d), "trade opened")
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:advance(0.2)
	d.W.Drive.Button.Refresh()
	eq(hits(), 0, "no payment-ready sound while trade gold is below the fare")

	-- Mute driverSounds, then meet the fare -> still silent
	d.W.db.driverSounds = "off"
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	d.W.Drive.Button.Refresh()
	eq(hits(), 0, "no payment-ready sound when driverSounds is off")
	T.clean(w)
end)
