-- Mutation guard tests for Wuber/Net/Inbox.lua,
-- Wuber/Net/Discovery.lua, Wuber/Drive/AutoLines.lua, and Wuber/Drive/Cut.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(name, spot)
	local w = T.newWorld()
	local c = T.rider(w, name or T.BEA, { spot = spot or "Orgrimmar", class = "MAGE" })
	T.settle(w)
	return w, c, c.W
end

local function setupDriver(name, spot)
	local w = T.newWorld()
	local d = T.driver(w, name or T.ANITA, { spot = spot or "Ratchet" })
	T.settle(w)
	return w, d, d.W, d.W.Drive
end

---------------------------------------------------------------------------
-- Wuber/Net/Inbox.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Net/Inbox.lua:62 (cmp ~=->==: channel-kind D over PARTY is accepted instead of ignored)
-- guards Wuber/Net/Inbox.lua:63 (cmp ~=->==: whisper-only kind B over CHANNEL is accepted instead of ignored)
-- guards Wuber/Net/Inbox.lua:112 (drop statement: whisper kind B fails to record fb.booked and clear fb.riders)
test("mutation b17 inbox enforces channel vs whisper trust and records B booking", function()
	local w, c, W = setupClient()
	local fb = W.Mod("Net.Base").fb
	local before = W.net.heard
	-- D over PARTY must be ignored (neither CHANNEL nor WHISPER)
	c:fire("CHAT_MSG_ADDON", W.PREFIX, "D~1~Ratchet~1413~5000~Test~open~1~1", "PARTY", T.ANITA)
	eq(W.net.heard, before, "D over PARTY ignored")
	-- B over CHANNEL must be ignored (whisper-only kind)
	fb.riders["dan miller"] = W.Now()
	fb.booked["dan miller"] = nil
	c:fire("CHAT_MSG_ADDON", W.PREFIX, "B~1", "CHANNEL", "Dan Miller", nil, nil, 1, W.CHANNEL)
	eq(W.net.heard, before, "B over CHANNEL ignored")
	eq(fb.booked["dan miller"], nil, "B over CHANNEL does not mark booked")
	ok(fb.riders["dan miller"] ~= nil, "B over CHANNEL does not clear rider")
	-- B over WHISPER is accepted and updates fb.booked / clears fb.riders
	c:fire("CHAT_MSG_ADDON", W.PREFIX, "B~1", "WHISPER", "Dan Miller")
	eq(W.net.heard, before + 1, "B over WHISPER counted")
	ok(fb.booked["dan miller"] ~= nil, "B over WHISPER marks booked")
	eq(fb.riders["dan miller"], nil, "B over WHISPER clears rider")
	T.clean(w)
end)

-- guards Wuber/Net/Inbox.lua:162 (cmp ==->~=: own PASSWORD_CHANGED notice triggers channelPassword(false))
-- guards Wuber/Net/Inbox.lua:169 (cmp ==->~=: WRONG_PASSWORD notice does not trigger channelPassword(true))
test("mutation b17 inbox ignores self PASSWORD_CHANGED and handles WRONG_PASSWORD", function()
	local w, c, W = setupClient()
	local BaseMod = W.Mod("Net.Base")
	local calls = {}
	local origCP = BaseMod.channelPassword
	BaseMod.channelPassword = function(v) calls[#calls + 1] = v end
	-- Self PASSWORD_CHANGED must be ignored
	c:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "PASSWORD_CHANGED", nil, nil, W.CHANNEL, W.Me(), nil, nil, nil, W.CHANNEL)
	eq(#calls, 0, "self PASSWORD_CHANGED ignored")
	-- Non-WRONG_PASSWORD notice must not set password flag
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", nil, nil, W.CHANNEL, nil, nil, nil, nil, W.CHANNEL)
	eq(#calls, 0, "YOU_JOINED does not call channelPassword")
	-- WRONG_PASSWORD notice sets password flag true
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "WRONG_PASSWORD", nil, nil, W.CHANNEL, nil, nil, nil, nil, W.CHANNEL)
	BaseMod.channelPassword = origCP
	eq(#calls, 1, "WRONG_PASSWORD calls channelPassword once")
	eq(calls[1], true, "WRONG_PASSWORD passes true")
	T.clean(w)
end)


---------------------------------------------------------------------------
-- Wuber/Net/Discovery.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Net/Discovery.lua:161 (cmp >->=: prunePeers fails to cap contacts at PEERS_MAX)
-- guards Wuber/Net/Discovery.lua:164 (cmp <-->=: prunePeers evicts newest instead of oldest)
test("mutation b17 discovery Contacts caps at PEERS_MAX and evicts oldest", function()
	local w, c, W = setupClient()
	local NETK = W.Mod("Net.Base").NETK
	local t = c.env.time()
	W.db.peers = {}
	for i = 1, NETK.PEERS_MAX + 2 do
		local c1 = string.char(97 + math.floor((i - 1) / 26))
		local c2 = string.char(97 + ((i - 1) % 26))
		local k = "peer" .. c1 .. c2 .. " test"
		local n = "Peer" .. c1 .. c2 .. " Test"
		W.db.peers[k] = { name = n, addr = n, at = t - (NETK.PEERS_MAX + 3 - i) }
	end
	local contacts = W.Contacts()
	eq(#contacts, NETK.PEERS_MAX, "contacts capped at PEERS_MAX")
	-- Oldest two (peeraa, peerab) should be evicted; newest kept first
	local lastIdx = NETK.PEERS_MAX + 2
	local lc1 = string.char(97 + math.floor((lastIdx - 1) / 26))
	local lc2 = string.char(97 + ((lastIdx - 1) % 26))
	eq(contacts[1].key, "peer" .. lc1 .. lc2 .. " test", "newest contact kept first")
	eq(W.db.peers["peeraa test"], nil, "oldest contact evicted")
	eq(W.db.peers["peerab test"], nil, "second oldest contact evicted")
	T.clean(w)
end)

-- guards Wuber/Net/Discovery.lua:194 (swap and->or: founders kept in KnownDrivers off founder ruleset)
test("mutation b17 discovery KnownDrivers excludes founders off founder ruleset", function()
	local w, c, W = setupClient()
	local origOnFounder = W.OnFounderRuleset
	local founderName = W.SEED_FOUNDERS and W.SEED_FOUNDERS[1]
	local founderKey = founderName and W.Key(founderName)
	ok(founderKey ~= nil, "has a founder seed")
	W.db.favs[founderKey] = true
	W.db.favs["dan miller"] = true
	W.OnFounderRuleset = function() return false end
	local foundFounder, foundDan = false, false
	for _, e in ipairs(W.KnownDrivers()) do
		if e.key == founderKey then foundFounder = true end
		if e.key == "dan miller" then foundDan = true end
	end
	W.OnFounderRuleset = origOnFounder
	eq(foundFounder, false, "founder excluded from KnownDrivers when not on founder ruleset")
	eq(foundDan, true, "non-founder fav still included when not on founder ruleset")
	T.clean(w)
end)

-- guards Wuber/Net/Discovery.lua:489 (cmp >->=: PruneDirectory keeps expired or future-dated entries)
-- guards Wuber/Net/Discovery.lua:544 (cmp >->=: DirectoryNames exceeds MAX_BYTES 250-byte limit)
test("mutation b17 discovery PruneDirectory and DirectoryNames enforce TTL and 250-byte cap", function()
	local w, c, W = setupClient()
	local NETK = W.Mod("Net.Base").NETK
	local t = c.env.time()
	W.db.directory = {
		["old driver"] = { name = "Old Driver", lastSeen = t - NETK.DIRECTORY_KEEP - 10 },
		["future driver"] = { name = "Future Driver", lastSeen = t + 86400 + 60 },
		["fresh driver"] = { name = "Fresh Driver", lastSeen = t - 10 },
	}
	local left = W.PruneDirectory()
	eq(left, 1, "only fresh entry survives PruneDirectory")
	ok(W.db.directory["fresh driver"] ~= nil, "fresh entry kept")
	eq(W.db.directory["old driver"], nil, "expired entry pruned")
	eq(W.db.directory["future driver"], nil, "future-dated entry pruned")
	-- 8 long valid names (38 bytes each -> 8*39 > 250) must be capped at NETK.MAX_BYTES
	W.db.directory = {}
	for i = 1, 8 do
		local tag = string.char(64 + i)
		local nm = "Longfirst" .. string.rep("a", 10) .. " Longlast" .. string.rep("b", 9) .. tag
		W.db.directory[W.Key(nm)] = { name = nm, lastSeen = t - i }
	end
	local names = W.DirectoryNames("other")
	ok(#names > 0 and #names < 8, "DirectoryNames stopped before 8 to fit MAX_BYTES")
	local encoded = W.Encode("K", unpack(names))
	ok(#encoded <= NETK.MAX_BYTES, "encoded K fits within MAX_BYTES")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Drive/AutoLines.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Drive/AutoLines.lua:93 (cmp ~=->==: SetLineOn(kind, false) creates empty d.lines table)
test("mutation b17 autolines SetLineOn false does not create saved lines table", function()
	local w, d, W, DR = setupDriver()
	W.db.drive.lines = nil
	eq(DR.SetLineOn("greet", false), false, "SetLineOn false returns false")
	eq(W.db.drive.lines, nil, "d.lines stays nil when turned off while absent")
	ok(DR.SetLineOn("greet", true), "SetLineOn true returns true")
	eq(type(W.db.drive.lines), "table", "d.lines created when turned on")
	T.clean(w)
end)

-- guards Wuber/Drive/AutoLines.lua:109 (cmp <-->=: paced allows whisper under global L.gap)
-- guards Wuber/Drive/AutoLines.lua:111 (cmp <-->=: paced allows second line to same person under L.person)
-- guards Wuber/Drive/AutoLines.lua:125 (swap and->or: unclear whisper customer accepted by CanLine)
-- guards Wuber/Drive/AutoLines.lua:233 (cmp >->=: TryLine sends whisper longer than 255 bytes)
test("mutation b17 autolines CanLine and TryLine enforce sender trust, pacing and 255-byte limit", function()
	local w, d, W, DR = setupDriver()
	DR.SetOpen(true)
	w:advance(1)
	DR.SetLineOn("greet", true)
	DR.SetLineOn("pay", true)
	local key = W.Key(T.BEA)
	local c = {
		name = T.BEA, state = "joined", source = "whisper",
		auto = nil, msg = "hello there", joinedAt = W.Now(),
	}
	DR.customers[key] = c
	DR.units[key] = "party1"
	-- Unclear whisper (auto ~= "whisper" and not WuberLine) must be rejected
	local can, why = DR.CanLine("greet", c)
	eq(can, false, "unclear whisper rejected")
	ok(why and why:find("clear request"), "reason mentions clear request")
	-- Mark as clear whisper request: now allowed
	c.auto = "whisper"
	can = DR.CanLine("greet", c)
	eq(can, true, "clear whisper allowed")
	-- Oversized text (> 255 bytes) must be rejected by TryLine
	local origText = DR.Text
	DR.Text = function() return string.rep("x", 256) end
	local okSend, whySend = DR.TryLine("greet", c)
	DR.Text = origText
	eq(okSend, false, "TryLine rejects > 255 bytes")
	eq(whySend, "no words to send", "oversized reason")
	-- Pacing: record a recent send and check L.gap (2s) and L.person (20s)
	local sent = W.Mod("Drive.AutoLines").sent
	sent[#sent + 1] = { key = "other rider", kind = "greet", at = W.Now() }
	can, why = DR.CanLine("greet", c)
	eq(can, false, "blocked by global L.gap")
	ok(why and why:find("2 seconds"), "gap reason")
	-- Age the global entry past L.gap (2s) and test L.person (20s) for same rider
	sent[1].at = W.Now() - 5
	sent[#sent + 1] = { key = key, kind = "pay", at = W.Now() - 5 }
	can, why = DR.CanLine("greet", c)
	eq(can, false, "blocked by per-person L.person")
	ok(why and why:find("20 seconds"), "person gap reason")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Drive/Cut.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Drive/Cut.lua:96 (cmp >->=: writeLog fails to trim l.cut at CUT_LOG_MAX)
-- guards Wuber/Drive/Cut.lua:130 (swap and->or: unclosed previous shift saved tally not logged on new shift)
test("mutation b17 cut logs previous saved shift on new shift and trims at CUT_LOG_MAX", function()
	local w, d, W, DR = setupDriver()
	local log = W.db.drive.log
	log.cut = {}
	for i = 1, DR.CUT_LOG_MAX do
		log.cut[i] = { at = i, gold = 1000, casts = {}, clicks = {}, rule = "clicks", pct = 40 }
	end
	-- Simulate reload: DR.cut.since is nil, l.shift has a new start, sh.cut holds old shift
	DR.cut.since, DR.cut.stop, DR.cut.logged, DR.cut.gold = nil, nil, false, 0
	log.shift = {
		start = 2000,
		cut = { since = 1000, gold = 5000, casts = { [W.myKey] = 1 }, clicks = {}, names = {} },
	}
	DR.CutTick()
	local entries = DR.CutLog()
	eq(#entries, DR.CUT_LOG_MAX, "cut log trimmed to CUT_LOG_MAX")
	eq(entries[#entries].at, 1000, "previous unclosed shift logged")
	eq(entries[#entries].gold, 5000, "previous shift gold preserved")
	eq(entries[1].at, 2, "oldest entry (at=1) evicted")
	T.clean(w)
end)

-- guards Wuber/Drive/Cut.lua:247 (cmp >->=: DR.Cut sorts smallest share first)
-- guards Wuber/Drive/Cut.lua:248 (cmp <-->=: DR.Cut breaks share ties in reverse name order)
-- guards Wuber/Drive/Cut.lua:264 (cmp >->=: DR.CutText exceeds TEXT_MAX 240 bytes)
test("mutation b17 cut orders rows by share desc then name asc and caps CutText at 240 bytes", function()
	local w, d, W, DR = setupDriver()
	W.db.drive.log.shift = { start = 5000 }
	DR.CutTick()
	-- Equal shares for two helpers, larger share for caster
	DR.cut.gold = 10000
	DR.cut.casts = { ["anita lift"] = 1 }
	DR.cut.clicks = { ["zara smith"] = 1, ["adam jones"] = 1 }
	DR.cut.names = { ["anita lift"] = "Anita Lift", ["zara smith"] = "Zara Smith", ["adam jones"] = "Adam Jones" }
	local rows = DR.Cut()
	eq(#rows, 3, "3 crew rows")
	eq(rows[1].key, "anita lift", "largest share first (4000)")
	eq(rows[2].key, "adam jones", "tie broken alphabetically: Adam before Zara")
	eq(rows[3].key, "zara smith", "Zara third")
	-- Many crew members: CutText must stay <= 240 bytes
	DR.cut.gold = 1000000
	DR.cut.casts = {}
	DR.cut.clicks = {}
	DR.cut.names = {}
	for i = 1, 25 do
		local k = string.format("helper%02d", i)
		DR.cut.clicks[k] = 1
		DR.cut.names[k] = string.format("Helperlongname%02d", i)
	end
	local txt = DR.CutText()
	ok(type(txt) == "string" and #txt > 0, "CutText non-empty")
	ok(txt:find(", ", 1, true) ~= nil, "CutText includes multiple entries before cap")
	ok(#txt <= 240, "CutText capped at 240 bytes")
	T.clean(w)
end)
