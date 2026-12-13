-- Tests for 2.6.5: the rest of the network fixes (the pre-mortem's T2 and T3 scenes, and the channel and outbox points).
--   T3 the booked silences: a driver told "B" (the rider booked someone else), and a driver whose accepted ride with the
--      rider was cancelled or declined, ignored that rider's questions for 10 minutes. Now a question asked after either is
--      answered, and a 2.6.5 rider sends no "B" at all (a released driver that hears one still goes silent for 10 minutes).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA, BOB, TESTCHAR = T.ANITA, T.BOB, T.TESTCHAR
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5

-- the whispers that left a client for one player since a place in the log (kind nil: any)
local function whispersTo(w, from, target, since, kind)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.target == target
			and (not kind or e.text == kind or e.text:find("^" .. kind .. "~")) then
			n = n + 1
		end
	end
	return n
end

-- one open driver and one rider, each on its own copy of the channel (no channel between them)
local function pair(name)
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, name or ANITA)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	T.settle(w)
	T.goOnline(d)
	w:advance(6)
	return w, d, r
end

-- the driver's answer to a whispered question from the rider, counted over 3 s
local function answers(w, d, name)
	local mark = #w.addonLog
	w:inject(TESTCHAR, d.W.Encode("Q", "1", "0"), "WHISPER", d)
	w:advance(3)
	return whispersTo(w, name or ANITA, TESTCHAR, mark, "D")
end

-- an accepted ride from the rider in the driver's list
local function accepted(d)
	local key = d.W.Key(TESTCHAR)
	d.W.incoming = { { id = "mqMaRE", buyer = TESTCHAR, name = TESTCHAR, buyerKey = key, dest = "Thunder Bluff", price = 5000,
		at = d.env.time(), state = "new" } }
	ok(d.W.AcceptRequest("mqMaRE", 5, TESTCHAR), "accepted")
	return key
end

test("rest 2.6.5 T3: a driver told 'B' answers the rider's question after it (her ride elsewhere is over)", function()
	local w, d = pair(BOB)
	eq(answers(w, d, BOB), 1, "answered before")
	w:inject(TESTCHAR, d.W.Encode("B"), "WHISPER", d)
	w:advance(130)
	eq(answers(w, d, BOB), 1, "answered 130 s after the B (was: nothing for 10 minutes)")
	T.clean(w)
end)

test("rest 2.6.5 T3: an accepted ride the rider cancels does not silence the driver", function()
	local w, d = pair()
	accepted(d)
	w:advance(10)
	w:inject(TESTCHAR, d.W.Encode("C", "mqMaRE"), "WHISPER", d)
	w:advance(20)
	eq(#d.W.incoming, 0, "the request is gone")
	eq(answers(w, d), 1, "her next question is answered (was: nothing for 10 minutes after the accept)")
	T.clean(w)
end)

test("rest 2.6.5 T3: an accepted ride the driver gives up does not silence her either", function()
	local w, d = pair()
	accepted(d)
	w:advance(2)
	d.W.DeclineRequest("mqMaRE", "busy", TESTCHAR)
	w:advance(20)
	eq(#d.W.incoming, 0, "the request is gone")
	eq(answers(w, d), 1, "her next question is answered")
	T.clean(w)
end)

test("rest 2.6.5 T3: a rider whose ride is accepted sends no 'B' to the other drivers she asked", function()
	local w = T.newWorld({ seed = SEED })
	local r = T.rider(w, TESTCHAR)
	w:addBot(ANITA)
	w:addBot(BOB)
	T.settle(w)
	local W = r.W
	local t = W.Mod("Net.Base").now()
	-- she lists Anita and asked Bob a moment ago
	W.drivers[W.Key(ANITA)] = { key = W.Key(ANITA), name = ANITA, addr = ANITA, dest = "Ratchet", price = 5000, state = "open",
		heard = t, ver = "2.6.5" }
	W.fallback.qAt[W.Key(BOB)], W.fallback.qAddr[W.Key(BOB)] = t, BOB
	local ride = W.RequestRide(W.Key(ANITA))
	ok(ride ~= nil, "ride requested")
	w:advance(2)
	local mark = #w.addonLog
	w:inject(ANITA, W.Encode("A", ride.id, 5000, 5), "WHISPER", r)
	w:advance(5)
	ok(ride.acceptedAt ~= nil, "the ride is accepted")
	eq(whispersTo(w, TESTCHAR, BOB, mark, "B"), 0, "no 'B' to the other driver (a released driver would ignore her for 10 minutes)")
	eq(W.fallback.qAddr[W.Key(BOB)], nil, "her address is dropped as before")
	T.clean(w)
end)
