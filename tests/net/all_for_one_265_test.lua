-- Tests for 2.6.5 "all for one, and one for all": a rider with the window open asks ONE open driver for her table at a time,
-- a different one each time, and hears every open driver from it (Net.RingRider section C, Net.RingList tableAnswer and
-- hintAsk); every question says its version in field 7 (Net.Beacons qArgs), fields 4 to 6 of a plain question stay empty.
-- What these pin:
--   * the turn: about one table question per K.POLL seconds, never twice in a row to the same driver, rotating; the window's
--     opening lists the first driver within 10 s and every open driver within 30 s (the speed bar's S1 and S2);
--   * every question the rider sends carries her version in field 7, and a plain one keeps fields 4 to 6 empty (a 2.6.4
--     driver reads field 5 as "a list question");
--   * drivers of older versions are asked the old way (plain questions on the rounds' schedule), never with a table question
--     once their version is known, and an updated driver is still asked in turn beside them;
--   * the driver answers each asker in the form it reads: a 2.6.3 asker gets her row and names, a 2.6.4 list asker an M and
--     a subscription, a versioned plain asker her row and no names, a versioned list asker a packed table and no subscription;
--   * one name upward: two drivers who never met know each other after a rider's question named one to the other;
--   * a table cannot hide or invent a driver for long: "gone" never removes a driver the rider heard herself, and a row only
--     one driver told, whose owner never answers, goes after 150 s and is not taken from that teller again;
--   * the maintainer's own scene (12 Dec): no channel, a founder the only driver, a ride just finished: the rider who opens
--     her window lists the driver within 10 s;
--   * a closed window asks nobody but a favourite, one question in 10 minutes.
--   * spec A4: no second D to one asker within 15 s; spec A6: whispers shuffled on the ask-in-turn path change nothing.
--   * spec v2: A2 the opening's per-client order, A4 the table's draw, B12 the place in a table header, B6/A5 a table's
--     "closed" turns a channel-only row into a told row; a closing driver whispers only drivers whose own D reached her.
--   * spec v3: B6/A5 a channel only adds (a row her own whisper still keeps, 660 s, keeps its standing); A4 the question's one name
--     is a driver held by whisper only (unit, and 29 channel drivers with one on none); A1 "none itself": with no channel the
--     rider lists two known drivers at least 9 tenths of the time after the first minute.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR, ANITA = T.TESTCHAR, T.ANITA

local SPOT = "Ratchet"

local function alpha(i)
	local s = ""
	repeat
		s = string.char(96 + (i - 1) % 26 + 1) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
local function dname(i) return "Dr" .. alpha(i) .. " Turn" end

-- A driver as 2.6.5 ships her (lists, the packed list, tables), at Ratchet; her ring takes her own version.
local function tDriver(w, name, opts)
	opts = opts or {}
	local c = R.driver(w, name, { rewrite = R.onLists, spot = opts.spot or SPOT, netOnly = opts.netOnly, packed = true, turn = true })
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	return c
end

-- A rider as 2.6.5 ships her, cut off from the channel (she hears nobody unless she asks), knowing the named drivers from earlier.
local function tRider(w, known, opts)
	opts = opts or {}
	local r = R.rider(w, opts.name or TESTCHAR, { rewrite = R.onLists, packed = true, turn = true })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	local stamp = r.env.time()
	for i, name in ipairs(known or {}) do
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
	end
	return r
end

local function now(c) return c.W.Mod("Net.Base").now() end

-- The whispered questions a client sent: { to, at, fields, ask (field 5) }.
local function qsFrom(w, from)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		local _, _, f = w.clients[1].W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f or {}, ask = f and f[5] or nil }
	end
	return out
end

-- The whispers of one kind from a client to one player since a place in the log.
local function sentTo(w, from, target, kind, since)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.target == target
			and (e.text == kind or e.text:find("^" .. kind .. "~")) then
			n = n + 1
		end
	end
	return n
end

local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

-- a bot's D by whisper to the rider: version ver (as a D carries it)
local function dFrom(w, r, name, ver, price, state)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. ver .. "~~~~Stormrage", "WHISPER", r)
end

-- a bot's packed table to the rider (rows { name, state, price, age, mark })
local function zFrom(w, r, from, rows)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	local fields = r.W.Mod("Net.RingList").buildZ("f", rows, nil, SPOT)
	w:inject(from, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
end

local function row(name, state, price, age, mark)
	return { name = name, state = state or "o", price = price or 6000, age = age or 3, mark = mark or 1 }
end

---------------------------------------------------------------------------
-- The turn, with real drivers
---------------------------------------------------------------------------

test("all for one: a looking rider asks one driver at a time, a different one each time, about every 45 s (spec A3); the first driver within 10 s, all four within 30 s", function()
	local w = T.newWorld({ seed = 21 })
	local ds = {}
	for i = 1, 4 do ds[i] = tDriver(w, dname(i), { netOnly = true }) end
	T.settle(w)
	for i = 1, 4 do T.goOnline(ds[i], { price = 16000 + i * 100 }) end
	w:advance(30) -- (the drivers hear each other: every driver holds the other three first-hand)
	local r = tRider(w, { dname(1) })
	local RR = r.W.Mod("Net.RingRider")
	ok(RR.turnOn(), "the rider asks in turn")
	local mark = #T.msgs(w, "Q", TESTCHAR, "WHISPER")
	r.W.UI.Toggle(true)
	local first, all
	for s = 1, 40 do
		w:advance(1)
		local n = 0
		for i = 1, 4 do if listed(r, dname(i)) then n = n + 1 end end
		if n >= 1 and not first then first = s end
		if n == 4 and not all then all = s end
	end
	ok(first and first <= 10, "the first driver within 10 s of opening (" .. tostring(first) .. ")")
	ok(all and all <= 30, "every open driver within 30 s (" .. tostring(all) .. ")")
	w:advance(200)
	local qs = qsFrom(w, TESTCHAR)
	local list, last, twice, targets, nT = {}, nil, 0, {}, 0
	for i = mark + 1, #qs do
		local q = qs[i]
		if q.ask == "l" then
			list[#list + 1] = q
			local k = q.to:lower()
			if k == last then twice = twice + 1 end
			last = k
			if not targets[k] then targets[k] = true nT = nT + 1 end
		end
	end
	-- 240 s of looking: the opening (one driver known), then a turn every 40.5 to 49.5 s; failovers only when one is silent
	ok(#list >= 5 and #list <= 8, "about one table question every 45 s (" .. #list .. " in 240 s)")
	eq(twice, 0, "never the same driver twice in a row")
	ok(nT >= 3, "the questions went round the drivers (" .. nT .. " of 4)")
	for i = 1, 4 do ok(listed(r, dname(i)), dname(i) .. " is still listed") end
	local st = RR.turnStats()
	ok(st.tables >= 6, "tables came back (" .. st.tables .. ")")
	-- every table question says the version, asks for everything, carries no codes and no sync
	for _, q in ipairs(list) do
		eq(q.fields[4], "", "a table question asks for every place")
		eq(q.fields[6], "", "and carries no codes")
		eq(q.fields[7], r.W.VERSION, "and says the version")
		ok(q.fields[8] == nil or q.fields[8] == "", "and no code-list sync")
	end
	-- the drivers keep no subscriber
	for i = 1, 4 do eq(ds[i].W.Mod("Net.RingList").subscribers(), 0, dname(i) .. " keeps no subscriber") end
	T.clean(w)
end)

test("all for one: every question says the version in field 7; a plain question keeps fields 4 to 6 empty", function()
	local w = T.newWorld({ seed = 22 })
	local r = tRider(w, { "Old Timer" })
	w:addBot("Old Timer", { spot = SPOT })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(5)
	dFrom(w, r, "Old Timer", "2.6.3")
	w:advance(240)
	local plain = 0
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		eq(q.fields[7], r.W.VERSION, "field 7 is the version (to " .. q.to .. ")")
		if q.ask ~= "l" then
			plain = plain + 1
			eq(q.fields[4], "", "field 4 empty") eq(q.fields[5], "", "field 5 empty") eq(q.fields[6], "", "field 6 empty")
		end
	end
	ok(plain >= 1, "plain questions went (" .. plain .. ")")
	-- the ring check and every other question come from the one builder
	local a = r.W.Mod("Net.Rings").qArgs()
	local b = r.W.Mod("Net.Beacons").qArgs()
	eq(table.concat(a, "|"), table.concat(b, "|"), "the ring check's fields are an ordinary question's")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Old drivers
---------------------------------------------------------------------------

test("all for one: drivers of 2.6.3 and 2.6.4 are asked the old way (plain questions, the rounds' schedule); an updated driver is still asked in turn beside them", function()
	local w = T.newWorld({ seed = 23 })
	local d = tDriver(w, dname(1), { netOnly = true })
	w:splitChannel(d, "own")
	local r = tRider(w, { dname(1), "Old Timer", "Mid Timer" })
	w:addBot("Old Timer", { spot = SPOT })
	w:addBot("Mid Timer", { spot = SPOT })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	r.W.UI.Toggle(true)
	-- the bots answer every question with their own D, as their versions do (no table)
	local seen = #qsFrom(w, TESTCHAR)
	local firstD = {}
	for _ = 1, 420 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			local to = qs[i].to
			if to == "Old Timer" then dFrom(w, r, to, "2.6.3") firstD[to] = firstD[to] or qs[i].at end
			if to == "Mid Timer" then dFrom(w, r, to, "2.6.4") firstD[to] = firstD[to] or qs[i].at end
		end
		seen = #qs
	end
	local count = { ["Old Timer"] = { l = 0, plain = 0 }, ["Mid Timer"] = { l = 0, plain = 0 }, [dname(1)] = { l = 0, plain = 0 } }
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		local c = count[q.to]
		if c and (not firstD[q.to] or q.at > firstD[q.to]) then
			if q.ask == "l" then c.l = c.l + 1 else c.plain = c.plain + 1 end
		end
	end
	for _, who in ipairs({ "Old Timer", "Mid Timer" }) do
		eq(count[who].l, 0, who .. ": no table question once her version is known")
		ok(count[who].plain >= 2, who .. ": asked by the rounds (" .. count[who].plain .. ")")
	end
	ok(count[dname(1)].l >= 6, "the updated driver is asked in turn, the only one: about once a minute (" .. count[dname(1)].l .. ")")
	ok(listed(r, "Old Timer") and listed(r, "Mid Timer") and listed(r, dname(1)), "all three are listed")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The driver answers each asker in the form it reads
---------------------------------------------------------------------------

test("all for one: an open driver answers each version as it reads: row and names (2.6.3), an M and a subscription (2.6.4 list), row and names (versioned plain), a packed table and no names nor subscription (versioned list)", function()
	local w = T.newWorld({ seed = 24 })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	local d2 = tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(d1) T.goOnline(d2)
	w:advance(30)
	ok(d1.W.drivers[d1.W.Key(dname(2))], "the driver holds another driver first-hand")
	local RL = d1.W.Mod("Net.RingList")
	local ver = d1.W.VERSION
	local askers = { "Old Asker", "Mid Asker", "New Plain", "New List" }
	for _, a in ipairs(askers) do w:addBot(a, { spot = "Orgrimmar" }) end
	local mark = #w.addonLog
	w:inject("Old Asker", d1.W.Encode("Q", "0"), "WHISPER", d1)
	w:inject("Mid Asker", d1.W.Encode("Q", "0", "", "", "", "l", ""), "WHISPER", d1)
	w:inject("New Plain", d1.W.Encode("Q", "0", "", "", "", "", "", ver), "WHISPER", d1)
	w:inject("New List", d1.W.Encode("Q", "0", "", "", "", "l", "", ver), "WHISPER", d1)
	w:advance(12)
	local me = dname(1)
	ok(sentTo(w, me, "Old Asker", "D", mark) >= 1, "2.6.3 asker: her row")
	ok(sentTo(w, me, "Old Asker", "K", mark) >= 1, "2.6.3 asker: names")
	ok(sentTo(w, me, "Mid Asker", "M", mark) >= 1, "2.6.4 list asker: an M")
	eq(sentTo(w, me, "Mid Asker", "Z", mark), 0, "2.6.4 list asker: no packed list")
	ok(RL.subscribed(d1.W.Key("Mid Asker")), "2.6.4 list asker: her subscription is served")
	ok(sentTo(w, me, "New Plain", "D", mark) >= 1, "versioned plain asker: her row")
	-- (the Fable sweep, M8: a versioned asker whose lists are off never asks for a table; her names come only this way)
	ok(sentTo(w, me, "New Plain", "K", mark) >= 1, "versioned plain asker: names, as any plain question gets them")
	ok(sentTo(w, me, "New List", "Z", mark) >= 1, "versioned list asker: a packed table")
	eq(sentTo(w, me, "New List", "K", mark), 0, "versioned list asker: no names")
	eq(RL.subscribed(d1.W.Key("New List")), false, "versioned list asker: no subscription")
	ok(RL.stats().tables >= 1, "the table is counted")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- One name upward
---------------------------------------------------------------------------

test("all for one: one name upward makes two drivers who never met know each other", function()
	local w = T.newWorld({ seed = 25 })
	local a = tDriver(w, dname(1), { netOnly = true })
	local b = tDriver(w, dname(2), { netOnly = true, spot = "Orgrimmar" })
	w:splitChannel(a, "only-a")
	w:splitChannel(b, "only-b")
	T.settle(w)
	T.goOnline(a) T.goOnline(b)
	w:advance(30)
	local ka, kb = a.W.Key(dname(1)), a.W.Key(dname(2))
	eq(a.W.drivers[kb], nil, "A does not know B")
	eq(b.W.drivers[ka], nil, "B does not know A")
	local r = tRider(w, { dname(1), dname(2) })
	-- (the rider sends no names of her own (K): only the question's one name may introduce the two)
	r.W.Mod("Net.Base").NETK.GOSSIP_CAP = 0
	r.W.UI.Toggle(true)
	w:advance(150)
	local carried = false
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.ask == "l" and (q.fields[9] == dname(1) or q.fields[9] == dname(2)) then carried = true end
	end
	ok(carried, "a table question carried the other driver's name")
	local sa, sb = a.W.Mod("Net.RingList").stats(), b.W.Mod("Net.RingList").stats()
	local hints = sa.hints + sb.hints
	ok(sa.hintsHeard + sb.hintsHeard >= 1, "a driver read the name a question carried")
	ok(hints >= 1, "a driver asked the name she was told (" .. hints .. "; heard " .. (sa.hintsHeard + sb.hintsHeard) .. ", tables " .. (sa.tables + sb.tables) .. ", errors " .. (sa.errors + sb.errors) .. " " .. tostring(sa.lastError or sb.lastError) .. ")")
	ok((a.W.drivers[kb] and not a.W.drivers[kb].told) or (b.W.drivers[ka] and not b.W.drivers[ka].told), "one driver holds the other first-hand now")
	w:advance(60)
	ok(a.W.drivers[kb] and b.W.drivers[ka], "and both know each other")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What a table may and may not do
---------------------------------------------------------------------------

test("all for one: 'gone' in a table never removes a driver the rider heard herself; a row only one driver told, whose owner never answers, goes after 150 s and is not taken from her again", function()
	local w = T.newWorld({ seed = 26 })
	local r = tRider(w, { "Lig Teller" })
	w:addBot("Lig Teller", { spot = SPOT })
	w:addBot("Ann Firsthand", { spot = SPOT })
	T.settle(w)
	local ver = r.W.VERSION
	dFrom(w, r, "Lig Teller", ver)
	dFrom(w, r, "Ann Firsthand", ver)
	w:advance(1)
	r.W.UI.Toggle(true)
	-- the teller answers every table question with her D and a table: Ann gone (a lie), Ghost Told open (nobody by that name)
	local seen, at = #qsFrom(w, TESTCHAR), nil
	local function serve(seconds)
		for _ = 1, seconds do
			w:advance(1)
			local qs = qsFrom(w, TESTCHAR)
			for i = seen + 1, #qs do
				if qs[i].to == "Lig Teller" and qs[i].ask == "l" then
					dFrom(w, r, "Lig Teller", ver)
					zFrom(w, r, "Lig Teller", { row("Ann Firsthand", "g", 0, 0, 1), row("Ghost Told", "o", 5000, 2, 1) })
				end
				if qs[i].to == "Ann Firsthand" then dFrom(w, r, "Ann Firsthand", ver) end
			end
			seen = #qs
			if not at and listed(r, "Ghost Told") then at = now(r) end
		end
	end
	serve(20)
	ok(listed(r, "Ann Firsthand") and not listed(r, "Ann Firsthand").told, "Ann, heard first-hand, stays listed after 'gone'")
	ok(at ~= nil and listed(r, "Ghost Told") and listed(r, "Ghost Told").told, "the told row is shown (as hearsay)")
	serve(170)
	eq(listed(r, "Ghost Told"), nil, "a row nobody confirms and whose owner never answers is gone after 150 s")
	serve(60)
	eq(listed(r, "Ghost Told"), nil, "and the same teller cannot bring it back")
	ok(listed(r, "Ann Firsthand"), "Ann is still listed")
	T.clean(w)
end)

-- (2.6.5, busy realms: one question takes up to three tables and 36 rows; drivers still send one)
local function asked(seed)
	local w = T.newWorld({ seed = seed })
	local r = tRider(w, { "Lig Teller" })
	w:addBot("Lig Teller", { spot = SPOT })
	T.settle(w)
	dFrom(w, r, "Lig Teller", r.W.VERSION)
	w:advance(1)
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r
end
-- rows first to last as one table of names Ta.. Told
local function table_(first, last)
	local rows = {}
	for i = first, last do rows[#rows + 1] = row("Ta" .. alpha(i) .. " Told") end
	return rows
end
local function toldListed(r, n)
	local got = 0
	for i = 1, n do if listed(r, "Ta" .. alpha(i) .. " Told") then got = got + 1 end end
	return got
end
local function answerOf(r) return r.W.Mod("Net.RingRider").inner and r.W.Mod("Net.RingTurn").TT.asked[r.W.Key("Lig Teller")] end

test("all for one: three tables of 12 different rows for one question list 12 of them: one teller's word alone fills at most K.TOLD_PER_TELLER rows", function()
	local w, r = asked(27)
	for i = 0, 2 do zFrom(w, r, "Lig Teller", table_(i * 12 + 1, i * 12 + 12)) end
	w:advance(1)
	-- (the Fable sweep, M12: invented second-hand rows from one account cannot fill the rider's 60; 2.6.5 drivers send one table)
	eq(toldListed(r, 36), r.W.Mod("Net.RingRider").K.TOLD_PER_TELLER, "12 listed, the first table's")
	T.clean(w)
end)

test("all for one: one table behaves as before: its 12 rows, no more", function()
	local w, r = asked(27)
	zFrom(w, r, "Lig Teller", table_(1, 12))
	w:advance(1)
	eq(toldListed(r, 48), 12, "twelve rows")
	eq(answerOf(r).rows, 12, "twelve counted")
	T.clean(w)
end)

test("all for one: a row two tables carry is merged once; a fifth table and rows past 48 are ignored", function()
	local w, r = asked(27)
	r.W.Mod("Net.Base").NETK.REACH_GATE = false -- (2.9.15: every row at once, no question first: at most 40 go out)
	r.W.Mod("Net.RingTrust").K.TOLD_PER_SENDER = 60
	r.W.Mod("Net.RingRider").K.TOLD_PER_TELLER = 60 -- (only to see every row read: one teller's word alone lists 12, the test above)
	zFrom(w, r, "Lig Teller", table_(1, 12))
	zFrom(w, r, "Lig Teller", table_(7, 18))
	zFrom(w, r, "Lig Teller", table_(19, 30))
	w:advance(1)
	eq(toldListed(r, 30), 30, "30 different rows")
	eq(answerOf(r).rows, 30, "the six repeated rows counted once")
	zFrom(w, r, "Lig Teller", table_(31, 42)) -- (3.0.0: a driver may send four)
	w:advance(1)
	eq(toldListed(r, 42), 42, "the fourth table is read")
	zFrom(w, r, "Lig Teller", table_(43, 48))
	w:advance(1)
	for i = 43, 48 do ok(not listed(r, "Ta" .. alpha(i) .. " Told"), "a fifth table is ignored") end
	eq(answerOf(r).rows, 42, "and not counted")
	T.clean(w)
end)

test("all for one: at most 48 rows are read for one question, however many the tables hold", function()
	local w, r = asked(27)
	local K = r.W.Mod("Net.RingRider").K
	K.TABLES = 6 -- (only to reach the row cap: a Z holds 12 rows, so four never pass it)
	r.W.Mod("Net.Base").NETK.REACH_GATE = false
	r.W.Mod("Net.RingTrust").K.TOLD_PER_SENDER = 60
	K.TOLD_PER_TELLER = 60 -- (only to see every row read: one teller's word alone lists 12)
	for i = 0, 4 do zFrom(w, r, "Lig Teller", table_(i * 12 + 1, i * 12 + 12)) end
	w:advance(1)
	eq(toldListed(r, 60), 48, "48 rows")
	local a, n = answerOf(r), 0
	for _ in pairs(a.seen) do n = n + 1 end
	eq(n, 48, "what it remembers of one answer is bounded")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The maintainer's own scene (12 Dec 2026): no channel, a founder the only driver, a ride just finished
---------------------------------------------------------------------------

test("all for one: the maintainer's scene: no channel, the founder the only driver, a ride with her just finished: the rider lists her within 10 s of opening", function()
	local w = T.newWorld({ seed = 28, realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	T.settle(w)
	T.goOnline(d)
	w:advance(6)
	local riderKey, key = d.W.Key(TESTCHAR), r.W.Key(ANITA)
	d.W.incoming = { { id = "mqMaRE", buyer = TESTCHAR, name = TESTCHAR, buyerKey = riderKey, dest = "Thunder Bluff", price = 5000,
		at = d.env.time(), acceptedAt = d.env.time(), state = "accepted", eta = 5 } }
	d.W.SendStage("mqMaRE", "done", TESTCHAR)
	w:advance(20)
	r.W.drivers[key], r.W.fallback.answeredAt[key] = nil, nil
	r.W.db.seenDrivers[key] = { name = ANITA, addr = ANITA, at = r.env.time() - 30, ruleset = r.W.Ruleset() }
	ok(r.W.Mod("Net.RingRider").turnOn(), "the rider asks in turn as shipped")
	r.W.UI.Show("home")
	local at
	for s = 1, 30 do
		w:advance(1)
		if r.W.drivers[key] and not at then at = s end
	end
	ok(at and at <= 10, "the driver is listed within 10 s of opening (" .. tostring(at) .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The closed window
---------------------------------------------------------------------------

test("all for one: a closed window asks nobody but its favourites, one question in 10 minutes", function()
	local w = T.newWorld({ seed = 29 })
	local r = tRider(w, { "Fav One", "Fav Two", "Not Fav" })
	for _, n in ipairs({ "Fav One", "Fav Two", "Not Fav" }) do w:addBot(n, { spot = SPOT }) end
	r.W.db.favs[r.W.Key("Fav One")] = true
	r.W.db.favs[r.W.Key("Fav Two")] = true
	T.settle(w)
	w:advance(1300)
	local n, other = 0, 0
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.to == "Fav One" or q.to == "Fav Two" then n = n + 1 else other = other + 1 end
	end
	eq(other, 0, "nobody but a favourite is asked")
	ok(n >= 1 and n <= 3, "one question in 10 minutes (" .. n .. " in about 22 minutes)")
	T.clean(w)
end)


-- The liars' scene of tests/net/many_clients_test.lua with the packed list, so the riders ask in turn: tables are believed
-- 150 s, and the rider's own checks ask some of each table's rows herself; a driver two of whose rows bounce loses every row
-- only she gave. Swept seeds 1 to 12 with both kinds of random numbers (this PC's and the hosted runners'): no Lua error,
-- liars caught in every run, no honest driver ever; rows for names that never drove at 90 s 0 to 56% a run, 10 to 25% on
-- average (the home design of 2.6.5 before turns: 7 to 9%). Seed 1: 36% here, none on the hosted runners; the check is
-- the worst share seen, so a change that lets liars further in fails it. WUBER_TURN_LIAR_SEED=n runs another seed.
local TURN_LIAR_SEED = tonumber(os.getenv("WUBER_TURN_LIAR_SEED")) or 1

test("all for one: liars' scene asking in turn: liars are caught by the rider's own checks, no honest driver is", function()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
	local M, scn = Swarm.simulate({ players = 80, minutes = 8, warm = 3, founder = false, rings = "lists", driverShare = 0.1,
		liarShare = 0.3, packed = true, seed = TURN_LIAR_SEED })
	eq(#scn.w.errors, 0, "no Lua errors")
	ok(M.liars.started >= 1, "a liar opened (" .. M.liars.started .. ")")
	ok(M.liars.liarsDistrusted >= 1, "somebody took a liar for one (" .. M.liars.liarsDistrusted .. ")")
	eq(M.liars.honestDistrusted, 0, "no honest driver was taken for one")
	ok(M.fakeRows <= 0.6, "rows for names that never drove at 90 s: at most the worst share seen (" .. string.format("%.2f", M.fakeRows) .. ")")
	ok((M.homes or 0) >= 1, "riders heard drivers' tables (" .. tostring(M.homes) .. ")")
	print(string.format("liars in turn, seed %d: fake rows %.3f, liars distrusted %d, honest distrusted %d", TURN_LIAR_SEED, M.fakeRows,
		M.liars.liarsDistrusted, M.liars.honestDistrusted))
end)


---------------------------------------------------------------------------
-- One lost answer, few drivers (the pre-mortem's scene T1, the size of the maintainer's 12 Dec scene; no channel)
---------------------------------------------------------------------------

-- The next n whispers of these kinds from one player to another are lost on the way (sent, never delivered).
local function loseNext(w, from, to, kinds, n)
	local real = w.sendAddon
	local lost = {}
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if n > 0 and prefix == "WUBER" and chatType == "WHISPER" and client.player and client.player.name == from and type(target) == "string"
			and (target:match("^([^%-]+)") or target) == to and kinds[text:match("^([^~]*)")] then
			n = n - 1
			lost[#lost + 1] = self.time
			return 0
		end
		return real(self, client, prefix, text, chatType, target)
	end
	return lost
end
local ANSWERS = { D = true, Z = true, M = true, I = true, X = true }

-- the most questions the rider sent in any 60 s from a place in the log on
local function busiestMinute(w, name, since)
	local at = {}
	for _, q in ipairs(qsFrom(w, name)) do if q.at >= since then at[#at + 1] = q.at end end
	local most, j = 0, 1
	for i = 1, #at do
		while at[i] - at[j] >= 60 do j = j + 1 end
		if i - j + 1 > most then most = i - j + 1 end
	end
	return most
end

test("all for one: one driver, her first answer lost: she is listed within 60 s of the loss, and the rider asks at most 4 times a minute", function()
	local w = T.newWorld({ seed = 31 })
	local d = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d, { price = 16100 })
	local r = tRider(w, { dname(1) })
	w:advance(30)
	local lost = loseNext(w, dname(1), TESTCHAR, ANSWERS, 1)
	local since = w.time
	r.W.UI.Toggle(true)
	local listedAt
	for _ = 1, 300 do
		w:advance(1)
		if not listedAt and listed(r, dname(1)) then listedAt = w.time end
	end
	ok(#lost == 1, "her first answer was lost")
	ok(listedAt and lost[1] and listedAt - lost[1] <= 60, "listed within 60 s of the loss (" .. tostring(listedAt and lost[1] and listedAt - lost[1]) .. " s)")
	local most = busiestMinute(w, TESTCHAR, since)
	ok(most <= 4, "at most 4 questions in any minute (" .. most .. ")")
	T.clean(w)
end)

test("all for one: two drivers, each loses her first answer: both listed within 60 s of their loss", function()
	local w = T.newWorld({ seed = 32 })
	local d1, d2 = tDriver(w, dname(1), { netOnly = true }), tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(d1, { price = 16100 })
	T.goOnline(d2, { price = 16200 })
	w:advance(30)
	local r = tRider(w, { dname(1), dname(2) })
	local l1 = loseNext(w, dname(1), TESTCHAR, ANSWERS, 1)
	local l2 = loseNext(w, dname(2), TESTCHAR, ANSWERS, 1)
	local since = w.time
	r.W.UI.Toggle(true)
	local at1, at2
	for _ = 1, 300 do
		w:advance(1)
		if not at1 and listed(r, dname(1)) then at1 = w.time end
		if not at2 and listed(r, dname(2)) then at2 = w.time end
	end
	ok(at1 and (not l1[1] or at1 - l1[1] <= 60), "the first driver within 60 s of her loss (" .. tostring(at1 and l1[1] and at1 - l1[1]) .. ")")
	ok(at2 and (not l2[1] or at2 - l2[1] <= 60), "the second driver within 60 s of her loss (" .. tostring(at2 and l2[1] and at2 - l2[1]) .. ")")
	ok(busiestMinute(w, TESTCHAR, since) <= 4, "at most 4 questions in any minute")
	T.clean(w)
end)

-- Every whisper of one player is lost for secs seconds from now (her chat locked: the game drops them).
local function lockFor(w, from, secs)
	local real, untilAt, lost = w.sendAddon, w.time + secs, {}
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if self.time < untilAt and prefix == "WUBER" and chatType == "WHISPER" and client.player and client.player.name == from then
			lost[#lost + 1] = self.time
			return 0
		end
		return real(self, client, prefix, text, chatType, target)
	end
	return lost, untilAt
end

test("all for one: one driver, her chat locked for 50 s as the rider looks: listed within 60 s of the lock ending, at most 4 questions a minute", function()
	local w = T.newWorld({ seed = 35 })
	local d = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d, { price = 16100 })
	local r = tRider(w, { dname(1) })
	w:advance(30)
	local lost, endAt = lockFor(w, dname(1), 50)
	local since = w.time
	r.W.UI.Toggle(true)
	local listedAt
	for _ = 1, 300 do
		w:advance(1)
		if not listedAt and listed(r, dname(1)) then listedAt = w.time end
	end
	ok(#lost >= 1, "answers were lost while her chat was locked (" .. #lost .. ")")
	ok(listedAt and listedAt - endAt <= 60, "listed within 60 s of the lock ending (" .. tostring(listedAt and listedAt - endAt) .. " s)")
	ok(busiestMinute(w, TESTCHAR, since) <= 4, "at most 4 questions in any minute (" .. busiestMinute(w, TESTCHAR, since) .. ")")
	T.clean(w)
end)

-- (her list comes without her D: the rounds ask her again at their own pace, one round a minute, not after their 300 s for a
-- name that did not answer; before this the rider listed nobody for 5 minutes)
test("all for one: one driver who answers the 2.6.4 way (no packed list, no table questions) loses her first answer: listed within 75 s, at most 4 questions a minute", function()
	local w = T.newWorld({ seed = 36 })
	local d = R.driver(w, dname(1), { rewrite = R.onLists, spot = SPOT, netOnly = true })
	if d.W.RINGS_ON then d.W.Mod("Net.RingList").K.TURN_ON = false end
	T.settle(w)
	T.goOnline(d, { price = 16100 })
	local r = tRider(w, { dname(1) })
	w:advance(30)
	local lost = loseNext(w, dname(1), TESTCHAR, ANSWERS, 1)
	local since = w.time
	r.W.UI.Toggle(true)
	local listedAt
	for _ = 1, 300 do
		w:advance(1)
		if not listedAt and listed(r, dname(1)) then listedAt = w.time end
	end
	ok(#lost == 1, "her first answer was lost")
	ok(listedAt and lost[1] and listedAt - lost[1] <= 75, "listed within 75 s of the loss (" .. tostring(listedAt and lost[1] and listedAt - lost[1]) .. " s)")
	ok(busiestMinute(w, TESTCHAR, since) <= 4, "at most 4 questions in any minute (" .. busiestMinute(w, TESTCHAR, since) .. ")")
	T.clean(w)
end)

test("all for one: the rider lists her only driver, then two answers in a row are lost: the list is never empty for more than 90 s", function()
	local w = T.newWorld({ seed = 33 })
	local d = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d, { price = 16100 })
	local r = tRider(w, { dname(1) })
	w:advance(30)
	r.W.UI.Toggle(true)
	w:advance(150)
	ok(listed(r, dname(1)), "listed before the losses")
	local lost = loseNext(w, dname(1), TESTCHAR, ANSWERS, 2)
	local gap, longest = 0, 0
	for _ = 1, 420 do
		w:advance(1)
		if listed(r, dname(1)) then gap = 0 else gap = gap + 1 end
		if gap > longest then longest = gap end
	end
	ok(#lost == 2, "two answers were lost (" .. #lost .. ")")
	ok(longest <= 90, "the list was never empty for more than 90 s (" .. longest .. " s)")
	T.clean(w)
end)


-- The red team's T1 scene (13 Dec) beside the tests above: the rider logs in 20 s before she looks, her saved drivers open.
test("all for one T1 (red team, variant 4): two saved drivers whose first answers are both lost are asked again together after the rest, not a turn apart", function()
	local w = T.newWorld({ seed = 37 })
	local a, b = "Ann Silent", "Bo Silent" -- online, their answers never come (lost on the way)
	w:addBot(a, { spot = SPOT })
	w:addBot(b, { spot = SPOT })
	local r = tRider(w, { a, b })
	T.settle(w)
	w:advance(20)
	r.W.UI.Toggle(true)
	w:advance(150)
	local at = { [a] = {}, [b] = {} }
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		local who = q.to and (q.to:match("^([^%-]+)") or q.to)
		if at[who] then at[who][#at[who] + 1] = q.at end -- (saved names of unknown version get plain questions: chatgpt 9)
	end
	ok(#at[a] >= 2 and #at[b] >= 2, "each asked again (" .. #at[a] .. ", " .. #at[b] .. ")")
	local gap = math.abs((at[a][2] or 0) - (at[b][2] or math.huge))
	ok(gap <= 5, "the second questions go together (" .. tostring(gap) .. " s apart; before: one a turn)")
	ok(busiestMinute(w, TESTCHAR, 0) <= 4, "at most 4 questions in any minute (" .. busiestMinute(w, TESTCHAR, 0) .. ")")
	T.clean(w)
end)

test("all for one T1 (red team, variant 5): a 2.6.4 driver whose D was lost is asked again by herself 30 s on: listed within 60 s of the loss", function()
	local w = T.newWorld({ seed = 38 })
	local d = R.driver(w, dname(1), { rewrite = R.onLists, spot = SPOT, netOnly = true })
	if d.W.RINGS_ON then d.W.Mod("Net.RingList").K.TURN_ON = false end
	T.settle(w)
	T.goOnline(d, { price = 16100 })
	w:advance(10)
	local r = tRider(w, { dname(1) })
	w:advance(20)
	local lost = loseNext(w, dname(1), TESTCHAR, { D = true }, 1)
	local since = w.time
	r.W.UI.Toggle(true)
	local listedAt
	for _ = 1, 300 do
		w:advance(1)
		if not listedAt and listed(r, dname(1)) then listedAt = w.time end
	end
	ok(#lost == 1, "her D was lost")
	ok(listedAt and lost[1] and listedAt - lost[1] <= 60, "listed within 60 s of the loss (" .. tostring(listedAt and lost[1] and listedAt - lost[1]) .. " s; was 62 s)")
	ok(busiestMinute(w, TESTCHAR, since) <= 4, "at most 4 questions in any minute (" .. busiestMinute(w, TESTCHAR, since) .. ")")
	T.clean(w)
end)

-- The pre-mortem's scene T2 under turns: a driver nobody else knows is found only by walking the starter list (spec A10: all
-- starter names while she lists nobody, 2 a round once she lists anybody). With turns on, the rounds held every name the
-- turns did not cover back, starter names too, so once she listed one driver the walk stopped and that driver was never found.
test("all for one T2: with turns on, a rider who lists one driver still walks the starter list, 2 names a round", function()
	local w = T.newWorld({ seed = 39, realm = T.H.FOUNDER_REALM })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	local lone = tDriver(w, "Bee Starter", { netOnly = true })
	w:splitChannel(lone, "alone") -- (nobody hears her on a channel: only a question to her finds her)
	T.settle(w)
	T.goOnline(d1, { price = 16100 })
	w:advance(10)
	local r = tRider(w, { dname(1) })
	w:advance(20)
	r.W.UI.Toggle(true)
	w:advance(30)
	T.goOnline(lone, { price = 16300 })
	w:advance(5)
	ok(listed(r, dname(1)), "she lists her own driver")
	ok(not listed(r, "Bee Starter"), "and not the one nobody knows")
	local list = { unpack(r.W.SEED_FOUNDERS) }
	for _, n in ipairs({ "Cy Away", "Di Away", "Bee Starter", "Ed Away", "Fa Away" }) do list[#list + 1] = n end
	r.W.SEEDS[r.W.FOUNDER_RULESET] = list
	local mark = #w.addonLog
	local foundAt, foundTime
	for s = 1, 300 do
		w:advance(1)
		if not foundAt and listed(r, "Bee Starter") then foundAt, foundTime = s, w.time end
	end
	ok(foundAt, "the driver only the starter list leads to is found (was: never)")
	local qs, most = {}, 0
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == TESTCHAR and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.text:find("^Q~") and type(e.target) == "string"
			and (e.target:find("Away") or e.target:find("Bee Starter")) and e.at <= (foundTime or math.huge) then
			qs[#qs + 1] = e.at
		end
	end
	for i = 1, #qs do
		local n = 0
		for j = i, #qs do if qs[j] - qs[i] < 55 then n = n + 1 end end
		if n > most then most = n end
	end
	ok(most <= 2, "at most 2 starter names a round (" .. most .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A driver known to one other driver (the pre-mortem's scene T10)
---------------------------------------------------------------------------

test("all for one: a driver only one other driver hears is listed from that table, never blinks out while open, and is the rider's own row within 150 s", function()
	local w = T.newWorld({ seed = 34 })
	local ds = {}
	for i = 1, 4 do ds[i] = tDriver(w, dname(i), { netOnly = true }) end
	T.settle(w)
	for i = 1, 4 do T.goOnline(ds[i], { price = 16000 + i * 100 }) end
	w:advance(30)
	local E = "Eve Onlyone"
	w:addBot(E, { spot = SPOT })
	local function eToOne() -- her D reaches the first driver only (the others never hear her)
		w:inject(E, "D~1~" .. SPOT .. "~1413~500~500~6500~~open~1~0~~" .. ds[1].W.VERSION .. "~~~~Stormrage", "WHISPER", ds[1])
	end
	eToOne()
	local r = tRider(w, { dname(1), dname(2) })
	local seen = #qsFrom(w, TESTCHAR)
	r.W.UI.Toggle(true)
	local firstAt, ownAt, gap, longest = nil, nil, 0, 0
	for s = 1, 360 do
		w:advance(1)
		if s % 30 == 0 then eToOne() end
		-- she answers the rider's questions herself, as an open driver does
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			if qs[i].to == E then w:inject(E, "D~1~" .. SPOT .. "~1413~500~500~6500~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r) end
		end
		seen = #qs
		local row = listed(r, E)
		if row and not firstAt then firstAt = s end
		if row and not row.told and not ownAt then ownAt = s end
		if firstAt then
			if row then gap = 0 else gap = gap + 1 end
			if gap > longest then longest = gap end
		end
	end
	ok(firstAt ~= nil, "she is listed (from the first driver's table) (" .. tostring(firstAt) .. " s)")
	ok(longest <= 30, "once listed, never gone for more than 30 s while open (" .. longest .. " s)")
	ok(ownAt and firstAt and ownAt - firstAt <= 150, "the rider holds her on her own word within 150 s of listing her (" .. tostring(ownAt and firstAt and ownAt - firstAt) .. " s)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- One answer per table question, on the footing of a plain answer (fix round after checkpoint A+B)
---------------------------------------------------------------------------

-- The whispers from a driver to one asker since a place in the log, by kind.
local function kindsTo(w, from, target, since)
	local out = { D = 0, Z = 0, M = 0, X = 0, all = 0 }
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.target == target then
			local k = e.text:match("^(%u)")
			if k then out[k] = (out[k] or 0) + 1 end
			out.all = out.all + 1
		end
	end
	return out
end

test("all for one: a table question gets ONE whisper when the asker holds my row; a first one gets my row and the table; with nobody else to tell, my row alone and then the table alone", function()
	local w = T.newWorld({ seed = 31 })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	local d2 = tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(d1) T.goOnline(d2)
	w:advance(30)
	local ver, me = d1.W.VERSION, dname(1)
	w:addBot("New List", { spot = "Orgrimmar" })
	local q = d1.W.Encode("Q", "0", "", "", "", "l", "", ver)
	local qh = d1.W.Encode("Q", "0", "", "", "", "l", "", ver, "", "", "1") -- (field 10: she holds my row)
	local mark = #w.addonLog
	w:inject("New List", q, "WHISPER", d1)
	w:advance(12)
	local a = kindsTo(w, me, "New List", mark)
	eq(a.D, 1, "first question: my row")
	eq(a.Z, 1, "first question: and my table")
	mark = #w.addonLog
	w:inject("New List", qh, "WHISPER", d1)
	w:advance(12)
	a = kindsTo(w, me, "New List", mark)
	eq(a.all, 1, "she holds my row: exactly one whisper (" .. a.D .. " D, " .. a.Z .. " Z)")
	eq(a.Z, 1, "and it is the table")
	-- a lone driver: her row alone first (the table would name nobody else), then the table alone (her own row in it)
	local w2 = T.newWorld({ seed = 32 })
	local d = tDriver(w2, dname(3), { netOnly = true })
	T.settle(w2)
	T.goOnline(d)
	w2:advance(10)
	w2:addBot("New List", { spot = "Orgrimmar" })
	mark = #w2.addonLog
	w2:inject("New List", q, "WHISPER", d)
	w2:advance(12)
	a = kindsTo(w2, dname(3), "New List", mark)
	eq(a.all, 1, "a lone driver's first answer is one whisper") eq(a.D, 1, "her row")
	mark = #w2.addonLog
	w2:inject("New List", qh, "WHISPER", d)
	w2:advance(12)
	a = kindsTo(w2, dname(3), "New List", mark)
	eq(a.all, 1, "and the next is one whisper") eq(a.Z, 1, "the table, her own row in it")
	local RL = d.W.Mod("Net.RingList")
	local rows = 0
	for i = #w2.addonLog, mark + 1, -1 do
		local e = w2.addonLog[i]
		if e.from == dname(3) and e.target == "New List" and e.text:find("^Z~") then
			local m = RL.parseZ and RL.parseZ(select(3, d.W.Decode(e.text))) or nil
			rows = m and #m.rows or -1
			break
		end
	end
	ok(rows ~= 0, "the table carries her own row (" .. rows .. " rows)")
	T.clean(w) T.clean(w2)
end)

test("spec A4 (2.6.6): no second D while the last one is on its way; after 5 s an asker who says she lacks it gets it", function()
	local w = T.newWorld({ seed = 37 })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	local d2 = tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(d1) T.goOnline(d2)
	w:advance(30)
	local ver, me = d1.W.VERSION, dname(1)
	w:addBot("Twice Asker", { spot = "Orgrimmar" })
	local q = d1.W.Encode("Q", "0", "", "", "", "l", "", ver) -- (field 10 empty: "I lack your row")
	local mark = #w.addonLog
	w:inject("Twice Asker", q, "WHISPER", d1)
	w:advance(11)
	local a = kindsTo(w, me, "Twice Asker", mark)
	eq(a.D, 1, "first question: my row")
	-- asked again 11 s after (past the 10 s list gap), still saying she lacks my row: the whole answer (2.6.5 sent the
	-- table alone under 15 s, and a table lists no driver)
	mark = #w.addonLog
	w:inject("Twice Asker", q, "WHISPER", d1)
	w:advance(3)
	a = kindsTo(w, me, "Twice Asker", mark)
	eq(a.D, 1, "she says she lacks it 11 s after the D: it goes again (" .. a.D .. ")")
	eq(a.Z, 1, "with the table")
	-- the same question again at once: that D is still on its way
	mark = #w.addonLog
	w:inject("Twice Asker", q, "WHISPER", d1)
	w:advance(1)
	a = kindsTo(w, me, "Twice Asker", mark)
	eq(a.D, 0, "no second copy within 5 s (" .. a.D .. ")")
	T.clean(w)
end)

-- (3.0.0) On a crowded evening a driver everybody asks gets more questions than whispers can leave. A table question that had waited 6 s
-- went before everything, also when its asker had the driver's row long ago: some of those who knew them from others alone, and had
-- asked for the row itself, heard nothing for a minute. Any driver has a table; this driver's own word comes from nobody else.
test("all for one: a driver asked by more than can be answered sends the D to who lacks it before the table to who holds it", function()
	local w = T.newWorld({ seed = 41 })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	local d2 = tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(d1) T.goOnline(d2)
	w:advance(30)
	local ver, me = d1.W.VERSION, dname(1)
	local plain = d1.W.Encode("Q", "0", "", "", "", "", "", ver)
	local qh = d1.W.Encode("Q", "0", "", "", "", "l", "", ver, "", "", "1") -- (field 10: she holds my row)
	local function name(i, last) return "A" .. string.char(97 + math.floor(i / 26)) .. string.char(97 + i % 26) .. " " .. last end
	for i = 0, 59 do w:addBot(name(i, "Holder"), { spot = "Orgrimmar" }) end
	for i = 0, 7 do w:addBot(name(i, "Newcomer"), { spot = "Orgrimmar" }) end
	local mark, at = #w.addonLog, {}
	for s = 0, 79 do -- (two table questions a second, and from the 20th second on a newcomer every five)
		w:inject(name((2 * s) % 60, "Holder"), qh, "WHISPER", d1)
		w:inject(name((2 * s + 1) % 60, "Holder"), qh, "WHISPER", d1)
		local k = (s - 20) / 5
		if k >= 0 and k < 8 and k % 1 == 0 then
			at[k] = w.time
			w:inject(name(k, "Newcomer"), plain, "WHISPER", d1)
		end
		w:advance(1)
	end
	local held = 0
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == me and e.chatType == "WHISPER" and e.result == 0 and e.target:find("Holder", 1, true) then held = held + 1 end
	end
	ok(held >= 60, "all the turns left over go to the others: " .. held .. " in 80 s")
	for k = 0, 7 do
		local got
		for i = mark + 1, #w.addonLog do
			local e = w.addonLog[i]
			if e.from == me and e.target == name(k, "Newcomer") and e.result == 0 and e.text:find("^D~") then got = got or e.at end
		end
		-- (a second or two; behind a table whose turn it was, NETK.TURN_HELD, up to eight)
		ok(got and got - at[k] <= 8, "newcomer " .. k .. " has my row after " .. tostring(got and got - at[k]) .. " s")
	end
	T.clean(w)
end)

-- (3.0.0) The rider who holds that row may know nobody else: behind the first questions for good, with one of those a second, their table
-- question ran out after 20 s every time, and they went on seeing one driver.
test("all for one: a driver kept busy by first questions still sends the table to a rider who holds the row, before the question runs out", function()
	for _, rate in ipairs({ 1, 1.5 }) do
		local w = T.newWorld({ seed = 43 })
		local d1 = tDriver(w, dname(1), { netOnly = true })
		local d2 = tDriver(w, dname(2), { netOnly = true })
		T.settle(w)
		T.goOnline(d1) T.goOnline(d2)
		w:advance(30)
		local ver, me = d1.W.VERSION, dname(1)
		local plain = d1.W.Encode("Q", "0", "", "", "", "", "", ver)
		local qh = d1.W.Encode("Q", "0", "", "", "", "l", "", ver, "", "", "1") -- (field 10: she holds my row)
		local function name(i) return "A" .. string.char(97 + math.floor(i / 26)) .. string.char(97 + i % 26) .. " Newcomer" end
		for i = 0, 240 * rate do w:addBot(name(i), { spot = "Orgrimmar" }) end
		w:addBot("One Holder", { spot = "Orgrimmar" })
		local k, at, mark = 0, {}, #w.addonLog
		for s = 0, 239 do
			while k < rate * s do w:inject(name(k), plain, "WHISPER", d1) k = k + 1 end
			if s % 60 == 30 then at[#at + 1] = w.time w:inject("One Holder", qh, "WHISPER", d1) end
			w:advance(1)
		end
		local first = 0
		for n, t in ipairs(at) do
			local got
			for i = mark + 1, #w.addonLog do
				local e = w.addonLog[i]
				if e.from == me and e.result == 0 and e.target == "One Holder" and e.at >= t and e.text:find("^Z~") then got = got or e.at - t end
			end
			ok(got and got <= 20, rate .. " a second, question " .. n .. ": the table after " .. tostring(got) .. " s")
		end
		for i = mark + 1, #w.addonLog do
			local e = w.addonLog[i]
			if e.from == me and e.result == 0 and e.chatType == "WHISPER" and e.target:find("Newcomer", 1, true) then first = first + 1 end
		end
		ok(first >= 200, rate .. " a second: and the newcomers have the rest: " .. first .. " in 240 s")
		T.clean(w)
	end
end)

test("all for one: a table discarded under load or refused does not start the gap between answers; the next question is answered", function()
	local w = T.newWorld({ seed = 39 })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	local d2 = tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(d1) T.goOnline(d2)
	w:advance(30)
	local me, RL, NETK = dname(1), d1.W.Mod("Net.RingList"), d1.W.Mod("Net.Base").NETK
	local q = d1.W.Encode("Q", "0", "", "", "", "l", "", d1.W.VERSION)
	local qh = d1.W.Encode("Q", "0", "", "", "", "l", "", d1.W.VERSION, "", "", "1") -- (field 10: she holds my row)
	-- the driver's next send of this kind is refused, once
	local send, refuse = d1.W.SendTo, nil
	d1.W.SendTo = function(name, kind, ...)
		if kind == refuse then refuse = nil return false end
		return send(name, kind, ...)
	end
	local function ask(name, question, secs)
		if not w:player(name) then w:addBot(name, { spot = "Orgrimmar" }) end
		local mark = #w.addonLog
		w:inject(name, question, "WHISPER", d1)
		w:advance(secs or 3)
		return kindsTo(w, me, name, mark)
	end
	-- under load: her row alone, the table dropped; she asks again inside the gap and gets it
	local tables, busy = RL.stats().tables, NETK.TURN_BUSY
	NETK.TURN_BUSY = -1
	local a = ask("Busy Asker", q)
	NETK.TURN_BUSY = busy
	eq(a.D, 1, "under load: my row") eq(a.Z, 0, "and no table")
	eq(RL.stats().tables, tables, "a dropped table is not counted")
	eq(ask("Busy Asker", qh).Z, 1, "the next question is answered with the table")
	eq(RL.stats().tables, tables + 1, "and it counts once it has left")
	-- my row refused: she stays owed and gets row and table on the retry
	refuse = "D"
	a = ask("Row Asker", q, 5)
	eq(a.D, 1, "refused row: sent on the retry") eq(a.Z, 1, "with the table")
	-- the table refused after my row left: the next question gets it
	refuse = "Z"
	a = ask("Table Asker", q)
	eq(a.D, 1, "refused table: my row went") eq(a.Z, 0, "the table did not")
	eq(ask("Table Asker", qh).Z, 1, "the next question is answered with the table")
	-- the table alone refused: nothing left, so she stays owed
	eq(ask("Alone Asker", q, 12).Z, 1, "first: her row and the table")
	refuse = "Z"
	eq(ask("Alone Asker", qh, 5).Z, 1, "a refused table that was the whole answer is tried again")
	T.clean(w)
end)

test("all for one: a busy driver (sixty older askers a minute) still answers a table question within 15 s", function()
	local w = T.newWorld({ seed = 33 })
	local d = tDriver(w, dname(1), { netOnly = true })
	local d2 = tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(d) T.goOnline(d2)
	w:advance(90) -- (past her first free minute)
	local olds = {}
	for i = 1, 120 do
		olds[i] = "Old" .. alpha(i) .. " Asker"
		w:addBot(olds[i], { spot = "Orgrimmar" })
	end
	w:addBot("New List", { spot = "Orgrimmar" })
	local q = d.W.Encode("Q", "0", "", "", "", "l", "", d.W.VERSION)
	-- one older asker a second for two minutes (each asks once), the table question in the middle
	local mark, asked
	for s = 1, 120 do
		w:inject(olds[s], d.W.Encode("Q", "0"), "WHISPER", d)
		if s == 60 then
			mark = #w.addonLog
			w:inject("New List", q, "WHISPER", d)
		end
		w:advance(1)
		if mark and not asked and kindsTo(w, dname(1), "New List", mark).Z > 0 then asked = s - 60 end
	end
	ok(asked and asked <= 15, "her table left within 15 s (" .. tostring(asked) .. ")")
	T.clean(w)
end)

local function askedList(w, to)
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.ask == "l" and q.to == to then return true end
	end
	return false
end

test("all for one: a table's own row of its teller refreshes the rider's first-hand row of her (state, price, heard) and never builds one", function()
	local w = T.newWorld({ seed = 34 })
	local r = tRider(w, { "Bot Turn", "Ghost Turn" })
	w:addBot("Bot Turn", { spot = SPOT })
	w:addBot("Ghost Turn", { spot = SPOT })
	T.settle(w)
	dFrom(w, r, "Bot Turn", r.W.VERSION)
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(3)
	ok(listed(r, "Bot Turn"), "the rider holds her first-hand")
	ok(askedList(w, "Bot Turn"), "the rider asked her for her table")
	local before = listed(r, "Bot Turn").heard
	w:advance(4)
	zFrom(w, r, "Bot Turn", { row("Bot Turn", "b", 7000, 0) })
	w:advance(1)
	local d = listed(r, "Bot Turn")
	eq(d.state, "busy", "her state from her own row") eq(d.price, 7000, "her price from her own row")
	ok(d.heard > before, "heard again")
	ok(not d.told, "still her own first-hand row")
	-- a saved name asked in turn whose table names herself: no row from it
	local ghostAsked = false -- (a saved name of unknown version gets a plain question: chatgpt 9)
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do if q.to == "Ghost Turn" then ghostAsked = true end end
	ok(ghostAsked, "the saved name was asked too")
	zFrom(w, r, "Ghost Turn", { row("Ghost Turn", "o", 6000, 0) })
	w:advance(1)
	ok(not listed(r, "Ghost Turn"), "no row is built from a teller's own row")
	T.clean(w)
end)

test("all for one: one updated driver is asked in turn about once a minute; never twice in a row within a minute", function()
	local w = T.newWorld({ seed = 35 })
	local d = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d)
	w:advance(20)
	local r = tRider(w, { dname(1) })
	r.W.UI.Toggle(true)
	w:advance(40) -- (the opening)
	local mark = #qsFrom(w, TESTCHAR)
	w:advance(300)
	local qs, n, prev, close = qsFrom(w, TESTCHAR), 0, nil, 0
	for i = mark + 1, #qs do
		if qs[i].ask == "l" and qs[i].to == dname(1) then
			n = n + 1
			if prev and qs[i].at - prev < 55 then close = close + 1 end
			prev = qs[i].at
		end
	end
	ok(n >= 4 and n <= 6, "about one table question a minute (" .. n .. " in 300 s)")
	eq(close, 0, "never two within a minute")
	ok(listed(r, dname(1)), "and she stays listed")
	T.clean(w)
end)

-- The rows of the last Z a driver whispered to one player since a place in the log (nil: none).
local function lastZRows(w, d, from, target, since)
	for i = #w.addonLog, (since or 0) + 1, -1 do
		local e = w.addonLog[i]
		if e.from == from and e.target == target and e.chatType == "WHISPER" and e.result == 0 and e.text:find("^Z~") then
			local _, _, f = d.W.Decode(e.text)
			local m = d.W.Mod("Net.RingList").parseZ(f)
			return m and m.rows or nil
		end
	end
	return nil
end

local function goneRow(rows, key)
	for _, r in ipairs(rows or {}) do
		if r.key == key and r.state == "g" then return true end
	end
	return false
end

test("all for one: a driver's row that merely lapses is not told as gone in her tables; one who said X is, for 300 s", function()
	local w = T.newWorld({ seed = 37 })
	local a = tDriver(w, dname(1), { netOnly = true })
	local b = tDriver(w, dname(2), { netOnly = true })
	T.settle(w)
	T.goOnline(a) T.goOnline(b)
	w:advance(30)
	local bk = a.W.Key(dname(2))
	ok(a.W.drivers[bk] and not a.W.drivers[bk].told, "she holds the other driver first-hand")
	w:addBot("New List", { spot = "Orgrimmar" })
	local q = a.W.Encode("Q", "0", "", "", "", "l", "", a.W.VERSION, "", "", "1") -- (she holds the driver's row: the table alone)
	w:inject("New List", a.W.Encode("Q", "0", "", "", "", "l", "", a.W.VERSION), "WHISPER", a) -- (first contact: her D)
	w:advance(12)
	-- her row of the other driver lapses (as an expiry drops it), the other driver still open
	a.W.drivers[bk] = nil
	w:advance(2)
	local mark = #w.addonLog
	w:inject("New List", q, "WHISPER", a)
	w:advance(12)
	local rows = lastZRows(w, a, dname(1), "New List", mark)
	ok(rows ~= nil, "a table went")
	eq(goneRow(rows, bk), false, "a lapsed row is not told as gone")
	-- the other driver says she closed
	w:advance(30)
	ok(a.W.drivers[bk], "heard again first-hand")
	T.goOffline(b)
	w:advance(15)
	mark = #w.addonLog
	w:inject("New List", q, "WHISPER", a)
	w:advance(12)
	rows = lastZRows(w, a, dname(1), "New List", mark)
	ok(goneRow(rows, bk), "her X makes her a gone row of the table")
	T.clean(w)
end)

test("all for one: a driver who closes tells the other drivers before any rider; riders who held her from a table lose her within 45 s; one who asks her gets an X", function()
	local w = T.newWorld({ seed = 38 })
	local ds = {}
	for i = 1, 3 do ds[i] = tDriver(w, dname(i), { netOnly = true }) end
	T.settle(w)
	for i = 1, 3 do T.goOnline(ds[i]) end
	w:advance(30)
	local rs = {}
	for i = 1, 20 do
		rs[i] = tRider(w, { dname(1), dname(2), dname(3) }, { name = "Rd" .. alpha(i) .. " Look" })
		rs[i].W.UI.Toggle(true)
	end
	w:advance(150)
	local gone = dname(3)
	local held, heldTold = {}, {}
	for i, r in ipairs(rs) do
		local d = listed(r, gone)
		if d then held[i] = true if d.told then heldTold[i] = true end end
	end
	local mark = #w.addonLog
	T.goOffline(ds[3])
	local lostAt = {}
	for s = 1, 60 do
		w:advance(1)
		for i, r in ipairs(rs) do
			if held[i] and not lostAt[i] and not listed(r, gone) then lostAt[i] = s end
		end
	end
	-- the order of her X whispers
	local firstRider, lastDriver
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == gone and e.chatType == "WHISPER" and e.result == 0 and e.text:find("^X") then
			if e.target == dname(1) or e.target == dname(2) then lastDriver = i
			elseif not firstRider then firstRider = i end
		end
	end
	ok(lastDriver ~= nil, "the other drivers were told")
	ok(not firstRider or lastDriver < firstRider, "the drivers before any rider")
	local n, late = 0, {}
	for i in pairs(heldTold) do
		n = n + 1
		if not lostAt[i] or lostAt[i] > 45 then late[#late + 1] = tostring(lostAt[i]) end
	end
	eq(table.concat(late, ","), "", "every rider who held her from a table lost her within 45 s (" .. n .. " such riders)")
	T.clean(w)
end)

test("all for one: an older driver a fresh table names is asked herself at most once in 300 s; with no table naming her, on the rounds' schedule", function()
	local w = T.newWorld({ seed = 39 })
	local d = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d)
	w:advance(10)
	local OLD = "Old Timer"
	w:addBot(OLD, { spot = SPOT })
	local function oldToDriver() -- the older driver's D reaches the updated driver (she holds her first-hand)
		w:inject(OLD, "D~1~" .. SPOT .. "~1413~500~500~6200~~open~1~0~~2.6.3~~~~Stormrage", "WHISPER", d)
	end
	oldToDriver()
	local r = tRider(w, { dname(1), OLD })
	r.W.UI.Toggle(true)
	local seen, firstD = #qsFrom(w, TESTCHAR), nil
	local plain = {}
	for s = 1, 400 do
		w:advance(1)
		if s % 60 == 0 then oldToDriver() end
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			if qs[i].to == OLD then
				dFrom(w, r, OLD, "2.6.3", 6200)
				firstD = firstD or qs[i].at
				if qs[i].ask ~= "l" then plain[#plain + 1] = qs[i].at end
			end
		end
		seen = #qs
	end
	ok(listed(r, OLD), "the older driver is listed")
	local after = 0
	for _, at in ipairs(plain) do if at > firstD + 60 then after = after + 1 end end
	ok(after <= 2, "asked herself at most once in 300 s while tables name her (" .. after .. " plain questions after the first minute)")
	T.clean(w)
end)

test("all for one: the only driver, never listed yet, loses her first two answers: she is not benched for 300 s, and is listed within 90 s of the second loss", function()
	local w = T.newWorld({ seed = 40 })
	local d = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d, { price = 16100 })
	local r = tRider(w, { dname(1) })
	w:advance(30)
	local lost = loseNext(w, dname(1), TESTCHAR, ANSWERS, 2)
	r.W.UI.Toggle(true)
	local listedAt
	for _ = 1, 300 do
		w:advance(1)
		if not listedAt and listed(r, dname(1)) then listedAt = w.time end
	end
	ok(#lost == 2, "two answers were lost (" .. #lost .. ")")
	ok(listedAt and lost[2] and listedAt - lost[2] <= 90, "listed within 90 s of the second loss (" .. tostring(listedAt and lost[2] and listedAt - lost[2]) .. " s)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Spec A6, nothing depends on arrival order, on the ask-in-turn path (the shuffle of reorder_265_test, World:reorderWhispers)
---------------------------------------------------------------------------

-- A rider asking in turn, her teller "Lig Teller" (2.6.5, heard first-hand) answering every table question with answer(),
-- which hands the whispers over in the order it chooses. Returns the world, the rider and serve(seconds).
local function turnScene(seed, answer)
	local w = T.newWorld({ seed = seed })
	local r = tRider(w, { "Lig Teller" })
	w:addBot("Lig Teller", { spot = SPOT })
	T.settle(w)
	dFrom(w, r, "Lig Teller", r.W.VERSION)
	w:advance(1)
	r.W.UI.Toggle(true)
	local seen, n = #qsFrom(w, TESTCHAR), 0
	-- serve(seconds[, untilN]): stops early once the teller has had untilN questions
	local function serve(seconds, untilN)
		for _ = 1, seconds do
			w:advance(1)
			local qs = qsFrom(w, TESTCHAR)
			for i = seen + 1, #qs do
				if qs[i].to == "Lig Teller" and qs[i].ask == "l" then n = n + 1 answer(w, r, n) end
			end
			seen = #qs
			if untilN and n >= untilN then return true end
		end
		return untilN == nil
	end
	return w, r, serve, function() return n end
end

test("spec A6: a D and its table swapped on the ask-in-turn path end as in order", function()
	local function run(tableFirst)
		local w, r, serve = turnScene(41, function(w2, r2)
			local z = function() zFrom(w2, r2, "Lig Teller", { row("Lig Teller", "o", 6500, 0, 1), row("Bea Other", "o", 6200, 4, 1) }) end
			local d = function() dFrom(w2, r2, "Lig Teller", r2.W.VERSION, 6500) end
			if tableFirst then z() d() else d() z() end
		end)
		w:addBot("Bea Other", { spot = SPOT })
		serve(20)
		local lig, bea = listed(r, "Lig Teller"), listed(r, "Bea Other")
		local out = { lig = lig and not lig.told and lig.price or "none", bea = bea and bea.told and bea.price or "none" }
		T.clean(w)
		return out
	end
	local inOrder, swapped = run(false), run(true)
	eq(inOrder.lig, 6500, "in order: the teller first-hand at her new price")
	eq(inOrder.bea, 6200, "in order: the told row")
	eq(swapped.lig, inOrder.lig, "table first: the same first-hand row")
	eq(swapped.bea, inOrder.bea, "table first: the same told row")
end)

test("spec A6: an X overtaken by another driver's older table: the closed driver is not listed again", function()
	local function run(xFirst)
		local tableOf = function(w2, r2)
			-- built before Ann closed: Ann open, her word 30 s old
			zFrom(w2, r2, "Lig Teller", { row("Lig Teller", "o", 6000, 0, 1), row("Ann Closer", "o", 6100, 30, 1) })
		end
		local closeNow = false
		local w, r, serve, asked = turnScene(42, function(w2, r2)
			dFrom(w2, r2, "Lig Teller", r2.W.VERSION)
			if closeNow then
				if xFirst then w2:inject("Ann Closer", r2.W.Encode("X"), "WHISPER", r2) tableOf(w2, r2)
				else tableOf(w2, r2) w2:inject("Ann Closer", r2.W.Encode("X"), "WHISPER", r2) end
				closeNow = false
			end
		end)
		w:addBot("Ann Closer", { spot = SPOT })
		dFrom(w, r, "Ann Closer", r.W.VERSION)
		serve(10)
		ok(listed(r, "Ann Closer"), "Ann listed first-hand before she closes")
		closeNow = true
		ok(serve(200, asked() + 1), "the teller was asked again")
		serve(5)
		local gone1 = listed(r, "Ann Closer") == nil
		serve(120) -- (more tables from the teller, which no longer name her)
		local gone2 = listed(r, "Ann Closer") == nil
		T.clean(w)
		return gone1, gone2
	end
	local a1, a2 = run(true)
	ok(a1 and a2, "X then the older table: Ann stays gone")
	local b1, b2 = run(false)
	ok(b1 and b2, "the older table then X: Ann gone too")
end)

test("spec A6: two tables of one question swapped: the newer word of a told row stands", function()
	local function run(newerFirst)
		local w, r, serve = turnScene(43, function(w2, r2, n)
			if n ~= 2 then return dFrom(w2, r2, "Lig Teller", r2.W.VERSION) end
			local older = function() zFrom(w2, r2, "Lig Teller", { row("Lig Teller", "o", 6000, 0, 1), row("Bea Other", "o", 6000, 30, 1) }) end
			local newer = function() zFrom(w2, r2, "Lig Teller", { row("Lig Teller", "o", 6000, 0, 1), row("Bea Other", "b", 7000, 1, 1) }) end
			if newerFirst then newer() older() else older() newer() end
		end)
		w:addBot("Bea Other", { spot = SPOT })
		ok(serve(200, 2), "the teller was asked twice")
		serve(5)
		local bea = listed(r, "Bea Other")
		local out = bea and (bea.state .. " " .. tostring(bea.price)) or "none"
		T.clean(w)
		return out
	end
	eq(run(false), "busy 7000", "in order: busy at 7000")
	eq(run(true), "busy 7000", "the newer table first: still busy at 7000")
end)

test("spec A6: three drivers, every whisper shuffled (seeds 1 to 12): the rider lists them at their prices, and the one who closes goes", function()
	local bad = {}
	for seed = 1, 12 do
		local w = T.newWorld({ seed = 50 + seed })
		local ds = {}
		for i = 1, 3 do ds[i] = tDriver(w, dname(i), { netOnly = true }) end
		T.settle(w)
		for i = 1, 3 do T.goOnline(ds[i], { price = 16000 + i * 100 }) end
		w:advance(30)
		local r = tRider(w, { dname(1) })
		w:reorderWhispers(seed, 2)
		r.W.UI.Toggle(true)
		w:advance(60)
		for i = 1, 3 do
			local d = listed(r, dname(i))
			if not (d and d.price == 16000 + i * 100) then bad[#bad + 1] = "seed " .. seed .. ": " .. dname(i) .. " " .. (d and tostring(d.price) or "not listed") end
		end
		T.goOffline(ds[3])
		w:advance(90)
		if listed(r, dname(3)) then bad[#bad + 1] = "seed " .. seed .. ": " .. dname(3) .. " still listed 90 s after closing" end
		for i = 1, 2 do
			if not listed(r, dname(i)) then bad[#bad + 1] = "seed " .. seed .. ": " .. dname(i) .. " lost" end
		end
		T.clean(w)
	end
	eq(#bad, 0, table.concat(bad, "; "))
end)


---------------------------------------------------------------------------
-- Spec v2 (13 Dec 2026): A2 the opening's order, A4 the table's draw, B12 the place in a table header, B6/A5 no ghosts
---------------------------------------------------------------------------

-- n open first-hand rows of this version at SPOT, heard at time t as a channel would set them (alike in every client)
local function channelRows(c, n, t, prefix)
	local keys = {}
	for i = 1, n do
		local name = (prefix or "Ch") .. alpha(i) .. " Drv"
		local key = c.W.Key(name)
		c.W.drivers[key] = { key = key, name = name, addr = name, state = "open", price = 6000, dest = SPOT, team = 3, seats = 0,
			heard = t, via = "CHANNEL", chanAt = t, ver = c.W.VERSION, proto = c.W.PROTO }
		keys[i] = key
	end
	return keys
end

test("spec A2 v2: 20 riders open in the same 10 s while a channel is live: no driver is sent more than twice her even share of the opening questions", function()
	local w = T.newWorld({ seed = 61 })
	local rs = {}
	for i = 1, 20 do rs[i] = tRider(w, {}, { name = "Ro" .. alpha(i) .. " Look" }) end
	T.settle(w)
	local N, count = 6, {}
	for _, r in ipairs(rs) do
		local t = now(r)
		channelRows(r, N, t)
		local c = r.W.Mod("Net.RingTurn").candidates(t, false)
		for j = 1, 2 do
			local e = c[j]
			if e then count[e.key] = (count[e.key] or 0) + 1 end
		end
	end
	local total, most = 0, 0
	for _, n in pairs(count) do total, most = total + n, math.max(most, n) end
	eq(total, 40, "every rider's opening names two drivers")
	local share = total / N
	ok(most <= 2 * share, "no driver over twice her even share (" .. most .. " of " .. total .. ", share " .. string.format("%.1f", share) .. ")")
	T.clean(w)
end)

test("spec A2 v2: the opening's order is favourites, then drivers who answered her by whisper (the latest first), then the rest; with no channel it asks as today", function()
	local w = T.newWorld({ seed = 62 })
	local r = tRider(w, {})
	T.settle(w)
	local t = now(r)
	local keys = channelRows(r, 5, t)
	local fb = r.W.Mod("Net.Base").fb
	fb.answeredAt[keys[2]] = t - 30
	fb.answeredAt[keys[4]] = t - 10
	r.W.ToggleFav(keys[5])
	local c = r.W.Mod("Net.RingTurn").candidates(t, false)
	eq(c[1] and c[1].key, keys[5], "the favourite first")
	eq(c[2] and c[2].key, keys[4], "then the one who answered her last")
	eq(c[3] and c[3].key, keys[2], "then the one who answered her before")
	-- no channel: every row is a whisper of her own question, heard at different times: the latest first, as today
	r.W.ToggleFav(keys[5])
	for i, key in ipairs(keys) do
		local d = r.W.drivers[key]
		d.via, d.chanAt, d.heard, d.whisperAt = "WHISPER", nil, t - 10 * i, t - 10 * i
		fb.answeredAt[key] = t - 10 * i
	end
	c = r.W.Mod("Net.RingTurn").candidates(t, false)
	local got = {}
	for i = 1, 5 do got[i] = c[i] and c[i].key or "-" end
	eq(table.concat(got, ","), table.concat(keys, ","), "no channel: the latest answer first, as today")
	T.clean(w)
end)

test("spec A4 v2: 30 open drivers on one live channel and a rider who hears no channel: within 10 table answers she has been told every one of them", function()
	local w = T.newWorld({ seed = 63 })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d1)
	w:advance(30)
	local ver, me = d1.W.VERSION, dname(1)
	w:addBot("Deck Asker", { spot = SPOT })
	for i = 1, 30 do w:addBot("Dk" .. alpha(i) .. " Drv", { spot = SPOT }) end -- (real players: a whisper to one does not bounce)
	local q = d1.W.Encode("Q", "0", "", "", "", "l", "", ver)
	local start = #w.addonLog
	for _ = 1, 14 do
		channelRows(d1, 30, now(d1), "Dk")
		w:inject("Deck Asker", q, "WHISPER", d1)
		w:advance(14) -- (past the 10 s gap, which starts when her table leaves)
	end
	-- every table she sent the asker, in order (one may leave late, in the next question's seconds)
	local seen, answers, after3, most = {}, 0, nil, 0
	for i = start + 1, #w.addonLog do
		local e = w.addonLog[i]
		if answers < 10 and e.from == me and e.target == "Deck Asker" and e.chatType == "WHISPER" and e.result == 0 and e.text:find("^Z~") then
			local _, _, f = d1.W.Decode(e.text)
			local m = d1.W.Mod("Net.RingList").parseZ(f)
			answers = answers + 1
			most = math.max(most, #m.rows)
			for _, row2 in ipairs(m.rows) do
				if row2.key ~= d1.W.Key(me) then seen[row2.key] = true end
			end
			if answers == 3 then
				after3 = 0
				for _ in pairs(seen) do after3 = after3 + 1 end
			end
		end
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	eq(answers, 10, "ten tables")
	ok(most <= 12, "at most 12 rows a table (" .. most .. ")")
	eq(n, 30, "every one of the 30 told within 10 answers")
	eq(after3, 30, "drawn, not the freshest: three answers to one asker name all 30 (" .. tostring(after3) .. ")")
	T.clean(w)
end)

test("spec B12 v2: a table header carries her channel place; '3' reads as hears; 'abc', '0', '-3', '2.5', '401' as no place; an M byte for byte as today", function()
	local w = T.newWorld({ seed = 64 })
	local r = tRider(w, {})
	T.settle(w)
	local RL = r.W.Mod("Net.RingList")
	local rows = { row("Hdr Driver") }
	local plainZ = RL.buildZ("f", rows, nil, SPOT)
	local plainM = RL.buildM("f", rows, nil, SPOT)
	ok(plainZ[1] == "0" or plainZ[1] == "1", "without the channel walk: today's flag (" .. tostring(plainZ[1]) .. ")")
	r.W.ChannelPlaceFlag = function() return "3" end
	local z = RL.buildZ("f", rows, nil, SPOT)
	eq(z[1], "3", "a Z's first header field is her place")
	local m = RL.parseZ(z)
	eq(m.hears, true, "'3' reads as hears the channel")
	eq(m.chanPlace, 3, "and as place 3")
	eq(table.concat(RL.buildM("f", rows, nil, SPOT), "~"), table.concat(plainM, "~"), "an M is byte for byte today's")
	r.W.ChannelPlaceFlag = function() return "abc" end
	eq(RL.buildZ("f", rows, nil, SPOT)[1], plainZ[1], "a flag that is not a place: today's flag")
	r.W.ChannelPlaceFlag = nil
	for _, bad in ipairs({ "abc", "0", "-3", "2.5", "401", "" }) do
		local f = { bad }
		for i = 2, #z do f[i] = z[i] end
		local m2 = RL.parseZ(f)
		eq(m2 and m2.chanPlace, nil, "'" .. bad .. "' is no place")
		if bad ~= "401" then eq(m2 and m2.hears, false, "'" .. bad .. "' does not read as hears") end
	end
	local one = { "1" }
	for i = 2, #z do one[i] = z[i] end
	eq(RL.parseZ(one).hears, true, "2.6.4's '1' still reads as hears")
	-- the answering driver's place goes to the channel walk as one voice of hers, when that module is there
	local got
	r.W.modules["Net.ChannelSlots"] = r.W.modules["Net.ChannelSlots"] or { seq = 0, deps = {}, opts = {} }
	r.W.Mod("Net.ChannelSlots").noteNamed = function(key, i) got = key .. "=" .. tostring(i) end
	w:addBot("Hdr Teller", { spot = SPOT })
	local hk = r.W.Key("Hdr Teller") -- (an answer to my question: chatgpt 6, an unasked table names nothing)
	r.W.Mod("Net.RingTurn").TT.asked[hk] = { at = now(r), rec = { sentAt = now(r) }, why = "poll" }
	RL.heardZ("Hdr Teller", "Hdr Teller", hk, z, "WHISPER")
	eq(got, r.W.Key("Hdr Teller") .. "=3", "her own table's header names her place")
	T.clean(w)
end)

-- (spec B6 v2/v3) a rider with Lig Teller (who answers every table question with her D and a table that calls cDriver closed) and
-- cDriver held first-hand; viaChannel: cDriver's latest own word reached the rider on a channel
local function closedScene(seed, viaChannel, cAnswers, whisperAgo)
	local w = T.newWorld({ seed = seed })
	local r = tRider(w, { "Lig Teller" })
	w:addBot("Lig Teller", { spot = SPOT })
	w:addBot("Cha Driver", { spot = SPOT })
	T.settle(w)
	local ver = r.W.VERSION
	dFrom(w, r, "Lig Teller", ver)
	dFrom(w, r, "Cha Driver", ver)
	w:advance(1)
	local d = listed(r, "Cha Driver")
	if viaChannel then
		-- (v4: held on a channel's word alone = no whispered D of hers in the last 660 s, the whisper rule's own life; whisperAgo
		-- 30 or 400: one that long ago)
		d.whisperAt = now(r) - (whisperAgo or 700)
		r.W.Mod("Net.Base").fb.answeredAt[d.key] = d.whisperAt
		d.chanAt, d.via = now(r), "CHANNEL"
	end
	r.W.UI.Toggle(true)
	local seen, askedC, toldSince = #qsFrom(w, TESTCHAR), 0, nil
	local function serve(seconds, onEach)
		for _ = 1, seconds do
			w:advance(1)
			local qs = qsFrom(w, TESTCHAR)
			for i = seen + 1, #qs do
				if qs[i].to == "Lig Teller" and qs[i].ask == "l" then
					dFrom(w, r, "Lig Teller", ver)
					zFrom(w, r, "Lig Teller", { row("Cha Driver", "g", 0, 0, 1) })
					local cd = listed(r, "Cha Driver")
					if cd and cd.told and not toldSince then toldSince = qs[i].at end
				end
				if qs[i].to == "Cha Driver" then
					askedC = askedC + 1
					-- (she answers only a question sent after a table called her closed: the liar's word comes first)
					if cAnswers and toldSince and qs[i].at > toldSince then dFrom(w, r, "Cha Driver", ver) end
				end
			end
			seen = #qs
			if onEach then onEach() end
		end
	end
	return w, r, serve, function() return askedC end
end

test("spec B6 v2: a liar's 'closed' about an open channel driver costs her one question and under 60 s unbookable, never the row", function()
	local w, r, serve, askedC = closedScene(65, true, true)
	local toldFor, maxRun, run = 0, 0, 0
	serve(120, function()
		local d = listed(r, "Cha Driver")
		if d and d.told then toldFor, run = toldFor + 1, run + 1 else run = 0 end
		maxRun = math.max(maxRun, run)
		ok(d ~= nil, "her row is never removed")
	end)
	ok(toldFor > 0, "the table's 'closed' made her row a told row (not bookable)")
	ok(maxRun < 60, "unbookable under 60 s at a time (" .. maxRun .. " s)")
	ok(askedC() >= 1, "she was asked herself")
	local d = listed(r, "Cha Driver")
	ok(d and not d.told, "her own answer made the row hers again")
	T.clean(w)
end)

test("spec B6 v2: a closed driver whose channel X was lost stops being bookable at the first table that says so; gone 150 s later when she never answers", function()
	local w, r, serve = closedScene(66, true, false)
	local firstTold
	local t0 = now(r)
	serve(200, function()
		local d = listed(r, "Cha Driver")
		if not firstTold and (not d or d.told) then firstTold = now(r) - t0 end
	end)
	ok(firstTold ~= nil and firstTold <= 15, "not bookable from the first table's 'closed' (" .. tostring(firstTold) .. " s)")
	eq(listed(r, "Cha Driver"), nil, "gone when she never answers")
	T.clean(w)
end)

test("spec B6 v2 / A5: a table's 'closed' never touches a row the driver whispered herself", function()
	local w, r, serve = closedScene(67, false, false)
	serve(60, function()
		local d = listed(r, "Cha Driver")
		ok(d and not d.told, "her whispered row stays hers")
	end)
	T.clean(w)
end)

test("spec A5 v3: a whispered D, her channel 'still here' 30 s later, then a liar's 'closed': she stays bookable", function()
	local w, r, serve = closedScene(69, true, false, 30)
	serve(60, function()
		local d = listed(r, "Cha Driver")
		ok(d and not d.told, "a channel only adds: her whispered row keeps its standing")
	end)
	T.clean(w)
end)

test("spec A5 v3: a whispered D 400 s ago, her channel 'still here' 30 s ago, then a liar's 'closed': she stays bookable", function()
	-- (v4: with no channel her whispered row ignores a liar's "closed" for all its 660 s; a channel takes none of that away)
	local w, r, serve = closedScene(73, true, false, 400)
	listed(r, "Cha Driver").chanAt = now(r) - 30
	serve(60, function()
		local d = listed(r, "Cha Driver")
		ok(d and not d.told, "a channel only adds: her whispered row keeps its standing for the whisper's own life")
	end)
	T.clean(w)
end)

test("spec A4 v3: a table question's one name is a driver the rider holds by whisper only, when she has one", function()
	local w = T.newWorld({ seed = 70 })
	local r = tRider(w, {})
	T.settle(w)
	local t = now(r)
	local keys = channelRows(r, 29, t)
	local lone = r.W.Key("Lone Whisperer")
	r.W.drivers[lone] = { key = lone, name = "Lone Whisperer", addr = "Lone Whisperer", state = "open", price = 6000, dest = SPOT, team = 3,
		seats = 0, heard = t, whisperAt = t, via = "WHISPER", ver = r.W.VERSION, proto = r.W.PROTO }
	local RTm = r.W.Mod("Net.RingTurn")
	local inner = RTm.pickHint
	ok(type(inner) == "function", "the hint picker is reachable")
	local named = 0
	for i = 1, 20 do
		if inner(keys[(i % 29) + 1], t) == "Lone Whisperer" then named = named + 1 end
	end
	eq(named, 20, "every question to a channel driver names the driver she lacks")
	r.W.drivers[lone] = nil
	ok(inner(keys[1], t) ~= nil, "with nobody by whisper only, a channel driver as today")
	T.clean(w)
end)

test("spec A4 v3: 29 drivers on a live channel and one who is on none: every channel driver holds her first-hand within 15 minutes of riders' questions", function()
	-- three real channel drivers who also hold 26 more channel drivers (so each table carries a random 11 of 28), one real driver
	-- on no channel whom only the rider has heard (by whisper), and a rider with her window open for 15 minutes. With the random
	-- hint about 1 question in 18 names her; v3's hint names her at once.
	local w = T.newWorld({ seed = 71 })
	local chans = {}
	for i = 1, 3 do chans[i] = tDriver(w, dname(i), { netOnly = true }) end
	local lone = tDriver(w, "Lone Nochan", { netOnly = true })
	w:splitChannel(lone, "none")
	for i = 1, 26 do w:addBot("Fk" .. alpha(i) .. " Drv", { spot = SPOT }) end -- (real players: a whisper to one does not bounce)
	T.settle(w)
	for _, c in ipairs(chans) do T.goOnline(c) end
	T.goOnline(lone)
	w:advance(30)
	local names = { dname(1), dname(2), dname(3), "Lone Nochan" }
	local r = tRider(w, names)
	T.settle(w)
	local kl = r.W.Key("Lone Nochan")
	-- (the rider sends no names of her own: only a question's one name may introduce the lone driver)
	r.W.Mod("Net.Base").NETK.GOSSIP_CAP = 0
	-- each second: the channel keeps every channel driver fresh (heard on it now), in the drivers and in the rider; the rider's
	-- 26 extra rows are of an older version, so she asks only the four real drivers in turn
	local function channelSecond()
		for _, c in ipairs(chans) do channelRows(c, 26, now(c), "Fk") end
		local t = now(r)
		for _, key in ipairs(channelRows(r, 26, t, "Fk")) do r.W.drivers[key].ver = "2.6.4" end
		for i = 1, 3 do
			local d = listed(r, dname(i))
			if d and not d.told then d.chanAt, d.via = t, "CHANNEL" end
		end
	end
	channelSecond()
	r.W.UI.Toggle(true)
	local t0, heldAt = now(r), {}
	for _ = 1, 900 do
		w:advance(1)
		channelSecond()
		for i, c in ipairs(chans) do
			local d = c.W.drivers[c.W.Key("Lone Nochan")]
			if not heldAt[i] and d and not d.told then heldAt[i] = now(r) - t0 end
		end
		if heldAt[1] and heldAt[2] and heldAt[3] then break end
	end
	local tables, hinted = 0, 0
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.ask == "l" and q.to ~= "Lone Nochan" then
			tables = tables + 1
			if q.fields[9] == "Lone Nochan" then hinted = hinted + 1 end
		end
	end
	local rd = listed(r, "Lone Nochan")
	ok(rd and not rd.told and not rd.chanAt, "the rider holds her by whisper only")
	eq(kl, chans[1].W.Key("Lone Nochan"), "one key for her")
	for i = 1, 3 do
		ok(heldAt[i] ~= nil, "channel driver " .. i .. " holds her first-hand within 15 minutes (" .. tostring(heldAt[i]) .. " s; questions "
			.. tables .. ", naming her " .. hinted .. ")")
	end
	T.clean(w)
end)

test("spec A1 v3 (none itself): no channel anywhere, two open drivers she knows and her window open: the rider lists both at least 9 tenths of the time after the first minute", function()
	-- (REPORT of the 5144 run: 50% on a branch without ask in turn; this is the whisper side alone, on the ask-in-turn path)
	local w = T.newWorld({ seed = 72 })
	local a = tDriver(w, dname(1), { netOnly = true })
	local b = tDriver(w, dname(2), { netOnly = true })
	w:splitChannel(a, "none-a")
	w:splitChannel(b, "none-b")
	T.settle(w)
	T.goOnline(a) T.goOnline(b)
	w:advance(30)
	local r = tRider(w, { dname(1), dname(2) })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(60)
	local samples, got = 0, { 0, 0 }
	for _ = 1, 228 do -- (19 minutes, a look every 5 s)
		w:advance(5)
		samples = samples + 1
		for i = 1, 2 do
			local d = listed(r, dname(i))
			if d and not d.told and d.state == "open" then got[i] = got[i] + 1 end
		end
	end
	for i = 1, 2 do
		ok(got[i] >= 0.9 * samples, "driver " .. i .. " listed " .. got[i] .. " of " .. samples .. " looks")
	end
	T.clean(w)
end)

test("spec A1 v3 (none itself, 2.6.4 drivers): no channel anywhere, two drivers who answer the 2.6.4 way: how often the rider lists both after the first minute (printed, not gated)", function()
	-- (day-one worlds are mostly 2.6.4 drivers, asked the old way, a round every NETK.OPEN_EVERY = 60 s while the window is open;
	-- the 50% figure was measured on that path)
	local w = T.newWorld({ seed = 74 })
	local drivers = {}
	for i = 1, 2 do
		local d = R.driver(w, dname(i), { rewrite = R.onLists, spot = SPOT, netOnly = true })
		if d.W.RINGS_ON then d.W.Mod("Net.RingList").K.TURN_ON = false end
		w:splitChannel(d, "none-" .. i)
		drivers[i] = d
	end
	T.settle(w)
	for _, d in ipairs(drivers) do T.goOnline(d) end
	w:advance(30)
	local r = tRider(w, { dname(1), dname(2) })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(60)
	local samples, got = 0, { 0, 0 }
	for _ = 1, 228 do -- (19 minutes, a look every 5 s)
		w:advance(5)
		samples = samples + 1
		for i = 1, 2 do
			local d = listed(r, dname(i))
			if d and not d.told and d.state == "open" then got[i] = got[i] + 1 end
		end
	end
	print(("  spec A1 v3 (2.6.4 drivers): listed %d and %d of %d looks"):format(got[1], got[2], samples))
	T.clean(w)
end)

test("spec A5 v2 (closing): a closing driver whispers 'closed' to a driver whose own D reached her, also one last heard 400 s ago by whisper; never to a row merely staged on screen", function()
	local w = T.newWorld({ seed = 68 })
	local d1 = tDriver(w, dname(1), { netOnly = true })
	T.settle(w)
	T.goOnline(d1)
	w:advance(30)
	w:addBot("Old Whisperer", { spot = SPOT })
	w:addBot("Staged Row", { spot = SPOT })
	dFrom(w, d1, "Old Whisperer", d1.W.VERSION)
	w:advance(1)
	local t = now(d1)
	local ow = d1.W.Key("Old Whisperer")
	local d = d1.W.drivers[ow]
	ok(d ~= nil, "the real driver is held")
	d.heard, d.whisperAt = t - 400, t - 400
	d1.W.Mod("Net.Base").fb.lastBeacon[ow] = nil -- (that record is kept 330 s; her row lives longer)
	local sk = d1.W.Key("Staged Row")
	d1.W.drivers[sk] = { name = "Staged Row", key = sk, dest = SPOT, price = 5000, state = "open", team = 3, service = "Staged Rides", heard = t }
	local mark = #w.addonLog
	T.goOffline(d1)
	w:advance(30)
	local toOld, toStaged = 0, 0
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == dname(1) and e.chatType == "WHISPER" and e.result == 0 and e.text:find("^X") then
			if e.target == "Old Whisperer" then toOld = toOld + 1 end
			if e.target == "Staged Row" then toStaged = toStaged + 1 end
		end
	end
	ok(toOld >= 1, "the driver heard 400 s ago by whisper is told")
	eq(toStaged, 0, "nothing to a row staged on screen")
	T.clean(w)
end)
