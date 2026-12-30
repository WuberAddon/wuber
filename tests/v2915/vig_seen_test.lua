-- (2.9.15) The gold of a proven driver comes seconds after the row (Net.Vig): one question soon, also when the minute's questions
-- are used up, or along with a question that goes anyway. Who asks for a proof holds the driver's row: nobody who still waits for a
-- first answer waits longer for it, and the row goes a second time only when it is another one by now. The check itself is the one
-- of 2.9.6. Real network code on both sides, real proofs made with the test key.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local V = dofile(T.dir .. "/lib/vig.lua")

local GOLD, SECOND, RIDER = "Vig Lock", "Dan Driver", "Bea Looker"

local function vig(c) return c.W.Mod("Net.Vig") end
local function client(w, name, o)
	local c = Swarm.addClient(w, name, o or { light = true })
	V.use(c.W)
	local Vig = vig(c)
	local real = Vig.heard
	Vig.heard = function(addr, n, key, f, chan, ...)
		if w.deafToProofs and chan == "CHANNEL" then return end
		return real(addr, n, key, f, chan, ...)
	end
	return c
end
local function driver(w, name)
	local d = client(w, name, { light = true, driver = true })
	ok(V.unlock(d.W), "the proof is taken")
	return d
end
-- nobody's copy hears the proof on the channel, as most of the time in the game; the driver's own comes back to them (2.9.19: they
-- count on that)
local function deafToChannelProofs(w) w.deafToProofs = true end
-- the proof does not get out on the channel at all (it does not come back to the driver either): only whispers are looked at
local function noChannelProofs(w)
	local real = w.sendAddon
	w.sendAddon = function(self, c, prefix, text, chat, ...)
		if chat == "CHANNEL" and text:match("^VG~") then return 0 end
		return real(self, c, prefix, text, chat, ...)
	end
end
local function field(text, n)
	local i = 0
	for v in (text .. "~"):gmatch("(.-)~") do
		i = i + 1
		if i == n + 2 then return v end
	end
end
-- the whispered questions of a player from the n-th log entry on that ask for a proof
local function proofAsks(w, from, n)
	local c = 0
	for i = n + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == from and m.chatType == "WHISPER" and m.text:match("^Q~") and field(m.text, 11) == "1" then c = c + 1 end
	end
	return c
end
-- questions from a player to another one that ask for the proof
local function asks(w, from, to)
	local n = 0
	for _, m in ipairs(w:messages("Q", from, "WHISPER")) do if m.target == to and field(m.text, 11) == "1" then n = n + 1 end end
	return n
end
local function proofs(w, from, to)
	local n = 0
	for _, m in ipairs(w:messages("VG", from)) do if m.target == to then n = n + 1 end end
	return n
end
-- seconds until fn is true, nil after limit
local function til(w, limit, fn)
	for s = 0, limit do
		if fn() then return s end
		w:advance(1)
	end
end
local function own(r, key) local d = r.W.drivers[key] return d ~= nil and not d.told end

-- two proven drivers on for a while, and a rider who logs in later
local function scene(seed, saved)
	local w = T.newWorld({ seed = seed })
	deafToChannelProofs(w)
	local a, b = driver(w, GOLD), driver(w, SECOND)
	T.settle(w)
	ok(a.W.SetDriving(true) ~= false and b.W.SetDriving(true) ~= false, "online")
	w:advance(100)
	local r = client(w, RIDER, { light = true, saved = saved })
	w:advance(1)
	return w, r, a, b
end

---------------------------------------------------------------------------
-- 1. The first look
---------------------------------------------------------------------------

test("vig seen: two proven drivers are gold seconds after their rows are there, for one question each", function()
	for seed = 1, 4 do
		local w, r = scene(seed)
		Swarm.setWindow(r, true)
		for _, name in ipairs({ GOLD, SECOND }) do
			local key = r.W.Key(name)
			ok(til(w, 60, function() return own(r, key) end), "seed " .. seed .. ": " .. name .. " is listed")
			local took = til(w, 60, function() return r.W.IsVig(key) end)
			ok(took and took <= 8, "seed " .. seed .. ": " .. name .. " is gold after " .. tostring(took) .. " s")
		end
		w:advance(200)
		eq(asks(w, RIDER, GOLD), 1, "seed " .. seed .. ": one question")
		eq(asks(w, RIDER, SECOND), 1, "seed " .. seed .. ": one question")
		T.clean(w)
	end
end)

test("vig seen: five proven drivers in one town are all gold within seconds of their rows", function()
	local w = T.newWorld({ seed = 21 })
	deafToChannelProofs(w)
	local names, ds = { GOLD, SECOND, "Cal Driver", "Pop Lock", "Nora Frost" }, {}
	for i, name in ipairs(names) do ds[i] = driver(w, name) end
	T.settle(w)
	for _, d in ipairs(ds) do ok(d.W.SetDriving(true) ~= false, "online") w:advance(7) end
	w:advance(90)
	local r = client(w, RIDER)
	w:advance(1)
	Swarm.setWindow(r, true)
	local row, gold = {}, {}
	for s = 1, 60 do
		w:advance(1)
		for _, name in ipairs(names) do
			local key = r.W.Key(name)
			if not row[name] and own(r, key) then row[name] = s end
			if not gold[name] and r.W.IsVig(key) then gold[name] = s end
		end
	end
	for _, name in ipairs(names) do
		ok(row[name] and gold[name], name .. " is listed and gold")
		ok(gold[name] - row[name] <= 12, name .. " is gold after " .. gold[name] - row[name] .. " s")
	end
	T.clean(w)
end)

test("vig seen: also when the questions of the minute are used up, and then a few at most", function()
	local w, r = scene(5)
	local NETK, fb = r.W.Mod("Net.Base").NETK, r.W.fallback
	local key = r.W.Key(GOLD)
	Swarm.setWindow(r, true)
	ok(til(w, 60, function() -- (an opening round books all its questions at once)
		while #fb.qSent < NETK.OPEN_MAX do fb.qSent[#fb.qSent + 1] = r.W.Now() end
		return own(r, key)
	end), "listed")
	local took = til(w, 60, function() return r.W.IsVig(key) end)
	ok(took and took <= 8, "gold after " .. tostring(took) .. " s")
	-- many who say they hold one, and never send it: no more than the allowance
	local log = #w.addonLog
	for i = 1, 12 do V.hear(w, r, "Mark " .. string.char(64 + i, 96 + i), { flag = "1", held = "1", ver = r.W.VERSION }) end
	for _ = 1, 60 do
		while #fb.qSent < NETK.OPEN_MAX do fb.qSent[#fb.qSent + 1] = r.W.Now() end
		w:advance(1)
	end
	local sent = proofAsks(w, RIDER, log)
	ok(sent >= 3 and sent <= NETK.VIG_OWN, "questions beside a used-up minute: " .. sent)
	T.clean(w)
end)

test("vig seen: a lost proof is asked for again within minutes, three times in all", function()
	local w, r = scene(6)
	local key, lost = r.W.Key(GOLD), 0
	local real = w.sendAddon
	w.sendAddon = function(self, c, prefix, text, chat, ...)
		if c.player.name == GOLD and text:match("^VG~") and lost < 1 then lost = lost + 1 return 0 end
		return real(self, c, prefix, text, chat, ...)
	end
	Swarm.setWindow(r, true)
	ok(til(w, 60, function() return own(r, key) end), "listed")
	local took = til(w, 300, function() return r.W.IsVig(key) end)
	eq(lost, 1, "one was lost")
	ok(took and took <= 110, "gold after " .. tostring(took) .. " s")
	ok(asks(w, RIDER, GOLD) <= 3, "asked at most three times")
	T.clean(w)
end)

test("vig seen: a rider who has listened for long waits for the proof that follows a driver's first word on the channel", function()
	local w = T.newWorld({ seed = 7 })
	local d, r = driver(w, GOLD), client(w, RIDER)
	T.settle(w)
	w:advance(400)
	Swarm.setWindow(r, true)
	w:advance(60)
	ok(d.W.SetDriving(true) ~= false, "online")
	local key = r.W.Key(GOLD)
	ok(til(w, 20, function() return own(r, key) end), "listed")
	local took = til(w, 30, function() return r.W.IsVig(key) end)
	ok(took and took <= 8, "gold after " .. tostring(took) .. " s")
	w:advance(120)
	eq(asks(w, RIDER, GOLD), 0, "nothing was asked: it came on the channel")
	eq(proofs(w, GOLD, RIDER), 0, "nor whispered")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. Along with a question that goes anyway
---------------------------------------------------------------------------

test("vig seen: a question that goes anyway asks for the proof as well and says the same otherwise; never twice at once, never of others", function()
	local w = T.newWorld({ seed = 8 })
	local r = client(w, RIDER)
	T.settle(w)
	Swarm.setWindow(r, true)
	w:advance(75)
	local W = r.W
	local own = W.Mod("Net.Vig").tick
	W.Mod("Net.Vig").tick = function() end -- (no question of its own here)
	local function goes(name, place) -- a question to that player goes out: its text
		local log = #w.addonLog
		W.SendTo(name, "Q", "1", "", "", place, "l", "", W.VERSION, "", "", "1", "", "2")
		w:advance(3)
		for i = log + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == RIDER and m.text:match("^Q~") and field(m.text, 4) == place then return m.text end
		end
	end
	V.hear(w, r, GOLD, { flag = "1", held = "1", ver = W.VERSION })
	local text = goes(GOLD, "Ratchet")
	for i, v in ipairs({ "1", "", "", "Ratchet", "l", "", W.VERSION, "", "", "1", "1", "2" }) do eq(field(text, i), v, "field " .. i) end
	eq(field(goes(GOLD, "Kargath"), 11), "1", "asked a moment ago, it may still wait here: asked again, they answer once")
	eq(field(goes(GOLD, "Orgrimmar"), 11), "", "but not for long")
	w:advance(20)
	eq(field(goes(GOLD, "Booty Bay"), 11), "", "they send it once a minute: too early")
	w:advance(45)
	eq(field(goes(GOLD, "Undercity"), 11), "1", "nothing came: asked again")
	w:advance(185)
	V.hear(w, r, GOLD, { flag = "1", held = "1", ver = W.VERSION }) -- (still on)
	goes(GOLD, "Crossroads") -- (the third time, if no other question went meanwhile)
	eq(W.Mod("Net.Vig").marks()[W.Key(GOLD)].asks, 3, "three times in all")
	w:advance(200)
	eq(field(goes(GOLD, "Thunder Bluff"), 11), "", "no more than that")
	-- one whose row I have from others only: they would take me for somebody who has their word
	V.hear(w, r, SECOND, { flag = "1", held = "1", ver = W.VERSION })
	W.drivers[W.Key(SECOND)].told = true
	eq(field(goes(SECOND, "Ratchet"), 11), "", "a row without a word of their own")
	-- who makes no such claim, or does not say that they hold one
	for name, o in pairs({ ["Plain Lock"] = {}, ["Bare Lock"] = { flag = "1" } }) do
		o.ver = W.VERSION
		V.hear(w, r, name, o)
		eq(field(goes(name, "Ratchet"), 11), "", name .. " is not asked")
	end
	W.Mod("Net.Vig").tick = own
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. What the other questions and the rides keep
---------------------------------------------------------------------------

test("vig seen: questions for proofs take no room of the others: the minute's list is untouched, and places in the outbox stay free", function()
	local w = T.newWorld({ seed = 9 })
	local r = client(w, RIDER)
	T.settle(w)
	Swarm.setWindow(r, true)
	w:advance(80)
	local W, fb, TM = r.W, r.W.fallback, r.W.Mod("Net.Transport")
	local NETK = W.Mod("Net.Base").NETK
	TM.proofWanted = nil -- (only questions of its own here)
	local log, booked = #w.addonLog, 0
	local real = W.SendTo
	W.SendTo = function(name, kind, ...)
		local before = #fb.qSent
		local out = real(name, kind, ...)
		if kind == "Q" and select(11, ...) == "1" then booked = booked + #fb.qSent - before end
		return out
	end
	for i = 1, 10 do V.hear(w, r, "Mark " .. string.char(64 + i, 96 + i), { flag = "1", held = "1", ver = W.VERSION }) end
	for _ = 1, 12 do
		w:advance(1)
		ok(TM.fallbackWaiting() <= NETK.MAX_LOW - 4, "places stay free")
	end
	local n = proofAsks(w, RIDER, log)
	eq(n, NETK.VIG_OWN, "asked")
	eq(booked, 0, "none of them counts among the minute's questions")
	-- a full outbox: no question for a proof is put in it
	local flush = W.FlushQueue
	W.FlushQueue = function() end
	for i = 1, NETK.MAX_LOW - 4 do real("Other " .. string.char(64 + i, 96 + i), "Q", "1", "", "", "", "", "", W.VERSION) end
	V.hear(w, r, "Late Mark", { flag = "1", held = "1", ver = W.VERSION })
	local was = TM.fallbackWaiting()
	for _ = 1, 5 do W.Mod("Net.Vig").tick() end
	eq(TM.fallbackWaiting(), was, "nothing more waits")
	W.FlushQueue = flush
	T.clean(w)
end)

test("vig seen: a driver I asked for the proof is not one met on another channel name; one who whispers unasked still is", function()
	local w = T.newWorld({ seed = 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	for i = 1, 6 do T.goOnline(T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale"), { price = 20000 + i * 100, wait = 1 }) end
	w:advance(60)
	local r = T.rider(w, RIDER)
	V.use(r.W)
	local W, spread = r.W, r.W.Mod("Net.ChannelSpread")
	W.UI.Show("home")
	ok(til(w, 200, function() return spread.status().stats.asks > 0 end), "no ride for a while: a look at other names")
	eq(spread.status().stats.found, 0, "nobody met there yet")
	local inject = w.inject -- (what goes to the channel goes to the one we are on)
	w.inject = function(self, from, text, chat, to, prefix, on) return inject(self, from, text, chat, to, prefix, on or W.CHANNEL) end
	local word = { flag = "1", held = "1", ver = W.VERSION }
	V.hear(w, r, GOLD, word)
	ok(til(w, 20, function() return asks(w, RIDER, GOLD) > 0 end), "asked for the proof")
	eq(W.Mod("Net.Base").fb.qAt[W.Key(GOLD)], nil, "by a question of its own")
	word.chat, word.price = "WHISPER", 7000
	V.hear(w, r, GOLD, word)
	w:advance(3)
	eq(W.drivers[W.Key(GOLD)].price, 7000, "the answer is in their row")
	eq(W.drivers[W.Key(GOLD)].via, "CHANNEL", "which stays the one heard on the channel (3.0.0)")
	eq(spread.status().stats.found, 0, "met by my own question")
	eq(spread.trouble(), false, "the first names are fine")
	V.hear(w, r, SECOND, { chat = "WHISPER" })
	w:advance(3)
	eq(spread.status().stats.found, 1, "nobody asked this one")
	T.clean(w)
end)

test("vig seen: nobody is asked for a proof during a ride of mine, nor with the window closed", function()
	local w = T.newWorld({ seed = 10 })
	local r = client(w, RIDER)
	T.settle(w)
	local W = r.W
	V.hear(w, r, GOLD, { flag = "1", held = "1", ver = W.VERSION })
	W.SendTo(GOLD, "Q", "1", "", "", "", "", "", W.VERSION)
	w:advance(30)
	eq(proofAsks(w, RIDER, 0), 0, "the window is closed")
	local Vig, TM, ride = W.Mod("Net.Vig"), W.Mod("Net.Transport"), W.RideActive
	local tick, wanted = Vig.tick, TM.proofWanted
	local function riding(fn) -- (only these two are told of a ride)
		return function(...)
			W.RideActive = function() return true end
			local a = fn(...)
			W.RideActive = ride
			return a
		end
	end
	Vig.tick, TM.proofWanted = riding(tick), riding(wanted)
	Swarm.setWindow(r, true)
	V.hear(w, r, GOLD, { flag = "1", held = "1", ver = W.VERSION })
	w:advance(30)
	eq(proofAsks(w, RIDER, 0), 0, "a ride goes on")
	Vig.tick, TM.proofWanted = tick, wanted
	V.hear(w, r, GOLD, { flag = "1", held = "1", ver = W.VERSION })
	w:advance(5)
	ok(proofAsks(w, RIDER, 0) >= 1, "now they are asked")
	T.clean(w)
end)

test("vig seen: in the outbox a ride goes first, then the answers, then a proof", function()
	local w = T.newWorld({ seed = 11 })
	local d = driver(w, GOLD)
	T.settle(w)
	local W, TM = d.W, d.W.Mod("Net.Transport")
	for _, n in ipairs({ "Rid Aa", "Rid Bb", "Rid Cc", "Rid Dd" }) do V.online(w, n) end
	local flush, sent = W.FlushQueue, #w.addonLog
	W.FlushQueue = function() end
	W.SendTo("Rid Aa", "D", "a", "b")
	W.SendTo("Rid Bb", "VG", "2", "0", "a", "b", "c")
	W.SendTo("Rid Cc", "D", "a", "b")
	W.SendTo("Rid Dd", "S", "ride1", "invited")
	W.FlushQueue = flush
	flush()
	w:advance(12)
	local seen = {}
	for i = sent + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == GOLD and m.target and m.target:match("^Rid ") then seen[#seen + 1] = m.text:match("^(%u+)~") end
	end
	eq(table.concat(seen, " "), "S D D VG", "the order they left in")
	eq(TM.fallbackWaiting(), 0, "nothing is left")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 4. The driver: first answers, then proofs; the row again only when it is another one
---------------------------------------------------------------------------

-- a proven driver who is on, and the whispers they send from now on: kinds(name) = "D VG", all() = { { kind, to, at }, ... }
local function alone(seed)
	local w = T.newWorld({ seed = seed })
	local d = driver(w, GOLD)
	T.settle(w)
	ok(d.W.SetDriving(true) ~= false, "online")
	w:advance(90)
	local from = #w.addonLog
	local function all()
		local out = {}
		for i = from + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == GOLD and m.chatType == "WHISPER" then out[#out + 1] = { kind = m.text:match("^(%u+)~"), to = m.target } end
		end
		return out
	end
	local function kinds(name)
		local out = {}
		for _, m in ipairs(all()) do if m.to == name and (m.kind == "D" or m.kind == "VG") then out[#out + 1] = m.kind end end
		return table.concat(out, " ")
	end
	return w, d, all, kinds
end
local function whisper(w, d, name, ...) -- a question from a player without a client
	V.online(w, name)
	w:inject(name, d.W.Encode("Q", ...), "WHISPER", d)
end
local function names(what, n)
	local out = {}
	for i = 1, n do out[i] = what .. " " .. string.char(64 + i, 96 + i, 96 + i) end
	return out
end

-- the question a rider really sends to that driver now, once they hold the row
local function realQuestion(w, d)
	local r = client(w, RIDER)
	w:advance(1)
	r.W.Mod("Net.Transport").proofWanted = nil -- (only questions of its own here)
	Swarm.setWindow(r, true)
	ok(til(w, 90, function() return own(r, r.W.Key(GOLD)) and asks(w, RIDER, GOLD) > 0 end), "asked")
	for _, m in ipairs(w:messages("Q", RIDER, "WHISPER")) do
		if m.target == GOLD and field(m.text, 11) == "1" and field(m.text, 5) == "" then Swarm.setWindow(r, false) return m.text end
	end
	error("no question of its own for the proof")
end

test("vig seen: no proof leaves a driver while somebody still waits for a first answer, whichever copy asked for it", function()
	for _, new in ipairs({ true, false }) do
		local w, d, all = alone(12)
		noChannelProofs(w)
		local ver, real = d.W.VERSION, realQuestion(w, d)
		w:advance(70)
		local from = #all()
		for _, n in ipairs(names("Gold", 3)) do -- (they hold the row)
			if new then
				V.online(w, n)
				w:inject(n, real, "WHISPER", d)
			else
				whisper(w, d, n, "1", "", "", "", "", "", ver, "", "", "", "1")
			end
		end
		for _, n in ipairs(names("New", 9)) do whisper(w, d, n, "1", "", "", "", "", "", ver) end
		w:advance(40)
		local answers, proof = 0, 0
		for i, m in ipairs(all()) do
			if i > from and m.kind == "D" and m.to:match("^New ") then
				answers = answers + 1
				eq(proof, 0, tostring(new) .. ": answer " .. answers .. ": no proof went before it")
			elseif i > from and m.kind == "VG" then
				proof = proof + 1
			end
		end
		eq(answers, 9, "everybody had their answer")
		eq(proof, 3, "and the three their proofs")
		T.clean(w)
	end
end)

test("vig seen: whoever names an older row of mine gets the new one after everybody who has none, however often these ask", function()
	local w, d, all, kinds = alone(17)
	noChannelProofs(w)
	local ver, new = d.W.VERSION, names("New", 9)
	for _, n in ipairs(new) do whisper(w, d, n, "1", "", "", "", "", "", ver) end
	whisper(w, d, "Old Aaa", "1", "", "", "", "", "", ver, "", "", "o1", "1")
	whisper(w, d, new[8], "1", "", "", "", "", "", ver, "", "", "o1", "1") -- (waits for the first one still: keeps that place)
	eq(kinds(new[8]) .. kinds("Old Aaa"), "", "both wait")
	w:advance(30)
	local order = {}
	for _, m in ipairs(all()) do if m.kind == "D" then order[#order + 1] = m.to end end
	eq(#order, 10, "everybody had one row: " .. table.concat(order, ", "))
	eq(order[10], "Old Aaa", "the last of them")
	eq(kinds("Old Aaa"), "D VG", "with the proof after it")
	T.clean(w)
end)

test("vig seen: a driver who answers all the time still sends the proof, in turn with the answers to those who have the row", function()
	local w, d, all, kinds = alone(13)
	noChannelProofs(w)
	local ver, real = d.W.VERSION, realQuestion(w, d)
	local ask = names("New", 14)
	for _, n in ipairs(ask) do whisper(w, d, n, "1", "", "", "", "", "", ver) end
	w:advance(25)
	for _, n in ipairs(ask) do eq(kinds(n), "D", n .. " has the row") end
	V.online(w, "Gold Aaa")
	local at, before = nil, #all()
	for s = 1, 40 do -- (two of them ask again every second, twice what a driver can answer)
		for i = 0, 1 do whisper(w, d, ask[(s * 2 + i) % #ask + 1], "1", "", "", "", "", "", ver) end
		if s == 10 then w:inject("Gold Aaa", real, "WHISPER", d) end
		w:advance(1)
		if not at and kinds("Gold Aaa") ~= "" then at = s - 10 end
	end
	ok(#all() - before >= 35, "the driver was busy all the time: " .. #all() - before)
	eq(kinds("Gold Aaa"), "VG", "what they got")
	ok(at and at <= 6, "the proof left after " .. tostring(at) .. " s")
	T.clean(w)
end)

test("vig seen: who holds the row as it is gets the proof alone; the row goes again when it is another one, or when nobody can tell", function()
	local w, d, all, kinds = alone(16)
	noChannelProofs(w)
	local W, text = d.W, realQuestion(w, d)
	w:advance(20)
	local said = {}
	local sub = d.env.GetSubZoneText()
	W.SetLocalDriver(function() -- (as Swarm.netOnly, with what is said here)
		if W.Char().drive ~= true then return nil end
		local b = { dest = sub ~= "" and sub or d.env.GetZoneText(), mapID = d.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5,
			price = W.Char().price or W.MIN_PRICE, service = W.Char().service or W.Me(), state = "open", team = 1, seats = 4 }
		for k, v in pairs(said) do b[k] = v end
		return b
	end)
	local n = 0
	local function another()
		n = n + 1
		local name = ({ "Asker ", "Later ", "Third " })[math.floor(n / 13) + 1] .. string.char(65 + n % 13, 97 + n % 13)
		V.online(w, name)
		return name
	end
	local function goes(what, t, want)
		local name = another()
		w:inject(name, t, "WHISPER", d)
		w:advance(12)
		eq(kinds(name), want, what)
		return name
	end
	local b = W.DriverBeacon()
	local row = W.Split(text)
	ok(row[12]:find("^o%x+$"), "the question names the offer: " .. tostring(row[12]))
	local function with(v) local p = {} for i, x in ipairs(row) do p[i] = x end p[12] = v return table.concat(p, "~") end
	goes("the very same row", text, "VG")
	said.x, said.y = 0.51, 0.49
	goes("a few steps on: the same row", text, "VG")
	for _, c in ipairs({ { "price", (b.price or 0) + 5000 }, { "state", "busy" }, { "dest", "Kargath" }, { "team", 3 }, { "seats", 1 }, { "queue", 7 },
		{ "onCall", true }, { "wuberHour", true }, { "guildHouse", true }, { "unlisted", true }, { "danger", 2 }, { "glow", "9" }, { "service", "Other Rides" } }) do
		local was = said[c[1]]
		said[c[1]] = c[2]
		goes("another " .. c[1], text, "D VG")
		said[c[1]] = was
	end
	local lately = goes("the first row again", text, "VG")
	-- a new price while the proof still waits to go: the row goes within seconds, once; or right after the proof. Half a
	-- minute after the question no more: they would hear it like everybody, or be gone
	local TM = W.Mod("Net.Transport")
	local kRoom = TM.kRoom
	for _, c in ipairs({ { 8, 60, "D", "D VG" }, { 7, 0, "", "VG D" }, { 33, 0, "", "VG" } }) do
		local slow = another()
		TM.kRoom = function() return false end
		w:inject(slow, text, "WHISPER", d)
		w:advance(c[1])
		eq(kinds(slow), "", "nothing yet")
		said.price = (b.price or 0) + 7000
		w:advance(math.min(c[2], 8))
		eq(kinds(slow), c[3], "8 s after the change")
		w:advance(math.max(0, c[2] - 8))
		eq(kinds(slow), c[3], "and no second one while the proof waits")
		TM.kRoom = kRoom
		w:advance(8)
		eq(kinds(slow), c[4], "in all, a new price after " .. c[1] .. " s")
		said.price = nil
	end
	for _, v in ipairs({ "", "1", "0", "o", "o1", row[12] .. "0", row[12]:sub(1, -2), "x" .. row[12]:sub(2), ("o"):rep(60) }) do goes("field 10: '" .. v .. "'", with(v), "D VG") end
	-- a driver who cannot build the row right now, or offers it to some players only
	local real = W.Mod("Net.Beacons").beaconArgs
	W.Mod("Net.Beacons").beaconArgs = function() error("cannot") end
	goes("an error of mine", text, "D VG")
	W.Mod("Net.Beacons").beaconArgs = real
	-- closed: no row to send, as before
	d.W.SetDriving(false)
	w:advance(60)
	local heard = false
	for _, m in ipairs(all()) do heard = heard or m.to == lately and m.kind == "X" end
	ok(heard, "who got the proof alone hears that the driver closed, as everybody who asked")
	goes("closed", text, "VG")
	T.clean(w)
end)

test("vig seen: a table question that asks for the proof as well is answered as one", function()
	local w, d, _, kinds = alone(17)
	V.online(w, "Tab Asker")
	local ver = d.W.VERSION
	local log = #w.addonLog
	whisper(w, d, "Tab Asker", "1", "", "", "", "l", "", ver, "", "", "1", "1", "2")
	w:advance(15)
	local table_ = 0
	for i = log + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == GOLD and m.target == "Tab Asker" and not m.text:match("^VG~") then table_ = table_ + 1 end
	end
	ok(table_ >= 1, "their table or their row came")
	ok(kinds("Tab Asker"):find("VG", 1, true), "and the proof: " .. kinds("Tab Asker"))
	T.clean(w)
end)
