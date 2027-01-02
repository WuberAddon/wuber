-- 3.0.0: refused names that stay in the game's list, and the names a player is in at a /reload.
-- The game keeps a name that refused the player in the list until a full log out, marks it there (the list's third value), and gives a
-- second join of it no answer. A driver took such a name for joined after a /reload (Net.Base markedOff), and with four of them no
-- further name was joined (Net.ChannelSlots seatsTaken). A name that works was given up a second after a /reload (leftovers).
local T = ...
local ok, eq, test = T.ok, T.eq, T.test

local function isWalk(n)
	n = tostring(n):lower()
	return n:find("^wuber%a+[ha]$") ~= nil and not n:find("^wuberstop")
end

-- One client in the game as its logs show it. dead: so many of the first names refuse them.
local function stuck(who, dead, seed)
	local w = T.newWorld({ seed = seed or 1, frameStep = 0.5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.numberEarly, w.refusedStays, w.refusedAgain = true, true, false
	local v = { w = w, joins = {}, leaves = {}, back = 0, sent = 0 }
	local me = who == "driver" and T.ANITA or T.TESTCHAR
	v.c = w:addClient(me, { spot = "Ratchet", class = who == "driver" and "WARLOCK" or nil })
	v.c.W.Char().frontDoor = true
	v.C = v.c.W.Mod("Net.Channels")
	for i = 1, dead do w:disableChannel(v.C.Name(i), function(c) return c.player.name == me end) end
	local join, left, send = w.joinChannel, w.leaveChannel, w.sendAddon
	function w.joinChannel(self, c, n, ...)
		if isWalk(n) then v.joins[#v.joins + 1] = n end
		return join(self, c, n, ...)
	end
	function w.leaveChannel(self, c, n, ...)
		if isWalk(n) then v.leaves[#v.leaves + 1] = n end
		return left(self, c, n, ...)
	end
	function w.sendAddon(self, c, p, x, ct, tg)
		local res = send(self, c, p, x, ct, tg)
		if ct == "CHANNEL" then v.sent = v.sent + 1 if res == 7 then v.back = v.back + 1 end end
		return res
	end
	w:advance(40)
	return v
end
local function reload(v)
	v.c = v.w:reload(v.c)
	v.joins, v.leaves, v.back, v.sent = {}, {}, 0, 0
end
-- Whether the client is really in the name it speaks on; how many seconds of s.
local function works(v)
	if not v.c.W.OnNetwork() then return false end
	for _, e in ipairs(v.c.player.channels) do
		if e.name:lower() == v.c.W.CHANNEL:lower() then return not e.pending and not e.deaf end
	end
	return false
end
local function watch(v, s)
	local n = 0
	for _ = 1, s do v.w:advance(1) if works(v) then n = n + 1 end end
	return n
end
local function signs(v) return v.c.W.Mod("Net.ChannelSlots").status().stats.signs end

test("channel stuck 300: after a /reload two messages at most come back from the refused names, not one for each and each again", function()
	for seed = 1, 2 do
		local v = stuck("driver", 3, seed)
		T.goOnline(v.c)
		v.w:advance(150)
		eq(works(v), true, "the scene: on a name that works")
		reload(v)
		local n = watch(v, 300)
		ok(v.back <= 2, "messages that came back: " .. v.back)
		ok((signs(v).lost or 0) <= 1, "no refused name is tested again and again as a lost one") -- (one: a message in the first seconds)
		ok(n >= 290, "seconds of 300 on a name that works: " .. n)
		T.clean(v.w)
	end
end)

test("channel stuck 300: the mark alone never moves a driver off a name that works", function()
	for _, first in ipairs({ 0, 1 }) do -- (1: a refused name before it, so a message comes back while the marks are wrong)
		local v = stuck("driver", first)
		T.goOnline(v.c)
		v.w:advance(150)
		reload(v)
		local real, t = v.c.env.GetChannelList, v.w.time
		v.c.env.GetChannelList = function(...)
			local list = { real(...) }
			if v.w.time - t < 3 then for i = 3, #list, 3 do list[i] = true end end
			return unpack(list)
		end
		local n = watch(v, 300)
		ok(n >= 295, first .. " refused: seconds of 300 on a name that works: " .. n)
		if first == 0 then eq(#v.joins + #v.leaves, 0, "nothing joined, nothing left") end
		T.clean(v.w)
	end
end)

test("channel stuck 300: four and five refused names in the list, and the driver is on the next one, before and after a /reload", function()
	for _, dead in ipairs({ 4, 5 }) do
		local v = stuck("driver", dead)
		T.goOnline(v.c)
		v.w:advance(150)
		local n = watch(v, 300)
		ok(n >= 290, dead .. " refused: seconds of 300 on a name that works: " .. n)
		reload(v)
		n = watch(v, 300)
		ok(n >= 280, dead .. " refused, after a /reload: seconds of 300 on a name that works: " .. n)
		eq(v.C.indexOf(v.c.W.CHANNEL), dead + 1, "the first one that takes them")
		T.clean(v.w)
	end
end)

test("channel stuck 300: a /reload with everything closed keeps the name two minutes, sends nothing for it, and then gives it back", function()
	for _, who in ipairs({ "driver", "rider" }) do for _, back in ipairs({ true, false }) do
		local tag = who .. (back and ", open again: " or ", done: ")
		local v = stuck(who, 0)
		local function open(on)
			if who == "driver" then v.c.W.SetDriving(on) elseif on then v.c.W.UI.Toggle(true) else v.c.W.UI.Toggle(false) end
		end
		if who == "driver" then T.goOnline(v.c) else open(true) end
		v.w:advance(60)
		eq(works(v), true, tag .. "the scene: in the name")
		open(false)
		v.w:advance(20)
		reload(v)
		eq(watch(v, 60), 60, tag .. "in the name a minute later")
		eq(#v.leaves + #v.joins, 0, tag .. "nothing left, nothing joined")
		eq(v.sent, 0, tag .. "nothing sent")
		if back then
			open(true)
			eq(watch(v, 60), 60, tag .. "in the name all the time")
			for _, n in ipairs(v.joins) do ok(n:lower() ~= v.C.Name(1):lower(), tag .. "it was joined again") end -- (a rider alone looks at others)
		else
			v.w:advance(75)
			local n = 0
			for _, e in ipairs(v.c.player.channels) do if isWalk(e.name) then n = n + 1 end end
			eq(n, 0, tag .. "names still held 135 s after the /reload")
			v.w:advance(120)
			eq(#v.joins, 0, tag .. "and none joined again")
		end
		T.clean(v.w)
	end end
end)

-- After a /reload: the list marks every name for so many seconds, and the shift is known again only later (a Warlock whose window does
-- not know its place or its crew yet is no open driver).
local function late(v, wrong, gap)
	reload(v)
	local env, W, t = v.c.env, v.c.W, v.w.time
	local real, bf = env.GetChannelList, W.BeaconFor
	env.GetChannelList = function(...)
		local list = { real(...) }
		if v.w.time - t < wrong then for i = 3, #list, 3 do list[i] = true end end
		return unpack(list)
	end
	local function hidden(...) if v.w.time - t < gap then return nil end return bf(...) end
	if gap > 0 then W.BeaconFor, W.Mod("Net.Beacons").beaconFor = hidden, hidden end
end

test("channel stuck 300: a wrong mark in the first seconds after a /reload costs no name that works, whenever the shift is known again", function()
	for _, who in ipairs({ "driver", "rider" }) do for _, gap in ipairs(who == "driver" and { 0, 3, 8, 30 } or { 0 }) do for _, wrong in ipairs({ 1, 5 }) do
		local tag = ("%s, marks wrong for %d s, shift known after %d s: "):format(who, wrong, gap)
		local v = stuck(who, 0)
		if who == "driver" then T.goOnline(v.c) else v.c.W.UI.Toggle(true) end
		v.w:advance(150)
		local was = v.c.W.CHANNEL
		late(v, wrong, gap)
		if who == "rider" then v.c.W.UI.Toggle(true) end
		local n = watch(v, 300)
		eq(v.c.W.CHANNEL, was, tag .. "still on it")
		ok(n >= 293, tag .. "seconds of 300 on it: " .. n)
		for _, l in ipairs(v.leaves) do ok(l:lower() ~= was:lower(), tag .. "it was left") end
		eq(signs(v).refused, nil, tag .. "a name was taken for refused")
		T.clean(v.w)
	end end end
end)

test("channel stuck 300: names that take nobody new: a driver whose shift is known a few seconds after a /reload is still on the one before it", function()
	for _, gap in ipairs({ 3, 8, 30 }) do
		local v = stuck("driver", 0)
		T.goOnline(v.c)
		v.w:advance(150)
		local was = v.c.W.CHANNEL
		local held, left = {}, v.w.leaveChannel -- (full: whoever is in stays in, and nobody gets in, nor back in)
		for _, e in ipairs(v.c.player.channels) do held[e.name:lower()] = true end
		function v.w.leaveChannel(self, c, name, ...) held[name:lower()] = nil return left(self, c, name, ...) end
		for i = 1, 5 do
			local name = v.C.Name(i)
			v.w:disableChannel(name, function() return not held[name:lower()] end)
		end
		late(v, 0, gap)
		local n = watch(v, 300)
		ok(n >= 293, gap .. " s: seconds of 300 on a name that works: " .. n)
		eq(v.c.W.CHANNEL, was, gap .. " s: still on it")
		T.clean(v.w)
	end
end)

test("channel stuck 300: a rider whose first four or five names refuse them sees the driver on the next one", function()
	for _, dead in ipairs({ 4, 5 }) do
		local v = stuck("rider", dead)
		local d = v.w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK" })
		for i = 1, dead do v.w:disableChannel(v.C.Name(i), function() return true end) end
		v.w:advance(40)
		T.goOnline(d)
		v.w:advance(60)
		eq(d.W.CHANNEL, v.C.Name(dead + 1), dead .. " refused, the scene: the driver speaks on the next one")
		v.c.W.UI.Toggle(true)
		local on, seen
		for s = 1, 120 do
			v.w:advance(1)
			on = on or works(v) and s
			seen = seen or v.c.W.drivers[v.c.W.Key(T.ANITA)] and s
		end
		ok(on and on <= 25, dead .. " refused: on a name that works after " .. tostring(on) .. " s")
		ok(seen and seen <= 30, dead .. " refused: the driver is listed after " .. tostring(seen) .. " s")
		T.clean(v.w)
	end
end)

test("channel stuck 300: a name being left after a /reload is no name that refused the player", function()
	local v = stuck("driver", 0)
	T.goOnline(v.c)
	v.w:advance(60)
	v.c.W.SetDriving(false)
	v.w:advance(20)
	reload(v)
	v.w.leaveLag = 3 -- (the leave takes a moment, and the list marks the name meanwhile)
	local env, going, left = v.c.env, {}, v.w.leaveChannel
	local real = env.GetChannelList
	function v.w.leaveChannel(self, c, n, ...) going[n:lower()] = true return left(self, c, n, ...) end
	env.GetChannelList = function(...)
		local list = { real(...) }
		for i = 3, #list, 3 do if going[list[i - 1]:lower()] then list[i] = true end end
		return unpack(list)
	end
	v.w:advance(119) -- (they are given back two minutes after the /reload)
	for _ = 1, 40 do v.w:advance(0.5) if #v.leaves > 0 then break end end
	ok(#v.leaves > 0, "the scene: a name is being left")
	v.c.W.UI.Toggle(true) -- (and the player is back in that moment)
	v.w:advance(3)
	v.c.W.UI.Toggle(false)
	v.c.W.SetDriving(true)
	v.w:advance(40)
	eq(v.C.indexOf(v.c.W.CHANNEL), 1, "on the first name")
	eq(signs(v).refused, nil, "nothing was taken for refused")
	T.clean(v.w)
end)

-- A driver heard on a name of the walk (place), without anybody there.
local function heardOn(v, key, place)
	local W, now = v.c.W, v.c.W.Mod("Net.Base").now()
	W.drivers[key] = { key = key, name = key, addr = key, state = "open", heard = now, whisperAt = now }
	W.Mod("Net.ChannelSlots").heard("D", key, nil, v.C.Name(place))
end
local function inName(v, place)
	for _, e in ipairs(v.c.player.channels) do
		if e.name:lower() == v.C.Name(place):lower() then return not e.pending and not e.deaf end
	end
	return false
end

test("channel stuck 300: names refuse a rider: one driver on each of two names moves nobody off the name that works", function()
	local v = stuck("rider", 2)
	v.c.W.UI.Toggle(true)
	v.w:advance(40)
	eq(inName(v, 3), true, "the scene: in the third name")
	heardOn(v, "Lowone-Realm", 3)
	v.w:advance(15)
	v.joins, v.leaves = {}, {}
	for i = 1, 40 do
		heardOn(v, i % 2 == 0 and "Lowone-Realm" or "Highone-Realm", i % 2 == 0 and 3 or 4)
		v.w:advance(15)
		eq(inName(v, 3), true, "still in it after " .. i * 15 .. " s")
	end
	T.clean(v.w)
end)

test("channel stuck 300: names refuse a rider: she goes where most drivers are, keeps the name that let her in, and is back without a join", function()
	local v = stuck("rider", 2)
	v.c.W.UI.Toggle(true)
	v.w:advance(40)
	eq(inName(v, 3), true, "the scene: in the third name")
	heardOn(v, "Lowone-Realm", 3)
	local function three(place, s)
		for _ = 1, s / 15 do
			for i = 1, 3 do heardOn(v, "Driver" .. i .. "-Realm", place) end
			v.w:advance(15)
		end
	end
	three(5, 60)
	eq(v.c.W.CHANNEL, v.C.Name(5), "on the name of the three")
	eq(works(v), true, "and in it")
	eq(inName(v, 3), true, "the name before is kept")
	three(5, 300)
	eq(inName(v, 3), true, "as long as she needs no seat for another")
	v.joins = {}
	three(3, 60)
	eq(v.c.W.CHANNEL, v.C.Name(3), "back with them")
	for _, n in ipairs(v.joins) do ok(n:lower() ~= v.C.Name(3):lower(), "without asking the game again") end
	T.clean(v.w)
end)

test("channel stuck 300: marks and messages that come back in the first five seconds after a /reload cost a driver no name", function()
	local v = stuck("driver", 0)
	T.goOnline(v.c)
	v.w:advance(150)
	local was, held = v.c.W.CHANNEL, {}
	eq(works(v), true, "the scene: on a name that works")
	for _, e in ipairs(v.c.player.channels) do held[e.name:lower()] = true end
	for i = 1, 6 do -- (every name takes nobody new)
		local name = v.C.Name(i)
		v.w:disableChannel(name, function() return not held[name:lower()] end)
	end
	local left, send = v.w.leaveChannel, v.w.sendAddon
	function v.w.leaveChannel(self, c, n, ...) held[n:lower()] = nil return left(self, c, n, ...) end
	reload(v)
	local t, back = v.w.time, 0
	function v.w.sendAddon(self, c, p, x, ct, tg)
		if ct == "CHANNEL" and self.time - t < 5 then back = back + 1 return 7 end
		return send(self, c, p, x, ct, tg)
	end
	local real = v.c.env.GetChannelList
	v.c.env.GetChannelList = function(...)
		local list = { real(...) }
		if v.w.time - t < 5 then for i = 3, #list, 3 do list[i] = true end end
		return unpack(list)
	end
	v.w:advance(60)
	ok(back > 0, "the scene: a message came back")
	eq(#v.joins, 0, "names joined")
	eq(#v.leaves, 0, "names left")
	eq(v.c.W.CHANNEL, was, "the same name")
	eq(works(v), true, "and in it")
	T.clean(v.w)
end)

-- Every name the player may try refuses them. (3.0.4) Up to 3.0.3 the window and one line in chat told them to log out: wrong, as they are still
-- found, and it cost a driver every channel held. Now nothing says so (tests/v304/no_red_box_test.lua has the rest).
local REFUSED = "The game won't let you into Wuber's channels. Log out to the character screen and back in."
local function said(c)
	local n = 0
	for _, l in ipairs(c.chatLines) do if tostring(l):find(REFUSED, 1, true) then n = n + 1 end end
	return n
end
local function shown(c)
	for _, s in ipairs(c:visibleTexts()) do if s:find(REFUSED, 1, true) then return true end end
	return false
end
for _, who in ipairs({ "driver", "rider" }) do
	test("channel stuck 300: a " .. who .. " refused by every name is not told to log out, in the window or in chat", function()
		local v = stuck(who, 12)
		if who == "driver" then T.goOnline(v.c) else v.c.W.UI.Toggle(true) end
		v.w:advance(240)
		eq(works(v), false, "the scene: in no name")
		eq(select(2, v.c.W.ChannelNote()), "refused", "the scene: Wuber knows why")
		eq(said(v.c), 0, "nothing in chat")
		if who == "driver" then
			local s = v.c.W.Driver.ReachState(v.w.time, v.c.W.Driver.ReachFacts())
			ok(s.level == "ok" or s.level == "check", "Can riders see you? " .. s.level)
			ok(not (s.todo or ""):find("Log out", 1, true), "nor there: " .. tostring(s.todo))
		else eq(shown(v.c), false, "nothing in the window") end
		v.w:advance(300)
		eq(said(v.c), 0, "still nothing")
		eq(shown(v.c), false, "in the window neither")
		T.clean(v.w)
	end)
	test("channel stuck 300: a " .. who .. " with a name that works is told nothing", function()
		local v = stuck(who, 5)
		if who == "driver" then T.goOnline(v.c) else v.c.W.UI.Toggle(true) end
		v.w:advance(240)
		eq(works(v), true, "the scene: on a name that works")
		eq(said(v.c), 0, "nothing in chat")
		eq(shown(v.c), false, "nothing in the window")
		T.clean(v.w)
	end)
end

test("channel stuck 300: logged out and in again, a driver gets into a name that has room now", function()
	local v = stuck("driver", 12)
	T.goOnline(v.c)
	v.w:advance(240)
	eq(works(v), false, "the scene: in no name")
	v.w:disableChannel(v.C.Name(2), function() return false end)
	v.w:advance(300)
	eq(works(v), false, "room again, but the list still holds the names that refused them")
	local saved = v.w:logout(v.c)
	v.c = v.w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", saved = saved })
	v.w:advance(40)
	if not v.c.W.Drive.IsOpen() then T.goOnline(v.c) end
	v.w:advance(120)
	eq(works(v), true, "on a name that works")
	T.clean(v.w)
end)