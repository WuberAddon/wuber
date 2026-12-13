-- The hidden channel's name walk (2.6.5, Net.Channels; the maintainer's decision of 13 Dec 2026: small channels, cycled
-- automatically). Every client computes the same list of names; a name the game disables is dead for good and the walk
-- moves to the next; two names dead within 24 h trip the circuit breaker (channels off until the next version); the channel
-- has its own small budget and a throttled channel message is dropped, never held in front of a whisper; with the channel
-- gone the network is the whisper network (the floor). Nothing is said in chat and the channels stay out of chat windows.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.BEA

local function cycWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle = true
	return w
end

local function chan(c) return c.W.Mod("Net.Channels") end

-- Steps the world until fn() is true or limit seconds pass; returns the seconds it took (nil: never).
local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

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
test("channel cycle 265: every client computes the same names; WuberNet is never joined; all meet on the first name", function()
	for seed = 1, 3 do
		local w = cycWorld(seed)
		local d = T.driver(w, ANITA)
		local dj = watchJoins(w, d)
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 10)
		local r2 = T.rider(w, BOB) -- (a later login)
		T.settle(w, 15)
		T.goOnline(d)
		local names = chan(d).Names()
		ok(#names >= 6, "seed " .. seed .. ": a list of names (" .. #names .. ")")
		for _, c in ipairs({ r, r2 }) do
			eq(table.concat(chan(c).Names(), ","), table.concat(names, ","), "seed " .. seed .. ": the same list on every client")
		end
		for i = 2, #names do ok(names[i] ~= names[i - 1], "different names") end
		for _, c in ipairs({ d, r, r2 }) do
			eq(c.W.CHANNEL, names[1], "seed " .. seed .. ": " .. c.player.name .. " is on the first name")
			eq(c.W.OnNetwork(), true, "seed " .. seed .. ": " .. c.player.name .. " joined it")
			ok(not inList(c, "WuberNet"), "seed " .. seed .. ": WuberNet is not in the list")
		end
		eq(#(dj["wubernet"] or {}), 0, "seed " .. seed .. ": the old name was never joined")
		ok(until_(w, 90, function() return hears(r, d) and hears(r2, d) end) ~= nil, "seed " .. seed .. ": both riders hear the driver there")
		T.clean(w)
	end
end)

test("channel cycle 265: the game disables the name: every client walks to the same next name and they hear each other again", function()
	for seed = 1, 4 do
		local w = cycWorld(seed)
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		local r2 = T.rider(w, BOB)
		T.settle(w, 20)
		T.goOnline(d)
		ok(until_(w, 90, function() return hears(r, d) end) ~= nil, "seed " .. seed .. ": heard on the first name")
		local first = d.W.CHANNEL
		w:disableChannel(first)
		local took = until_(w, 120, function()
			return d.W.CHANNEL ~= first and r.W.CHANNEL == d.W.CHANNEL and r2.W.CHANNEL == d.W.CHANNEL
				and d.W.OnNetwork() and r.W.OnNetwork() and r2.W.OnNetwork()
		end)
		ok(took ~= nil, "seed " .. seed .. ": all three moved to one new name (" .. tostring(took) .. " s)")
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

test("channel cycle 265: a dead name is never joined again, in the session or after a new login", function()
	local w = cycWorld(2)
	local r = T.rider(w, TESTCHAR)
	local rj = watchJoins(w, r)
	T.settle(w, 20)
	local first = r.W.CHANNEL
	w:disableChannel(first)
	w:advance(30)
	local killedAt = w.time
	eq(r.W.CHANNEL, chan(r).Name(2), "moved on")
	w:advance(3 * 3600) -- (three hours: 2.6.5 alone tried a refused name again after 10 min, 30 min and every hour)
	eq(joinsAfter(rj, first, killedAt - 30 + 5), 0, "the dead name was not joined again in three hours")
	-- a new login of the same account keeps the dead list
	local saved = w:logout(r)
	local r2 = T.rider(w, TESTCHAR, { saved = saved })
	local rj2 = watchJoins(w, r2)
	T.settle(w, 30)
	eq(#(rj2[first:lower()] or {}), 0, "after a new login the dead name is not joined")
	eq(r2.W.CHANNEL, chan(r2).Name(2), "the new login goes straight to the living name")
	eq(r2.W.OnNetwork(), true, "and is in it")
	-- a name the game shows disabled in its own list is dead too (read before any send)
	ok(chan(r2).kill("wuberlift", "test") == true, "a kill of the current name")
	eq(chan(r2).kill("wuberlift", "test"), false, "the same name cannot die twice")
	eq(chan(r2).kill("General", "test"), false, "a name that is not ours is never touched")
	T.clean(w)
end)

test("channel cycle 265: circuit breaker: two names dead within 24 h switch channels off until the next version", function()
	local w = cycWorld(3)
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	local rj = watchJoins(w, r)
	T.settle(w, 20)
	T.goOnline(d)
	w:disableChannel(chan(r).Name(1))
	ok(until_(w, 60, function() return r.W.CHANNEL == chan(r).Name(2) and r.W.OnNetwork() end) ~= nil, "on the second name")
	w:disableChannel(chan(r).Name(2))
	w:advance(30)
	local st = chan(r).status()
	eq(st.breaker, true, "the breaker is on")
	eq(st.kills24, 2, "two kills counted")
	eq(r.W.OnNetwork(), false, "off the channel")
	eq(d.W.OnNetwork(), false, "the driver too")
	local at = w.time
	w:advance(2 * 3600)
	eq(#(rj[chan(r).Name(3):lower()] or {}), 0, "the third name is never tried while the breaker is on")
	local n = 0
	for _, list in pairs(rj) do for _, t in ipairs(list) do if t > at then n = n + 1 end end end
	eq(n, 0, "no channel join at all for two hours")
	ok(not r.W.net.warned and not d.W.net.warned, "nothing said in chat")
	-- the same version after a new login: still off; the next version: tries the third name
	local saved = w:logout(r)
	local r2 = T.rider(w, TESTCHAR, { saved = saved })
	T.settle(w, 30)
	eq(r2.W.OnNetwork(), false, "a new login of the same version stays off")
	saved = w:logout(r2)
	local r3 = T.rider(w, TESTCHAR, { saved = saved, version = "9.9.9" })
	T.settle(w, 30)
	eq(r3.W.CHANNEL, chan(r3).Name(3), "the next version walks on to the third name")
	eq(r3.W.OnNetwork(), true, "and joins it")
	T.clean(w)
end)

test("channel cycle 265: a kill older than 24 h does not count towards the breaker", function()
	local w = cycWorld(1)
	local epoch = T.H.EPOCH
	local r = T.rider(w, TESTCHAR, { saved = { Wuber = { chanCycle = { dead = { wuberride = epoch - 90000 }, kills = { epoch - 90000 } } } } })
	T.settle(w, 20)
	eq(r.W.CHANNEL, chan(r).Name(2), "the old dead name is skipped")
	w:disableChannel(chan(r).Name(2))
	w:advance(30)
	eq(chan(r).status().breaker, false, "one kill in 24 h: no breaker")
	eq(r.W.CHANNEL, chan(r).Name(3), "walked on to the third name")
	eq(r.W.OnNetwork(), true, "and in it")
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
	if not killMidway then
		for i = 1, #(chan(r).Names()) do w:disableChannel(chan(r).Name(i)) end -- (no channel at all, the whole evening)
	end
	T.settle(w, 20)
	T.goOnline(d)
	r.W.UI.Show("home") -- (the rider is looking: riders ask by whisper while their window is open)
	ok(until_(w, 240, function() return hears(r, d) end) ~= nil, "seed " .. seed .. ": the rider lists the driver")
	if killMidway then
		w:disableChannel(chan(r).Name(1))
		w:advance(40)
		w:disableChannel(chan(r).Name(2)) -- (the breaker: whispers only from here)
		w:advance(40)
		ok(chan(r).status().breaker, "seed " .. seed .. ": the breaker is on")
	else
		w:advance(80)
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
	T.settle(w, 20)
	w:disableChannel(chan(r).Name(1))
	w:advance(30)
	w:disableChannel(chan(r).Name(2))
	w:advance(30)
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
	ok(r.W.ChannelFilter(nil, nil, nil, nil, nil, "6. WuberNet"), "and the old name")
	T.clean(w)
end)
