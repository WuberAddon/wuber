-- The hidden channel's name walk (2.6.5, Net.Channels; the maintainer's decisions of 13 Dec 2026). Every (region and realm
-- type, faction) is its own channel world with its own walk; each world's list starts with WuberNet, then the faction's own
-- names, computed the same way by every client. A name is dead only when its dead signs hold through retries after 20, 40
-- and 80 s (a refusal that passes is no death); a dead name is never joined again and the walk moves on; more than two dead
-- names within 24 h trip the circuit breaker (channels off in that world until the next version); the channel has its own
-- small budget and a throttled channel message is dropped, never held in front of a whisper; with the channel gone the
-- network is the whisper network (the floor). Nothing is said in chat and the channels stay out of chat windows.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.BEA

local DIES = 400 -- s a disabled name may take to be given up (the retries 20 + 40 + 80 s, the dead signs, the rejoin)

local function cycWorld(seed)
	askers = {}
	local w = T.newWorld({ seed = seed })
	w.channelCycle = true
	return w
end

local function chan(c) return c.W.Mod("Net.Channels") end

-- Riders who are looking: they ask (W.Ping, a question on the channel) every 30 s while until_ runs. A rider who only
-- listens sends nothing on the channel, so it sees a dead name only when it next asks or logs in again.
local askers = {}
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

-- (failing first: before Net.Channels there was one name, WuberNet, and a refused name was tried again after 10 min)
test("channel cycle 265: every client of a faction computes the same names; WuberNet first; Horde and Alliance never share a name", function()
	for seed = 1, 3 do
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
		for i = 2, #names do ok(names[i] ~= names[i - 1], "different names") end
		for _, c in ipairs({ d, r, r2 }) do
			eq(c.W.CHANNEL, names[1], "seed " .. seed .. ": " .. c.player.name .. " is on the first name")
			eq(c.W.OnNetwork(), true, "seed " .. seed .. ": " .. c.player.name .. " joined it")
		end
		ok(until_(w, 90, function() return hears(r, d) and hears(r2, d) end) ~= nil, "seed " .. seed .. ": both riders hear the driver there")
		T.clean(w)
	end
	-- the two factions' walks: no name in common in 10,000 steps (past WuberNet), every one of them ours
	local w = cycWorld(1)
	local c = T.rider(w, TESTCHAR)
	local horde, shared = {}, {}
	for i = 2, 10000 do horde[chan(c).Name(i, "H"):lower()] = true end
	for i = 2, 10000 do
		local a = chan(c).Name(i, "A")
		if horde[a:lower()] then shared[#shared + 1] = a end
		if i < 50 then ok(chan(c).isName(a) and chan(c).isName(chan(c).Name(i, "H")), "ours: " .. a) end
	end
	eq(#shared, 0, "no name shared by the factions (" .. table.concat(shared, ",", 1, math.min(#shared, 5)) .. ")")
	ok(not chan(c).isName("General") and not chan(c).isName("WuberNetTest"), "names that are not ours")
	T.clean(w)
end)

test("channel cycle 265: the game disables the name: after the retries every client walks to the same next name and they hear each other again", function()
	for seed = 1, 4 do
		local w = cycWorld(seed)
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		local r2 = T.rider(w, BOB)
		T.settle(w, 40)
		T.goOnline(d)
		ok(until_(w, 90, function() return hears(r, d) end) ~= nil, "seed " .. seed .. ": heard on the first name")
		local first = d.W.CHANNEL
		looking(r, r2)
		w:disableChannel(first)
		local took = until_(w, DIES, function()
			return d.W.CHANNEL ~= first and r.W.CHANNEL == d.W.CHANNEL and r2.W.CHANNEL == d.W.CHANNEL
				and d.W.OnNetwork() and r.W.OnNetwork() and r2.W.OnNetwork()
		end)
		ok(took ~= nil, "seed " .. seed .. ": all three moved to one new name (" .. tostring(took) .. " s)")
		ok(took == nil or took >= 140, "seed " .. seed .. ": not before the retries at 20, 40 and 80 s (" .. tostring(took) .. " s)")
		eq(d.W.CHANNEL, chan(d).Name(2), "seed " .. seed .. ": the second name of the list")
		for _, c in ipairs({ d, r, r2 }) do ok(not inList(c, first), "seed " .. seed .. ": the dead name was left") end
		-- the rider hears the driver on the new name: a fresh beacon after the move
		r.W.drivers[r.W.Key(ANITA)] = nil
		local heard = until_(w, 120, function() return hears(r, d) end)
		ok(heard ~= nil, "seed " .. seed .. ": the rider hears the driver again (" .. tostring(heard) .. " s)")
		ok(not d.W.net.warned and not r.W.net.warned, "seed " .. seed .. ": no line in chat")
		T.clean(w)
	end
end)

test("channel cycle 265: a refusal that passes is no death: the name is kept, nothing counted", function()
	local w = cycWorld(2)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(20)
	local first = d.W.CHANNEL
	w:disableChannel(first)
	w:advance(25) -- (a moment after a loading screen, a hiccup: the game takes the name back)
	w.disabledChannels[first:lower()] = nil
	for _, c in ipairs({ d, r }) do
		for _, ch in ipairs(c.player.channels) do if ch.name:lower() == first:lower() then ch.deaf = nil end end
	end
	w:advance(600)
	for _, c in ipairs({ d, r }) do
		eq(c.W.CHANNEL, first, c.player.name .. " still on the first name")
		eq(c.W.OnNetwork(), true, c.player.name .. " in it")
		eq(chan(c).status().kills24, 0, c.player.name .. ": no kill counted")
	end
	-- a sign within 30 s of a loading screen is not counted at all
	r:fire("PLAYER_ENTERING_WORLD", false, true)
	eq(chan(r).sign(first, "refused"), false, "a refusal just after a loading screen does not count")
	-- a ban or a password is dead at once
	eq(chan(r).sign(first, "banned"), true, "a ban kills the name at once")
	eq(chan(r).status().kills24, 1, "and counts")
	T.clean(w)
end)

test("channel cycle 265: a dead name is never joined again, in the session or after a new login", function()
	local w = cycWorld(2)
	local r = T.rider(w, TESTCHAR)
	local rj = watchJoins(w, r)
	T.settle(w, 40)
	local first = r.W.CHANNEL
	looking(r)
	w:disableChannel(first)
	ok(until_(w, DIES, function() return r.W.CHANNEL == chan(r).Name(2) and r.W.OnNetwork() end) ~= nil, "moved on")
	local killedAt = w.time
	w:advance(3 * 3600) -- (three hours: 2.6.5 alone tried a refused name again after 10 min, 30 min and every hour)
	eq(joinsAfter(rj, first, killedAt), 0, "the dead name was not joined again in three hours")
	-- a new login of the same account keeps the dead list
	local saved = w:logout(r)
	local r2 = T.rider(w, TESTCHAR, { saved = saved })
	local rj2 = watchJoins(w, r2)
	T.settle(w, 30)
	eq(#(rj2[first:lower()] or {}), 0, "after a new login the dead name is not joined")
	eq(r2.W.CHANNEL, chan(r2).Name(2), "the new login goes straight to the living name")
	eq(r2.W.OnNetwork(), true, "and is in it")
	ok(chan(r2).kill(chan(r2).Name(2), "test") == true, "a kill of the current name")
	eq(chan(r2).kill(chan(r2).Name(2), "test"), false, "the same name cannot die twice")
	eq(chan(r2).kill("General", "test"), false, "a name that is not ours is never touched")
	T.clean(w)
end)

test("channel cycle 265: circuit breaker: more than two names dead within 24 h pause channels for 24 h, then they resume", function()
	local w = cycWorld(3)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	local rj = watchJoins(w, r)
	T.settle(w, 40)
	T.goOnline(d)
	looking(r)
	for i = 1, 2 do
		w:disableChannel(chan(r).Name(i))
		ok(until_(w, DIES, function() return r.W.CHANNEL == chan(r).Name(i + 1) and r.W.OnNetwork() end) ~= nil,
			"on name " .. (i + 1))
		eq(chan(r).status().breaker, false, "no breaker after " .. i .. " dead")
	end
	w:disableChannel(chan(r).Name(3))
	ok(until_(w, DIES, function() return chan(r).status().breaker end) ~= nil, "the breaker trips at the third")
	w:advance(10)
	eq(chan(r).status().kills24, 3, "three kills counted")
	eq(r.W.OnNetwork(), false, "off the channel")
	local at = w.time
	w:advance(2 * 3600)
	eq(#(rj[chan(r).Name(4):lower()] or {}), 0, "the fourth name is never tried while the breaker is on")
	local n = 0
	for _, list in pairs(rj) do for _, t in ipairs(list) do if t > at then n = n + 1 end end end
	eq(n, 0, "no channel join at all for two hours")
	ok(not r.W.net.warned and not d.W.net.warned, "nothing said in chat")
	-- a new login inside the 24 h: still paused; 24 h after the trip: the same version resumes on the fourth name by itself
	local saved = w:logout(r)
	local r2 = T.rider(w, TESTCHAR, { saved = saved })
	T.settle(w, 30)
	eq(r2.W.OnNetwork(), false, "a new login inside the 24 h stays paused")
	local s2 = chan(r2).state()
	ok(type(s2.breaker) == "number", "the trip's time is saved")
	s2.breaker = s2.breaker - 86400 -- (the day has passed)
	for i, at in ipairs(s2.kills) do s2.kills[i] = at - 86400 end
	ok(until_(w, 30, function() return r2.W.OnNetwork() end) ~= nil, "the pause ended: channels resume without a new version")
	eq(r2.W.CHANNEL, chan(r2).Name(4), "on the fourth name")
	eq(chan(r2).status().breaker, false, "the breaker is off again")
	T.clean(w)
end)

test("channel cycle 265: kills older than 24 h do not count towards the breaker", function()
	local w = cycWorld(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 20)
	local world = chan(r).world()
	local saved = w:logout(r)
	local old = T.H.EPOCH - 90000
	saved.Wuber.chanCycle = { worlds = { [world] = { dead = { wubernet = old, [chan(r).Name(2):lower()] = old },
		kills = { old, old } } } }
	local r2 = T.rider(w, TESTCHAR, { saved = saved })
	T.settle(w, 30)
	eq(r2.W.CHANNEL, chan(r2).Name(3), "the old dead names are skipped")
	looking(r2)
	w:disableChannel(chan(r2).Name(3))
	ok(until_(w, DIES, function() return r2.W.CHANNEL == chan(r2).Name(4) and r2.W.OnNetwork() end) ~= nil,
		"walked on to the fourth name and in it")
	eq(chan(r2).status().breaker, false, "one kill in 24 h: no breaker")
	T.clean(w)
end)

test("channel cycle 265: every world walks alone: EU PvE Horde dead, EU PvE Alliance alive, US PvP Horde alive at once", function()
	local w = cycWorld(2)
	local EU, US = "CAMWOW EU5 Realm 5 PvE", "CAMWOW US3 Realm 3 PvP"
	w:disableChannel("WuberNet", function(c)
		return (c.player.faction or "Horde") == "Horde" and c.realm == EU
	end)
	local hEU = T.rider(w, TESTCHAR, { realm = EU })
	local aEU = T.rider(w, BOB, { realm = EU, faction = "Alliance" })
	local hUS = T.rider(w, BEA, { realm = US })
	T.settle(w, 40)
	looking(hEU, aEU, hUS)
	ok(until_(w, DIES, function() return hEU.W.CHANNEL == chan(hEU).Name(2) and hEU.W.OnNetwork() end) ~= nil,
		"EU PvE Horde moved to its own second name")
	ok(chan(hEU).Name(2):find("H") ~= nil, "a Horde name (" .. chan(hEU).Name(2) .. ")")
	until_(w, 600, never) -- (all three keep asking: the live worlds hear their own echo)
	eq(aEU.W.CHANNEL, "WuberNet", "EU PvE Alliance stays on its live WuberNet")
	eq(hUS.W.CHANNEL, "WuberNet", "US PvP Horde stays on its live WuberNet")
	eq(aEU.W.OnNetwork() and hUS.W.OnNetwork(), true, "both in it")
	ok(chan(hEU).world() ~= chan(aEU).world() and chan(hEU).world() ~= chan(hUS).world(), "three worlds ("
		.. chan(hEU).world() .. ", " .. chan(aEU).world() .. ", " .. chan(hUS).world() .. ")")
	eq(chan(aEU).status().kills24 + chan(hUS).status().kills24, 0, "no kill in the other worlds")
	T.clean(w)
end)

-- (failing first: a throttled channel message was tried again up to ten times at the head of the queue, every whisper
-- waiting behind it)
test("channel cycle 265: a throttled channel message is dropped at once and never holds a whisper", function()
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
	-- the driver whispers the rider while its beacons are throttled: the whispers go at the usual pace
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
	ok(chan(d).status().throttled >= 1, "the throttle was counted (the channel slows down)")
	w.sendAddon = realSend
	T.clean(w)
end)

test("channel cycle 265: the channel's own budget: at most 6 channel messages in any minute, whatever the driver does", function()
	local w = cycWorld(4)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 20)
	T.goOnline(d)
	-- a driver going open and closed every 3 s for 2 minutes (each change wants a beacon at once)
	for _ = 1, 40 do
		d.W.Driver.SetOnline(false)
		w:advance(1.5)
		d.W.Driver.SetOnline(true)
		w:advance(1.5)
	end
	local times = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "CHANNEL" and (e.result == nil or e.result == 0) then times[#times + 1] = e.at end
	end
	local worst = 0
	for i = 1, #times do
		local n = 0
		for j = i, #times do if times[j] - times[i] < 60 then n = n + 1 end end
		if n > worst then worst = n end
	end
	ok(worst <= 6, "at most 6 channel messages in any rolling minute (" .. worst .. ")")
	ok(#times >= 3, "the channel was still used (" .. #times .. ")")
	ok(chan(d).status().capped >= 1, "the extra ones were dropped by the budget")
	T.clean(w)
end)

-- The floor: the channel switched off in the middle of an evening leaves the whisper network as it is without any channel.
-- Figures over the 10 minutes after the switch-off (or the same minutes of an evening with no channel at all): how often the
-- rider's list shows the driver, the driver's whispers, the rider's whispered questions.
local function floorFigures(seed, killMidway)
	local w = cycWorld(seed)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	-- (a driver the rider has seen before, so the whisper network knows whom to ask in both evenings)
	local stamp = r.env.time()
	r.W.db.seenDrivers = { [r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 } }
	if not killMidway then -- (no channel at all, the whole evening: every name of the walk refused)
		w:disableChannel("WuberNet")
		for i = 2, 40 do w:disableChannel(chan(r).Name(i)) end
	end
	T.settle(w, 20)
	T.goOnline(d)
	r.W.UI.Show("home") -- (the rider is looking: riders ask by whisper while their window is open)
	looking(r)
	ok(until_(w, 240, function() return hears(r, d) end) ~= nil, "seed " .. seed .. ": the rider lists the driver")
	if killMidway then
		for i = 1, 3 do w:disableChannel(chan(r).Name(i)) end -- (the walk dies three times: the breaker, whispers only)
		ok(until_(w, 3 * DIES, function() return chan(r).status().breaker and chan(d).status().breaker end) ~= nil,
			"seed " .. seed .. ": the breaker is on")
	else
		ok(until_(w, 3 * DIES, function() return chan(r).status().breaker and chan(d).status().breaker end) ~= nil,
			"seed " .. seed .. ": the breaker is on (no channel)")
	end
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
	ok(r.W.OnNetwork() == false and d.W.OnNetwork() == false, "seed " .. seed .. ": whispers only")
	T.clean(w)
	return { listed = shown / samples, dW = dW, rQ = rQ }
end

test("channel cycle 265: the floor: a channel killed mid-evening gives the whisper-only figures", function()
	local worse = {}
	for seed = 1, 4 do
		local base = floorFigures(seed, false)
		local killed = floorFigures(seed, true)
		local tag = ("seed %d: listed %.0f%% / %.0f%%, driver whispers %d / %d, rider questions %d / %d"):format(seed,
			killed.listed * 100, base.listed * 100, killed.dW, base.dW, killed.rQ, base.rQ)
		ok(base.listed >= 0.8, "whisper-only keeps the driver listed (" .. tag .. ")")
		if killed.listed < base.listed - 0.1 or killed.dW > base.dW * 1.3 + 5 or killed.rQ > base.rQ * 1.3 + 5 then
			worse[#worse + 1] = tag
		end
	end
	eq(#worse, 0, "after the kill no figure worse than whispers alone (killed / whisper-only: " .. table.concat(worse, "; ") .. ")")
end)

test("channel cycle 265: nothing visible: no chat line, every name of ours kept out of the chat windows", function()
	local w = cycWorld(1)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	looking(r)
	w:disableChannel(chan(r).Name(1))
	ok(until_(w, DIES, function() return r.W.CHANNEL == chan(r).Name(2) and r.W.OnNetwork() end) ~= nil, "on the second name")
	w:disableChannel(chan(r).Name(2))
	until_(w, DIES, never)
	local removed = {}
	for _, n in ipairs(r.removedChannels or {}) do removed[tostring(n):lower()] = true end
	ok(removed[chan(r).Name(1):lower()], "the first name was taken out of the chat windows")
	ok(removed[chan(r).Name(2):lower()], "the second too")
	local said = {}
	for _, line in ipairs(r.chatLines or {}) do
		local s = type(line) == "table" and tostring(line.text or line[1]) or tostring(line)
		if s:lower():find("channel") or s:lower():find("network") then said[#said + 1] = s end
	end
	eq(#said, 0, "no chat line about channels (" .. table.concat(said, " | ") .. ")")
	ok(r.W.ChannelFilter(nil, nil, nil, nil, nil, "7. " .. chan(r).Name(3)), "the chat filter hides every name of the walk")
	ok(r.W.ChannelFilter(nil, nil, nil, nil, nil, "6. WuberNet"), "and WuberNet")
	T.clean(w)
end)
