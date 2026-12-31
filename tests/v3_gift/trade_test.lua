-- (3.0.0) A gift and the trade window. The driver's Wuber opens a trade by itself 3 s after the landing, so the click on Gift often comes
-- with one open: the gift stands at once, without Undo, and this window closes the trade, so nobody pays for a present. Where a trade
-- stays open and gold comes all the same, the ride shows as paid and the driver is told. Also in a crew, where another window holds the
-- trade; and a trade with somebody else is left alone.
-- lua5.1 tests/run.lua --files=v3_gift/trade_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN, LOCK, BEA, HOME, FARE = G.DAN, G.LOCK, G.BEA, G.HOME, G.FARE
local AFTER, BEFORE = "though the ride was a gift", "paid before the gift reached them"

local function row(c) return c.W.Drive.customers[G.key(DAN)] end
-- the lines in this window's chat, from now on
local function listen(c)
	local lines, real = {}, c.W.Print
	c.W.Print = function(text, ...) lines[#lines + 1] = tostring(text) return real(text, ...) end
	return function(words)
		local n = 0
		for _, l in ipairs(lines) do if l:find(words, 1, true) then n = n + 1 end end
		return n
	end
end
-- the driver gives the ride away as every button does; what the toast says and whether it has Undo
local function give(s, c)
	local d, toast, button = s.d.W, nil, nil
	local real = d.UI.Toast
	d.UI.Toast = function(text, kind, a, b, act, ...) toast, button = text, act return real(text, kind, a, b, act, ...) end
	local done = d.Driver.GiveRide(c or row(s.d))
	d.UI.Toast = real
	return done, toast, button and button.label
end
local function scene(wuber, o)
	local s = G.scene({ wuber = wuber, guild = false, set = false, opts = o and o.opts })
	s.dan = s.w:player(DAN)
	s.line = listen(s.d)
	-- (3.0.0: a fare is told once, by its toast; the chat has a line only where no toast could come)
	local toast = s.d.W.UI.Toast
	s.fares = 0
	s.d.W.UI.Toast = function(text, ...)
		if tostring(text):find("^%+.* from Dan") then s.fares = s.fares + 1 end
		return toast(text, ...)
	end
	return s
end
-- Dan has landed, and the trade that Wuber opens is there, with his gold in it
local function landed(wuber, copper)
	local s = scene(wuber)
	s.c = G.ride(s)
	for _ = 1, 8 do if s.dan.trade then break end s.w:advance(1) end
	ok(s.dan.trade, "control: Wuber opened the trade by itself")
	eq(s.d.W.Drive.trade.key, G.key(DAN))
	s.w:tradeMoney(s.dan, copper or FARE)
	s.w:advance(0.3)
	s.purse = s.dan.money
	return s
end
-- the game does not close the window for this driver
local function stuck(c) c.env.CloseTrade = function() end end -- stub: a refused CloseTrade
local function both(s, c) s.w:tradeAccept(c or s.d) s.w:tradeAccept(s.dan) end

for _, wuber in ipairs({ true, false }) do
	local who = wuber and "with Wuber" or "without Wuber"
	for _, accepted in ipairs({ "nobody", "the rider", "the driver" }) do
		test("v3 gift, trade open: the gift stands at once and the trade is closed: rider " .. who .. ", accepted by " .. accepted, function()
			local s = landed(wuber)
			if accepted == "the rider" then s.w:tradeAccept(s.dan) elseif accepted == "the driver" then s.w:tradeAccept(s.d) end
			local done, toast, undo = give(s)
			eq(done, true, "given")
			ok(toast and toast:find("is a gift", 1, true), "the toast: " .. tostring(toast))
			eq(undo, nil, "nothing to take back")
			eq(s.c.giftHeld, nil, "it stands")
			ok(s.DR.BookEntry(DAN).gift, "in the book")
			s.w:advance(0.1)
			eq(s.dan.trade, nil, "the driver's window has closed the trade")
			both(s)
			s.w:advance(30)
			eq(s.dan.money, s.purse, "nobody paid")
			if s.r then
				eq(s.r.W.ride.gifted, true, "the rider knows")
				eq(s.r.W.ride.state, "done")
			end
			G.clean(s, "a gift")
			T.clean(s.w)
		end)
	end

	test("v3 gift, trade open: it can't be closed and the gold comes: paid, and the driver is told: rider " .. who, function()
		for _, copper in ipairs({ FARE, 10000 }) do
			local s = landed(wuber, copper)
			stuck(s.d)
			if s.r then stuck(s.r) end
			eq(give(s), true)
			both(s)
			s.w:advance(3)
			eq(s.dan.money, s.purse - copper, "control: they paid")
			eq(s.c.state, "paid", "the row says so")
			eq(s.c.paid, copper)
			eq(s.line(AFTER), 1, "one line about it")
			eq(s.line(" paid "), 0, "and no other")
			eq(s.DR.Due(s.c), 0, "nothing is short")
			s.w:advance(30)
			eq(s.line(AFTER), 1)
			G.clean(s, "paid all the same")
			T.clean(s.w)
		end
	end)
end

test("v3 gift, trade open: it can't be closed, they leave the group and accept then: the driver still gets a line", function()
	local s = landed(false)
	stuck(s.d)
	eq(give(s), true)
	s.w:leave(DAN)
	s.w:advance(1)
	ok(s.dan.trade and not row(s.d), "control: off the list, the trade still open")
	both(s)
	s.w:advance(3)
	eq(s.dan.money, s.purse - FARE, "control: they paid")
	eq(s.fares, 1, "one toast about their gold")
	eq(s.line("Dan") - s.line("Gift given"), 0, "and no line (3.0.4: but the one that said the gift was given)")
	G.clean(s, "gone")
	T.clean(s.w)
end)

test("v3 gift, trade open: in a fight it waits: closed after it", function()
	local s = landed(false)
	s.w:enterCombat(s.d)
	eq(give(s), true)
	s.w:advance(1.5)
	ok(s.dan.trade, "control: not in a fight")
	s.w:leaveCombat(s.d)
	s.w:advance(1.5)
	eq(s.dan.trade, nil, "closed")
	eq(s.dan.money, s.purse)
	T.clean(s.w)
end)

test("v3 gift, trade: the rider opens one in the second after the click: told at once, and it is closed", function()
	for _, wuber in ipairs({ true, false }) do
		local s = scene(wuber, { opts = { autoTrade = false } })
		local c = G.ride(s)
		local _, _, undo = give(s)
		eq(undo, "Undo", "control: no trade yet, so there is Undo")
		s.w:advance(0.4)
		s.w:openTrade(s.dan, s.d.player)
		eq(c.giftHeld, nil, "it stands")
		s.w:advance(0.2)
		eq(s.dan.trade, nil, "closed")
		eq(s.d.W.Drive.trade, nil)
		s.w:advance(6)
		if s.r then eq(s.r.W.ride.gifted, true) end
		-- they come back to tip: that trade is theirs
		s.w:openTrade(s.dan, s.d.player)
		s.w:advance(8)
		ok(s.dan.trade, "a later trade stays open")
		s.w:tradeMoney(s.dan, 5000)
		both(s)
		s.w:advance(3)
		eq(s.fares, 1, "and the driver sees what they gave")
		eq(s.line("gave you"), s.line(AFTER), "the chat only adds that the ride was a gift")
		G.clean(s, "a tip")
		T.clean(s.w)
	end
end)

test("v3 gift, trade: another player's trade is open: it is not touched, and Undo is there", function()
	local s = scene(true, { opts = { autoTrade = false } })
	local c = G.ride(s)
	s.w:addBot(G.EVE, { spot = HOME, class = "MAGE", money = 1000000 })
	local eve = s.w:player(G.EVE)
	s.w:openTrade(eve, s.d.player)
	s.w:tradeMoney(eve, 20000)
	local _, _, undo = give(s)
	eq(undo, "Undo")
	s.w:advance(3)
	ok(c.giftHeld, "held")
	ok(eve.trade, "their trade is open")
	s.w:advance(4)
	eq(c.giftHeld, nil, "the gift stands")
	ok(eve.trade, "and their trade is still open")
	s.w:tradeAccept(s.d)
	s.w:tradeAccept(eve)
	s.w:advance(2)
	eq(eve.money, 980000, "it went through")
	eq(s.line(AFTER), 0)
	T.clean(s.w)
end)

test("v3 gift, trade: both have accepted: it is paid, not a gift, and the rider hears of none", function()
	local s = landed(true)
	both(s)
	eq(s.dan.trade, nil, "control: it went through")
	eq(s.DR.CanGift(s.c), false, "their gold is on its way")
	eq(give(s), false, "so nothing is given")
	s.w:advance(3)
	eq(s.c.state, "paid")
	eq(s.c.gifted, nil)
	eq(s.fares, 1, "the usual toast")
	eq(s.line(" paid "), 0, "said once")
	eq(s.r.W.ride.gifted, nil)
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The crew: Dan booked with Ana, Bea casts, so Bea's window has the trade; Ana gives the ride away
---------------------------------------------------------------------------

local function crew(wuber)
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [G.key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == LOCK and "" or LOCK, wizard = true, frontDoor = true, price = FARE } } } }
	end
	local a = w:addClient(LOCK, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(LOCK, BEA), version = G.VER })
	local b = w:addClient(BEA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(BEA, LOCK), version = G.VER })
	local r
	if wuber then
		r = w:addClient(DAN, { spot = G.FAR, class = "MAGE", money = 1000000, version = G.VER })
		r.W.Char().frontDoor = true
	else
		w:addBot(DAN, { spot = G.FAR, class = "MAGE", acceptsInvites = true, money = 1000000 })
	end
	w:group({ LOCK, BEA })
	w:advance(15)
	a.W.Drive.SetOpen(true)
	w:advance(8)
	if r then
		ok(r.W.RequestRide(G.key(LOCK)), "booked")
		w:advance(6)
		if not r.W.InGroup() and w:player(DAN).pendingInvite then r.env.AcceptGroup() w:advance(3) end
	else
		w:botWhisper(DAN, a, "summon pls")
		w:advance(8)
	end
	b.W.Drive.Do("CAST", DAN)
	b.W.Drive.Do("END", DAN, "1")
	w:advance(3)
	w:move(DAN, HOME)
	local s = { w = w, d = a, a = a, b = b, r = r, DR = a.W.Drive, dan = w:player(DAN), line = listen(a), bline = listen(b) }
	for _ = 1, 14 do if s.dan.trade then break end w:advance(1) end
	ok(s.dan.trade and b.player.trade == s.dan.trade, "control: Bea's window has the trade")
	eq(row(a).state .. " " .. row(b).state, "arrived arrived", "control")
	w:tradeMoney(s.dan, FARE)
	s.purse = s.dan.money
	return s
end

for _, wuber in ipairs({ true, false }) do
	local who = wuber and "with Wuber" or "without Wuber"
	test("v3 gift, crew trade: the gift reaches the window that has the trade, and it closes it: rider " .. who, function()
		local s = crew(wuber)
		if s.r then stuck(s.r) end -- (their own Wuber would close it too)
		eq(give(s), true)
		s.w:advance(3)
		ok(s.dan.trade, "control: Bea's window has not heard yet")
		s.w:advance(4)
		eq(row(s.b).gifted, true, "Bea's window knows")
		eq(s.dan.trade, nil, "and has closed the trade")
		eq(s.dan.money, s.purse)
		eq(s.line(AFTER) + s.line(BEFORE) + s.bline(AFTER), 0)
		T.clean(s.w)
	end)

	test("v3 gift, crew trade: they pay while the gift is held: paid in both windows, no gift, and the one who gave it is told: rider " .. who, function()
		local s = crew(wuber)
		eq(give(s), true)
		s.w:advance(1)
		both(s, s.b)
		s.w:advance(4)
		eq(s.dan.money, s.purse - FARE, "control: paid")
		eq(row(s.a).state .. " " .. row(s.b).state, "paid paid")
		eq(row(s.a).gifted, nil, "no gift")
		eq(s.line(BEFORE), 1, "Ana is told")
		eq(s.line(AFTER) + s.bline(AFTER), 0)
		s.w:advance(10)
		if s.r then eq(s.r.W.ride.gifted, nil, "the rider never hears of one") end
		local rec = s.DR.BookEntry(DAN)
		eq(rec and rec.gift, nil, "nor does the book")
		T.clean(s.w)
	end)

	test("v3 gift, crew trade: it can't be closed and they pay after the gift: paid, and both windows say so: rider " .. who, function()
		local s = crew(wuber)
		stuck(s.b)
		if s.r then stuck(s.r) end
		eq(give(s), true)
		s.w:advance(7)
		ok(s.dan.trade and row(s.b).gifted, "control: known, and still open")
		both(s, s.b)
		s.w:advance(4)
		eq(row(s.a).state .. " " .. row(s.b).state, "paid paid")
		eq(s.line(AFTER), 1, "Ana, who gave it")
		eq(s.bline(AFTER), 1, "Bea, who has the gold")
		T.clean(s.w)
	end)
end

test("v3 gift, crew trade: they pay a part while the gift is held: the rest is the gift, and nobody asks for it", function()
	local s = crew(true)
	s.w:tradeMoney(s.dan, 10000)
	eq(give(s), true)
	s.w:advance(1)
	both(s, s.b)
	s.w:advance(4)
	eq(row(s.a).paid, 10000)
	eq(s.DR.Due(row(s.a)), 0)
	eq(s.b.W.Drive.Due(row(s.b)), 0, "nor in Bea's window")
	eq(s.line(AFTER), 1)
	s.w:advance(10)
	eq(s.r.W.ride.gifted, true, "the rider owes nothing")
	T.clean(s.w)
end)
