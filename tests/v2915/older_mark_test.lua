-- (4.2.1) Releases 2.6.3 to 4.2.0 stay in use. A driver of theirs may say that they have a gold mark (fields 25 and 34 of a D) and send a
-- proof of it (a VG), and a rider of theirs may ask a driver for the proof ("1" in field 11 of a Q). Here: what such a driver says costs
-- nobody a question, a place in the outbox or a wait, and such a question is answered like any other: with the row, once, in its turn.
-- Real network code on both sides, the older clients are the released 3.0.3. That nobody shows the mark: tests/v421/no_gold_mark_test.lua.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2915 older mark"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(T.H)
local S = dofile(T.dir .. "/lib/strangers.lua")

local GOLD, SECOND, RIDER = "Gold Lock", "Dan Driver", "Bea Looker"
local OLDER = "3.0.3"

-- a client of this version, or (older) of the released one, which says in all it sends that it has the mark
local function client(w, name, o)
	o = o or {}
	o.light = true
	if o.older then o.addonDirs = { Wuber = Old.get(OLDER).dir } end
	local c = Swarm.addClient(w, name, o)
	S.knows(c.W)
	if o.older then S.claim(c.W) end
	return c
end
local function field(text, n)
	local i = 0
	for v in (text .. "~"):gmatch("(.-)~") do
		i = i + 1
		if i == n + 2 then return v end
	end
end
-- the questions of a player, from the n-th log entry on, that ask for a proof; to: of that player alone
local function proofAsks(w, from, n, to)
	local c = 0
	for i = (n or 0) + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == from and m.text:match("^Q~") and field(m.text, 11) == "1" and (not to or m.target == to) then c = c + 1 end
	end
	return c
end
-- what a player sent from the n-th log entry on, as text: when, where, to whom, what
local function sent(w, from, n)
	local out = {}
	for i = n + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == from then out[#out + 1] = ("%.1f %s %s %s"):format(m.at, m.chatType, tostring(m.target), m.text) end
	end
	return table.concat(out, "\n")
end
-- seconds until fn is true, nil after limit
local function til(w, limit, fn)
	for s = 0, limit do
		if fn() then return s end
		w:advance(1)
	end
end
local function own(r, name) local d = r.W.drivers[r.W.Key(name)] return d ~= nil and not d.told end
-- setup: that driver did say it, and did send the proof
local function claimed(w, name)
	local said, proof = false, false
	for _, m in ipairs(w:messages("D", name)) do said = said or field(m.text, 25) == "1" and field(m.text, 34) == "1" end
	for _ in ipairs(w:messages("VG", name)) do proof = true end
	ok(said and proof, "setup: " .. name .. " says it in their row and sends the proof")
end

---------------------------------------------------------------------------
-- 1. Drivers who say they have the mark
---------------------------------------------------------------------------

test("2915 older mark: two drivers of 3.0.3 who say they have it are listed within a minute of a rider's login, and never asked for it", function()
	for seed = 1, 3 do
		local w = T.newWorld({ seed = seed })
		local a, b = client(w, GOLD, { driver = true, older = true }), client(w, SECOND, { driver = true, older = true })
		T.settle(w)
		ok(a.W.SetDriving(true) ~= false and b.W.SetDriving(true) ~= false, "online")
		w:advance(100)
		local r = client(w, RIDER)
		w:advance(1)
		Swarm.setWindow(r, true)
		for _, name in ipairs({ GOLD, SECOND }) do
			ok(til(w, 60, function() return own(r, name) end), "seed " .. seed .. ": " .. name .. " is listed")
		end
		w:advance(200)
		claimed(w, GOLD)
		claimed(w, SECOND)
		eq(proofAsks(w, RIDER), 0, "seed " .. seed .. ": questions for the mark")
		T.clean(w)
	end
end)

test("2915 older mark: five of them in one town are all listed, and never asked for it", function()
	local w = T.newWorld({ seed = 21 })
	local names, ds = { GOLD, SECOND, "Cal Driver", "Pop Lock", "Nora Frost" }, {}
	for i, name in ipairs(names) do ds[i] = client(w, name, { driver = true, older = true }) end
	T.settle(w)
	for _, d in ipairs(ds) do ok(d.W.SetDriving(true) ~= false, "online") w:advance(7) end
	w:advance(90)
	local r = client(w, RIDER)
	w:advance(1)
	Swarm.setWindow(r, true)
	w:advance(60)
	for _, name in ipairs(names) do ok(own(r, name), name .. " is listed") end
	eq(#r.W.DriversSorted(), 5)
	eq(proofAsks(w, RIDER), 0)
	T.clean(w)
end)

test("2915 older mark: twelve more who say so are asked for nothing, with the questions of the minute used up or not", function()
	local w = T.newWorld({ seed = 5 })
	local d = client(w, GOLD, { driver = true, older = true })
	T.settle(w)
	ok(d.W.SetDriving(true) ~= false, "online")
	w:advance(100)
	local r = client(w, RIDER)
	w:advance(1)
	local NETK, fb = r.W.Mod("Net.Base").NETK, r.W.fallback
	local function used() while #fb.qSent < NETK.OPEN_MAX do fb.qSent[#fb.qSent + 1] = r.W.Now() end end
	Swarm.setWindow(r, true)
	ok(til(w, 60, function() used() return own(r, GOLD) end), "listed, with no question left in the minute")
	for i = 1, 12 do S.hear(w, r, "Mark " .. string.char(64 + i, 96 + i), { flag = "1", held = "1", ver = OLDER, price = 20000 }) end
	for i = 1, 12 do ok(own(r, "Mark " .. string.char(64 + i, 96 + i)), "number " .. i .. " is listed") end
	for _ = 1, 60 do used() w:advance(1) end
	w:advance(90) -- (and with the minute's questions free again)
	eq(proofAsks(w, RIDER), 0)
	T.clean(w)
end)

test("2915 older mark: a rider who has listened for long lists such a driver from their first word on the channel, and never asks for the mark", function()
	local w = T.newWorld({ seed = 7 })
	local d, r = client(w, GOLD, { driver = true, older = true }), client(w, RIDER)
	T.settle(w)
	w:advance(400)
	Swarm.setWindow(r, true)
	w:advance(60)
	ok(d.W.SetDriving(true) ~= false, "online")
	ok(til(w, 20, function() return own(r, GOLD) end), "listed")
	w:advance(120)
	claimed(w, GOLD)
	eq(proofAsks(w, RIDER), 0)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. My own questions
---------------------------------------------------------------------------

test("2915 older mark: a question of mine to one of them says what it would say to anybody: field 11 stays empty", function()
	local w = T.newWorld({ seed = 8 })
	local r = client(w, RIDER)
	T.settle(w)
	Swarm.setWindow(r, true)
	w:advance(75)
	local W = r.W
	local function goes(name, place) -- a question to that player goes out: its text
		local log = #w.addonLog
		W.SendTo(name, "Q", "1", "", "", place, "l", "", W.VERSION, "", "", "1", "", "2")
		w:advance(3)
		for i = log + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == RIDER and m.text:match("^Q~") and field(m.text, 4) == place then return m.text end
		end
	end
	for name, o in pairs({ [GOLD] = { flag = "1", held = "1" }, ["Bare Lock"] = { flag = "1" }, ["Plain Lock"] = {} }) do
		o.ver, o.price = OLDER, 20000
		S.hear(w, r, name, o)
		for _, place in ipairs({ "Ratchet", "Kargath" }) do
			local text = goes(name, place)
			for i, v in ipairs({ "1", "", "", place, "l", "", W.VERSION, "", "", "1", "", "2" }) do eq(field(text, i), v, name .. ": field " .. i) end
		end
	end
	T.clean(w)
end)

test("2915 older mark: ten who say they have it get the questions they would get without saying so, at the same moments, and no more wait", function()
	local function world(o)
		local w = T.newWorld({ seed = 9 })
		local r = client(w, RIDER)
		T.settle(w)
		Swarm.setWindow(r, true)
		w:advance(80)
		local TM, n, out = r.W.Mod("Net.Transport"), #w.addonLog, {}
		for i = 1, 10 do
			o.ver, o.price = OLDER, 20000 + i * 100
			S.hear(w, r, "Mark " .. string.char(64 + i, 96 + i), o)
		end
		for _ = 1, 90 do
			w:advance(1)
			out[#out + 1] = TM.fallbackWaiting() .. " wait, " .. #r.W.fallback.qSent .. " counted"
		end
		out[#out + 1] = sent(w, RIDER, n)
		out[#out + 1] = #r.W.DriversSorted() .. " listed"
		T.clean(w)
		return table.concat(out, "\n")
	end
	local plain = world({})
	ok(plain:find("WHISPER Mark ", 1, true), "setup: some of them are asked something")
	eq(world({ flag = "1", held = "1" }), plain, "with the mark and a proof")
	eq(world({ flag = "1" }), plain, "with the mark alone")
end)

test("2915 older mark: nobody is asked for it with the window closed, with it open, or during a ride", function()
	local w = T.newWorld({ seed = 10 })
	local r = client(w, RIDER)
	T.settle(w)
	local W = r.W
	local function hear() S.hear(w, r, GOLD, { flag = "1", held = "1", ver = OLDER, price = 20000 }) end
	hear()
	W.SendTo(GOLD, "Q", "1", "", "", "", "", "", W.VERSION)
	w:advance(30)
	eq(proofAsks(w, RIDER), 0, "the window is closed")
	Swarm.setWindow(r, true)
	hear()
	w:advance(30)
	eq(proofAsks(w, RIDER), 0, "it is open")
	hear()
	ok(W.RequestRide(W.Key(GOLD)), "asked for a ride")
	w:advance(5)
	ok(W.RideActive(), "setup: a ride goes on")
	hear()
	w:advance(20)
	eq(proofAsks(w, RIDER), 0, "a ride goes on")
	T.clean(w)
end)

test("2915 older mark: who whispers unasked is one met on another channel name, with the mark or without; whom I asked by whisper is not", function()
	local w = T.newWorld({ seed = 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	for i = 1, 6 do T.goOnline(T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale"), { price = 20000 + i * 100, wait = 1 }) end
	w:advance(60)
	local r = T.rider(w, RIDER)
	S.knows(r.W)
	local W, spread, fb = r.W, r.W.Mod("Net.ChannelSpread"), r.W.Mod("Net.Base").fb
	W.UI.Show("home")
	ok(til(w, 200, function() return spread.status().stats.asks > 0 end), "no ride for a while: a look at other names")
	eq(spread.status().stats.found, 0, "nobody met there yet")
	local function whispers(name, o)
		o.chat, o.price, o.ver = "WHISPER", 30000, OLDER
		S.hear(w, r, name, o)
		w:advance(3)
		return spread.status().stats.found
	end
	fb.qAt[W.Key("Asked Lock")] = W.Mod("Net.Base").now() -- (a question of mine went to them: Net.Discovery)
	eq(whispers("Asked Lock", { flag = "1", held = "1" }), 0, "met by my own question")
	eq(whispers(GOLD, { flag = "1", held = "1" }), 1, "nobody asked this one")
	eq(whispers(SECOND, {}), 2, "nor this one, who has no mark")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. Their questions for a proof of mine
---------------------------------------------------------------------------

test("2915 older mark: in the outbox a ride goes first, then the answers in their order, then the names of others", function()
	local w = T.newWorld({ seed = 11 })
	local d = client(w, GOLD, { driver = true })
	T.settle(w)
	local W, TM = d.W, d.W.Mod("Net.Transport")
	for _, n in ipairs({ "Rid Aa", "Rid Bb", "Rid Cc", "Rid Dd" }) do S.online(w, n) end
	local flush, before = W.FlushQueue, #w.addonLog
	W.FlushQueue = function() end
	W.SendTo("Rid Aa", "K", "a", "b")
	W.SendTo("Rid Bb", "D", "a", "b")
	W.SendTo("Rid Cc", "D", "a", "b")
	W.SendTo("Rid Dd", "S", "ride1", "invited")
	W.FlushQueue = flush
	flush()
	w:advance(12)
	local seen = {}
	for i = before + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == GOLD and m.target and m.target:match("^Rid ") then seen[#seen + 1] = m.text:match("^(%u+)~") .. " " .. m.target:sub(5) end
	end
	eq(table.concat(seen, ", "), "S Dd, D Bb, D Cc, K Aa", "the order they left in")
	eq(TM.fallbackWaiting(), 0, "nothing is left")
	T.clean(w)
end)

-- the question for a proof as a rider of 3.0.3 really sends it, to a driver whose row they hold: along with their question for the driver's
-- table, or (own) by itself
local asked = {}
local function realQuestion(own)
	local kind = own and "own" or "table"
	if asked[kind] then return asked[kind] end
	local w = T.newWorld({ seed = 12 })
	local d = client(w, GOLD, { driver = true, older = true })
	T.settle(w)
	ok(d.W.SetDriving(true) ~= false, "online")
	w:advance(90)
	local r = client(w, RIDER, { older = true })
	w:advance(1)
	if own then r.W.Mod("Net.Transport").proofWanted = nil end -- (their Net.Vig asks alone)
	Swarm.setWindow(r, true)
	w:advance(90)
	for _, m in ipairs(w:messages("Q", RIDER, "WHISPER")) do
		if m.target == GOLD and field(m.text, 11) == "1" and (field(m.text, 5) == "l") == not own then asked[kind] = asked[kind] or m.text end
	end
	T.clean(w)
	local text = asked[kind]
	ok(text, "setup: they ask for the proof")
	eq(field(text, 3), "1", "setup: and say that they have a mark too: " .. text)
	if own then ok(field(text, 10):find("^o%x+$"), "setup: and name the row they hold: " .. text) end
	return text
end
local function without(text) -- the same question without what belongs to the mark
	local f = {}
	for v in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
	for i = #f + 1, 13 do f[i] = "" end
	f[3 + 2], f[10 + 2], f[11 + 2] = "", "", ""
	return (table.concat(f, "~"):gsub("~+$", ""))
end
-- a driver of this version who has been on for a while. s.whispers(): what they whispered since, as "13.5 D Ann Xx" lines; s.ask(name, text)
local function alone(seed)
	local w = T.newWorld({ seed = seed })
	local s = { w = w, d = client(w, GOLD, { driver = true }) }
	T.settle(w)
	ok(s.d.W.SetDriving(true) ~= false, "online")
	w:advance(90)
	local from, at = #w.addonLog, w.time
	function s.whispers(name)
		local out = {}
		for i = from + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == GOLD and m.chatType == "WHISPER" and (not name or m.target == name) then
				out[#out + 1] = ("%.1f %s %s"):format(m.at - at, m.text:match("^(%u+)~"), m.target)
			end
		end
		return table.concat(out, "\n"), #out
	end
	function s.ask(name, text)
		S.online(w, name)
		w:inject(name, text, "WHISPER", s.d)
	end
	return s
end
local function names(what, n)
	local out = {}
	for i = 1, n do out[i] = what .. " " .. string.char(64 + i, 96 + i, 96 + i) end
	return out
end

test("2915 older mark: twelve riders ask a driver at once, three of them for the proof: everybody has the row once, at the moments they would have it if nobody had asked for one", function()
	local function world(text)
		local s = alone(12)
		for _, n in ipairs(names("Gold", 3)) do s.ask(n, text) end
		for _, n in ipairs(names("New", 9)) do s.ask(n, without(text)) end
		s.w:advance(40)
		for _, what in ipairs({ { "Gold", 3 }, { "New", 9 } }) do
			for _, n in ipairs(names(what[1], what[2])) do
				local got, count = s.whispers(n)
				eq(count, 1, n .. ": one answer: " .. got)
				ok(got:find(" D ", 1, true), n .. ": the row: " .. got)
			end
		end
		local all = s.whispers()
		T.clean(s.w)
		return all
	end
	local text = realQuestion(true)
	eq(world(text), world(without(text)))
end)

test("2915 older mark: whatever such a question says of the row they hold, the row is the answer, once; from a driver who is closed there is none", function()
	local text = realQuestion(true)
	local f = {}
	for v in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
	local function with(v) f[12] = v return table.concat(f, "~") end
	local s = alone(16)
	local held = f[12]
	for i, v in ipairs({ held, "", "1", "0", "o", "o1", held .. "0", "x" .. held:sub(2), ("o"):rep(60) }) do
		local name = names("Asker", i)[i]
		s.ask(name, with(v))
		s.w:advance(12)
		local got, count = s.whispers(name)
		eq(count, 1, "field 10 is '" .. v .. "': one answer: " .. got)
		ok(got:find(" D ", 1, true), "the row: " .. got)
	end
	s.d.W.SetDriving(false)
	s.w:advance(60)
	ok((s.whispers("Asker Aaa")):find(" X ", 1, true), "who asked hears that the driver closed, as everybody who asked")
	s.ask("Late Aaa", with(held))
	s.w:advance(12)
	eq(select(2, s.whispers("Late Aaa")), 0, "closed: no row to send")
	eq(s.d.W.lastError, nil)
	T.clean(s.w)
end)

test("2915 older mark: a driver who answers all the time still answers such a question within seconds", function()
	local text, s = realQuestion(true), alone(13)
	local plain, ask = without(text), names("New", 14)
	for _, n in ipairs(ask) do s.ask(n, plain) end
	s.w:advance(25)
	for _, n in ipairs(ask) do ok((s.whispers(n)):find(" D ", 1, true), n .. " has the row") end
	local at, _, before = nil, s.whispers()
	for i = 1, 40 do -- (two of them ask again every second, twice what a driver can answer)
		for k = 0, 1 do s.ask(ask[(i * 2 + k) % #ask + 1], plain) end
		if i == 10 then s.ask("Gold Aaa", text) end
		s.w:advance(1)
		if not at and select(2, s.whispers("Gold Aaa")) > 0 then at = i - 10 end
	end
	ok(at and at <= 6, "answered after " .. tostring(at) .. " s")
	ok((s.whispers("Gold Aaa")):find(" D ", 1, true), "with the row: " .. s.whispers("Gold Aaa"))
	T.clean(s.w)
end)

test("2915 older mark: a question for a driver's table that asks for the proof as well is answered like one that does not", function()
	local function world(text)
		local s = alone(17)
		s.ask("Tab Asker", text)
		s.w:advance(15)
		local all, count = s.whispers()
		ok(count >= 1, "their table or their row came")
		T.clean(s.w)
		return all
	end
	local text = realQuestion()
	local plain, n = text:gsub("~1~1$", "~1")
	eq(n, 1, "setup: field 10 says that they hold the row, field 11 asks for the proof: " .. text)
	eq(world(text), world(plain))
end)

test("2915 older mark: a driver who said so comes back with this version: the older rider has their row again and asks for the mark no more", function()
	local w = T.newWorld({ seed = 14 })
	local d = client(w, GOLD, { driver = true, older = true })
	T.settle(w)
	ok(d.W.SetDriving(true) ~= false, "online")
	w:advance(90)
	local r = client(w, RIDER, { older = true })
	w:advance(1)
	Swarm.setWindow(r, true)
	ok(til(w, 60, function() return own(r, GOLD) end), "setup: listed")
	w:advance(30)
	claimed(w, GOLD)
	d.W.SetDriving(false)
	local saved = w:logout(d)
	w:advance(20)
	local n = #w.addonLog
	d = client(w, GOLD, { driver = true, saved = saved })
	w:advance(10)
	ok(d.W.SetDriving(true) ~= false, "online again")
	ok(til(w, 60, function() return own(r, GOLD) and r.W.drivers[r.W.Key(GOLD)].ver == d.W.VERSION end), "listed, with the new version")
	w:advance(240)
	ok(own(r, GOLD), "and stays")
	eq(r.W.IsVig(GOLD), false)
	eq(proofAsks(w, RIDER, n), 0)
	for i = n + 1, #w.addonLog do
		local m = w.addonLog[i]
		ok(m.from ~= GOLD or not m.text:match("^VG~"), "no proof from this version")
		if m.from == GOLD and m.text:match("^D~") then ok((field(m.text, 25) or "") == "" and (field(m.text, 34) or "") == "", "nor a claim: " .. m.text) end
	end
	T.clean(w)
end)
