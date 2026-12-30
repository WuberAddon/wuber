-- ChatGPT's network review of 2.6.5 (13 Dec 2026), the channel items 7, 8 and 11: each claim proven here with a test that
-- failed on the code it was read on, named after the player's case. (Item 5, a dead sign dropped in a loading screen's
-- quiet, is the Horde walk's own fix and test: tests/net/horde_walk_265_test.lua.)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.BEA

local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function chan(c) return c.W.Mod("Net.Channels") end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

local function inList(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() and not ch.pending then return true end
	end
	return false
end

local function names(c)
	local out = {}
	for _, ch in ipairs(c.player.channels) do out[#out + 1] = ch.index .. "." .. ch.name .. (ch.pending and "?" or "") .. (ch.deaf and "!" or "") end
	return table.concat(out, " ")
end

local function knows(r, list)
	local seen = {}
	for _, d in ipairs(list) do
		seen[r.W.Key(d.player.name)] = { name = d.player.name, addr = d.player.name, at = r.env.time() - 10 }
	end
	r.W.db.seenDrivers = seen
end

-- #7: a rider follows her drivers' voices to name 2 (the faction's first name is dead for them, alive for her) and then opens as a
-- driver herself; name 2 takes her messages and delivers none of hers (an owner muted her there). v1 adopted the name she
-- was in as her LIVE at once, with no echo of her own on it; spec B9 v3: a driver's LIVE is the lowest usable name, so a
-- name only her rider voices chose is no start unless her own message came back on it.
local function riderOnName2(seed)
	local w = slotWorld(seed)
	local d = T.driver(w, ANITA)
	local me = T.driver(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w, 30)
	w:disableChannel(chan(d).Name(1), function(c) return c == d end)
	T.goOnline(d)
	local two = chan(d).Name(2)
	ok(until_(w, 600, function() return d.W.CHANNEL == two and d.W.OnNetwork() end) ~= nil,
		"setup: the driver is on name 2 (" .. tostring(d.W.CHANNEL) .. ": " .. names(d) .. ")")
	knows(me, { d })
	me.W.UI.Show("home")
	ok(until_(w, 180, function() return me.W.CHANNEL == two and inList(me, two) end) ~= nil,
		"setup: as a rider she follows her driver to name 2 (" .. tostring(me.W.CHANNEL) .. ": " .. names(me) .. ")")
	ok(not chan(me).aliveFor(two), "setup: her own message never came back on name 2")
	return w, d, me, two
end

test("chatgpt 265 #7: a rider who opens as a driver on a name that never echoed her starts on the lowest usable name", function()
	local w, _, me, two = riderOnName2(2)
	w:muteChannel(two, me, true)
	me.W.Driver.SetOnline(true)
	local one = chan(me).Name(1)
	local spoke = until_(w, 30, function()
		return me.W.CHANNEL == one and me.W.OnNetwork() and chan(me).aliveFor(one)
	end)
	ok(spoke ~= nil, "she speaks on the faction's first name within 30 s and her own message comes back there (" .. tostring(me.W.CHANNEL)
		.. ": " .. names(me) .. ")")
	T.clean(w)
end)

test("chatgpt 265 #7: a rider who opens as a driver on a name that echoes her first D stays there", function()
	local w, _, me, two = riderOnName2(2)
	me.W.Driver.SetOnline(true)
	local moved
	until_(w, 60, function()
		if me.W.CHANNEL ~= two then moved = tostring(me.W.CHANNEL) end
		return false
	end)
	ok(moved == nil and chan(me).aliveFor(two), "she speaks on name 2 with her drivers (moved to " .. tostring(moved) .. ": "
		.. names(me) .. ")")
	T.clean(w)
end)

test("chatgpt 265 #7: a driver who closes and opens again keeps the name her own message came back on", function()
	local w = slotWorld(3)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	w:disableChannel(chan(d).Name(1))
	T.goOnline(d)
	local two = chan(d).Name(2)
	ok(until_(w, 600, function() return d.W.CHANNEL == two and d.W.OnNetwork() and chan(d).aliveFor(two) end) ~= nil,
		"setup: she speaks on name 2 (" .. tostring(d.W.CHANNEL) .. ": " .. names(d) .. ")")
	d.W.ChannelLogOn = true
	T.goOffline(d)
	w:advance(20)
	T.goOnline(d, { wait = 1 })
	local moved
	until_(w, 60, function()
		if d.W.CHANNEL ~= two then moved = tostring(d.W.CHANNEL) end
		return false
	end)
	if moved then print(d.W.ChannelLogText()) end
	ok(moved == nil, "she stays on name 2, where her own message came back (moved to " .. tostring(moved) .. ": " .. names(d) .. ")")
	T.clean(w)
end)

-- #8: the 2.6.5 send gate let only D and X on the channel, so "Clickers wanted" (kind H: the ask, "I can click", their
-- ends) and a bounty's channel copy (kind W) were dropped on a healthy channel: the Clickers boards stayed empty.
local function clickersWorld()
	local ANA, DAN, CREW1, CREW2 = "Ana Smith", "Dan Clicker", "Bea Jones", "Cal Brown"
	local key = function(name) return (name:lower():gsub("[%s%-]+", " ")) end
	local crew = { { name = CREW1, role = "helper", app = false }, { name = CREW2, role = "helper", app = false } }
	local w = slotWorld(4)
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	for _, n in ipairs({ CREW1, CREW2 }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	T.settle(w, 30)
	w:group({ ANA, CREW1 })
	w:advance(2)
	return w, a, d
end

test("chatgpt 265 #8: a Warlock short of clickers asks on a healthy channel and a player with Wuber open sees it", function()
	local w, a, d = clickersWorld()
	a.W.UI.Show("home")
	d.W.UI.Show("home")
	ok(until_(w, 60, function() return a.W.OnNetwork() and d.W.OnNetwork() and a.W.CHANNEL == d.W.CHANNEL end) ~= nil,
		"setup: both in the same name of ours (" .. names(a) .. " / " .. names(d) .. ")")
	ok((a.W.Clickers.CanAsk()), "setup: she may ask")
	eq(a.W.Clickers.Ask(true), true, "she asks")
	ok(until_(w, 120, function() return #d.W.Clickers.List() > 0 end) ~= nil,
		"the ask reaches his Clickers board (" .. #T.msgs(w, "H", "Ana Smith", "CHANNEL") .. " H sent on the channel)")
	d.W.Clickers.Available(true)
	ok(until_(w, 120, function() return #a.W.Clickers.AvailList() > 0 end) ~= nil, "his \"I can click\" reaches her board")
	T.clean(w)
end)

test("chatgpt 265 #8: a bounty with no community and no recent driver still goes on the channel her drivers hear", function()
	local w = slotWorld(5)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	T.goOnline(d)
	r.W.UI.Show("home")
	ok(until_(w, 60, function() return r.W.OnNetwork() and d.W.OnNetwork() and r.W.CHANNEL == d.W.CHANNEL end) ~= nil,
		"setup: rider and driver in the same name (" .. names(r) .. " / " .. names(d) .. ")")
	local pinned, why = r.W.Bounty.Pin("Gadgetzan", 5000)
	ok(pinned, "setup: the bounty is pinned (" .. tostring(why) .. ")")
	ok(until_(w, 30, function() return #T.msgs(w, "W", TESTCHAR, "CHANNEL") > 0 end) ~= nil, "her W goes on the channel")
	T.clean(w)
end)

test("chatgpt 265 #8: other kinds still never go on a walk name, and W at most 4 a minute", function()
	local w = slotWorld(6)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	r.W.UI.Show("home")
	ok(until_(w, 60, function() return r.W.OnNetwork() end) ~= nil, "setup: in a name of ours")
	local S = r.W.Mod("Net.ChannelSlots")
	eq(S.maySend("Q"), false, "a rider's Q stays off the channel")
	eq(S.maySend("D"), false, "a rider's D stays off the channel")
	local n = 0
	for _ = 1, 10 do if S.maySend("W") then n = n + 1 end end
	eq(n, 4, "W: 4 in one minute, then held")
	eq(S.maySend("H"), false, "(H shares them)")
	w:advance(61)
	eq(S.maySend("W"), true, "a minute later W goes again")
	eq(S.maySend("H"), true, "and H")
	T.clean(w)
end)

-- #11: a client whose faction is not known yet (UnitFactionGroup gives nothing) built names with the letter X, the same
-- for both factions; it joins none of them and waits for its faction.
test("chatgpt 265 #11: a driver whose faction is not known yet joins no X name; once it is known she is on her own", function()
	local w = slotWorld(7)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	local real = d.env.UnitFactionGroup
	local one = chan(d).Name(1)
	d.env.UnitFactionGroup = function() return nil end
	w:disableChannel(one)
	T.goOnline(d)
	local xs = false
	until_(w, 240, function()
		for _, ch in ipairs(d.player.channels) do
			local n = ch.name:lower()
			if n ~= "wubernet" and chan(d).isName(n) and n:match("x%d*$") then xs = true end
		end
		return false
	end)
	ok(not xs, "no name of the X walk was joined (" .. names(d) .. ")")
	d.env.UnitFactionGroup = real
	local two = chan(d).Name(2)
	ok(two:match("H$") ~= nil, "her faction's name 2: " .. tostring(two))
	ok(until_(w, 300, function() return d.W.CHANNEL == two and d.W.OnNetwork() end) ~= nil,
		"with her faction known she speaks on her faction's name 2 (" .. tostring(d.W.CHANNEL) .. ": " .. names(d) .. ")")
	T.clean(w)
end)
