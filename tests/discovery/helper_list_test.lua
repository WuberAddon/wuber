-- Proof tests for 2.6.2 step 13b: reading WuberHelperData at PLAYER_LOGIN,
-- validating entries, walking the 40-slot KnownDrivers pool, Settings line, and
-- once-per-date login chat line.
local T = ...
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local ringsOff = dofile(T.dir .. "/lib/rings_off.lua")(T)
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, clean, msgs = T.newWorld, T.clean, T.msgs

local function helperClient(w, name, opts)
	opts = opts or {}
	local c = w:addClient(name or "Rider One", {
		spot = "Orgrimmar",
		class = opts.class or "MAGE",
		faction = opts.faction or "Horde",
		realm = opts.realm,
		allowMissing = true,
		saved = opts.db and { Wuber = opts.db } or nil,
		seeds = opts.seeds,
	})
	if opts.beforeLoad then opts.beforeLoad(c) end
	if opts.helperData ~= nil then
		c.env.WuberHelperData = opts.helperData
		c.W.Mod("Net.Discovery").loadHelperList()
	end
	return c
end

test("helper list: no WuberHelperData changes nothing", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local c = helperClient(w, "Rider Empty", { realm = "EU-PvE" })
	w:advance(2)
	eq(type(c.W.HelperListInfo), "function", "HelperListInfo API exists")
	eq(c.W.HelperListInfo(), nil, "no WuberHelperData -> nil info")
	for _, line in ipairs(c.chatLines or {}) do
		ok(not line:find("Wuber Helper connected", 1, true), "no helper chat line when data missing")
	end
	clean(w)
end)

test("helper list: 300 drivers -> 8 newest asked first, <= 40 in pool, walks past 40 as names answer or back off", function()
	local w = ringsOff(newWorld({ realm = "CAMWOW US4 Realm 1 PvE" }))
	local entries = {}
	local baseTime = 1765090000
	for i = 1, 300 do
		-- Driver001 has the newest timestamp (baseTime), Driver300 the oldest, one age step (NETK.HELPER_SAME_AGE, 10
		-- minutes) apart: this channel is joined and silent, so the Helper's head start applies (spec A1), and inside one
		-- step each client shuffles for itself.
		local first = string.format("Hdrv%03d", i)
		-- Convert digits to letters so names are valid two-word letter-only names
		local letters = first:gsub("%d", function(d) return string.char(97 + tonumber(d)) end)
		letters = letters:sub(1, 1):upper() .. letters:sub(2)
		entries[i] = string.format("%s Lock|d|%d|3", letters, baseTime - 600 * (i - 1))
	end
	-- Also add a rider and a clicker that must NOT be asked
	entries[301] = "Rider Ignored|r|1765099999|1"
	entries[302] = "Clicker Ignored|c|1765099999|1"

	local c = helperClient(w, "Rider Walker", {
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = {
			v = 1,
			made = 1765093320,
			["US-PvE"] = { H = entries },
		},
	})
	w:advance(1)

	local kd = c.W.KnownDrivers()
	ok(#kd <= 40, "KnownDrivers never exceeds 40 (" .. #kd .. ")")
	eq(#kd, 40, "KnownDrivers fills to 40 from 300 helper drivers")
	eq(kd[1].key, "hdrvaab lock", "newest driver (001 -> aab) is first")
	eq(kd[40].key, "hdrvaea lock", "40th newest driver (040 -> aea) is 40th")
	for _, e in ipairs(kd) do
		ok(e.key ~= "rider ignored" and e.key ~= "clicker ignored", "non-drivers not in KnownDrivers")
	end

	-- Round 1 (automatic login round at t=10) asks the 8 newest
	w:advance(18)
	local q1 = msgs(w, "Q", c.player.name, "WHISPER")
	eq(#q1, 8, "8 Q whispers sent in round 1")
	eq(q1[1].target, "Hdrvaab Lock", "1st Q to newest")
	eq(q1[8].target, "Hdrvaai Lock", "8th Q to 8th newest")

	-- Simulate first 40 backing off (offline) so pool walks to #41+
	local tNow = c.env.time()
	for i = 1, 40 do
		c.W.fallback.offlineUntil[kd[i].key] = tNow + 600
	end
	local kd2 = c.W.KnownDrivers()
	ok(#kd2 <= 40, "KnownDrivers still <= 40 after backoff")
	eq(#kd2, 40, "KnownDrivers refills to 40 from remaining list")
	eq(kd2[1].key, "hdrvaeb lock", "41st driver (041 -> aeb) moved into pool slot 1")

	-- Advance past Q_CAP window (70s) and run Round 2: asks #41..#48 (channel is working, no silent-channel round)
	c.W.fallback.chanOthersAt = tNow
	w:advance(75)
	local asked2 = c.W.WhisperRound("full")
	eq(asked2, 8, "second round asks next 8 drivers")
	w:advance(9)
	local qAll = msgs(w, "Q", c.player.name, "WHISPER")
	eq(#qAll, 16, "16 total Q whispers after round 2")
	eq(qAll[9].target, "Hdrvaeb Lock", "9th Q goes to 41st driver")
	clean(w)
end)

test("helper list: malformed, hostile, >40-char, wrong-v dropped; >2000 capped; UTF-8 accented & non-Latin kept", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local list = {
		"OneWord|d|100|0",
		"Mia-Firemaw|d|100|0",
		"Mia Farwalker-CAMWOWEU4Realm7PvE|d|100|0",
		"Mia Farwalker-CAMWOWUS4Realm1PvE|d|100|0",
		"Abcdefghijklmnopqrstu Vwxyzabcdefghijklmno|d|100|0", -- 42 chars
		"Bad Role|x|100|0",
		"Bad Time|d|notanumber|0",
		"Neg Time|d|-5|0",
		"Bad Place|d|100|abc",
		"Three Fields|d|100",
		"Five Fields|d|100|0|extra",
		12345,
		{ "table" },
		true,
		"Mia Farwalker|d|100|0\n--inject",
		"Mia\"Farwalker|d|100|0",
		"Mia\\Farwalker|d|100|0",
		"Lümmel Dot|d|200|1",
		"Анита Лифт|d|201|2",
		"가나 다라|d|202|3",
		-- 25 accented 2-byte chars (50 bytes, 25 chars <= 40): must pass
		"Ááéíóúüñ Ááéíóúüñáéíóúüñ|d|203|1",
		-- 41 accented 2-byte chars: must fail
		"Ááéíóúüñáéíóúüñáéíóú Ááéíóúüñáéíóúüñáéíóú|d|204|1",
	}
	-- Pad to 5,000 entries to verify 2,000 cap
	for i = #list + 1, 5000 do
		local a = string.char(65 + (i % 26)) .. string.char(97 + (math.floor(i / 26) % 26)) .. string.char(97 + (math.floor(i / 676) % 26))
		list[i] = a .. " Padlock|d|10|0"
	end

	local c = helperClient(w, "Rider Validator", {
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = {
			v = 1,
			made = 1765093320,
			["US-PvE"] = { H = list },
		},
	})
	w:advance(1)
	local info = c.W.HelperListInfo()
	ok(info ~= nil, "valid helper list loaded")
	ok(info.count <= 2000, "at most 2000 entries read (" .. tostring(info.count) .. ")")

	-- Check that UTF-8 valid names are in KnownDrivers (they have highest timestamps 203, 202, 201, 200)
	local kd = c.W.KnownDrivers()
	local have = {}
	for _, e in ipairs(kd) do have[e.key] = true end
	ok(have["lümmel dot"], "accented two-word name kept")
	ok(have["Анита Лифт"] or have[c.W.Key("Анита Лифт")], "non-Latin Cyrillic name kept")
	ok(have["가나 다라"], "non-Latin Korean name kept")
	ok(have["ááéíóúüñ ááéíóúüñáéíóúüñ"] or kd[1].helperHeard == 203, "25-char (50-byte) accented name kept")
	ok(not have["oneword"], "one-word name dropped")
	ok(not have["mia-firemaw"] and not have["mia firemaw"], "Name-Realm without space dropped")
	ok(not have["mia farwalker"], "Name-Realm with realm tail dropped")

	-- Wrong version v = 2 must be ignored completely
	local w2 = newWorld({ realm = "US-PvE" })
	local c2 = helperClient(w2, "Rider BadVer", {
		realm = "US-PvE",
		faction = "Horde",
		helperData = {
			v = 2,
			made = 1765093320,
			["US-PvE"] = { H = { "Good Driver|d|100|0" } },
		},
	})
	w2:advance(1)
	eq(c2.W.HelperListInfo(), nil, "v ~= 1 ignored")
	clean(w)
	clean(w2)
end)

test("helper list: other realm/faction ignored, closed driver never shown", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local data = {
		v = 1,
		made = 1765093320,
		["EU-PvE"] = { H = { "Wrong Realm|d|999|1" } },
		["US-PvE"] = { A = { "Wrong Faction|d|999|1" } },
	}
	local c = helperClient(w, "Rider Isolate", {
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = data,
	})
	w:advance(1)
	eq(c.W.HelperListInfo(), nil, "other realm and other faction produce nil info")
	eq(#c.W.KnownDrivers(), 0, "other realm and other faction not added to KnownDrivers")

	-- Closed/non-answering driver in Helper list is never shown in W.drivers
	local wClosed = newWorld({ realm = "US-PvE" })
	local cClosed = helperClient(wClosed, "Rider Closed", {
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = {
			v = 1,
			made = 1765093320,
			["US-PvE"] = { H = { "Silent Driver|d|999|1" } },
		},
	})
	wClosed:advance(12)
	eq(cClosed.W.drivers["silent driver"], nil, "driver who does not answer is never shown")

	clean(w)
	clean(wClosed)
end)

-- 2.9.11: the Helper has RP-PvP lists. Until then W.SEEDS had no row for the two RP-PvP types, which this test's old form
-- asked for ("RP-PvP ignored completely"): a character of theirs counted as one whose type is not known, and was given the
-- file's one list for the side, whatever type it was for.
for _, t in ipairs({ { rs = "EU-RPPvP", realm = "CAMWOW EU4 Realm 7 RPPvP", other = "EU-PvE" }, { rs = "US-RPPvP", realm = "CAMWOW US2 Realm 4 RP PvP", other = "US-PvP" } }) do
	test("helper list 2911: " .. t.rs .. ": its own list is read, another type's list never", function()
		local own, other = { H = { "Rp Driver|d|999|1" } }, { H = { "Other Driver|d|1000|1" }, A = { "Other Side|d|1000|1" } }
		local function rider(lists)
			local w = ringsOff(newWorld({ realm = t.realm }))
			local data = { v = 1, made = 1765093320 }
			for k, v in pairs(lists) do data[k] = v end
			local c = helperClient(w, "Rider Rppvp", { realm = t.realm, faction = "Horde", helperData = data })
			w:advance(1)
			eq(c.W.Ruleset(), t.rs, "the realm's name says the type")
			return w, c
		end
		local function asked(w, c)
			w:advance(60)
			local n = {}
			for _, m in ipairs(msgs(w, nil, c.player.name)) do if m.chatType == "WHISPER" then n[tostring(m.target)] = true end end
			return n
		end
		-- its own list beside another type's
		local w1, c1 = rider({ [t.rs] = own, [t.other] = other })
		eq(c1.W.HelperStatus() ~= "elsewhere", true, "its own list is there")
		eq(c1.W.HelperListInfo().drivers, 1, "one driver, of its own list")
		local a1 = asked(w1, c1)
		ok(a1["Rp Driver"], "the driver of its list is asked")
		ok(not a1["Other Driver"], "the driver of the other type's list is not")
		clean(w1)
		-- only another type's list, same side
		local w2, c2 = rider({ [t.other] = other })
		eq(c2.W.HelperListInfo(), nil, "no list of its own: none")
		eq(c2.W.HelperStatus(), "elsewhere", "and the signal bars can say whose list it is")
		eq(#c2.W.KnownDrivers(), 0, "nobody of the other type is known")
		ok(not asked(w2, c2)["Other Driver"], "nor asked")
		clean(w2)
	end)
end

test("helper list: Settings line uses made time, chat line printed once per list date", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local madeTs = 1765093320
	local data = {
		v = 1,
		made = madeTs,
		["US-PvE"] = { H = {
			"First Driver|d|100|1",
			"Second Driver|d|200|2",
			"Third Rider|r|0|0",
		} },
	}
	local c = helperClient(w, "Rider UI", {
		class = "WARLOCK", -- (only she sees the line: the Driving page is a Warlock's)
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = data,
	})
	w:advance(1)

	-- Chat line once on first login with this madeTs
	local foundChat = 0
	for _, line in ipairs(c.chatLines or {}) do
		if line:find("Wuber Helper connected: 2 drivers to check on your server type and faction.", 1, true) then
			foundChat = foundChat + 1
		end
	end
	eq(foundChat, 1, "first-login chat line printed once with driver count (2)")
	eq(c.W.db.helperListMade, madeTs, "list made timestamp saved in W.db")

	-- Open Settings > Driving and verify the line under starter-list row
	c.W.SetAdvanced(true)
	c.W.UI.Toggle("settings")
	w:advance(1) -- Settings is built once the window's opening animation has ended (before: inside the first open)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	local expectedTime = c.env.date("%H:%M", madeTs)
	local noteStr = P.words(c)
	ok(noteStr:find("3 names from the Wuber Helper", 1, true), "Settings line shows total valid count (3): " .. tostring(noteStr))
	ok(noteStr:find("loaded " .. expectedTime, 1, true), "Settings line shows file's made time (" .. expectedTime .. "): " .. tostring(noteStr))

	-- Second login with same madeTs: no duplicate chat line
	local w2 = newWorld({ realm = "US-PvE" })
	local c2 = helperClient(w2, "Rider UI", {
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = data,
		db = { helperListMade = madeTs },
	})
	w2:advance(1)
	local foundChat2 = 0
	for _, line in ipairs(c2.chatLines or {}) do
		if line:find("Wuber Helper connected", 1, true) then
			foundChat2 = foundChat2 + 1
		end
	end
	eq(foundChat2, 0, "same list date does not repeat chat line")

	clean(w)
	clean(w2)
end)

test("helper list: starter-list seed overlap respects SEEDS_KNOWN and SEEDS_PER_ROUND", function()
	local w = ringsOff(newWorld({ realm = "CAMWOW EU4 Realm 1 PvE" }))
	local baseTime = 1765090000
	local seedNames = {}
	for i = 1, 20 do
		local first = string.format("Hseed%03d", i)
		local letters = first:gsub("%d", function(d) return string.char(97 + tonumber(d)) end)
		letters = letters:sub(1, 1):upper() .. letters:sub(2)
		seedNames[i] = letters .. " Lock"
	end

	local entries = {}
	for i, sname in ipairs(seedNames) do
		entries[#entries + 1] = string.format("%s|d|%d|1", sname, baseTime + 500 - i)
	end
	-- Add 30 non-seed helper drivers with slightly older timestamps
	for i = 1, 30 do
		local first = string.format("Hnon%03d", i)
		local letters = first:gsub("%d", function(d) return string.char(97 + tonumber(d)) end)
		letters = letters:sub(1, 1):upper() .. letters:sub(2)
		entries[#entries + 1] = string.format("%s Lock|d|%d|1", letters, baseTime + 100 - i)
	end

	local c = helperClient(w, "Rider Seed Overlap", {
		realm = "CAMWOW EU4 Realm 1 PvE",
		faction = "Horde",
		seeds = { ["EU-PvE"] = seedNames },
		helperData = {
			v = 1,
			made = 1765093320,
			["EU-PvE"] = { H = entries },
		},
	})
	w:advance(1)
	-- A channel that has told her of a driver (the pair of marks her whisper round reads): the starter names on the
	-- Helper's list then stay guesses. In a silent channel they are asked as Helper drivers, as with no channel (spec A1;
	-- tests/discovery/helper_cold_test.lua).
	local heardKey, at = c.W.Key("Chan Driver"), c.W.Mod("Net.Base").now()
	c.W.drivers[heardKey] = { key = heardKey, name = "Chan Driver", addr = "Chan Driver", heard = at, state = "open",
		price = 6000, dest = "Orgrimmar", team = 3 }
	c.W.fallback.chanHeard[heardKey] = at

	local kd = c.W.KnownDrivers()
	local pureSeedsInKd = 0
	for _, e in ipairs(kd) do
		if e.seed and not e.founder and not e.fav and not e.club and not e.seen and not e.trip then
			pureSeedsInKd = pureSeedsInKd + 1
		end
	end
	local NETK = c.W.Mod("Net.Base").NETK
	ok(pureSeedsInKd <= NETK.SEEDS_KNOWN, "KnownDrivers keeps at most SEEDS_KNOWN (" .. NETK.SEEDS_KNOWN .. ") seeds, got " .. pureSeedsInKd)

	-- Login round asks at most SEEDS_PER_ROUND (2) seeds
	w:advance(18)
	local q1 = msgs(w, "Q", c.player.name, "WHISPER")
	eq(#q1, 8, "8 Qs sent in round 1")
	local seedSet = {}
	for _, sname in ipairs(seedNames) do seedSet[c.W.Key(sname)] = true end
	local seedsAsked = 0
	for _, m in ipairs(q1) do
		if seedSet[c.W.Key(m.target)] then seedsAsked = seedsAsked + 1 end
	end
	ok(seedsAsked <= NETK.SEEDS_PER_ROUND, "WhisperRound asks at most SEEDS_PER_ROUND (" .. NETK.SEEDS_PER_ROUND .. ") seeds, asked " .. seedsAsked)

	clean(w)
end)

test("helper list: 300 drivers walked via real WhisperRound timing past top 72 without offlineUntil cheat", function()
	local w = ringsOff(newWorld({ realm = "CAMWOW US4 Realm 1 PvE" }))
	local entries = {}
	local baseTime = 1765090000
	local allKeys = {}
	for i = 1, 300 do
		local first = string.format("Hdrv%03d", i)
		local letters = first:gsub("%d", function(d) return string.char(97 + tonumber(d)) end)
		letters = letters:sub(1, 1):upper() .. letters:sub(2)
		local name = letters .. " Lock"
		entries[i] = string.format("%s|d|%d|3", name, baseTime + (301 - i))
		allKeys[i] = name:lower()
	end

	local c = helperClient(w, "Rider Real Walk", {
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = {
			v = 1,
			made = 1765093320,
			["US-PvE"] = { H = entries },
		},
	})
	w:advance(18) -- login round (round 1)

	-- Run 37 more rounds at 65s intervals (no manual offlineUntil)
	for _ = 2, 38 do
		w:advance(65)
		c.W.WhisperRound("full")
		w:advance(10)
	end

	local asked = {}
	for _, m in ipairs(msgs(w, "Q", c.player.name, "WHISPER")) do
		asked[c.W.Key(m.target)] = true
	end
	local reachedPast72 = 0
	for i = 73, 300 do
		if asked[allKeys[i]] then reachedPast72 = reachedPast72 + 1 end
	end
	ok(reachedPast72 >= 200, "walked past top 72 to reach >= 200 of remaining 228 drivers, reached " .. reachedPast72)
	ok(asked[allKeys[300]], "reached the 300th driver (" .. allKeys[300] .. ")")

	clean(w)
end)

test("helper list: WhisperRound tries seen, trip, unconfirmed, contact ahead of pure helper drivers", function()
	local w = ringsOff(newWorld({ realm = "CAMWOW US4 Realm 1 PvE" }))
	local entries = {}
	local baseTime = 1765090000
	for i = 1, 10 do
		local first = string.format("Hpur%03d", i)
		local letters = first:gsub("%d", function(d) return string.char(97 + tonumber(d)) end)
		letters = letters:sub(1, 1):upper() .. letters:sub(2)
		entries[i] = string.format("%s Lock|d|%d|1", letters, baseTime + (20 - i))
	end

	w:advance(310) -- advance GetTime() so a positive qAt (> -1) can still be >= 300s old
	local c = helperClient(w, "Rider Tiers", {
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		db = {
			rides = {
				{ driver = "Trip Driver", driverKey = "trip driver", at = 1 },
			},
		},
		helperData = {
			v = 1,
			made = 1765093320,
			["US-PvE"] = { H = entries },
		},
	})
	local tClock = c.env.time()
	c.W.db.seenDrivers = {
		["seen driver"] = { name = "Seen Driver", addr = "Seen Driver", at = tClock - 100 },
	}
	c.W.db.peers = {
		["contact peer"] = { name = "Contact Peer", addr = "Contact Peer", at = tClock - 100 },
	}
	-- Give seen driver an older qAt (> 300s ago, > -1) to prove tier beats unasked helper (qAt = -1)
	c.W.fallback.qAt["seen driver"] = c.env.GetTime() - 305
	c.W.fallback.unconfirmed["unconf driver"] = { key = "unconf driver", name = "Unconf Driver", at = c.env.GetTime() - 10, from = "peer", tries = 0 }

	w:advance(18) -- login round asks 8
	local asked = {}
	for _, m in ipairs(msgs(w, "Q", c.player.name, "WHISPER")) do
		asked[c.W.Key(m.target)] = true
	end
	ok(asked["seen driver"], "seen driver asked ahead of pure helper")
	ok(asked["trip driver"], "trip driver asked ahead of pure helper")
	ok(asked["unconf driver"], "unconfirmed driver asked ahead of pure helper")
	ok(asked["contact peer"], "contact peer asked ahead of pure helper")

	clean(w)
end)
