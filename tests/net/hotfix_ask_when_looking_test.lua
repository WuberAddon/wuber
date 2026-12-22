-- Tests for 2.6.3 fix step 03: ask when looking, not all day; founders like anybody else.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, TESTCHAR = T.ANITA, T.BOB, T.TESTCHAR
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

local function makeD(dest, price)
	return "D~1~" .. (dest or "Ratchet") .. "~1413~500~500~" .. tostring(price or 5000) .. "~~open~1~0~~2.6.3"
end

local function makeBusyD(dest)
	return "D~1~" .. (dest or "Ratchet") .. "~1413~500~500~5000~~busy~1~0~~2.6.3"
end

-- Pure timer-driven wait: raises frameStep while no UI animation is checked, then restores it.
local function fastAdvance(w, secs, step)
	local prev = w.frameStep
	if (step or 5) > prev then w.frameStep = step or 5 end
	w:advance(secs)
	w.frameStep = prev
end

local function addOnlineDrivers(w, r, count, prefix, opts)
	local names = {}
	local stamp = r.env.time()
	for i = 1, count do
		local name = string.format("%s%02d", prefix or "Driver", i)
		names[#names + 1] = name
		local c = T.rider(w, name)
		w:splitChannel(c, "other" .. i)
		local atOffset = (opts and opts.atOffsets and opts.atOffsets[i]) or (i * 10)
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - atOffset }
	end
	return names
end

-- 1. Fails today: closed window asks non-favourite drivers every 600 s (<= 4 Qs in 30 min),
--    while favourites and watched places stay at 300 s and their toasts still fire.
test("hotfix 03 (1): closed window asks non-favs every 600s; favs and watches stay 300s with toasts", function()
	local w = ringsOff(T.newWorld())
	local r = T.rider(w, TESTCHAR)
	local names = addOnlineDrivers(w, r, 6, "DrvA")
	T.settle(w)
	local base = {}
	for _, name in ipairs(names) do
		base[name] = #whisperedQs(w, TESTCHAR, name)
	end
	fastAdvance(w, 1800)
	for _, name in ipairs(names) do
		local got = #whisperedQs(w, TESTCHAR, name) - base[name]
		ok(got <= 4, name .. " got at most 4 Qs in 30 min with window closed (got " .. got .. ")")
	end
	T.clean(w)

	-- Both ways (a): favourite among them still gets a Q every 300 s and FAV_ONLINE fires
	w = ringsOff(T.newWorld())
	r = T.rider(w, TESTCHAR)
	local favName = "FavDrv"
	local favDriver = T.driver(w, favName)
	w:splitChannel(favDriver, "favlayer")
	local otherNames = addOnlineDrivers(w, r, 5, "DrvB")
	local stamp = r.env.time()
	r.W.db.seenDrivers[r.W.Key(favName)] = { name = favName, addr = favName, at = stamp - 5 }
	r.W.ToggleFav(favName)
	local favToasts = 0
	r.W.Listen("FAV_ONLINE", function() favToasts = favToasts + 1 end)
	T.settle(w)
	local favBase = #whisperedQs(w, TESTCHAR, favName)
	local otherBase = #whisperedQs(w, TESTCHAR, otherNames[1])
	fastAdvance(w, 1800)
	local favGot = #whisperedQs(w, TESTCHAR, favName) - favBase
	local otherGot = #whisperedQs(w, TESTCHAR, otherNames[1]) - otherBase
	ok(favGot >= 5, "favourite still gets Q every 300 s (got " .. favGot .. ")")
	ok(otherGot <= 4, "non-fav still waits 600 s (got " .. otherGot .. ")")
	T.goOnline(favDriver, { dest = "Ratchet" })
	fastAdvance(w, 320)
	ok(favToasts >= 1, "FAV_ONLINE still fires when favourite starts driving")
	T.clean(w)

	-- Both ways (b): with a watch on a place, all 6 are asked every 300 s and WATCH_HIT rings
	w = ringsOff(T.newWorld())
	r = T.rider(w, TESTCHAR)
	local watchNames = addOnlineDrivers(w, r, 5, "DrvW")
	local watchDriverName = "WatchDrv"
	local watchDriver = T.driver(w, watchDriverName)
	w:splitChannel(watchDriver, "watchlayer")
	r.W.db.seenDrivers[r.W.Key(watchDriverName)] = { name = watchDriverName, addr = watchDriverName, at = r.env.time() - 5 }
	r.W.ToggleWatch("Ratchet")
	local watchHits = 0
	r.W.Listen("WATCH_HIT", function() watchHits = watchHits + 1 end)
	T.settle(w)
	local wBase = {}
	for _, name in ipairs(watchNames) do wBase[name] = #whisperedQs(w, TESTCHAR, name) end
	fastAdvance(w, 1800)
	for _, name in ipairs(watchNames) do
		local got = #whisperedQs(w, TESTCHAR, name) - wBase[name]
		ok(got >= 5, "with active watch, " .. name .. " asked every 300 s (got " .. got .. ")")
	end
	T.goOnline(watchDriver, { dest = "Ratchet" })
	fastAdvance(w, 320)
	ok(watchHits >= 1, "WATCH_HIT rings when a driver opens at watched place")
	T.clean(w)
end)

-- 2. Whisper TTL is 660 s (500 s listed, 700 s gone); PriceOk stays 360 s (300 s ok, 400 s refused).
test("hotfix 03 (2): whisper listing lasts 660s while PriceOk stays 360s", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local aKey = r.W.Key(ANITA)
	w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
	w:advance(500)
	r.W.ExpireDrivers()
	ok(r.W.drivers[aKey] ~= nil, "whisper-heard driver still listed at 500 s")
	w:advance(200)
	r.W.ExpireDrivers()
	eq(r.W.drivers[aKey], nil, "whisper-heard driver gone at 700 s")
	T.clean(w)

	-- Price window decoupled (item 2b): passes on base, pins decoupling from 660
	w = T.newWorld()
	local d = T.driver(w, ANITA)
	r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	T.settle(w)
	T.goOnline(d, { price = 50000 })
	w:advance(2)
	w:inject(TESTCHAR, "Q~1~1", "WHISPER", d)
	w:advance(3)
	d.W.Char().price = 80000
	d.W.SendBeacon()
	w:advance(295) -- 300 s since whisper
	ok(d.W.PriceOk(50000, 80000), "old whispered price 50000 accepted at 300 s")
	w:advance(100) -- 400 s since whisper
	ok(not d.W.PriceOk(50000, 80000), "old whispered price 50000 refused at 400 s")
	T.clean(w)
end)

-- 3. Fails today: channel D after whisper D no longer cuts whisper listing short;
--    channel-only still drops at 150 s; open -> busy -> open keeps same table and never drops.
test("hotfix 03 (3): whisper listing survives channel D; channel-only 150s; state changes keep table", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local aKey = r.W.Key(ANITA)
	local bKey = r.W.Key(BOB)

	-- (1) Whisper D at 0, channel D at 10 -> still listed at 400 s, gone after 660 s from whisper
	w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
	w:advance(10)
	w:inject(ANITA, makeD("Ratchet"), "CHANNEL", r)
	w:advance(390) -- t = 400 s from whisper, 390 s from channel
	r.W.ExpireDrivers()
	ok(r.W.drivers[aKey] ~= nil, "whisper listing survives channel D at 400 s")
	w:advance(270) -- t = 670 s from whisper (> 660 s) and 660 s from channel (> 150 s)
	r.W.ExpireDrivers()
	eq(r.W.drivers[aKey], nil, "whisper+channel driver gone after 660 s from whisper")

	-- (2) Channel-only driver still goes after 150 s
	w:inject(BOB, makeD("Booty Bay"), "CHANNEL", r)
	w:advance(1)
	ok(r.W.drivers[bKey] ~= nil, "channel-only driver listed")
	w:advance(151)
	r.W.ExpireDrivers()
	eq(r.W.drivers[bKey], nil, "channel-only driver gone after 150 s")

	-- (3) open -> busy -> open by channel D keeps same table reference and fires no removal
	w:inject(BOB, makeD("Booty Bay"), "CHANNEL", r)
	local tbl = r.W.drivers[bKey]
	ok(tbl ~= nil, "Bob table created")
	local droppedBefore = 0
	for _, ev in ipairs(r.W.db.findLog or {}) do
		if ev.ev == "dropped" and ev.key == bKey then droppedBefore = droppedBefore + 1 end
	end
	w:advance(5)
	w:inject(BOB, makeBusyD("Booty Bay"), "CHANNEL", r)
	eq(r.W.drivers[bKey], tbl, "busy keeps same table reference")
	w:advance(5)
	w:inject(BOB, makeD("Booty Bay"), "CHANNEL", r)
	eq(r.W.drivers[bKey], tbl, "re-open keeps same table reference")
	local droppedAfter = 0
	for _, ev in ipairs(r.W.db.findLog or {}) do
		if ev.ev == "dropped" and ev.key == bKey then droppedAfter = droppedAfter + 1 end
	end
	eq(droppedAfter, droppedBefore, "no removal logged across open -> busy -> open")
	T.clean(w)
end)

-- 4. Offline name in opening round: 1 Q in opening round, 0 in next opening round 125 s later,
--    1 again after 300 s back-off.
test("hotfix 03 (4): offline name gets 1 Q in opening round, none at 125s, 1 again after 310s", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	local offName = "OfflineGuy"
	local stamp = r.env.time()
	r.W.db.seenDrivers[r.W.Key(offName)] = { name = offName, addr = offName, at = stamp - 30 }
	T.settle(w)
	-- Clear login Qs / back-off by advancing past 310 s so we start clean with closed window
	w:advance(320)
	local base = #whisperedQs(w, TESTCHAR, offName)
	r.W.UI.Toggle(true)
	w:advance(5)
	eq(#whisperedQs(w, TESTCHAR, offName) - base, 1, "1 Q in first opening round")
	r.W.UI.Toggle(false)
	w:advance(125)
	r.W.UI.Toggle(true)
	w:advance(5)
	eq(#whisperedQs(w, TESTCHAR, offName) - base, 1, "0 Qs in second opening round 125 s later (offline back-off)")
	r.W.UI.Toggle(false)
	w:advance(310)
	r.W.UI.Toggle(true)
	w:advance(5)
	eq(#whisperedQs(w, TESTCHAR, offName) - base, 2, "1 Q again after 300 s back-off")
	T.clean(w)
end)

-- 5. Fails today: window opens asks all 20 known drivers within 25 s;
--    re-opening within 120 s asks at most 8; opening > 120 s later asks all 20;
--    after opening round, 16-in-70s cap holds again.
test("hotfix 03 (5): window opens asks all 20 within 25s; burst gap 120s; cap holds after", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	r.W.Mod("Net.RingList").K.TURN_ON = false -- (the opening burst of a rider who does not ask in turn; with turns her opening is pinned in all_for_one_265_test)
	local names = addOnlineDrivers(w, r, 20, "OpenDrv")
	T.settle(w)
	w:advance(620) -- wait 10+ min with window closed so all are due and qSent is clear
	local before = #whisperedQs(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(25)
	local asked = {}
	local qs = whisperedQs(w, TESTCHAR)
	for i = before + 1, #qs do asked[r.W.Key(qs[i].target)] = true end
	for _, name in ipairs(names) do
		ok(asked[r.W.Key(name)], name .. " got Q within 25 s of opening window")
	end

	-- Close and re-open within 120 s: at most 8 asked
	r.W.UI.Toggle(false)
	w:advance(20)
	local before2 = #whisperedQs(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(15)
	local got2 = #whisperedQs(w, TESTCHAR) - before2
	ok(got2 <= 8, "re-open within 120 s asks at most 8 (got " .. got2 .. ")")

	-- Close and wait > 120 s from first opening (and > 60 s from last Q) -> asks all 20 again
	r.W.UI.Toggle(false)
	w:advance(125)
	local before3 = #whisperedQs(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(25)
	local asked3 = {}
	local qs3 = whisperedQs(w, TESTCHAR)
	for i = before3 + 1, #qs3 do asked3[r.W.Key(qs3[i].target)] = true end
	for _, name in ipairs(names) do
		ok(asked3[r.W.Key(name)], name .. " asked again on opening > 120 s after first opening")
	end

	-- After opening round, wait 75 s so opening Qs leave the 70 s window, then verify later 70 s <= 16
	w:advance(75)
	local tStart = #whisperedQs(w, TESTCHAR)
	w:advance(70)
	local laterQs = #whisperedQs(w, TESTCHAR) - tStart
	ok(laterQs <= 16, "ordinary rounds after opening respect 16-in-70s cap (got " .. laterQs .. ")")
	T.clean(w)
end)

-- 6. Channel freshness in opening round: heard 30 s ago -> no Q; heard 100 s ago -> gets Q.
test("hotfix 03 (6): opening round skips driver heard on channel 30s ago, asks one heard 100s ago", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	T.rider(w, ANITA)
	T.rider(w, BOB)
	local stamp = r.env.time()
	r.W.db.seenDrivers[r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 200 }
	r.W.db.seenDrivers[r.W.Key(BOB)] = { name = BOB, addr = BOB, at = stamp - 200 }
	T.settle(w)
	w:advance(310) -- past login Qs
	w:inject(BOB, makeD("Booty Bay"), "CHANNEL", r)
	w:advance(70) -- Bob heard 70 s ago
	w:inject(ANITA, makeD("Ratchet"), "CHANNEL", r)
	w:advance(30) -- Anita heard 30 s ago, Bob heard 100 s ago
	local aBefore = #whisperedQs(w, TESTCHAR, ANITA)
	local bBefore = #whisperedQs(w, TESTCHAR, BOB)
	r.W.UI.Toggle(true)
	w:advance(5)
	eq(#whisperedQs(w, TESTCHAR, ANITA) - aBefore, 0, "Anita heard on channel 30 s ago gets no Q")
	eq(#whisperedQs(w, TESTCHAR, BOB) - bBefore, 1, "Bob heard on channel 100 s ago gets Q")
	T.clean(w)
end)

-- 7. Contact loop: known driver also in contacts gets 1 Q in full round, 0 in closed round if not qualified.
test("hotfix 03 (7): known driver in contacts gets 1 Q in full round, 0 in closed round when unqualified", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	T.rider(w, BOB)
	-- BOB known only from a past ride (not in seenDrivers, not fav, not club) and also in contacts
	r.W.db.rides = { { driver = BOB, driverKey = r.W.Key(BOB), at = r.env.time() - 86400 * 30 } }
	r.W.db.peers = { [r.W.Key(BOB)] = { name = BOB, addr = BOB, at = r.env.time() - 10 } }
	T.settle(w)
	w:advance(650) -- past login Q and past 600 s contact gap
	-- Closed round: BOB is in KnownDrivers (from ride) but does not qualify for core scope -> 0 Qs
	local beforeCore = #whisperedQs(w, TESTCHAR, BOB)
	r.W.WhisperRound("core")
	w:advance(5)
	eq(#whisperedQs(w, TESTCHAR, BOB) - beforeCore, 0, "closed round does not ask unqualified known driver via contact loop")
	-- Full round: BOB gets exactly 1 Q, not 2
	local beforeFull = #whisperedQs(w, TESTCHAR, BOB)
	r.W.WhisperRound("full")
	w:advance(5)
	eq(#whisperedQs(w, TESTCHAR, BOB) - beforeFull, 1, "full round asks known+contact driver once, not twice")
	T.clean(w)
end)

-- 8. No Q at all while a ride is active, opening round included.
test("hotfix 03 (8): no Q while RideActive, opening round included", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	addOnlineDrivers(w, r, 5, "RideDrv")
	T.settle(w)
	w:advance(310)
	r.W.ride = { driver = "RideDrv01", addr = "RideDrv01", state = "accepted", startedAt = r.env.time() }
	local before = #whisperedQs(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(10)
	eq(#whisperedQs(w, TESTCHAR) - before, 0, "no Qs sent while RideActive is true, even on window open")
	r.W.ride = nil
	T.clean(w)
end)

-- 9. Founders, both ways (item 5):
--    (a) closed window: founder never heard gets no Q; founder heard two hours ago gets <= 4 in 1800 s;
--    (b) 12 due in one ordinary round: founder not picked ahead of a driver who answered 100 s ago;
--    (c) login round still asks a founder.
test("hotfix 03 (9): founders like anybody else in closed/ordinary rounds, still asked at login", function()
	local w = ringsOff(T.newWorld({ realm = T.H.FOUNDER_REALM }))
	local fNever = "Hayley Cab"
	local fSeen = "Farra Way"
	T.rider(w, fNever)
	T.rider(w, fSeen)
	local r = T.rider(w, TESTCHAR)
	local stamp = r.env.time()
	-- (heard two hours ago: a saved driver last heard over a day ago is not asked with the window closed, Net.Base longGone)
	r.W.db.seenDrivers[r.W.Key(fSeen)] = { name = fSeen, addr = fSeen, at = stamp - 7200 }
	T.settle(w)
	-- (c) login round asked founder
	ok(#whisperedQs(w, TESTCHAR, fNever) >= 1, "login round still asks founder")

	-- (a) closed window for 1800 s: fNever gets 0, fSeen gets <= 4
	local neverBase = #whisperedQs(w, TESTCHAR, fNever)
	local seenBase = #whisperedQs(w, TESTCHAR, fSeen)
	w:advance(1800)
	eq(#whisperedQs(w, TESTCHAR, fNever) - neverBase, 0, "closed window never asks unheard founder")
	local seenGot = #whisperedQs(w, TESTCHAR, fSeen) - seenBase
	ok(seenGot >= 1 and seenGot <= 4, "closed window asks seen founder every 600 s (got " .. seenGot .. ")")
	T.clean(w)

	-- (b) 12 names due in one ordinary round: 11 answered 100 s ago (tier 2) vs 1 founder (tier 3)
	w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	T.rider(w, "Hayley Cab")
	r = T.rider(w, TESTCHAR)
	local others = addOnlineDrivers(w, r, 11, "AnsDrv")
	T.settle(w)
	w:advance(310) -- past login Qs and 300 s cooldown
	local fb = r.W.Mod("Net.Base").fb
	local nowT = r.W.Mod("Net.Base").now()
	for _, name in ipairs(others) do
		local k = r.W.Key(name)
		fb.answeredAt[k] = nowT - 105
		fb.qAt[k] = nowT - 110
	end
	fb.qAt[r.W.Key("Hayley Cab")] = nowT - 310
	local fBefore = #whisperedQs(w, TESTCHAR, "Hayley Cab")
	r.W.WhisperRound("full")
	w:advance(15)
	eq(#whisperedQs(w, TESTCHAR, "Hayley Cab") - fBefore, 0, "founder (tier 3) not picked ahead of 11 answered drivers (tier 2)")
	T.clean(w)
end)

-- 10. Opening-round order (item 4): inside same tier, most recently heard (e.seen) is asked first;
--     in an ordinary round, order is today's (not e.seen newest-first).
test("hotfix 03 (10): opening round orders same tier by e.seen descending; ordinary round keeps today's order", function()
	local w = ringsOff(T.newWorld())
	local r = T.rider(w, TESTCHAR)
	local offsets = {}
	for i = 1, 20 do offsets[i] = (21 - i) * 60 end -- Driver01 oldest (1200s ago), Driver20 newest (60s ago)
	local names = addOnlineDrivers(w, r, 20, "OrdDrv", { atOffsets = offsets })
	T.settle(w)
	fastAdvance(w, 680) -- (2.6.5: no forced round after the silent ping, so the closed rounds fall at 300 s steps; open 85 s after one, when all are due)
	local before = #whisperedQs(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(25)
	local qs = whisperedQs(w, TESTCHAR)
	local firstTarget = qs[before + 1] and qs[before + 1].target
	local lastTarget = qs[before + 20] and qs[before + 20].target
	eq(r.W.Key(firstTarget), r.W.Key(names[20]), "opening round asks most recently heard driver first")
	eq(r.W.Key(lastTarget), r.W.Key(names[1]), "opening round asks oldest heard driver last")

	-- Ordinary round keeps today's order (not e.seen descending):
	-- Close window, wait 310 s so all are due again, then run an ordinary full round (window closed or via WhisperRound("full"))
	r.W.UI.Toggle(false)
	fastAdvance(w, 310)
	local fb = r.W.Mod("Net.Base").fb
	-- Give Driver01 (oldest seen) an older qAt than Driver20 so today's order picks Driver01 before Driver20
	fb.qAt[r.W.Key(names[1])] = fb.qAt[r.W.Key(names[1])] - 50
	local beforeOrd = #whisperedQs(w, TESTCHAR)
	r.W.WhisperRound("full")
	w:advance(15)
	local ordQs = whisperedQs(w, TESTCHAR)
	local ordFirst = ordQs[beforeOrd + 1] and ordQs[beforeOrd + 1].target
	eq(r.W.Key(ordFirst), r.W.Key(names[1]), "ordinary round keeps qAt order, not e.seen descending")
	T.clean(w)
end)

-- 11. Opening window within 10 s of login (before round.loginDone) still runs the opening burst.
test("hotfix 03 (11): opening window within 10s of login still runs 40-driver opening burst", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	r.W.Mod("Net.RingList").K.TURN_ON = false -- (the opening burst of a rider who does not ask in turn, as in (5))
	local names = addOnlineDrivers(w, r, 20, "EarlyDrv")
	w:advance(2) -- within 10 s of login, before round.loginDone
	r.W.UI.Toggle(true)
	w:advance(25)
	local asked = {}
	for _, m in ipairs(whisperedQs(w, TESTCHAR)) do
		asked[r.W.Key(m.target)] = true
	end
	for _, name in ipairs(names) do
		ok(asked[r.W.Key(name)], name .. " got Q when window opened within 10s of login")
	end

	-- Re-opening within 120 s after that does not re-trigger the opening burst (at most 8)
	r.W.UI.Toggle(false)
	w:advance(20)
	local before2 = #whisperedQs(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(15)
	local got2 = #whisperedQs(w, TESTCHAR) - before2
	ok(got2 <= 8, "re-open within 120 s after early-open burst asks at most 8 (got " .. got2 .. ")")
	T.clean(w)
end)

-- 12. Unhiding a whisper+channel driver between 150 s and 660 s restores her; after 660 s drops her.
test("hotfix 03 (12): unhiding whisper+channel driver between 150s and 660s restores her; after 660s drops her", function()
	local w = T.newWorld()
	w:addBot(BOB)
	local r = T.rider(w, TESTCHAR)
	local aKey = r.W.Key(ANITA)
	T.settle(w)
	w:inject(ANITA, makeD("Ratchet"), "WHISPER", r)
	w:advance(10)
	w:inject(ANITA, makeD("Ratchet"), "CHANNEL", r)
	r.W.HideDriver(ANITA, true)
	eq(r.W.drivers[aKey], nil, "hidden driver removed from W.drivers")
	w:advance(300) -- 310 s from whisper (< 660 s), 300 s from channel (> 150 s)
	r.W.HideDriver(ANITA, false)
	ok(r.W.drivers[aKey] ~= nil, "whisper+channel driver restored on unhide between 150s and 660s")

	-- Hide again and advance past 660 s from whisper -> unhide does not restore expired driver
	r.W.HideDriver(ANITA, true)
	w:advance(360) -- 670 s from whisper (> 660 s), 660 s from channel (> 150 s)
	r.W.HideDriver(ANITA, false)
	eq(r.W.drivers[aKey], nil, "whisper+channel driver not restored after 660s from whisper")
	T.clean(w)
end)
