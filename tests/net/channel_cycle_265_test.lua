-- The hidden channel's name walk (2.6.5, Net.Channels), judged against the network spec of 13 Dec 2026 (v2): rules B4, B5,
-- B8, B9, B14 and A12 (the walk, the budget, the driver's test of her name, dead is for good per world, the 24 h pause, the
-- outbox). Tests named "v2" are the spec's v2 lists; with one name at a time the control comes after the retries. Every
-- (region and realm type, faction) is its own world with its own walk; each walk starts with WuberNet, then the faction's
-- own names, computed the same way by every client. Only an open driver tests her name and writes anything down; a rider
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

-- An open driver who has heard her own message on her name (it is alive for her).
local function openDriver(w, name, opts)
	local d = T.driver(w, name, opts)
	T.settle(w, 40)
	T.goOnline(d)
	return d
end

test("channel cycle 265 walk: every client of a faction computes the same names; WuberNet first; the factions share only WuberNet", function()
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
		eq(names[1], "WuberNet", "seed " .. seed .. ": WuberNet first (old versions sit there)")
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
	for i = 2, 10000 do horde[chan(c).Name(i, "H"):lower()] = true end
	for i = 2, 10000 do
		local a = chan(c).Name(i, "A")
		if horde[a:lower()] then shared[#shared + 1] = a end
		if i < 50 then ok(chan(c).isName(a) and chan(c).isName(chan(c).Name(i, "H")), "ours: " .. a) end
	end
	eq(#shared, 0, "no name shared by the factions past WuberNet (" .. table.concat(shared, ",", 1, math.min(#shared, 5)) .. ")")
	ok(not chan(c).isName("General") and not chan(c).isName("WuberNetTest"), "names that are not ours")
	T.clean(w)
end)

test("channel cycle 265 B8 v2: LIVE really dead: never out of LIVE during the retries at 20, 40 and 80 s; then the control on the next name: dead, one strike; the rider writes nothing", function()
	for seed = 1, 3 do
		local w = cycWorld(seed)
		local r = T.rider(w, TESTCHAR)
		local d = openDriver(w, ANITA)
		ok(until_(w, 90, function() return hears(r, d) end) ~= nil, "seed " .. seed .. ": heard on the first name")
		local first = d.W.CHANNEL
		looking(r)
		local t0 = w.time
		w:disableChannel(first)
		local left, signAt
		local took = until_(w, DIES, function()
			if not signAt and chan(d).status().doubts >= 1 then signAt = w.time end
			if signAt and not left and not (inList(d, first) and d.W.CHANNEL == first) then left = w.time - signAt end
			return on(d, 2) and deadCount(d) == 1
		end)
		ok(took ~= nil, "seed " .. seed .. ": the driver speaks on the second name and the first is dead (" .. tostring(took) .. " s)")
		ok(left ~= nil and left >= 140, "seed " .. seed .. ": never out of LIVE before the third test (left " .. tostring(left) .. " s after the sign)")
		local after = signAt and took and (t0 + took - signAt)
		ok(after ~= nil and after <= 200, "seed " .. seed .. ": dead about 150 s after the first sign (" .. tostring(after) .. " s)")
		ok(chan(d).status().tests >= 3, "seed " .. seed .. ": three tests in place (" .. chan(d).status().tests .. ")")
		ok(chan(d).status().controlsPassed >= 1, "seed " .. seed .. ": the control passed")
		ok(not inList(d, first), "seed " .. seed .. ": the dead name was left")
		eq(chan(d).status().kills24, 1, "seed " .. seed .. ": one strike (the name was alive for her)")
		eq(deadCount(r), 0, "seed " .. seed .. ": the rider wrote no dead name")
		eq(chan(r).status().kills24, 0, "seed " .. seed .. ": and no strike")
		ok(not d.W.net.warned and not r.W.net.warned, "seed " .. seed .. ": no line in chat")
		T.clean(w)
	end
end)

test("channel cycle 265 B8 v2: a refusal that passes is no death; none counts within 30 s of a loading screen; a ban is a lock, not a kill", function()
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
	ok(until_(w, 60, function() return on(d, 2) end) ~= nil, "the locked name is skipped this session: on the second name")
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

test("channel cycle 265 B8 B2: a full channel list (no join takes) marks nothing dead and stops after three names further", function()
	local w = cycWorld(2)
	local d = T.driver(w, ANITA)
	local realJoin = w.joinChannel
	local tried = {}
	function w.joinChannel(self, client, cname) -- (the game takes none of this character's joins and says nothing)
		if client == d then
			tried[#tried + 1] = { name = cname, at = self.time }
			return
		end
		return realJoin(self, client, cname)
	end
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(120)
	local names = {}
	for _, t in ipairs(tried) do names[t.name:lower()] = true end
	local distinct = 0
	for _ in pairs(names) do distinct = distinct + 1 end
	eq(distinct, 4, "the first name and three further (" .. distinct .. ")")
	for i = 2, #tried do ok(tried[i].at - tried[i - 1].at >= 4, "4 s apart at least") end
	eq(deadCount(d), 0, "no name marked dead")
	eq(chan(d).status().kills24, 0, "no strike")
	eq(chan(d).status().stopped, true, "no more joins this session")
	local n = #tried
	w:advance(3600)
	eq(#tried, n, "no join in the hour after")
	eq(d.W.CHANNEL, chan(d).Name(1), "W.CHANNEL back on the first name")
	ok(not d.W.net.warned, "nothing said in chat")
	w.joinChannel = realJoin
	T.clean(w)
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
	local d = openDriver(w, ANITA)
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
	w:disableChannel("WuberNet", function(c)
		return (c.player.faction or "Horde") == "Horde" and c.realm == EU
	end)
	local hEU = T.driver(w, ANITA, { realm = EU })
	local aEU = T.driver(w, BOB, { realm = EU, faction = "Alliance" })
	local hUS = T.driver(w, BEA, { realm = US })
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
	eq(chan(hEU).status().kills24, 0, "EU-PvE Horde: WuberNet was never alive for it: no strike")
	ok(until_(w, DIES, function() return deadCount(hEU) == 1 end) ~= nil, "EU-PvE Horde: WuberNet dead by its own test, tested beside name 2")
	eq(hEU.W.CHANNEL, chan(hEU).Name(2), "EU-PvE Horde: still speaking on name 2")
	w:advance(300)
	eq(aEU.W.CHANNEL, "WuberNet", "EU-PvE Alliance stays on its live WuberNet")
	eq(hUS.W.CHANNEL, "WuberNet", "US-PvP Horde on its live WuberNet")
	eq(aEU.W.OnNetwork() and hUS.W.OnNetwork(), true, "both in it")
	w.disabledChannels["wubernet"] = function(c)
		return (c.player.faction or "Horde") == "Horde"
	end
	for _, ch in ipairs(hUS.player.channels) do if ch.name:lower() == "wubernet" then ch.deaf = true end end
	ok(until_(w, DIES, function() return on(hUS, 2) and deadCount(hUS) == 1 end) ~= nil, "US-PvP Horde: WuberNet died, LIVE = name 2")
	eq(chan(hUS).status().kills24, 1, "US-PvP Horde: one strike (it was alive)")
	eq(aEU.W.CHANNEL, "WuberNet", "EU-PvE Alliance untouched")
	eq(chan(aEU).status().kills24 + deadCount(aEU), 0, "nothing dead or counted in the Alliance world")
	T.clean(w)
end)

test("channel cycle 265 B9: a fresh driver in a world whose names 1-3 are dead ends on name 4 by her own test, with no strike and no pause", function()
	local w = cycWorld(1)
	local probe = T.rider(w, TESTCHAR)
	for i = 1, 3 do w:disableChannel(chan(probe).Name(i)) end
	local d = openDriver(w, ANITA)
	ok(until_(w, 4 * DIES, function() return on(d, 4) and deadCount(d) == 3 end) ~= nil, "on name 4, names 1-3 dead")
	eq(deadCount(d), 3, "names 1-3 dead for her")
	eq(chan(d).status().kills24, 0, "no strike: none was ever alive for her")
	eq(chan(d).status().paused, false, "not paused")
	T.clean(w)
end)

test("channel cycle 265 B14: three strikes in 24 h pause channels in that world for 24 h; then they resume by themselves with no login", function()
	local w = cycWorld(3)
	local d = openDriver(w, ANITA)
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
	saved.Wuber.chanCycle = { worlds = { [world] = { dead = { wubernet = old, [chan(d).Name(2):lower()] = old },
		kills = { old, old }, breaker = "2.6.5" } } }
	local d2 = openDriver(w, ANITA, { saved = saved })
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
	local d = openDriver(w, ANITA)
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

test("channel cycle 265 B8 v2 B14 v2: three passwords in a row: no dead name, no strike, no pause, whispers only this session", function()
	local w = cycWorld(1)
	local r = T.rider(w, TESTCHAR)
	local d = openDriver(w, ANITA)
	local dj = watchJoins(w, d)
	local names = chan(d).Names(5)
	for i = 2, 3 do password(w, names[i]) end
	password(w, names[1]) -- (on her LIVE too; then she is put out of it)
	w:leaveChannel(d, names[1])
	d:fire("CHANNEL_UI_UPDATE")
	local t0 = w.time
	ok(until_(w, 600, function() return chan(d).status().stopped end) ~= nil, "three locked names: no join this session")
	local st = chan(d).status()
	eq(st.locks, 3, "three locks")
	eq(deadCount(d), 0, "no dead name")
	eq(st.kills24, 0, "no strike")
	eq(st.paused, false, "no pause")
	eq(joinsAfter(dj, names[4], t0), 0, "the fourth name was not tried")
	local n = 0
	for _, list in pairs(dj) do n = n + #list end
	w:advance(1800)
	local n2 = 0
	for _, list in pairs(dj) do n2 = n2 + #list end
	eq(n2, n, "no join in the half hour after")
	eq(ourJoined(d), 0, "in no Wuber name")
	ok(not d.W.net.warned, "nothing said in chat")
	-- whispers carry her: the rider still lists her by whisper
	r.W.UI.Show("home")
	looking(r)
	ok(until_(w, 300, function() return hears(r, d) end) ~= nil, "the rider lists her by whisper")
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

test("channel cycle 265 B8 v2 B2: one free slot: the same verdicts, one name at a time (LIVE dies: dead with a strike; dead on arrival: dead, no strike)", function()
	-- LIVE really dies
	local w = cycWorld(2)
	local d = openDriver(w, ANITA)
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
	w2:disableChannel("WuberNet")
	local d2 = T.driver(w2, ANITA)
	T.settle(w2, 40)
	limitTo(d2, #d2.player.channels)
	T.goOnline(d2)
	local most2 = 0
	ok(until_(w2, DIES, function()
		most2 = math.max(most2, ourJoined(d2))
		return on(d2, 2) and deadCount(d2) == 1
	end) ~= nil, "WuberNet dead on arrival: dead, she speaks on the second name")
	eq(most2, 1, "never two Wuber names at once")
	eq(chan(d2).status().kills24, 0, "no strike: never alive for her")
	T.clean(w2)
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

test("channel cycle 265 B4 v2: on a live WuberNet, three riders asking every 20 s and a driver who changes her row every 10 s: never over 6 a minute, never more than 75 s without a D there", function()
	for seed = 1, 3 do
		local w = cycWorld(seed)
		local riders = { T.rider(w, TESTCHAR), T.rider(w, BOB), T.rider(w, BEA) }
		local d = openDriver(w, ANITA)
		eq(d.W.CHANNEL, "WuberNet", "seed " .. seed .. ": on WuberNet")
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
			if e.channel and e.channel:lower() == "wubernet" then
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
