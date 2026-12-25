-- Gemini's code review of 2.6.5's channel power (13 Dec 2026), the channel items: each claim proven here with a test that
-- failed on the code it was read on, named after the player's case. The fake game's channel limit is Forever's 20.
-- Measured game facts these tests assume (13 Dec 2026): a kicked or banned client is told nothing, keeps the name listed
-- with its number, its sends are taken and arrive nowhere, and its leaves and joins do nothing for 31 s to 4.5 minutes
-- (the fake's kickFromChannel opts.stuck).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.BEA, T.CAL

local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end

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

local function ours(c)
	local n = 0
	for _, ch in ipairs(c.player.channels) do if chan(c).isName(ch.name) then n = n + 1 end end
	return n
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

-- Drivers settled on name 2 (the faction's first name dead in this world from the start).
local function onName2(w, drivers)
	w:disableChannel(chan(drivers[1]).Name(1))
	for _, d in ipairs(drivers) do T.goOnline(d) end
	return until_(w, 600, function()
		for _, d in ipairs(drivers) do
			if not (d.W.CHANNEL == chan(d).Name(2) and d.W.OnNetwork()) then return false end
		end
		return true
	end)
end

-- #1 (a release blocker; confirmed by the chat): with no voice, no saved name and no Helper a rider's plan was empty, so
-- blockJoin kept her out of every channel until a whispered driver named one (2.6.4 joined WuberNet after 6 s; 2.6.5 joins her faction's first name).
test("gemini 265 #1: a new rider with no Helper, no saved name and no driver heard joins the faction's first name at once", function()
	for seed = 1, 2 do
		local w = slotWorld(seed)
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 30)
		r.W.UI.Show("home")
		ok(until_(w, 20, function() return r.W.OnNetwork() and inList(r, chan(r).Name(1)) end) ~= nil,
			"seed " .. seed .. ": in the first name within 20 s of opening the window (" .. names(r) .. ")")
		eq(r.W.CHANNEL, chan(r).Name(1), "seed " .. seed .. ": the faction's first name is her place 1")
		T.clean(w)
	end
end)

test("gemini 265 #1: after that fallback the walk still works: her drivers on name 2 bring her there", function()
	local w = slotWorld(3)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	ok(onName2(w, { d }) ~= nil, "setup: the driver is on name 2 (the first name dead here)")
	knows(r, { d })
	r.W.UI.Show("home")
	local two = chan(r).Name(2)
	ok(until_(w, 180, function() return r.W.CHANNEL == two and r.W.OnNetwork() and inList(r, two) end) ~= nil,
		"the rider follows her driver to name 2 (" .. tostring(r.W.CHANNEL) .. ": " .. names(r) .. ")")
	ok(r.W.drivers[r.W.Key(ANITA)] ~= nil, "and lists her driver")
	T.clean(w)
end)

-- #4: kicked from LIVE and NEXT (both names stay listed for minutes): the control met no free slot of ours, latched the
-- one-slot control, re-tested NEXT and rested in an outage 5, 10, 20, 30 minutes on name 2, never trying name 4.
-- (LIVE the faction's first name, made by another player first, NEXT name 2) Her echo is checked on every send, so the
-- kick may be seen while both names are still listed (no free slot of ours for the control): she may be back on the
-- kicked name once the game lets her in again; what counts is a name of ours where her own message comes back after
-- the kick.
local function onFirstName(w, d)
	local first = T.rider(w, BOB)
	T.settle(w, 30)
	local C = chan(d)
	first.env.JoinTemporaryChannel(C.Name(1))
	w:advance(3)
	T.goOnline(d)
	return until_(w, 120, function() return d.W.CHANNEL == C.Name(1) and d.W.OnNetwork() and inList(d, C.Name(2)) end)
end

test("gemini 265 #4: a driver kicked from her two names gets back on a channel of ours within 15 minutes", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	local C = chan(d)
	ok(onFirstName(w, d) ~= nil, "setup: LIVE name 1 and NEXT name 2 (" .. names(d) .. ")")
	w:advance(30)
	local kickedAt = C.clock()
	w:kickFromChannel(C.Name(1), d, { stuck = 90 })
	w:kickFromChannel(C.Name(2), d, { stuck = 90 })
	local back = until_(w, 900, function()
		local at = type(d.W.CHANNEL) == "string" and tonumber(C.state().echoed[d.W.CHANNEL:lower()])
		return C.indexOf(d.W.CHANNEL) ~= nil and d.W.OnNetwork() and at ~= nil and at > kickedAt
	end)
	ok(back ~= nil, "her own message comes back on a name of ours after the kick (" .. tostring(d.W.CHANNEL) .. ": " .. names(d) .. "; "
		.. tostring(d.W.ChannelStatusLine and d.W.ChannelStatusLine()) .. ")")
	ok(ours(d) <= 3, "never more names of ours than the two kicked ones and the new one (" .. names(d) .. ")")
	T.clean(w)
end)

-- #5: three players whispering a D that names an empty place outvoted the rider's two honest drivers (any unasked
-- whispered D with field 27 was a voice).
test("gemini 265 #5: three strangers whispering a far place the rider never asked about do not pull her off her drivers", function()
	local w = slotWorld(1)
	local d1, d2 = T.driver(w, ANITA), T.driver(w, BEA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR)
	local trolls = { T.rider(w, BOB), T.rider(w, CAL), T.rider(w, "Trollmann") }
	T.settle(w, 30)
	ok(onName2(w, { d1, d2 }) ~= nil, "setup: both drivers on name 2")
	knows(r, { d1, d2 })
	r.W.UI.Show("home")
	local two = chan(r).Name(2)
	ok(until_(w, 180, function() return r.W.CHANNEL == two and inList(r, two) end) ~= nil, "setup: the rider is on name 2")
	-- a real D of a driver's, field 27 changed to 399, whispered by each stranger unasked
	local text
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.prefix == "WUBER" and (e.text or ""):sub(1, 2) == "D~" then text = e.text end
	end
	ok(text ~= nil, "setup: a D of the driver's to copy")
	local kind, _, f = r.W.Decode(text)
	eq(kind, "D", "setup: decoded")
	f[27] = "399"
	f[26] = ""
	local fake = r.W.Encode("D", unpack(f, 1, 27))
	for _, t in ipairs(trolls) do
		t.env.C_ChatInfo.SendAddonMessage("WUBER", fake, "WHISPER", TESTCHAR)
	end
	w:advance(5)
	local far = chan(r).Name(399)
	local moved = until_(w, 60, function() return r.W.CHANNEL ~= two or inList(r, far) end)
	ok(moved == nil, "she stays on her drivers' name 2 (" .. tostring(r.W.CHANNEL) .. ": " .. names(r) .. ")")
	T.clean(w)
end)

-- #7 (a): while the leaves of two locked names wait out a fight, the every-10-s check joined a third name of ours.
test("gemini 265 #7a: a driver whose two names are locked during a fight never holds three names of ours", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	local C = chan(d)
	ok(onFirstName(w, d) ~= nil, "setup: LIVE name 1 and NEXT name 2 (" .. names(d) .. ")")
	w:enterCombat(d)
	w:setChannelPassword(C.Name(1), "pw", "Stranger")
	w:advance(2)
	w:setChannelPassword(C.Name(2), "pw", "Stranger")
	local most = 0
	for _ = 1, 120 do
		w:advance(0.5)
		if ours(d) > most then most = ours(d) end
	end
	ok(most <= 2, "at most two names of ours in the fight (" .. most .. ": " .. names(d) .. ")")
	w:leaveCombat(d)
	ok(until_(w, 120, function() return d.W.OnNetwork() and (C.indexOf(d.W.CHANNEL) or 0) >= 3 end) ~= nil,
		"after the fight she is on name 3 or later (" .. tostring(d.W.CHANNEL) .. ": " .. names(d) .. ")")
	T.clean(w)
end)

-- #7 (b): only LIVE was moved past the game's channels: NEXT sat below LocalDefense once the city's channels came.
test("gemini 265 #7b: a driver who logs in outside a city: both names of ours end after the city's game channels", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA, { channels = 2 }) -- (General and Trade at login: in game Trade keeps /2 outside a city)
	T.settle(w, 30)
	T.goOnline(d)
	local C = chan(d)
	ok(until_(w, 120, function() return d.W.OnNetwork() and inList(d, C.Name(2)) end) ~= nil, "setup: LIVE and NEXT joined (" .. names(d) .. ")")
	w:gameChannelArrives(d, "LocalDefense", 3)
	w:gameChannelArrives(d, "LookingForGroup", 4)
	d:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(25)
	local lastGame, firstOurs = 0, 99
	for _, ch in ipairs(d.player.channels) do
		local l = ch.name:lower()
		if l == "general" or l == "trade" or l == "localdefense" or l == "lookingforgroup" then lastGame = math.max(lastGame, ch.index) end
		if C.isName(ch.name) then firstOurs = math.min(firstOurs, ch.index) end
	end
	ok(firstOurs > lastGame, "every name of ours after the game's channels (" .. names(d) .. ")")
	T.clean(w)
end)

-- #8 (a): a leave put off by a fight ran later with no second look, and left the name she was holding again.
test("gemini 265 #8a: a rider whose drivers come back to her name during a fight is not taken out of it afterwards", function()
	local w = slotWorld(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	local left = {}
	local realLeave = w.leaveChannel
	function w.leaveChannel(self, client, name)
		if client == r then left[#left + 1] = { name = tostring(name):lower(), at = self.time } end
		return realLeave(self, client, name)
	end
	local one = chan(r).Name(1)
	chan(r).state().heardLive = one
	r.W.UI.Show("home")
	ok(until_(w, 30, function() return inList(r, one) and r.W.OnNetwork() end) ~= nil, "setup: in the first name")
	w:enterCombat(r)
	chan(r).state().heardLive = chan(r).Name(3) -- (her drivers' place moved)
	w:advance(7)
	chan(r).state().heardLive = one -- (and came back, still in the fight)
	w:advance(7)
	local t0 = w.time
	w:leaveCombat(r)
	w:advance(3)
	local wrong = 0
	for _, e in ipairs(left) do if e.at >= t0 and e.name == one:lower() then wrong = wrong + 1 end end
	eq(wrong, 0, "the first name is not left after the fight (" .. names(r) .. ")")
	T.clean(w)
end)

-- #8 (b): a name the game keeps listed after a kick held W.CHANNEL, so a rider who moved stayed "on" the dead name.
test("gemini 265 #8b: a rider kicked from her name follows her drivers' new name although the old one stays listed", function()
	local w = slotWorld(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	local one = chan(r).Name(1)
	chan(r).state().heardLive = one
	r.W.UI.Show("home")
	ok(until_(w, 30, function() return inList(r, one) and r.W.OnNetwork() end) ~= nil, "setup: in the first name")
	w:kickFromChannel(one, r, { stuck = 270 })
	local three = chan(r).Name(3)
	chan(r).state().heardLive = three
	ok(until_(w, 60, function() return r.W.CHANNEL == three and r.W.OnNetwork() end) ~= nil,
		"her channel is name 3 within a minute (" .. tostring(r.W.CHANNEL) .. ": " .. names(r) .. ")")
	T.clean(w)
end)

-- #9 (a): a changed D dropped by the channel budget was resent as an unchanged "still here" (its signature was already
-- taken), so the governor held it as a heartbeat.
test("gemini 265 #9a: a driver's price change dropped by a hold goes again as a change, not as a still-here", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	ok(onName2(w, { d }) ~= nil, "setup: the driver is on name 2")
	w:advance(30)
	local B = d.W.Mod("Net.Beacons")
	local real, calls = B.scaleHold, {}
	B.scaleHold = function(changed, first)
		calls[#calls + 1] = { at = w.time, changed = changed, first = first }
		return real(changed, first)
	end
	chan(d).throttled() -- (the game throttled one: every channel send held 60 s)
	local t0 = w.time
	d.W.Char().price = 77000
	w:advance(10)
	ok(chan(d).dirty == true, "setup: her changed D was dropped (dirty)")
	w:advance(70)
	local after
	for _, c in ipairs(calls) do if c.at >= t0 + 60 and not after then after = c end end
	ok(after ~= nil, "her D is looked at again once the hold ends")
	local seen = {}
	for _, c in ipairs(calls) do seen[#seen + 1] = string.format("%.0f:%s", c.at - t0, tostring(c.changed)) end
	eq(after and after.changed, true, "and it counts as a change (" .. table.concat(seen, " ") .. "; dirty="
		.. tostring(chan(d).dirty) .. ")")
	B.scaleHold = real
	T.clean(w)
end)

-- #9 (b): Net.Channels' leaves did not tell Net.ChannelSlots, so rows heard on a name it left lived 660 s, not 150 s.
test("gemini 265 #9b: names her channels left when the world paused: the rows heard there end 150 s after the leave", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	ok(onName2(w, { d }) ~= nil, "setup: the driver is on name 2")
	local C = chan(d)
	C.state().pausedUntil = C.clock() + 3600
	d.W.CheckChannel(false)
	w:advance(2)
	ok(not inList(d, C.Name(2)), "setup: name 2 left (" .. names(d) .. ")")
	ok(slots(d).leftAt(C.Name(2)) ~= nil, "the slots know when name 2 was left (the row life after leaving)")
	T.clean(w)
end)

-- #10 (c): field 27 named her place before her own message ever came back there (the table header already waited).
test("gemini 265 #10c: a driver whose own message has not come back on her name names no place in her D", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	w.echoDelay = function(c) if c == d then return math.huge end end
	T.goOnline(d)
	ok(until_(w, 30, function() return d.W.OnNetwork() end) ~= nil, "setup: joined")
	w:advance(1)
	eq(slots(d).place(), nil, "no place named while her own message never came back")
	eq(d.W.ChannelPlaceFlag(), "0", "and the table header says none either")
	T.clean(w)
end)

-- #11 (b): owning any channel shown in the channel pane (IsDisplayChannelOwner) made a stranger's password on the first name
-- "hers to clear", so she stayed in a passworded name.
test("gemini 265 #11b: a driver who owns another channel still steps off the first name when a stranger puts a password on it", function()
	local w = slotWorld(1)
	local first = T.rider(w, BOB)
	local d = T.driver(w, ANITA)
	local one = chan(d).Name(1)
	T.settle(w, 30)
	first.env.JoinTemporaryChannel(one)
	w:advance(2)
	w:setChannelOwner(one, first)
	w:setChannelOwner("MyGuildChat", d) -- (she owns a channel of her own)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.OnNetwork() and d.W.CHANNEL == one end) ~= nil, "setup: the driver is on the first name")
	w:setChannelPassword(one, "pw", "Stranger")
	ok(until_(w, 15, function() return chan(d).skipped(one) end) ~= nil, "the password is a lock: the first name is skipped")
	T.clean(w)
end)

-- (2.9.20, a new rule of the maintainer, 25 Dec 2026: a 2.6.4 client's question opens no bridge any more, so WuberNet is in a
-- driver's list only from before the update. Also when she owns it and a stranger sets a password there: she is out of it and
-- holds NEXT, and it is never asked for again)
test("gemini 265 #11b: a driver who owns a WuberNet left from before is out of it, also after a stranger's password, and holds NEXT", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	local old = w:addClient(BOB, { spot = "Orgrimmar", class = "MAGE", channelCycle = false, channelSlots = false, version = "2.6.4" })
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.OnNetwork() end) ~= nil, "setup: the driver is on a channel")
	old.W.Mod("Net.Transport").whisperKind(ANITA, "Q", unpack(old.W.Mod("Net.Beacons").qArgs()))
	w:advance(60)
	ok(not inList(d, "WuberNet"), "a 2.6.4 client's question brings no WuberNet (" .. names(d) .. ")")
	w:joinChannel(d, "WuberNet")
	w:advance(1)
	ok(inList(d, "WuberNet"), "setup: WuberNet left in her list from before (" .. names(d) .. ")")
	w:setChannelOwner("WuberNet", d)
	w:setChannelPassword("WuberNet", "pw", "Stranger")
	ok(until_(w, 30, function() return not inList(d, "WuberNet") and inList(d, chan(d).Name(2)) end) ~= nil,
		"off WuberNet, NEXT held (" .. names(d) .. ")")
	w:advance(120)
	ok(not inList(d, "WuberNet") and inList(d, chan(d).Name(2)), "and it stays so (" .. names(d) .. ")")
	T.clean(w)
end)

-- #12 (channel parts): event strings the client may keep secret were matched raw (a secret string's type is "string"
-- in the game: only issecretvalue tells), and the password dialog was hidden in a fight.
test("gemini 265 #12: secret strings in channel events raise no error in the channel files", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 60, function() return d.W.OnNetwork() end) ~= nil, "setup: on a channel")
	local S = T.H.SECRET
	local realType = d.env.type or type
	d.env.type = function(v) if rawequal(v, S) then return "string" end return realType(v) end
	local before = #w.errors
	d:fire("CHAT_MSG_SYSTEM", S)
	d:fire("CHANNEL_PASSWORD_REQUEST", S)
	local D = "D~" .. tostring(d.W.PROTO)
	d:fire("CHAT_MSG_ADDON", "WUBER", D, "CHANNEL", ANITA, "", 0, 5, S, 0) -- (her own echo)
	d:fire("CHAT_MSG_ADDON", "WUBER", D, "CHANNEL", BEA, "", 0, 5, S, 0)
	w:advance(1)
	d.env.type = realType
	local bad = {}
	for i = before + 1, #w.errors do
		local e = w.errors[i]
		if e:find("Net/Channels.lua", 1, true) or e:find("Net/Slots.lua", 1, true) or e:find("Net/Inbox.lua", 1, true)
			or e:find("Net/ChannelSlots.lua", 1, true) then
			bad[#bad + 1] = e:sub(1, 300)
		end
	end
	eq(#bad, 0, "no error in the channel files: " .. table.concat(bad, " | "))
	-- (other modules' handling of these secrets is not this test's business)
	for i = #w.errors, before + 1, -1 do table.remove(w.errors, i) end
	T.clean(w)
end)

test("gemini 265 #12: the password dialog of a name of ours is not touched in a fight, and is closed after it", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	local hides = {}
	local real = d.env.StaticPopup_Hide
	d.env.StaticPopup_Hide = function(which, data)
		hides[#hides + 1] = { combat = d.player.combat == true, which = which }
		if real then return real(which, data) end
	end
	w:enterCombat(d)
	d:fire("CHANNEL_PASSWORD_REQUEST", chan(d).Name(2))
	w:advance(3)
	local inFight = 0
	for _, h in ipairs(hides) do if h.combat then inFight = inFight + 1 end end
	eq(inFight, 0, "no StaticPopup_Hide in the fight")
	w:leaveCombat(d)
	w:advance(3)
	ok(#hides > 0, "the dialog is closed once the fight is over")
	T.clean(w)
end)

-- (the second PC's review of #847) #5's "solicited only" is about WHISPERED D: a D over the Wuber community names its
-- place as before, also from a driver this client never asked.
test("gemini 265 #5: a D heard over the Wuber community still names its place without a question of ours", function()
	local w = slotWorld(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	local SL, B = slots(r), r.W.Mod("Net.Beacons")
	local real, got = SL.noteNamed, {}
	SL.noteNamed = function(key, i) got[#got + 1] = key .. "=" .. tostring(i) end
	local f = {}
	f[27] = "3"
	B.scaleHeard({ key = "Commdriver-Realm", heard = 100, viaComm = true }, f, "CHANNEL")
	B.scaleHeard({ key = "Stranger-Realm", heard = 100 }, f, "WHISPER")
	SL.noteNamed = real
	eq(table.concat(got, " "), "Commdriver-Realm=3", "the community D names place 3, the unasked whisper nothing")
	T.clean(w)
end)

-- (the second PC's review of #847) #9a again: the dropped change waits out an outage longer than the "still here" time.
test("gemini 265 #9a: a dropped change that waits past the next still-here time still goes as a change", function()
	local w = slotWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	ok(onName2(w, { d }) ~= nil, "setup: the driver is on name 2")
	w:advance(30)
	local B = d.W.Mod("Net.Beacons")
	local real, calls = B.scaleHold, {}
	B.scaleHold = function(changed, first)
		calls[#calls + 1] = { at = w.time, changed = changed }
		return real(changed, first)
	end
	chan(d).throttled()
	d.W.Char().price = 77000
	w:advance(10)
	ok(chan(d).dirty == true, "setup: her changed D was dropped (dirty)")
	local onNetwork = d.W.OnNetwork
	d.W.OnNetwork = function() return false end -- (an outage's rest, longer than K.EVERY and its jitter)
	w:advance(400)
	local back = w.time
	d.W.OnNetwork = onNetwork
	w:advance(20)
	local after
	for _, c in ipairs(calls) do if c.at >= back and not after then after = c end end
	ok(after ~= nil, "her D is looked at again once she is back")
	eq(after and after.changed, true, "and it counts as a change")
	B.scaleHold = real
	T.clean(w)
end)
