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
local TESTCHAR, ANITA, BEA, BOB = T.TESTCHAR, T.ANITA, T.BEA, T.BOB

-- One world of n drivers for minutes; returns per-minute LIVE counts, change delays, and rows a listener would drop.
-- opts.editors: drivers 1..editors change every opts.editEvery s; opts.steady: the others never change (only "still
-- here"). Also returns the longest time any non-editor went without a D once she had sent one (B7's floor). v3: each
-- driver draws her own floor once (K.FLOOR_MIN..K.FLOOR_MAX); a change with none of hers in K.LONE_GAP s before, once a
-- D of hers went, is a lone change; every listener counts the changes heard in the last K.CHG_WINDOW s. opts.herdAt: every
-- driver changes once in the 10 s from then; opts.loneAt: at that second one open, quiet driver changes (her delay is
-- returned as lone).
local function play(Mod, n, minutes, seed, opts)
	opts = opts or {}
	math.randomseed(seed)
	local K = Mod.K
	local d = {}
	for i = 1, n do
		d[i] = { openAt = math.random() * 600, open = false, pending = false, deferUntil = 0, nextStill = math.huge,
			changeAt = nil, lastSent = nil, lastChange = -1e9, tries = 0, lone = false, editor = i <= (opts.editors or 0),
			floor = K.FLOOR_MIN + math.random() * (K.FLOOR_MAX - K.FLOOR_MIN),
			herdAt = opts.herdAt and (opts.herdAt + math.random() * 10) or nil }
	end
	local maxGap = 0
	local heard, changes = {}, {} -- send times (whole seconds), oldest first; the changes among them
	local heardBy = {}    -- driver -> last time heard (for "drivers heard")
	local inFlight = {}   -- this second's messages: heard from the next second on
	local perMin, delays, drops = {}, {}, 0
	local head, chead, marked, lone = 1, 1, nil, nil
	local CHANGE_P = opts.steady and 0 or 1 / 900
	local EDIT_P = 1 / (opts.editEvery or 30)
	for t = 0, minutes * 60 - 1 do
		for _, m in ipairs(inFlight) do
			heard[#heard + 1] = t - 1
			heardBy[m.i] = t - 1
			if m.change then changes[#changes + 1] = t - 1 end
		end
		inFlight = {}
		while heard[head] and heard[head] <= t - 60 do head = head + 1 end
		while changes[chead] and changes[chead] <= t - K.CHG_WINDOW do chead = chead + 1 end
		local rate, heardChanges = #heard - head + 1, #changes - chead + 1
		local known = 1
		for _, at in pairs(heardBy) do if t - at <= K.DRIVERS_WINDOW then known = known + 1 end end
		if opts.loneAt == t then
			for i = 1, n do
				local x = d[i]
				if x.open and x.lastSent and not x.pending and t - x.lastChange >= K.LONE_GAP then marked = i break end
			end
		end
		for i = 1, n do
			local x = d[i]
			local change = false
			if not x.open and t >= x.openAt then x.open, change = true, true end
			if x.open then
				if x.herdAt and t >= x.herdAt then x.herdAt, change = nil, true end
				if i == marked and opts.loneAt == t then change = true end
				if not x.pending and math.random() < (x.editor and EDIT_P or CHANGE_P) then change = true end
				if change then
					if not x.pending then
						x.changeAt, x.tries = t, 0
						x.deferUntil = math.min(x.deferUntil, t + 2) -- (the beacon's own 2 s for changes close together)
						x.lone = x.lastSent ~= nil and t - x.lastChange >= K.LONE_GAP
					else
						x.lone = false
					end
					x.pending, x.lastChange = true, t
				end
				if not x.editor and x.lastSent then maxGap = math.max(maxGap, t - x.lastSent) end
				if t >= x.deferUntil and (x.pending or t >= x.nextStill) then
					local o = { floor = x.floor, lone = x.pending and x.lone, age = x.changeAt and (t - x.changeAt) or 0,
						changes = heardChanges }
					local wait = Mod.hold(rate, x.pending, math.random(), known, math.random(), x.tries,
						x.lastSent and (t - x.lastSent) or nil, o)
					if wait == 0 then
						inFlight[#inFlight + 1] = { i = i, change = x.pending }
						perMin[math.floor(t / 60)] = (perMin[math.floor(t / 60)] or 0) + 1
						if x.pending and x.changeAt then
							delays[#delays + 1] = t - x.changeAt
							if i == marked and x.changeAt == opts.loneAt then lone = t - x.changeAt end
						end
						if x.lastSent and t - x.lastSent > K.TTL then drops = drops + 1 end
						x.pending, x.changeAt, x.lastSent, x.tries, x.lone = false, nil, t, 0, false
						x.nextStill = t + K.EVERY * (1 + (math.random() * 2 - 1) * K.JITTER)
					else
						x.deferUntil, x.tries = t + wait, x.tries + 1
					end
				end
			end
		end
	end
	return perMin, delays, drops, maxGap, lone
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

-- (failing first, the second PC's review of #832: with Linux's random numbers seed 7 of the governor test peaked at 30, and
-- seeds 4 and 7 (Windows: 11) of 3,000 drivers did: drivers whose waits ended in the same second all went on a whole chance)
test("channel scale 265: B7 v4 the governor at 3,000 drivers, seeds 1 to 12: waits ending together never take LIVE to 30 a minute", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	local peaks = {}
	for seed = 1, 12 do
		local perMin = play(Mod, 3000, 40, seed)
		local top = 0
		for m = 0, 39 do top = math.max(top, perMin[m] or 0) end
		peaks[#peaks + 1] = top
		ok(top < 30, "seed " .. seed .. ": under 30 a minute (peak " .. top .. ")")
	end
	print("    3,000 drivers, peaks a minute: " .. table.concat(peaks, ","))
	-- the rule: a first look keeps the whole chance; a driver who has waited three times has a quarter of it
	eq(Mod.decide(2, true, 0.5, 63, 0.5, 0), 0, "first look, 2 a minute, 63 drivers heard: she goes")
	ok(Mod.decide(2, true, 0.5, 63, 0.5, 3) > 0, "the same after three waits: she waits again")
	T.clean(w)
end)

-- (failing first: with the governor alone a steady driver in a busy world waited up to 15 minutes in a row)
test("channel scale 265: B7 v4 the floor: 200 steady drivers and 20 editors, seeds 1 to 12: no steady driver 10 minutes without a D", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	local largest = 0
	for seed = 1, 12 do
		local perMin, _, drops, maxGap = play(Mod, 220, 60, seed, { editors = 20, editEvery = 30, steady = true })
		local top = 0
		for m = 0, 59 do top = math.max(top, perMin[m] or 0) end
		local tag = ("seed %d: peak %d a minute, longest gap %d s, rows dropped %d"):format(seed, top, maxGap, drops)
		ok(top < 30, "LIVE under 30 a minute (" .. tag .. ")")
		ok(maxGap <= 600, "no steady driver over 10 minutes without a D (" .. tag .. ")")
		eq(drops, 0, "no listener drops a steady driver's row (" .. tag .. ")")
		print("    " .. tag)
		largest = math.max(largest, maxGap)
	end
	print(("    the largest gap over seeds 1 to 12: %d s (bar 600)"):format(largest))
	eq(Mod.K.FLOOR_MAX, 540, "v4: the floor is drawn between 480 and 540 s")
	-- the rule itself (v4): past her own floor and under 27 heard she can go; at 27 the floor yields
	local o = { floor = 500 }
	eq((Mod.hold(20, false, 0, 100, 0.5, 5, 500, o)), 0, "the floor: at her figure, 20 a minute: she can go at once")
	eq((Mod.hold(23, false, 0.99, 100, 0.5, 5, 700, o)), 0, "well past it she goes whatever her draw")
	ok(Mod.hold(23, false, 0.99, 100, 0.5, 5, 500, o) <= 6, "a draw that does not go looks again within seconds")
	eq((Mod.hold(26, false, 0, 100, 0.5, 5, 900, o)), 0, "v4: at 26 a minute she still goes past her floor")
	ok(Mod.hold(27, false, 0, 100, 0.5, 5, 900, o) > 0, "at 27 a minute the floor yields")
	ok(Mod.hold(25, true, 0, 100, 0.5, 5, 900, o) <= 6, "a held change past her floor looks again within seconds")
	ok(Mod.hold(25, false, 0.99, 100, 0.5, 5, 460, o) <= 40.5, "a held 'still here' is looked at again by her floor's time")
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

-- (failing first: v2's governor held a lone price change among 300 steady drivers for minutes: median 98 s, p90 491 s)
test("channel scale 265: B7 v3 among 300 steady drivers one driver's lone price change is on LIVE within 20 s in 9 of 10 runs", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	local fast, got = 0, {}
	for run = 1, 10 do
		local _, _, _, _, lone = play(Mod, 300, 30, 100 + run, { steady = true, loneAt = 1500 })
		got[#got + 1] = tostring(lone)
		if lone and lone <= 20 then fast = fast + 1 end
	end
	ok(fast >= 9, "on LIVE within 20 s in " .. fast .. " of 10 runs (delays: " .. table.concat(got, ",") .. ")")
	print("    lone change among 300: " .. fast .. "/10 within 20 s (" .. table.concat(got, ",") .. ")")
	-- the rule: a lone change goes within 15 s on a quiet minute; changes heard just now spread it
	local o = { floor = 500, lone = true, age = 15, changes = 0 }
	eq((Mod.hold(25, true, 0.5, 300, 0.99, 3, 100, o)), 0, "15 s after a lone change, under 28 a minute, nothing else changing: she goes")
	ok(Mod.hold(28, true, 0.5, 300, 0, 3, 100, o) > 0, "at 28 a minute it waits")
	o.age, o.changes = 2, 9
	ok(Mod.hold(25, true, 0.5, 300, 0.05, 3, 100, o) > 0, "with ten changes heard just now it waits")
	T.clean(w)
end)

-- (failing first, v4: with changes counted over 10 s, seed 2 of the 27-a-minute floor peaked at 33: the held changes all
-- went in one second once the window emptied)
test("channel scale 265: B7 v4 300 drivers all change inside 10 s, seeds 1 to 12: LIVE stays under 30 a minute", function()
	local w = T.newWorld({ seed = 1 })
	local c = T.rider(w, TESTCHAR)
	local Mod = c.W.Mod("Net.ChannelScale")
	local peaks = {}
	for seed = 1, 12 do
		local perMin = play(Mod, 300, 30, seed, { steady = true, herdAt = 1200 })
		local top = 0
		for m = 0, 29 do top = math.max(top, perMin[m] or 0) end
		peaks[#peaks + 1] = top
		ok(top < 30, "seed " .. seed .. ": under 30 a minute (peak " .. top .. ")")
	end
	print("    300 changing at once, peaks a minute: " .. table.concat(peaks, ","))
	T.clean(w)
end)

local function newWorld(seed, killOld)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	if killOld then w:disableChannel("WuberRideH") end -- (the Horde faction's first name of the walk)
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

-- (failing first, the second PC's review of #832: with a "still here" held for minutes, a price change found that wait
-- running and was not looked at until it ended: it missed its 15 s)
test("channel scale 265: B7 v4 a price change while a 'still here' is held for minutes goes within 15 s, not at the old wait's end", function()
	local w = T.newWorld({ seed = 1 })
	local d = T.driver(w, ANITA)
	T.settle(w, 30)
	T.goOnline(d)
	ok(until_(w, 120, function() return d.W.OnNetwork() end) ~= nil, "on the channel")
	w:advance(10)
	local B = d.W.Mod("Net.Beacons")
	local was, looks = B.scaleHold, 0
	-- (the governor as in a busy world: "still here" waits 10 minutes; a change waits one second at its first look)
	B.scaleHold = function(changed)
		if not changed then return 600 end
		looks = looks + 1
		return looks == 1 and 1 or 0
	end
	local function chanD(from)
		local n = 0
		for _, e in ipairs(w.addonLog) do
			if e.at > from and e.from == ANITA and e.chatType == "CHANNEL" and (e.text or ""):match("^D") then n = n + 1 end
		end
		return n
	end
	local t0 = w.time
	w:advance(90) -- (her next "still here" is due inside this and held)
	eq(chanD(t0), 0, "her 'still here' is held")
	local t1 = w.time
	d.W.Drive.SetPrice(77000)
	ok(until_(w, 15, function() return chanD(t1) > 0 end) ~= nil, "the change is on the channel within 15 s (looks " .. looks .. ")")
	B.scaleHold = was
	T.clean(w)
end)

-- (failing first, the second PC's review of #832: a D over the Wuber community took the walk channel heard before it, a
-- channel row life and a change counted on LIVE)
test("channel scale 265: v4 a D heard over the Wuber community is no walk channel's: no channel life from it", function()
	local w = newWorld(3, true)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 30)
	local SL = r.W.Mod("Net.ChannelSlots")
	local n2 = r.W.Mod("Net.Channels").Name(2):lower()
	local was = SL.lastChan
	SL.lastChan = function() return n2 end -- (the last walk channel heard: name 2)
	local B = r.W.Mod("Net.Beacons")
	local f = {}
	f[27] = "2"
	local comm = { key = "Commdriver-Realm", heard = 100, viaComm = true }
	B.scaleHeard(comm, f, "CHANNEL")
	eq(comm.chanAt, nil, "over the community: no channel time")
	eq(comm.chanName, nil, "and no walk name")
	local walk = { key = "Walkdriver-Realm", heard = 100 }
	B.scaleHeard(walk, f, "CHANNEL")
	eq(walk.chanName, n2, "a D heard on the walk channel keeps its name")
	eq(walk.chanAt, 100, "and its time")
	SL.lastChan = was
	T.clean(w)
end)

-- B4: faction first: on her faction's names a driver speaks a D about every 5 minutes; only the bridge (WuberNet, held while she
-- heard a 2.6.4 client in the last 30 minutes) is spoken on as 2.6.4 did, a D about every minute.
-- (2.9.20, a new rule of the maintainer, 25 Dec 2026: 2.6.4 is not looked after any more. Until then the third case asked for a
-- D a minute on WuberNet, the bridge; now a driver a 2.6.4 client asked speaks as any other, and never there)
test("channel scale 265: B4 a driver beacons every 5 minutes on her LIVE name, also when a 2.6.4 client asked her, and never on WuberNet", function()
	for _, case in ipairs({ { killOld = false }, { killOld = true }, { bridge = true } }) do
		local w = newWorld(2, case.killOld)
		local d = T.driver(w, ANITA)
		local old = case.bridge and w:addClient(BOB, { spot = "Orgrimmar", class = "MAGE", channelCycle = false, channelSlots = false,
			version = "2.6.4" })
		T.settle(w, 30)
		T.goOnline(d)
		local C = d.W.Mod("Net.Channels")
		local live = case.killOld and C.Name(2) or C.Name(1)
		ok(until_(w, 500, function() return d.W.OnNetwork() and d.W.CHANNEL == live end) ~= nil,
			"on its LIVE name (" .. tostring(d.W.CHANNEL) .. ")")
		if old then
			-- (a 2.6.4 client whispers her a Q: until 2.9.19 that began the bridge)
			old.W.Mod("Net.Transport").whisperKind(ANITA, "Q", unpack(old.W.Mod("Net.Beacons").qArgs()))
		end
		w:advance(90)
		local t0 = w.time
		w:advance(1200)
		local onLive, onNet = 0, 0
		for _, e in ipairs(w.addonLog) do
			if e.at > t0 and e.from == ANITA and e.chatType == "CHANNEL" and (e.text or ""):match("^D") then
				if (e.channel or ""):lower() == "wubernet" then onNet = onNet + 1
				elseif (e.channel or ""):lower() == live:lower() then onLive = onLive + 1 end
			end
		end
		ok(onLive >= 3 and onLive <= 6, (case.killOld and "name 2" or "name 1") .. ": about 4 D in 20 minutes (" .. onLive .. ")")
		eq(onNet, 0, "no D on WuberNet, " .. (case.bridge and "though a 2.6.4 client asked her" or "with no 2.6.4 client about"))
		T.clean(w)
	end
end)

-- B6's row life: a row last heard on any name of the walk lives 11 minutes; on WuberNet today's 150 s.
test("channel scale 265: B6 a row heard on a faction name lives 11 minutes, on WuberNet 150 s; her X ends it at once", function()
	local w = newWorld(3, true)
	local d = T.driver(w, ANITA)
	local d2 = T.driver(w, BEA)
	local r = T.rider(w, TESTCHAR)
	local key = r.W.Key(ANITA)
	r.W.db.seenDrivers = { [key] = { name = ANITA, addr = ANITA, at = r.env.time() - 10 } }
	T.settle(w, 30)
	T.goOnline(d)
	T.goOnline(d2)
	ok(until_(w, 500, function() return d.W.CHANNEL == d.W.Mod("Net.Channels").Name(2) and d.W.OnNetwork() end) ~= nil, "the driver on name 2")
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
	eq(S.lives({ chanAt = 0, chanPlace = 1 }, 10), true, "a row heard on the faction's first name (place 1) lives 11 minutes")
	eq(S.lives({ chanAt = 0 }, 10), false, "WuberNet (no place): today's 150 s rule decides")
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
		ok(until_(w, 500, function() local C = d.W.Mod("Net.Channels") return d.W.OnNetwork() and d.W.CHANNEL == (killOld and C.Name(2) or C.Name(1)) end) ~= nil, "on LIVE")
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
