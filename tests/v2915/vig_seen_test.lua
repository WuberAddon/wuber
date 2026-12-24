-- (2.9.15) The gold of a proven driver comes seconds after the row (Net.Vig): one question soon, also when the minute's questions
-- are used up, or along with a question that goes anyway; and a busy driver's proof takes its turn among their answers. The check
-- itself is the one of 2.9.6. Real network code on both sides, real proofs made with the test key.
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
	return c
end
local function driver(w, name)
	local d = client(w, name, { light = true, driver = true })
	ok(V.unlock(d.W), "the proof is taken")
	return d
end
-- a rider's own copy never hears the proof on the channel, as most of the time in the game
local function deafToChannelProofs(w)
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
	eq(field(goes(GOLD, "Undercity"), 11), "1", "nothing came: asked again")
	w:advance(70)
	goes(GOLD, "Crossroads") -- (the third time, if no other question went meanwhile)
	eq(W.Mod("Net.Vig").marks()[W.Key(GOLD)].asks, 3, "three times in all")
	w:advance(200)
	eq(field(goes(GOLD, "Thunder Bluff"), 11), "", "no more than that")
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
	for i = 1, 10 do V.hear(w, r, "Mark " .. string.char(64 + i, 96 + i), { flag = "1", held = "1", ver = W.VERSION }) end
	local log, booked = #w.addonLog, 0
	local real = W.SendTo
	W.SendTo = function(name, kind, ...)
		local before = #fb.qSent
		local out = real(name, kind, ...)
		if kind == "Q" and select(11, ...) == "1" then booked = booked + #fb.qSent - before end
		return out
	end
	for _ = 1, 12 do
		w:advance(1)
		ok(TM.fallbackWaiting() <= NETK.MAX_LOW - 4, "places stay free")
	end
	local n = proofAsks(w, RIDER, log)
	ok(n >= 3 and n <= NETK.VIG_OWN, "asked " .. n)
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

test("vig seen: the proof of a driver who answers all the time takes its turn among the answers, and rides go before it", function()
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
	eq(table.concat(seen, " "), "S D VG D", "the order they left in")
	eq(TM.fallbackWaiting(), 0, "nothing is left")
	T.clean(w)
end)
