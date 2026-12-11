-- Tests for 2.6.2 step 17: find drivers fast when the hidden channel is silent,
-- seen drivers in closed-window rounds, and longer TTL for whisper-only drivers.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, ANA, BEA, TESTCHAR = T.ANITA, T.BOB, T.ANA, T.BEA, T.TESTCHAR
local ringsOff = dofile(T.dir .. "/lib/rings_off.lua")(T) -- these pin the closed-window and order rules from before Leylines

local function whisperedQs(w, from, to)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		if not to or (m.target and string.lower(m.target) == string.lower(to)) then
			out[#out + 1] = m
		end
	end
	return out
end

local function refuseChannel(client)
	local prev = client.fire
	client.fire = function(self, event, ...)
		if event == "CHAT_MSG_ADDON" and select(3, ...) == "CHANNEL" then return end
		return prev(self, event, ...)
	end
end

local function makeD(dest)
	return "D~1~" .. (dest or "Ratchet") .. "~1413~500~500~5000~~open~1~0~~2.6.2"
end

test("find-without-channel (a): silent channel runs a whisper round and rejoins within 90 s; working channel does not; rejoin at most once per 5 min", function()
	-- Silent channel: rider with 3 seen drivers, isolated channel copy
	local w = ringsOff(T.newWorld({ realm = T.H.FOUNDER_REALM }))
	for _, name in ipairs({ ANITA, BOB, ANA }) do
		local c = T.rider(w, name)
		w:splitChannel(c, "other")
	end
	local r = T.rider(w, TESTCHAR)
	refuseChannel(r)
	local stamp = r.env.time()
	r.W.db.seenDrivers = {
		[r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 },
		[r.W.Key(BOB)]   = { name = BOB,   addr = BOB,   at = stamp - 20 },
		[r.W.Key(ANA)]   = { name = ANA,   addr = ANA,   at = stamp - 30 },
	}
	T.settle(w)
	-- After settle (~15s), the initial login round (at 10s) has already fired once.
	local qAfterLogin = #whisperedQs(w, TESTCHAR, ANITA)
	eq(qAfterLogin, 1, "initial login round asked Anita once")
	eq(r.leftChannels, nil, "not rejoined yet right after login")

	-- Advance to 90s after ping: silent channel triggers one extra whisper round and one rejoin
	w:advance(90)
	eq(#whisperedQs(w, TESTCHAR, ANITA), 2, "silent channel ran an extra whisper round to seen driver within 90 s")
	eq(#whisperedQs(w, TESTCHAR, BOB), 2, "silent channel asked Bob too")
	eq(#whisperedQs(w, TESTCHAR, ANA), 2, "silent channel asked Ana too")
	eq(r.leftChannels, 1, "silent channel triggered channel rejoin within 90 s")
	ok(r.W.net.rejoined, "W.net.rejoined is set")

	-- Advance 6 more minutes: rejoin is never attempted more than once per 5 min (or session)
	w:advance(360)
	eq(r.leftChannels, 1, "rejoin is not attempted again within 5+ minutes")
	T.clean(w)

	-- Working channel: another player heard on the channel -> no extra round, no rejoin
	w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local other = T.driver(w, BEA)
	r = T.rider(w, TESTCHAR)
	stamp = r.env.time()
	r.W.db.seenDrivers = {
		[r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 },
		[r.W.Key(BOB)]   = { name = BOB,   addr = BOB,   at = stamp - 20 },
		[r.W.Key(ANA)]   = { name = ANA,   addr = ANA,   at = stamp - 30 },
	}
	T.settle(w)
	T.goOnline(other) -- other driver beacons on the channel -> r hears another player
	w:advance(10)
	local qWorkingLogin = #whisperedQs(w, TESTCHAR, ANITA)
	w:advance(90)
	eq(#whisperedQs(w, TESTCHAR, ANITA), qWorkingLogin, "working channel: no extra whisper round")
	eq(r.leftChannels, nil, "working channel: no rejoin")
	T.clean(w)
end)

test("find-without-channel (b): closed window finds seen driver on another layer within 5 min; 70 seen drivers respect caps and only whisper known names", function()
	local w = ringsOff(T.newWorld())
	local ZED = "Zed Layer"
	local d = T.driver(w, ZED)
	w:splitChannel(d, "layer2")
	local r = T.rider(w, TESTCHAR)
	-- Ensure window is closed
	ok(not (r.W.UI and r.W.UI.IsShown and r.W.UI.IsShown()), "window is closed")
	T.settle(w)
	local stamp = r.env.time()
	r.W.db.seenDrivers = {
		[r.W.Key(ZED)] = { name = ZED, addr = ZED, at = stamp - 60 },
	}
	T.goOnline(d)
	eq(r.W.drivers[r.W.Key(ZED)], nil, "Zed not yet heard on layer1")

	-- Within one closed-window round (<= 300s), closed-window core round asks seen driver Zed
	w:advance(310)
	ok(r.W.drivers[r.W.Key(ZED)] ~= nil, "seen driver on another layer is found with window closed within 5 min")
	eq(r.W.drivers[r.W.Key(ZED)].via, "WHISPER", "found by whisper")
	T.clean(w)

	-- 70 seen drivers: closed-window round respects ROUND_MAX (8) and only whispers known names
	w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	r = T.rider(w, TESTCHAR, { copy = "layer1" })
	stamp = r.env.time()
	local known = {}
	for _, sname in ipairs(r.W.SeedList()) do known[r.W.Key(sname)] = true end
	for i = 1, 70 do
		local name = string.format("Seen Driver%02d", i)
		local key = r.W.Key(name)
		r.W.db.seenDrivers[key] = { name = name, addr = name, at = stamp - i }
		known[key] = true
	end
	T.settle(w, 25)
	local before = #whisperedQs(w, TESTCHAR)
	local roundCount = r.W.WhisperRound("core")
	local NETK = r.W.Mod("Net.Base").NETK
	ok(roundCount <= NETK.ROUND_MAX, "closed-window round respects ROUND_MAX (" .. roundCount .. " <= " .. NETK.ROUND_MAX .. ")")
	w:advance(15)
	local qs = whisperedQs(w, TESTCHAR)
	ok(#qs - before <= NETK.ROUND_MAX, "whispered Qs in round <= ROUND_MAX")
	for i = before + 1, #qs do
		local k = r.W.Key(qs[i].target)
		ok(known[k], "never whispers unknown name: " .. tostring(qs[i].target))
	end
	T.clean(w)
end)

test("find-without-channel (d): whisper-only driver stays listed across 300 s rounds; channel expires at 151 s, whisper at 661 s, X removes at once, channel does not cut whisper short", function()
	local w = ringsOff(T.newWorld())
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local dKey = r.W.Key(ANITA)
	local cKey = r.W.Key(BOB)

	-- 1. Whisper-only driver answering every 300 s stays listed across 3 rounds with no gap
	w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
	w:advance(1)
	ok(r.W.drivers[dKey] ~= nil, "whisper driver listed initially")
	for round = 1, 3 do
		w:advance(299)
		r.W.ExpireDrivers()
		ok(r.W.drivers[dKey] ~= nil, "whisper driver still listed before round " .. round .. " answer (at 300s)")
		w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
		w:advance(1)
		ok(r.W.drivers[dKey] ~= nil, "whisper driver listed after round " .. round .. " answer")
	end

	-- 2. Channel driver silent for 151 s is dropped
	w:inject(BOB, makeD("Booty Bay"), "CHANNEL", r)
	w:advance(1)
	ok(r.W.drivers[cKey] ~= nil, "channel driver listed")
	w:advance(151)
	r.W.ExpireDrivers()
	eq(r.W.drivers[cKey], nil, "channel driver silent for 151 s is dropped")

	-- 3. Whisper-only driver silent for 661 s is dropped
	w:advance(510) -- already 152 s since Anita's last D -> 152 + 510 = 662 s
	r.W.ExpireDrivers()
	eq(r.W.drivers[dKey], nil, "whisper-only driver silent for 661+ s is dropped")

	-- 4. An X removes either at once
	w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
	w:inject(BOB, makeD("Booty Bay"), "CHANNEL", r)
	w:advance(1)
	ok(r.W.drivers[dKey] ~= nil and r.W.drivers[cKey] ~= nil, "both listed")
	w:inject(ANITA, "X~1", "WHISPER", r)
	w:inject(BOB, "X~1", "CHANNEL", r)
	w:advance(1)
	eq(r.W.drivers[dKey], nil, "X removes whisper driver at once")
	eq(r.W.drivers[cKey], nil, "X removes channel driver at once")

	-- 5. A driver first heard by whisper and then on the channel keeps her 660 s whisper listing
	w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
	w:advance(10)
	w:inject(ANITA, makeD("Ratchet"), "CHANNEL", r)
	w:advance(151)
	r.W.ExpireDrivers()
	ok(r.W.drivers[dKey] ~= nil, "driver heard by whisper then on channel stays listed past 151 s")
	w:advance(510)
	r.W.ExpireDrivers()
	eq(r.W.drivers[dKey], nil, "driver heard by whisper then on channel expires after 661+ s from whisper")
	T.clean(w)
end)

test("find-without-channel (e): PriceOk accepts a whispered price for 360 s (whisper TTL), while channel-only stays 150 s", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	T.settle(w)
	T.goOnline(d, { price = 50000 })
	w:advance(2)
	-- r asks d on guild/whisper so d sends a whispered D at 50000
	w:inject(TESTCHAR, "Q~1~1", "WHISPER", d)
	w:advance(3)
	d.W.Char().price = 80000
	d.W.SendBeacon()
	w:advance(2)
	-- Price raised to 80000; 200 s later (past 150 s, within 360 s) old whispered price 50000 is still accepted
	w:advance(200)
	ok(d.W.PriceOk(50000, 80000), "old whispered price accepted at 205 s (within 360 s)")
	w:advance(165)
	ok(not d.W.PriceOk(50000, 80000), "old whispered price rejected after 370 s (past 360 s)")
	T.clean(w)
end)

test("find-without-channel (f): unhiding a whisper-only driver between 150 s and 360 s restores them", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local dKey = r.W.Key(ANITA)
	w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
	w:advance(1)
	ok(r.W.drivers[dKey] ~= nil, "whisper driver listed")
	r.W.HideDriver(dKey, true)
	eq(r.W.drivers[dKey], nil, "hidden driver removed from W.drivers")
	w:advance(200)
	r.W.ExpireDrivers()
	r.W.HideDriver(dKey, false)
	ok(r.W.drivers[dKey] ~= nil, "unhiding whisper-only driver at 201 s restores them to W.drivers")
	T.clean(w)
end)

test("find-without-channel (g): after silent-channel rejoin, closed window does not run a second forced whisper round 75 s later", function()
	local w = ringsOff(T.newWorld({ realm = T.H.FOUNDER_REALM }))
	local c = T.rider(w, ANITA)
	w:splitChannel(c, "other")
	local r = T.rider(w, TESTCHAR)
	refuseChannel(r)
	local stamp = r.env.time()
	r.W.db.seenDrivers = {
		[r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 },
	}
	T.settle(w)
	eq(#whisperedQs(w, TESTCHAR, ANITA), 1, "initial login round asked Anita once")
	w:advance(90)
	eq(#whisperedQs(w, TESTCHAR, ANITA), 2, "silent-channel round asked Anita a second time and rejoined")
	eq(r.leftChannels, 1, "rejoined once")
	w:advance(90)
	eq(#whisperedQs(w, TESTCHAR, ANITA), 2, "no second forced full round 75 s after rejoin")
	T.clean(w)
end)
