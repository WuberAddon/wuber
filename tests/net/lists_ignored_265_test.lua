-- Tests for 2.6.5: drivers named in a whispered list (K) were ignored by a rider with no channel.
-- In game (12 Dec 2026, the 2.6.5 steps): the rider's channel was refused, so it heard drivers only by whisper. From 20:10
-- to 20:13 seven riders whispered it lists that named the open driver ("Anita Lift:4", "Anita Lift:3", "Anita Lift"), yet it
-- asked her nothing and listed nobody until a "[Wuber]" advert in Trade chat. Two rules, both as old as 2.6.3:
--   1. The driver answered no question from that rider for 10 minutes after their ride with her ended (paid/done): the
--      ride's "booked" mark also covered rides that were over. Six questions from 20:00 to 20:09 went unanswered.
--   2. The rider took no notice of a whispered list that named a driver it already knew: only unknown names were checked.
--      Her unanswered questions had put her on the 5-minute back-off, so nothing asked her again.
-- Now a question after the ride ended is answered, and a known driver named in a whispered list as seen in the last
-- 10 minutes (or with no age: the 2.6.3/2.6.4 lists) is asked at once, so the rider lists her within seconds. A name the
-- list says was seen long ago changes nothing, and nobody is listed without her own answer.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, TESTCHAR = T.ANITA, T.BOB, T.TESTCHAR
local PEER = "Slinky Lou"
local OTHER = "Otto Elsewhere" -- (a 2.6.3 driver the rider lists all along)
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

-- A rider whose channel never hears the driver (each on a copy of its own), the window open, the driver open and known to
-- it. As in the log, the rider's questions reach her while she still counts the rider as booked, so she answers none
-- (the rider's 5-minute back-off runs); then that lapses and she owes the rider nothing, so nothing but a list can make
-- the rider ask her sooner.
-- founder: the driver is a founder on the founders' ruleset (the steps' driver), known to every rider as a seed.
local function scene(founder)
	local name = founder and ANITA or BOB
	local w = T.newWorld({ seed = SEED, realm = founder and T.H.FOUNDER_REALM or nil })
	local d = T.driver(w, name)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	w:addBot(PEER)
	T.settle(w)
	T.goOnline(d)
	w:advance(15)
	local W, fb = r.W, r.W.fallback
	local key = W.Key(name)
	if not founder then W.db.seenDrivers[key] = { name = name, addr = name, at = r.env.time() - 600, ruleset = W.Ruleset() } end
	W.drivers[key], fb.answeredAt[key] = nil, nil
	local riderKey, dfb = d.W.Key(TESTCHAR), d.W.fallback
	dfb.booked[riderKey] = d.W.Mod("Net.Base").now()
	W.UI.Show("home")
	-- (another driver is listed: a name with two unanswered turn questions rests only then; with nobody listed she is asked again)
	w:addBot(OTHER)
	w:inject(OTHER, "D~1~Ratchet~1413~500~500~6000~~open~1~0~~2.6.3~~~~Stormrage", "WHISPER", r)
	w:advance(75) -- (the window's first question asks for her list, the next round a plain question: both unanswered)
	-- (asking in turn: a founder known only as a starter name is asked by the window's own round, once, and then rests like
	-- any name that did not answer; a saved driver is asked twice by the turns)
	ok(whispersTo(w, TESTCHAR, name, 0, "Q") >= (founder and 1 or 2), "the rider asked her")
	eq(W.drivers[key], nil, "no answer came")
	dfb.booked[riderKey], dfb.riders[riderKey] = nil, nil -- (the booking lapses; she owes the rider nothing)
	local mark = #w.addonLog
	w:advance(60)
	eq(W.drivers[key], nil, "the rider does not list her")
	eq(whispersTo(w, TESTCHAR, name, mark, "Q"), 0, "and does not ask her again yet")
	return w, d, r, key, name
end

test("lists 2.6.5: a known driver named in a whispered list as seen 4 min ago is asked at once and listed within 20 s", function()
	local w, _, r, key, name = scene()
	local mark = #w.addonLog
	w:inject(PEER, "K~1~" .. name .. ":4~Doc Porter:670", "WHISPER", r)
	w:advance(20)
	ok(whispersTo(w, TESTCHAR, name, mark, "Q") >= 1, "the rider asked her after the list")
	ok(r.W.drivers[key] ~= nil, "and lists her from her own answer")
	T.clean(w)
end)

test("lists 2.6.5: the same for a founder on the founders' ruleset (the steps' driver)", function()
	local w, _, r, key, name = scene(true)
	local mark = #w.addonLog
	w:inject(PEER, "K~1~" .. name .. ":4~Bungus Enjoyer:671", "WHISPER", r)
	w:advance(20)
	ok(whispersTo(w, TESTCHAR, name, mark, "Q") >= 1, "the rider asked the founder after the list")
	ok(r.W.drivers[key] ~= nil, "and lists her from her own answer")
	T.clean(w)
end)

test("lists 2.6.5: the 2.6.3/2.6.4 list (names without an age) works the same", function()
	local w, _, r, key, name = scene()
	local mark = #w.addonLog
	w:inject(PEER, "K~1~" .. name .. "~Doc Porter", "WHISPER", r)
	w:advance(20)
	ok(whispersTo(w, TESTCHAR, name, mark, "Q") >= 1, "the rider asked her after the old list")
	ok(r.W.drivers[key] ~= nil, "and lists her")
	T.clean(w)
end)

test("lists 2.6.5: a known driver the list saw long ago (72 min) is not asked again for it; a name is never listed on a list's word", function()
	local w, _, r, key, name = scene()
	local mark = #w.addonLog
	w:inject(PEER, "K~1~" .. name .. ":72", "WHISPER", r)
	w:advance(20)
	eq(whispersTo(w, TESTCHAR, name, mark, "Q"), 0, "no question for an old sighting")
	eq(r.W.drivers[key], nil, "not listed")
	-- a name nobody drives under: never listed, whatever the list says
	w:inject(PEER, "K~1~Made Up:1", "WHISPER", r)
	w:advance(30)
	eq(r.W.drivers[r.W.Key("Made Up")], nil, "a made-up name is not listed")
	T.clean(w)
end)

test("lists 2.6.5: the driver answers a rider's question after their ride ended; not while it runs", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	w:advance(6)
	local riderKey = d.W.Key(TESTCHAR)
	d.W.incoming = { { id = "mqMaRE", buyer = TESTCHAR, name = TESTCHAR, buyerKey = riderKey, dest = "Thunder Bluff", price = 5000,
		at = d.env.time(), acceptedAt = d.env.time(), state = "accepted", eta = 5 } }
	local mark = #w.addonLog
	w:inject(TESTCHAR, "Q~1~0", "WHISPER", d)
	w:advance(3)
	eq(whispersTo(w, ANITA, TESTCHAR, mark, "D"), 0, "no beacon to a rider whose ride with her runs")
	d.W.SendStage("mqMaRE", "done", TESTCHAR)
	w:advance(20)
	mark = #w.addonLog
	w:inject(TESTCHAR, "Q~1~0", "WHISPER", d)
	w:advance(3)
	eq(whispersTo(w, ANITA, TESTCHAR, mark, "D"), 1, "the ride is over: her beacon answers the rider's new question")
	T.clean(w)
end)

-- a driver whose ride with the rider has just ended paid or done
local function finishedRide()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA)
	T.rider(w, TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	w:advance(6)
	local riderKey = d.W.Key(TESTCHAR)
	d.W.incoming = { { id = "mqMaRE", buyer = TESTCHAR, name = TESTCHAR, buyerKey = riderKey, dest = "Thunder Bluff", price = 5000,
		at = d.env.time(), acceptedAt = d.env.time(), state = "accepted", eta = 5 } }
	d.W.SendStage("mqMaRE", "done", TESTCHAR)
	w:advance(20)
	return w, d, riderKey
end

test("lists 2.6.5: a guild question after the ride ended is answered too (it is not kept for pushes)", function()
	local w, d = finishedRide()
	local mark = #w.addonLog
	w:inject(TESTCHAR, "Q~1~0", "GUILD", d)
	w:advance(3)
	eq(whispersTo(w, ANITA, TESTCHAR, mark, "D"), 1, "her beacon answers the guild question")
	T.clean(w)
end)

test("lists 2.6.5: the note of an ended ride is pruned with its booking", function()
	local w, d, riderKey = finishedRide()
	local fb = d.W.fallback
	ok(fb.ended[riderKey] ~= nil, "noted")
	w:advance(d.W.Mod("Net.Base").NETK.BOOKED_FOR + 90)
	eq(fb.booked[riderKey], nil, "the booking is pruned")
	eq(fb.ended[riderKey], nil, "and so is the end note")
	T.clean(w)
end)
