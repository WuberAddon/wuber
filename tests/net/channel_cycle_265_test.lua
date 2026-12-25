-- The hidden channel's name walk (2.6.5, Net.Channels), judged against the network spec of 13 Dec 2026 (v4): rules B2, B4,
-- B5, B8, B9, B14, B15 and A12 (the walk, the budget and the tests' own allowance, the driver's test of her name, the
-- skip set, dead only on the game's refusal at the last look, the 24 h pause, the outbox). Tests named "v2" or "v3" are
-- that version's lists; with one free slot the control comes after the tests. A name is dead only while CHK.DEAD_ON is
-- set (v4: off until the in-game check), so the tests of dead names, strikes and the pause switch it on. Every
-- (region and realm type, faction) is its own world with its own walk; each walk starts with the faction's own first
-- name (faction first; WuberNet is no place of the walk), the names computed the same way by every client. Only an open driver tests her name and writes anything down; a rider
-- never writes a dead name, a strike or a pause. Each test builds its own world.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.BEA

local DIES = 400 -- s a disabled name may take to be given up (the sign, the tests at 20, 40 and 80 s, the control, the rejoin)
local EU, US = "CAMWOW EU5 Realm 5 PvE", "CAMWOW US3 Realm 3 PvP"

local askers = {}
local function cycWorld(seed)
	askers = {}
	local w = T.newWorld({ seed = seed })
	w.channelCycle = true
	return w
end

local function chan(c) return c.W.Mod("Net.Channels") end

-- Riders who are looking: they ask (W.Ping) every 30 s while until_ runs.
local function looking(...) askers = { ... } end

-- Steps the world until fn() is true or limit seconds pass; returns the seconds it took (nil: never).
local function until_(w, limit, fn)
	local start, asked = w.time, -1e9
	while w.time - start <= limit do
		if fn() then return w.time - start end
		if w.time - asked >= 30 then
			asked = w.time
			for _, r in ipairs(askers) do if r.alive and r.W.Ping then r.W.Ping() end end
		end
		w:advance(0.5)
	end
	return nil
end
local function never() return false end

-- Joins of client c, by lower-case name, with their times.
local function watchJoins(w, c)
	local log = {}
	local realJoin = w.joinChannel
	function w.joinChannel(self, client, cname)
		if client == c and type(cname) == "string" then
			local k = cname:lower()
			log[k] = log[k] or {}
			log[k][#log[k] + 1] = self.time
		end
		return realJoin(self, client, cname)
	end
	return log
end

local function joinsAfter(log, name, t)
	local n = 0
	for _, at in ipairs(log[name:lower()] or {}) do if at > t then n = n + 1 end end
	return n
end

local function inList(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() then return true end
	end
	return false
end

local function hears(r, d) return r.W.drivers[r.W.Key(d.player.name)] ~= nil end
local function on(c, i) return c.W.CHANNEL == chan(c).Name(i) and c.W.OnNetwork() end
local function deadCount(c) return #chan(c).status().dead end

-- One line of a client's channel state, for a failing assertion's message.
local function why(c)
	local st = chan(c).status()
	return (" [speaking %s live %s signs %d doubts %d inDoubt %d tests %d sends %d unsent %d passed %d failed %d outages %d locks %d dead %s skipped %d joined %d]"):format(
		tostring(st.speaking), tostring(st.live), st.signs, st.doubts, st.inDoubt, st.tests, st.testSends, st.testsUnsent,
		st.controlsPassed, st.controlsFailed, st.outages, st.locks, table.concat(st.dead, ","), st.skippedNow,
		(function() local n = 0 for _, ch in ipairs(c.player.channels) do if chan(c).isName(ch.name) then n = n + 1 end end return n end)())
end

-- Wuber names client c is in now.
local function ourJoined(c)
	local n = 0
	for _, ch in ipairs(c.player.channels) do if chan(c).isName(ch.name) then n = n + 1 end end
	return n
end

-- Her channel messages the game took, from time t on: { { kind, at, text, channel } }.
local function chanSent(w, who, t)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == who and e.chatType == "CHANNEL" and e.at >= (t or 0) and (e.result == nil or e.result == 0) then
			out[#out + 1] = { kind = (e.text or ""):match("^([^~]*)"), at = e.at, text = e.text or "", channel = e.channel }
		end
	end
	return out
end

-- The most channel messages in any rolling minute of a list of times.
local function worstMinute(times)
	local worst = 0
	for i = 1, #times do
		local n = 0
		for j = i, #times do if times[j] - times[i] < 60 then n = n + 1 end end
		if n > worst then worst = n end
	end
	return worst
end

-- (B8 v4) The tests of dead names, strikes and the pause: CHK.DEAD_ON for these clients. Returns the first.
local function deadOn(...)
	for _, c in ipairs({ ... }) do chan(c).CHK.DEAD_ON = true end
	return ...
end

-- An open driver who has heard her own message on her name (it is alive for her).
local function openDriver(w, name, opts)
	local d = T.driver(w, name, opts)
	T.settle(w, 40)
	T.goOnline(d)
	return d
end

test("channel cycle 265 walk: every client of a faction computes the same names; the faction's own name first; WuberNet is no place; the factions share no name", function()
	for seed = 1, 2 do
		local w = cycWorld(seed)
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 10)
		local r2 = T.rider(w, BOB) -- (a later login)
		T.settle(w, 15)
		T.goOnline(d)
		local names = chan(d).Names()
		ok(#names >= 6, "seed " .. seed .. ": a list of names (" .. #names .. ")")
		eq(names[1], "WuberRideH", "seed " .. seed .. ": the faction's own name first")
		eq(chan(d).indexOf("WuberNet"), nil, "seed " .. seed .. ": WuberNet is no place of the walk")
		ok(chan(d).isName("WuberNet"), "seed " .. seed .. ": but WuberNet is still a name of ours")
		for _, c in ipairs({ r, r2 }) do
			eq(table.concat(chan(c).Names(), ","), table.concat(names, ","), "seed " .. seed .. ": the same list on every client")
		end
		for _, c in ipairs({ d, r, r2 }) do
			eq(c.W.CHANNEL, names[1], "seed " .. seed .. ": " .. c.player.name .. " is on the first name")
			eq(c.W.OnNetwork(), true, "seed " .. seed .. ": " .. c.player.name .. " joined it")
		end
		ok(until_(w, 90, function() return hears(r, d) and hears(r2, d) end) ~= nil, "seed " .. seed .. ": both riders hear the driver there")
		T.clean(w)
	end
	local w = cycWorld(1)
	local c = T.rider(w, TESTCHAR)
	local horde, shared = {}, {}
	for i = 1, 10000 do horde[chan(c).Name(i, "H"):lower()] = true end
	for i = 1, 10000 do
		local a = chan(c).Name(i, "A")
		if horde[a:lower()] then shared[#shared + 1] = a end
		if i < 50 then ok(chan(c).isName(a) and chan(c).isName(chan(c).Name(i, "H")), "ours: " .. a) end
	end
	eq(#shared, 0, "no name shared by the factions (" .. table.concat(shared, ",", 1, math.min(#shared, 5)) .. ")")
	ok(not chan(c).isName("General") and not chan(c).isName("WuberNetTest"), "names that are not ours")
	T.clean(w)
end)

test("channel cycle 265 B8 v3: LIVE refused by the game after her echo: speaking on NEXT within 10 s of the sign, never out of LIVE during the tests; dead at the last look about 150 s later, one strike; the rider writes nothing", function()
	for seed = 1, 3 do
		local w = cycWorld(seed)
		local r = T.rider(w, TESTCHAR)
		local d = deadOn(openDriver(w, ANITA))
		ok(until_(w, 90, function() return hears(r, d) end) ~= nil, "seed " .. seed .. ": heard on the first name")
		local first = d.W.CHANNEL
		looking(r)
		local t0 = w.time
		w:disableChannel(first)
		local outOfLive, signAt, onNext
		local took = until_(w, DIES, function()
			if not signAt and chan(d).status().doubts >= 1 then signAt = w.time end
			if signAt and not onNext and on(d, 2) then onNext = w.time - signAt end
			if signAt and not outOfLive and not inList(d, first) then outOfLive = w.time - signAt end
			return on(d, 2) and deadCount(d) == 1
		end)
		ok(took ~= nil, "seed " .. seed .. ": the driver speaks on the second name and the first is dead (" .. tostring(took) .. " s)")
		ok(onNext ~= nil and onNext <= 10, "seed " .. seed .. ": speaking on NEXT within 10 s of the sign (" .. tostring(onNext) .. " s)")
		ok(outOfLive ~= nil and outOfLive >= 140, "seed " .. seed .. ": still in LIVE until the last look (left " .. tostring(outOfLive) .. " s after the sign)")
		local after = signAt and took and (t0 + took - signAt)
		ok(after ~= nil and after <= 200, "seed " .. seed .. ": dead about 150 s after the first sign (" .. tostring(after) .. " s)")
		ok(chan(d).status().tests >= 4, "seed " .. seed .. ": the control and three tests in place (" .. chan(d).status().tests .. ")")
		ok(chan(d).status().controlsPassed >= 1, "seed " .. seed .. ": the control passed")
		ok(chan(d).status().looksRefused >= 1, "seed " .. seed .. ": the last look's join was refused")
		ok(not inList(d, first), "seed " .. seed .. ": the dead name was left")
		eq(chan(d).status().kills24, 1, "seed " .. seed .. ": one strike (the name was alive for her)")
		local at = chan(d).state().dead[first:lower()]
		ok(type(at) == "number" and math.abs(at - d.env.GetServerTime()) <= DIES, "seed " .. seed .. ": its saved value is the server time of its death (" .. tostring(at) .. ")")
		eq(deadCount(r), 0, "seed " .. seed .. ": the rider wrote no dead name")
		eq(chan(r).status().kills24, 0, "seed " .. seed .. ": and no strike")
		ok(not d.W.net.warned and not r.W.net.warned, "seed " .. seed .. ": no line in chat")
		T.clean(w)
	end
end)

test("channel cycle 265 B8 v3: a refusal that passes is no death; none counts within 30 s of a loading screen; a ban is a lock (skipped, not killed)", function()
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
	w:advance(20)
	local first = d.W.CHANNEL
	w:disableChannel(first)
	w:advance(25) -- (a hiccup: the game takes the name back)
	w.disabledChannels[first:lower()] = nil
	for _, ch in ipairs(d.player.channels) do if ch.name:lower() == first:lower() then ch.deaf = nil end end
	w:advance(600)
	eq(d.W.CHANNEL, first, "still on the first name")
	eq(d.W.OnNetwork(), true, "in it")
	eq(chan(d).status().kills24, 0, "no strike")
	eq(deadCount(d), 0, "nothing dead")
	d:fire("PLAYER_ENTERING_WORLD", false, true)
	w:advance(10)
	eq(chan(d).sign(first, "refused"), false, "a refusal 10 s after a loading screen does not count")
	w:advance(25)
	eq(chan(d).sign(first, "banned"), true, "a ban is a lock")
	ok(until_(w, 60, function() return on(d, 2) end) ~= nil, "the locked name is skipped: on the second name")
	eq(chan(d).skipped(first), true, "skipped (for 30 minutes, in memory)")
	eq(chan(d).status().kills24, 0, "no strike")
	eq(deadCount(d), 0, "nothing dead")
	eq(chan(d).status().locks, 1, "one lock counted")
	local saved = w:logout(d)
	local d2 = openDriver(w, ANITA, { saved = saved })
	eq(d2.W.CHANNEL, first, "nothing was saved: a new login is on the first name again")
	T.clean(w)
end)

test("channel cycle 265 B8 v2: echoes 8 s late for 3 minutes kill nothing; a 3-minute outage: no dead name, no strike, the same LIVE afterwards", function()
	for seed = 1, 3 do
		local w = cycWorld(seed)
		local d = openDriver(w, ANITA)
		local first = d.W.CHANNEL
		-- late echoes: 8 s for three minutes
		w.echoDelay = function(c) return c == d and 8 or nil end
		w:advance(180)
		w.echoDelay = nil
		w:advance(420)
		eq(d.W.CHANNEL, first, "seed " .. seed .. ": late echoes: still on the first name")
		eq(chan(d).status().signs, 0, "seed " .. seed .. ": late echoes: no sign")
		eq(deadCount(d), 0, "seed " .. seed .. ": late echoes: nothing dead")
		-- an outage: none of her messages comes back anywhere for 3 minutes
		w.echoDelay = function(c) return c == d and math.huge or nil end
		w:advance(180)
		w.echoDelay = nil
		w:advance(1500)
		eq(d.W.CHANNEL, first, "seed " .. seed .. ": after the outage she speaks on the same LIVE")
		eq(d.W.OnNetwork(), true, "seed " .. seed .. ": and is in it")
		eq(deadCount(d), 0, "seed " .. seed .. ": no dead name")
		eq(chan(d).status().kills24, 0, "seed " .. seed .. ": no strike")
		ok(chan(d).status().doubts >= 1, "seed " .. seed .. ": the silence was noticed (" .. chan(d).status().doubts .. " doubts)")
		T.clean(w)
	end
end)

test("channel cycle 265 B14 v2: three outages in an hour pause nothing: every Wuber name silent for her, again and again", function()
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
	local first = d.W.CHANNEL
	w.echoDelay = function(c) return c == d and math.huge or nil end
	w:advance(3600)
	local st = chan(d).status()
	ok(st.outages >= 3, "three outages or more in the hour (" .. st.outages .. ")")
	eq(deadCount(d), 0, "no dead name")
	eq(st.kills24, 0, "no strike")
	eq(st.paused, false, "no pause")
	w.echoDelay = nil
	w:advance(2400)
	eq(d.W.CHANNEL, first, "the silence over: the same LIVE")
	eq(d.W.OnNetwork(), true, "in it")
	eq(deadCount(d) + chan(d).status().kills24, 0, "still nothing dead or counted")
	T.clean(w)
end)

test("channel cycle 265 B8: another channel's 'not permitted' line changes nothing", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	local first = d.W.CHANNEL
	for _ = 1, 4 do
		d:fire("CHAT_MSG_SYSTEM", "That operation is not permitted in this channel.", "", "", "", "", "", 0, 0, "", 0, 0, "")
		w:advance(45)
	end
	w:advance(300)
	eq(d.W.CHANNEL, first, "still on the first name")
	eq(d.W.OnNetwork(), true, "in it")
	eq(chan(d).status().signs, 0, "no sign")
	eq(deadCount(d), 0, "nothing dead")
	T.clean(w)
end)

-- (failing first: a throttled channel message was tried again up to ten times at the head of the queue)
test("channel cycle 265 B5 B8: a throttled channel message is dropped at once, never holds a whisper and is no dead sign", function()
	local w = cycWorld(1)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 20)
	local realSend = w.sendAddon
	local throttled = 0
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if client == d and chatType == "CHANNEL" then
			throttled = throttled + 1
			self.addonLog[#self.addonLog + 1] = { from = d.player.name, prefix = prefix, text = text, chatType = chatType,
				target = target, at = self.time, result = 8 }
			return 8
		end
		return realSend(self, client, prefix, text, chatType, target)
	end
	T.goOnline(d)
	w:advance(5)
	local sentAt = w.time
	d.W.SendTo(TESTCHAR, "K", "1", "1")
	local went = until_(w, 20, function()
		for _, e in ipairs(w.addonLog) do
			if e.from == ANITA and e.chatType == "WHISPER" and e.at >= sentAt and (e.text or ""):match("^K") then return true end
		end
		return false
	end)
	ok(went ~= nil and went <= 3, "the whisper left within 3 s while the channel was throttled (" .. tostring(went) .. ")")
	ok(throttled >= 1, "the channel was tried")
	local tries = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "CHANNEL" and e.result == 8 then tries[e.text] = (tries[e.text] or 0) + 1 end
	end
	for text, n in pairs(tries) do ok(n <= 1, "a throttled message is not tried again (" .. n .. "x " .. text:sub(1, 20) .. ")") end
	ok(chan(d).status().throttled >= 1, "the throttle was counted (the channel holds its sends)")
	w:advance(300)
	eq(chan(d).status().signs, 0, "no echo from a dropped message is no sign")
	eq(deadCount(d), 0, "nothing dead")
	w.sendAddon = realSend
	T.clean(w)
end)

test("channel cycle 265 B5: at most 6 D a minute on the channel whatever the driver does; her X always goes", function()
	local w = cycWorld(4)
	local d = T.driver(w, ANITA)
	T.rider(w, TESTCHAR)
	T.settle(w, 20)
	T.goOnline(d)
	for _ = 1, 40 do -- (open and closed every 3 s for 2 minutes: each change wants a message at once)
		d.W.Driver.SetOnline(false)
		w:advance(1.5)
		d.W.Driver.SetOnline(true)
		w:advance(1.5)
	end
	for _ = 1, 6 do chan(d).mayTransmit("D") end -- (the minute's budget spent just before she closes)
	local closedAt = w.time
	d.W.Driver.SetOnline(false)
	w:advance(5)
	local times, lastX = {}, nil
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "CHANNEL" and (e.result == nil or e.result == 0) then
			local kind = (e.text or ""):match("^([^~]*)")
			if kind == "D" then times[#times + 1] = e.at end
			if kind == "X" and e.at >= closedAt then lastX = e.at end
		end
	end
	local worst = 0
	for i = 1, #times do
		local n = 0
		for j = i, #times do if times[j] - times[i] < 60 then n = n + 1 end end
		if n > worst then worst = n end
	end
	ok(worst <= 6, "at most 6 D in any rolling minute (" .. worst .. ")")
	ok(#times >= 3, "the channel was still used (" .. #times .. ")")
	ok(chan(d).status().capped >= 1, "the extra ones were dropped by the budget")
	ok(lastX ~= nil and lastX - closedAt <= 2, "her closing X went at once although the minute's budget was spent (" .. tostring(lastX and lastX - closedAt) .. ")")
	T.clean(w)
end)

test("channel cycle 265 B8 v3 B2: 18 joined: no join is tried and nothing is marked; a join the game takes nowhere marks nothing dead", function()
	-- 18 channels of the player's own: Wuber is at its limit (counted): no join of ours is even tried
	local w = cycWorld(2)
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	for _, ch in ipairs(d.player.channels) do if chan(d).isName(ch.name) then w:leaveChannel(d, ch.name) end end
	local used = {}
	for _, ch in ipairs(d.player.channels) do used[ch.index] = true end
	local i = 1
	while #d.player.channels < 18 do
		while used[i] do i = i + 1 end
		used[i] = true
		table.insert(d.player.channels, { index = i, name = "Own" .. i })
	end
	local dj = watchJoins(w, d)
	local t0 = w.time
	T.goOnline(d)
	w:advance(600)
	local n = 0
	for _, list in pairs(dj) do n = n + #list end
	eq(n, 0, "no join tried with 18 joined")
	eq(deadCount(d), 0, "no name marked dead")
	eq(chan(d).status().skippedNow, 0, "no name skipped")
	eq(chan(d).status().signs, 0, "no sign")
	eq(chan(d).status().kills24, 0, "no strike")
	ok(w.time > t0, "time passed")
	T.clean(w)
	-- the game takes none of this character's joins and says nothing (a limit lower than counted): signs, controls that
	-- fail, outages at worst; nothing dead, nothing saved
	local w1 = cycWorld(2)
	local d1 = T.driver(w1, ANITA)
	local realJoin = w1.joinChannel
	function w1.joinChannel(self, client, cname)
		if client == d1 then return end
		return realJoin(self, client, cname)
	end
	T.settle(w1, 40)
	T.goOnline(d1)
	w1:advance(1200)
	eq(deadCount(d1), 0, "no join takes: no name marked dead")
	eq(chan(d1).status().kills24, 0, "no strike")
	eq(chan(d1).status().paused, false, "no pause")
	ok(not d1.W.net.warned, "nothing said in chat")
	w1.joinChannel = realJoin
	T.clean(w1)
	-- the game's own limit line (its format string, any language): N - 2 from then on
	local w2 = cycWorld(2)
	local c = T.driver(w2, ANITA)
	c.env.ERR_TOO_MANY_CHAT_CHANNELS = "You can only be in %d chat channels at a time."
	T.settle(w2, 20)
	eq(chan(c).limit(), 18, "18 joined channels at most before the line")
	c:fire("CHAT_MSG_SYSTEM", "You can only be in 10 chat channels at a time.", "", "", "", "", "", 0, 0, "", 0, 0, "")
	eq(chan(c).limit(), 8, "with the line for 10: never past 8")
	T.clean(w2)
end)

test("channel cycle 265 B9: dead is for good per world: never joined again, in the session or after a new login; only an open driver kills", function()
	local w = cycWorld(2)
	local r = T.rider(w, TESTCHAR)
	local d = deadOn(openDriver(w, ANITA))
	local dj = watchJoins(w, d)
	local first = d.W.CHANNEL
	w:disableChannel(first)
	ok(until_(w, DIES, function() return on(d, 2) and deadCount(d) == 1 end) ~= nil, "moved on, the first name dead")
	local killedAt = w.time
	w:advance(3 * 3600)
	eq(joinsAfter(dj, first, killedAt), 0, "the dead name was not joined again in three hours")
	local saved = w:logout(d)
	local d2 = T.driver(w, ANITA, { saved = saved })
	local dj2 = watchJoins(w, d2)
	T.settle(w, 30)
	eq(#(dj2[first:lower()] or {}), 0, "after a new login the dead name is not joined")
	eq(d2.W.CHANNEL, chan(d2).Name(2), "the new login goes straight to the living name")
	eq(d2.W.OnNetwork(), true, "and is in it")
	d2.W.Driver.SetOnline(false, nil, true) -- (the saved shift may have opened her again at login)
	w:advance(3)
	eq(chan(d2).kill(chan(d2).Name(2), "test"), false, "a driver who is not open kills nothing")
	T.goOnline(d2)
	ok(chan(d2).kill(chan(d2).Name(2), "test") == true, "an open driver's kill of her name")
	eq(chan(d2).kill(chan(d2).Name(2), "test"), false, "the same name cannot die twice")
	eq(chan(d2).kill("General", "test"), false, "a name that is not ours is never touched")
	eq(chan(r).kill(chan(r).Name(3), "test"), false, "a rider kills nothing")
	eq(chan(r).sign(chan(r).Name(1), "refused"), false, "a rider gives no sign")
	T.clean(w)
end)

test("channel cycle 265 B4 B9: three worlds at once: EU-PvE Horde dead on arrival (no strike), EU-PvE Alliance alive, US-PvP Horde alive then dies (one strike)", function()
	local w = cycWorld(2)
	local hEU = T.driver(w, ANITA, { realm = EU })
	local aEU = T.driver(w, BOB, { realm = EU, faction = "Alliance" })
	local hUS = T.driver(w, BEA, { realm = US })
	local first = chan(hEU).Name(1) -- (the Horde's first name)
	w:disableChannel(first, function(c)
		return (c.player.faction or "Horde") == "Horde" and c.realm == EU
	end)
	deadOn(hEU, aEU, hUS)
	T.settle(w, 40)
	local firstUse = w.time
	T.goOnline(hEU)
	local speaking = until_(w, 30, function() return on(hEU, 2) end)
	ok(speaking ~= nil and w.time - firstUse <= 15, "EU-PvE Horde, dead on arrival: speaking on name 2 within 15 s of first use ("
		.. tostring(speaking and (w.time - firstUse)) .. " s)")
	for _, c in ipairs({ aEU, hUS }) do T.goOnline(c) end
	ok(chan(hEU).world() ~= chan(aEU).world() and chan(hEU).world() ~= chan(hUS).world() and chan(aEU).world() ~= chan(hUS).world(),
		"three worlds (" .. chan(hEU).world() .. ", " .. chan(aEU).world() .. ", " .. chan(hUS).world() .. ")")
	ok(until_(w, DIES, function() return on(hEU, 2) end) ~= nil, "EU-PvE Horde: LIVE = its second name")
	ok(chan(hEU).Name(2):find("H") ~= nil, "a Horde name (" .. chan(hEU).Name(2) .. ")")
	eq(chan(hEU).status().kills24, 0, "EU-PvE Horde: its first name was never alive for it: no strike")
	ok(until_(w, DIES, function() return deadCount(hEU) == 1 end) ~= nil, "EU-PvE Horde: its first name dead by its own test, tested beside name 2")
	eq(hEU.W.CHANNEL, chan(hEU).Name(2), "EU-PvE Horde: still speaking on name 2")
	w:advance(300)
	eq(aEU.W.CHANNEL, chan(aEU).Name(1), "EU-PvE Alliance stays on its live first name")
	eq(hUS.W.CHANNEL, first, "US-PvP Horde on its live first name")
	eq(aEU.W.OnNetwork() and hUS.W.OnNetwork(), true, "both in it")
	w.disabledChannels[first:lower()] = function(c)
		return (c.player.faction or "Horde") == "Horde"
	end
	for _, ch in ipairs(hUS.player.channels) do if ch.name:lower() == first:lower() then ch.deaf = true end end
	ok(until_(w, DIES, function() return on(hUS, 2) and deadCount(hUS) == 1 end) ~= nil, "US-PvP Horde: its first name died, LIVE = name 2")
	eq(chan(hUS).status().kills24, 1, "US-PvP Horde: one strike (it was alive)")
	eq(aEU.W.CHANNEL, chan(aEU).Name(1), "EU-PvE Alliance untouched")
	eq(chan(aEU).status().kills24 + deadCount(aEU), 0, "nothing dead or counted in the Alliance world")
	T.clean(w)
end)

-- The step-on control (B8 v4): no voice moves anybody; a fresh driver finds the first name that lets her in by herself.
test("channel cycle 265 B8 v4: names 1 to 8 refuse the join and nobody is online: a fresh driver speaks on name 9 within 45 s of first use; 2-8 skipped (refused), nothing dead, nothing saved, no strike", function()
	local w = cycWorld(1)
	local probe = T.rider(w, TESTCHAR)
	for i = 1, 8 do w:disableChannel(chan(probe).Name(i)) end
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	local firstUse = w.time
	T.goOnline(d)
	local took = until_(w, 60, function() return on(d, 9) end)
	ok(took ~= nil and took <= 45, "speaking on name 9 within 45 s of first use (" .. tostring(took) .. " s)" .. why(d))
	for i = 2, 8 do eq(chan(d).skipped(chan(d).Name(i)), true, "name " .. i .. " skipped") end
	ok(until_(w, DIES, function() return chan(d).skipped(chan(d).Name(1)) end) ~= nil, "name 1 skipped after its tests and the last look")
	eq(deadCount(d), 0, "nothing dead (CHK.DEAD_ON is off)")
	eq(next(chan(d).state().dead), nil, "nothing saved dead")
	eq(chan(d).status().kills24, 0, "no strike")
	eq(d.W.CHANNEL, chan(d).Name(9), "still speaking on name 9")
	ok(ourJoined(d) <= 2, "two Wuber names at most")
	ok(w.time - firstUse > 0, "time passed")
	T.clean(w)
end)

test("channel cycle 265 B8 v4: names 1 to 6 refuse the join and one driver speaks on 7: a fresh driver is on 7 within 45 s; after an outage's rest the control goes on from the last name it tried (the cursor), not from NEXT", function()
	local w = cycWorld(2)
	local probe = T.rider(w, TESTCHAR)
	for i = 1, 6 do w:disableChannel(chan(probe).Name(i)) end
	local d1 = T.driver(w, BEA)
	T.settle(w, 40)
	T.goOnline(d1)
	ok(until_(w, 60, function() return on(d1, 7) end) ~= nil, "the first driver on 7" .. why(d1))
	local d = T.driver(w, ANITA)
	T.settle(w, 40)
	local firstUse = w.time
	T.goOnline(d)
	local took = until_(w, 60, function() return on(d, 7) end)
	ok(took ~= nil and took <= 45, "a fresh driver on 7 within 45 s of first use (" .. tostring(took) .. " s)" .. why(d))
	ok(w.time - firstUse > 0, "time passed")
	T.clean(w)
	-- the cursor: names 1-6 refused (2.9.17: she walks past them at once), 7-13 silent for her (they let her in, nothing
	-- comes back): she speaks on 7, two runs of the control over 8-10 and 11-13 fail
	local w2 = cycWorld(2)
	local probe2 = T.rider(w2, TESTCHAR)
	local names = chan(probe2).Names(15)
	for i = 1, 6 do w2:disableChannel(names[i]) end
	local d2 = T.driver(w2, ANITA)
	for i = 7, 13 do w2:muteChannel(names[i], d2) end
	local dj = watchJoins(w2, d2)
	T.settle(w2, 40)
	T.goOnline(d2)
	local outAt
	ok(until_(w2, 900, function()
		if not outAt and chan(d2).status().outages >= 1 then outAt = w2.time end
		return on(d2, 14)
	end) ~= nil, "after the rest she speaks on 14" .. why(d2))
	ok(outAt ~= nil, "an outage came first (two runs of three silent names)")
	eq(joinsAfter(dj, names[9], outAt or 0), 0, "after the rest the control did not go over 8-10 again")
	eq(deadCount(d2), 0, "nothing dead")
	T.clean(w2)
end)

test("channel cycle 265 B8 v4: LIVE and the two names after it silent, the fourth echoes: speaking on it within 45 s of the sign; the two silent ones skipped only once the fourth echoed", function()
	local w = cycWorld(3)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local names = chan(d).Names(4)
	for i = 1, 3 do w:muteChannel(names[i], d) end
	local signAt
	local took = until_(w, DIES, function()
		if not signAt and chan(d).status().doubts >= 1 then signAt = w.time end
		return on(d, 4)
	end)
	ok(took ~= nil and signAt ~= nil and w.time - signAt <= 45, "speaking on name 4 within 45 s of the sign ("
		.. tostring(signAt and (w.time - signAt)) .. " s)" .. why(d))
	eq(chan(d).skipped(names[2]) and chan(d).skipped(names[3]), true, "2 and 3 skipped as silent")
	eq(chan(d).status().skips.silent >= 2, true, "two silent skips")
	eq(deadCount(d), 0, "nothing dead")
	T.clean(w)
end)

test("channel cycle 265 B8 v4: a name skipped again in the same session is skipped longer: 30 minutes, then 2 h, then 8 h (memory only)", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	local n3 = chan(d).Name(3)
	local want = { 1800, 7200, 28800 }
	for k = 1, 3 do
		ok(chan(d).lock(n3, "password"), "lock " .. k)
		local left = chan(d).skipLeft(n3)
		ok(math.abs(left - want[k]) <= 1, "skip " .. k .. ": " .. want[k] .. " s (" .. left .. ")")
		if k < 3 then
			w:advance(want[k] + 1)
			eq(chan(d).skipped(n3), false, "skip " .. k .. " ran out")
		end
	end
	local saved = w:logout(d)
	local d2 = openDriver(w, ANITA, { saved = saved })
	eq(chan(d2).skipped(n3), false, "a new session: nothing skipped")
	ok(chan(d2).lock(n3, "password"), "a lock in the new session")
	ok(math.abs(chan(d2).skipLeft(n3) - 1800) <= 1, "the ladder starts again at 30 minutes")
	T.clean(w)
end)

-- The last look of a muted LIVE (the rejoin takes, nothing comes back): arms hook(c) for its rejoin of name.
local function onRejoin(w, c, name, hook)
	local realJoin, armed = w.joinChannel, false
	function w.joinChannel(self, client, cname)
		if client == c and type(cname) == "string" and cname:lower() == name:lower() and armed then
			armed = false
			return hook(self, client, cname, realJoin)
		end
		return realJoin(self, client, cname)
	end
	return function() armed = true end
end

-- The client c freezes for secs: every timer of hers due in that time fires after it, in the same order.
local function freeze(w, c, secs)
	local til = w.time + secs
	for _, t in ipairs(w.timers) do
		if t.client == c and t.at < til then t.at = til + t.seq * 1e-9 end
	end
	w.seq = w.seq + 1
end

test("channel cycle 265 B8 v4: the last look is judged on her control's echo: a 5 s freeze, a loading screen, a ban told 6 s after the rejoin: nothing dead (CHK.DEAD_ON on)", function()
	for case = 1, 3 do
		local w = cycWorld(case)
		local d = deadOn(openDriver(w, ANITA))
		w:advance(60)
		local first = d.W.CHANNEL
		local arm = onRejoin(w, d, first, function(self, client, cname, realJoin)
			if case == 1 then
				local r = realJoin(self, client, cname)
				freeze(w, d, 5)
				return r
			elseif case == 2 then -- (a loading screen that loses her custom channels)
				local r = realJoin(self, client, cname)
				d:fire("LOADING_SCREEN_ENABLED")
				w:dropChannels(d)
				d:fire("LOADING_SCREEN_DISABLED")
				d:fire("PLAYER_ENTERING_WORLD", false, false)
				return r
			end
			-- a ban the game tells 6 s late; her own echo comes back 7 s late meanwhile (the game answers in order)
			w.echoDelay = function(c) return c == d and 7 or nil end
			w:after(6, function()
				d:fire("CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", cname, "", "", 0, 0, cname)
			end, d, "late ban")
			w:after(20, function() w.echoDelay = nil end, nil, "echo back")
		end)
		w:muteChannel(first, d)
		local armed = false
		ok(until_(w, DIES, function()
			if not armed and chan(d).status().doubts >= 1 then armed = true; arm() end -- (only the first last look)
			return chan(d).skipped(first)
		end) ~= nil, "case " .. case .. ": the name is skipped" .. why(d))
		w:advance(120)
		eq(deadCount(d), 0, "case " .. case .. ": nothing dead")
		eq(chan(d).status().kills24, 0, "case " .. case .. ": no strike")
		if case == 3 then ok(chan(d).status().locks >= 1, "the late ban: a lock") end
		T.clean(w)
	end
end)

test("channel cycle 265 B8 v4: CHK.DEAD_ON on, a rejoin at the last look that does not take with no notice from the game: skipped (refused), nothing saved, no strike", function()
	local w = cycWorld(2)
	local d = deadOn(openDriver(w, ANITA))
	w:advance(60)
	local first = d.W.CHANNEL
	local arm = onRejoin(w, d, first, function() end) -- (the join goes nowhere and the game says nothing)
	w:muteChannel(first, d)
	local armed = false
	ok(until_(w, DIES, function()
		if not armed and chan(d).status().doubts >= 1 then armed = true; arm() end
		return chan(d).skipped(first)
	end) ~= nil, "skipped" .. why(d))
	eq(deadCount(d), 0, "nothing dead: no notice, no death")
	eq(next(chan(d).state().dead), nil, "nothing saved")
	eq(chan(d).status().kills24, 0, "no strike")
	ok(chan(d).status().looksRefused >= 1, "the last look counted as refused")
	T.clean(w)
end)

test("channel cycle 265 B8 v4: CHK.DEAD_ON off: a name refused at the last look is skipped and the saved table is unchanged; on: dead with a strike as before", function()
	for _, on_ in ipairs({ false, true }) do
		local w = cycWorld(1)
		local d = openDriver(w, ANITA)
		chan(d).CHK.DEAD_ON = on_
		w:advance(60)
		local first = d.W.CHANNEL
		w:disableChannel(first)
		ok(until_(w, DIES, function() return chan(d).status().looksRefused >= 1 end) ~= nil, tostring(on_) .. ": the last look refused" .. why(d))
		w:advance(5)
		if on_ then
			eq(deadCount(d), 1, "on: dead")
			eq(chan(d).status().kills24, 1, "on: a strike")
		else
			eq(deadCount(d), 0, "off: nothing dead")
			eq(next(chan(d).state().dead), nil, "off: nothing saved")
			eq(#chan(d).state().kills, 0, "off: no strike")
			eq(chan(d).skipped(first), true, "off: skipped")
		end
		ok(on(d, 2), tostring(on_) .. ": speaking on name 2")
		T.clean(w)
	end
end)

test("channel cycle 265 B8 v4: a troll passwords names 2 and 3 for 60 s: every driver who went to 4 is back on 2 within 40 minutes, never out of 4 before her echo on 2", function()
	local w = cycWorld(2)
	local ds = {}
	for i, who in ipairs({ ANITA, BEA, BOB }) do ds[i] = deadOn(T.driver(w, who)) end
	w:disableChannel(chan(ds[1]).Name(1))
	T.settle(w, 40)
	for _, d in ipairs(ds) do T.goOnline(d) end
	ok(until_(w, DIES, function()
		for _, d in ipairs(ds) do if not (on(d, 2) and deadCount(d) == 1) then return false end end
		return true
	end) ~= nil, "every driver on name 2 (name 1 dead here)")
	w:advance(60)
	local names = chan(ds[1]).Names(4)
	local t0 = w.time
	w:setChannelPassword(names[2], "x", "Troll")
	w.channels[names[3]:lower()] = w.channels[names[3]:lower()] or { name = names[3], members = {} }
	w.channels[names[3]:lower()].password = "x"
	local went, bad = {}, {}
	ok(until_(w, 60, function()
		for i, d in ipairs(ds) do if on(d, 4) then went[i] = true end end
		return went[1] and went[2] and went[3]
	end) ~= nil, "all three went to 4")
	w:advance(60)
	w.channels[names[2]:lower()].password = nil
	w.channels[names[3]:lower()].password = nil
	ok(until_(w, 2400 - (w.time - t0), function()
		local all = true
		for i, d in ipairs(ds) do
			if not on(d, 2) then
				all = false
				if not inList(d, names[4]) then bad[i] = true end
			end
		end
		return all
	end) ~= nil, "every driver back on 2 within 40 minutes" .. why(ds[1]))
	eq(next(bad), nil, "nobody left 4 before her echo on 2")
	for _, d in ipairs(ds) do ok(chan(d).status().lookDownsMoved >= 1, d.player.name .. ": moved by a look down") end
	T.clean(w)
end)

test("channel cycle 265 B8 v4: the first name silent for 3 minutes on a world where it lives: the drivers are back on it within 40 minutes", function()
	local w = cycWorld(1)
	local ds = { openDriver(w, ANITA), openDriver(w, BEA) }
	w:advance(60)
	local t0 = w.time
	local n1 = chan(ds[1]).Name(1)
	for _, d in ipairs(ds) do w:muteChannel(n1, d) end
	w:advance(180)
	for _, d in ipairs(ds) do w:muteChannel(n1, d, false) end
	ok(until_(w, 2400 - (w.time - t0), function()
		for _, d in ipairs(ds) do if not on(d, 1) then return false end end
		return true
	end) ~= nil, "both back on the first name within 40 minutes" .. why(ds[1]))
	for _, d in ipairs(ds) do eq(deadCount(d), 0, d.player.name .. ": nothing dead") end
	T.clean(w)
end)

test("channel cycle 265 B8 v4: the game's password dialog for a name of ours is never visible at the next frame; another channel's stays; a password set on LIVE while she is inside: on the next name within 10 s", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 20)
	local n2 = chan(d).Name(2)
	for _, c in ipairs({ d, r }) do
		c.env.StaticPopup_Show("CHAT_CHANNEL_PASSWORD", nil, nil, "MyGuildChat")
		c:fire("CHANNEL_PASSWORD_REQUEST", "MyGuildChat")
		w:advance(0.2)
		ok(c.popups["CHAT_CHANNEL_PASSWORD"] ~= nil, c.player.name .. ": the player's own channel's dialog stays")
		c.popups["CHAT_CHANNEL_PASSWORD"] = nil
		c.env.StaticPopup_Show("CHAT_CHANNEL_PASSWORD", nil, nil, n2)
		c:fire("CHANNEL_PASSWORD_REQUEST", n2)
		w:advance(0.2)
		eq(c.popups["CHAT_CHANNEL_PASSWORD"], nil, c.player.name .. ": ours is closed by the next frame")
		-- the game shows it after our handler ran: closed again at the next frame
		c.env.StaticPopup_Show("CHAT_CHANNEL_PASSWORD", nil, nil, n2)
		w:advance(0.2)
	end
	eq(chan(d).skipped(n2), true, "for the driver it is a lock")
	ok(chan(r).lockedSince(n2, 0), "the rider knows of the lock")
	eq(chan(r).lockWait(n2), 1800, "her wait by the ladder: 30 minutes")
	eq(chan(r).lockWait(n2), 7200, "then 2 h")
	local first = d.W.CHANNEL
	local t0 = w.time
	w:setChannelPassword(first, "x", "Troll")
	ok(until_(w, 10, function() return on(d, 3) end) ~= nil, "a password on LIVE: on the next usable name (3: 2 is locked) within 10 s" .. why(d))
	eq(chan(d).skipped(first), true, "LIVE skipped (a lock)")
	ok(w.time - t0 <= 10, "in time")
	T.clean(w)
end)

test("channel cycle 265 B8 v4: the walk has 400 places: place 400 with nothing above: NEXT is the lowest usable name; no name past 400", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	local c = chan(d)
	eq(c.nextAfter(c.Name(400)), c.Name(1), "after 400: the lowest usable name")
	eq(c.indexOf(c.Name(401)), nil, "name 401 is not a place")
	c.lock(c.Name(1), "password")
	eq(c.nextAfter(c.Name(400)), c.Name(2), "with name 1 skipped: name 2")
	eq(c.nextAfter(c.Name(399)), c.Name(400), "399: 400")
	T.clean(w)
end)

test("channel cycle 265 B14: three strikes in 24 h pause channels in that world for 24 h; then they resume by themselves with no login", function()
	local w = cycWorld(3)
	local d = deadOn(openDriver(w, ANITA))
	local dj = watchJoins(w, d)
	for i = 1, 2 do
		w:advance(90) -- (alive: her own messages come back)
		w:disableChannel(chan(d).Name(i))
		ok(until_(w, DIES, function() return on(d, i + 1) and deadCount(d) == i end) ~= nil, "on name " .. (i + 1))
		eq(chan(d).status().paused, false, "no pause after " .. i .. " strikes")
	end
	w:advance(90)
	w:disableChannel(chan(d).Name(3))
	ok(until_(w, DIES, function() return chan(d).status().paused end) ~= nil, "paused at the third strike")
	w:advance(10)
	local st = chan(d).status()
	eq(st.kills24, 3, "three strikes counted")
	ok(st.pausedUntil and math.abs(st.pausedUntil - (d.env.time() + 86400)) <= 30, "for 24 h from the third strike")
	eq(d.W.OnNetwork(), false, "off every Wuber channel")
	local at = w.time
	w:advance(2 * 3600)
	local n = 0
	for _, list in pairs(dj) do for _, t in ipairs(list) do if t > at then n = n + 1 end end end
	eq(n, 0, "no channel join while paused")
	ok(not d.W.net.warned, "nothing said in chat")
	local saved = w:logout(d)
	local d2 = T.driver(w, ANITA, { saved = saved, version = "9.9.9" })
	T.settle(w, 30)
	eq(d2.W.OnNetwork(), false, "a new login, even of a newer version, stays paused")
	w:skipRealClock(86400 - 2 * 3600)
	w:advance(40)
	eq(chan(d2).status().paused, false, "24 h later the pause is over")
	ok(until_(w, 60, function() return on(d2, 4) end) ~= nil, "and the client is on the fourth name with no login")
	T.clean(w)
end)

test("channel cycle 265 B14: strikes older than 24 h do not count; an old 'until the next version' switch is gone", function()
	local w = cycWorld(1)
	local d = T.driver(w, ANITA)
	T.settle(w, 20)
	local world = chan(d).world()
	local saved = w:logout(d)
	local old = T.H.EPOCH - 90000
	saved.Wuber.chanCycle = { worlds = { [world] = { dead = { wubernet = old, [chan(d).Name(1):lower()] = old, [chan(d).Name(2):lower()] = old },
		kills = { old, old }, breaker = "2.6.5" } } }
	local d2 = deadOn(openDriver(w, ANITA, { saved = saved }))
	eq(d2.W.CHANNEL, chan(d2).Name(3), "the old dead names are skipped")
	eq(d2.W.OnNetwork(), true, "and the old switch does not keep it off")
	w:advance(90)
	w:disableChannel(chan(d2).Name(3))
	ok(until_(w, DIES, function() return on(d2, 4) and chan(d2).status().kills24 == 1 end) ~= nil, "walked on to the fourth name and in it")
	eq(chan(d2).status().kills24, 1, "one strike in 24 h")
	eq(chan(d2).status().paused, false, "no pause")
	T.clean(w)
end)

-- The floor (A1 for a paused world): a channel paused mid-evening leaves the whisper network as a world with no channel.
-- Figures over the 10 minutes after the pause (or the same minutes of an evening paused from the start): how often the
-- rider's list shows the driver, the driver's whispers, the rider's whispered questions.
local function floorFigures(seed, killMidway)
	local w = cycWorld(seed)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	local stamp = r.env.time()
	r.W.db.seenDrivers = { [r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 } }
	deadOn(d)
	if not killMidway then -- (paused from the start: whispers only all evening)
		for _, c in ipairs({ d, r }) do chan(c).state().pausedUntil = c.env.time() + 86400 end
	end
	T.settle(w, 20)
	T.goOnline(d)
	r.W.UI.Show("home")
	looking(r)
	ok(until_(w, 240, function() return hears(r, d) end) ~= nil, "seed " .. seed .. ": the rider lists the driver")
	if killMidway then
		for i = 1, 3 do
			w:advance(60)
			w:disableChannel(chan(d).Name(i))
			ok(until_(w, DIES, function() return chan(d).status().paused or (on(d, i + 1) and chan(d).status().kills24 == i) end) ~= nil, "seed " .. seed .. ": strike " .. i)
		end
	end
	ok(chan(d).status().paused, "seed " .. seed .. ": the driver's world is paused")
	local t0, shown, samples = w.time, 0, 0
	for _ = 1, 120 do
		w:advance(5)
		samples = samples + 1
		if hears(r, d) then shown = shown + 1 end
	end
	local dW, rQ = 0, 0
	for _, e in ipairs(w.addonLog) do
		if e.at >= t0 and e.chatType == "WHISPER" then
			if e.from == ANITA then dW = dW + 1 end
			if e.from == TESTCHAR and (e.text or ""):match("^Q") then rQ = rQ + 1 end
		end
	end
	eq(d.W.OnNetwork(), false, "seed " .. seed .. ": the driver is on no channel")
	T.clean(w)
	return { listed = shown / samples, dW = dW, rQ = rQ }
end

test("channel cycle 265 B14 A1: a world paused mid-evening gives the whisper-only figures", function()
	local worse = {}
	for seed = 1, 3 do
		local base = floorFigures(seed, false)
		local killed = floorFigures(seed, true)
		local tag = ("seed %d: listed %.0f%% / %.0f%%, driver whispers %d / %d, rider questions %d / %d"):format(seed,
			killed.listed * 100, base.listed * 100, killed.dW, base.dW, killed.rQ, base.rQ)
		ok(base.listed >= 0.8, "whisper-only keeps the driver listed (" .. tag .. ")")
		if killed.listed < base.listed - 0.1 or killed.dW > base.dW * 1.3 + 5 or killed.rQ > base.rQ * 1.3 + 5 then
			worse[#worse + 1] = tag
		end
	end
	eq(#worse, 0, "after the pause no figure worse than whispers alone (paused / whisper-only: " .. table.concat(worse, "; ") .. ")")
end)

test("channel cycle 265 B1: nothing visible: no chat line, every name of ours kept out of the chat windows", function()
	local w = cycWorld(1)
	local d = deadOn(openDriver(w, ANITA))
	w:disableChannel(chan(d).Name(1))
	ok(until_(w, DIES, function() return on(d, 2) and deadCount(d) == 1 end) ~= nil, "on the second name")
	w:disableChannel(chan(d).Name(2))
	until_(w, DIES, never)
	local removed = {}
	for _, n in ipairs(d.removedChannels or {}) do removed[tostring(n):lower()] = true end
	ok(removed[chan(d).Name(1):lower()], "the first name was taken out of the chat windows")
	ok(removed[chan(d).Name(2):lower()], "the second too")
	local said = {}
	for _, line in ipairs(d.chatLines or {}) do
		local s = type(line) == "table" and tostring(line.text or line[1]) or tostring(line)
		if s:lower():find("channel") or s:lower():find("network") then said[#said + 1] = s end
	end
	eq(#said, 0, "no chat line about channels (" .. table.concat(said, " | ") .. ")")
	ok(d.W.ChannelFilter(nil, nil, nil, nil, nil, "7. " .. chan(d).Name(3)), "the chat filter hides every name of the walk")
	ok(d.W.ChannelFilter(nil, nil, nil, nil, nil, "6. WuberNet"), "and WuberNet")
	T.clean(w)
end)

test("channel cycle 265 world: a character whose ruleset is not known keys its walk by its realm, never '?'", function()
	local w = cycWorld(1)
	local c = T.driver(w, ANITA, { realm = "Some Odd Realm" })
	local c2 = T.driver(w, BOB, { realm = "Another Realm" })
	T.settle(w, 10)
	local k1, k2 = chan(c).world(), chan(c2).world()
	ok(not k1:find("?", 1, true) or k1:find("realm:", 1, true), "no bare '?' (" .. k1 .. ")")
	if not c.W.Ruleset() and not c2.W.Ruleset() then
		ok(k1 ~= k2, "two unknown realms keep two walks (" .. k1 .. " / " .. k2 .. ")")
		ok(k1:find("someoddrealm", 1, true) ~= nil, "the realm's own name (" .. k1 .. ")")
	end
	T.clean(w)
end)

-- A channel name with a password set by a player (the game answers a join with WRONG_PASSWORD).
local function password(w, name)
	local k = name:lower()
	w.channels[k] = w.channels[k] or { name = name, members = {} }
	w.channels[k].password = "x"
end

test("channel cycle 265 B8 v3 B9 v3: a password on names 2 and 3: on name 4 this session, nothing saved, no strike, no pause; on the lowest usable name again at the next start after the passwords go", function()
	local w = cycWorld(1)
	local probe = T.rider(w, TESTCHAR)
	local names = chan(probe).Names(5)
	w:disableChannel(names[1]) -- (name 1 refused here)
	for i = 2, 3 do password(w, names[i]) end
	local d = deadOn(T.driver(w, ANITA))
	T.settle(w, 40)
	T.goOnline(d)
	ok(until_(w, 90, function() return on(d, 4) end) ~= nil, "speaking on name 4" .. why(d))
	ok(until_(w, DIES, function() return deadCount(d) == 1 end) ~= nil, "name 1 (refused by the game) dead after its tests")
	local st = chan(d).status()
	ok(st.locks >= 2, "two locks (" .. st.locks .. ")")
	eq(chan(d).skipped(names[2]) and chan(d).skipped(names[3]), true, "names 2 and 3 skipped")
	eq(st.kills24, 0, "no strike")
	eq(st.paused, false, "no pause")
	local world = chan(d).world()
	local saved = w:logout(d)
	local kept = saved.Wuber.chanCycle.worlds[world]
	local deadNames = {}
	for k in pairs(kept.dead) do deadNames[#deadNames + 1] = k end
	eq(table.concat(deadNames, ","), names[1]:lower(), "saved: the one dead name, nothing about the passwords")
	for i = 2, 3 do w.channels[names[i]:lower()].password = nil end
	local d2 = T.driver(w, ANITA, { saved = saved })
	T.settle(w, 30)
	T.goOnline(d2)
	ok(until_(w, 60, function() return on(d2, 2) end) ~= nil, "the next start: on name 2, the lowest usable name")
	T.clean(w)
end)

test("channel cycle 265 B8 v3: 30 locked names: no channel for 30 minutes, then tried again", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	for i = 1, 31 do chan(d).lock(chan(d).Name(i), "password") end
	w:advance(20)
	ok(chan(d).status().none, "no channel")
	eq(ourJoined(d), 0, "in no Wuber name")
	eq(chan(d).status().kills24 + deadCount(d), 0, "nothing dead, no strike")
	eq(chan(d).status().paused, false, "not the 24 h pause")
	w:advance(1700)
	eq(ourJoined(d), 0, "still none 28 minutes later")
	ok(until_(w, 300, function() return on(d, 1) end) ~= nil, "after 30 minutes: tried again, on name 1")
	T.clean(w)
end)

test("channel cycle 265 B14 v2: a stranger who speaks on a name and then bans the driver causes no strike", function()
	local w = cycWorld(3)
	local d = openDriver(w, ANITA)
	local stranger = T.rider(w, BOB)
	T.settle(w, 20)
	local first = d.W.CHANNEL
	w:advance(30)
	stranger.W.Ping() -- (the stranger speaks there)
	w:advance(5)
	w:leaveChannel(d, first) -- (banned: put out, and every join is refused so)
	d:fire("CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", "1. " .. first, "", "", 0, 1, first)
	ok(until_(w, 60, function() return on(d, 2) end) ~= nil, "she speaks on the next name")
	w:advance(600)
	eq(chan(d).status().kills24, 0, "no strike")
	eq(deadCount(d), 0, "nothing dead")
	eq(chan(d).status().locks, 1, "a lock")
	eq(chan(d).status().paused, false, "no pause")
	T.clean(w)
end)

-- The game's "you can only be in N channels" line: Wuber's limit is N - 2 from then on.
local function limitTo(c, n)
	c.env.ERR_TOO_MANY_CHAT_CHANNELS = "You can only be in %d chat channels at a time."
	c:fire("CHAT_MSG_SYSTEM", ("You can only be in %d chat channels at a time."):format(n + 2), "", "", "", "", "", 0, 0, "", 0, 0, "")
end

test("channel cycle 265 B8 v3 B2: one free slot: the same verdicts, one name at a time (LIVE refused: dead with a strike; dead on arrival: dead, no strike)", function()
	-- LIVE really dies
	local w = cycWorld(2)
	local d = deadOn(openDriver(w, ANITA))
	limitTo(d, #d.player.channels) -- (the name she is in takes her last slot)
	local most = 0
	local first = d.W.CHANNEL
	w:disableChannel(first)
	ok(until_(w, DIES, function()
		most = math.max(most, ourJoined(d))
		return on(d, 2) and deadCount(d) == 1
	end) ~= nil, "LIVE dead, she speaks on the second name")
	eq(most, 1, "never two Wuber names at once")
	eq(chan(d).status().kills24, 1, "a strike: it was alive for her")
	T.clean(w)
	-- dead on arrival
	local w2 = cycWorld(2)
	local d2 = deadOn(T.driver(w2, ANITA))
	w2:disableChannel(chan(d2).Name(1))
	T.settle(w2, 40)
	limitTo(d2, #d2.player.channels)
	T.goOnline(d2)
	local most2 = 0
	ok(until_(w2, DIES, function()
		most2 = math.max(most2, ourJoined(d2))
		return on(d2, 2) and deadCount(d2) == 1
	end) ~= nil, "her first name dead on arrival: dead, she speaks on the second name" .. why(d2))
	eq(most2, 1, "never two Wuber names at once")
	eq(chan(d2).status().kills24, 0, "no strike: never alive for her")
	T.clean(w2)
end)

test("channel cycle 265 one free slot, put out of her name: her tests take the slot before the control does, so the doubt resolves", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local first = d.W.CHANNEL
	limitTo(d, #d.player.channels) -- (the name she is in takes her last slot)
	w:kickFromChannel(first, d) -- (gone with no notice: one slot free, and it is the one her tests need)
	local most = 0
	ok(until_(w, 120, function()
		most = math.max(most, ourJoined(d))
		return chan(d).status().signs >= 1 and chan(d).status().inDoubt == 0 and on(d, 1)
	end) ~= nil, "the test in place joins it, hears her echo and ends the doubt" .. why(d))
	eq(most, 1, "never two Wuber names at once")
	eq(chan(d).skipped(first), false, "not skipped")
	eq(deadCount(d), 0, "nothing dead")
	T.clean(w)
end)

test("channel cycle 265 one free slot, a lock while the control waits out a fight: the control's name is not held for the session", function()
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local first, second = d.W.CHANNEL, chan(d).Name(2)
	limitTo(d, #d.player.channels)
	local realNext, fought = chan(d).nextAfter, false
	chan(d).nextAfter = function(name)
		if not fought and chan(d).status().inDoubt == 1 then fought, d.player.combat = true, true end -- (the control is picking its name)
		return realNext(name)
	end
	w:disableChannel(first)
	ok(until_(w, DIES, function() return fought end) ~= nil, "the control started, in a fight" .. why(d))
	w:advance(2)
	chan(d).lock(first, "banned")
	eq(chan(d).status().inDoubt, 0, "the lock ends the doubt")
	d.player.combat = false
	ok(until_(w, 60, function() return on(d, 2) end) ~= nil, "on the next name" .. why(d))
	w:advance(40)
	eq(chan(d).waiting(), false, "nothing held")
	eq(chan(d).sign(second, "noecho"), true, "a dead sign for the second name is heard again")
	T.clean(w)
end)

-- An open driver on name 2 whose skip of name 1 has nearly run out: her next look down goes to name 1.
local function beforeLookDown(seed)
	local w = cycWorld(seed)
	local d = openDriver(w, ANITA)
	w:advance(30)
	local names = chan(d).Names(3)
	chan(d).lock(names[1], "password")
	ok(until_(w, 60, function() return on(d, 2) end) ~= nil, "on name 2" .. why(d))
	w:advance(1700)
	eq(chan(d).status().lookDowns, 0, "no look down while name 1 is skipped")
	return w, d, names
end

test("channel cycle 265 look down with no free slot when its join comes: it could not run, so nothing is skipped", function()
	local w, d, names = beforeLookDown(1)
	d.env.JoinTemporaryChannel(names[3]) -- (NEXT is held: she leaves it first and looks a second later)
	ok(until_(w, 400, function() return chan(d).status().lookDowns == 1 end) ~= nil, "a look down started" .. why(d))
	limitTo(d, #d.player.channels) -- (another channel takes the free slot before the join)
	w:advance(60)
	eq(chan(d).skipped(names[1]), false, "name 1 is not skipped")
	eq(on(d, 2), true, "still on name 2")
	T.clean(w)
end)

test("channel cycle 265 look down, she closes before its echo: the looked-at name is left", function()
	local w, d, names = beforeLookDown(1)
	w.echoDelay = function(c) return c == d and 5 or nil end
	ok(until_(w, 400, function() return chan(d).status().lookDowns == 1 end) ~= nil, "a look down started" .. why(d))
	w:advance(6) -- (joined, her test D sent, its echo still on the way)
	eq(inList(d, names[1]), true, "in name 1 for the look")
	d.W.Driver.SetOnline(false)
	w:advance(60)
	eq(inList(d, names[1]), false, "name 1 left" .. why(d))
	T.clean(w)
end)

test("channel cycle 265 control in a fight: the next name is joined only after the silent one is left", function()
	local w = cycWorld(3)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local names = chan(d).Names(3)
	limitTo(d, #d.player.channels + 1) -- (one slot beside her name)
	for i = 1, 2 do w:muteChannel(names[i], d) end
	ok(until_(w, DIES, function() return inList(d, names[2]) end) ~= nil, "the control joined name 2" .. why(d))
	d.player.combat = true -- (a leave waits out the fight)
	local most = 0
	until_(w, 20, function() most = math.max(most, ourJoined(d)) return false end)
	d.player.combat = false
	ok(until_(w, 30, function() return on(d, 3) end) ~= nil, "speaking on name 3 soon after the fight" .. why(d))
	eq(most, 2, "never a third Wuber name")
	T.clean(w)
end)

test("channel cycle 265 B5 v2: an X goes inside a hold", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	w:advance(20)
	chan(d).throttled() -- (the game throttled a channel message: every send but X is held 60 s)
	local closedAt = w.time
	d.W.Driver.SetOnline(false)
	w:advance(5)
	local x
	for _, e in ipairs(chanSent(w, ANITA, closedAt)) do if e.kind == "X" then x = e.at end end
	ok(x ~= nil and x - closedAt <= 2, "her X went at once inside the hold (" .. tostring(x and x - closedAt) .. ")")
	T.clean(w)
end)

-- The driver's price as her D carries it (copper, its own field).
local function setPrice(d, copper) d.W.Drive.SetPrice(copper) end

test("channel cycle 265 B5 v2: six changes in 20 s end with the last one on the channel within 60 s and nothing older after it", function()
	for seed = 1, 3 do
		local w = cycWorld(seed)
		local d = openDriver(w, ANITA)
		w:advance(30)
		for _ = 1, 4 do chan(d).mayTransmit("D") end -- (most of the minute's budget spent)
		local prices = { 10001, 10002, 10003, 10004, 10005, 10006 }
		local t0 = w.time
		for i, p in ipairs(prices) do
			setPrice(d, p)
			if i < #prices then w:advance(20 / 6) end
		end
		local lastAt = w.time
		w:advance(70)
		local firstLast, older = nil, 0
		for _, e in ipairs(chanSent(w, ANITA, t0)) do
			if e.kind == "D" then
				if e.text:find("10006", 1, true) then
					firstLast = firstLast or e.at
				elseif firstLast then
					for i = 1, 5 do if e.text:find(tostring(prices[i]), 1, true) then older = older + 1 end end
				end
			end
		end
		ok(firstLast ~= nil and firstLast - lastAt <= 60, "seed " .. seed .. ": the last change on the channel within 60 s ("
			.. tostring(firstLast and firstLast - lastAt) .. ")")
		eq(older, 0, "seed " .. seed .. ": nothing older after it")
		T.clean(w)
	end
end)

test("channel cycle 265 B5 v2: a D dropped at second 5 goes by itself when the minute frees, once", function()
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
	w:advance(30)
	chan(d).reset() -- (an empty minute: nothing older in it)
	local t0 = w.time
	for _ = 1, 6 do chan(d).mayTransmit("D") end -- (the minute's budget spent at second 0)
	w:advance(5)
	setPrice(d, 12345) -- (her D is dropped: over the budget)
	w:advance(1)
	ok(chan(d).dirty == true, "her row is marked")
	w:advance(54 + 12)
	local n, at = 0, nil
	for _, e in ipairs(chanSent(w, ANITA, t0)) do
		if e.kind == "D" and e.text:find("12345", 1, true) then
			n = n + 1
			at = at or e.at
		end
	end
	eq(n, 1, "her newest D went once")
	ok(at ~= nil and at - t0 >= 60 and at - t0 <= 66, "when the minute freed (" .. tostring(at and at - t0) .. " s)")
	ok(chan(d).status().dirtySent >= 1, "the dirty flag sent it")
	T.clean(w)
end)

test("channel cycle 265 B4 v2: on a live first name, three riders asking every 20 s and a driver who changes her row every 10 s: never over 6 a minute, never more than 75 s without a D there", function()
	for seed = 1, 3 do
		local w = cycWorld(seed)
		local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB), T.rider(w, BEA) }
		local d = openDriver(w, ANITA)
		eq(d.W.CHANNEL, chan(d).Name(1), "seed " .. seed .. ": on the first name")
		local t0 = w.time
		local asked, changed, price = -1e9, -1e9, 20000
		while w.time - t0 < 600 do
			if w.time - asked >= 20 then
				asked = w.time
				for _, r in ipairs(riders) do r.W.Ping() end
			end
			if w.time - changed >= 10 then
				changed, price = w.time, price + 1
				setPrice(d, price)
			end
			w:advance(0.5)
		end
		local times, gap, last = {}, 0, t0
		for _, e in ipairs(chanSent(w, ANITA, t0)) do
			if e.channel and e.channel:lower() == chan(d).Name(1):lower() then
				times[#times + 1] = e.at
				if e.kind == "D" then
					gap = math.max(gap, e.at - last)
					last = e.at
				end
			end
		end
		gap = math.max(gap, w.time - last)
		ok(worstMinute(times) <= 6, "seed " .. seed .. ": at most 6 in any minute (" .. worstMinute(times) .. ")")
		ok(gap <= 75, "seed " .. seed .. ": never more than 75 s without a D (" .. gap .. " s)")
		T.clean(w)
	end
end)

test("channel cycle 265 A12 v2: six dropped channel messages in a minute delay no whisper by a second", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	T.rider(w, TESTCHAR)
	w:advance(30)
	for _ = 1, 6 do chan(d).mayTransmit("D") end -- (the minute's budget spent: every channel D is dropped unasked)
	w:advance(4) -- (the outbox full again)
	local t0 = w.time
	local capped0 = chan(d).status().capped
	for _ = 1, 6 do d.W.SendChannel("Q") end -- (six channel messages, each dropped by the budget before the game is asked)
	local sentAt = w.time
	for i = 1, 4 do d.W.SendTo(TESTCHAR, "K", tostring(i), "1") end
	w:advance(3)
	local late = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "WHISPER" and e.at >= sentAt and (e.text or ""):match("^K") and e.at - sentAt > 1 then
			late = late + 1
		end
	end
	eq(chan(d).status().capped - capped0, 6, "six channel messages were dropped")
	eq(#chanSent(w, ANITA, t0 + 0.05), 0, "none of them went")
	eq(late, 0, "no whisper waited a second for them")
	T.clean(w)
end)

test("channel cycle 265 B8 v3: LIVE silent but joinable (an owner muted her, no notice): speaking on NEXT within 10 s of the sign, nothing saved, no strike; with the mute lifted her own echo brings her back within minutes", function()
	for seed = 1, 2 do
		local w = cycWorld(seed)
		local d = openDriver(w, ANITA)
		w:advance(60)
		local first = d.W.CHANNEL
		w:muteChannel(first, d)
		local signAt, onNext
		local took = until_(w, DIES, function()
			if not signAt and chan(d).status().doubts >= 1 then signAt = w.time end
			if signAt and not onNext and on(d, 2) then onNext = w.time - signAt end
			return chan(d).skipped(first)
		end)
		ok(took ~= nil, "seed " .. seed .. ": the muted name is skipped (" .. tostring(took) .. " s)")
		ok(onNext ~= nil and onNext <= 10, "seed " .. seed .. ": speaking on NEXT within 10 s of the sign (" .. tostring(onNext) .. " s)")
		eq(deadCount(d), 0, "seed " .. seed .. ": nothing dead")
		eq(chan(d).status().kills24, 0, "seed " .. seed .. ": no strike")
		ok(chan(d).status().looksTook >= 1 and chan(d).status().silent >= 1, "seed " .. seed .. ": the last look took, the name was silent")
		ok(not inList(d, first), "seed " .. seed .. ": the silent name was left")
		eq(d.W.CHANNEL, chan(d).Name(2), "seed " .. seed .. ": speaking on name 2")
		-- (2.9.11: the first name is no longer left alone for the 30 minutes of its skip. Most riders are there, so a driver who
		-- speaks above it looks at it after 90 s, then 3, 6 and 12 minutes, and still goes back on her own echo alone:
		-- Net.Channels CHK.LOOK_BACK, tests/net/channel_back_2911_test.lua)
		w:advance(400)
		eq(d.W.CHANNEL, chan(d).Name(2), "seed " .. seed .. ": still speaking on name 2 while it stays silent (only her own echo moves her)")
		w:muteChannel(first, d, false)
		ok(until_(w, 1100, function() return d.W.CHANNEL == first end) ~= nil, "seed " .. seed .. ": back on it by her own echo, long before the 30 minutes are over")
		local saved = w:logout(d)
		local d2 = openDriver(w, ANITA, { saved = saved })
		eq(d2.W.CHANNEL, first, "seed " .. seed .. ": her next start: back on the first name")
		eq(d2.W.OnNetwork(), true, "seed " .. seed .. ": in it")
		T.clean(w)
	end
end)

test("channel cycle 265 B8 v3 seam: a name that dies mid-shift while joined is told from a mute: refused at the last look = dead; a MUTED notice is no lock (no ChannelMute in this client), refused sends after it move her, nothing dead", function()
	-- (in game 13 Dec 2026: this client has no ChannelMute, so no mute notice is read) a MUTED notice is no lock; every
	-- send of hers there answered 7 after it: the walk's own signs take her to the next name, nothing dead
	local w = cycWorld(3)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local first = d.W.CHANNEL
	w:muteChannel(first, d, true, { notice = true, result = 7 })
	w:advance(1)
	eq(chan(d).skipped(first), false, "a MUTED notice alone: no lock")
	ok(until_(w, DIES, function() return on(d, 2) end) ~= nil, "refused sends: on the next name" .. why(d))
	w:advance(DIES)
	eq(deadCount(d), 0, "nothing dead")
	eq(chan(d).status().kills24, 0, "no strike")
	eq(chan(d).status().locks, 0, "no lock counted from a mute")
	T.clean(w)
	-- the same name switched off by the game mid-shift while it stays in her list (GetChannelName > 0, no echo): dead
	local w2 = cycWorld(3)
	local d2 = deadOn(openDriver(w2, ANITA))
	w2:advance(60)
	local first2 = d2.W.CHANNEL
	w2:disableChannel(first2)
	ok(until_(w2, DIES, function() return deadCount(d2) == 1 end) ~= nil, "a game kill: dead at the last look")
	eq(chan(d2).status().kills24, 1, "with a strike (alive for her)")
	eq(chan(d2).status().locks, 0, "no lock")
	T.clean(w2)
end)

test("channel cycle 265 B8 v3: put out of a name: the first time a sign, twice within 10 minutes a lock; a kick she is told of is a lock at once; a kick of somebody else changes nothing", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local first = d.W.CHANNEL
	w:kickFromChannel(first, d)
	w:advance(7) -- (a put-out is judged 6 s later, after any loading screen's PLAYER_ENTERING_WORLD)
	ok(chan(d).status().signs >= 1, "put out once: a sign")
	eq(chan(d).skipped(first), false, "not skipped")
	ok(until_(w, 120, function() return inList(d, first) end) ~= nil, "she is in it again (her tests join it)")
	w:advance(5)
	w:kickFromChannel(first, d)
	w:advance(7)
	eq(chan(d).skipped(first), true, "put out twice within 10 minutes: a lock")
	ok(until_(w, 60, function() return on(d, 2) end) ~= nil, "on the next name")
	eq(deadCount(d) + chan(d).status().kills24, 0, "nothing dead, no strike")
	T.clean(w)
	local w2 = cycWorld(1)
	local d2 = openDriver(w2, ANITA)
	local other = T.rider(w2, BOB)
	w2:advance(60)
	local first2 = d2.W.CHANNEL
	d2:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "PLAYER_KICKED", BOB, "", first2, ANITA, "", "", 0, 0, first2)
	w2:advance(5)
	eq(chan(d2).skipped(first2), false, "a kick of somebody else: nothing")
	eq(d2.W.CHANNEL, first2, "still on her name")
	w2:kickFromChannel(first2, d2, { notice = true })
	w2:advance(1)
	eq(chan(d2).skipped(first2), true, "a kick she is told of: a lock at once")
	ok(until_(w2, 60, function() return on(d2, 2) end) ~= nil, "on the next name")
	eq(deadCount(d2) + chan(d2).status().kills24, 0, "nothing dead, no strike")
	ok(other ~= nil, "the other player")
	T.clean(w2)
end)

test("channel cycle 265 B5 v3: six ordinary sends in 50 s, then a missed echo: the control still goes at once, and the verdict is as with an empty budget", function()
	local w = cycWorld(2)
	local d = deadOn(openDriver(w, ANITA))
	w:advance(60)
	local first = d.W.CHANNEL
	for _ = 1, 6 do chan(d).mayTransmit("D") end -- (the minute's budget spent)
	local sends0 = chan(d).status().testSends
	w:disableChannel(first)
	local signAt, onNext
	ok(until_(w, DIES, function()
		if not signAt and chan(d).status().doubts >= 1 then signAt = w.time end
		if signAt and not onNext and on(d, 2) then onNext = w.time - signAt end
		return deadCount(d) == 1
	end) ~= nil, "dead as with an empty budget")
	ok(onNext ~= nil and onNext <= 10, "the control went at once: on NEXT within 10 s (" .. tostring(onNext) .. ")")
	ok(chan(d).status().testSends - sends0 >= 4, "the tests went in their own allowance (" .. (chan(d).status().testSends - sends0) .. ")")
	eq(chan(d).status().kills24, 1, "one strike")
	T.clean(w)
end)

test("channel cycle 265 B5 v3: a 4-minute hold during a doubt: no test sent, nothing dead, the doubt carries on after it", function()
	local w = cycWorld(1)
	local d = deadOn(openDriver(w, ANITA))
	w:advance(60)
	local first = d.W.CHANNEL
	w:disableChannel(first)
	ok(until_(w, 90, function() return chan(d).status().doubts >= 1 end) ~= nil, "in doubt")
	for _ = 1, 3 do chan(d).throttled() end -- (holds of 60, 120 and 240 s: every send but X held 240 s)
	local sends0, tests0 = chan(d).status().testSends, chan(d).status().tests
	w:advance(230)
	eq(chan(d).status().testSends, sends0, "no test sent inside the hold")
	eq(deadCount(d), 0, "nothing dead inside the hold")
	eq(chan(d).status().inDoubt, 1, "the doubt still runs")
	ok(until_(w, DIES, function() return deadCount(d) == 1 end) ~= nil, "after the hold the doubt carries on to its verdict")
	ok(chan(d).status().tests >= tests0, "tests counted")
	T.clean(w)
end)

test("channel cycle 265 B5 v3: a driver who closes with the mark set sends her X and no D after it", function()
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
	w:advance(30)
	for _ = 1, 6 do chan(d).mayTransmit("D") end
	setPrice(d, 15555) -- (dropped: over the budget; her row is marked)
	w:advance(1)
	ok(chan(d).dirty == true, "her row is marked")
	local closedAt = w.time
	d.W.Driver.SetOnline(false)
	w:advance(180)
	local x, dAfter = nil, 0
	for _, e in ipairs(chanSent(w, ANITA, closedAt)) do
		if e.kind == "X" then x = x or e.at end
		if e.kind == "D" and x and e.at >= x then dAfter = dAfter + 1 end
	end
	ok(x ~= nil, "her X went")
	eq(dAfter, 0, "no D after her X")
	eq(chan(d).dirty, false, "the mark is cleared")
	T.clean(w)
end)

test("channel cycle 265 B9 v4: after a session of locks and silence, a /reload: on the lowest usable name, nothing new saved but the note; with CHK.DEAD_LIFE a dead name older than that is tried by a look down only, never as a start; without it never", function()
	local w = cycWorld(1)
	local probe = T.rider(w, TESTCHAR)
	local names = chan(probe).Names(6)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local world = chan(d).world()
	chan(d).lock(names[1], "password")
	ok(until_(w, 60, function() return on(d, 2) end) ~= nil, "a lock: on name 2")
	w:advance(60)
	w:muteChannel(names[2], d)
	ok(until_(w, DIES, function() return chan(d).skipped(names[2]) end) ~= nil, "a silent name skipped")
	w:muteChannel(names[2], d, false)
	local saved = w:logout(d)
	local kept = saved.Wuber.chanCycle.worlds[world]
	eq(next(kept.dead), nil, "nothing dead saved")
	eq(#kept.kills, 0, "no strike saved")
	ok(kept.live ~= nil, "the note of the last echoed name is written (" .. tostring(kept.live) .. ")")
	eq(kept.skip, nil, "no skip saved")
	local d2 = openDriver(w, ANITA, { saved = saved })
	eq(d2.W.CHANNEL, names[1], "after the reload: the lowest usable name again")
	-- dead names and CHK.DEAD_LIFE (the maintainer's question 1: a test-only value here)
	local saved2 = w:logout(d2)
	local s = saved2.Wuber.chanCycle.worlds[world]
	s.dead[names[1]:lower()] = d2.env.GetServerTime() - 8 * 86400
	local d3 = openDriver(w, ANITA, { saved = saved2 })
	eq(d3.W.CHANNEL, names[2], "a name dead 8 days ago stays dead with DEAD_LIFE unset")
	local CHK = chan(d3).CHK
	CHK.DEAD_LIFE = 7 * 86400
	eq(chan(d3).usable(names[1]), false, "with DEAD_LIFE = 7 days it is still no start")
	eq(chan(d3).current(), names[2], "LIVE stays on name 2")
	ok(until_(w, 2400, function() return on(d3, 1) end) ~= nil, "a look down tries it and her echo there moves her" .. why(d3))
	eq(chan(d3).state().dead[names[1]:lower()], nil, "alive again: no longer written dead")
	CHK.DEAD_LIFE = nil
	local saved3 = w:logout(d3)
	saved3.Wuber.chanCycle.worlds[world].dead[names[1]:lower()] = d2.env.GetServerTime() - 8 * 86400
	local d4 = openDriver(w, ANITA, { saved = saved3 })
	w:advance(2400)
	eq(d4.W.CHANNEL, names[2], "DEAD_LIFE unset: never tried, not even by a look down")
	T.clean(w)
end)

test("channel cycle 265 B14 v3: an owner who lets every driver speak and then mutes them all, on three names in an hour: no dead name, no strike, no pause", function()
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
	local d2 = openDriver(w, BEA)
	for i = 1, 3 do
		w:advance(90)
		local name = chan(d).Name(i)
		w:muteChannel(name, d)
		w:muteChannel(name, d2)
		ok(until_(w, DIES, function() return chan(d).skipped(name) and chan(d2).skipped(name) end) ~= nil, "name " .. i .. " skipped by both")
	end
	for _, c in ipairs({ d, d2 }) do
		eq(deadCount(c), 0, c.player.name .. ": no dead name")
		eq(chan(c).status().kills24, 0, c.player.name .. ": no strike")
		eq(chan(c).status().paused, false, c.player.name .. ": no pause")
		eq(c.W.CHANNEL, chan(c).Name(4), c.player.name .. ": speaking on name 4")
	end
	T.clean(w)
end)

test("channel cycle 265 B14 v3: the PC clock put forward a day in mid-pause: still paused (server time)", function()
	local w = cycWorld(3)
	local d = openDriver(w, ANITA)
	chan(d).state().pausedUntil = d.env.GetServerTime() + 86400
	w:advance(10)
	eq(chan(d).status().paused, true, "paused")
	w:skipPcClock(2 * 86400)
	w:advance(10)
	eq(chan(d).status().paused, true, "the PC clock two days on: still paused")
	eq(d.W.OnNetwork(), false, "on no channel")
	T.clean(w)
end)

test("channel cycle 265 B15 v4: the netreport's counters exist and count; no names of players", function()
	local w = cycWorld(1)
	local d = deadOn(openDriver(w, ANITA))
	w:advance(60)
	w:disableChannel(d.W.CHANNEL)
	ok(until_(w, DIES, function() return deadCount(d) == 1 end) ~= nil, "a dead name")
	chan(d).lock(chan(d).Name(3), "password")
	local st = chan(d).status()
	for _, k in ipairs({ "lookDowns", "lookDownsMoved", "looksRefused", "looksTook", "testsUnsent", "testSends", "silent", "locks", "doubts",
		"controlsPassed", "controlsFailed", "outages", "signs", "sent", "capped", "throttled", "dirtySent" }) do
		ok(type(st[k]) == "number", "counter " .. k)
	end
	ok(type(st.skips) == "table" and st.skips.lock >= 1 and type(st.skips.silent) == "number" and type(st.skips.refused) == "number", "skips by kind")
	eq(st.fastForwards, nil, "no fast-forward any more")
	ok(st.testSends >= 4 and st.looksRefused >= 1, "they count")
	eq(st.catchups, nil, "catch-ups are gone")
	eq(st.stopped, nil, "no 'stopped for the session'")
	ok(type(st.deadOldestDays) == "number", "the age of the oldest dead name in days")
	local line = chan(d).statusLine()
	ok(not line:find(ANITA, 1, true), "no player's name in the line")
	T.clean(w)
end)

-- (moderation facts, in game 13 Dec 2026: two accounts, three Auto check runs) What the game tells a player who is kicked,
-- banned or locked out of a name of ours: 1. a kick and a ban give the victim NO notice and no event; GetChannelName keeps
-- the id; sends are taken and never echo; leave and join can do nothing for minutes. 2. a password: CHANNEL_PASSWORD_REQUEST
-- and WRONG_PASSWORD on the joiner, StaticPopup "CHAT_CHANNEL_PASSWORD" hidden at once. 3. CHK.DEAD_ON off. 4. no ChannelMute.
local function slots(c) return c.W.Mod("Net.ChannelSlots") end

-- A kick or a ban as the victim's client saw it in game (13 Dec 2026): no event at all; her entry stays in the list
-- (GetChannelList, GetChannelName keep it); her sends are taken (0) and never arrive or echo; her leaves (and joins)
-- of it do nothing for secs (math.huge: until lift()). retryKeeps: each leave tried meanwhile starts the secs again.
-- Returns the times of her leave calls of that name, and lift(): the game lets go of her from now on.
local function stuckKick(w, c, name, secs, retryKeeps)
	local entry
	for _, ch in ipairs(c.player.channels) do if ch.name:lower() == name:lower() then entry = ch end end
	assert(entry, "she is in " .. name)
	entry.deaf = true
	local until0 = w.time + secs
	local sch = w.channels[name:lower()]
	if sch then sch.members[c] = nil end
	local leaves = {}
	local real = w.leaveChannel
	function w.leaveChannel(self, client, cname)
		if client == c and type(cname) == "string" and cname:lower() == name:lower() and inList(c, name) then
			leaves[#leaves + 1] = self.time
			if self.time < until0 then
				if retryKeeps then until0 = self.time + secs end
				return -- (nothing: no YOU_LEFT, the id stays)
			end
		end
		return real(self, client, cname)
	end
	return leaves, function() until0 = w.time end
end

local function countFrom(list, t0, t1)
	local n = 0
	for _, at in ipairs(list) do if at >= t0 and (not t1 or at < t1) then n = n + 1 end end
	return n
end

test("channel cycle 265 moderation facts (in game 13 Dec) 1: a kick or ban tells the victim nothing: her missing echo alone moves her to NEXT, the stuck name is only looked at again, never counted live, and keeps its slot", function()
	for seed = 1, 2 do
		local w = cycWorld(seed)
		local d = openDriver(w, ANITA)
		w:advance(60)
		local first = d.W.CHANNEL
		local firstPlace = chan(d).indexOf(first)
		local kickAt = w.time
		local leaves = stuckKick(w, d, first, math.huge)
		local signAt, onNextAt, placeSaid, three = nil, nil, false, false
		local took = until_(w, 400, function()
			if not signAt and chan(d).status().doubts >= 1 then signAt = w.time end
			if signAt and not onNextAt and on(d, 2) then onNextAt = w.time end
			-- (after her sign: her D's place and her table's header never name the stuck name)
			if signAt and (slots(d).place() == firstPlace or d.W.ChannelPlaceFlag() == tostring(firstPlace)) then placeSaid = true end
			if ourJoined(d) > 2 then three = true end
			return chan(d).skipped(first)
		end)
		ok(signAt ~= nil and signAt - kickAt <= 75, "seed " .. seed .. ": the missing echo is a sign within 75 s of the kick (" .. tostring(signAt and signAt - kickAt) .. " s)")
		ok(onNextAt ~= nil and onNextAt - signAt <= 10, "seed " .. seed .. ": speaking on NEXT within 10 s of the sign (" .. tostring(onNextAt and onNextAt - signAt) .. " s)")
		ok(took ~= nil, "seed " .. seed .. ": the stuck name is skipped (" .. tostring(took) .. " s)")
		ok(not placeSaid, "seed " .. seed .. ": after the sign she never names the stuck name as her place")
		local skipAt = w.time
		local joins = 0
		local realJoin = w.joinChannel
		function w.joinChannel(self, client, cname)
			if client == d and type(cname) == "string" and cname:lower() == first:lower() then joins = joins + 1 end
			return realJoin(self, client, cname)
		end
		local skipLeft, looks0 = chan(d).skipLeft(first), chan(d).status().lookDowns
		ok(skipLeft >= 1700, "seed " .. seed .. ": skipped for its 30 minutes (" .. skipLeft .. " s)")
		-- (2.9.11: nothing but a look back goes there meanwhile, after 90 s, then 3 minutes, then every 5: most riders are there,
		-- Net.Channels CHK.LOOK_BACK. The game never let go of her here, so every look stays silent)
		local live = false
		until_(w, 1700, function()
			if ourJoined(d) > 2 then three = true end
			local st = chan(d).status()
			if (st.live or ""):lower() == first:lower() or (chan(d).current() or ""):lower() == first:lower() then live = true end
			for _, p in ipairs((slots(d).plan())) do if p.name:lower() == first:lower() then live = true end end
			return false
		end)
		local looks = chan(d).status().lookDowns - looks0
		ok(looks >= 1 and looks <= 6, "seed " .. seed .. ": looked at again, at most six times (" .. looks .. ")")
		eq(countFrom(leaves, skipAt) <= 2 + 3 * looks, true, "seed " .. seed .. ": left at most twice, and three times a look (" .. countFrom(leaves, skipAt) .. " leaves; " .. #leaves .. " since the kick)")
		eq(joins <= looks, true, "seed " .. seed .. ": joined for a look only (" .. joins .. ")")
		ok(not live, "seed " .. seed .. ": never her LIVE, her current name or a name of her plan while skipped")
		ok(inList(d, first), "seed " .. seed .. ": still listed by the client (the game never let her out)")
		ok(not three, "seed " .. seed .. ": it keeps its slot: never a third name of ours beside it")
		eq(on(d, 2), true, "seed " .. seed .. ": still speaking on name 2")
		eq(#chan(d).status().dead, 0, "seed " .. seed .. ": nothing dead")
		T.clean(w)
	end
end)

test("channel cycle 265 moderation facts (in game 13 Dec) 1: a kicked name the game lets go of later is left by her next allowed leave (one retry in its skip time, else at its end); its slot is free only once it is out of the list", function()
	local w = cycWorld(4)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local first = d.W.CHANNEL
	local before = ourJoined(d)
	local leaves, lift = stuckKick(w, d, first, math.huge)
	ok(until_(w, 400, function() return chan(d).skipped(first) end) ~= nil, "skipped")
	ok(inList(d, first), "still listed after the leaves of the doubt")
	eq(ourJoined(d), before + 1, "the stuck name holds a slot beside the name she speaks on")
	local skipAt, skipLeft = w.time, chan(d).skipLeft(first)
	lift() -- (the game lets go of her now: her next leave works)
	local out = until_(w, skipLeft + chan(d).CHK.STUCK_RETRY + 60, function() return not inList(d, first) end)
	ok(out ~= nil, "out of the list by her next allowed leave (" .. tostring(out) .. " s after the skip; " .. #leaves .. " leaves)")
	ok(countFrom(leaves, skipAt, skipAt + skipLeft) <= 2, "at most two leaves in the skip time (" .. countFrom(leaves, skipAt, skipAt + skipLeft) .. ")")
	-- (the skip is over by now: her look down may take name 1 back, so NEXT is name 2 or 3)
	ok(until_(w, 180, function() return not inList(d, first) and ourJoined(d) == before end) ~= nil, "then she holds what she held before the kick, without the stuck name" .. why(d))
	ok(on(d, 1) or on(d, 2), "speaking on name 1 or 2" .. why(d))
	T.clean(w)
end)

test("channel cycle 265 moderation facts (in game 13 Dec) 2: a password is CHANNEL_PASSWORD_REQUEST and WRONG_PASSWORD on the joiner: a lock on the 30 min / 2 h / 8 h ladder, never dead; the dialog CHAT_CHANNEL_PASSWORD is hidden only for a name of her own walk", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 20)
	eq(chan(d).CHK.PASSWORD.event, "CHANNEL_PASSWORD_REQUEST", "the event measured in game")
	eq(chan(d).CHK.PASSWORD.dialog, "CHAT_CHANNEL_PASSWORD", "the dialog measured in game")
	eq(chan(d).CHK.LOCK_NOTICES.notice.WRONG_PASSWORD, "password", "WRONG_PASSWORD is a lock")
	local n2 = chan(d).Name(2)
	-- a Wuber-like name of the other faction's walk is not one of hers: its dialog stays
	local f = d.W.Faction and d.W.Faction() or "Horde"
	local otherWalk = chan(d).Name(3, (f == "Alliance" or f == "A") and "H" or "A")
	ok(chan(d).indexOf(otherWalk) == nil, "the other faction's name is not in her walk")
	for _, c in ipairs({ d, r }) do
		for _, other in ipairs({ "MyGuildChat", otherWalk }) do
			c.env.StaticPopup_Show("CHAT_CHANNEL_PASSWORD", nil, nil, other)
			c:fire("CHANNEL_PASSWORD_REQUEST", other)
			w:advance(0.2)
			ok(c.popups["CHAT_CHANNEL_PASSWORD"] ~= nil, c.player.name .. ": the dialog of " .. other .. " stays")
			c.popups["CHAT_CHANNEL_PASSWORD"] = nil
		end
		c.env.StaticPopup_Show("CHAT_CHANNEL_PASSWORD", nil, nil, n2)
		c:fire("CHANNEL_PASSWORD_REQUEST", n2)
		c:fire("CHAT_MSG_CHANNEL_NOTICE", "WRONG_PASSWORD", "", "", n2, "", "", 0, 0, n2)
		w:advance(0.2)
		eq(c.popups["CHAT_CHANNEL_PASSWORD"], nil, c.player.name .. ": ours is hidden at once")
	end
	eq(chan(d).skipped(n2), true, "a lock for the driver")
	ok(chan(d).skipLeft(n2) > 1700 and chan(d).skipLeft(n2) <= 1800, "30 minutes first")
	eq(#chan(d).status().dead, 0, "never dead")
	eq(chan(r).lockWait(n2), 1800, "the rider's ladder: 30 minutes")
	eq(chan(r).lockWait(n2), 7200, "then 2 h")
	eq(chan(r).lockWait(n2), 28800, "then 8 h")
	T.clean(w)
end)

test("channel cycle 265 moderation facts (in game 13 Dec) 3: no notice names a ban or a kick for the victim: CHK.DEAD_ON is off and a name refused at the last look is skipped, never written dead", function()
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
	eq(chan(d).CHK.DEAD_ON, false, "dead names are switched off")
	w:advance(60)
	local first = d.W.CHANNEL
	w:disableChannel(first)
	ok(until_(w, 400, function() return chan(d).skipped(first) end) ~= nil, "the refused name is skipped")
	w:advance(60)
	eq(#chan(d).status().dead, 0, "nothing written dead")
	eq(next(chan(d).state().dead), nil, "the saved table has no dead name")
	eq(chan(d).status().kills24, 0, "no strike")
	T.clean(w)
end)

test("channel cycle 265 moderation facts (in game 13 Dec) 4: no ChannelMute in this client: a MUTED notice or a mute naming her is no lock", function()
	local w = cycWorld(1)
	local d = openDriver(w, ANITA)
	w:advance(60)
	local first = d.W.CHANNEL
	local C = chan(d)
	eq(C.CHK.LOCK_NOTICES.notice.MUTED, nil, "no MUTED kind")
	eq(C.CHK.LOCK_NOTICES.user.PLAYER_MUTED, nil, "no PLAYER_MUTED kind")
	eq(C.CHK.LOCK_NOTICES.user.SET_MUTE, nil, "no SET_MUTE kind")
	d:fire("CHAT_MSG_CHANNEL_NOTICE", "MUTED", "", "", first, "", "", 0, 0, first)
	d:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "PLAYER_MUTED", ANITA, "", first, "Owner", "", "", 0, 0, first)
	w:advance(2)
	eq(C.skipped(first), false, "not skipped")
	eq(C.status().locks, 0, "no lock")
	eq(d.W.CHANNEL, first, "still on her name")
	T.clean(w)
end)
