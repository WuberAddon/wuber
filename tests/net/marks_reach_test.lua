-- Net/Vig.lua (2.9.19): a VIG mark reaches everybody on a busy evening. One proof on the channel for the riders who wait, a
-- proof that checked out kept for the next session, a question lost in a crowd not counted, and a check that finds its moment
-- at a busy portal. Real network code on both sides (light clients), real proofs made with the test key.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local V = dofile(T.dir .. "/lib/vig.lua")
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(T.H)

local GOLD, ME, OTHER = "Vig Lock", "Gold Rider", "Pop Lock"
local TWIN = "Vig Lock-CAMWOW EU4 Realm 7"

local function client(w, name, o)
	o = o or {}
	if o.light == nil then o.light = true end
	local c = Swarm.addClient(w, name, o)
	if c.W.ProofCheck then V.use(c.W) end
	return c
end
local function marks(c) return c.W.Mod("Net.Vig").marks() end
local function K(c) return c.W.Mod("Net.Base").NETK end
local function sent(w, kind, from, chat, since)
	local out = {}
	for _, m in ipairs(w:messages(kind, from, chat)) do
		if not since or (m.at or 0) >= since then out[#out + 1] = m end
	end
	return out
end
local function fieldsOf(text)
	local f = {}
	for v in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
	return f
end
-- questions for a proof, from that player
local function asks(w, from)
	local n = 0
	for _, m in ipairs(w:messages("Q", from, "WHISPER")) do
		if fieldsOf(m.text)[13] == "1" then n = n + 1 end
	end
	return n
end
-- messages of a kind from name never arrive (until w.loseOff)
local function lose(w, kind, from, chat)
	local real = w.sendAddon
	w.sendAddon = function(self, c, prefix, text, ch, ...)
		if not w.loseOff and c.player.name == from and text:match("^([^~]*)") == kind and (not chat or ch == chat) then return 0 end
		return real(self, c, prefix, text, ch, ...)
	end
end
-- a driver with the mark, open
local function driver(w, o)
	o = o or {}
	o.driver = true
	local d = client(w, GOLD, o)
	ok(V.unlock(d.W), "the proof is taken")
	return d
end
-- a rider alone, the window open
local function rider(o)
	local w = T.newWorld()
	local r = client(w, ME, o)
	T.settle(w)
	Swarm.setWindow(r, true)
	w:advance(5)
	return w, r
end
local function back(r)
	V.use(r.W)
	Swarm.setWindow(r, true)
end
local function reload(w, r)
	local n = w:reload(r)
	back(n)
	w:advance(5)
	return n
end
-- logs out, edit(saved data) changes what is on the disk, logs in again; before(client) runs before the first second
local function relog(w, r, edit, before)
	local saved = w:logout(r)
	if edit then edit(saved.Wuber) end
	w:advance(5)
	local n = client(w, ME, { saved = saved })
	if before then before(n) end
	back(n)
	w:advance(10)
	return n
end
local function claim(w, r, name, o)
	o = o or {}
	V.hear(w, r, name, { flag = o.flag or "1", held = o.held or "1", rs = o.rs, chat = o.chat })
end
-- claimed and proven the ordinary way
local function proven(w, r, name)
	claim(w, r, name)
	V.prove(w, r, name, (V.proof(name)))
	w:advance(4)
	ok(r.W.IsVig(name), "setup: " .. name .. " is proven")
end
-- claims every 20 s; the second in which the gold came, whether they were ever left out
local function watch(w, r, name, secs, o)
	local gold, hidden
	for s = 0, secs - 1 do
		if s % 20 == 0 then claim(w, r, name, o) w:advance(0.5) else w:advance(1) end
		if not gold and r.W.IsVig(name) then gold = s + 1 end
		hidden = hidden or r.W.IsHidden(name)
	end
	return gold, hidden or false
end
local function kept(c)
	local n, all = 0, rawget(c.env, "WuberDB").vigKept
	for _, of in pairs(type(all) == "table" and all or {}) do
		for _ in pairs(type(of) == "table" and of or {}) do n = n + 1 end
	end
	return n
end
local function countChecks(r)
	local real, log = r.W.ProofCheck, { n = 0 }
	r.W.ProofCheck = function(text, name, ...)
		if name ~= "wuber" then log.n = log.n + 1 end
		return real(text, name, ...)
	end
	return log
end

---------------------------------------------------------------------------
-- 1. Riders who wait get one proof on the channel
---------------------------------------------------------------------------

test("marks reach: forty riders who open together all see the gold within a minute, and everybody has them on the list once their lists have filled", function()
	local w = T.newWorld({ seed = 2 })
	Swarm.fastClock(w)
	local d = driver(w)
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
	w:advance(60)
	local key = rs[1].W.Key(GOLD)
	for _, c in ipairs(rs) do
		eq(c.W.IsVig(key), true, c.player.name .. ": gold")
		eq(c.W.IsHidden(key), false, c.player.name)
	end
	w:advance(15) -- (their own answer, a D, reaches the last of forty about a minute after they opened, with this mend and without it)
	for _, c in ipairs(rs) do
		local top = c.W.DriversSorted()[1]
		eq(top and top.key, key, c.player.name .. ": their list has filled")
	end
	w:advance(225)
	local ch, wh = sent(w, "VG", GOLD, "CHANNEL", from), sent(w, "VG", GOLD, "WHISPER", from)
	ok(#ch >= 1, "a proof went to the channel")
	for i = 2, #ch do ok(ch[i].at - ch[i - 1].at >= K(d).VIG_PUBLIC - 1, "apart: " .. (ch[i].at - ch[i - 1].at)) end
	ok(#ch + #wh <= 12, "few proofs for forty riders: " .. #ch .. " on the channel, " .. #wh .. " whispered")
	local answered = {}
	for _, m in ipairs(sent(w, "D", GOLD, "WHISPER", from)) do answered[m.target] = true end
	for _, c in ipairs(rs) do ok(answered[c.player.name], c.player.name .. " got an answer") end
	T.clean(w)
end)

-- a question for the proof from a player who is online without a client
local function question(w, d, name)
	V.online(w, name)
	w:inject(name, "Q~1~1~~~~~~2.9.18~~~~1", "WHISPER", d)
end
local function names(from, to)
	local out = {}
	for i = from, to do out[#out + 1] = "Ask" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)) .. " Rider" end
	return out
end

test("marks reach: one who waits gets a whisper, several get one proof on the channel, and those stay apart whoever asks", function()
	local w = T.newWorld()
	local d = driver(w)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(30)
	local first = #sent(w, "VG", GOLD, "CHANNEL")
	local all = names(1, 7)
	question(w, d, all[1])
	w:advance(8)
	eq(#sent(w, "VG", GOLD, "CHANNEL"), first, "one alone: nothing on the channel")
	eq(#sent(w, "VG", GOLD, "WHISPER"), 1, "a whisper")
	for i = 2, 4 do question(w, d, all[i]) end
	w:advance(8)
	eq(#sent(w, "VG", GOLD, "CHANNEL"), first + 1, "three wait: one on the channel")
	eq(#sent(w, "VG", GOLD, "WHISPER"), 1, "and no whisper to them")
	-- three more right after it: they wait for the next one, which keeps its distance
	for i = 5, 7 do question(w, d, all[i]) end
	w:advance(12)
	eq(#sent(w, "VG", GOLD, "CHANNEL"), first + 1, "not yet")
	eq(#sent(w, "VG", GOLD, "WHISPER"), 1, "and no whispers meanwhile")
	w:advance(25)
	eq(#sent(w, "VG", GOLD, "CHANNEL"), first + 2, "the next one")
	-- one of them asks again: they did not hear it, so a whisper
	question(w, d, all[3])
	w:advance(8)
	local wh = sent(w, "VG", GOLD, "WHISPER")
	eq(#wh, 2, "asked again: a whisper")
	eq(wh[2].target, all[3])
	-- a crowd that asks all the time, new riders every few seconds
	local from = w.time
	for round = 1, 24 do
		for _, n in ipairs(names(round * 5 + 5, round * 5 + 9)) do question(w, d, n) end
		w:advance(5)
	end
	local ch = sent(w, "VG", GOLD, "CHANNEL", from)
	ok(#ch >= 2 and #ch <= 5, "in two minutes: " .. #ch)
	for i = 2, #ch do ok(ch[i].at - ch[i - 1].at >= K(d).VIG_PUBLIC - 1, "apart: " .. (ch[i].at - ch[i - 1].at)) end
	T.clean(w)
end)

test("marks reach: a proof for the channel that does not come back counts for nothing: everybody is whispered as before", function()
	local w = T.newWorld()
	local d = driver(w)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(30)
	lose(w, "VG", GOLD, "CHANNEL")
	local all = names(1, 3)
	for _, n in ipairs(all) do question(w, d, n) end
	w:advance(40)
	local got = {}
	for _, m in ipairs(sent(w, "VG", GOLD, "WHISPER")) do got[m.target] = true end
	for _, n in ipairs(all) do ok(got[n], n .. " got a whisper") end
	T.clean(w)
end)

test("marks reach: a driver's proof on the channel leaves an outbox that is full of answers", function()
	local w = T.newWorld()
	local d = driver(w)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(30)
	local first = #sent(w, "VG", GOLD, "CHANNEL")
	-- sixty plain questions in a few seconds: a minute of answers, one a second
	for i = 1, 60 do
		local n = "Qq" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)) .. " Rider"
		V.online(w, n)
		w:inject(n, "Q~1~1~~~~~~2.9.18", "WHISPER", d)
		if i % 10 == 0 then w:advance(1) end
	end
	local before = #w:messages(nil, GOLD, "WHISPER")
	for _, n in ipairs(names(1, 3)) do question(w, d, n) end
	w:advance(15)
	eq(#sent(w, "VG", GOLD, "CHANNEL"), first + 1, "out within 15 s")
	local went = #w:messages(nil, GOLD, "WHISPER") - before
	ok(went >= 10, "and the answers went on meanwhile: " .. went)
	T.clean(w)
end)

-- (a driver with a crew says busy and open again at every summon: six D a minute, which is all the channel's minute holds)
test("marks reach: a driver whose own D fills the channel's minute still gets the proof out there, and the D goes on", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20 -- (the channels as in the game: six messages a minute)
	local d = driver(w)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(30)
	local CH = d.W.Mod("Net.Channels")
	eq(d.W.CHANNEL_CYCLE_ON, true, "the channel's own budget is on")
	ok(#sent(w, "VG", GOLD, "CHANNEL") >= 1, "setup: her first proof went to the channel")
	-- her D takes every place of the minute as it comes free (the stand-in for a state that changes at every summon)
	local real, went, last = CH.mayTransmit, 0, -100
	local function sayD() -- (one every 10 s: six a minute, each in the second a place comes free)
		if w.time - last < 10 or not (CH.room() and real("D")) then return end
		went, last = went + 1, w.time
		d.W.Mod("Net.Beacons").sentD() -- (as after every D of hers on the channel)
	end
	CH.mayTransmit = function(kind, ...)
		if kind ~= "D" then sayD() end -- (her D is there first)
		return real(kind, ...)
	end
	local from = w.time
	for _ = 1, 420 do
		sayD()
		w:advance(1)
	end
	local ch = sent(w, "VG", GOLD, "CHANNEL", from)
	ok(#ch >= 1, "the proof that follows her D now and then went out: " .. #ch)
	ok(#ch <= 2, "now and then: " .. #ch)
	ok(went >= 6 * 6, "and her D kept nearly every place: " .. went)
	-- riders who wait: the same
	from, went = w.time, 0
	local rate = d.W.Mod("Net.ChannelScale").rate()
	for _, n in ipairs(names(1, 3)) do question(w, d, n) end
	for _ = 1, 40 do
		sayD()
		w:advance(1)
	end
	eq(#sent(w, "VG", GOLD, "CHANNEL", from), 1, "one for those who wait, within 40 s")
	eq(#sent(w, "VG", GOLD, "WHISPER"), 0, "and no whispers")
	ok(went >= 3, "D meanwhile: " .. went)
	ok(d.W.Mod("Net.ChannelScale").rate() <= rate, "her own proof is no driver's row in the count that spaces her D")
	T.clean(w)
end)

-- (a rider who has just come asks on the channel and waits for a D there: the answer comes first)
test("marks reach: a proof on the channel is not her offer: a rider who asks there just then still gets the D at once", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = driver(w)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(100)
	local function asks() w:inject("Askaa Lift", "Q~1~~~~~~~" .. d.W.VERSION .. "~abcd", "CHANNEL", nil, nil, d.W.CHANNEL) end
	asks()
	w:advance(d.W.Mod("Net.ChannelSlots").K.COLD_GAP)
	local from = w.time
	asks() -- (her second try: no answer reached her, so the drivers say it on the channel)
	d.W.Mod("Net.Base").channelSent(true, d.W.CHANNEL, false, "VG") -- (her proof went out in the same moment)
	w:advance(6)
	ok(#sent(w, "D", GOLD, "CHANNEL", from) >= 1, "her D on the channel within 6 s of the question")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. A proof that checked out is kept for the next session
---------------------------------------------------------------------------

for _, how in ipairs({ "reload", "login" }) do
	test("marks kept: after a " .. how .. " the gold is back within ten seconds of their claim, and nobody is asked", function()
		local w, r = rider()
		proven(w, r, GOLD)
		eq(kept(r), 1, "one proof is saved")
		r = how == "reload" and reload(w, r) or relog(w, r)
		eq(r.W.IsVig(GOLD), false, "not before they claim it")
		local gold, hidden = watch(w, r, GOLD, 40)
		ok(gold and gold <= 10, "gold after " .. tostring(gold))
		eq(hidden, false)
		eq(asks(w, ME), 0, "nobody was asked")
		eq(r.W.DriversSorted()[1].key, r.W.Key(GOLD), "first")
		T.clean(w)
	end)
end

-- a table of a teller's, by whisper: these drivers, open
local function tableFrom(w, r, from, names)
	local rows = {}
	for _, n in ipairs(names) do rows[#rows + 1] = { name = n, state = "o", price = 6000, age = 3, mark = 1 } end
	local fields = r.W.Mod("Net.RingList").buildZ("f", rows, nil, "Ratchet")
	w:inject(from, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
end

-- (3.0.0: until then such a driver was asked first and at once)
test("marks kept: a driver known from a table only, whose proof is saved, is asked in the same turn as without it; gold only on their own word, and at once then", function()
	local function scene(seed, held)
		local w = T.newWorld({ seed = seed })
		local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
		V.use(r.W)
		w:splitChannel(r, "lonely")
		r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
		if held then r.W.db.vigKept = { [r.W.RulesetKnown()] = { [r.W.Key(GOLD)] = { p = (V.proof(GOLD)), by = GOLD, at = r.env.time() } } } end
		T.settle(w)
		local names, TELLER = { "Ann Told", "Bea Told", "Cyd Told", "Dot Told", GOLD, "Eve Told", "Fay Told" }, "Pop Teller"
		for _, n in ipairs(names) do w:addBot(n, { spot = "Ratchet" }) end
		w:addBot(TELLER, { spot = "Ratchet" })
		V.hear(w, r, TELLER, { ver = r.W.VERSION, chat = "WHISPER" })
		r.W.UI.Toggle(true)
		local told, asked, order, gold = nil, nil, {}, nil
		local seen = #T.msgs(w, "Q", ME, "WHISPER")
		for t = 1, 90 do
			w:advance(1)
			local row = r.W.drivers[r.W.Key(GOLD)]
			if row and row.told then
				told = told or t
				eq(r.W.IsVig(GOLD), false, "no gold on the table's word")
			end
			if asked and not gold and r.W.IsVig(GOLD) then gold = t end
			local qs = T.msgs(w, "Q", ME, "WHISPER")
			for i = seen + 1, #qs do
				if qs[i].target == TELLER and not told then
					tableFrom(w, r, TELLER, names)
				elseif not asked then
					order[#order + 1] = t .. " " .. qs[i].target
					if qs[i].target == GOLD then
						asked = t
						if held then V.hear(w, r, GOLD, { flag = "1", held = "1", chat = "WHISPER", ver = r.W.VERSION }) end
					end
				end
			end
			seen = #qs
			if gold then break end
		end
		T.clean(w)
		return told, asked, table.concat(order, ", "), gold
	end
	for seed = 1, 3 do
		local tag = "seed " .. seed .. ": "
		local _, _, plain = scene(seed, false)
		local told, asked, order, gold = scene(seed, true)
		ok(told and asked, tag .. "setup: listed from the table and asked")
		eq(order, plain, tag .. "whom the rider asks until then, and when")
		ok(gold and gold - asked <= 10, tag .. "gold " .. tostring(gold and gold - asked) .. " s after their own word")
	end
end)

-- A rider alone on their channel name, turns on; the proofs of `held` are saved. A teller's table names `names` once the opening's questions
-- have used up the room of the minute. gate: they are listed only once a whisper got there (else at once). Returns when each was asked after that (seconds), up to `secs`
local function busyOpening(held, names, secs, gate)
	local w = T.newWorld({ seed = 1 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	V.use(r.W)
	w:splitChannel(r, "lonely")
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	local of = {}
	for _, n in ipairs(held) do of[r.W.Key(n)] = { p = (V.proof(GOLD)), by = n, at = r.env.time() } end -- (whose it is shows only once they answer)
	r.W.db.vigKept = { [r.W.RulesetKnown()] = of }
	T.settle(w)
	local TELLER = "Pop Teller"
	for _, n in ipairs(names) do w:addBot(n, { spot = "Ratchet" }) end
	w:addBot(TELLER, { spot = "Ratchet" })
	V.hear(w, r, TELLER, { ver = r.W.VERSION, chat = "WHISPER" })
	r.W.UI.Toggle(true)
	w:advance(3)
	local sentQ, NETK = r.W.fallback.qSent, K(r)
	NETK.REACH_GATE = gate
	while #sentQ < NETK.REACH_OPEN do sentQ[#sentQ + 1] = r.env.GetTime() end -- (an opening's own room as well)
	local from, at = #T.msgs(w, "Q", ME, "WHISPER"), {}
	tableFrom(w, r, TELLER, names)
	for t = 1, secs do
		w:advance(1)
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = from + 1, #qs do at[qs[i].target] = at[qs[i].target] or t end
		from = #qs
	end
	if not gate or secs > NETK.REACH_HOLD then for _, n in ipairs(names) do ok(r.W.drivers[r.W.Key(n)] and r.W.drivers[r.W.Key(n)].told, "setup: " .. n .. " is listed from the table") end end
	T.clean(w)
	return at
end

-- (3.0.0: until then they had a room of their own, three questions in 70 s)
local function same(a, b, names, what)
	for _, n in ipairs(names) do eq(a[n], b[n], what .. n .. " is asked at") end
end
test("marks kept: a driver whose proof is saved waits like the others when the opening's questions have used up the minute", function()
	local names = { "Ann Told", "Bea Told", GOLD, "Dot Told", "Eve Told" }
	for _, gate in ipairs({ true, false }) do
		local how = gate and "not listed yet: " or "listed: "
		same(busyOpening({ GOLD }, names, 45, gate), busyOpening({}, names, 45, gate), names, how)
	end
end)

test("marks kept: there is no room of its own for drivers whose proof is saved, however many are saved", function()
	local held = { "Ann Told", "Bea Told", "Cyd Told", "Dot Told", "Eve Told", "Fay Told" }
	for _, gate in ipairs({ true, false }) do
		local with, without = busyOpening(held, held, 8, gate), busyOpening({}, held, 8, gate)
		same(with, without, held, gate and "not listed yet: " or "listed: ")
		if gate then eq(next(with), nil, "the minute is used up: nobody is asked at once") end
	end
end)

-- Whom `turns` table questions of a rider's go to who has heard `others` more drivers. told: the marked one is known from a table. plain: they
-- have no mark.
local function tablesAsked(others, turns, told, plain)
	local w = T.newWorld({ seed = 3 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	w:splitChannel(r, "lonely")
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	V.hear(w, r, GOLD, { ver = r.W.VERSION, chat = "WHISPER", flag = plain and "" or "1", held = plain and "" or "1" })
	for i = 1, others do V.hear(w, r, "Near " .. string.char(64 + i) .. "a", { ver = r.W.VERSION, chat = "WHISPER" }) end
	local TT, key, fb = r.W.Mod("Net.RingTurn").TT, r.W.Key(GOLD), r.W.Mod("Net.Base").fb
	ok(r.W.drivers[key] and (marks(r)[key] ~= nil and marks(r)[key].held or false) == not plain, "setup: whether they say that they have a mark")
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

test("marks reach: a driver with a mark is asked for a table as often as the same driver without one", function()
	for _, c in ipairs({ { 4, 40 }, { 0, 3 }, { 4, 40, true } }) do
		local n, gold = V.apart(1, tablesAsked, c[1], c[2], c[3])
		local n2, gold2 = V.apart(1, tablesAsked, c[1], c[2], c[3], true)
		local tag = c[1] .. " others" .. (c[3] and ", known from a table" or "") .. ": "
		ok(n >= 3 and gold >= 1, tag .. "setup: table questions went, some to them: " .. gold .. " of " .. n)
		eq(gold .. " of " .. n, gold2 .. " of " .. n2, tag .. "with a mark and without")
	end
end)

test("marks kept: while the window is open a favourite is asked before their channel row lapses, and stays listed by their own answer; one with the mark lapses like the others", function()
	for seed = 1, 3 do
		local w = T.newWorld({ seed = seed })
		local r = client(w, ME)
		T.settle(w)
		Swarm.setWindow(r, true)
		w:advance(5)
		proven(w, r, GOLD)
		local FAV, all = "Fay Lock", { GOLD, "Fay Lock" }
		for i = 1, 22 do all[#all + 1] = "Dr" .. string.char(96 + i) .. " Lock" end
		r.W.db.favs[r.W.Key(FAV)] = true
		local function say(name, chat) V.hear(w, r, name, { flag = name == GOLD and "1" or "", held = name == GOLD and "1" or "", chat = chat, ver = r.W.VERSION }) end
		for _, n in ipairs(all) do say(n) end
		r.W.WhisperRound = function() end -- (the window's own rounds and table questions are off here: only the question before the end counts)
		r.W.Mod("Net.Discovery").mapMay = function() return false end
		local seen, n, off = #T.msgs(w, "Q", ME, "WHISPER"), {}, {}
		for t = 1, 400 do
			w:advance(1)
			local qs = T.msgs(w, "Q", ME, "WHISPER")
			for i = seen + 1, #qs do
				local to = qs[i].target
				n[to] = (n[to] or 0) + 1
				if to == GOLD or to == FAV then say(to, "WHISPER") end
			end
			seen = #qs
			for _, name in ipairs({ GOLD, FAV }) do
				local row = r.W.drivers[r.W.Key(name)]
				if not row or row.told then off[name] = off[name] or t end
			end
		end
		local tag = "seed " .. seed .. ": "
		ok(off[GOLD] ~= nil, tag .. "the one with the mark goes like everybody (3.0.0)")
		eq(n[GOLD], nil, tag .. "and is not asked for it")
		eq(off[FAV], nil, tag .. "the favourite is gone after")
		ok((n[GOLD] or 0) <= 5 and (n[FAV] or 0) <= 5, tag .. "questions: " .. tostring(n[GOLD]) .. ", " .. tostring(n[FAV]))
		T.clean(w)
	end
end)

test("marks kept: the saved text is never believed: another sender, no claim, another world, a revoked number", function()
	-- somebody else under the same name (another server of the type) gets nothing from it
	local w, r = rider()
	proven(w, r, GOLD)
	r = relog(w, r)
	local gold, hidden = watch(w, r, TWIN, 60)
	eq(gold, nil, "another sender: no gold")
	eq(hidden, false, "and not left out")
	T.clean(w)
	-- no claim, no gold
	w, r = rider()
	proven(w, r, GOLD)
	r = relog(w, r)
	gold = watch(w, r, GOLD, 60, { flag = "", held = "" })
	eq(gold, nil, "no claim: no gold")
	T.clean(w)
	-- another world: it counts nowhere there, and is still there back home
	w, r = rider()
	proven(w, r, GOLD)
	r = relog(w, r, nil, function(c) c.W.RulesetKnown = function() return "EU-RP" end end)
	gold, hidden = watch(w, r, GOLD, 60, { rs = "" })
	eq(gold, nil, "another world: no gold")
	eq(hidden, false)
	r = relog(w, r)
	gold = watch(w, r, GOLD, 40)
	ok(gold and gold <= 10, "back home: gold after " .. tostring(gold))
	T.clean(w)
	-- a world that is not known yet: it waits
	w, r = rider()
	proven(w, r, GOLD)
	local known
	r = relog(w, r, nil, function(c) known = c.W.RulesetKnown c.W.RulesetKnown = function() end end)
	eq((watch(w, r, GOLD, 40)), nil, "not known: no gold")
	r.W.RulesetKnown = known
	gold = watch(w, r, GOLD, 40)
	ok(gold and gold <= 25, "known: gold after " .. tostring(gold))
	T.clean(w)
	-- a number that counts no more
	w, r = rider()
	proven(w, r, GOLD)
	r = relog(w, r, nil, function(c) c.W.VIG_REVOKED = { [9] = true } end)
	gold, hidden = watch(w, r, GOLD, 60)
	eq(gold, nil, "revoked: no gold")
	eq(hidden, false, "and not left out for it")
	eq(kept(r), 0, "and it is saved no longer")
	T.clean(w)
end)

test("marks kept: a saved text that fails means nothing: no gold, nobody left out, and the driver is asked as if nothing were saved", function()
	local other = V.proof(OTHER)
	local function each(db, fn)
		for _, of in pairs(db.vigKept) do
			for key, e in pairs(of) do fn(of, key, e) end
		end
	end
	local edits = {
		["another's proof"] = function(db) each(db, function(_, _, e) e.p = other end) end,
		["one letter"] = function(db) each(db, function(_, _, e) e.p = e.p:sub(1, 20) .. (e.p:sub(21, 21) == "x" and "y" or "x") .. e.p:sub(22) end) end,
		["cut short"] = function(db) each(db, function(_, _, e) e.p = e.p:sub(1, 90) end) end,
		["huge"] = function(db) each(db, function(_, _, e) e.p = ("A"):rep(200000) end) end,
		["a number for the text"] = function(db) each(db, function(_, _, e) e.p = 7 end) end,
		["no sender"] = function(db) each(db, function(_, _, e) e.by = nil end) end,
		["a table for the sender"] = function(db) each(db, function(_, _, e) e.by = {} end) end,
		["no time"] = function(db) each(db, function(_, _, e) e.at = "soon" end) end,
		["true for the entry"] = function(db) each(db, function(of, key) of[key] = true end) end,
		["a text for the world"] = function(db) for world in pairs(db.vigKept) do db.vigKept[world] = "x" end end,
		["a number for the store"] = function(db) db.vigKept = 0 / 0 end,
		["a list for the store"] = function(db) db.vigKept = { 1, "x", {}, true } end,
	}
	local order = {}
	for what in pairs(edits) do order[#order + 1] = what end
	table.sort(order)
	for _, what in ipairs(order) do
		local w, r = rider()
		proven(w, r, GOLD)
		r = relog(w, r, edits[what])
		local gold, hidden = watch(w, r, GOLD, 40)
		eq(gold, nil, what .. ": no gold")
		eq(hidden, false, what .. ": never left out")
		eq(r.W.IsVig(OTHER), false, what)
		ok(asks(w, ME) >= 1, what .. ": the driver is asked")
		V.prove(w, r, GOLD, (V.proof(GOLD)))
		w:advance(8)
		eq(r.W.IsVig(GOLD), true, what .. ": gold by the proof itself")
		eq(kept(r), 1, what .. ": and that one is saved")
		T.clean(w)
	end
end)

test("marks kept: only what checked out is saved, sixty at most, the ones seen longest ago go first, and old ones go at login", function()
	local w, r = rider()
	-- wrong ones and bare claims leave nothing
	for i = 1, 6 do
		local name = "Mob" .. string.char(96 + i) .. " Lock"
		claim(w, r, name)
		V.prove(w, r, name, i % 2 == 0 and (V.proof(OTHER)) or i .. "." .. ("A"):rep(171))
	end
	w:advance(60)
	eq(kept(r), 0, "nothing wrong is saved")
	local db = rawget(r.env, "WuberDB")
	eq(next(db.hidden or {}), nil, "nor who is left out")
	-- many real ones (a stand-in check that says yes)
	r.W.ProofCheck = function(text) return tonumber(tostring(text):match("^%d+")) or false end
	K(r).VIG_CHECKS = 100000
	local max = K(r).VIG_KEPT
	for i = 1, max + 25 do
		local name = "Mk" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)) .. " Gold"
		local text = ("%d."):format(i) .. ("A"):rep(171)
		V.online(w, name)
		w:inject(name, "D~1~Ratchet~1413~500~500~5000~Svc~open~1~4~~2.9.6~~0~1~~1~~~~~~~~~1~~~~A~~~~~1", "CHANNEL")
		w:inject(name, r.W.Encode("VG", "2", "1", text:sub(1, 60), text:sub(61, 120), text:sub(121)), "WHISPER", r)
		w:advance(1.2)
	end
	w:advance(5)
	eq(kept(r), max, "capped")
	-- two of them were last seen long ago
	local old = 0
	r = relog(w, r, function(saved)
		for _, of in pairs(saved.vigKept) do
			for _, e in pairs(of) do
				if old < 2 then old, e.at = old + 1, e.at - K(r).VIG_KEPT_FOR - 100 end
			end
		end
	end)
	w:advance(30)
	eq(kept(r), max - 2, "the old ones are gone")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. A check finds its moment at a busy portal
---------------------------------------------------------------------------

test("marks checks: a crew that summons without a pause holds a check up for a minute, not for the evening; my own cast always does", function()
	local w, r = rider()
	r.W.Drive = r.W.Drive or {}
	local real = r.W.Drive.RitualBusy
	-- a crew mate casts, one summon after the other
	r.W.Drive.RitualBusy = function() return "Bob Stone", "crew lock" end
	local log = countChecks(r)
	claim(w, r, GOLD)
	V.prove(w, r, GOLD, (V.proof(GOLD)))
	w:advance(45)
	eq(log.n, 0, "a pause is waited for first")
	w:advance(40)
	eq(log.n, 1, "then it is made")
	eq(r.W.IsVig(GOLD), true, "gold")
	-- my own summon, my own cast, a fight: never
	for _, what in ipairs({ "my summon", "my cast", "a channel of mine", "a fight" }) do
		local w2, r2 = rider()
		r2.W.Drive = r2.W.Drive or {}
		if what == "my summon" then r2.W.Drive.RitualBusy = function() return "Bob Stone", r2.W.myKey end
		elseif what == "my cast" then r2.env.UnitCastingInfo = function(unit) if unit == "player" then return "Hearthstone" end end
		elseif what == "a channel of mine" then r2.env.UnitChannelInfo = function(unit) if unit == "player" then return "Summoning" end end
		else r2.player.combat = true end
		local log2 = countChecks(r2)
		claim(w2, r2, GOLD)
		V.prove(w2, r2, GOLD, (V.proof(GOLD)))
		w2:advance(600)
		eq(log2.n, 0, what .. ": no check in ten minutes")
		eq(r2.W.IsHidden(GOLD), false, what)
		T.clean(w2)
	end
	r.W.Drive.RitualBusy = real
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 4. A question lost in a crowd
---------------------------------------------------------------------------

test("marks asks: a question they answered while their proof could not go out is not counted: asked again later, and gold", function()
	local w = T.newWorld()
	local d = driver(w)
	local r = client(w, ME)
	T.settle(w)
	lose(w, "VG", GOLD, "CHANNEL")
	local cap = K(d).VIG_PER_MIN
	K(d).VIG_PER_MIN = 0 -- (all of their whispers go to others)
	d.W.SetDriving(true)
	Swarm.setWindow(r, true)
	w:advance(900)
	eq(r.W.IsHidden(GOLD), false, "never left out meanwhile")
	local before = asks(w, ME)
	ok(before >= 2 and before <= 5, "questions in a quarter of an hour: " .. before) -- (3.0.0: after 65 s and 180 s, NETK.VIG_AGAIN, then further apart)
	K(d).VIG_PER_MIN = cap
	local gold
	for s = 1, 600 do
		w:advance(1)
		gold = gold or r.W.IsVig(GOLD) and s
	end
	ok(gold, "gold in the ten minutes after it")
	T.clean(w)
end)

-- no proof reaches this rider over the channel
local function deaf(r)
	local vig = r.W.Mod("Net.Vig")
	local real = vig.heard
	vig.heard = function(addr, name, key, f, chan, ...)
		if chan == "CHANNEL" then return end
		return real(addr, name, key, f, chan, ...)
	end
end

-- (the proof for all who wait goes on the driver's own channel name; not every rider hears that one)
test("marks asks: a rider who did not hear the proof for all who waited asks once more within a minute and has it by whisper", function()
	local w = T.newWorld()
	local d = driver(w)
	local r = client(w, ME)
	deaf(r)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(30)
	local from = w.time
	Swarm.setWindow(r, true)
	local others = names(40, 43)
	local asked, gold
	for s = 1, 90 do
		if not asked and asks(w, ME) >= 1 then
			asked = s
			for _, n in ipairs(others) do question(w, d, n) end -- (others ask in the same seconds)
		end
		w:advance(1)
		gold = gold or r.W.IsVig(GOLD) and s
	end
	ok(asked, "setup: the rider asked")
	ok(#sent(w, "VG", GOLD, "CHANNEL", from) >= 1, "setup: one proof on the channel for all who waited")
	ok(gold and gold - asked <= 75, "gold within 75 s of the first question: " .. tostring(gold and gold - asked))
	eq(asks(w, ME), 2, "one question more, no others")
	eq(#sent(w, "VG", GOLD, "WHISPER", from), 1, "and one whispered proof: the others had theirs")
	w:advance(600)
	eq(asks(w, ME), 2, "nothing asked after it")
	T.clean(w)
end)

-- (she whispers the same player once in NETK.VIG_REPLY s: a question that comes sooner is dropped, and the next one is minutes away)
test("marks asks: a whispered proof that is lost is asked for once more, when she answers again, and is there within a minute and a half", function()
	for seed = 1, 8 do
		local w = T.newWorld({ seed = seed })
		local d = driver(w)
		local r = client(w, ME)
		deaf(r)
		T.settle(w)
		d.W.SetDriving(true)
		w:advance(30)
		local real, lost = w.sendAddon, 0
		w.sendAddon = function(self, c, prefix, text, ch, ...)
			if lost == 0 and ch == "WHISPER" and c.player.name == GOLD and text:match("^([^~]*)") == "VG" then lost = 1 return 0 end
			return real(self, c, prefix, text, ch, ...)
		end
		Swarm.setWindow(r, true)
		local asked, gold
		for s = 1, 500 do
			w:advance(1)
			asked = asked or asks(w, ME) >= 1 and s
			gold = gold or r.W.IsVig(GOLD) and s
			if gold then break end
		end
		eq(lost, 1, "setup: one whispered proof was lost")
		ok(gold and gold - asked <= 90, ("seed %d: gold within 90 s of the first question: %s"):format(seed, tostring(gold and gold - asked)))
		eq(asks(w, ME), 2, "one question more, no others")
		T.clean(w)
	end
end)

test("marks asks: six questions at most to a driver whose proof never comes, three to one who never answers", function()
	local w = T.newWorld()
	local d = driver(w)
	local r = client(w, ME)
	T.settle(w)
	lose(w, "VG", GOLD)
	d.W.SetDriving(true)
	Swarm.setWindow(r, true)
	w:advance(7200)
	local n = asks(w, ME)
	ok(n >= 4 and n <= K(r).VIG_ASKS_ALL, "in two hours: " .. n)
	eq(r.W.IsHidden(GOLD), false, "and they are never left out for it")
	T.clean(w)
	-- nobody answers
	local w2, r2 = rider()
	for _ = 1, 270 do claim(w2, r2, GOLD) w2:advance(19.5) end
	ok(asks(w2, ME) <= K(r2).VIG_ASKS, "no answer at all: " .. asks(w2, ME))
	eq(r2.W.IsHidden(GOLD), false)
	T.clean(w2)
end)

---------------------------------------------------------------------------
-- 5. Old versions
---------------------------------------------------------------------------

test("marks releases: riders of 2.9.18 and 2.9.6 beside a new driver, a new rider beside a driver of 2.9.18: gold both ways", function()
	local RL = dofile(T.dir .. "/lib/real_load.lua")(T.H, Swarm)
	for _, tag in ipairs({ "v2.9.18", "v2.9.6" }) do
		local dir, why = RL.release(T.dir .. "/..", tag)
		if not dir then print("SKIP marks releases " .. tag .. ": " .. tostring(why)) return end
		local w = T.newWorld()
		local d = driver(w)
		T.settle(w)
		d.W.SetDriving(true)
		w:advance(20)
		local rs = {}
		for i = 1, 6 do
			rs[i] = client(w, "Old" .. string.char(96 + i) .. " Crowd", { addonDirs = { Wuber = dir } })
			w:advance(0.3)
		end
		w:advance(5)
		for _, c in ipairs(rs) do Swarm.setWindow(c, true) end
		w:advance(90)
		for _, c in ipairs(rs) do
			eq(c.W.IsVig(GOLD), true, tag .. " rider " .. c.player.name .. ": gold")
			eq(c.W.IsHidden(GOLD), false, tag .. " rider")
		end
		T.clean(w)
		-- the old driver, the new rider, and the new rider again after a reload
		w = T.newWorld()
		local od = client(w, GOLD, { driver = true, addonDirs = { Wuber = dir } })
		ok(V.unlock(od.W), tag .. ": the proof is taken")
		local r = client(w, ME)
		T.settle(w)
		od.W.SetDriving(true)
		Swarm.setWindow(r, true)
		w:advance(200)
		eq(r.W.IsVig(GOLD), true, tag .. " driver: gold")
		local before = asks(w, ME)
		r = reload(w, r)
		w:advance(60)
		eq(r.W.IsVig(GOLD), true, tag .. " driver: gold after a reload")
		eq(asks(w, ME), before, tag .. " driver: and not asked again")
		eq(r.W.IsHidden(GOLD), false)
		T.clean(w)
	end
end)

-- (3.0.0) Net/Vig.lua came with 2.9.6. After an update from an older one with /reload alone the game has not loaded it: nobody has a mark
-- there, and everything else goes on.
test("marks reach: after an update from 2.9.5 with /reload alone, without Net/Vig.lua, the opening, the names of a table and the next turns are asked as ever", function()
	local names = { "Ann Told", "Bea Told" }
	for _, gate in ipairs({ true, false }) do
		local w, how = T.newWorld({ seed = 1 }), gate and "not listed yet: " or "listed: "
		local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true, knownFiles = { Wuber = Old.get("2.9.5").known } })
		w:splitChannel(r, "lonely")
		r.W.Mod("Net.Rings").K.MIN_VER, K(r).REACH_GATE = r.W.VERSION, gate
		T.settle(w)
		eq(next(r.W.Mod("Net.Vig")), nil, "setup: Net/Vig.lua is not loaded")
		for _, n in ipairs({ GOLD, "Near Aa", "Near Ba" }) do
			w:addBot(n, { spot = "Ratchet" })
			V.hear(w, r, n, { ver = r.W.VERSION, chat = "WHISPER", flag = "1", held = "1" })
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
