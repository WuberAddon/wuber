-- 2.6.5, the final sweep of 13 Dec 2026, the channel slots' and the governor's items: a driver who waited as a rider is
-- not locked out of her channel, a refused join counts once, one account cannot keep the drivers' rows off the name, and
-- the cold ask's answers are never held and stay few at 200 drivers.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA = T.ANITA

local function slotWorld(seed)
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = seed or 7 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end
local function scale(c) return c.W.Mod("Net.ChannelScale") end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

-- A Horde driver whose first walk name is dead (faction first: her faction's own name), open and settled on name 2.
local function onName2(seed)
	local w = slotWorld(seed)
	local d = T.driver(w, ANITA, { faction = "Horde", spot = "Orgrimmar" })
	w:disableChannel(chan(d).Name(1))
	T.settle(w, 20)
	T.goOnline(d)
	ok(until_(w, 600, function() return d.W.OnNetwork() and d.W.CHANNEL == chan(d).Name(2) end) ~= nil,
		"she is on name 2 (" .. tostring(d.W.CHANNEL) .. ")")
	w:advance(60)
	return w, d
end

local function chanD(w, who, from, holds)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.at >= from and e.from == who and e.chatType == "CHANNEL" and (e.text or ""):match("^D")
			and e.text:find(holds, 1, true) then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------
-- A driver who was a rider a minute ago (M2) and a refusal told twice (M6)
---------------------------------------------------------------------------
test("slots sweep 265: a Horde driver who opened her window before GO ONLINE is not kept off her channel by the rider's wait", function()
	local w = slotWorld(3)
	local d = T.driver(w, ANITA, { faction = "Horde", spot = "Orgrimmar" })
	local first = chan(d).Name(1):lower() -- (faction first: place 1 is her faction's own name)
	w:disableChannel(chan(d).Name(1))
	T.settle(w, 20)
	local tried = {}
	local real = w.joinChannel
	function w.joinChannel(self, client, name)
		if client == d then tried[#tried + 1] = { name = tostring(name):lower(), at = self.time } end
		return real(self, client, name)
	end
	d.W.UI.Toggle(true) -- (as a rider: the dead first name refuses her, a wait starts)
	w:advance(30)
	local t = w.time
	T.goOnline(d)
	w:advance(20)
	-- (faction first: her rider's walk may have set the dead first name aside and put her on name 2 already; either she
	-- is on a channel now or she tried one of our names since she went online)
	local again = d.W.OnNetwork()
	for _, x in ipairs(tried) do if x.at >= t and chan(d).isName(x.name) then again = true end end
	local seen = {}
	for _, x in ipairs(tried) do seen[#seen + 1] = x.name .. "@" .. (x.at - t) end
	ok(again, "as a driver she tries her live name at once, not after the rider's wait (first " .. first .. "; tried "
		.. table.concat(seen, ",") .. "; on " .. tostring(d.W.CHANNEL) .. ")")
	ok(until_(w, 240, function() return d.W.OnNetwork() end) ~= nil, "and she is on a channel (" .. tostring(d.W.CHANNEL) .. ")")
	T.clean(w)
end)

test("slots sweep 265: a driver's standby name is not held by the wait from her failed join of it as a rider", function()
	local w = slotWorld(23)
	local d = T.driver(w, ANITA)
	T.settle(w, 60)
	d.W.UI.Toggle(true)
	w:advance(10)
	local nx = chan(d).Name(2)
	slots(d).signGate(nx, "nojoin")
	w:advance(10)
	slots(d).signGate(nx, "nojoin") -- (two failures: ten minutes)
	w:advance(5)
	T.goOnline(d)
	local function holds()
		for _, c in ipairs(d.player.channels) do
			if c.name:lower() == nx:lower() and not c.pending then return true end
		end
		return false
	end
	ok(until_(w, 60, holds) ~= nil, "she holds her standby name within a minute of going online")
	T.clean(w)
end)

test("slots sweep 265: a rider whose join was refused and then found missing waits one minute, not ten", function()
	local w = slotWorld(5)
	local r = T.rider(w, "Nora Frost", { faction = "Horde" })
	T.settle(w, 60)
	local S = slots(r)
	local name = chan(r).Name(2)
	local before = S.status().stats.retries
	S.signGate(name, "refused") -- (the game's notice)
	w:advance(3)
	S.signGate(name, "nojoin") -- (the look 3 s later finds her not joined: the same join)
	eq(S.status().stats.retries, before + 1, "one failed join, counted once")
	w:advance(70)
	S.signGate(name, "nojoin") -- (a later join that failed too counts)
	eq(S.status().stats.retries, before + 2, "the next failure counts again")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- M3: one account cannot keep the drivers' rows off the live name
---------------------------------------------------------------------------
test("slots sweep 265: the governor counts at most two a minute from one player, and only drivers' rows", function()
	local w = slotWorld(7)
	local c = T.rider(w, "Nora Frost", { faction = "Horde" })
	T.settle(w, 90)
	local Sc = scale(c)
	Sc.reset()
	for i = 1, 30 do Sc.noteHeard(true, "D", "troll"); w:advance(1) end
	eq(Sc.rate(), 2, "thirty D of one player count as two")
	for _, k in ipairs({ "H", "W", "M", "Z" }) do Sc.noteHeard(true, k, "other " .. k) end
	eq(Sc.rate(), 2, "only D and X count")
	Sc.noteHeard(true, "X", "second")
	Sc.noteHeard(true, "echo", nil)
	eq(Sc.rate(), 4, "another player's X and her own echo count")
	w:advance(61)
	Sc.noteHeard(true, "D", "troll")
	eq(Sc.rate(), 1, "a minute later the same player counts again")
	T.clean(w)
end)

test("slots sweep 265: a Horde driver's price change reaches the channel while one account floods it", function()
	local w, d = onName2(11)
	local text = d.W.Encode("D", "1", "Ratchet", 1413, 500, 500, 6000, "", "open", 1, 0, "", "2.6.5")
	local function flood(secs)
		for i = 1, secs, 2 do
			d:fire("CHAT_MSG_ADDON", d.W.PREFIX, text, "CHANNEL", "Trollface", nil, nil, d.W.ChannelIndex(), d.W.CHANNEL)
			w:advance(2)
		end
	end
	flood(150)
	local t = w.time
	d.W.Drive.SetPrice(77000)
	flood(20)
	ok(chanD(w, d.player.name, t, "~77000~") > 0, "her change is on the channel within 20 s (heard " .. scale(d).rate() .. " a minute)")
	T.clean(w)
end)

test("slots sweep 265: a driver's first row after opening is never held by a busy name", function()
	local w, d = onName2(13)
	for i = 1, 40 do scale(d).noteHeard(true, "D", "driver " .. i) end
	ok(scale(d).rate() >= 20, "a busy name")
	eq(d.W.Mod("Net.Beacons").scaleHold(true, true), 0, "her first D goes at once")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The cold ask: its answers and the governor; 200 drivers
---------------------------------------------------------------------------
test("slots sweep 265: a cold rider is answered within 10 s though the drivers' channel rows are held", function()
	local w = slotWorld(17)
	local ds = {}
	for i, n in ipairs({ "Ash Brook", "Birch Brook", "Clay Brook" }) do
		ds[i] = w:addClient(n, { spot = "Ratchet", class = "WARLOCK", faction = "Horde", lockEngine = true })
		T.netOnly(ds[i])
		ds[i].W.SetDriving(true)
	end
	w:advance(90)
	for _, d in ipairs(ds) do d.W.Mod("Net.Beacons").scaleHold = function() return 600 end end
	local r = w:addClient("Nora Frost", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:advance(5)
	r.W.UI.Toggle(true)
	ok(until_(w, 10, function() return next(r.W.drivers) ~= nil end) ~= nil, "a driver listed within 10 s")
	T.clean(w)
end)

-- 200 open drivers on one name, each knowing about 60 in 100 of the others, then all of them; three cold asks each way:
-- how many answer. One client decides for all 200 in turn, under each one's key (200 clients are more than this Lua
-- holds): the ranking is by the rider's and the drivers' names alone.
test("slots sweep 265: at 200 drivers only a few answer a cold rider, known to each other or only about half", function()
	local w = slotWorld(19)
	local d = w:addClient("Driver Brook", { spot = "Ratchet", class = "WARLOCK", faction = "Horde", lockEngine = true })
	T.netOnly(d)
	d.W.SetDriving(true)
	w:advance(5)
	local S, mine = slots(d), d.W.myKey
	-- (she stays an open driver under every key)
	local B = d.W.Mod("Net.Beacons")
	local beaconFor, open = B.beaconFor, B.beaconFor(nil)
	ok(open ~= nil, "she is open")
	B.beaconFor = function() return open end
	local keys = {}
	for i = 1, 200 do
		keys[i] = d.W.Key("Driver" .. string.char(97 + (i - 1) % 26) .. string.char(97 + math.floor((i - 1) / 26)) .. " Brook")
	end
	local f = {}
	f[7] = "open"
	local function ask(rider, id, share)
		local n, drivers = 0, d.W.drivers
		for i = 1, #keys do
			S.reset()
			d.W.myKey, d.W.drivers = keys[i], {}
			for j = 1, #keys do
				if i ~= j and (i * 7919 + j * 104729) % 100 < share then
					S.heard("D", keys[j], f, d.W.CHANNEL)
					d.W.drivers[keys[j]] = { key = keys[j], name = keys[j], state = "open", dest = "Ratchet", price = 5000 } -- (2.9.7: listed too)
				end
			end
			S.coldHeard(rider, d.W.Key(rider), { "", "", "", "", "", "", "2.6.5", id }, d.W.CHANNEL)
			n = n + (S.status().stats.coldAnswers or 0)
		end
		d.W.drivers = drivers
		return n
	end
	for k, rider in ipairs({ "Nora Frost", "Mira Dunmore", "Tess Corrin" }) do
		local n = ask(rider, "ha1" .. k, 60)
		ok(n >= 1 and n <= 10, "half known, cold ask " .. k .. ": " .. n)
		eq(ask(rider, "al1" .. k, 100), 2, "all known, cold ask " .. k)
	end
	d.W.myKey, B.beaconFor = mine, beaconFor
	T.clean(w)
end)
