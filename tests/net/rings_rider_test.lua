-- Tests of the rider's side of the rings build, section A (Net.RingRider, switch W.RINGS_ON alone, today's messages only):
--   a. off = unchanged: with the switch off a rider with 30 seen names, founders and answering drivers sends the same
--      messages as the addon with the build stripped away
--   b. who is asked first: favourites and the lately answered, then seen drivers in a fresh random order, then names
--      waiting to be confirmed, contacts, the Helper file, built-in starter names and the founders last
--   c. back-off: three rounds in a row that nobody answers, then waits of about 30, 60 and 120 seconds; one answer
--      resets it; "Ping drivers" (a forced round) still goes; never more than today's per-minute Q cap
--   d. a random 0.1 to 1.0 s before the first question when the window opens; a closed window is unchanged
-- Helpers: tests/lib/rings.lua (R.on switches the build on, R.strip takes it away).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR, ANITA = T.TESTCHAR, T.ANITA

-- "Seen Drivera", "Seen Driverb", ...: a name the game accepts (letters only) for the number i
local function seenName(i)
	return "Seen Driver" .. string.char(97 + (i - 1) % 26) .. string.char(97 + math.floor((i - 1) / 26))
end

-- A rider on the founders' realm who has seen n drivers (all online and silent: bots) lately. opts.rewrite: R.on, R.off.
local function makeRider(seed, n, opts)
	opts = opts or {}
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM, seed = seed })
	local r = R.rider(w, TESTCHAR, { rewrite = opts.rewrite or R.off })
	local stamp = r.env.time()
	local seen = {}
	for i = 1, n do
		local name = seenName(i)
		w:addBot(name, { spot = "Ratchet" })
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i }
		seen[r.W.Key(name)] = name
	end
	return w, r, seen
end

local function qTargets(w)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", TESTCHAR, "WHISPER")) do out[#out + 1] = m.target end
	return out
end

local function emptyList(list) for k in pairs(list) do list[k] = nil end end

-- (a) the switch off: the same as the stripped addon
test("rings rider: with the switch off the rounds are the same as in the addon without the build", function()
	local function scene(w, co)
		local r = R.rider(w, TESTCHAR, co)
		local d = R.driver(w, ANITA, co)
		local stamp = r.env.time()
		for i = 1, 30 do
			local name = seenName(i)
			w:addBot(name, { spot = "Ratchet" })
			r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i }
		end
		r.W.db.seenDrivers[r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 5 }
		r.W.db.favs[r.W.Key(seenName(3))] = true
		T.settle(w)
		T.goOnline(d)
		r.W.UI.Toggle(true)
		w:advance(200)
		r.W.Ping()
		w:advance(200)
		return { sees = r.W.drivers["anita lift"] ~= nil }
	end
	local s = R.same(scene, { world = { realm = T.H.FOUNDER_REALM } })
	eq(table.concat(s.problems, "\n"), "", "no difference with the switch off")
	ok(#s.off.traffic > 30, "the scene sends real traffic (" .. #s.off.traffic .. " lines)")
	T.clean(s.off.world)
	T.clean(s.stripped.world)
end)

-- (b) the order
-- The names in the order each was first asked, over eight rounds 16 s apart (the back-off is wiped before each round
-- so that this checks the order alone).
local function firstAsked(seed, rewrite)
	local w, r, seen = makeRider(seed, 30, { rewrite = rewrite })
	local fb = r.W.Mod("Net.Base").fb
	local Mod = r.W.Mod("Net.RingRider")
	T.settle(w, 100) -- (the login round and the silent-channel round are part of the order)
	for _ = 1, 8 do
		emptyList(fb.qSent)
		if Mod and Mod.reset then Mod.reset() end
		r.W.WhisperRound("full")
		w:advance(16)
	end
	local list, got = {}, {}
	for i, name in ipairs(qTargets(w)) do
		if not got[name] then
			got[name] = true
			list[#list + 1] = name
		end
	end
	local W = r.W
	T.clean(w)
	return list, seen, W
end

test("rings rider: first contact order: seen names first, in a fresh random order; founders and starter names last", function()
	-- the switch off: the founders are everybody's first whisper (today)
	local off, _, Woff = firstAsked(7, R.off)
	local founderAt
	for i, name in ipairs(off) do
		if Woff.CREATOR[Woff.Key(name)] then founderAt = founderAt or i end
	end
	ok(founderAt and founderAt <= 8, "off: a founder is in the first round (today's order), at " .. tostring(founderAt))
	-- on
	local a, seen, W = firstAsked(7, R.on)
	local lastSeen, firstOther, nSeen = 0, nil, 0
	for i, name in ipairs(a) do
		if seen[W.Key(name)] then lastSeen, nSeen = i, nSeen + 1
		elseif not firstOther then firstOther = i end
	end
	eq(nSeen, 30, "all 30 seen names were asked")
	ok(firstOther and firstOther > lastSeen, "every seen name is asked before any founder or starter name (last seen " .. lastSeen .. ", first other " .. tostring(firstOther) .. ")")
	-- the same seed: the same order; another seed: another order
	local a2 = firstAsked(7, R.on)
	eq(table.concat(a2, ","), table.concat(a, ","), "the same seed gives the same order")
	local b = firstAsked(8, R.on)
	ok(table.concat(b, ",", 1, 8) ~= table.concat(a, ",", 1, 8), "another seed gives another order in the first round")
	local c = firstAsked(9, R.on)
	ok(table.concat(c, ",", 1, 8) ~= table.concat(b, ",", 1, 8) and table.concat(c, ",", 1, 8) ~= table.concat(a, ",", 1, 8), "a third seed differs from both")
end)

test("rings rider: the tier of each kind of name: favourites, answered, seen (random), confirm, contacts, Helper, starter, founders", function()
	local w, r = makeRider(3, 0, { rewrite = R.on })
	local Mod = r.W.Mod("Net.RingRider")
	local fb = r.W.Mod("Net.Base").fb
	ok(Mod and Mod.tier, "Net.RingRider has tier")
	local function today(e)
		if e.founder or e.fav then return 1 end
		return 3
	end
	local t = 1000
	fb.answeredAt["lately answered"] = t - 20
	fb.answeredAt["long ago answered"] = t - 900
	local tier = Mod.tier(function(e)
		if e.unconfirmed then return 4 end
		if e.contact then return 5 end
		if e.helper and not e.fav and not e.seen then return 6 end
		if e.seed then return 7 end
		return today(e)
	end, t)
	local fav = tier({ key = "fav one", fav = true })
	local founderFav = tier({ key = "founder fav", founder = true, fav = true })
	local answered = tier({ key = "lately answered", seen = 1 })
	local club = tier({ key = "club one", club = true })
	local seenA, seenB = tier({ key = "seen a", seen = 1 }), tier({ key = "seen b", seen = 1 })
	local oldAnswer = tier({ key = "long ago answered", seen = 1 })
	local unconf = tier({ key = "unconfirmed one", unconfirmed = true })
	local contact = tier({ key = "contact one", contact = true })
	local helper = tier({ key = "helper one", helper = true })
	local seed = tier({ key = "seed one", seed = true })
	local founder = tier({ key = "founder one", founder = true })
	eq(fav, 1, "a favourite is first")
	eq(founderFav, 1, "a favourite who is a founder stays a favourite")
	ok(answered > fav and answered < seenA, "a driver who answered lately comes after favourites, before seen names")
	eq(club, answered, "the community's online members share that tier (as today)")
	ok(seenA > answered and seenA < unconf, "a seen name: after the answered, before names to confirm")
	ok(oldAnswer > answered and oldAnswer < unconf, "an answer from long ago is a seen name")
	ok(seenA ~= seenB, "seen names get different random keys")
	eq(tier({ key = "seen a", seen = 1 }), seenA, "the same name keeps its key within the round")
	ok(unconf < contact and contact < helper and helper < seed and seed < founder, "confirm, contacts, Helper, starter names, founders")
	local again = Mod.tier(function() return 3 end, t)
	ok(again({ key = "seen a", seen = 1 }) ~= seenA, "a fresh shuffle each round")
	T.clean(w)
end)

-- (c) back-off
-- One round the way a tick would start it, with the allowance and the earlier questions forgotten so that only this
-- module decides whether it goes.
local function attempt(r, force)
	local fb = r.W.Mod("Net.Base").fb
	emptyList(fb.qSent)
	emptyList(fb.qAt)
	return r.W.WhisperRound("full", force)
end

-- Starts rounds the way a rider with nobody answering would; returns the times the rounds went at.
local function silentRounds(w, r, count, limit)
	local starts = {}
	for _ = 1, limit do
		if attempt(r) > 0 then
			starts[#starts + 1] = w.time
			w:advance(20) -- the round is judged 8 s after its last question
		else
			w:advance(1)
		end
		if #starts >= count then break end
	end
	return starts
end

test("rings rider: three silent rounds, then waits of about 30, 60 and 120 s, staying at 120; one answer resets it", function()
	local w, r = makeRider(11, 60, { rewrite = R.on })
	T.settle(w, 100) -- (the login round and the one silent-channel round, 75 s after the ping, are over)
	local Mod = r.W.Mod("Net.RingRider")
	Mod.reset()
	local starts = silentRounds(w, r, 7, 1500)
	eq(#starts, 7, "seven rounds went")
	local g = {}
	for i = 2, #starts do g[i - 1] = starts[i] - starts[i - 1] end
	ok(g[1] < 25 and g[2] < 25, "the first rounds (twice 20 s apart here) are not held back: " .. g[1] .. ", " .. g[2])
	local function within(v, a, b, what) ok(v >= a and v <= b, what .. ": " .. v .. " s, expected " .. a .. " to " .. b) end
	within(g[3], 24, 37, "after the third silent round the wait is about 30 s")
	within(g[4], 48, 73, "then about 60 s")
	within(g[5], 96, 145, "then about 120 s")
	within(g[6], 96, 145, "and it stays at about 120 s")
	local st = Mod.stats()
	ok(st.fails >= 6, "the failures are counted (" .. tostring(st.fails) .. ")")
	-- in the middle of a wait: held back, but "Ping drivers" and a forced round still go
	eq(attempt(r), 0, "held back inside the wait")
	ok(Mod.stats().held >= 1, "the held rounds are counted")
	ok(attempt(r, true) > 0, "a forced round goes at once")
	emptyList(r.W.Mod("Net.Base").fb.qAt)
	emptyList(r.W.Mod("Net.Base").fb.qSent)
	ok(r.W.Ping(), "Ping drivers sends, even while backing off")
	w:advance(20)
	-- one answer from any driver resets it
	eq(attempt(r), 0, "still held back (the forced rounds did not lift the wait)")
	w:inject(ANITA, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~2.6.2", "WHISPER", r)
	w:advance(1)
	ok(attempt(r) > 0, "an answer resets the back-off: the next round goes at once")
	eq(Mod.stats().fails, 0, "the failures are forgotten")
	T.clean(w)
end)

test("rings rider: a bounce (No player named) is a failure for that driver at once, as today", function()
	local w, r = makeRider(12, 0, { rewrite = R.on })
	T.settle(w, 40)
	local fb = r.W.Mod("Net.Base").fb
	local name = "Gone Driver"
	r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = r.env.time() - 5 }
	emptyList(fb.qAt)
	emptyList(fb.qSent)
	r.W.WhisperRound("full", true)
	w:advance(20)
	ok(fb.offlineUntil[r.W.Key(name)] and fb.offlineUntil[r.W.Key(name)] > r.env.GetTime(), "the offline mark is set at once")
	T.clean(w)
end)

test("rings rider: with a silent crowd the per-minute Q cap holds and the build never asks more than the addon without it", function()
	local function run(rewrite)
		local w, r = makeRider(21, 60, { rewrite = rewrite })
		T.settle(w, 12)
		r.W.UI.Toggle(true)
		local t0 = w.time
		w:advance(900)
		local times, all = {}, {}
		for _, m in ipairs(T.msgs(w, "Q", TESTCHAR, "WHISPER")) do
			all[#all + 1] = m.at
			-- (the first minute is the window-opening burst of the addon, paced by its own rule: not an ordinary round)
			if m.at >= t0 + 60 then times[#times + 1] = m.at end
		end
		T.clean(w)
		return times, r.W.Mod("Net.Base").NETK.Q_CAP, all
	end
	local on, cap, onAll = run(R.on)
	local _, _, off = run(R.off)
	local worst = 0
	for i = 1, #on do
		local n = 0
		for j = i, #on do
			if on[j] - on[i] < 60 then n = n + 1 end
		end
		worst = math.max(worst, n)
	end
	on = onAll
	ok(worst <= cap, "never more than " .. cap .. " questions in any 60 s after the opening burst (worst " .. worst .. ")")
	ok(#on > 0 and #on <= #off, "no more questions than without the build: " .. #on .. " / " .. #off)
end)

-- (d) random delays
test("rings rider: the first question when the window opens waits 0.1 to 1.0 s, a different time each time; a closed window is unchanged", function()
	local delays, seen = {}, {}
	for seed = 31, 38 do
		local w, r = makeRider(seed, 20, { rewrite = R.on })
		T.settle(w, 40)
		local fb = r.W.Mod("Net.Base").fb
		emptyList(fb.qAt)
		emptyList(fb.qSent)
		local before = #T.msgs(w, "Q", TESTCHAR, "WHISPER")
		r.W.UI.Toggle(true)
		local t0 = w.time
		eq(r.W.WhisperRound("full"), 0, "seed " .. seed .. ": the round of an opening window is deferred")
		eq(#T.msgs(w, "Q", TESTCHAR, "WHISPER"), before, "nothing is sent at that instant")
		w:advance(3)
		local qs = T.msgs(w, "Q", TESTCHAR, "WHISPER")
		ok(#qs > before, "the round goes after the delay")
		local d = qs[before + 1].at - t0
		ok(d >= 0.1 - 1e-6 and d <= 1.05, "seed " .. seed .. ": first question after " .. d .. " s")
		delays[#delays + 1] = d
		seen[string.format("%.2f", d)] = true
		-- a forced round (Ping drivers) is not deferred
		emptyList(fb.qAt)
		emptyList(fb.qSent)
		ok(r.W.WhisperRound("full", true) > 0, "a forced round goes at once")
		T.clean(w)
	end
	local distinct = 0
	for _ in pairs(seen) do distinct = distinct + 1 end
	ok(distinct >= 3, "the delays differ from seed to seed (" .. distinct .. " distinct)")
	-- the window closed: the first question goes at the same instant with and without the build
	local function firstQ(rewrite)
		local w = makeRider(41, 5, { rewrite = rewrite })
		T.settle(w, 30)
		local qs = T.msgs(w, "Q", TESTCHAR, "WHISPER")
		local at = qs[1] and qs[1].at
		T.clean(w)
		return at
	end
	local a, b = firstQ(R.on), firstQ(R.off)
	ok(b ~= nil, "switch off: the login round asks")
	-- (changed by the ring closure part: with the switch on a closed window asks only favourites and drivers at a watched
	-- place; this rider has neither, so her closed window asks nobody. It was: the first question at the same instant.)
	eq(a, nil, "switch on: a closed window with no favourite and no watch asks nobody")
end)

test("rings rider: a confirm round (names passed on in a K) is not held by the back-off; stats().backingOff follows the clock", function()
	local w, r = makeRider(12, 60, { rewrite = R.on })
	T.settle(w, 100)
	local Mod = r.W.Mod("Net.RingRider")
	Mod.reset()
	silentRounds(w, r, 4, 1500)
	ok(Mod.stats().backingOff, "after silent rounds she is backing off")
	eq(attempt(r), 0, "a full round is held")
	-- a name from a K waits to be confirmed: its round goes at once
	local fb = r.W.Mod("Net.Base").fb
	local name = "Passed Ona"
	w:addBot(name, { spot = "Ratchet" })
	local key = r.W.Key(name)
	fb.unconfirmed[key] = { key = key, name = name, at = r.env.time(), from = "x", tries = 0 }
	r.W.UI.Toggle(true) -- (a closed window confirms nobody with the switch on: the ring closure part opens it for this round)
	local before = #qTargets(w)
	local n = r.W.WhisperRound("confirm")
	ok(n > 0, "the confirm round queued the name (" .. tostring(n) .. ")")
	w:advance(3)
	r.W.UI.Toggle(false)
	local asked = false
	for i = before + 1, #qTargets(w) do if qTargets(w)[i] == name then asked = true end end
	ok(asked, "and the question went out while she was backing off")
	-- the clock passes the wait: no longer backing off, though nobody answered
	w:advance(200)
	ok(not Mod.stats().backingOff, "backingOff is false once the clock is past the wait")
	T.clean(w)
end)

-- Drift guard: every place outside the ring files that reads the driver table (W.drivers, W.DriversSorted, W.DriverList). A told row
-- (a row made from what a home said) is for the rider's own list and nothing else: a reader that toasts, saves, sends, counts toward a
-- decision, picks a driver by itself, books, pays, rates, pins or flies must skip it (one hook line). The decision for each reader is in
-- the note of the rider side (the table of readers). A new reader, or a reader that went, fails this test.
-- (2.6.5, Net/Flights.lua unasked and flyLater: whether this peer is an open driver, to send her nothing unasked: a told row
-- does not count.)
-- (2.7.0, Net/Flights.lua readsNewTowns: whether a peer's beacon said 2.7.0, to send her prices naming the new towns: a told
-- row does not count.)
-- (2.6.5, Net/Discovery.lua keepAlive: the one question to a whisper-heard driver before her row lapses is a send: it skips a told row.)
-- (2.6.5, Net/Beacons.lua tickPush: a closing driver's X to the drivers she holds is a send: it skips a told row.)
-- (2.6.5, Net/Beacons.lua drainOwed: that X, still waiting, is dropped once the driver is no longer held first-hand: a told
-- row does not keep it.)
-- (2.6.5, Net/Discovery.lua W.DirectoryNames: a founder's client passes on the name of a driver it still lists. It is a send: a told
-- row does not count.)
-- (2.6.5, /wuber netreport: Net/Base.lua's once-a-second sample and UI/Bug.lua's "rings: told=" count only count the rows
-- listed, told ones among them, for a report the player copies: nothing is sent, saved, picked or booked.)
-- (2.6.5 channel power: Net/ChannelSlots.lua's voice check skips told rows; Net/Inbox.lua's order check only asks whether
-- a row is held, to keep its number longer: neither toasts, saves, sends, counts, auto-picks or books)
-- (2.6.5, Net/Discovery.lua round, the cold start: whether the rider lists nobody at all, to ask every kept starter name. A told row
-- counts as somebody: it only means fewer questions, never a send, toast or booking. The same round's sends, one by one: a
-- driver listed by then means the cold round's starter names not sent yet stay unasked, again only fewer questions.)
-- (2.6.5, Net/Discovery.lua noChannel: whether the channel has told the rider of any driver, else the Helper's head start
-- holds. A told row is skipped: it is not the channel's word.)
-- (2.6.5, Net/ChannelSlots.lua cold ask: whether the rider lists nobody at all, to send one channel question and to set a
-- silent name aside. A told row counts as somebody: it only means fewer questions, never a toast, save, count or booking.)
-- (2.7.0, UI/Stow/Card.lua: the open driver and price on a Stowaway spot's row, through DriverList.OpenFor, which leaves told
-- rows out: shown only, no toast, save, send, count, auto-pick or booking)
-- (2.7.0, Net/Rides.lua N handler: a driver's version picks the words of a "blocked" answer to a rider in their group.
-- A told row's version only changes those words: never a toast, save, send, count or booking.)
-- (2.8, UI/Moments.lua still: a held "driver online" note asks whether that driver still drives before it shows. It can lead to a
-- toast, so a told row does not count: the note is dropped. Test: tests/quiet/quiet_rules_test.lua.)
-- (2.7.x, UI/Driver/Reach.lua: whether another Wuber was heard on the riders' channel lately, for the driver's own "Can riders
-- see you?" row. A told row is skipped: hearsay is no proof. Shown only: no toast, save, send, count, auto-pick or booking.)
-- (Net/Heard.lua "Say thanks": a seller or summoner listed as a driver gets no thank-you card. A told row counts: it only means no card,
-- never a toast, save, send, count or booking.)
-- (2.8.1, UI/Driver/Demand.lua ridersLooking: reads W.drivers directly instead of UI.Drivers() for speed; skips told rows, shown only:
-- no toast, save, send, count, auto-pick or booking.)
-- (2.9.0 GLOW UP: Net/Beacons.lua W.GlowOf reads a row's glow field (field 30) for the stars over a driver's head; Net/Rides.lua
-- W.GlowDriverRow reads it for the pay card's GLOW UP forecast; FX/Nameplates.lua GL.anyLit (two lines: is anybody lit, to run the
-- sweep at all), GL.try and the sweep (a driver who just rose: the tier-up burst, and its glowRoseAt mark cleared). A told row may
-- light the picture: shown only, never a toast, save, send, count, auto-pick, booking or payment change.)
-- (2.9.0, UI/InFlight.lua the realm type question: W.DriversSorted only asks whether anybody is listed, to leave the question
-- for later; a told row counts, as it only means no card: never a toast, save, send, count, auto-pick or booking.)
-- (UI/Rider/Confirm.lua updateWhere: Ride home's "Where to?" was in Home.lua; it leaves told rows out)
-- (2.9.2, Places right now: Net/DriverList.lua quickSignature + PlaceSummary and UI/Driver/Demand.lua W.DriverList read W.drivers
-- for the calm read-only view only: never a toast, save, send, count, auto-pick or booking.)
-- (2.9.5: PlaceSummary asks whether my OWN key is in the table, so my own beacon is not counted twice; no other row is used)
-- The list itself is tests/net/driver-readers.txt, one reader a line, so that two changes that each add a reader do not clash
-- (tools/v3/merge_lists.py). A new reader says there, in a few words, what it does with a told row.
local READERS, UNSAID = {}, {}
for line in (assert(R.readFile(T.dir .. "/net/driver-readers.txt")) .. "\n"):gmatch("([^\n]*)\n") do
	local rel, n, why = line:match("^([^#\t]+)\t(%d+)\t?([^\t]*)$")
	if rel then
		READERS[rel] = tonumber(n)
		if not why:find("%S+%s+%S+") then UNSAID[#UNSAID + 1] = rel end
	end
end

-- (the cut for 3.0: the driver's own note rows, which take W.DriverList.CleanNote and no row of the table, went from Rows.lua to Pages.lua)

-- (2.9.6, Net/Vig.lua: the question for a VIG proof is a send: it skips told rows. Its other line only moves a row between the
-- listed and the hidden ones, where W.IsHidden says. Net/Beacons.lua W.HeardDriver, one line for what five files asked by
-- themselves, "is this another Wuber driver": as before a told row counts, which only means no automatic answer, no lead, no
-- place in my queue, no "busy" mark and no thank-you card: never a toast, save, send, count, auto-pick or booking.)
-- (W.VigOther, the third line: whether a row belongs to the same sender as the proof. It compares and answers yes or no, a told
-- row included: nothing is sent, saved, counted, picked or booked by it.)
-- (Net/Beacons.lua hourLook: takes the WUBER HOUR mark off every row when the hour is over; a told row never has one: nothing is
-- sent, saved, counted, picked or booked.)
READERS["Net/Vig.lua"] = 3
-- (2.9.15, Net/Vig.lua TransportMod.proofWanted, one line: whether a question that goes to this driver anyway also asks for their VIG
-- proof. A told row is left out: only somebody with the driver's own word is told so in field 11. The question goes either
-- way; nothing is saved, picked or booked.)
READERS["Net/Vig.lua"] = READERS["Net/Vig.lua"] + 1
-- (Net/Beacons.lua, SETTINGS "ruleset": the player picked the realm type, and the rows whose driver said another one with their own
-- word go; a told row has no such word and stays until its driver is heard: nothing is saved, sent or counted from it)
-- (the same place, a wrong pick put right: a row with no word of its own gets the new type, a told row too, whose type is always
-- mine: nothing is sent, counted, picked or booked by it)
READERS["Net/Beacons.lua"] = READERS["Net/Beacons.lua"] + 4
READERS["Net/Heard.lua"] = READERS["Net/Heard.lua"] - 1
for _, rel in ipairs({ "Drive/AutoLines.lua", "Drive/Leads.lua", "Drive/Queue.lua", "Net/BusyZones.lua" }) do READERS[rel] = nil end

-- (2.9.6, Net/ChannelSlots.lua listsFew: how many drivers she heard herself, to look for more on the next channel names. Told rows
-- are left out of the count, as hearsay proves nobody: no toast, save, count, auto-pick or booking.)
READERS["Net/ChannelSlots.lua"] = READERS["Net/ChannelSlots.lua"] + 1

-- (2.9.9, Net/ChannelSlots.lua coldKnown: an open driver who hears a new rider's question asks whether another driver she heard
-- there is on her list as open. Told rows are left out; it only settles who of them answers: no toast, save, count, auto-pick or
-- booking.)
READERS["Net/ChannelSlots.lua"] = READERS["Net/ChannelSlots.lua"] + 1

-- (2.9.6, Net/Rides.lua Mod.watchGroup: whether the driver who has accepted my own ride has a Wuber that understands "I sit in another
-- group". The message goes to that driver's address, taken from the ride; a told row's version can only leave it out, and the ride then
-- goes on as with an older driver: no toast, save, count, auto-pick or booking.)
READERS["Net/Rides.lua"] = READERS["Net/Rides.lua"] + 1

-- (2.9.9, Net/ChannelSpread.lua, seven lines. Whether she lists anybody at all, to look at stops fast: a told row counts as somebody,
-- it only means fewer looks, and each told driver is asked themselves by the turns. How many drivers she heard herself, and which
-- were met on a stop: told rows are left out of both. Who was listed before a round of looks: a told row counts, it only means no
-- further round. The names passed on to a new rider, a send: told rows are left out. Whether one of those listed may be of use to
-- her, and whether a driver on a stop knows the asker as a driver already (then no second answer for a while): told rows are left
-- out of both. No toast, save, count, auto-pick or booking.)
READERS["Net/ChannelSpread.lua"] = 7

-- (2.9.6, Net/Beacons.lua priceLook, two lines: a lowered price settles before it counts for the order; when that is over, the rows it
-- held are looked at again and the lists are told once. It goes by the driver's own word alone, a told row has no such record: nothing
-- is sent, saved, counted, picked or booked by it.)
READERS["Net/Beacons.lua"] = READERS["Net/Beacons.lua"] + 2

-- (2.9.8, Net/Beacons.lua W.VigStanding: asks W.DriverList.FreeOnly about the one row it is given, and reads no table. A told row can be
-- given; it stands behind every row heard first-hand before this is asked (W.OwnWordFirst, the lists' own rule), and a booking leaves it
-- out: nothing is sent, saved, counted, picked or booked by it.)
READERS["Net/Beacons.lua"] = READERS["Net/Beacons.lua"] + 1

-- (2.9.11, Net/ChannelScale.lua "Both names", seven lines. Whether a driver lives on my second name, whether one is heard on a name,
-- and whether another driver's word is what I would say too: they go by what was heard on a channel from the driver, which a told row
-- never has. Whose close, change or row a driver passes on to the other name, a send: told rows are left out of all three, so
-- hearsay is never passed on. No toast, save, count, auto-pick or booking.)
-- The seventh, byLastName: only when my own next beacon is due; it reads chanOn, which a driver's own message on a channel sets, so
-- a told row never counts.
READERS["Net/ChannelScale.lua"] = 7

-- (2.9.21, the order of the questions that wait in the outbox, Mod.toldFirst. Net/Beacons.lua, one line: a question to somebody who is
-- listed keeps its place, a told row like any other. It sends, saves and counts nothing.)
READERS["Net/Beacons.lua"] = READERS["Net/Beacons.lua"] + 1

-- (3.0.0, Net/Beacons.lua Mod.namesake: whether a beacon of a listed name is another server's player: it passes over a told row, whose
-- driver said nothing yet, and reads the one row it was given: nothing is sent, saved, counted, picked or booked by it.)
READERS["Net/Beacons.lua"] = READERS["Net/Beacons.lua"] + 1

-- (3.0.1, Net/Beacons.lua, three lines: a fare under the lowest one is offered to nobody. cheap reads the one row it is asked about, a
-- told row as well: it is left out like any other, and never warned of, sent or saved. hourLook, two lines, lays the rows that WUBER
-- HOUR alone let ask less aside when the hour is over; a told row never has that mark, and one with such a fare is dropped there.)
READERS["Net/Beacons.lua"] = READERS["Net/Beacons.lua"] + 3

-- (3.0.0, Net/Discovery.lua Mod.placePicked: whom to ask once more at a place picked. A told row's driver is asked too, one plain question
-- inside the usual cap, as nobody heard them say so themselves; nothing is taken from the row, saved, counted, picked or booked.)
READERS["Net/Discovery.lua"] = READERS["Net/Discovery.lua"] + 1

-- (3.0.4, Net/DriverList.lua "One group, one turn": seenTogether's caller and together read the rows of two drivers seen in my own group.
-- A told row is left out in both: only what a driver said themselves counts. Nothing is sent, picked or booked by it.)
READERS["Net/DriverList.lua"] = READERS["Net/DriverList.lua"] + 2

test("rings rider: the readers of the driver table are the ones decided on: a new reader must be judged against a told row", function()
	local files, root = R.wuberFiles()
	local found = {}
	for _, rel in ipairs(files) do
		if not R.isRingFile(rel) then
			local text = R.readFile(root .. "/" .. rel)
			local n = 0
			for line in (text .. "\n"):gmatch("([^\n]*)\n") do
				if not line:match("^%s*%-%-") then
					local code = line:gsub("%-%-.*$", "")
					if code:find("W%.drivers[^%w_]") or code:find("W%.drivers$") or code:find("W.DriversSorted", 1, true)
						or code:find("W.DriverList", 1, true) or code:find("DL%.Sorted") or code:find("DL%.OpenFor") then
						n = n + 1
					end
				end
			end
			if n > 0 then found[rel] = n end
		end
	end
	local problems = {}
	for rel, n in pairs(found) do
		if READERS[rel] ~= n then problems[#problems + 1] = rel .. ": " .. n .. " reader line(s), decided " .. tostring(READERS[rel] or 0) end
	end
	for rel, n in pairs(READERS) do
		if not found[rel] then problems[#problems + 1] = rel .. ": decided " .. n .. ", found none" end
	end
	for _, rel in ipairs(UNSAID) do problems[#problems + 1] = rel .. ": tests/net/driver-readers.txt does not say what it does with a told row (third column)" end
	table.sort(problems)
	eq(table.concat(problems, "\n"), "", "a reader of the driver table appeared or went: decide whether it may act on a told row (a row from hearsay: no toast, save, send, count, auto-pick, booking), put it in the reader table of 06-rider-side.md, then update tests/net/driver-readers.txt")
end)

-- The expiry pass is one takeover line in W.ExpireDrivers (Net.Rings asks Net.RingRider for a told row's life first): a row nobody
-- tracks is dead at once, a tracked one lives by the rider's rules, and today's rule is for everybody else.
test("rings rider: the expiry pass takes a told row's life from Net.RingRider (0 for a row nobody tracks), today's rule for others", function()
	local w, r = makeRider(34, 0, { rewrite = R.on })
	T.settle(w, 5)
	local W = r.W
	local now = r.env.GetTime()
	local function row(key, told)
		local d = { key = key, name = key, addr = key, state = "open", price = 5000, heard = now - 5, whisperAt = now - 5, via = "WHISPER", dest = "Ratchet" }
		if told then d.told, d.toldBy, d.toldAt, d.toldAge = true, "x", now - 5, 0 end
		return d
	end
	eq(W.Mod("Net.RingRider").ttl(row("untracked", true)), 0, "an untracked told row has a life of 0")
	eq(W.Mod("Net.RingRider").ttl(row("plain", false)), nil, "nobody else is asked of it")
	W.drivers["untracked"] = row("untracked", true)
	W.drivers["plain"] = row("plain", false)
	W.hiddenDrivers["hiddentold"] = row("hiddentold", true)
	W.ExpireDrivers()
	eq(W.drivers["untracked"], nil, "the told row nobody tracks is gone in the first pass")
	eq(W.hiddenDrivers["hiddentold"], nil, "and so is a hidden one")
	ok(W.drivers["plain"] ~= nil, "a whispered driver heard 5 s ago is kept by today's rule")
	T.clean(w)
end)

-- The window opening: the other team's burst (a question to every known driver, up to 40, when the window opens) is not taken over by the
-- build: it goes out to the same names as without the build, 0.1 to 1.0 s later (the delay of the first question), paced by the budget.
test("rings rider: the window opening: the burst goes out to the same names as without the build, 0.1 to 1.0 s later", function()
	local function opened(rewrite)
		local w, r = makeRider(33, 20, { rewrite = rewrite })
		T.settle(w, 40) -- (the login round and its spaced questions are over before the window opens)
		local fb = r.W.Mod("Net.Base").fb
		emptyList(fb.qAt)
		emptyList(fb.qSent)
		local before = #T.msgs(w, "Q", TESTCHAR, "WHISPER")
		r.W.UI.Toggle(true)
		local t0 = w.time
		w:advance(30)
		local qs, names, n = T.msgs(w, "Q", TESTCHAR, "WHISPER"), {}, 0
		for i = before + 1, #qs do
			if not names[qs[i].target] then names[qs[i].target] = true n = n + 1 end
		end
		local first = qs[before + 1] and (qs[before + 1].at - t0)
		T.clean(w)
		return names, n, first
	end
	local offNames, offN, offFirst = opened(R.off)
	ok(offN >= 20, "without the build all twenty seen drivers (and the founders) are asked at the opening (" .. offN .. ")")
	local onNames, onN, onFirst = opened(R.on)
	ok(onN >= 20, "with the build the burst goes out too (" .. onN .. ")")
	for name in pairs(offNames) do
		if name:find("^Seen Driver") then ok(onNames[name], name .. " is asked with the build too") end
	end
	ok(onFirst and offFirst, "both asked")
	local lag = onFirst - offFirst
	ok(lag >= 0.1 - 1e-6 and lag <= 1.05, "the build's first question comes " .. tostring(lag) .. " s after today's")
end)
