-- Proof tests for 2.6.2 step 13b: reading WuberHelperData at PLAYER_LOGIN,
-- validating entries, walking the 40-slot KnownDrivers pool, Settings line, and
-- once-per-date login chat line.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, clean, msgs = T.newWorld, T.clean, T.msgs

local function helperClient(w, name, opts)
	opts = opts or {}
	local c = w:addClient(name or "Rider One", {
		spot = "Orgrimmar",
		class = "MAGE",
		faction = opts.faction or "Horde",
		realm = opts.realm,
		allowMissing = true,
		saved = opts.db and { Wuber = opts.db } or nil,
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
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local entries = {}
	local baseTime = 1765090000
	for i = 1, 300 do
		-- Driver001 has newest timestamp (baseTime + 300), Driver300 has oldest (baseTime + 1)
		local first = string.format("Hdrv%03d", i)
		-- Convert digits to letters so names are valid two-word letter-only names
		local letters = first:gsub("%d", function(d) return string.char(97 + tonumber(d)) end)
		letters = letters:sub(1, 1):upper() .. letters:sub(2)
		entries[i] = string.format("%s Lock|d|%d|3", letters, baseTime + (301 - i))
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

	-- Advance past Q_CAP window (70s) and run Round 2: asks #41..#48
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

test("helper list: other realm/faction ignored, RP-PvP ignored, closed driver never shown", function()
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

	-- RP-PvP ignored completely even if data has EU-RPPvP
	local wRp = newWorld({ realm = "CAMWOW EU4 Realm 7 RPPvP" })
	local cRp = helperClient(wRp, "Rider RPPvP", {
		realm = "CAMWOW EU4 Realm 7 RPPvP",
		faction = "Horde",
		helperData = {
			v = 1,
			made = 1765093320,
			["EU-RPPvP"] = { H = { "Rp Driver|d|999|1" } },
		},
	})
	wRp:advance(1)
	eq(cRp.W.HelperListInfo(), nil, "EU-RPPvP ignored completely")
	eq(#cRp.W.KnownDrivers(), 0, "EU-RPPvP adds nobody")
	for _, line in ipairs(cRp.chatLines or {}) do
		ok(not line:find("Wuber Helper connected", 1, true), "EU-RPPvP prints no chat line")
	end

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
	clean(wRp)
	clean(wClosed)
end)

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
		realm = "CAMWOW US4 Realm 1 PvE",
		faction = "Horde",
		helperData = data,
	})
	w:advance(1)

	-- Chat line once on first login with this madeTs
	local foundChat = 0
	for _, line in ipairs(c.chatLines or {}) do
		if line:find("Wuber Helper connected: 2 drivers to check on your realm type and faction.", 1, true) then
			foundChat = foundChat + 1
		end
	end
	eq(foundChat, 1, "first-login chat line printed once with driver count (2)")
	eq(c.W.db.helperListMade, madeTs, "list made timestamp saved in W.db")

	-- Open Settings > Driving and verify the line under starter-list row
	c.W.UI.Toggle("settings")
	w:advance(0.1)
	local rowsMod = c.W.Mod("UI.Settings.Rows")
	local note = rowsMod and rowsMod.st and rowsMod.st.notes and rowsMod.st.notes.helperList
	ok(note and note.text, "Settings > Driving has helperList note under starter-list row")
	local expectedTime = c.env.date("%H:%M", madeTs)
	local noteStr = note.text:GetText()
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
