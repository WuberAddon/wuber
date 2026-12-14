-- Tests for 2.6.5: the rest of the network fixes (the pre-mortem's T2 and T3 scenes, T1 beside the cold start,
-- and the channel and outbox points).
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

-- The pre-mortem's cold start, scene A: no channel, a brand-new rider on the founders' ruleset, the founders and the first
-- 8 starter names offline, three open drivers among the starter names 9 to 30, nobody else to ask.
-- the shipped EU-PvE starter list (tests start with none: tests/harness.lua)
local STARTERS = { "Summgolf Four", "Kane Blackdeath", "Craito Go", "Doc Porter", "Apotheker Deadhawk", "Rippsaw Lock", "Nakitu Mijasi",
	"Lunter Hugin", "Kage Oniyama", "Bungus Enjoyer", "Luna Soulshatter", "Twinkdeath Moansoul", "Morpheus Thul", "Zulmarx Manifesto",
	"Slovved Warlock", "Tyrine Arlesia", "Nestum Noir", "Drazhul Iceskull", "Assi Osborn", "Nekrissa Morthera", "Granz Bert",
	"Enzo Pirelli", "Winston Gravecourt", "Kyscha Velkrath", "Zeus Keinplan", "Lootwig Mcgreed", "Mikesch Schwarzmaler",
	"Barrie Cinque", "Lynara Pinias", "Vexia Forg" }
local function starters(c)
	local list = { unpack(c.W.SEED_FOUNDERS) }
	for _, n in ipairs(STARTERS) do list[#list + 1] = n end
	c.W.SEEDS[c.W.FOUNDER_RULESET] = list
end
local LATE_SEEDS = { "Kage Oniyama", "Luna Soulshatter", "Barrie Cinque" } -- starter names 9, 11 and 28
local function coldWorld(riderName)
	local w = T.newWorld({ seed = SEED, realm = H.FOUNDER_REALM })
	local ds = {}
	for i, n in ipairs(LATE_SEEDS) do
		ds[i] = T.driver(w, n)
		w:splitChannel(ds[i], "d" .. i)
	end
	local r = T.rider(w, riderName or TESTCHAR)
	starters(r)
	w:splitChannel(r, "fresh")
	T.settle(w)
	for _, d in ipairs(ds) do T.goOnline(d) end
	w:advance(30)
	return w, r
end

local function listed(r)
	local n = 0
	for _, name in ipairs(LATE_SEEDS) do
		if r.W.drivers[r.W.Key(name)] then n = n + 1 end
	end
	return n
end

local function questionsFrom(w, from, since)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and (e.text:find("^Q~") or e.text:find("^Q$")) then n = n + 1 end
	end
	return n
end

test("rest 2.6.5 T2: a new rider whose first 8 starter names are offline still finds the open ones further down the list", function()
	local w, r = coldWorld()
	ok(r.W.Ruleset() == r.W.FOUNDER_RULESET, "on the founders' ruleset")
	local mark = #w.addonLog
	r.W.UI.Show("home")
	local first
	for s = 1, 180 do
		w:advance(1)
		if not first and listed(r) > 0 then first = s end
		if s == 60 then
			local cap = r.W.Mod("Net.Base").NETK.Q_CAP
			ok(questionsFrom(w, TESTCHAR, mark) <= cap, "no more questions in the first minute than the polite cap, got " .. questionsFrom(w, TESTCHAR, mark))
		end
	end
	-- (two rounds of the open window's pace, NETK.OPEN_EVERY: the first round's 8 starter names are the offline ones)
	ok(first and first <= 75, "a first driver within 75 s (got " .. tostring(first) .. ")")
	T.clean(w)
end)

test("rest 2.6.5 T2: two new riders keep the list's first five (newest seen first), each in her own order, and three of her own further down", function()
	local w = T.newWorld({ seed = SEED, realm = H.FOUNDER_REALM })
	local a = T.rider(w, TESTCHAR)
	local b = T.rider(w, "Ana Smith")
	starters(a)
	starters(b)
	local function seeds(c)
		local out = {}
		for _, e in ipairs(c.W.KnownDrivers()) do
			if e.seed and not e.founder then out[#out + 1] = e.key end
		end
		return out
	end
	local sa, sb = seeds(a), seeds(b) -- (before any round: a name asked and not answered goes to the back)
	eq(#sa, 8, "eight starter names kept")
	eq(#sb, 8, "eight for the other rider too")
	local head, late = {}, {}
	for i = 1, 5 do head[a.W.Key(STARTERS[i])] = true end
	for i = 9, #STARTERS do late[a.W.Key(STARTERS[i])] = true end
	for i = 1, 5 do
		ok(head[sa[i]], "the list's first 5 (the likeliest to drive) asked first: " .. tostring(sa[i]))
		ok(head[sb[i]], "the same 5 first for the other rider: " .. tostring(sb[i]))
	end
	for i = 6, 8 do
		ok(late[sa[i]], "then a name past the list's first 8: " .. tostring(sa[i]))
		ok(late[sb[i]], "for the other rider too: " .. tostring(sb[i]))
	end
	ok(table.concat(sa, ",", 1, 5) ~= table.concat(sb, ",", 1, 5), "each in her own order (not the same first question)")
	ok(table.concat(sa, ",", 6, 8) ~= table.concat(sb, ",", 6, 8), "each her own names further down (spread over the list)")
	T.clean(w)
end)

-- The red team's T2 scene (13 Dec): a rider who knows no driver, no channel, the founders and the first 8 starter names
-- offline, the open drivers the 12th, 19th and 27th starter names. Walking the list from its head, 8 a round, every rider
-- reached them only after one or two 60-s rounds (64-125 s); with three names of her own further down in her first round,
-- most riders list one within seconds. (Which riders do depends on where their names put them: the bar is most of them.)
local T2_SEEDS = { STARTERS[12], STARTERS[19], STARTERS[27] }
test("rest 2.6.5 T2: with the first 8 starter names offline, most new riders list an open driver within 10 s", function()
	local fast, slow = 0, {}
	for _, rider in ipairs({ TESTCHAR, "Ana Smith", "Zeno Gorse", "Holt Ashby", "Nora Frost", "Faro Ashby" }) do
		local w = T.newWorld({ seed = SEED, realm = H.FOUNDER_REALM })
		local ds = {}
		for i, n in ipairs(T2_SEEDS) do
			ds[i] = T.driver(w, n)
			w:splitChannel(ds[i], "d" .. i)
		end
		local r = T.rider(w, rider)
		starters(r)
		w:splitChannel(r, "fresh")
		T.settle(w)
		for _, d in ipairs(ds) do T.goOnline(d) end
		w:advance(30)
		local mark = #w.addonLog
		r.W.UI.Show("home")
		local first
		for s = 1, 60 do
			w:advance(1)
			if not first then
				for _, n in ipairs(T2_SEEDS) do
					if r.W.drivers[r.W.Key(n)] then first = s break end
				end
			end
		end
		if first and first <= 10 then fast = fast + 1 else slow[#slow + 1] = rider .. " " .. tostring(first) end
		ok(questionsFrom(w, rider, mark) <= 12, "at most 12 questions in the first minute (pre-mortem T2), got " .. questionsFrom(w, rider, mark))
		T.clean(w)
	end
	ok(fast >= 4, "at least 4 of 6 riders list an open driver within 10 s (got " .. fast .. "; slower: " .. table.concat(slow, ", ") .. ")")
end)

-- The red team's chaos scene (13 Dec): a rider who knows no driver, on a world where the channel is dead for her faction, the
-- founders off; the open drivers among the starter names are the 5th and the 11th of the list (it is built newest-seen
-- first: the head is where open starter drivers are likeliest), every other starter name offline. After #819 her first round
-- only reached them when her own place in the list happened to cover them; up to 3 rounds (180 s) of nobody listed.
local HEAD_SEEDS = { STARTERS[5], STARTERS[11] }
for _, rider in ipairs({ TESTCHAR, "Ana Smith", "Zeno Gorse", "Holt Ashby", "Nora Frost", "Faro Ashby" }) do
	test("rest 2.6.5 cold rider, dead channel (red team chaos scene): " .. rider .. " lists an open starter driver from her first round", function()
		local w = T.newWorld({ seed = SEED, realm = H.FOUNDER_REALM })
		local ds = {}
		for i, n in ipairs(HEAD_SEEDS) do
			ds[i] = T.driver(w, n)
			w:splitChannel(ds[i], "d" .. i)
		end
		T.settle(w)
		for _, d in ipairs(ds) do T.goOnline(d) end -- (open before she logs in, as in the scene)
		w:advance(10)
		local r = T.rider(w, rider)
		starters(r)
		w:splitChannel(r, "dead")
		w:advance(30)
		local mark = #w.addonLog
		r.W.UI.Show("home")
		local first
		for s = 1, 70 do
			w:advance(1)
			if not first then
				for _, n in ipairs(HEAD_SEEDS) do
					if r.W.drivers[r.W.Key(n)] then first = s break end
				end
			end
		end
		ok(first and first <= 20, "an open starter driver listed within 20 s of opening (got " .. tostring(first) .. ")")
		ok(questionsFrom(w, rider, mark) <= 12, "at most 12 questions in the first minute (pre-mortem T2), got " .. questionsFrom(w, rider, mark))
		T.clean(w)
	end)
end

test("rest 2.6.5 T2: a starter name that bounced gives its place to the next one", function()
	local w = T.newWorld({ seed = SEED, realm = H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR)
	starters(r)
	T.settle(w)
	local W = r.W
	local function seeds()
		local out = {}
		for _, e in ipairs(W.KnownDrivers()) do
			if e.seed and not e.founder then out[#out + 1] = e.key end
		end
		return out
	end
	local before = seeds()
	local gone = before[1]
	W.fallback.offlineUntil[gone] = W.Mod("Net.Base").now() + 300
	local after = seeds()
	eq(#after, 8, "still eight")
	for _, k in ipairs(after) do ok(k ~= gone, "the bounced name is not kept") end
	T.clean(w)
end)

test("rest 2.6.5 T2: a server the code cannot name still gets a starter list (no founders)", function()
	local w = T.newWorld({ seed = SEED })
	local r = T.rider(w, TESTCHAR)
	starters(r)
	T.settle(w)
	local W = r.W
	eq(W.Ruleset(), nil, "the ruleset is unknown")
	local n, founders = 0, 0
	for _, e in ipairs(W.KnownDrivers()) do
		if e.seed then n = n + 1 end
		if W.CREATOR[e.key] then founders = founders + 1 end
	end
	eq(n, 8, "eight starter names to ask")
	eq(founders, 0, "never the founders off their ruleset")
	T.clean(w)
end)

-- The pre-mortem's scene T1 beside the cold start: a rider whose own driver's answer is lost lists nobody, and must not
-- answer that with a question to every starter name and founder at once (the red team counted 5 to 7 questions a minute).
local function isStarter(r, target)
	local k = r.W.Key(target)
	for _, n in ipairs(r.W.SEED_FOUNDERS) do if r.W.Key(n) == k then return true end end
	for _, n in ipairs(STARTERS) do if r.W.Key(n) == k then return true end end
	return false
end
local function qsTo(w, r, from, since, starter)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and (e.text:find("^Q~") or e.text == "Q")
			and type(e.target) == "string" and isStarter(r, e.target:match("^([^%-]+)") or e.target) == starter then
			n = n + 1
		end
	end
	return n
end
local OWN = "Ada Quiet" -- online, not running Wuber: she never answers and never bounces (her answer is lost, as in T1)
local function ownWorld()
	local w = T.newWorld({ seed = SEED, realm = H.FOUNDER_REALM })
	w:addBot(OWN)
	local r = T.rider(w, TESTCHAR)
	starters(r)
	w:splitChannel(r, "fresh")
	r.W.db.seenDrivers[r.W.Key(OWN)] = { name = OWN, addr = OWN, at = r.env.time() - 60, place = "Ratchet" }
	T.settle(w)
	w:advance(30)
	return w, r
end

test("rest 2.6.5 T1: a rider who lists nobody and asked her own driver in the last 12 s asks no starter name or founder in that round; the next round does", function()
	local w, r = ownWorld()
	r.W.Mod("Net.Base").fb.qAt[r.W.Key(OWN)] = r.W.Mod("Net.Base").now() - 5 -- (her own driver asked 5 s ago, as the opening turn does; her answer is lost)
	local mark = #w.addonLog
	r.W.UI.Show("home")
	w:advance(5)
	eq(qsTo(w, r, TESTCHAR, mark, true), 0, "no starter name or founder while her own question is fresh (was: all of them in the same round)")
	w:advance(70)
	ok(qsTo(w, r, TESTCHAR, mark, true) >= 1, "with her driver silent, the next round asks the starter names")
	T.clean(w)
end)

test("rest 2.6.5 T2: the cold round's starter names not sent yet when a driver answers stay unasked", function()
	local w, r = coldWorld()
	local mark = #w.addonLog
	r.W.UI.Show("home")
	w:advance(2)
	w:addBot("Bea Early", { spot = "Ratchet" })
	w:inject("Bea Early", "D~1~Ratchet~1413~500~500~6000~~open~1~0~~2.6.5~~~~Stormrage", "WHISPER", r)
	w:advance(20)
	ok(r.W.drivers[r.W.Key("Bea Early")], "the driver who answered is listed")
	local n = qsTo(w, r, TESTCHAR, mark, true)
	ok(n <= 4, "the rest of the cold round was not sent (" .. n .. " starter questions; was 12 or more)")
	T.clean(w)
end)

test("rest 2.6.5 T1: once she lists a driver, a round asks at most 2 starter names, the founders among them", function()
	local w, r = coldWorld()
	w:addBot("Bea Early", { spot = "Ratchet" })
	w:inject("Bea Early", "D~1~Ratchet~1413~500~500~6000~~open~1~0~~2.6.5~~~~Stormrage", "WHISPER", r)
	w:advance(2)
	ok(r.W.drivers[r.W.Key("Bea Early")], "she lists a driver")
	local mark = #w.addonLog
	r.W.WhisperRound("full")
	w:advance(15)
	local n = qsTo(w, r, TESTCHAR, mark, true)
	ok(n <= 2, "at most 2 starter names or founders in the round (" .. n .. "; was the 4 founders and 2 starter names)")
	T.clean(w)
end)

-- Job 5114's finding: a channel message the game throttles (result 8, "channel throttle") was retried up to ten times at
-- the head of the outbox, holding every whisper behind it. Now it is dropped and the whispers go on.
test("rest 2.6.5 outbox: a throttled channel message does not hold the whispers behind it", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA)
	w:addBot("Cal Brown")
	w:addBot("Bea Jones")
	T.settle(w)
	local W = d.W
	ok(W.OnNetwork(), "in the channel")
	w:advance(10) -- (the outbox is empty and its budget full)
	local CI = d.env.C_ChatInfo
	local real = CI.SendAddonMessage
	local throttled = 0
	CI.SendAddonMessage = function(prefix, text, chatType, target)
		if chatType == "CHANNEL" then
			throttled = throttled + 1
			return 8
		end
		return real(prefix, text, chatType, target)
	end
	ok(W.SendChannel("X"), "a channel message is queued")
	local mark = #w.addonLog
	ok(W.SendTo("Cal Brown", "K", "Doc Porter:1"), "a whisper behind it")
	ok(W.SendTo("Bea Jones", "K", "Doc Porter:1"), "and another")
	w:advance(4)
	eq(whispersTo(w, ANITA, "Cal Brown", mark) + whispersTo(w, ANITA, "Bea Jones", mark), 2, "both whispers left within 4 s")
	ok(throttled >= 1 and throttled <= 2, "the throttled channel message was tried once, not ten times (" .. throttled .. ")")
	CI.SendAddonMessage = real
	T.clean(w)
end)

-- Old clients see "a newer Wuber is out" only from a version they read: D field 11 (also by whisper), R field 6 and the crew's
-- HI. A 2.6.5 driver's whispered answer to an old client's plain question is a D carrying the version there.
test("rest 2.6.5 update: the whispered answer to an old client's question carries the driver's version where old clients read it", function()
	local w, d = pair()
	local mark = #w.addonLog
	w:inject(TESTCHAR, d.W.Encode("Q", "1", "0"), "WHISPER", d) -- (no version: 2.6.4 or older)
	w:advance(3)
	local text
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.target == TESTCHAR and e.chatType == "WHISPER" and e.text:find("^D~") then text = e.text end
	end
	ok(text ~= nil, "a D answered")
	local f = {}
	for part in (text .. "~"):gmatch("([^~]*)~") do f[#f + 1] = part end
	-- f[1] "D", f[2] the encoding's version mark, then the fields: field 11 is f[13]
	eq(f[13], d.W.WireVersion(), "field 11 is the driver's version")
	T.clean(w)
end)

-- Place codes (2.6.5, between 2.6.5 clients: a Z goes only to a 2.6.5+ asker). A place of W.PLACES travels in a Z's places
-- field as "#" and its number there in two digits; any other place as its text. The number is the place's spot in W.PLACES,
-- so that order is frozen here: a new place goes at the end of W.PLACES and of this list.
local PLACE_ORDER = {
	"Undercity", "Orgrimmar", "Thunder Bluff", "Stormwind", "Ironforge", "Darnassus", "Ratchet", "Crossroads",
	"Gadgetzan", "Everlook", "Cenarion Hold", "Camp Mojache", "Feathermoon Stronghold", "Brackenwall Village",
	"Theramore", "Splintertree Post", "Sun Rock Retreat", "Shadowprey Village", "Freewind Post", "Marshal's Refuge",
	"Nighthaven", "Valormok", "Auberdine", "Booty Bay", "Grom'gol", "Tarren Mill", "Southshore", "Light's Hope Chapel",
	"Kargath", "Stonard", "Hammerfall", "Revantusk Village", "Thorium Point", "Menethil Harbor", "Blackrock Mountain",
	"Zul'Farrak", "Dire Maul", "Maraudon", "Scarlet Monastery", "Razorfen Kraul", "Razorfen Downs", "Wailing Caverns",
	"Stratholme", "Scholomance", "Uldaman", "Sunken Temple", "Shadowfang Keep", "Gnomeregan", "Blackfathom Deeps",
	"Zul'Gurub", "Onyxia's Lair", "Ahn'Qiraj", "The Barrens", "Tanaris", "Winterspring", "Silithus", "Feralas",
	"Desolace", "Dustwallow Marsh", "Thousand Needles", "Stonetalon Mountains", "Ashenvale", "Un'Goro Crater",
	"Felwood", "Azshara", "Stranglethorn Vale", "Hillsbrad Foothills", "Eastern Plaguelands", "Western Plaguelands",
	"Burning Steppes", "Searing Gorge", "Badlands", "Swamp of Sorrows", "Blasted Lands", "Arathi Highlands",
	"The Hinterlands", "Tirisfal Glades", "Silverpine Forest", "Mount Hyjal",
}
local function zRow(name, place) return { name = name, state = "o", price = 5000, age = 10, mark = 1, place = place } end
local LETTERS = "abcdefghijklmnop"
local function zName(i) return "Ab" .. LETTERS:sub(i, i) .. " Test" end

test("rest 2.6.5 place codes: W.PLACES keeps its order (the codes are its numbers); a new place goes at the end", function()
	local w, d = pair()
	for i, name in ipairs(PLACE_ORDER) do eq(d.W.PLACES[i] and d.W.PLACES[i].name, name, "place " .. i) end
	ok(#d.W.PLACES >= #PLACE_ORDER, "nothing taken out")
	T.clean(w)
end)

test("rest 2.6.5 place codes: twelve rows at twelve places go in one Z within 250 bytes and read back at their places", function()
	local w, d = pair()
	local RL = d.W.Mod("Net.RingList")
	local rows = {}
	for i = 1, 12 do rows[i] = zRow(zName(i), PLACE_ORDER[i * 6]) end
	local f, took = RL.buildZ("f", rows)
	eq(took, 12, "all twelve rows (were: 4 to 6, the place names filled the places field)")
	local text = d.W.Encode("Z", unpack(f))
	ok(#text <= 250, "at most 250 bytes: " .. #text)
	eq(f[3]:sub(1, 7), "#06;#0C", "the places as codes")
	local back = RL.parseZ(select(3, d.W.Decode(text)))
	eq(#back.rows, 12, "every row read") eq(back.bad, 0, "none bad")
	for i = 1, 12 do eq(back.rows[i].place, PLACE_ORDER[i * 6], "row " .. i .. "'s place") end
	-- the same place written another way is one place, one code
	local f2 = RL.buildZ("c", { zRow("Ana Smith", "Ratchet"), zRow("Bea Jones", "ratchet"), zRow("Cal Stone", "Some Camp") })
	eq(f2[3], "#07;Some Camp", "Ratchet once; a place not in the list as its text")
	local b2 = RL.parseZ(f2)
	eq(b2.rows[2].place, "Ratchet", "read as the list writes it") eq(b2.rows[3].place, "Some Camp", "free text as it came")
	-- an M (old clients, a driver's check) is as before: names
	eq(RL.buildM("c", { zRow("Ana Smith", "Ratchet") })[3], "Ratchet", "an M carries the name")
	T.clean(w)
end)

test("rest 2.6.5 place codes: a code this copy does not know makes that place's rows bad, never a place made up", function()
	local w, d = pair()
	local RL = d.W.Mod("Net.RingList")
	local f = RL.buildZ("c", { zRow("Ana Smith", "Ratchet"), zRow("Bea Jones", "Orgrimmar") })
	local unknown = "#" .. RL.placeCode(#d.W.PLACES + 1)
	f[3] = unknown .. ";" .. f[3]:match(";(.*)$")
	local m = RL.parseZ(f)
	eq(#m.rows, 1, "only the row of the known place") eq(m.rows[1].place, "Orgrimmar", "at its place") eq(m.bad, 1, "one bad")
	eq(RL.parseZ({ "1", "c", "#zz", "", f[5] }).bad, 1, "a code past the list")
	ok(RL.parseZ({ "1", "c", "#07x", "", f[5] }).rows[1].place ~= "Ratchet", "only a whole segment is a code")
	T.clean(w)
end)
