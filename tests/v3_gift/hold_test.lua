-- (3.0.0) The driver's one-click gift: Undo for five seconds, in which nobody but this window knows; then the rider hears it once, and
-- nobody asks them for gold, marks them or blocks them, on either side. When it would be too late for the rider, it goes out sooner.
-- lua5.1 tests/run.lua --files=v3_gift/hold_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN, HOME = G.DAN, G.HOME

-- how often the driver's window told the rider about the gift, and what it added
local function told(s, from)
	local n, last = 0, nil
	for i = (s.from or 0) + 1, #s.w.addonLog do
		local e = s.w.addonLog[i]
		local f = T.fields(e)
		if e.prefix == "WUBER" and e.result == 0 and G.key(e.from) == G.key(from or G.LOCK) and f[1] == "S" and f[4] == "gift" then n, last = n + 1, f[5] end
	end
	return n, last ~= "" and last or nil
end
local function scene(o)
	o = o or {}
	o.guild = o.guild or false
	o.set = o.set or false
	if o.wuber == nil then o.wuber = true end
	return G.scene(o)
end
-- a gifted rider lands: they come off the list, or stay as a finished ride
local function land(s)
	s.w:move(DAN, HOME)
	s.w:advance(6)
	local c = G.row(s)
	ok(not c or c.state == "done" or s.DR.Due(c) == 0, "nothing due: " .. tostring(c and c.state))
end
local function done(s) return s.r.W.ride and s.r.W.ride.state end

test("v3 gift: one click makes the ride free here at once, and the rider hears it once when Undo is over", function()
	local s = scene()
	local c = G.join(s)
	ok(s.DR.CanGift(c), "can be given")
	ok(s.DR.GiftRide(c, true), "the click")
	eq(s.DR.Due(c), 0, "this window asks for nothing from now on")
	eq(s.DR.CanGift(c), false, "nor can it be given twice")
	s.w:advance(4)
	eq(told(s), 0, "still theirs to take back")
	eq(s.r.W.ride.gifted, nil, "nothing on the rider's screen")
	eq(s.DR.BookEntry(DAN), nil, "nothing in the book")
	s.w:advance(2)
	eq(told(s), 1, "told")
	eq(s.r.W.ride.gifted, true)
	ok(s.DR.BookEntry(DAN).gift, "the date is in the book")
	G.cast(s)
	land(s)
	s.w:advance(30)
	eq(done(s), "done", "the rider owes nothing")
	eq(G.row(s), nil, "and here it is over, without Mark as paid")
	G.free(s, "a gift")
	eq(#G.lines(s), 0, "no earnings")
	T.clean(s.w)
end)

test("v3 gift: Undo in time: no message, no date, the fare as before, and the ride is paid", function()
	local s = scene()
	local c = G.join(s)
	local due = s.DR.Due(c)
	s.DR.GiftRide(c, true)
	s.w:advance(4)
	eq(s.DR.GiftUndo(c), true)
	eq(c.gifted, nil)
	eq(s.DR.Due(c), due, "the fare")
	s.w:advance(60)
	eq(told(s), 0, "the rider never hears of it")
	eq(s.r.W.ride.gifted, nil)
	eq(s.DR.BookEntry(DAN), nil, "no date")
	ok(s.DR.CanGift(c), "and it can be given again")
	G.cast(s)
	G.land(s)
	eq(done(s), "paying", "asked for the fare")
	T.clean(s.w)
end)

test("v3 gift: Undo after they were told is refused, and the gift stands", function()
	local s = scene()
	local c = G.join(s)
	s.DR.GiftRide(c, true)
	s.w:advance(6)
	eq(s.DR.GiftUndo(c), false)
	eq(c.gifted, true)
	eq(s.DR.Due(c), 0)
	T.clean(s.w)
end)

test("v3 gift: given, taken back and given again within the seconds: one gift, told once, its own five seconds", function()
	local s = scene()
	local c = G.join(s)
	s.DR.GiftRide(c, true)
	s.w:advance(3)
	s.DR.GiftUndo(c)
	s.DR.GiftRide(c, true)
	s.w:advance(3)
	eq(told(s), 0, "the first click's time is not the second's")
	s.w:advance(3)
	eq(told(s), 1)
	T.clean(s.w)
end)

test("v3 gift: they land within the seconds: told at once, so their screen never asks for gold", function()
	local s = scene()
	local c = G.join(s)
	G.cast(s)
	s.DR.GiftRide(c, true)
	s.w:move(DAN, HOME)
	s.w:advance(3)
	eq(c.giftHeld, nil, "no longer held")
	ok(told(s) >= 1, "told")
	eq(s.DR.GiftUndo(c), false, "too late for Undo")
	s.w:advance(20)
	eq(done(s), "done")
	G.free(s, "landed within the seconds")
	T.clean(s.w)
end)

test("v3 gift: a rider who has landed already and owes: no reminder after the click, their ride is over when Undo is", function()
	local s = scene()
	local c = G.ride(s)
	s.w:advance(40) -- (the reminder is due by now)
	ok(s.DR.CanGift(c), "still to be given")
	s.DR.GiftRide(c, true)
	ok(not G.owed(s):find("pay", 1, true), "no whisper about gold is offered: " .. G.owed(s))
	eq(done(s), "paying", "nothing has reached them yet")
	s.w:advance(6)
	eq(done(s), "done", "over on the rider's side")
	s.w:advance(30)
	G.leave(s)
	G.clean(s, "gifted after landing")
	T.clean(s.w)
end)

test("v3 gift: they leave after the summon within the seconds: still a gift, told, and nobody is marked or blocked", function()
	local s = scene()
	local c = G.join(s)
	G.cast(s)
	s.DR.GiftRide(c, true)
	s.w:advance(1)
	s.w:leave(DAN)
	s.w:advance(20)
	ok(told(s) >= 1, "their Wuber heard it")
	G.clean(s, "left within the seconds")
	ok(s.DR.BookEntry(DAN).gift, "in the book")
	T.clean(s.w)
end)

test("v3 gift: their thank-you after they left makes no new row; a new request does", function()
	local s = scene({ wuber = false })
	local c = G.ride(s)
	s.DR.GiftRide(c, true)
	s.w:advance(6)
	G.leave(s, DAN, 3)
	s.w:botWhisper(DAN, s.d, "Thank you so much! o/")
	s.w:advance(2)
	eq(G.row(s), nil, "no row")
	s.w:botWhisper(DAN, s.d, "summon pls")
	s.w:advance(2)
	ok(G.row(s), "asked again: listed")
	T.clean(s.w)
end)

test("v3 gift: skipped before any summon within the seconds: there was no gift", function()
	local s = scene()
	local c = G.join(s)
	s.DR.GiftRide(c, true)
	s.w:advance(1)
	s.DR.Remove(c)
	s.w:advance(10)
	eq(told(s), 0)
	eq(s.DR.BookEntry(DAN), nil)
	T.clean(s.w)
end)

for _, when in ipairs({ "within the seconds", "after them" }) do
	test("v3 gift: the driver's /reload " .. when .. ": the gift stands and the rider's Wuber hears it", function()
		local s = scene()
		local c = G.join(s)
		s.DR.GiftRide(c, true)
		s.w:advance(when == "after them" and 6 or 1)
		s.d = s.w:reload(s.d)
		s.DR = s.d.W.Drive
		s.w:advance(12)
		c = G.row(s)
		ok(c and c.gifted, "still a gift")
		eq(c.giftHeld, nil)
		eq(s.DR.Due(c), 0)
		ok(told(s) >= 1, "told")
		eq(s.r.W.ride.gifted, true, "on the rider's side")
		ok(s.DR.BookEntry(DAN).gift, "in the book")
		G.cast(s)
		land(s)
		s.w:advance(20)
		eq(done(s), "done")
		G.free(s, "after a /reload")
		T.clean(s.w)
	end)
end

test("v3 gift: a rider without Wuber: a gift all the same, and no whisper asks for gold", function()
	for _, at in ipairs({ "before", "after" }) do
		local s = scene({ wuber = false })
		local c = at == "before" and G.join(s) or G.ride(s)
		ok(s.DR.CanGift(c), at)
		ok(s.DR.GiftRide(c, true))
		if at == "before" then
			s.w:advance(6)
			eq(s.DR.Text("greet", c):find("free", 1, true) ~= nil or s.DR.Text("greet", c):lower():find("house", 1, true) ~= nil, true, s.DR.Text("greet", c))
			G.cast(s)
			land(s)
		end
		s.w:advance(30)
		G.leave(s)
		G.clean(s, at .. " the ride")
		eq(told(s), 0, "no message to a Wuber that isn't there")
		T.clean(s.w)
	end
end)

test("v3 gift: several riders in a row, clicked one after the other: each their own five seconds, each free", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = d.W.Drive
	DR.SetOpen(true)
	w:advance(2)
	local names = { "Pat Rider", "Quinn Rider", "Rory Rider" }
	for _, name in ipairs(names) do
		w:addBot(name, { spot = "Orgrimmar", acceptsInvites = true })
		w:botWhisper(name, d, "summon pls")
		w:advance(4)
	end
	for i, name in ipairs(names) do
		ok(DR.GiftRide(DR.customers[G.key(name)], true), name)
		if i == 2 then DR.GiftUndo(DR.customers[G.key(name)]) end
		w:advance(1)
	end
	w:advance(6)
	eq(DR.Due(DR.customers["pat rider"]), 0)
	ok(DR.Due(DR.customers["quinn rider"]) > 0, "the one taken back pays")
	eq(DR.Due(DR.customers["rory rider"]), 0)
	ok(DR.BookEntry("Pat Rider").gift and DR.BookEntry("Rory Rider").gift, "both in the book")
	eq(DR.BookEntry("Quinn Rider"), nil)
	T.clean(w)
end)

test("v3 gift: a guild member who books rides free without a surprise, also with a part paid before", function()
	for _, how in ipairs({ "plain", "part" }) do
		local s = G.scene({ wuber = true })
		if how ~= "plain" then
			local real = s.DR.Changed
			-- the row as it is when they paid a part before the guild rule reaches it
			s.DR.Changed = function(...)
				local c = G.row(s)
				if c and not c.stamped then
					c.stamped = true
					c.paid = 5000
				end
				return real(...)
			end
		end
		local c = G.join(s)
		if how ~= "plain" then
			c.gifted, c.guildHouse, c.guildGift = nil, nil, nil
			c.paid = 5000
			local r = s.DR.net and s.DR.net.rides and s.DR.net.rides[c.key]
			if r then r.giftSent = nil end
			s.from = #s.w.addonLog
			ok(s.DR.GuildHouseRide(c), how .. ": the guild rule")
			s.w:advance(3)
		end
		local n, note = told(s)
		ok(n >= 1, how .. ": told")
		eq(note, "g", how .. ": as a guild ride")
		eq(s.r.W.ride.guildRide, true, how)
		eq(s.DR.BookEntry(DAN), nil, how .. ": no gift of the driver's in the book")
		T.clean(s.w)
	end
end)

---------------------------------------------------------------------------
-- The crew
---------------------------------------------------------------------------

-- Ana is the captain, whom Dan asked; Bea the second Warlock (o.mage: a friend who clicks)
local function crew(o)
	o = o or {}
	local LOCK, BEA = G.LOCK, G.BEA
	local w = H.NewWorld({})
	local function saved(me, other, role)
		return { Wuber = { chars = { [G.key(me)] = { crew = { { name = other, role = role, app = true } }, captain = me == LOCK and "" or LOCK, wizard = true, frontDoor = true, price = G.FARE } } } }
	end
	local a = w:addClient(LOCK, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(LOCK, BEA, o.mage and "helper" or "lock"), version = G.VER })
	local b = w:addClient(BEA, { spot = HOME, class = o.mage and "MAGE" or "WARLOCK", shards = 10, saved = saved(BEA, LOCK, "lock"), version = G.VER })
	local r = w:addClient(DAN, { spot = G.FAR, class = "MAGE", money = 1000000, version = G.VER })
	r.W.Char().frontDoor = true
	w:group({ LOCK, BEA })
	w:advance(15)
	a.W.Drive.SetOpen(true)
	w:advance(8)
	ok(r.W.RequestRide(G.key(LOCK)), "booked")
	w:advance(6)
	if not r.W.InGroup() and w:player(DAN).pendingInvite then r.env.AcceptGroup() w:advance(3) end
	return { w = w, d = a, a = a, b = b, r = r, DR = a.W.Drive, BD = b.W.Drive }
end
local function row(c) return c.W.Drive.customers[G.key(DAN)] end

test("v3 gift, crew: clicked in the window that does not cast: held there, then free in every window and for the rider", function()
	for _, undo in ipairs({ false, true }) do
		local s = crew()
		eq(row(s.a).state .. " " .. row(s.b).state, "joined joined", "control")
		ok(s.BD.CanGift(row(s.b)), "Bea may give it")
		ok(s.BD.GiftRide(row(s.b), true))
		s.w:advance(3)
		eq(row(s.a).gifted, nil, "Ana's window has not heard")
		if undo then s.BD.GiftUndo(row(s.b)) end
		s.w:advance(6)
		eq(row(s.a).gifted, not undo or nil, "Ana's window")
		eq(told(s) >= 1, not undo, "the rider hears it from the window they asked")
		eq(s.r.W.ride.gifted, not undo or nil)
		if not undo then
			s.DR.Do("CAST", DAN)
			s.DR.Do("END", DAN, "1")
			s.w:advance(3)
			s.w:move(DAN, HOME)
			s.w:advance(30)
			for _, c in ipairs({ s.a, s.b }) do
				eq(c.W.Drive.Due(row(c)), 0, c.player.name)
				eq(c.W.Drive.BlockEntry(G.key(DAN)), nil, c.player.name)
			end
			eq(done(s), "done")
			eq(s.w.tradeOpens or 0, 0, "no trade")
		end
		T.clean(s.w)
	end
end)

test("v3 gift, crew: a friend who only clicks the portal can't give the captain's fare away", function()
	local s = crew({ mage = true })
	local c = row(s.b)
	ok(c, "control: the friend's window lists him")
	eq(s.BD.CanGift(c), false)
	eq(s.BD.GiftRide(c, true), false)
	ok(s.DR.CanGift(row(s.a)), "the captain can")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The glow, and the date
---------------------------------------------------------------------------

test("v3 gift: it glows from the tenth ride with a fare, and a gift starts the count again", function()
	local s = scene()
	local c = G.join(s)
	local function rides(n, from)
		local l, now = s.DR.Log(), s.d.env.time()
		for i = 1, n do l.rides[#l.rides + 1] = table.concat({ now + (from or -90000) + i * 3600, 20000, DAN, HOME, "t", 20000 }, ",") end
	end
	eq(s.DR.GiftDue(c), nil, "a newcomer")
	rides(9)
	eq(s.DR.GiftDue(c), nil, "nine")
	rides(1, -50000)
	local n, before = s.DR.GiftDue(c)
	eq(n, 10)
	eq(before, false, "never had one")
	ok(s.DR.SetGifted(DAN))
	eq(s.DR.GiftDue(c), nil, "given one: from the start again")
	s.w:advance(20 * 3600)
	c.state, c.gifted = "joined", nil
	s.DR.customers[c.key] = c
	rides(12, -50000)
	n, before = s.DR.GiftDue(c)
	eq(n, 12)
	eq(before, true)
	c.gifted = true
	eq(s.DR.GiftDue(c), nil, "nothing to give, no glow")
end)

test("v3 gift: the newest date wins, also between one's own windows", function()
	local s = scene()
	local DR = s.DR
	local _, first = DR.SetGifted(DAN)
	s.w:advance(86400)
	local fine, second = DR.SetGifted(DAN)
	eq(fine, true)
	ok(second > first, "a new gift, a new date")
	eq(DR.BookEntry(DAN).gift, second)
	T.clean(s.w)
end)
