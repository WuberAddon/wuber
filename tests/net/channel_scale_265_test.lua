-- The LIVE channel's scale guard (2.6.5, Net.ChannelScale; the maintainer wants Wuber to scale to a million users): the
-- channel traffic of one world stays bounded whatever the number of drivers. The scene plays 30, 300 and 3,000 drivers
-- in one world with the module's own rules (Mod.decide, Mod.everyFor): each driver opens in the first 10 minutes, changes
-- (place, state, full) about every 15 minutes, hears every message one second after it went (all at once: no driver
-- sees another's message of the same second), counts the last minute and the drivers heard. Assumed game behaviour
-- (measured 13 Dec 2026): every member hears every message; a sender's own burst cap (10, then 1 a second) is never
-- reached here. What it cannot prove: the real kill trigger, real latency, real numbers of drivers per world.
-- Also: the interval a D carries and the time a rider keeps such a row, the weighted shuffle of whom to ask, the D's size.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, ANITA = T.TESTCHAR, T.ANITA

-- One world of n drivers for minutes; returns per-minute LIVE counts, change delays, and rows a listener would drop.
local function play(Mod, n, minutes, seed)
	math.randomseed(seed)
	local K = Mod.K
	local d = {}
	for i = 1, n do
		d[i] = { openAt = math.random() * 600, open = false, pending = false, deferUntil = 0, nextStill = math.huge,
			changeAt = nil, lastSent = nil, every = K.FLOOR }
	end
	local heard = {}      -- send times (whole seconds), oldest first
	local heardBy = {}    -- driver -> last time heard (for "drivers heard")
	local inFlight = {}   -- this second's messages: heard from the next second on
	local perMin, delays, drops = {}, {}, 0
	local head = 1
	local CHANGE_P = 1 / 900
	for t = 0, minutes * 60 - 1 do
		for _, m in ipairs(inFlight) do
			heard[#heard + 1] = t - 1
			heardBy[m] = t - 1
		end
		inFlight = {}
		while heard[head] and heard[head] <= t - 60 do head = head + 1 end
		local rate = #heard - head + 1
		local known = 0
		for _, at in pairs(heardBy) do if t - at <= K.DRIVERS_WINDOW then known = known + 1 end end
		local every = Mod.everyFor(known + 1, rate)
		for i = 1, n do
			local x = d[i]
			if not x.open and t >= x.openAt then x.open, x.pending, x.changeAt = true, true, t end
			if x.open then
				if not x.pending and math.random() < CHANGE_P then x.pending, x.changeAt = true, t end
				if t >= x.deferUntil and (x.pending or t >= x.nextStill) then
					local wait = Mod.decide(rate, x.pending, math.random())
					if wait == 0 then
						inFlight[#inFlight + 1] = i
						perMin[math.floor(t / 60)] = (perMin[math.floor(t / 60)] or 0) + 1
						if x.pending and x.changeAt then delays[#delays + 1] = t - x.changeAt end
						if x.lastSent and t - x.lastSent > x.every * K.TTL_TIMES + K.TTL_PAD then drops = drops + 1 end
						x.pending, x.changeAt, x.lastSent, x.every = false, nil, t, every
						x.nextStill = t + every * (1 + (math.random() * 2 - 1) * K.JITTER)
					else
						x.deferUntil = t + wait
					end
				end
			end
		end
	end
	return perMin, delays, drops
end

local function stats(list)
	table.sort(list)
	if #list == 0 then return 0, 0, 0 end
	return list[math.floor((#list + 1) / 2)], list[math.max(1, math.floor(#list * 0.9))], list[#list]
end

-- (failing first: before the guard every driver beaconed once a minute, so LIVE carried about n messages a minute)
test("channel scale 265: 30, 300 and 3,000 drivers in one world: messages a minute on LIVE stay flat", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	local rows, peak = {}, {}
	for _, n in ipairs({ 30, 300, 3000 }) do
		local perMin, delays, drops = play(Mod, n, 40, 7)
		local counts = {}
		for m = 15, 39 do counts[#counts + 1] = perMin[m] or 0 end
		local med, p90, top = stats(counts)
		local dMed, dP90 = stats(delays)
		peak[n] = top
		rows[#rows + 1] = ("%d drivers: LIVE a minute median %d, p90 %d, peak %d; change delay median %ds, p90 %ds; rows dropped %d")
			:format(n, med, p90, top, dMed, dP90, drops)
		ok(top <= 45, n .. " drivers: at most 45 a minute (" .. rows[#rows] .. ")")
		if n <= 300 then
			eq(drops, 0, n .. " drivers: no listener drops a driver's row (" .. rows[#rows] .. ")")
			ok(dMed <= 10, n .. " drivers: a change goes within 10 s for half the changes (" .. rows[#rows] .. ")")
		end
	end
	ok(peak[3000] <= peak[300] * 1.5 + 5, "3,000 drivers no busier than 300 (" .. table.concat(rows, "; ") .. ")")
	print("    " .. table.concat(rows, "\n    "))
	T.clean(w)
end)

test("channel scale 265: the interval grows with the drivers and the traffic heard, from 5 minutes to 6 hours at most", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	eq(Mod.everyFor(1, 0), 300, "alone: 5 minutes")
	eq(Mod.everyFor(30, 5), 300, "30 drivers: 5 minutes")
	eq(Mod.everyFor(300, 10), 3000, "300 drivers: 50 minutes")
	eq(Mod.everyFor(100000, 10), 21600, "never past 6 hours")
	eq(Mod.everyFor(10, 40), 600, "a busy channel: longer")
	eq(Mod.decide(5, true, 0.5), 0, "a change on a quiet channel goes at once")
	ok(Mod.decide(35, true, 0.5) >= 2, "a change on a busy channel waits")
	ok(Mod.decide(25, false, 0.5) > 0, "'still here' waits from 20 a minute")
	eq(Mod.decide(0, false, 0.9), 0, "'still here' on a quiet channel goes")
	T.clean(w)
end)

test("channel scale 265: a D heard on LIVE keeps its row for 2.5 intervals while the rider is on the network, never by whisper alone", function()
	local w = T.newWorld({ seed = 2 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 60)
	T.goOnline(d)
	local key = r.W.Key(ANITA)
	local got = nil
	for _ = 1, 240 do
		w:advance(0.5)
		if r.W.drivers[key] then got = r.W.drivers[key] break end
	end
	ok(got ~= nil, "heard")
	ok(got and got.every and got.every >= 300, "the D said its interval (" .. tostring(got and got.every) .. ")")
	ok(got and got.chanAt ~= nil, "heard on a channel")
	local S = r.W.Mod("Net.ChannelScale")
	local t = got.chanAt
	eq(S.lives(got, t + got.every * 2.5 + 30), true, "alive inside 2.5 intervals")
	eq(S.lives(got, t + got.every * 2.5 + 120), false, "gone after")
	-- the driver goes quiet for 12 minutes (no change): the rider still lists her (today's rule would drop her at 150 s)
	local missing = 0
	for _ = 1, 72 do
		w:advance(10)
		if not r.W.drivers[key] then missing = missing + 1 end
	end
	eq(missing, 0, "listed for 12 quiet minutes")
	-- channel messages of the driver: at most one every 5 minutes when nothing changes
	local times = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "CHANNEL" and e.result == 0 then times[#times + 1] = e.at end
	end
	local close = 0
	for i = 2, #times do if times[i] - times[i - 1] < 290 then close = close + 1 end end
	ok(close <= 1, "at most one D closer than 5 minutes to the one before (the first after opening) (" .. close .. ")")
	T.clean(w)
end)

test("channel scale 265: whom to ask is a weighted shuffle: a long-running driver about 2x as often first, never always", function()
	local w = T.newWorld({ seed = 3 })
	local c = T.rider(w, TESTCHAR)
	c.W.drivers["long"] = { key = "long", longRun = true }
	c.W.drivers["short"] = { key = "short" }
	local first = 0
	for _ = 1, 10000 do
		if c.W.AskWeightKey("long") < c.W.AskWeightKey("short") then first = first + 1 end
	end
	local share = first / 10000
	ok(share > 0.6 and share < 0.73, "the long-running driver first about 2 in 3 times (" .. share .. ")")
	c.W.drivers["long"], c.W.drivers["short"] = nil, nil
	T.clean(w)
end)

test("channel scale 265: a D with fields 27 and 28 and the longest note stays within 250 bytes", function()
	local w = T.newWorld({ seed = 1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, ANITA)
	T.settle(w, 60)
	d.W.Mod("Net.ChannelScale").K.LONG_RUN = 0
	if d.W.DriverList and d.W.DriverList.SetNote then d.W.DriverList.SetNote(string.rep("x", 60)) end
	T.goOnline(d)
	w:advance(10)
	local seen = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and (e.text or ""):match("^D") then
			seen = seen + 1
			ok(#e.text <= 250, "D of " .. #e.text .. " bytes")
		end
	end
	ok(seen > 0, "a D went")
	local f = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "CHANNEL" and (e.text or ""):match("^D") then
			for v in (e.text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
			break
		end
	end
	ok(#f >= 29 and tonumber(f[29]) ~= nil, "field 27 (after the kind and proto) is the interval (" .. tostring(f[29]) .. ")")
	eq(f[30], "1", "field 28 says long-running")
	d.W.Mod("Net.ChannelScale").K.LONG_RUN = 10800
	T.clean(w)
end)

-- Field 26 of a whispered D is the order number of Net.Transport (out-of-order whispers); this module's fields 27 and 28
-- come after it, so a numbered D with them still carries its number.
test("channel scale 265: a whispered D with fields 27 and 28 still gets its order number in field 26", function()
	local w = T.newWorld({ seed = 1 })
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 20)
	local f = { "Ratchet", 1413, 500, 500, 50000, ANITA, "open", 1, 4, "H", "2.6.5", "", "", "0", "", "1" }
	for i = 17, 25 do f[i] = "" end
	f[26], f[27], f[28] = "", "300", "1"
	d.W.SendTo(TESTCHAR, "D", unpack(f, 1, 28))
	d.W.SendTo(TESTCHAR, "D", unpack(f, 1, 28))
	w:advance(5)
	local texts = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "WHISPER" and (e.text or ""):match("^D") then texts[#texts + 1] = e.text end
	end
	ok(#texts >= 2, "two whispered D went (" .. #texts .. ")")
	local parts = {}
	for v in ((texts[2] or "") .. "~"):gmatch("(.-)~") do parts[#parts + 1] = v end
	eq(parts[28], "1", "the second D has its number in field 26")
	eq(parts[29], "300", "and its interval still in field 27")
	T.clean(w)
end)
