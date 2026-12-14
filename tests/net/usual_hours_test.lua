-- Tests for 2.6.3 step 02b: Usual hours (local-only driver availability learning and ordering).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, ANA, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.ANA, T.BEA

-- Moves the clock on without playing the time in between. The frame clock moves with it: left behind, the next
-- w:advance draws every frame of the skipped days one by one (one test here took 19 minutes on the hosted runner).
local function jump(w, seconds)
	w.time = w.time + seconds
	w.lastFrame = w.lastFrame + seconds
end

local function alignToHour(w, targetHour)
	local base = T.H.EPOCH + math.floor(w.time)
	local dt = os.date("*t", base)
	local target = os.time({ year = dt.year, month = dt.month, day = dt.day, hour = targetHour, min = 0, sec = 0 })
	if target < base then target = target + 86400 end
	local delta = target - base
	if delta > 0 then jump(w, delta) end
end

local function dLine(state)
	return "D~1~Orgrimmar~1411~500~500~5000~~" .. (state or "open") .. "~1~0~~2.6.2~~1~Realm~1"
end

local function keysOf(tbl)
	local out = {}
	for k in pairs(tbl or {}) do out[k] = true end
	return out
end

test("usual_hours: DriverUsuallyOn tracks beacons (open/busy/paused), next-hour lookahead, 3+ threshold, and /reload dedup", function()
	local w = T.newWorld()
	alignToHour(w, 20)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	eq(type(W.DriverUsuallyOn), "function", "W.DriverUsuallyOn exists")

	local bobKey = W.Key(BOB)
	local anaKey = W.Key(ANA)
	eq(W.DriverUsuallyOn(bobKey, r.env.time()), false, "no history yet -> false")
	eq(W.DriverUsuallyOn(nil, r.env.time()), false, "nil key -> false")

	-- Day 1 at 20:xx: multiple beacons (open, busy, paused) + /reload in the same hour count once
	w:inject(BOB, dLine("open"), "CHANNEL")
	w:advance(60)
	w:inject(BOB, dLine("busy"), "CHANNEL")
	w:advance(60)
	w:inject(BOB, dLine("paused"), "CHANNEL")
	local r2 = w:reload(r)
	T.settle(w)
	r = r2
	W = r.W
	w:advance(60)
	r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine("open"), "CHANNEL", BOB, nil, nil, W.ChannelIndex(), W.CHANNEL)
	local sBob = W.db.seenDrivers[bobKey]
	ok(type(sBob) == "table", "bob in seenDrivers")
	eq(type(sBob.hours), "string", "hours field is string")
	eq(#sBob.hours, 24, "hours string is 24 chars")
	eq(sBob.hours:sub(21, 21), "1", "hour 20 counted once despite multiple beacons and /reload")
	eq(W.DriverUsuallyOn(bobKey, r.env.time()), false, "1 day -> false")

	-- Day 2 at 20:xx -> still 2 (< 3) -> false
	jump(w, 86400)
	r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine("busy"), "CHANNEL", BOB, nil, nil, W.ChannelIndex(), W.CHANNEL)
	eq(sBob.hours:sub(21, 21), "2", "day 2 counted")
	eq(W.DriverUsuallyOn(bobKey, r.env.time()), false, "2 days -> false")

	-- Days 3, 4, 5 at 20:xx -> 5 days -> true at 20:10 and 19:30, false at 08:00
	for _ = 3, 5 do
		jump(w, 86400)
		r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine("paused"), "CHANNEL", BOB, nil, nil, W.ChannelIndex(), W.CHANNEL)
	end
	eq(sBob.hours:sub(21, 21), "5", "5 days counted")
	local t2010 = r.env.time() + 10 * 60
	local dt = os.date("*t", t2010)
	local t1930 = os.time({ year = dt.year, month = dt.month, day = dt.day, hour = 19, min = 30, sec = 0 })
	local t0800 = os.time({ year = dt.year, month = dt.month, day = dt.day, hour = 8, min = 0, sec = 0 })
	eq(W.DriverUsuallyOn(bobKey, t2010), true, "true at 20:10")
	eq(W.DriverUsuallyOn(bobKey, t1930), true, "true at 19:30 (next hour is 20)")
	eq(W.DriverUsuallyOn(bobKey, t0800), false, "false at 08:00")

	-- Midnight wrap: 3 days at 00:xx -> true at 23:30 (next hour is 0)
	alignToHour(w, 0)
	for d = 1, 3 do
		if d > 1 then jump(w, 86400) end
		r:fire("CHAT_MSG_ADDON", W.PREFIX, dLine("open"), "CHANNEL", ANA, nil, nil, W.ChannelIndex(), W.CHANNEL)
	end
	local t0010 = r.env.time() + 10 * 60
	local dt0 = os.date("*t", t0010)
	local t2330 = os.time({ year = dt0.year, month = dt0.month, day = dt0.day, hour = 23, min = 30, sec = 0 })
	eq(W.DriverUsuallyOn(anaKey, t2330), true, "true at 23:30 when driver plays at 00:xx")

	T.clean(w)
end)

test("usual_hours: fading over 21 days, cap at 35, pruneSeen drops entry, no extra W.db keys", function()
	local w = T.newWorld()
	alignToHour(w, 20)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local keysBefore = keysOf(W.db)

	local bobKey = W.Key(BOB)
	-- 7 days at 20:xx
	for d = 1, 7 do
		if d > 1 then jump(w, 86400) end
		w:inject(BOB, dLine("open"), "CHANNEL")
	end
	eq(W.DriverUsuallyOn(bobKey, r.env.time()), true, "bob usual at 20:xx after 7 days")

	-- Next 21 days only at 08:xx
	alignToHour(w, 8)
	for d = 1, 21 do
		if d > 1 then jump(w, 86400) end
		w:inject(BOB, dLine("open"), "CHANNEL")
	end
	local dt = os.date("*t", r.env.time())
	local t2010 = os.time({ year = dt.year, month = dt.month, day = dt.day, hour = 20, min = 10, sec = 0 })
	local t0810 = os.time({ year = dt.year, month = dt.month, day = dt.day, hour = 8, min = 10, sec = 0 })
	eq(W.DriverUsuallyOn(bobKey, t2010), false, "20:xx faded below 3 after 21 days")
	eq(W.DriverUsuallyOn(bobKey, t0810), true, "08:xx is true after 21 days")

	-- Fading also applies in DriverUsuallyOn even if no new beacons arrived for 21 days
	local anaKey = W.Key(ANA)
	alignToHour(w, 20)
	for d = 1, 7 do
		if d > 1 then jump(w, 86400) end
		w:inject(ANA, dLine("open"), "CHANNEL")
	end
	eq(W.DriverUsuallyOn(anaKey, r.env.time()), true, "ana usual at 20:xx")
	eq(W.DriverUsuallyOn(anaKey, r.env.time() + 21 * 86400), false, "ana faded after 21 days without beacons")

	-- Cap at 35 ('z')
	local sBob = W.db.seenDrivers[bobKey]
	sBob.hours = string.rep("z", 24)
	sBob.hoursAt = "1999010100"
	sBob.hoursFade = W.DayInfo(r.env.time())
	w:inject(BOB, dLine("open"), "CHANNEL")
	eq(sBob.hours:sub(21, 21), "z", "slot stops at 35 (z)")

	-- No new top-level key in W.db
	for k in pairs(W.db) do
		ok(keysBefore[k] or k == "seenDrivers" or k == "hourLog", "no new key in W.db: " .. tostring(k))
	end

	-- pruneSeen keeps <= 60 entries and drops hours with the pruned entry
	for i = 1, 65 do
		w:advance(1)
		local nm = string.format("Driver%02d Lock", i)
		w:inject(nm, dLine("open"), "CHANNEL")
	end
	local count = 0
	for _ in pairs(W.db.seenDrivers) do count = count + 1 end
	ok(count <= 60, "seenDrivers never passes 60 entries (got " .. count .. ")")
	eq(W.db.seenDrivers[bobKey], nil, "oldest entry pruned with its hours")

	T.clean(w)
end)

test("usual_hours: ordering in WhisperRound and KnownDrivers (fav > usual > recent, channel-fresh skipped, same set)", function()
	local w = T.newWorld()
	alignToHour(w, 20)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W

	-- Create 3 seen drivers:
	-- 1) Fav Driver (not usual at 20:xx, heard earlier)
	-- 2) Usual Driver (not fav, usual at 20:xx, heard earlier)
	-- 3) Recent Driver (not fav, not usual at 20:xx, heard most recently)
	local favName, usualName, recentName = "Fav Driver", "Usual Driver", "Recent Driver"
	local favKey, usualKey, recentKey = W.Key(favName), W.Key(usualName), W.Key(recentName)
	local tNow = r.env.time()
	local todayDay = W.DayInfo(tNow)

	W.db.favs = W.db.favs or {}
	W.db.favs[favKey] = true

	local zeros = string.rep("0", 24)
	local usualHours = string.rep("0", 20) .. "5" .. string.rep("0", 3)
	W.db.seenDrivers[favKey] = { name = favName, addr = favName, at = tNow - 3600, hours = zeros, hoursAt = "2020010100", hoursFade = todayDay }
	W.db.seenDrivers[usualKey] = { name = usualName, addr = usualName, at = tNow - 3600, hours = usualHours, hoursAt = "2020010100", hoursFade = todayDay }
	W.db.seenDrivers[recentKey] = { name = recentName, addr = recentName, at = tNow - 200, hours = zeros, hoursAt = "2020010100", hoursFade = todayDay }

	-- Check KnownDrivers order: favKey (rank 2), then usualKey (rank 3 + usual), then recentKey (rank 3 + not usual)
	local kd = W.KnownDrivers()
	local pos = {}
	for i, e in ipairs(kd) do pos[e.key] = i end
	ok(pos[favKey] and pos[usualKey] and pos[recentKey], "all three in KnownDrivers")
	ok(pos[favKey] < pos[usualKey], "favourite before usual-now non-favourite")
	ok(pos[usualKey] < pos[recentKey], "usual-now seen driver before more recently heard non-usual driver")

	-- Check 40-name cut in KnownDrivers keeps usual-now driver even if older than 40 others
	for i = 1, 42 do
		local nm = string.format("Extra%02d Driver", i)
		local k = W.Key(nm)
		W.db.seenDrivers[k] = { name = nm, addr = nm, at = tNow - 300 - i, hours = zeros, hoursAt = "2020010100", hoursFade = todayDay }
	end
	local kdCut = W.KnownDrivers()
	local cutPos = {}
	for i, e in ipairs(kdCut) do cutPos[e.key] = i end
	ok(cutPos[usualKey] ~= nil and cutPos[usualKey] <= 40, "40-name cut keeps usual-now driver")

	-- Remove extras for clean WhisperRound order check
	for i = 1, 42 do
		local nm = string.format("Extra%02d Driver", i)
		W.db.seenDrivers[W.Key(nm)] = nil
	end

	-- Record whispered Q targets in order
	local askedOrder = {}
	local origSend = r.env.C_ChatInfo.SendAddonMessage
	r.env.C_ChatInfo.SendAddonMessage = function(prefix, msg, chan, target)
		if chan == "WHISPER" and type(msg) == "string" and msg:match("^Q~") then
			askedOrder[#askedOrder + 1] = target
		end
		return origSend(prefix, msg, chan, target)
	end

	-- Also add a channel-fresh driver (heard open on channel < 90s ago): must NOT be whispered
	local chanName = "Chan Driver"
	w:inject(chanName, dLine("open"), "CHANNEL")
	w:advance(10)

	-- (2.6.5: the round asks saved drivers in a random order, so that no saved driver is always asked first. Every driver
	-- draws the same number here: the order left is the known drivers' own, usual-now first, on every machine.)
	local realRandom = math.random
	math.random = function() return 0.5 end
	local sentN = W.WhisperRound("full", true)
	math.random = realRandom
	ok(sentN >= 3, "whisper round queued at least 3")
	w:advance(10) -- let staggered sends fire

	local idx = {}
	for i, tgt in ipairs(askedOrder) do idx[tgt] = i end
	eq(idx[chanName], nil, "driver heard open on channel in last 90s is not whispered")
	ok(idx[favName] and idx[usualName] and idx[recentName], "fav, usual, and recent all whispered")
	ok(idx[favName] < idx[usualName], "WhisperRound: favourite before usual-now")
	ok(idx[usualName] < idx[recentName], "WhisperRound: usual-now before more recent non-usual")

	T.clean(w)
end)

test("usual_hours: sending caps, set equality, gossip K byte-for-byte identical, and saved data compatibility/garbage", function()
	-- Compare two worlds: one with hours, one without hours
	local function runRound(withHours)
		local w = T.newWorld()
		alignToHour(w, 20)
		local r = T.rider(w, TESTCHAR)
		T.settle(w)
		local W = r.W
		local tNow = r.env.time()
		local todayDay = W.DayInfo(tNow)
		local zeros = string.rep("0", 24)
		local usualHours = string.rep("0", 20) .. "5" .. string.rep("0", 3)

		local names = {}
		for i = 1, 6 do
			local nm = string.format("Seen%02d Driver", i)
			names[i] = nm
			local k = W.Key(nm)
			W.db.seenDrivers[k] = {
				name = nm, addr = nm, at = tNow - (i * 100),
				hours = withHours and (i >= 4 and usualHours or zeros) or nil,
				hoursAt = withHours and "2020010100" or nil,
				hoursFade = withHours and todayDay or nil,
			}
		end

		local qTargets, qMsgs, kMsgs = {}, {}, {}
		local origSend = r.env.C_ChatInfo.SendAddonMessage
		r.env.C_ChatInfo.SendAddonMessage = function(prefix, msg, chan, target)
			if chan == "WHISPER" and type(msg) == "string" then
				if msg:match("^Q~") then
					qTargets[target] = true
					qMsgs[#qMsgs + 1] = msg
				elseif msg:match("^K~") then
					kMsgs[#kMsgs + 1] = msg
				end
			end
			return origSend(prefix, msg, chan, target)
		end

		-- Inject a direct driver and a peer whisper to trigger gossip K
		w:inject(BOB, dLine("open"), "CHANNEL")
		w:advance(2)
		r:fire("CHAT_MSG_ADDON", W.PREFIX, "Q~1", "WHISPER", ANITA)
		w:advance(5)

		local n = W.WhisperRound("full", true)
		w:advance(15)
		T.clean(w)
		return n, qTargets, qMsgs, kMsgs
	end

	local n1, t1, q1, k1 = runRound(false)
	local n2, t2, q2, k2 = runRound(true)
	eq(n1, n2, "same number of Qs queued with and without hours")
	ok(n2 <= 8, "at most ROUND_MAX 8")
	for k in pairs(t1) do ok(t2[k], "same target set (in t2): " .. k) end
	for k in pairs(t2) do ok(t1[k], "same target set (in t1): " .. k) end
	eq(#k1, #k2, "same number of K gossip messages")
	for i = 1, #k1 do eq(k1[i], k2[i], "K gossip message byte-for-byte identical") end

	-- Garbage hours values never error and are rewritten fresh on next beacon
	local w = T.newWorld()
	alignToHour(w, 20)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local badValues = { 12345, { 1, 2 }, "short", string.rep("0", 23), string.rep("0", 99), string.rep("!", 24), string.rep("A", 24) }
	for i, bad in ipairs(badValues) do
		local nm = string.format("Bad%02d Driver", i)
		local k = W.Key(nm)
		W.db.seenDrivers[k] = { name = nm, addr = nm, at = r.env.time() - 60, hours = bad, hoursAt = "2020010100", hoursFade = 0 }
		eq(W.DriverUsuallyOn(k, r.env.time()), false, "garbage hours reads as false (#" .. i .. ")")
		w:inject(nm, dLine("open"), "CHANNEL")
		local s = W.db.seenDrivers[k]
		eq(type(s.hours), "string", "rewritten as string (#" .. i .. ")")
		eq(#s.hours, 24, "rewritten as 24 chars (#" .. i .. ")")
		eq(s.hours:sub(21, 21), "1", "rewritten fresh with current hour = 1 (#" .. i .. ")")
	end

	-- Existing hours preserved through KnownDrivers and DriverList.RecentPlaces
	local bobKey = W.Key(BOB)
	local keepHours = string.rep("0", 20) .. "5" .. string.rep("0", 3)
	W.db.seenDrivers[bobKey] = { name = BOB, addr = BOB, at = r.env.time() - 60, place = "Orgrimmar", hours = keepHours, hoursAt = "2020010100", hoursFade = W.DayInfo(r.env.time()) }
	W.KnownDrivers()
	if W.DriverList and W.DriverList.RecentPlaces then W.DriverList.RecentPlaces() end
	eq(W.db.seenDrivers[bobKey].hours, keepHours, "hours preserved through KnownDrivers and RecentPlaces")

	T.clean(w)
end)
