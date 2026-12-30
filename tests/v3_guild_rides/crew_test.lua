-- (3.0.0) "Guild rides on the house" in a crew: the captain's setting counts and the captain's guild, in every window. Ana is the captain,
-- Bea the second Warlock, who casts and is the one to decide about a rider who leaves without paying. Bea's window can't know that a rider
-- is in Ana's guild: Ana's says so, also when it learns it only after the rider has left. An older Bea does not hear that.
-- Only a booking is free; for a guild member who whispered every window has the row with Block, and no window blocks by itself.
-- lua5.1 tests/run.lua --files=v3_guild_rides/crew_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local DAN, LOCK, BEA, HOME = G.DAN, G.LOCK, G.BEA, G.HOME

-- o.ticks: whose setting is on (default Ana's); o.guild: Bea's guild (default none); o.dir: Bea's Wuber; o.own: the two are one player's
-- windows; o.roster "late": Ana's game names nobody yet; o.lead: Bea leads the group
local function crew(o)
	o = o or {}
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [G.key(me)] = { crew = { { name = other, role = "lock", app = true } }, bookOwn = o.own and { [G.key(other)] = true } or nil,
			captain = me == LOCK and "" or LOCK, wizard = true, frontDoor = true, price = G.FARE } } } }
	end
	local a = w:addClient(LOCK, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(LOCK, BEA), version = G.VER })
	local b = w:addClient(BEA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(BEA, LOCK), addonDirs = o.dir and { Wuber = o.dir } or nil, version = not o.dir and G.VER or nil })
	local r
	if o.whisper then
		w:addBot(DAN, { spot = G.FAR, class = "MAGE", acceptsInvites = true, money = 1000000 })
	else
		r = w:addClient(DAN, { spot = G.FAR, class = "MAGE", money = 1000000, version = G.VER })
		r.W.Char().frontDoor = true
	end
	w:player(LOCK).guild, w:player(BEA).guild, w:player(DAN).guild = G.OURS, o.guild, o.dan == nil and G.OURS or o.dan or nil
	w:group(o.lead and { BEA, LOCK } or { LOCK, BEA })
	w:advance(15)
	local s = { w = w, d = a, a = a, b = b, r = r, DR = a.W.Drive, BD = b.W.Drive }
	if o.roster == "late" then G.roster(s, a) end
	a.W.Drive.SetOpen(true)
	w:advance(4)
	;(o.ticks == BEA and b or a).W.Drive.SetOpt("guildHouse", true)
	w:advance(2)
	return s
end

-- Dan books with Ana in Wuber (o.whisper: he whispers her)
local function comes(s)
	if s.r then
		s.w:advance(6)
		ok(s.r.W.RequestRide(G.key(LOCK)), "booked")
	else
		s.w:botWhisper(DAN, s.a, "summon pls")
	end
	s.w:advance(6)
	if s.r and not s.r.W.InGroup() and s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
end
-- he comes, Bea casts, he lands
local function ride(s)
	comes(s)
	for _, c in ipairs({ s.a, s.b }) do
		local row = c.W.Drive.customers[G.key(DAN)]
		eq(row and row.state, "joined", "control: in " .. c.player.name .. "'s list")
	end
	s.BD.Do("CAST", DAN)
	s.BD.Do("END", DAN, "1")
	s.w:advance(3)
	s.w:move(DAN, HOME)
	s.w:advance(6)
end
local function due(c) return c.W.Drive.Due(c.W.Drive.customers[G.key(DAN)]) end

test("v3 guild rides, crew: the captain's setting and guild count: free in both windows, whoever casts, and in no guild of Bea's", function()
	for _, guild in ipairs({ false, G.OTHER, G.OURS }) do
		local s = crew({ guild = guild or nil })
		ride(s)
		eq(due(s.a), 0, "Ana's window")
		eq(due(s.b), 0, "Bea's window")
		eq(s.w.tradeOpens or 0, 0, "nobody opens a trade")
		s.w:advance(30)
		G.leave(s, DAN, 20)
		eq(s.DR.BlockEntry(G.key(DAN)), nil, "not blocked in Ana's")
		eq(s.BD.BlockEntry(G.key(DAN)), nil, "nor in Bea's")
		T.clean(s.w)
	end
end)

test("v3 guild rides, crew: Bea's own setting and guild promise nobody anything, also while her window is the one riders ask", function()
	local s = crew({ ticks = BEA, guild = G.OURS, lead = true })
	eq(s.BD.IsLeader(), true, "control: Bea leads")
	ok(s.BD.NetDriver(), "control: riders ask her window")
	eq(s.BD.NetBeacon().guildHouse, nil, "the driver list does not say that guild rides are on the house")
	eq(s.BD.GuildHouseLabel(DAN), nil, "nor does her own screen")
	eq(s.BD.FareFor(DAN, HOME), G.FARE, "and a guild member is told the fare")
	eq(s.BD.GuildHouseHint({ name = DAN, key = G.key(DAN), state = "lead", mate = true }), nil, "and no hint")
	T.clean(s.w)
	s = crew({ ticks = LOCK })
	eq(s.DR.NetBeacon().guildHouse, true, "the captain's does say it")
	eq(s.DR.GuildHouseLabel(DAN), "Guildie: on the house", "a request of his would be free")
	eq(s.DR.FareFor(DAN, HOME), G.FARE, "who asks in a chat is told the fare all the same")
	T.clean(s.w)
end)

for _, own in ipairs({ true, false }) do
	local who = own and "one player's two windows" or "two players"
	test("v3 guild rides, crew (" .. who .. "): Ana's game names the rider only after they have left: Bea's window does not block them", function()
		local s = crew({ roster = "late", own = own })
		ride(s)
		eq(due(s.b), G.FARE, "control: nobody knows it yet")
		G.leave(s, DAN, 2)
		ok(s.BD.owing[G.key(DAN)], "control: Bea's window will decide")
		s.load()
		s.w:advance(30)
		for _, c in ipairs({ s.a, s.b }) do
			local DR, name = c.W.Drive, c.player.name
			eq(DR.BlockEntry(G.key(DAN)), nil, name .. ": not blocked")
			eq(#DR.LeftUnpaidList(), 0, name .. ": no row to decide on")
			eq(DR.MailRecord(DAN), nil, name .. ": not among those who owe")
		end
		T.clean(s.w)
	end)
	test("v3 guild rides, crew (" .. who .. "): Bea's window has decided by then: a row, no block, and the row goes in both", function()
		local s = crew({ roster = "late", own = own })
		ride(s)
		G.leave(s, DAN, 20)
		eq(s.BD.BlockEntry(G.key(DAN)), nil, "Ana's game can't say yet who is in the guild: Bea's window blocks nobody")
		eq(#s.BD.LeftUnpaidList(), 1, "control: it has the row with Block")
		s.load()
		s.w:advance(3)
		eq(s.BD.BlockEntry(G.key(DAN)), nil, "Bea's")
		eq(s.DR.BlockEntry(G.key(DAN)), nil, "Ana's")
		eq(#s.DR.LeftUnpaidList(), 0, "no row to decide on")
		eq(#s.BD.LeftUnpaidList(), 0, "nor in Bea's")
		T.clean(s.w)
	end)
	for _, roster in ipairs({ "loaded", "late" }) do
		test("v3 guild rides, crew (" .. who .. "): a guild member who whispered leaves without paying, the list is " .. roster .. ": a row in both windows, no block by itself, and Bea's click blocks", function()
			local s = crew({ own = own, whisper = true, roster = roster })
			ride(s)
			eq(due(s.a), G.FARE, "the fare, in Ana's window")
			eq(due(s.b), G.FARE, "and in Bea's")
			eq(s.DR.GuildHouseHint(s.DR.customers[G.key(DAN)]), roster == "loaded" and "Guildie: free with Wuber" or nil, "Ana's row")
			G.leave(s, DAN, 11)
			eq(s.BD.BlockEntry(G.key(DAN)), nil, "Bea's window does not block")
			eq(#s.BD.LeftUnpaidList(), 1, "it has the row")
			ok(s.BD.BlockLeftUnpaid(G.key(DAN)), "Bea's driver clicks Block at once")
			s.w:advance(40)
			ok(s.BD.BlockEntry(G.key(DAN)), "blocked by the click")
			eq(s.DR.BlockEntry(G.key(DAN)) ~= nil, own, "in Ana's when it is the same player's")
			T.clean(s.w)
			s = crew({ own = own, whisper = true, roster = roster })
			ride(s)
			G.leave(s, DAN, 50)
			eq(s.BD.BlockEntry(G.key(DAN)), nil, "nobody clicks: Bea's list")
			eq(s.DR.BlockEntry(G.key(DAN)), nil, "and Ana's")
			eq(#s.DR.LeftUnpaidList(), 1, "Ana's row")
			T.clean(s.w)
		end)
	end
	test("v3 guild rides, crew (" .. who .. "): a guild member who whispered books on the way: free in both windows at once", function()
		for _, at in ipairs({ "joined", "waiting", "arrived" }) do
			local s = crew({ own = own })
			s.w:advance(6)
			s.w:whisper(s.r, LOCK, "summon pls", "user")
			s.w:advance(6)
			if s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
			eq(due(s.a), G.FARE, "control: a customer")
			if at ~= "joined" then s.BD.Do("CAST", DAN) s.BD.Do("END", DAN, "1") s.w:advance(3) end
			if at == "arrived" then s.w:move(DAN, HOME) s.w:advance(6) end
			local p = s.w:player(DAN)
			if p.trade then s.w:tradeCancel(p) s.w:advance(1) end
			if at == "arrived" then s.w:move(DAN, G.FAR) s.w:advance(2) end -- (nobody books a ride to where they stand)
			ok(s.r.W.RequestRide(G.key(LOCK)), at .. ": booked")
			s.w:advance(4)
			eq(due(s.a), 0, at .. ": nothing due in Ana's window")
			eq(due(s.b), 0, at .. ": nor in Bea's")
			if at == "joined" then s.BD.Do("CAST", DAN) s.BD.Do("END", DAN, "1") s.w:advance(3) end
			if at ~= "arrived" then s.w:move(DAN, HOME) s.w:advance(6) end
			G.leave(s, DAN, 45)
			for _, DR in ipairs({ s.DR, s.BD }) do
				eq(DR.BlockEntry(G.key(DAN)), nil, at .. ": not blocked")
				eq(#DR.LeftUnpaidList(), 0, at .. ": no row")
			end
			T.clean(s.w)
		end
	end)
end

test("v3 guild rides, crew: with somebody in the crew who only clicks the greeting names who is paid; a guild member's still asks for no trade", function()
	for _, guild in ipairs({ G.OURS, G.OTHER }) do
		local w = T.newWorld()
		local d = P.driver(w, LOCK) -- (with two friends who click)
		w:setGuild(LOCK, G.OURS)
		T.settle(w)
		local r = w:addClient(DAN, { spot = G.FAR, class = "MAGE", money = 1000000, version = G.VER })
		r.W.Char().frontDoor = true
		w:setGuild(DAN, guild)
		local DR = d.W.Drive
		DR.SetOpt("guildHouse", true)
		P.open(w, d)
		w:advance(8)
		ok(r.W.RequestRide(G.key(LOCK)), "booked")
		w:advance(6)
		if w:player(DAN).pendingInvite then r.env.AcceptGroup() w:advance(2) end
		local c = DR.customers[G.key(DAN)]
		eq(c and c.state, "joined", "control: in the group")
		local text = DR.Text("greet", c)
		if guild == G.OURS then
			eq(text:find("On the house (guild): nothing to pay, no trade. Summon coming from ", 1, true), 1, "the greeting: " .. text)
			ok(not text:find("trade with", 1, true) and not DR.Text("offer", c):find("trade", 1, true), "no trade, in the invite's whisper neither: " .. text)
		else
			ok(text:find("trade with me", 1, true), "control: a stranger is told to trade the driver: " .. text)
		end
		T.clean(w)
	end
end)

test("v3 guild rides, crew: a stranger who leaves without paying is blocked as ever", function()
	local s = crew({ own = true, dan = false })
	ride(s)
	G.leave(s, DAN, 20)
	ok(s.BD.BlockEntry(G.key(DAN)), "Bea's")
	ok(s.DR.BlockEntry(G.key(DAN)), "Ana's")
	T.clean(s.w)
end)

test("v3 guild rides, crew: Bea with 2.9.14 blocks the rider for the fare all the same: not in Ana's list, and Bea's is put right", function()
	local dir, why = release("v2.9.14")
	if not dir then return ok(false, why) end
	local s = crew({ roster = "late", own = true, dir = dir })
	eq(s.b.W.VERSION:match("^[%d%.]+"), "2.9.14", "control")
	ride(s)
	G.leave(s, DAN, 2)
	s.load()
	s.w:advance(30)
	eq(s.DR.BlockEntry(G.key(DAN)), nil, "Ana's")
	eq(s.BD.BlockEntry(G.key(DAN)), nil, "Bea's")
	T.clean(s.w)
end)

for _, tag in ipairs({ "v2.9.14", "v2.9.15" }) do for _, own in ipairs({ true, false }) do
	test("v3 guild rides, crew: Bea with " .. tag .. " blocks a guild member who whispered, for the fare (" .. (own and "one player's two windows" or "two players") .. "): not in Ana's list, which has the row", function()
		local dir, why = release(tag)
		if not dir then return ok(false, why) end
		local s = crew({ own = own, dir = dir, whisper = true })
		ride(s)
		G.leave(s, DAN, 45)
		eq(s.DR.BlockEntry(G.key(DAN)), nil, "Ana's list")
		eq(#s.DR.LeftUnpaidList(), 1, "her row with Block")
		if own then eq(s.BD.BlockEntry(G.key(DAN)), nil, "Bea's is put right") end
		T.clean(s.w)
	end)
end end

---------------------------------------------------------------------------
-- A block by the driver's own click stays, whichever Wuber the other window runs
---------------------------------------------------------------------------

for _, tag in ipairs({ "v2.9.14", "v2.9.15" }) do
	test("v3 guild rides, crew: Bea with " .. tag .. " clicks Block on a rider who left with the summon window open: it stays, at once and later", function()
		local dir, why = release(tag)
		if not dir then return ok(false, why) end
		for _, wait in ipairs({ 1, 20 }) do
			local s = crew({ roster = "late", own = true, dir = dir })
			comes(s)
			s.BD.Do("CAST", DAN)
			s.BD.Do("END", DAN, "1")
			s.w:advance(3)
			G.leave(s, DAN, 2)
			ok(s.BD.leftUnpaid[G.key(DAN)], "control: Bea's window has the row with Block")
			s.load()
			s.w:advance(wait)
			eq(s.DR.recentLeft[G.key(DAN)].c.guildHouse, true, "control: Ana's window knows by now that it was a guild ride")
			ok(s.BD.BlockLeftUnpaid(G.key(DAN)), "Bea's driver clicks Block")
			s.w:advance(6)
			ok(s.BD.BlockEntry(G.key(DAN)), "after " .. wait .. " s: still blocked in Bea's window")
			ok(s.DR.BlockEntry(G.key(DAN)), "and in Ana's, as one player's two windows share it")
			T.clean(s.w)
		end
	end)
	test("v3 guild rides, crew: Bea with " .. tag .. ", a friend who only clicks was there: the landed rider's row is blocked by a click, and stays blocked", function()
		local dir, why = release(tag)
		if not dir then return ok(false, why) end
		-- (the friend on both lists, and a click at once; on Bea's list alone, so that Ana's window can't tell, and a click a little later)
		for _, both in ipairs({ true, false }) do
			local s = crew({ roster = "late", own = true, dir = dir })
			s.w:addBot(G.EVE, { spot = HOME, class = "MAGE", acceptsInvites = true })
			for _, D in ipairs(both and { s.DR, s.BD } or { s.BD }) do D.AddPlainHelper(G.EVE) end
			s.w:join(s.w:player(LOCK), s.w:player(G.EVE))
			s.w:advance(4)
			ride(s)
			G.leave(s, DAN, 1)
			s.w:advance(1)
			s.load()
			for _ = 1, 40 do if s.BD.leftUnpaid[G.key(DAN)] then break end s.w:advance(0.5) end
			ok(s.BD.leftUnpaid[G.key(DAN)], "control: not blocked by itself, the driver decides on the row")
			local gone = s.DR.recentLeft[G.key(DAN)].c
			eq(gone.guildHouse, true, "control: Ana's window knows by now that it was a guild ride")
			eq(gone.state, "arrived", "control: and that they landed")
			eq((s.DR.DriverDecides(gone)), both, "control: whether Ana's window knows of the friend")
			if not both then s.w:advance(3) end
			ok(s.BD.BlockLeftUnpaid(G.key(DAN)), "Bea's driver clicks Block")
			s.w:advance(6)
			ok(s.BD.BlockEntry(G.key(DAN)), "still blocked in Bea's window")
			ok(s.DR.BlockEntry(G.key(DAN)), "and in Ana's")
			T.clean(s.w)
		end
	end)
end

test("v3 guild rides, crew: Bea with 2.9.15 blocks the rider for the fare by itself: not in Ana's list, and Bea's is put right", function()
	local dir, why = release("v2.9.15")
	if not dir then return ok(false, why) end
	local s = crew({ roster = "late", own = true, dir = dir })
	ride(s)
	G.leave(s, DAN, 2)
	s.load()
	s.w:advance(30)
	eq(s.DR.BlockEntry(G.key(DAN)), nil, "Ana's")
	eq(s.BD.BlockEntry(G.key(DAN)), nil, "Bea's")
	T.clean(s.w)
end)
