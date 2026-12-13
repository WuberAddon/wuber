-- A driver's D on the LIVE channel (2.6.5, Net.ChannelScale; the network spec of 13 Dec 2026, B3, B4, B6's row life, B7,
-- B12). The governor scene plays 30, 300 and 3,000 drivers in one world with the module's own rule (Mod.decide): each
-- driver opens in the first 10 minutes, changes (place, state, full) about every 15 minutes, says "still here" every
-- 5 minutes (moved by a tenth), hears every message one second after it went (all at once: no driver sees another's
-- message of the same second), counts the last minute on LIVE and the drivers heard. Assumed game behaviour (measured
-- 13 Dec 2026, EU-PvE): every member hears every message; a sender's own burst cap (10, then 1 a second) is never reached
-- here. What it cannot prove: the real kill trigger, real latency, real numbers of drivers per world.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, ANITA, BEA = T.TESTCHAR, T.ANITA, T.BEA

-- One world of n drivers for minutes; returns per-minute LIVE counts, change delays, and rows a listener would drop.
-- opts.editors: drivers 1..editors change every opts.editEvery s; opts.steady: the others never change (only "still
-- here"). Also returns the longest time any non-editor went without a D once open (B7 v2's floor).
local function play(Mod, n, minutes, seed, opts)
	opts = opts or {}
	math.randomseed(seed)
	local K = Mod.K
	local d = {}
	for i = 1, n do
		d[i] = { openAt = math.random() * 600, open = false, pending = false, deferUntil = 0, nextStill = math.huge,
			changeAt = nil, lastSent = nil, tries = 0, editor = i <= (opts.editors or 0) }
	end
	local maxGap = 0
	local heard = {}      -- send times (whole seconds), oldest first
	local heardBy = {}    -- driver -> last time heard (for "drivers heard")
	local inFlight = {}   -- this second's messages: heard from the next second on
	local perMin, delays, drops = {}, {}, 0
	local head = 1
	local CHANGE_P = opts.steady and 0 or 1 / 900
	local EDIT_P = 1 / (opts.editEvery or 30)
	for t = 0, minutes * 60 - 1 do
		for _, m in ipairs(inFlight) do
			heard[#heard + 1] = t - 1
			heardBy[m] = t - 1
		end
		inFlight = {}
		while heard[head] and heard[head] <= t - 60 do head = head + 1 end
		local rate = #heard - head + 1
		local known = 1
		for _, at in pairs(heardBy) do if t - at <= K.DRIVERS_WINDOW then known = known + 1 end end
		for i = 1, n do
			local x = d[i]
			if not x.open and t >= x.openAt then x.open, x.pending, x.changeAt = true, true, t end
			if x.open then
				if not x.pending and math.random() < (x.editor and EDIT_P or CHANGE_P) then x.pending, x.changeAt = true, t end
				if not x.editor and x.lastSent then maxGap = math.max(maxGap, t - x.lastSent) end
				if t >= x.deferUntil and (x.pending or t >= x.nextStill) then
					local wait = Mod.hold(rate, x.pending, math.random(), known, math.random(), x.tries,
						x.lastSent and (t - x.lastSent) or nil)
					if wait == 0 then
						inFlight[#inFlight + 1] = i
						perMin[math.floor(t / 60)] = (perMin[math.floor(t / 60)] or 0) + 1
						if x.pending and x.changeAt then delays[#delays + 1] = t - x.changeAt end
						if x.lastSent and t - x.lastSent > K.TTL then drops = drops + 1 end
						x.pending, x.changeAt, x.lastSent, x.tries = false, nil, t, 0
						x.nextStill = t + K.EVERY * (1 + (math.random() * 2 - 1) * K.JITTER)
					else
						x.deferUntil, x.tries = t + wait, x.tries + 1
					end
				end
			end
		end
	end
	return perMin, delays, drops, maxGap
end

local function stats(list)
	table.sort(list)
	if #list == 0 then return 0, 0, 0 end
	return list[math.floor((#list + 1) / 2)], list[math.max(1, math.floor(#list * 0.9))], list[#list]
end

-- (failing first: before the governor every driver beaconed once a minute, so LIVE carried about n messages a minute)
test("channel scale 265: B7 the governor: 30, 300 and 3,000 drivers in one world: LIVE stays under 30 a minute", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	local rows = {}
	for _, n in ipairs({ 30, 300, 3000 }) do
		local perMin, delays, drops = play(Mod, n, 40, 7)
		local counts = {}
		for m = 0, 39 do counts[#counts + 1] = perMin[m] or 0 end
		local med, p90, top = stats(counts)
		local dMed, dP90 = stats(delays)
		rows[#rows + 1] = ("%d drivers: LIVE a minute median %d, p90 %d, peak %d; change delay median %ds, p90 %ds; rows dropped %d")
			:format(n, med, p90, top, dMed, dP90, drops)
		ok(top < 30, n .. " drivers: under 30 a minute in every minute (" .. rows[#rows] .. ")")
		if n <= 30 then
			eq(drops, 0, n .. " drivers: no listener drops a driver's row (" .. rows[#rows] .. ")")
			ok(dMed <= 2, n .. " drivers: a change goes at once (" .. rows[#rows] .. ")")
		end
	end
	print("    " .. table.concat(rows, "\n    "))
	T.clean(w)
end)

-- (failing first: with the governor alone a steady driver in a busy world waited up to 15 minutes in a row)
test("channel scale 265: B7 v2 the floor: 200 steady drivers and 20 editors: no steady driver 10 minutes without a D", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	for _, seed in ipairs({ 7, 8, 9 }) do
		local perMin, _, drops, maxGap = play(Mod, 220, 60, seed, { editors = 20, editEvery = 30, steady = true })
		local top = 0
		for m = 0, 59 do top = math.max(top, perMin[m] or 0) end
		local tag = ("seed %d: peak %d a minute, longest gap %d s, rows dropped %d"):format(seed, top, maxGap, drops)
		ok(top < 30, "LIVE under 30 a minute (" .. tag .. ")")
		ok(maxGap <= 600, "no steady driver over 10 minutes without a D (" .. tag .. ")")
		eq(drops, 0, "no listener drops a steady driver's row (" .. tag .. ")")
		print("    " .. tag)
	end
	-- the rule itself: 9 minutes since her last D and under 30 heard: she goes; at 30 heard: the governor decides
	eq((Mod.hold(25, false, 0, 100, 0.5, 5, 540)), 0, "the floor: 540 s since her last D, 25 a minute: she can go at once")
	eq((Mod.hold(25, false, 0.99, 100, 0.5, 5, 660)), 0, "two minutes past it she goes whatever her draw")
	ok(Mod.hold(25, false, 0.99, 100, 0.5, 5, 540) <= 6, "a draw that does not go looks again within seconds")
	ok(Mod.hold(30, false, 0, 100, 0.5, 5, 900) > 0, "at 30 a minute the floor yields")
	ok(Mod.hold(25, false, 0.99, 100, 0.5, 5, 500) <= 40.5, "a held 'still here' is looked at again by the floor's time")
	T.clean(w)
end)

test("channel scale 265: B7 the rule: below 20 a minute a small world goes at once; from 20 'still here' and changes wait", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	for _, r in ipairs({ 0, 0.5, 0.99 }) do
		eq(Mod.decide(5, true, r, 10, 0.5), 0, "a change on a quiet channel of 10 drivers goes at once")
		eq(Mod.decide(5, false, r, 10, 0.5), 0, "'still here' on a quiet channel goes")
		eq(Mod.decide(12, false, r, 20, 0.5), 0, "12 a minute, 20 drivers: goes")
	end
	local wait = Mod.decide(20, true, 0, 1, 0.5, 0)
	ok(wait >= 2 and wait <= 15, "a change from 20 a minute waits 2-15 s (" .. wait .. ")")
	wait = Mod.decide(25, false, 0, 1, 0.5, 0)
	ok(wait >= 30 and wait <= 60, "'still here' from 20 a minute waits 30-60 s (" .. wait .. ")")
	eq(Mod.decide(25, true, 0, 1, 0.5, 1), 2 * Mod.decide(25, true, 0, 1, 0.5, 0), "a second wait in a row doubles")
	eq(Mod.decide(25, false, 0, 1, 0.5, 10), Mod.K.WAIT_MAX, "never past the longest wait")
	T.clean(w)
end)

local function newWorld(seed, killOld)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	if killOld then w:disableChannel("WuberNet") end
	return w
end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

local function fields(text)
	local f = {}
	for v in ((text or "") .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
	return f
end

-- B4: while LIVE is WuberNet a 2.6.5 driver speaks as 2.6.4 did: a D about every minute.
test("channel scale 265: B4 on WuberNet a driver beacons every minute as 2.6.4 did; from name 2 on every 5 minutes", function()
	for _, killOld in ipairs({ false, true }) do
		local w = newWorld(2, killOld)
		local d = T.driver(w, ANITA)
		T.settle(w, 30)
		T.goOnline(d)
		ok(until_(w, 500, function() return d.W.OnNetwork() and (d.W.CHANNEL ~= "WuberNet") == killOld end) ~= nil,
			"on its LIVE name (" .. tostring(d.W.CHANNEL) .. ")")
		w:advance(60)
		local t0 = w.time
		w:advance(1200)
		local n = 0
		for _, e in ipairs(w.addonLog) do
			if e.at > t0 and e.from == ANITA and e.chatType == "CHANNEL" and (e.text or ""):match("^D") then n = n + 1 end
		end
		if killOld then
			ok(n >= 3 and n <= 6, "name 2: about 4 D in 20 minutes (" .. n .. ")")
		else
			ok(n >= 16, "WuberNet: about 20 D in 20 minutes (" .. n .. ")")
		end
		T.clean(w)
	end
end)

-- B6's row life: a row last heard on a channel from name 2 on lives 11 minutes; on WuberNet today's 150 s.
test("channel scale 265: B6 a row heard on name 2 lives 11 minutes, on WuberNet 150 s; her X ends it at once", function()
	local w = newWorld(3, true)
	local d = T.driver(w, ANITA)
	local d2 = T.driver(w, BEA)
	local r = T.rider(w, TESTCHAR)
	local key = r.W.Key(ANITA)
	r.W.db.seenDrivers = { [key] = { name = ANITA, addr = ANITA, at = r.env.time() - 10 } }
	T.settle(w, 30)
	T.goOnline(d)
	T.goOnline(d2)
	ok(until_(w, 500, function() return d.W.CHANNEL ~= "WuberNet" and d.W.OnNetwork() end) ~= nil, "the driver on name 2")
	r.W.UI.Show("home")
	ok(until_(w, 400, function()
		local x = r.W.drivers[key]
		return x ~= nil and x.chanAt ~= nil
	end) ~= nil, "the rider heard her on a channel")
	local S = r.W.Mod("Net.ChannelScale")
	local x = r.W.drivers[key]
	if x then
		eq(S.lives(x, x.chanAt + 650), true, "alive at 650 s")
		eq(S.lives(x, x.chanAt + 670), false, "not by the channel at 670 s")
	end
	eq(S.lives({ chanAt = 0, chanPlace = 1 }, 10), false, "WuberNet: today's rule decides")
	-- the driver closes: her X removes the row at once
	T.goOffline(d)
	ok(until_(w, 10, function() return r.W.drivers[key] == nil end) ~= nil, "her X removed the row")
	T.clean(w)
end)

-- B12: field 27 is the place of LIVE (a number) or empty; 28 empty.
test("channel scale 265: B12 field 27 is the place of LIVE in the walk, field 28 empty, the D within 250 bytes", function()
	for _, killOld in ipairs({ false, true }) do
		local w = newWorld(1, killOld)
		local d = T.driver(w, ANITA)
		T.settle(w, 30)
		if d.W.DriverList and d.W.DriverList.SetNote then d.W.DriverList.SetNote(string.rep("x", 60)) end
		T.goOnline(d)
		ok(until_(w, 500, function() return d.W.OnNetwork() and (d.W.CHANNEL ~= "WuberNet") == killOld end) ~= nil, "on LIVE")
		local t0 = w.time
		w:advance(400)
		local f, seen = nil, 0
		for _, e in ipairs(w.addonLog) do
			if e.from == ANITA and (e.text or ""):match("^D") then
				ok(#e.text <= 250, "D of " .. #e.text .. " bytes")
				if e.at > t0 and e.chatType == "CHANNEL" then
					f = fields(e.text)
					seen = seen + 1
				end
			end
		end
		ok(seen > 0, "a D went on the channel")
		local want = killOld and "2" or "1"
		eq(f and f[29], want, "field 27 (after the kind and proto) is the place " .. want)
		eq((f and f[30]) or "", "", "field 28 is empty")
		T.clean(w)
	end
end)

-- Field 26 of a whispered D is the order number of Net.Transport (out-of-order whispers); field 27 comes after it.
test("channel scale 265: B12 no channel walk: field 27 empty; a whispered D with field 27 keeps its order number in 26 (A6: one counter)", function()
	local w = T.newWorld({ seed = 1 })
	local d = T.driver(w, ANITA)
	T.settle(w, 20)
	eq(d.W.Mod("Net.Beacons").scaleWire(), nil, "no channel walk: field 27 empty")
	local f = { "Ratchet", 1413, 500, 500, 50000, ANITA, "open", 1, 4, "H", "2.6.5", "", "", "0", "", "1" }
	for i = 17, 25 do f[i] = "" end
	f[26], f[27] = "", "3"
	d.W.SendTo(TESTCHAR, "D", unpack(f, 1, 27))
	f[5] = 50001 -- (a newer row: not the same D again)
	d.W.SendTo(TESTCHAR, "D", unpack(f, 1, 27))
	w:advance(5)
	local texts = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == ANITA and e.chatType == "WHISPER" and (e.text or ""):match("^D") then texts[#texts + 1] = e.text end
	end
	ok(#texts >= 2, "two whispered D went (" .. #texts .. ")")
	local parts, first = fields(texts[2]), fields(texts[1])
	ok((tonumber(parts[28]) or 0) > (tonumber(first[28]) or 0) and (tonumber(first[28]) or 0) > 0,
		"the second D has a higher number in field 26 (" .. tostring(first[28]) .. ", " .. tostring(parts[28]) .. ")")
	eq(parts[29], "3", "and the place still in field 27")
	T.clean(w)
end)
