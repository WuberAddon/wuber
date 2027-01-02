-- Whom a rider asks once the window is open, and that every one of a crowd gets an answer: forty who open at once, a question on the channel said
-- twice, the names of a table while the minute's questions are used up, whose table is asked for, a favourite's row that is about to
-- lapse, and all of it after an update from 2.9.5 with /reload alone. Releases 2.6.3 to 4.2.0 may say that they have a gold mark (fields 25
-- and 34 of a D): such a driver gets what every driver gets. Real network code.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local S = dofile(T.dir .. "/lib/strangers.lua")
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(T.H)

local GOLD, ME, TELLER = "Gold Lock", "Bea Looker", "Pop Teller"
local OLDER = "3.0.3"

local function client(w, name, o)
	o = o or {}
	o.light = true
	local c = Swarm.addClient(w, name, o)
	S.knows(c.W)
	return c
end
local function K(c) return c.W.Mod("Net.Base").NETK end
-- a rider alone on their channel name
local function lonely(seed, opts)
	local w = T.newWorld({ seed = seed })
	opts = opts or {}
	opts.rewrite, opts.packed, opts.turn = R.onLists, true, true
	local r = R.rider(w, ME, opts)
	S.knows(r.W)
	w:splitChannel(r, "lonely")
	r.W.Mod("Net.Rings").K.MIN_VER = OLDER
	return w, r
end
-- r hears that driver; mark: they say that they have the gold mark and a proof of it
local function hear(w, r, name, mark, chat)
	S.hear(w, r, name, { ver = OLDER, price = 15000, chat = chat, flag = mark and "1" or "", held = mark and "1" or "" })
end
-- a table of a teller's, by whisper: these drivers, open
local function tableFrom(w, r, from, names)
	local rows = {}
	for _, n in ipairs(names) do rows[#rows + 1] = { name = n, state = "o", price = 16000, age = 3, mark = 1 } end
	local fields = r.W.Mod("Net.RingList").buildZ("f", rows, nil, "Ratchet")
	w:inject(from, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
end

test("rider turns: forty riders who open together all have the driver on their list after a minute and a quarter, and each gets an answer of their own", function()
	local w = T.newWorld({ seed = 2 })
	Swarm.fastClock(w)
	local d = client(w, GOLD, { driver = true })
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(20)
	local rs = {}
	for i = 1, 40 do
		rs[i] = client(w, "Rid" .. string.char(97 + (i - 1) % 26) .. string.char(97 + math.floor((i - 1) / 26)) .. " Crowd")
		w:advance(0.3)
	end
	w:advance(5)
	local from = w.time
	for _, c in ipairs(rs) do Swarm.setWindow(c, true) end
	w:advance(75)
	local key, answered = rs[1].W.Key(GOLD), {}
	for _, c in ipairs(rs) do
		local top = c.W.DriversSorted()[1]
		eq(top and top.key, key, c.player.name .. ": their list has filled")
	end
	w:advance(225)
	for _, m in ipairs(w:messages("D", GOLD, "WHISPER")) do if m.at >= from then answered[m.target] = true end end
	for _, c in ipairs(rs) do ok(answered[c.player.name], c.player.name .. " got an answer") end
	T.clean(w)
end)

-- (a rider who has just come asks on the channel and waits for a D there)
test("rider turns: a rider whose question on the channel got no answer asks there again, and the driver's row comes on the channel within 6 s", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = client(w, GOLD, { driver = true })
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(100)
	local function asks() w:inject("Askaa Lift", "Q~1~~~~~~~" .. d.W.VERSION .. "~abcd", "CHANNEL", nil, nil, d.W.CHANNEL) end
	asks()
	w:advance(d.W.Mod("Net.ChannelSlots").K.COLD_GAP)
	local from, n = w.time, 0
	asks()
	w:advance(6)
	for _, m in ipairs(w:messages("D", GOLD, "CHANNEL")) do if m.at >= from then n = n + 1 end end
	ok(n >= 1, "the row on the channel")
	T.clean(w)
end)

-- A teller's table names `names` once the opening's questions have used up the room of the minute. gate: they are listed only once a whisper got
-- there (else at once). Returns when each was asked after that (seconds), up to `secs`, and whom the list has by then.
local function busyOpening(names, secs, gate)
	local w, r = lonely(1)
	T.settle(w)
	for _, n in ipairs(names) do w:addBot(n, { spot = "Ratchet" }) end
	w:addBot(TELLER, { spot = "Ratchet" })
	hear(w, r, TELLER, false, "WHISPER")
	r.W.UI.Toggle(true)
	w:advance(3)
	local sentQ, NETK = r.W.fallback.qSent, K(r)
	NETK.REACH_GATE = gate
	while #sentQ < NETK.REACH_OPEN do sentQ[#sentQ + 1] = r.env.GetTime() end -- (an opening's own room as well)
	local from, at, on = #T.msgs(w, "Q", ME, "WHISPER"), {}, {}
	tableFrom(w, r, TELLER, names)
	for t = 1, secs do
		w:advance(1)
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = from + 1, #qs do at[qs[i].target] = at[qs[i].target] or t end
		from = #qs
	end
	for _, n in ipairs(names) do on[n] = r.W.drivers[r.W.Key(n)] and r.W.drivers[r.W.Key(n)].told or false end
	T.clean(w)
	return at, on
end
test("rider turns: when the opening's questions have used up the minute the names of a table wait for room, and then every one of them is asked", function()
	local names = { "Ann Told", "Bea Told", GOLD, "Dot Told", "Eve Told" }
	for _, gate in ipairs({ true, false }) do
		local how = gate and "not listed yet: " or "listed: "
		local at, on = busyOpening(names, 100, gate)
		for _, n in ipairs(names) do
			ok(at[n] and at[n] > 8, how .. n .. " is asked, but not at once: " .. tostring(at[n]))
			eq(on[n], true, how .. n .. " is on the list")
		end
	end
end)

-- Whom `turns` table questions of a rider's go to who has heard `others` more drivers. told: GOLD is known from a table. mark: GOLD says that
-- they have the mark. Returns how many went, and how many of them to GOLD.
local function tablesAsked(others, turns, told, mark)
	local w, r = lonely(3)
	T.settle(w)
	hear(w, r, GOLD, mark, "WHISPER")
	for i = 1, others do hear(w, r, "Near " .. string.char(64 + i) .. "a", false, "WHISPER") end
	local TT, key, fb = r.W.Mod("Net.RingTurn").TT, r.W.Key(GOLD), r.W.Mod("Net.Base").fb
	if told then r.W.drivers[key] = nil end
	r.W.UI.Toggle(true)
	w:advance(1)
	if told then
		tableFrom(w, r, T.msgs(w, "Q", ME, "WHISPER")[1].target, { GOLD })
		w:advance(1)
		ok(r.W.drivers[key] and r.W.drivers[key].told, "setup: listed from a table")
	end
	local n, gold = 0, 0
	for turn = 0, turns do -- (0: the opening's own)
		if turn > 0 then
			TT.asked, TT.last, TT.recheck, TT.turns, TT.nextAt = {}, nil, {}, 0, r.env.GetTime()
			fb.qSent, fb.qAt, TT.tableQ = {}, {}, {}
		end
		local from = turn == 0 and 0 or #T.msgs(w, "Q", ME, "WHISPER")
		w:advance(2)
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = from + 1, #qs do
			if qs[i].text:find("^Q~%d+~[^~]*~[^~]*~[^~]*~[^~]*~l~") then
				n = n + 1
				if qs[i].target == GOLD then gold = gold + 1 end
			end
		end
	end
	T.clean(w)
	return n, gold
end
test("rider turns: a driver who says they have a gold mark is asked for their table as often as if they did not say so", function()
	for _, c in ipairs({ { 4, 40 }, { 0, 3 }, { 4, 40, true } }) do
		local n, gold = tablesAsked(c[1], c[2], c[3], true)
		local n2, gold2 = tablesAsked(c[1], c[2], c[3], false)
		local tag = c[1] .. " others" .. (c[3] and ", known from a table" or "") .. ": "
		ok(n >= 3 and gold >= 1, tag .. "setup: table questions went, some to them: " .. gold .. " of " .. n)
		eq(gold .. " of " .. n, gold2 .. " of " .. n2, tag .. "saying so and not")
	end
end)

test("rider turns: while the window is open a favourite is asked before their channel row lapses, and stays listed by their own answer; the others lapse unasked", function()
	for seed = 1, 3 do
		local w = T.newWorld({ seed = seed })
		local r = client(w, ME)
		T.settle(w)
		Swarm.setWindow(r, true)
		w:advance(5)
		hear(w, r, GOLD, true)
		w:advance(5) -- (the window's first question for a table goes to them)
		local FAV, all = "Fay Lock", { GOLD, "Fay Lock" }
		for i = 1, 22 do all[#all + 1] = "Dr" .. string.char(96 + i) .. " Lock" end
		r.W.db.favs[r.W.Key(FAV)] = true
		for _, n in ipairs(all) do hear(w, r, n, n == GOLD) end
		r.W.WhisperRound = function() end -- (the window's own rounds and table questions are off here: only the question before the end counts)
		r.W.Mod("Net.Discovery").mapMay = function() return false end
		local seen, n, off = #T.msgs(w, "Q", ME, "WHISPER"), {}, {}
		for t = 1, 400 do
			w:advance(1)
			local qs = T.msgs(w, "Q", ME, "WHISPER")
			for i = seen + 1, #qs do
				local to = qs[i].target
				n[to] = (n[to] or 0) + 1
				if to == GOLD or to == FAV then hear(w, r, to, to == GOLD, "WHISPER") end
			end
			seen = #qs
			for _, name in ipairs({ GOLD, FAV }) do
				local row = r.W.drivers[r.W.Key(name)]
				if not row or row.told then off[name] = off[name] or t end
			end
		end
		local tag = "seed " .. seed .. ": "
		ok(off[GOLD] ~= nil, tag .. "one who says they have a mark goes like everybody")
		eq(n[GOLD], nil, tag .. "and is not asked for it")
		eq(off[FAV], nil, tag .. "the favourite is gone after")
		ok((n[FAV] or 0) >= 1 and n[FAV] <= 5, tag .. "questions to them: " .. tostring(n[FAV]))
		T.clean(w)
	end
end)

-- (the game loads only the files it knew when it started: none that came after 2.9.5)
test("rider turns: after an update from 2.9.5 with /reload alone the opening, the names of a table and the next turns are asked as ever", function()
	local names = { "Ann Told", "Bea Told" }
	for _, gate in ipairs({ true, false }) do
		local how = gate and "not listed yet: " or "listed: "
		local w, r = lonely(1, { knownFiles = { Wuber = Old.get("2.9.5").known } })
		K(r).REACH_GATE = gate
		T.settle(w)
		for _, n in ipairs({ GOLD, "Near Aa", "Near Ba" }) do
			w:addBot(n, { spot = "Ratchet" })
			hear(w, r, n, true, "WHISPER")
		end
		for _, n in ipairs(names) do w:addBot(n, { spot = "Ratchet" }) end
		r.W.UI.Toggle(true)
		w:advance(2)
		local TT, asked = r.W.Mod("Net.RingTurn").TT, T.msgs(w, "Q", ME, "WHISPER")
		ok(#asked >= 1, how .. "the opening asks")
		tableFrom(w, r, asked[1].target, names)
		w:advance(40)
		for _, n in ipairs(names) do
			ok(r.W.drivers[r.W.Key(n)], how .. n .. " is listed")
			ok(#T.msgs(w, "Q", ME, "WHISPER", n) >= 1, how .. n .. " is asked")
		end
		local before = #T.msgs(w, "Q", ME, "WHISPER")
		TT.asked, TT.last, TT.recheck, TT.turns, TT.nextAt = {}, nil, {}, 0, r.env.GetTime()
		r.W.fallback.qSent, r.W.fallback.qAt, TT.tableQ = {}, {}, {}
		w:advance(3)
		ok(#T.msgs(w, "Q", ME, "WHISPER") > before, how .. "the next turn asks")
		T.clean(w)
	end
end)
