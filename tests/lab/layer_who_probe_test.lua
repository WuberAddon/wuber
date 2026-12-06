-- Tests for lab/WuberLab/GameFacts6.lua (the Game facts "Layer check" and "Who probe" buttons):
--   1. nothing is made at load; the two rows are in the Game facts panel (before "Show the answers") and in G.IDS
--   2. Layer check: UnitPhaseReason per group member (number, nil, error) with time and zone, unit tokens only, no names
--   3. Who probe: three presses, filter in the text then as a table then two calls in one click; one timer call after step 1,
--      never retried; rows counted from GetNumWhoResults; a blocked call is logged; nothing is sent to any player
-- guard: GameFacts6.lua is a new file, so on the base commit this file skips ("file not found").
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/GameFacts6.lua") then
	test("lab layer who: GameFacts6.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local NAMES = { "Anita Lift", "Farra Lock" }

local function setup()
	local w = newWorld({})
	local saved = { WHO_LIST_UPDATE = H.KNOWN_EVENTS.WHO_LIST_UPDATE, UNIT_PHASE = H.KNOWN_EVENTS.UNIT_PHASE }
	H.KNOWN_EVENTS.WHO_LIST_UPDATE, H.KNOWN_EVENTS.UNIT_PHASE = true, true
	local a = w:addClient(NAMES[1], { spot = "Orgrimmar", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" } })
	local b = w:addClient(NAMES[2], { spot = "Orgrimmar", class = "WARLOCK", money = 100000, addons = { "Wuber" } })
	settle(w)
	return w, a, b, function()
		H.KNOWN_EVENTS.WHO_LIST_UPDATE, H.KNOWN_EVENTS.UNIT_PHASE = saved.WHO_LIST_UPDATE, saved.UNIT_PHASE
		clean(w)
	end
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

local function hasName(s)
	s = tostring(s)
	return s:find("Anita", 1, true) or s:find("Farra", 1, true)
end

-- a fake /who: rows from the query (a class filter in the text or the table, a level range), one WHO_LIST_UPDATE after 0.5 s
local function fakeWho(w, c)
	local F = { calls = {} }
	local rows = {}
	for i = 1, 70 do rows[i] = { fullName = "Some Body" .. i, fullGuildName = "Guild", level = i % 60 + 1,
		filename = i % 3 == 0 and "WARLOCK" or "MAGE", area = i % 2 == 0 and "Orgrimmar" or "Durotar" } end
	F.list = {}
	c.env.C_FriendList = {
		SendWho = function(q, origin, filter)
			F.calls[#F.calls + 1] = { q = q, origin = origin, filter = filter, t = w.time, n = select("#", q, origin, filter) }
			local lo, hi = tostring(q):match("(%d+)%-(%d+)")
			lo, hi = tonumber(lo) or 1, tonumber(hi) or 60
			local wantLock = tostring(q):find("Warlock", 1, true) or (type(filter) == "table" and filter.classIDs)
			local list = {}
			for _, r in ipairs(rows) do
				if r.level >= lo and r.level <= hi and (not wantLock or r.filename == "WARLOCK") then list[#list + 1] = r end
			end
			w:after(0.5, function() F.list = list; c:fire("WHO_LIST_UPDATE") end, c, "fake who")
		end,
		GetNumWhoResults = function() return math.min(#F.list, 50), #F.list end,
		GetWhoInfo = function(i) return F.list[i] end,
		GetWhoToUi = function() return false end,
	}
	return F
end

test("lab layer who: nothing at load; two panel rows before Show the answers; PHASE and WHO in G.IDS", function()
	local w, a, _, done = setup()
	local G = a.ns.WuberLab.GameFacts
	ok(type(G.LayerWho) == "table" and G.LayerWho.wired == false, "no event wired at load")
	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["Layer check"] and names["Who probe"], "both buttons in the panel")
	ok(names["Who probe"] < names["Show the answers"] and names["Layer check"] < names["Who probe"], "before Show the answers")
	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.PHASE, "moment") eq(ids.WHO, "moment")
	done()
end)

test("lab layer who: Layer check reads UnitPhaseReason per member with time and zone, never a name", function()
	local w, a, _, done = setup()
	local G = a.ns.WuberLab.GameFacts
	eq(G.PhasePress(), false, "not in a group: nothing read")
	w:group(NAMES)
	settle(w)
	local value = 1
	a.env.Enum = a.env.Enum or {}
	a.env.Enum.PhaseReason = { Phasing = 0, Sharding = 1, WarMode = 2, ChromieTime = 3 }
	a.env.UnitPhaseReason = function(u) if u == "party1" then return value end return nil end
	local rec = G.PhasePress()
	ok(type(rec) == "table", "a reading")
	eq(#rec.members, 1, "one other member")
	eq(rec.members[1].unit, "party1")
	eq(rec.members[1].reason, 1) eq(rec.members[1].reasonName, "Sharding")
	ok(rec.members[1].zone ~= nil or rec.members[1].map ~= nil, "the member's zone or map is read")
	ok(type(rec.at) == "string", "the clock time")
	value = nil
	w:advance(16)
	local list = facts(a, "PHASE")
	ok(#list >= 3, "the press, the not-in-group line and a timer reading: " .. #list)
	eq(list[#list].a.members[1].reason, "nil", "nil is written as nil")
	a.env.UnitPhaseReason = function() error("boom") end
	w:advance(15)
	list = facts(a, "PHASE")
	ok(tostring(list[#list].a.members[1].reason):find("^error: "), "an error is caught and written")
	for _, e in ipairs(list) do ok(not hasName(e.line), "no name in " .. e.line) end
	w:advance(300)
	eq(G.LayerWho.phase, nil, "the watch ends by itself")
	local n = #facts(a, "PHASE")
	w:advance(60)
	eq(#facts(a, "PHASE"), n, "no reading after the end")
	done()
end)

test("lab layer who: Who probe runs text, table and two-in-one-click; one timer call, no retry; sends nothing", function()
	local w, a, _, done = setup()
	local G = a.ns.WuberLab.GameFacts
	local F = fakeWho(w, a)
	local sent0, wh0 = a.sent or 0, #(w.whispers or {})
	eq(G.WhoPress(), 1)
	eq(#F.calls, 1) ok(F.calls[1].q:find('c%-"Warlock" 55%-60'), "class and level in the text: " .. F.calls[1].q)
	eq(G.WhoPress(), false, "a press while listening does nothing")
	w:advance(5)
	local list = facts(a, "WHO")
	eq(#list, 1)
	local c1 = list[1].a
	eq(c1.origin, "click") eq(c1.updates, 1) eq(c1.classes.WARLOCK, c1.shown) eq(c1.classes.MAGE, nil)
	eq(c1.popped, false, "the Who window stayed shut")
	w:advance(2)
	eq(#F.calls, 2, "the timer call, once")
	w:advance(5)
	list = facts(a, "WHO")
	eq(list[#list].a.origin, "timer")
	w:advance(30)
	eq(#F.calls, 2, "never retried")
	eq(G.WhoPress(), 2)
	eq(F.calls[3].q, "55-60") ok(type(F.calls[3].filter) == "table" and F.calls[3].filter.classIDs[1] == 9, "class as a table")
	eq(F.calls[3].n, 3, "three arguments")
	w:advance(5)
	eq(G.WhoPress(), 3)
	eq(#F.calls, 5, "two calls in one click") eq(F.calls[4].q, "58-60") eq(F.calls[5].q, "1-10")
	w:advance(5)
	list = facts(a, "WHO")
	ok(list[#list].line:find("ACCEPTED", 1, true), "the fake takes both calls, so the verdict is accepted: " .. list[#list].line)
	for _, e in ipairs(list) do
		ok(not hasName(e.line) and not e.line:find("Some Body", 1, true) and not e.line:find("Guild", 1, true), "no name or guild in " .. e.line)
	end
	eq(a.sent or 0, sent0, "no addon message") eq(#(w.whispers or {}), wh0, "no whisper")
	done()
end)

test("lab layer who: a blocked SendWho from the timer is logged, and a missing call is said", function()
	local w, a, _, done = setup()
	local G = a.ns.WuberLab.GameFacts
	local F = fakeWho(w, a)
	local real = a.env.C_FriendList.SendWho
	G.WhoPress()
	w:advance(5)
	a.env.C_FriendList.SendWho = function(...)
		a:fire("ADDON_ACTION_BLOCKED", "WuberLab", "SendWho()")
		error("ADDON_ACTION_BLOCKED: WuberLab tried to call the protected function 'SendWho()'")
	end
	w:advance(6)
	local list = facts(a, "WHO")
	local c = list[#list].a
	eq(c.origin, "timer")
	ok(tostring(c.result):find("^error: "), "the error is written")
	ok(list[#list].line:find('ADDON_ACTION_BLOCKED "WuberLab SendWho()"', 1, true), "the blocked event is written: " .. list[#list].line)
	a.env.C_FriendList.SendWho = real
	a.env.C_FriendList = nil
	w:advance(10)
	G.WhoPress()
	w:advance(5)
	list = facts(a, "WHO")
	eq(list[#list].a.result, "no such call")
	eq(#F.calls, 1)
	done()
end)
