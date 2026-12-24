-- Guard tests for Core.Registry, Core.Runtime, and Net.GroupFinder (issue #263).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, list = T.test, T.eq, T.ok, T.list

-- the player's own click: Search/Delist made inside a hardware click
local function clicked(c, fn)
	c.world.hardware = c
	local a, b = fn()
	c.world.hardware = nil
	return a, b
end

---------------------------------------------------------------------------
-- Core.Registry
---------------------------------------------------------------------------

-- guards Wuber/Core/Registry.lua:66 (drop statement: W.CheckModules sorts problems alphabetically)
test("mutation b12 core registry: CheckModules returns problems in sorted order", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Module("Z.First", { "Z.Missing" })
	W.Module("A.Second", { "A.Missing" })
	local problems = W.CheckModules()
	eq(list(problems), "A.Second needs A.Missing, which is not loaded; Z.First needs Z.Missing, which is not loaded",
		"problems are sorted alphabetically")
	W.lastError = nil
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Net.GroupFinder
---------------------------------------------------------------------------

local gfOn = dofile(T.dir .. "/lib/group_finder_on.lua")

local function gfWorld(on)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	gfOn(d.W)
	gfOn(r.W)
	T.settle(w)
	T.goOnline(d)
	if on then r.W.db.groupFinder = true end
	return w, d, r
end

-- guards Wuber/Net/GroupFinder.lua:106 (cmp <->>=: negative category cache lasts 5s)
-- guards Wuber/Net/GroupFinder.lua:109 (catNoneUntil = now() + 5)
test("mutation b12 core gf: SearchCategory caches a nil category for 5 seconds then re-queries", function()
	local w, _, r = gfWorld(true)
	local GF = r.W.GroupFinder
	local availCalls = 0
	w.lfg.available = {}
	local origAvail = r.env.C_LFGList.GetAvailableActivities
	r.env.C_LFGList.GetAvailableActivities = function()
		availCalls = availCalls + 1
		return origAvail()
	end
	eq(GF.SearchCategory(), nil, "first call finds no category")
	eq(availCalls, 1, "queried once")
	w:advance(2)
	eq(GF.SearchCategory(), nil, "second call within 5s uses negative cache")
	eq(availCalls, 1, "did not re-query within 5s")
	w:advance(4)
	w.lfg.available = { 1001 }
	eq(GF.SearchCategory(), 10, "after 5s it re-queries and finds category")
	eq(availCalls, 2, "re-queried after 5s")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:131 (resolveCategory iterates past an activity with no category)
-- guards Wuber/Net/GroupFinder.lua:132 (local cat = categoryOf(api, acts[i]))
test("mutation b12 core gf: SearchCategory skips an activity with no category and uses the next one", function()
	local w, _, r = gfWorld(true)
	local GF = r.W.GroupFinder
	w.lfg.available = { 9999, 1001 }
	local origInfo = r.env.C_LFGList.GetActivityInfoTable
	r.env.C_LFGList.GetActivityInfoTable = function(id)
		if id == 9999 then return nil end
		return origInfo(id)
	end
	eq(GF.SearchCategory(), 10, "uses second activity's category")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:145 (swap or->and: Search returns false, nolfg when C_LFGList is missing)
test("mutation b12 core gf: Search returns nolfg when C_LFGList is unavailable", function()
	local w, _, r = gfWorld(true)
	local orig = r.env.C_LFGList
	r.env.C_LFGList = false
	local a, b = clicked(r, function() return r.W.GroupFinder.Search() end)
	r.env.C_LFGList = orig
	eq(a, false)
	eq(b, "nolfg")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:155 (swap and->or: old search timeout does not cancel a newer search)
-- guards Wuber/Net/GroupFinder.lua:172 (return -> nil: Pending is true while searching and false after)
-- guards Wuber/Net/GroupFinder.lua:30833/151 (pendingToken increments per search)
test("mutation b12 core gf: an earlier search timeout does not clear a newer pending search", function()
	local w, _, r = gfWorld(true)
	local GF = r.W.GroupFinder
	w.lfg.silent = true
	eq(GF.Pending(), false, "not pending initially")
	eq(clicked(r, function() return GF.Search() end), true, "first search starts")
	eq(GF.Pending(), true, "pending during first search")
	w:advance(10)
	-- first search completes before 15s, then a second search starts at t+10
	r:fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq(GF.Pending(), false, "not pending after results")
	eq(clicked(r, function() return GF.Search() end), true, "second search starts")
	eq(GF.Pending(), true, "pending during second search")
	-- at t+16, the first search's 15s timer fires; second search is only 6s old so it must stay pending
	w:advance(6)
	eq(GF.Pending(), true, "second search stays pending past first search's 15s timer")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:161 (local ok = pcall(api.Search, cat))
-- guards Wuber/Net/GroupFinder.lua:163 (pending = false when api.Search errors)
-- guards Wuber/Net/GroupFinder.lua:164 (return false, nolfg when api.Search errors)
test("mutation b12 core gf: Search resets pending and returns nolfg if C_LFGList.Search errors", function()
	local w, _, r = gfWorld(true)
	local GF = r.W.GroupFinder
	r.env.C_LFGList.Search = function() error("lfg boom") end
	local a, b = clicked(r, function() return GF.Search() end)
	eq(a, false)
	eq(b, "nolfg")
	eq(GF.Pending(), false, "pending is cleared after Search error")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:183 (cmp ==->~=: zoneOf picks leader's zone over member 1)
-- guards Wuber/Net/GroupFinder.lua:184 (cmp ==->~=: zoneOf falls back to member 1's zone if leader absent)
test("mutation b12 core gf: ListedZone uses leader's own zone among members and falls back to member 1", function()
	local w, d, r = gfWorld(true)
	local GF = r.W.GroupFinder
	d:lfgPost("Wuber summons to Ashenvale", 1001, "Ashenvale")
	local origInfo = r.env.C_LFGList.GetSearchResultInfo
	r.env.C_LFGList.GetSearchResultInfo = function(id)
		local info = origInfo(id)
		if info then info.numMembers = 2 end
		return info
	end
	r.env.C_LFGList.GetSearchResultPlayerInfo = function(_, idx)
		if idx == 1 then return { name = "Member One", areaName = "Elwynn Forest" } end
		if idx == 2 then return { name = T.ANITA, areaName = "Duskwood" } end
	end
	clicked(r, function() return GF.Search() end)
	w:advance(1.5)
	eq(GF.ListedZone(r.W.Key(T.ANITA)), "Duskwood", "leader's own zone wins over member 1")

	-- now leader is not among members: falls back to member 1's zone
	r.env.C_LFGList.GetSearchResultPlayerInfo = function(_, idx)
		if idx == 1 then return { name = "Member One", areaName = "Westfall" } end
		if idx == 2 then return { name = "Member Two", areaName = "Redridge Mountains" } end
	end
	clicked(r, function() return GF.Search() end)
	w:advance(1.5)
	eq(GF.ListedZone(r.W.Key(T.ANITA)), "Westfall", "falls back to member 1's zone")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:206 (cmp ==->~=: own listing is ignored in search results)
test("mutation b12 core gf: rider's own listing in search results is ignored", function()
	local w, _, r = gfWorld(true)
	local GF = r.W.GroupFinder
	r:lfgPost("Wuber summons to Orgrimmar", 1001, "Orgrimmar")
	clicked(r, function() return GF.Search() end)
	w:advance(1.5)
	eq(GF.ExtraCount(), 0, "own listing is not counted in ExtraCount")
	eq(GF.ListedZone(r.W.myKey), nil, "own listing is not in ListedZone")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:243 (cmp ==->~=: SETTINGS groupFinder drops cached category)
test("mutation b12 core gf: changing groupFinder setting drops the cached search category", function()
	local w, _, r = gfWorld(true)
	local GF = r.W.GroupFinder
	w.lfg.available = { 1001 }
	eq(GF.SearchCategory(), 10, "caches category 10")
	w.lfg.available = { 2001 }
	local origInfo = r.env.C_LFGList.GetActivityInfoTable
	r.env.C_LFGList.GetActivityInfoTable = function(id)
		if id == 2001 then return { categoryID = 99 } end
		return origInfo(id)
	end
	eq(GF.SearchCategory(), 10, "still cached before SETTINGS")
	r.W.Fire("SETTINGS", "otherSetting")
	eq(GF.SearchCategory(), 10, "unrelated setting does not drop cache")
	r.W.Fire("SETTINGS", "groupFinder")
	eq(GF.SearchCategory(), 99, "groupFinder setting drops cache")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:260 (swap or->and: ExtraCount expires after 10 minutes)
test("mutation b12 core gf: ExtraCount expires after 10 minutes", function()
	local w, _, r = gfWorld(true)
	local bob = T.rider(w, T.BOB)
	T.settle(w)
	bob:lfgPost("Wuber summons to Duskwood", 1001, "Duskwood")
	clicked(r, function() return r.W.GroupFinder.Search() end)
	w:advance(1.5)
	eq(r.W.GroupFinder.ExtraCount(), 1, "counted right after search")
	w:advance(601)
	eq(r.W.GroupFinder.ExtraCount(), 0, "expired after 600s")
	T.clean(w)
end)

-- guards Wuber/Net/GroupFinder.lua:288 (swap and->or: StillListed checks W.Char().drive when Drive.IsOpen is absent)
test("mutation b12 core gf: StillListed uses W.Char().drive when W.Drive.IsOpen is unavailable", function()
	local w, d, _ = gfWorld(true)
	d.W.db.groupFinder = true
	local GF = d.W.GroupFinder
	d:lfgPost("Wuber summons to Ashenvale", 1001, "Ashenvale")
	local origDrive = d.W.Drive
	d.W.Drive = nil
	d.W.Char().drive = true
	eq(GF.StillListed(), false, "online via Char().drive: StillListed is false")
	d.W.Char().drive = false
	eq(GF.StillListed(), true, "offline via Char().drive: StillListed is true")
	d.W.Drive = origDrive
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Core.Runtime
---------------------------------------------------------------------------

-- guards Wuber/Core/Runtime.lua:39 (swap and->or: remember coalesces identical consecutive errors)
-- guards Wuber/Core/Runtime.lua:44 (remember caps W.errorLog at 10)
test("mutation b12 core runtime: errorLog coalesces repeated errors and caps at 10 entries", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.errorLog = {}
	W.Error("modA", "err1")
	w:advance(2)
	W.Error("modA", "err1")
	eq(#W.errorLog, 1, "consecutive identical error coalesced")
	eq(W.errorLog[1].n, 2, "repeat count incremented")
	for i = 2, 12 do
		W.Error("modA", "err" .. i)
	end
	eq(#W.errorLog, 10, "errorLog capped at 10")
	eq(W.errorLog[1].text, "err3", "oldest entries evicted")
	eq(W.errorLog[10].text, "err12", "newest entry kept")
	W.lastError = nil
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:63 (return -> nil: W.Safe returns ok and results)
test("mutation b12 core runtime: W.Safe returns ok and values on success, false on error", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local ok1, a, b = W.Safe("test", function(x, y) return x + 1, y .. "!" end, 4, "hi")
	eq(ok1, true)
	eq(a, 5)
	eq(b, "hi!")
	local ok2 = W.Safe("test", function() error("boom") end)
	eq(ok2, false)
	ok(W.lastError and W.lastError:find("boom", 1, true), "error recorded")
	W.lastError = nil
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:71 (cmp ==->~=: W.Debug records timestamp when GetTime is a function)
-- guards Wuber/Core/Runtime.lua:72 (W.Debug caps W.debugLog at 40)
test("mutation b12 core runtime: W.Debug records entries with GetTime and caps debugLog at 40", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.debugLog = {}
	w:advance(3)
	local expectedAt = r.env.GetTime()
	for i = 1, 45 do
		W.Debug("k", "msg" .. i)
	end
	eq(#W.debugLog, 40, "debugLog capped at 40")
	eq(W.debugLog[1].text, "msg6", "oldest debug entries dropped")
	eq(W.debugLog[40].at, expectedAt, "timestamp recorded from GetTime")
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:97 (if cond negated: W.Every routes through W.Perf.Run when Perf is on)
test("mutation b12 core runtime: W.Every repeats until cancelled, catches errors, and uses Perf.Run when on", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local origPerf = W.Perf
	local perfTags = {}
	W.Perf = { on = true, Run = function(tag, fn) perfTags[tag] = true; return pcall(fn) end }
	local count = 0
	local ticker = W.Every(1, function()
		count = count + 1
		if count == 2 then error("tick boom") end
	end)
	w:advance(2.5)
	W.Perf = origPerf
	eq(count, 2, "ticker ran twice")
	ok(perfTags["ticker:1"], "Perf.Run used when enabled")
	ok(W.lastError and W.lastError:find("tick boom", 1, true), "ticker error caught")
	ticker:Cancel()
	w:advance(2)
	eq(count, 2, "cancelled ticker stops")
	W.lastError = nil
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:159 (swap and->or: W.Fire coalesces consecutive same-name events)
-- guards Wuber/Core/Runtime.lua:162 (remember logs new event names up to 20)
test("mutation b12 core runtime: W.Fire coalesces consecutive events and caps eventLog at 20", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.eventLog = {}
	W.Fire("EVT_A")
	W.Fire("EVT_A")
	eq(#W.eventLog, 1, "consecutive same event coalesced")
	eq(W.eventLog[1].n, 2, "event count incremented")
	for i = 1, 25 do
		W.Fire("EVT_" .. i)
	end
	eq(#W.eventLog, 20, "eventLog capped at 20")
	eq(W.eventLog[20].name, "EVT_25", "latest event kept")
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:177 (swap and->or: W.Sep reads Constants separator)
-- guards Wuber/Core/Runtime.lua:179 (cmp ==->~=: W.Sep uses non-empty string separator)
-- guards Wuber/Core/Runtime.lua:180 (return -> nil: W.Sep falls back to space)
test("mutation b12 core runtime: W.Sep uses Constants separator when non-empty else space", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	local orig = r.env.Constants
	r.env.Constants = nil
	eq(W.Sep(), " ", "falls back to space without Constants")
	r.env.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "-" } }
	eq(W.Sep(), "-", "uses configured separator")
	r.env.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "" } }
	eq(W.Sep(), " ", "empty string falls back to space")
	r.env.Constants = orig
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:186 (cmp ==->~=: ownRealm uses GetNormalizedRealmName)
-- guards Wuber/Core/Runtime.lua:187 (swap and->or: ownRealm falls back to GetRealmName)
-- guards Wuber/Core/Runtime.lua:196 (swap or->and: IsRealmTail false for empty/nil)
-- guards Wuber/Core/Runtime.lua:199 (cmp ==->~=: IsRealmTail matches own realm)
-- guards Wuber/Core/Runtime.lua:200 (cmp ~=->==: IsRealmTail matches digits or camwow)
test("mutation b12 core runtime: IsRealmTail detects own realm, digits, and camwow, and rejects surnames", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	eq(W.IsRealmTail(nil), false)
	eq(W.IsRealmTail(""), false)
	eq(W.IsRealmTail("Smith"), false, "plain surname is not a realm")
	eq(W.IsRealmTail("Realm7"), true, "digits indicate realm")
	eq(W.IsRealmTail("CAMWOWEU"), true, "camwow prefix indicates realm")
	local origNorm, origRealm = r.env.GetNormalizedRealmName, r.env.GetRealmName
	r.env.GetNormalizedRealmName = function() return "Test Realm" end
	eq(W.IsRealmTail("Test-Realm"), true, "matches normalized realm")
	r.env.GetNormalizedRealmName = nil
	r.env.GetRealmName = function() return "Fallback Realm" end
	eq(W.IsRealmTail("Fallback Realm"), true, "falls back to GetRealmName")
	r.env.GetNormalizedRealmName, r.env.GetRealmName = origNorm, origRealm
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:209 (SplitName strips realm from First Surname-Realm)
-- guards Wuber/Core/Runtime.lua:213 (SplitName splits hyphenated name without spaces)
-- guards Wuber/Core/Runtime.lua:215 (swap and->or: SplitName joins first and last)
-- guards Wuber/Core/Runtime.lua:230 (return -> nil: W.Key returns normalized key)
-- guards Wuber/Core/Runtime.lua:236 (swap or->and: W.Tell formats whisper target)
test("mutation b12 core runtime: SplitName, Key, and Tell normalize player names", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	eq(W.SplitName("Ana Smith-SomeRealm"), "Ana Smith")
	eq(W.SplitName("Dan-CAMWOWEU4Realm7PvE"), "Dan")
	eq(W.SplitName("Ana-Smith"), "Ana Smith")
	eq(W.SplitName("Jean-Luc-Picard"), "Jean-Luc Picard")
	eq(W.Key("Ana-Smith"), "ana smith")
	eq(W.Key("  Ana Smith  "), "ana smith")
	eq(W.Key("---"), nil)
	eq(W.Tell("  Ana Smith  "), "Ana-Smith")
	eq(W.Tell(nil), "")
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:241 (cmp ~=->==: W.Short returns ? for non-string)
-- guards Wuber/Core/Runtime.lua:243 (return -> nil: W.Short returns first word)
-- guards Wuber/Core/Runtime.lua:249 (cmp ~=->==: W.UnitName returns nil for nil unit)
-- guards Wuber/Core/Runtime.lua:254 (cmp ==->~=: W.UnitName filters Unknown)
-- guards Wuber/Core/Runtime.lua:256 (return -> nil: W.UnitName returns single-part name)
test("mutation b12 core runtime: W.Short and W.UnitName handle edge cases", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	eq(W.Short(123), "?")
	eq(W.Short("Ana Smith"), "Ana")
	eq(W.Short("Solo"), "Solo")
	eq(W.UnitName(nil), nil)
	local orig = r.env.UnitName
	r.env.UnitName = function() return "Unknown" end
	eq(W.UnitName("target"), nil, "Unknown unit returns nil")
	r.env.UnitName = function() return "Solo" end
	eq(W.UnitName("target"), "Solo", "single name returned")
	r.env.UnitName = function() return "Ana", "Smith" end
	eq(W.UnitName("target"), "Ana Smith", "two-part name joined")
	r.env.UnitName = orig
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:268 (W.Int number branch)
-- guards Wuber/Core/Runtime.lua:269 (cmp ~=->==: W.Int rejects NaN, negative, >999999999, fractional)
-- guards Wuber/Core/Runtime.lua:270 (return -> nil: W.Int returns valid number)
-- guards Wuber/Core/Runtime.lua:272 (cmp ~=->==: W.Int rejects >9-digit or non-digit string)
-- guards Wuber/Core/Runtime.lua:273 (return -> nil: W.Int parses valid digit string)
test("mutation b12 core runtime: W.Int validates numbers and digit strings", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	eq(W.Int(42), 42)
	eq(W.Int(0), 0)
	eq(W.Int(0 / 0), nil, "NaN rejected")
	eq(W.Int(-1), nil, "negative rejected")
	eq(W.Int(1.5), nil, "fractional rejected")
	eq(W.Int(1000000000), nil, "> 999999999 rejected")
	eq(W.Int("123456789"), 123456789)
	eq(W.Int("1234567890"), nil, "> 9 digits rejected")
	eq(W.Int("1e5"), nil, "scientific notation rejected")
	eq(W.Int("0x10"), nil, "hex rejected")
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:281 (return -> nil: W.Split preserves empty fields)
-- guards Wuber/Core/Runtime.lua:287 (cmp <=->>: W.Money returns free for <= 0)
-- guards Wuber/Core/Runtime.lua:293-295 (W.Money formats g, s, c)
-- guards Wuber/Core/Runtime.lua:308,314-316 (W.MoneyIcons formats icons and 0)
test("mutation b12 core runtime: W.Split, W.Money, and W.MoneyIcons format values", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	eq(#W.Split(nil), 0)
	eq(list(W.Split("a~b~~c")), "a; b; ; c")
	eq(W.Money(0), "free")
	eq(W.Money(-50), "free")
	eq(W.Money(52505), "5g 25s 5c")
	ok(W.MoneyIcons(0):find("^0|T.*UI%-GoldIcon"), "0 money icons")
	local mi = W.MoneyIcons(10203)
	ok(mi:find("1|T.*UI%-GoldIcon") and mi:find("2|T.*UI%-SilverIcon") and mi:find("3|T.*UI%-CopperIcon"),
		"all three coin icons")
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:321,323,326,327,329,334,337,338 (W.ParseMoney)
test("mutation b12 core runtime: W.ParseMoney parses bare gold, g/s/c, and rejects invalid inputs", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	eq(W.ParseMoney(123), nil)
	eq(W.ParseMoney("   "), nil)
	eq(W.ParseMoney("2.5"), 25000)
	eq(W.ParseMoney("100000"), nil, "bare > 99999 rejected")
	eq(W.ParseMoney("1g 25s 5c"), 12505)
	eq(W.ParseMoney("5g foo"), nil, "junk text rejected")
	eq(W.ParseMoney("100000g"), nil, "total > 999999999 rejected")
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:361 (cmp <->>=: W.Ago < 45 is just now)
-- guards Wuber/Core/Runtime.lua:363 (cmp <->>=: W.Ago < 60m is min ago)
-- guards Wuber/Core/Runtime.lua:364 (return -> nil: W.Ago >= 60m is h ago)
test("mutation b12 core runtime: W.Ago formats seconds, minutes, and hours", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	eq(W.Ago(10), "just now")
	eq(W.Ago(120), "2 min ago")
	eq(W.Ago(7200), "2 h ago")
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:376 (swap and->or: W.Sound respects W.db.sound)
-- guards Wuber/Core/Runtime.lua:377 (swap or->and: W.Sound maps named sounds)
-- guards Wuber/Core/Runtime.lua:378 (drop statement: W.Sound calls PlaySound)
test("mutation b12 core runtime: W.Sound plays mapped sound only when enabled", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	local played = {}
	local origPlay = r.env.PlaySound
	r.env.PlaySound = function(id) played[#played + 1] = id end
	W.db.sound = false
	W.Sound("open")
	eq(#played, 0, "silent when sound disabled")
	W.db.sound = true
	W.Sound("open")
	W.Sound(12345)
	eq(played[1], W.SOUND.open, "mapped sound id")
	eq(played[2], 12345, "raw numeric id")
	r.env.PlaySound = origPlay
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:390-391 (W.InGroup fallback to GetNumGroupMembers)
-- guards Wuber/Core/Runtime.lua:397,405 (W.AfterCombat queues in combat and clears on PLAYER_REGEN_ENABLED)
-- guards Wuber/Core/Runtime.lua:410,412 (W.InInstance)
test("mutation b12 core runtime: InGroup, AfterCombat, and InInstance work across states", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	local origIsInGroup, origMembers = r.env.IsInGroup, r.env.GetNumGroupMembers
	r.env.IsInGroup = false
	r.env.GetNumGroupMembers = function() return 0 end
	eq(W.InGroup(), false)
	r.env.GetNumGroupMembers = function() return 3 end
	eq(W.InGroup(), true)
	r.env.IsInGroup, r.env.GetNumGroupMembers = origIsInGroup, origMembers

	local ran = 0
	W.AfterCombat(function() ran = ran + 1 end)
	eq(ran, 1, "runs immediately out of combat")
	local origCombat = r.env.InCombatLockdown
	r.env.InCombatLockdown = function() return true end
	W.AfterCombat(function() ran = ran + 1 end)
	eq(ran, 1, "queued during combat")
	r.env.InCombatLockdown = function() return false end
	r:fire("PLAYER_REGEN_ENABLED")
	eq(ran, 2, "runs on PLAYER_REGEN_ENABLED")
	r:fire("PLAYER_REGEN_ENABLED")
	eq(ran, 2, "queue cleared after running")
	r.env.InCombatLockdown = origCombat

	local origInst = r.env.IsInInstance
	r.env.IsInInstance = function() return true end
	eq(W.InInstance(), true)
	r.env.IsInInstance = false
	eq(W.InInstance(), false)
	r.env.IsInInstance = origInst
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:434,436,437 (W.Build returns build when GetBuildInfo exists, ? when missing)
test("mutation b12 core runtime: W.Build returns build when GetBuildInfo exists and ? when missing", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	ok(W.Build() ~= "?", "returns build when GetBuildInfo exists")
	local orig = r.env.GetBuildInfo
	r.env.GetBuildInfo = false
	eq(W.Build(), "?")
	r.env.GetBuildInfo = orig
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:525,530 (W.Crumb coalesces and caps at 5)
-- guards Wuber/Core/Runtime.lua:538-547 (W.blockedAt uses recent crumb when stack has no Wuber frame, caps at 5)
test("mutation b12 core runtime: W.Crumb and W.blockedAt coalesce, guess from crumb, and cap at 5", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.crumbs = {}
	W.blockedAt = {}
	local origStack = r.env.debugstack
	r.env.debugstack = function() return "Wuber/UI/Fake.lua:42" end
	W.Crumb("tagA")
	W.Crumb("tagA")
	eq(#W.crumbs, 1, "consecutive identical crumbs coalesced")
	eq(W.crumbs[1].n, 2)
	for i = 1, 6 do W.Crumb("tag" .. i) end
	eq(#W.crumbs, 5, "crumbs capped at 5")

	-- now debugstack has no Wuber frame: noteBlocked guesses from latest crumb
	r.env.debugstack = function() return "Blizzard_UI/Main.lua:10" end
	r:fire("ADDON_ACTION_BLOCKED", "Wuber", "InviteUnit()")
	eq(#W.blockedAt, 1)
	eq(W.blockedAt[1].where, "UI/Fake.lua:42")
	eq(W.blockedAt[1].guess, true)
	r:fire("ADDON_ACTION_BLOCKED", "Wuber", "InviteUnit()")
	eq(#W.blockedAt, 1, "identical blockedAt entry coalesced")
	eq(W.blockedAt[1].n, 2)
	for i = 1, 6 do
		r:fire("ADDON_ACTION_BLOCKED", "Wuber", "Func" .. i .. "()")
	end
	eq(#W.blockedAt, 5, "blockedAt capped at 5")
	r.env.debugstack = origStack
	T.clean(w)
end)

-- guards Wuber/Core/Runtime.lua:559 (cmp ~=->==: onBlocked ignores other addons)
-- guards Wuber/Core/Runtime.lua:568 (CAP_OF maps AcceptGroup to quiet accept)
-- guards Wuber/Core/Runtime.lua:575 (swap and->or: quiet cap does not print)
test("mutation b12 core runtime: onBlocked ignores other addons and keeps quiet caps out of chat", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r:fire("ADDON_ACTION_BLOCKED", "OtherAddon", "InviteUnit()")
	eq(r.W.blocked["InviteUnit()"], nil, "other addon ignored")
	eq(r:said("InviteUnit"), false)
	r:fire("ADDON_ACTION_BLOCKED", "Wuber", "AcceptGroup()")
	eq(r.W.blocked["AcceptGroup()"], true, "AcceptGroup recorded")
	eq(r:said("AcceptGroup"), false, "quiet cap not printed")
	r:fire("ADDON_ACTION_BLOCKED", "Wuber", "InviteUnit()")
	ok(r:said("the game blocked InviteUnit%(%)"), "non-quiet cap printed")
	T.clean(w)
end)

