-- Two-digit version audit proof test (2.9.10, 2.10.0, 3.0.0, 2.99.99, and prereleases).
-- Loaded by tests/run.lua with its helper table T.
-- Explicitly proves plain text comparison fails ("2.9.10" > "2.9.9" is false) and verifies
-- every Wuber / WuberLab / WuberLabBar version comparison path handles multi-digit parts and
-- optional prerelease suffixes properly.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR, BOB, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.BEA, T.CAL

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function beacon(w, from, ver)
	w:inject(from, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~" .. ver, "CHANNEL")
	w:advance(0.5)
end

test("version two-digit: plain string comparison fails; W.ParseVersion and W.CompareVersions are numeric and handle prereleases", function()
	assert(("2.9.10" > "2.9.9") == false, "plain text comparison fails: '2.9.10' > '2.9.9' is false")
	assert(("2.10.0" > "2.9.12") == false, "plain text comparison fails: '2.10.0' > '2.9.12' is false")
	assert(("2.9.10-rc10" > "2.9.10-rc2") == false, "plain text comparison fails: '2.9.10-rc10' > '2.9.10-rc2' is false")

	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { version = "2.9.9" })
	T.settle(w)
	local W = r.W

	-- W.ParseVersion stays strict for plain a.b.c (each 0..99)
	local parseCases = {
		{ "2.9.10", "2.9.10", 20910 },
		{ "2.10.0", "2.10.0", 21000 },
		{ "3.0.0", "3.0.0", 30000 },
		{ "2.99.99", "2.99.99", 29999 },
		{ "99.99.99", "99.99.99", 999999 },
		{ "02.09.10", "2.9.10", 20910 },
	}
	for _, c in ipairs(parseCases) do
		local v, n = W.ParseVersion(c[1])
		eq(v, c[2], "ParseVersion str: " .. c[1])
		eq(n, c[3], "ParseVersion num: " .. c[1])
	end
	for _, bad in ipairs({ "2.3.1-beta", "2.9.10-rc1", "2.9.10-dev", "100.0.0", "2.100.0", "2.9.100", "2.9", "2.9.10.1", "junk", "" }) do
		eq(W.ParseVersion(bad), nil, "ParseVersion stays strict for: " .. bad)
	end

	-- W.CompareVersions handles two-digit parts and optional prerelease suffixes
	local cmpCases = {
		{ "2.9.10", "2.9.9", 1 },
		{ "2.10.0", "2.9.12", 1 },
		{ "3.0.0", "2.99.99", 1 },
		{ "2.9.10", "2.9.10-rc1", 1 },
		{ "2.9.10-rc1", "2.9.9", 1 },
		{ "2.9.10-rc10", "2.9.10-rc2", 1 },
		{ "2.9.10-rc2", "2.9.10-rc1", 1 },
		{ "2.9.10-rc1", "2.9.10-rc1", 0 },
		{ "2.9.10-rc01", "2.9.10-rc1", 0 },
		{ "2.9.10-rc.10", "2.9.10-rc.2", 1 },
		{ "2.9.10-beta10", "2.9.10-beta2", 1 },
		{ "2.9.10-rc1", "2.9.10-beta9", 1 },
		{ "2.9.10-dev.2", "2.9.10-dev", 1 },
		{ "2.9.10-alpha", "2.9.10-beta", -1 },
		{ "02.09.10", "2.9.10", 0 },
		{ "2.9.10", "junk", nil },
		{ "junk", "2.9.10", nil },
		{ "2.9.10-dev.", "2.9.10", nil },
		{ "2.9.10-dev..1", "2.9.10", nil },
		{ "2.9.10-dev-2", "2.9.10", nil },
		{ "2.9.10-1", "2.9.10", nil },
		{ "100.0.0", "2.9.10", nil },
		{ nil, "2.9.10", nil },
	}
	for _, c in ipairs(cmpCases) do
		local got = W.CompareVersions(c[1], c[2])
		eq(got, c[3], "CompareVersions(" .. tostring(c[1]) .. ", " .. tostring(c[2]) .. ")")
		local rev = W.CompareVersions(c[2], c[1])
		eq(rev, c[3] and -c[3] or nil, "antisymmetry CompareVersions(" .. tostring(c[2]) .. ", " .. tostring(c[1]) .. ")")
	end
	T.clean(w)
end)

test("version two-digit: W.VerAtLeast and UI.Rider.Ride.verAtLeast handle two-digit, prerelease, and junk bounds", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { version = "2.9.10" })
	T.settle(w)
	local W = r.W
	local rideVer = W.Mod("UI.Rider.Ride").verAtLeast
	local cases = {
		{ "2.9.10", "2.9.9", true },
		{ "2.9.9", "2.9.10", false },
		{ "2.10.0", "2.9.12", true },
		{ "2.9.12", "2.10.0", false },
		{ "3.0.0", "2.99.99", true },
		{ "2.99.99", "3.0.0", false },
		{ "2.9.10", "2.9.10-rc1", true },
		{ "2.9.10-rc1", "2.9.9", true },
		{ "2.9.10-rc1", "2.9.10-rc1", true },
		{ "2.9.10-rc10", "2.9.10-rc2", true },
		{ "2.9.9-rc1", "2.9.9.1", false },
		{ "2.9.10", "junk", false },
		{ "junk", "0.0.0", false },
		{ "2.9..10", "2.9.9", false },
		{ "2.9.10.", "2.9.9", false },
		{ "2.9.10", "2.9..9", false },
	}
	for _, c in ipairs(cases) do
		eq(W.VerAtLeast(c[1], c[2]), c[3], "W.VerAtLeast(" .. c[1] .. ", " .. c[2] .. ")")
		eq(rideVer(c[1], c[2]), c[3], "Ride.verAtLeast(" .. c[1] .. ", " .. c[2] .. ")")
	end
	T.clean(w)
end)

test("version two-digit: W.HeardVersion and W.NewerVersion trust newer two-digit releases and ignore prereleases", function()
	local cases = {
		{ mine = "2.9.9", peer = "2.9.10", want = "2.9.10" },
		{ mine = "2.9.12", peer = "2.10.0", want = "2.10.0" },
		{ mine = "2.99.99", peer = "3.0.0", want = "3.0.0" },
		{ mine = "2.9.10", peer = "2.9.9", want = nil },
		{ mine = "2.10.0", peer = "2.9.12", want = nil },
		{ mine = "3.0.0", peer = "2.99.99", want = nil },
		{ mine = "2.9.9", peer = "2.9.10-rc1", want = nil },
		{ mine = "2.9.9", peer = "2.9.10-dev", want = nil },
	}
	for _, c in ipairs(cases) do
		local w = T.newWorld({ realm = H.FOUNDER_REALM })
		local r = T.rider(w, TESTCHAR, { version = c.mine })
		T.settle(w)
		beacon(w, ANITA, c.peer)
		eq(r.W.NewerVersion(), c.want, "founder " .. c.peer .. " vs mine " .. c.mine)
		T.clean(w)
	end

	-- Two-player quorum agreement & upgrade clearing across two-digit boundaries
	do
		local w = T.newWorld({ realm = H.FOUNDER_REALM })
		local r = T.rider(w, TESTCHAR, { version = "2.9.9" })
		T.settle(w)
		local W = r.W
		beacon(w, ANITA, "2.9.10")
		eq(W.NewerVersion(), "2.9.10", "founder 2.9.10 trusted over 2.9.9")
		w:advance(86400 + 60) -- (2.9.6: for a day others do not raise the founder's word: own_word_first_296_test)
		eq(W.NewerVersion(), "2.9.10", "a day later: still told")
		W.HeardVersion(BOB, "2.10.0")
		eq(W.NewerVersion(), "2.9.10", "one player 2.10.0 not yet trusted")
		W.HeardVersion(CAL, "2.9.12")
		eq(W.NewerVersion(), "2.9.12", "two players >= 2.9.12: trusts 2.9.12")
		W.HeardVersion(BEA, "2.10.0")
		eq(W.NewerVersion(), "2.10.0", "two players >= 2.10.0: trusts 2.10.0")
		W.VERSION = "2.10.0"
		eq(W.NewerVersion(), nil, "upgrading to 2.10.0 clears notice")
		eq(W.HeardVersion(ANITA, "2.9.12"), false, "2.9.12 older than 2.10.0")
		eq(W.HeardVersion(ANITA, "2.99.99"), true, "2.99.99 newer than 2.10.0")
		eq(W.NewerVersion(), "2.99.99", "2.99.99 trusted")
		W.HeardVersion(ANITA, "3.0.0")
		eq(W.NewerVersion(), "3.0.0", "3.0.0 beats 2.99.99")
		T.clean(w)
	end

	-- Wire beacon + ride request round-trip preserves 2.9.10 and strips -rc1 without truncation
	do
		local w = T.newWorld()
		local d = T.driver(w, ANITA, { netOnly = true })
		local r = T.rider(w, TESTCHAR, { version = "2.9.10-rc1" })
		d.W.VERSION = "2.9.10"
		T.settle(w)
		T.goOnline(d)
		local heard = r.W.drivers[key(ANITA)]
		eq(heard and heard.ver, "2.9.10", "wire beacon preserves two-digit patch 2.9.10")
		local ride = r.W.RequestRide(key(ANITA))
		ok(ride, "wire ride requested")
		w:advance(1)
		eq(d.W.incoming[1] and d.W.incoming[1].riderVer, "2.9.10", "wire request strips -rc1 and preserves 2.9.10")
		T.clean(w)
	end
end)

test("version two-digit: UI.WhatsNew compares newsSeen numerically and handles prerelease newsSeen", function()
	local cases = {
		{ cur = "2.9.10", seen = "2.9.9", show = true },
		{ cur = "2.10.0", seen = "2.9.12", show = true },
		{ cur = "3.0.0", seen = "2.99.99", show = true },
		{ cur = "2.9.10", seen = "2.9.10-rc1", show = true },
		{ cur = "2.9.10-dev", seen = "2.9.9", show = true, expectVer = "2.9.10" },
		{ cur = "2.9.9", seen = "2.9.10", show = false },
		{ cur = "2.9.10", seen = "2.9.10", show = false },
	}
	local function findWhatsNewLogin(W)
		local _, loginFns = debug.getupvalue(W.OnLogin, 1)
		for _, fn in ipairs(loginFns or {}) do
			local info = debug.getinfo(fn, "S")
			if info and info.source and info.source:find("WhatsNew%.lua$") then
				return fn
			end
		end
		error("WhatsNew OnLogin callback not found")
	end
	for _, c in ipairs(cases) do
		local w = T.newWorld()
		local r = T.rider(w, TESTCHAR, { version = "2.9.1", saved = { Wuber = { coach = true, newsSeen = c.seen } } })
		local Mod = r.W.Mod("UI.WhatsNew")
		local normVer = c.expectVer or c.cur
		eq(Mod.Version(), "2.9.1", "initial WhatsNew.Version")
		Mod.NOTES[normVer] = { title = "Test " .. normVer, "Line" }
		r.W.VERSION = c.cur
		eq(Mod.Version(), normVer, "WhatsNew.Version(" .. c.cur .. ")")
		r.W.db.newsSeen = c.seen
		findWhatsNewLogin(r.W)()
		eq(Mod.Pending(), c.show and normVer or nil,
			"WhatsNew.Pending for " .. c.cur .. " vs seen " .. c.seen)
		T.clean(w)
	end
end)

test("version two-digit: Net.Outreach mention turn, Drive.AutoReply ReplyTurn, Drive.Leads, Drive.Service, Drive.Team", function()
	-- Drive.AutoReply.ReplyTurn: driver on 2.9.9 yields to peer on 2.9.10 / 2.9.10-rc1 / 2.10.0 / 3.0.0
	local function findAskerForPeer(DR, peerKey)
		local function score(askerKey, dk)
			local s = askerKey .. "|" .. dk
			local h = 7
			for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483647 end
			return h
		end
		for i = 1, 200 do
			local ak = "asker" .. i
			if score(ak, peerKey) < score(ak, DR.myKey or key(ANITA)) then return ak end
		end
		error("no asker key found")
	end

	do
		local w = T.newWorld()
		local a = T.driver(w, ANITA, { spot = "Orgrimmar", version = "2.9.9" })
		T.settle(w)
		local DR = a.W.Drive
		local bk = key(BOB)
		local asker = findAskerForPeer({ myKey = key(ANITA) }, bk)
		for _, pv in ipairs({ "2.9.10", "2.9.10-rc1", "2.10.0", "3.0.0", "2.99.99" }) do
			a.W.drivers[bk] = { dest = "Orgrimmar", state = "open", ver = pv }
			local okTurn, why = DR.ReplyTurn(asker, "Orgrimmar")
			eq(okTurn, false, "ReplyTurn yields to peer " .. pv)
			eq(why, "another driver's turn", "ReplyTurn reason for " .. pv)
		end
		a.W.drivers[bk] = { dest = "Orgrimmar", state = "open", ver = "2.3.9" }
		eq(DR.ReplyTurn(asker, "Orgrimmar"), true, "ReplyTurn ignores pre-2.4.0 peer")
		T.clean(w)
	end

	-- Net.Outreach: captain on 2.9.10 / 2.10.0 / 3.0.0 / 2.9.10-rc1 beats crew member on 2.9.9 in mentionTurn;
	-- captain on 2.9.8 does NOT block crew member on 2.9.9.
	do
		local w = T.newWorld()
		local m = T.driver(w, BOB, {
			spot = "Orgrimmar",
			version = "2.9.9",
			saved = { Wuber = { chars = { [key(BOB)] = { captain = ANITA, crew = {}, wizard = true } } } },
		})
		T.settle(w)
		w:advance(120)
		local ak = key(ANITA)
		for i, cv in ipairs({ "2.9.10", "2.10.0", "3.0.0", "2.9.10-rc1" }) do
			m.W.drivers[ak] = { dest = "Orgrimmar", state = "open", ver = cv }
			local mark = #w.addonLog
			local speaker = "Ask Er" .. string.char(64 + i)
			m.W.HeardChatLine("anyone using wuber?", speaker, "General - Orgrimmar", "general")
			w:advance(20)
			local sent = 0
			for j = mark + 1, #w.addonLog do
				local e = w.addonLog[j]
				if e.from == BOB and tostring(e.text):find("^Q~") then sent = sent + 1 end
			end
			eq(sent, 0, "Outreach yields mention Q to captain on " .. cv)
		end
		m.W.drivers[ak] = { dest = "Orgrimmar", state = "open", ver = "2.9.8" }
		local markPos = #w.addonLog
		m.W.HeardChatLine("anyone using wuber?", "Ask Pos", "General - Orgrimmar", "general")
		w:advance(20)
		local sentPos = 0
		for j = markPos + 1, #w.addonLog do
			local e = w.addonLog[j]
			if e.from == BOB and tostring(e.text):find("^Q~") then sentPos = sentPos + 1 end
		end
		ok(sentPos >= 1, "Outreach sends mention Q when captain is older (2.9.8 vs 2.9.9)")
		T.clean(w)
	end

	-- Drive.Leads: DR.RelayReply and DR.Forward recognize 2.9.10, 2.10.0, 3.0.0, 2.9.10-rc1 as >= 2.6.3
	do
		local w = T.newWorld()
		local clickerName = "Clicker One"
		local leader = T.driver(w, ANITA, {
			spot = "Orgrimmar",
			version = "2.9.10",
			saved = { Wuber = { chars = { [key(ANITA)] = { crew = { { name = clickerName, role = "clicker", app = true } }, captain = "", wizard = true } } } },
		})
		local clicker = w:addClient(clickerName, {
			spot = "Undercity",
			class = "WARRIOR",
			faction = "Horde",
			saved = { Wuber = { chars = { [key(clickerName)] = { crew = { { name = ANITA, role = "lock", app = true } }, captain = ANITA, wizard = true } } } },
		})
		w:group({ ANITA, clickerName })
		T.settle(w)
		local LDR = leader.W.Drive
		local CDR = clicker.W.Drive
		LDR.SetOpen(true)
		for _, cv in ipairs({ "2.9.10", "2.10.0", "3.0.0", "2.9.10-rc1" }) do
			LDR.apps[key(clickerName)] = { version = cv, role = "H" }
			local targetName = "Lead Test" .. cv:gsub("%W", "")
			LDR.RelayReply(targetName, nil, key(clickerName))
			local _, code, why = LDR.ReplyStatus({ state = "lead", name = targetName })
			eq(code, "N1", "RelayReply code for clicker " .. cv)
			eq(why, "not a clear request", "RelayReply why for clicker " .. cv)
		end
		LDR.apps[key(clickerName)] = { version = "2.6.2", role = "H" }
		LDR.RelayReply("Old Clicker", nil, key(clickerName))
		local _, oldCode, oldWhy = LDR.ReplyStatus({ state = "lead", name = "Old Clicker" })
		eq(oldCode, "A4", "RelayReply code for old clicker 2.6.2")
		eq(oldWhy, "older clicker", "RelayReply why for old clicker 2.6.2")

		-- DR.Forward on clicker: accepts leader 2.9.10, 2.10.0, 3.0.0, 2.9.10-rc1
		CDR.BookShareOn = function() return true end -- stub: real BookShareOn reads crew share setting; isolated here to test leader version gate
		CDR.BookOwn = function() return true end -- stub: real BookOwn checks book ownership; isolated here to test leader version gate
		CDR.TrustKey = function() return true end -- stub: real TrustKey checks crew trust; isolated here to test leader version gate
		CDR.LeaderOf = function() return key(ANITA) end -- stub: real LeaderOf reads raid/party leader key; isolated here to test leader version gate
		local sentBulk = 0
		CDR.SendBulk = function(kind) if kind == "HRD" then sentBulk = sentBulk + 1 end end -- stub: real SendBulk queues addon chat; counted here to verify HRD dispatch
		for i, lv in ipairs({ "2.9.10", "2.10.0", "3.0.0", "2.9.10-rc1" }) do
			CDR.apps[key(ANITA)] = { version = lv, role = "L" }
			eq(CDR.Forward("Ask Er", "sum please", "lead"), true, "Forward accepts leader " .. lv)
			eq(sentBulk, i, "HRD sent for leader " .. lv)
			w:advance(CDR.HEARD_GAP + 1)
		end
		CDR.apps[key(ANITA)] = { version = "2.6.2", role = "L" }
		eq(CDR.Forward("Ask Er", "sum please", "lead"), false, "Forward refuses old leader 2.6.2")
		T.clean(w)
	end

	-- Drive.Service.TurnsByShards: peers on 2.9.10, 2.10.0, 3.0.0, 2.9.10-rc1 stay eligible; 2.9.0 disables
	do
		local w = T.newWorld()
		local a = T.driver(w, ANITA, {
			spot = "Orgrimmar",
			version = "2.9.10",
			saved = { Wuber = { chars = { [key(ANITA)] = { crew = { { name = BOB, role = "lock", app = true } }, captain = "", wizard = true } } } },
		})
		T.driver(w, BOB, { spot = "Orgrimmar", version = "2.9.10" })
		w:group({ ANITA, BOB })
		T.settle(w)
		local DR = a.W.Drive
		DR.opts().takeTurns = true
		for _, pv in ipairs({ "2.9.10", "2.10.0", "3.0.0", "2.9.10-rc1" }) do
			DR.peers[key(BOB)] = { version = pv, role = "L", shards = 5 }
			eq(DR.TurnsByShards(), true, "TurnsByShards true for peer " .. pv)
		end
		DR.peers[key(BOB)] = { version = "2.9.0", role = "L", shards = 5 }
		eq(DR.TurnsByShards(), false, "TurnsByShards false for peer 2.9.0")
		T.clean(w)
	end

	-- Drive.Team: HI version mismatch hint treats 2.9.10-dev and 2.9.10 as the same version, flags 2.9.9 vs 2.9.10
	do
		local w = T.newWorld()
		local d = T.driver(w, TESTCHAR, { version = "2.9.10-dev" })
		T.rider(w, BOB)
		T.settle(w)
		w:group({ TESTCHAR, BOB })
		w:advance(1)
		local DR = d.W.Drive
		DR.on = true
		DR.versionHint = nil
		DR.char().crew = { { name = BOB, role = "lock" } }
		local mark = #d.chatLines
		DR.OnTeamAddon(DR.TPREFIX, "HI~1~2.9.10~5~0~0~0~L~WARLOCK~Orgrimmar~1454", "PARTY", BOB)
		local hits = 0
		for i = mark + 1, #d.chatLines do
			if tostring(d.chatLines[i]):find("update the older one", 1, true) then hits = hits + 1 end
		end
		eq(hits, 0, "Team HI: 2.9.10 vs 2.9.10-dev prints no mismatch warning")
		DR.peers[key(BOB)] = nil
		DR.OnTeamAddon(DR.TPREFIX, "HI~1~2.9.9~5~0~0~0~L~WARLOCK~Orgrimmar~1454", "PARTY", BOB)
		for i = mark + 1, #d.chatLines do
			if tostring(d.chatLines[i]):find("update the older one", 1, true) then hits = hits + 1 end
		end
		eq(hits, 1, "Team HI: 2.9.9 vs 2.9.10-dev prints mismatch warning once")
		T.clean(w)
	end
end)

test("version two-digit: Drive.Kitchen, Net.Flights, UI.Bug.NetReport, WuberLab.Versions, and WuberLabBar.Bar", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { netOnly = true, version = "2.9.10" })
	T.settle(w)
	local W = d.W

	-- Drive.Kitchen.RiderVersionOk
	for _, c in ipairs({
		{ "2.9.10", "2.9.9", true },
		{ "2.10.0", "2.9.12", true },
		{ "3.0.0", "2.99.99", true },
		{ "2.9.10-rc1", "2.9.9", true },
		{ "2.9.9", "2.9.10", false },
	}) do
		eq(W.Drive.RiderVersionOk(c[1], c[2]), c[3], "Kitchen.RiderVersionOk(" .. c[1] .. ", " .. c[2] .. ")")
	end

	-- Net.Flights.flyCapable
	local flyCap = W.Mod("Net.Community").CX.flyCapable
	for _, c in ipairs({
		{ "2.9.10", true },
		{ "2.10.0", true },
		{ "3.0.0", true },
		{ "2.99.99", true },
		{ "2.9.100", true },
		{ "2.2.0", false },
	}) do
		W.drivers["bob stone"] = { ver = c[1] }
		eq(flyCap("bob stone"), c[2], "Flights.flyCapable(" .. c[1] .. ")")
	end
	W.drivers["bob stone"] = nil

	-- UI.Bug.NetReport tie-break sort orders equal-count versions numerically descending before unknown
	W.net.seen = {
		p1 = "2.9.9",
		p2 = "2.9.10",
		p3 = "2.10.0",
		p4 = "2.99.99",
		p5 = "3.0.0",
		p6 = "unknown",
	}
	local report = W.UI.Bug.NetReport()
	ok(report and report:find("driver versions: 3.0.0x1 2.99.99x1 2.10.0x1 2.9.10x1 2.9.9x1", 1, true),
		"Bug.NetReport orders equal-count versions numerically descending: " .. tostring(report))
	T.clean(w)

	-- lab/WuberLab/Versions.lua
	local lv = { On = function() end }
	local vChunk = assert(loadfile(H.root .. "/lab/WuberLab/Versions.lua"))
	vChunk("WuberLab", lv)
	for _, v in ipairs({ "2.9.10", "2.10.0", "3.0.0", "2.99.99", "2.9.10-rc1" }) do
		local role, got = lv.Versions.Read("D~1~Ratchet~1413~500~500~5000~~open~1~0~~" .. v)
		local expect = v:gsub("%-.*$", "")
		eq(role, "driver", "Lab Versions role for " .. v)
		eq(got, expect, "Lab Versions parsed " .. v)
	end

	-- lab/WuberLabBar/Bar.lua versionMatches (extracted directly from file)
	local f = assert(io.open(H.root .. "/lab/WuberLabBar/Bar.lua", "r"))
	local barSrc = f:read("*a")
	f:close()
	local fnSrc = barSrc:match("(local function versionMatches%(have, want%).-\nend)")
	ok(fnSrc ~= nil, "Bar.lua defines versionMatches")
	local versionMatches = assert(loadstring(fnSrc .. "\nreturn versionMatches"))()
	for _, c in ipairs({
		{ "2.9.1", "2.9.1", true },
		{ "2.9.1-dev", "2.9.1", true },
		{ "2.9.10", "2.9.1", false },
		{ "2.9.10", "2.9", true },
		{ "2.10.0", "2.1", false },
		{ "2.99.99", "2.99.99", true },
		{ "3.0.0", "2.99.99", false },
	}) do
		eq(versionMatches(c[1], c[2]), c[3], "Bar.versionMatches(" .. c[1] .. ", " .. c[2] .. ")")
	end
end)
