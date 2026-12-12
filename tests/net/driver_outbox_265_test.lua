-- Tests for 2.6.5, a busy driver's outbox. Real traffic (11 Dec 2026) showed a driver sending 44 messages a minute and
-- counting 55 a minute as dropped, while about 45 questions (Q), 43 shared flight prices (F) and some names (K) a minute
-- came in from clients of 2.6.3 and older. What these pin:
--   1. under such a flood every asker still gets the driver's answer quickly, and next to nothing is dropped: a flight
--      price is no longer offered to a full outbox at every whisper heard (and counted as dropped each time);
--   2. what is dropped is counted by kind (W.net.droppedBy), so the Lab line can say what was lost;
--   3. a K (names for a peer to try) waits behind answers and questions and no longer holds a driver's answers back;
--   4. with the whisper line full, an answer or a question takes the place of a waiting K instead of being dropped;
--   5. the same K is not whispered twice to the same player within a few seconds.
-- The pace itself (1 message a second, a burst of 4) is unchanged: test 1 checks that too.
-- WUBER_LIST_SEED=n runs the file with another seed (a sweep before a push: the hosted runners draw other numbers).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA = T.ANITA
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5

local TOWNS = { "orgrimmar", "undercity", "thunder bluff", "crossroads", "camp mojache", "brackenwall village",
	"splintertree post", "sun rock retreat", "shadowprey village", "freewind post" }
local D_OTHER = "D~1~Gadgetzan~1446~515~285~5000~Rides~open~1~1~H~2.2.1"

-- next(n): 1..n, the same numbers for the same seed on every machine
local function dice(seed)
	local s = (seed * 7919 + 13) % 2147483647
	return function(n)
		s = (s * 16807) % 2147483647
		return (s % n) + 1
	end
end

-- A founder's driver (as the busiest real ones are) with flight prices of her own to share and one other driver known
-- first-hand, so that she has names for a K.
local function busyDriver(w)
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	for i, town in ipairs(TOWNS) do
		ok(d.W.FlightMerge("H", "booty bay", town, 500 + i, nil, d.env.time() - i * 60, "p"), "merged " .. town)
	end
	T.goOnline(d)
	w:addBot("New Lock", { spot = "Gadgetzan" })
	w:inject("New Lock", D_OTHER, "WHISPER", d)
	w:advance(8)
	return d
end

local function bots(w, n, word)
	local names = {}
	for i = 1, n do
		names[i] = string.format("%s%03d", word or "Asker", i)
		w:addBot(names[i])
	end
	return names
end

-- The whispers of one kind that left a client (the game took them), in order: { target, at, i (place in the log) }.
local function left(w, from, kind, since)
	local out, pat = {}, "^" .. kind .. "~"
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.text and (e.text:find(pat) or e.text == kind) then
			out[#out + 1] = { target = e.target, at = e.at, i = i }
		end
	end
	return out
end

local function firstTo(list, target, from)
	for _, e in ipairs(list) do
		if e.target == target and e.at >= (from or 0) then return e end
	end
	return nil
end

test("driver outbox 2.6.5: a flood of old clients' Q, F and K: every asker is answered fast, next to nothing is dropped (seed " .. SEED .. ")", function()
	local w = T.newWorld({ seed = SEED })
	local d = busyDriver(w)
	local next = dice(SEED)
	local names = bots(w, 220)
	local net = d.W.net
	local dropped0, sent0, mark, t0 = net.dropped, net.sent, #w.addonLog, w.time
	local asks, i = {}, 0
	while w.time - t0 < 300 do
		i = i % #names + 1
		local name = names[i]
		asks[#asks + 1] = { name = name, at = w.time }
		w:inject(name, "Q~1~0", "WHISPER", d)
		-- a client of 2.6.3 shares a flight price with whoever it whispers, and now and then names of drivers it saw
		w:inject(name, ("F~1~H~orgrimmar:%s:%d:3:"):format(TOWNS[next(#TOWNS)], 100 + next(800)), "WHISPER", d)
		if next(4) == 1 then w:inject(name, "K~1~" .. names[next(#names)] .. ":" .. next(20), "WHISPER", d) end
		w:advance(1 + next(60) / 100) -- about 46 questions a minute
	end
	local secs = w.time - t0
	w:advance(20)
	local ds = left(w, ANITA, "D", mark)
	local fast, slowest, n = 0, 0, 0
	for _, a in ipairs(asks) do
		local e = firstTo(ds, a.name, a.at)
		local took = e and (e.at - a.at) or 999
		n = n + 1
		if took <= 10 then fast = fast + 1 end
		if took > slowest then slowest = took end
	end
	local dropped = net.dropped - dropped0
	local by = type(net.droppedBy) == "table" and net.droppedBy or nil
	local parts = {}
	for k, v in pairs(by or {}) do parts[#parts + 1] = k .. "=" .. v end
	table.sort(parts)
	local figures = ("%d asks, %d answered within 10 s, slowest %.1f s, %d sent, %d dropped (%s)"):format(n, fast, slowest, net.sent - sent0, dropped, table.concat(parts, " "))
	ok(by ~= nil, "what is dropped is counted by kind (W.net.droppedBy); " .. figures)
	ok(fast >= n * 0.97, "at least 97 in 100 askers have the driver's answer within 10 s; " .. figures)
	ok(dropped <= 5, "next to nothing is dropped; " .. figures)
	eq(by and by.F or 0, 0, "no flight price is counted as dropped: none is offered to a full outbox; " .. figures)
	-- the pace is what it was: never more than the burst plus one a second
	local all = 0
	for j = mark + 1, #w.addonLog do
		local e = w.addonLog[j]
		if e.from == ANITA and e.prefix == "WUBER" and e.result == 0 and e.at <= t0 + secs then all = all + 1 end
	end
	ok(all <= secs + 4 + 1, "no more than one message a second and the burst of 4 left (" .. all .. " in " .. math.floor(secs) .. " s)")
	T.clean(w)
end)

test("driver outbox 2.6.5: an answer does not wait behind names for peers (K)", function()
	local w = T.newWorld({ seed = SEED })
	local d = busyDriver(w)
	local names = bots(w, 12, "Peer")
	w:addBot("Rider One")
	w:advance(10) -- the send allowance is full again
	local mark, t0 = #w.addonLog, w.time
	for _, name in ipairs(names) do ok(d.W.SendTo(name, "K", "New Lock:1"), "K queued for " .. name) end
	w:inject("Rider One", "Q~1~0", "WHISPER", d)
	w:advance(14)
	local dAns = firstTo(left(w, ANITA, "D", mark), "Rider One", t0)
	local ks = {}
	for _, k in ipairs(left(w, ANITA, "K", mark)) do
		if k.target:find("^Peer") then ks[#ks + 1] = k end
	end
	ok(dAns ~= nil, "the rider is answered")
	local after = 0
	for _, k in ipairs(ks) do
		if dAns and k.i > dAns.i then after = after + 1 end
	end
	ok(dAns and dAns.at - t0 <= 2, "the answer leaves within 2 s (took " .. (dAns and string.format("%.1f", dAns.at - t0) or "?") .. " s)")
	ok(after >= 6, "the waiting Ks leave after the answer (" .. after .. " of " .. #ks .. " left after it)")
	eq(#ks, 12, "every K for the peers still leaves")
	T.clean(w)
end)

test("driver outbox 2.6.5: with the whisper line full a question takes a waiting K's place, and the K is counted", function()
	local w = T.newWorld({ seed = SEED })
	local d = busyDriver(w)
	local names = bots(w, 16, "Peer")
	w:addBot("Other Driver")
	w:advance(10)
	local net = d.W.net
	local mark, dropped0 = #w.addonLog, net.dropped
	local k0 = type(net.droppedBy) == "table" and net.droppedBy.K or 0
	for _, name in ipairs(names) do d.W.SendTo(name, "K", "New Lock:1") end -- 4 leave at once, 12 wait: the line is full
	eq(net.dropped - dropped0, 0, "16 Ks: 4 left, 12 wait, none dropped yet")
	ok(d.W.SendTo("Other Driver", "Q", 0), "a question is taken although the line is full")
	eq(net.dropped - dropped0, 1, "one waiting message gave way")
	eq((type(net.droppedBy) == "table" and net.droppedBy.K or 0) - k0, 1, "and it was a K, counted as one")
	w:advance(3)
	eq(#left(w, ANITA, "Q", mark), 1, "the question left ahead of the waiting Ks")
	w:advance(20)
	eq(#left(w, ANITA, "K", mark), 15, "15 of the 16 Ks left in the end")
	T.clean(w)
end)

test("driver outbox 2.6.5: the same names are not whispered twice to one player within a few seconds", function()
	local w = T.newWorld({ seed = SEED })
	local d = busyDriver(w)
	w:addBot("Peer One")
	w:advance(10)
	local mark = #w.addonLog
	ok(d.W.SendTo("Peer One", "K", "New Lock:1"), "first K")
	w:advance(3)
	eq(#left(w, ANITA, "K", mark), 1, "it left")
	ok(d.W.SendTo("Peer One", "K", "New Lock:1"), "the repeat is taken (nothing more to do)")
	w:advance(3)
	eq(#left(w, ANITA, "K", mark), 1, "but not sent again")
	eq(d.W.net.merged or 0, 1, "counted as merged")
	ok(d.W.SendTo("Peer One", "K", "New Lock:2"), "other words")
	w:advance(3)
	eq(#left(w, ANITA, "K", mark), 2, "other words do leave")
	w:advance(20)
	ok(d.W.SendTo("Peer One", "K", "New Lock:2"), "the same words later")
	w:advance(3)
	eq(#left(w, ANITA, "K", mark), 3, "after the quiet time the same words leave again")
	T.clean(w)
end)
