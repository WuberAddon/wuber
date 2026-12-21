-- Tests of Drive summon raid marker (1..8). Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local DAN, EVA, FAY = "Dan Miller", "Eva West", "Fay Reed"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

local function press(c)
	local b = c.env.WuberDriveButton
	ok(b and H.visible(b), c.player.name .. ": the big button")
	return c:clickOn(b)
end

local function attachMarkerStubs(c, opts)
	opts = opts or {}
	local state = { marks = {}, calls = {}, secretUnits = {}, canMark = {}, throwOnSet = false, throwOnGet = false, throwOnCan = false }
	local secretToken = { __secret = true }
	state.secretToken = secretToken
	c.env.issecretvalue = function(v) -- stub: simulate Blizzard secret-value predicate for secret marker tests
		return v == secretToken
	end
	c.env.GetRaidTargetIndex = function(unit) -- stub: fake game has no raid target API; store per-unit markers in memory
		if state.throwOnGet then error("boom GetRaidTargetIndex") end
		if state.secretUnits[unit] then return secretToken end
		return state.marks[unit]
	end
	c.env.SetRaidTarget = function(unit, idx) -- stub: fake game has no raid target API; record calls and update unit markers
		state.calls[#state.calls + 1] = { unit = unit, idx = idx }
		if state.throwOnSet then error("boom SetRaidTarget") end
		if idx == 0 then
			state.marks[unit] = nil
		else
			state.marks[unit] = idx
		end
		return true
	end
	if opts.withCanBeRaidTarget then
		c.env.CanBeRaidTarget = function(unit) -- stub: fake game has no CanBeRaidTarget API; control markability per unit
			if state.throwOnCan then error("boom CanBeRaidTarget") end
			if state.canMark[unit] == false then return false end
			return true
		end
	end
	return state
end

local function setupSellParty()
	local w = H.NewWorld({ restricted = true })
	local names = { ANA, BEA, CAL }
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(ANA, names, ANA) } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(BEA, names, ANA) } })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(CAL, names, ANA) } })
	w:group(names)
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	local ms = attachMarkerStubs(ana)
	return w, ana, bea, cal, ms
end

local function setupSellRaid(memberCount, botSpot)
	local w = H.NewWorld({ restricted = true })
	local names = { ANA, BEA, CAL }
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(ANA, names, ANA) } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(BEA, names, ANA) } })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(CAL, names, ANA) } })
	local members = { ANA, BEA, CAL }
	for i = 1, (memberCount or 3) do
		local n = "Guard G" .. i
		w:addBot(n, { spot = botSpot or SPOT, class = "WARRIOR" })
		members[#members + 1] = n
	end
	w:group(members)
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	local ms = attachMarkerStubs(ana)
	return w, ana, bea, cal, ms
end

local function setLeader(c, name)
	if c.player.group then c.player.group.leader = name end
end

local function fireCastStart(c, riderName, guid)
	c.W.Drive.castIntent = { name = riderName, at = c.W.Now() }
	c:fire("UNIT_SPELLCAST_START", "player", guid or "cast-1", c.W.Drive.RITUAL_ID)
end

local function startRealCast(c, w, riderName)
	local DR = c.W.Drive
	w:addBot(riderName)
	w:botWhisper(riderName, c, "summon pls")
	w:advance(3.5)
	press(c)
	w:advance(1)
	return DR.units[key(riderName)]
end

test("drive.marker: setting is OFF by default and never calls SetRaidTarget", function()
	local w, ana, _, _, ms = setupSellParty()
	local DR = ana.W.Drive
	eq(DR.Opt("summonMarker"), false, "default OFF")
	eq(DR.OPT_LATE.summonMarker, false, "OPT_LATE default OFF")
	eq(DR.CleanOpt("summonMarker", "yes"), false, "non-boolean cleans to false")
	eq(DR.CleanOpt("summonMarker", true), true, "boolean true accepted")
	startRealCast(ana, w, DAN)
	eq(#ms.calls, 0, "never calls SetRaidTarget when OFF")
	eq(DR.SummonMarkerOf(DAN), nil, "no tracked marker when OFF")
	T.clean(w)
end)

test("drive.marker: PARTY marks riders 1 then 2, avoids 7/8 while 1..6 free, uses 7/8 only last", function()
	local w, ana, _, _, ms = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	-- Non-leader in a party can still mark!
	setLeader(ana, BEA)
	w:advance(0.5)
	local uDan = startRealCast(ana, w, DAN)
	ok(uDan ~= nil, "Dan joined party")
	eq(ms.marks[uDan], 1, "first rider gets Star (1)")
	eq(DR.SummonMarkerOf(DAN), 1, "tracked index is 1")
	-- Finish Dan's cast so Ana can cast on Eva
	DR.CastFinish(true)
	w:advance(0.5)
	-- Pre-mark party members with 2..6 so only 7 and 8 remain; Eva must get 7
	ms.marks["raid1"] = 2
	ms.marks["raid2"] = 3
	ms.marks["raid3"] = 4
	ms.marks["raid4"] = 5
	ms.marks["raid5"] = 6
	w:addBot(EVA)
	w:botWhisper(EVA, ana, "summon pls")
	w:advance(3.5)
	local uEva = DR.units[key(EVA)]
	ok(uEva ~= nil, "Eva joined party")
	fireCastStart(ana, EVA, "cast-eva")
	eq(ms.marks[uEva], 7, "uses Cross (7) only when 1..6 are taken")
	DR.CastFinish(true)
	w:advance(0.5)
	-- Clear 2..6, leave 7 and 8 occupied -> Fay must get 2 (avoids 7/8)
	ms.marks["raid1"], ms.marks["raid2"], ms.marks["raid3"], ms.marks["raid4"], ms.marks["raid5"] = nil, nil, nil, nil, nil
	ms.marks["raid6"] = 7
	ms.marks["raid7"] = 8
	DR.units[key(FAY)] = "raid8"
	fireCastStart(ana, FAY, "cast-fay")
	eq(ms.marks["raid8"], 2, "picks 2 (prefers 1..6 over 7/8)")
	DR.CastFinish(true)
	-- Now occupy 1..7 -> next rider gets 8 (Skull)
	DR.units[key("Gil Stone")] = "raid9"
	ms.marks["raid1"] = 1
	ms.marks["raid2"] = 2
	ms.marks["raid3"] = 3
	ms.marks["raid4"] = 4
	ms.marks["raid5"] = 5
	ms.marks["raid6"] = 6
	ms.marks["raid7"] = 7
	fireCastStart(ana, "Gil Stone", "cast-gil")
	eq(ms.marks["raid9"], 8, "uses Skull (8) when 1..7 are all taken")
	T.clean(w)
end)

test("drive.marker: RAID requires leader or assistant (or UnitIsRaidOfficer fallback); member skips", function()
	local w, ana, bea, _, ms = setupSellRaid(3)
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local uDan = DR.units[key(DAN)]
	ok(uDan ~= nil, "Dan joined raid")
	-- 1) Leader can mark
	setLeader(ana, ANA)
	w:setAssist(ANA, false)
	w:advance(0.5)
	fireCastStart(ana, DAN, "cast-lead")
	eq(ms.marks[uDan], 1, "raid leader marks rider")
	DR.CastFinish(true)
	DR.Remove(DR.customers[key(DAN)], "done")
	eq(ms.marks[uDan], nil, "cleared on remove")
	-- 2) Plain raid member (neither leader nor assistant) skips quietly
	setLeader(ana, BEA)
	w:setAssist(ANA, false)
	w:advance(0.5)
	ms.calls = {}
	fireCastStart(ana, DAN, "cast-mem")
	eq(#ms.calls, 0, "raid member without lead/assist skips quietly")
	DR.CastFinish(false)
	-- 3) Raid assistant can mark
	w:setAssist(ANA, true)
	w:advance(0.5)
	fireCastStart(ana, DAN, "cast-asst")
	eq(ms.marks[uDan], 1, "raid assistant marks rider")
	DR.CastFinish(true)
	DR.customers[key(DAN)] = nil
	DR.units[key(DAN)] = uDan
	ms.marks[uDan] = nil
	-- Reset tracked state by firing DRIVE_REMOVED
	ana.W.Fire("DRIVE_REMOVED", { key = key(DAN), name = DAN }, "done")
	-- 4) Fallback UnitIsRaidOfficer when UnitIsGroupAssistant is nil
	local origAsst = ana.env.UnitIsGroupAssistant
	local origOff = ana.env.UnitIsRaidOfficer
	ana.env.UnitIsGroupAssistant = nil
	ana.env.UnitIsRaidOfficer = function(u) return u == "player" end -- stub: simulate UnitIsRaidOfficer-only client
	w:setAssist(ANA, false)
	fireCastStart(ana, DAN, "cast-off")
	eq(ms.marks[uDan], 1, "UnitIsRaidOfficer fallback allows marking")
	ana.env.UnitIsGroupAssistant = origAsst
	ana.env.UnitIsRaidOfficer = origOff
	T.clean(w)
end)

test("drive.marker: never replaces existing/secret marker, never reuses taken, never clears group marker", function()
	local w, ana, _, _, ms = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	ms = attachMarkerStubs(ana, { withCanBeRaidTarget = true })
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local uDan = DR.units[key(DAN)]
	-- Existing group marker on Dan: never replaced, never cleared on remove
	ms.marks[uDan] = 5
	fireCastStart(ana, DAN, "cast-existing")
	eq(#ms.calls, 0, "does not overwrite existing group marker")
	eq(ms.marks[uDan], 5, "group marker preserved")
	DR.CastFinish(true)
	DR.Remove(DR.customers[key(DAN)], "done")
	eq(ms.marks[uDan], 5, "does not clear group marker on remove")
	-- Secret marker return on Dan: treated as already marked, never overwritten or cleared
	ms.marks[uDan] = nil
	ms.secretUnits[uDan] = true
	ms.calls = {}
	fireCastStart(ana, DAN, "cast-secret")
	eq(#ms.calls, 0, "secret GetRaidTargetIndex treated as already marked")
	DR.CastFinish(false)
	ms.secretUnits[uDan] = nil
	-- CanBeRaidTarget returns false -> skips quietly
	ms.canMark[uDan] = false
	ms.calls = {}
	fireCastStart(ana, DAN, "cast-cant")
	eq(#ms.calls, 0, "CanBeRaidTarget false skips quietly")
	DR.CastFinish(false)
	ms.canMark[uDan] = nil
	-- Marker in use on player ("player") is never reused
	ms.marks["player"] = 1
	ms.marks["party1"] = 2
	DR.units[key(EVA)] = "party4"
	fireCastStart(ana, EVA, "cast-eva")
	eq(ms.marks["party4"], 3, "skips markers used on player and party1")
	-- Retry on same rider keeps its own Wuber marker without another SetRaidTarget call
	DR.CastFinish(false)
	local beforeRetry = #ms.calls
	fireCastStart(ana, EVA, "cast-eva-retry")
	eq(#ms.calls, beforeRetry, "retry keeps Wuber's own marker without re-calling SetRaidTarget")
	DR.CastFinish(false)
	-- If group changes Eva's marker from 3 to 6, Wuber MUST NOT clear 6 on remove
	ms.marks["party4"] = 6
	ms.calls = {}
	ana.W.Fire("DRIVE_REMOVED", { key = key(EVA), name = EVA }, "done")
	eq(#ms.calls, 0, "never calls SetRaidTarget(0) after group changed marker")
	eq(ms.marks["party4"], 6, "group's replacement marker untouched")
	-- If Wuber owns a marker and GetRaidTargetIndex later turns secret, Wuber MUST NOT clear it
	DR.units[key(FAY)] = "raid10"
	fireCastStart(ana, FAY, "cast-fay")
	eq(ms.marks["raid10"], 3, "Fay marked 3 (first free after Eva forgotten)")
	DR.CastFinish(false)
	ms.secretUnits["raid10"] = true
	ms.calls = {}
	ana.W.Fire("DRIVE_REMOVED", { key = key(FAY), name = FAY }, "done")
	eq(#ms.calls, 0, "never clears when GetRaidTargetIndex turns secret")
	eq(ms.marks["raid10"], 3, "marker left untouched when secret")
	T.clean(w)
end)

test("drive.marker: keeps after arrival; clears on ride end, rider leave, and driver stop/pause", function()
	local w, ana, _, _, ms = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	-- 1) Keep after arrival (CastFinish(true) and DRIVE_STATE "arrived")
	local uDan = startRealCast(ana, w, DAN)
	eq(ms.marks[uDan], 1, "Dan marked 1")
	DR.CastFinish(true)
	w:advance(0.5)
	local idx, done = DR.SummonMarkerOf(DAN)
	eq(idx, 1, "kept after CastFinish(true)")
	eq(done, true, "marked done after CastFinish(true)")
	eq(ms.marks[uDan], 1, "SetRaidTarget(0) NOT called on arrival")
	DR.SetState(DR.customers[key(DAN)], "arrived")
	w:advance(0.5)
	eq(ms.marks[uDan], 1, "kept while state is arrived")
	-- Clear when ride ends (DR.Remove)
	DR.Remove(DR.customers[key(DAN)], "done")
	eq(ms.marks[uDan], nil, "cleared on DR.Remove")
	eq(DR.SummonMarkerOf(DAN), nil, "untracked after DR.Remove")
	-- 2) Clear when rider leaves group (GROUP_ROSTER_UPDATE)
	w:addBot(EVA)
	w:botWhisper(EVA, ana, "summon pls")
	w:advance(3.5)
	local uEva = DR.units[key(EVA)]
	fireCastStart(ana, EVA, "cast-eva")
	eq(ms.marks[uEva], 1, "Eva marked 1")
	DR.CastFinish(true)
	-- Eva genuinely leaves the group -> GROUP_ROSTER_UPDATE refreshes DR.units and untracks Eva
	w:leave(EVA)
	w:advance(0.2)
	eq(DR.SummonMarkerOf(EVA), nil, "untracked when rider leaves group")
	-- Verify stale unit token was NOT cleared by SetRaidTarget
	eq(ms.marks[uEva], 1, "never calls SetRaidTarget on recycled unit token after rider leaves")
	ms.marks[uEva] = nil -- real client drops the departed player's marker when a new member takes that unit slot
	-- 3) Clear when driver stops driving (SetOpen(false))
	w:addBot(FAY)
	w:botWhisper(FAY, ana, "summon pls")
	w:advance(3.5)
	local uFay = DR.units[key(FAY)]
	fireCastStart(ana, FAY, "cast-fay")
	eq(ms.marks[uFay], 1, "Fay marked 1")
	DR.CastFinish(true)
	DR.SetOpen(false)
	eq(ms.marks[uFay], nil, "cleared when driver stops driving (SetOpen(false))")
	eq(DR.SummonMarkerOf(FAY), nil, "untracked after SetOpen(false)")
	-- 4) Clear when driver pauses (SetPaused(true))
	DR.SetOpen(true)
	w:advance(0.5)
	fireCastStart(ana, FAY, "cast-fay-2")
	eq(ms.marks[uFay], 1, "Fay marked 1 again")
	DR.CastFinish(true)
	DR.SetPaused(true)
	eq(ms.marks[uFay], nil, "cleared when driver pauses (SetPaused(true))")
	-- 5) Clear when DR.Active() becomes false
	DR.SetPaused(false)
	w:advance(0.5)
	fireCastStart(ana, FAY, "cast-fay-3")
	eq(ms.marks[uFay], 1, "Fay marked 1 a third time")
	local origActive = DR.Active
	DR.Active = function() return false end -- stub: simulate driver engine locked/inactive
	ana.W.Fire("DRIVE")
	eq(ms.marks[uFay], nil, "cleared when DR.Active() is false")
	DR.Active = origActive
	T.clean(w)
end)

test("drive.marker: when all 8 markers are in use, reuses oldest finished Wuber marker", function()
	local w, ana, _, _, ms = setupSellRaid(12, "Orgrimmar")
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	setLeader(ana, ANA)
	w:advance(0.5)
	-- Group already occupies 7 and 8 (on Guard G1 and Guard G2)
	local uG1, uG2 = DR.units[key("Guard G1")], DR.units[key("Guard G2")]
	ms.marks[uG1] = 7
	ms.marks[uG2] = 8
	-- Wuber marks 6 real raid members (Guard G3..G8) with indices 1..6
	local uR = {}
	for i = 1, 6 do
		local name = "Guard G" .. (i + 2)
		local unit = DR.units[key(name)]
		uR[i] = unit
		fireCastStart(ana, name, "cast-r" .. i)
		eq(ms.marks[unit], i, name .. " gets marker " .. i)
		DR.CastFinish(false)
	end
	-- Finish Guard G4 (marker 2) FIRST (oldest), then Guard G3 (marker 1) SECOND; G5..G8 stay unfinished!
	w:advance(1)
	ana.W.Fire("DRIVE_STATE", { key = key("Guard G4"), name = "Guard G4", state = "arrived" })
	w:advance(2)
	ana.W.Fire("DRIVE_STATE", { key = key("Guard G3"), name = "Guard G3", state = "arrived" })
	-- Now all 8 markers are in use. Guard G9 must reuse Guard G4's marker (2), NOT G3's (1) or unfinished 3..6!
	local uG9, uG10, uG11, uG12 = DR.units[key("Guard G9")], DR.units[key("Guard G10")], DR.units[key("Guard G11")], DR.units[key("Guard G12")]
	fireCastStart(ana, "Guard G9", "cast-r7")
	eq(ms.marks[uR[2]], nil, "oldest finished rider (G4) cleared")
	eq(ms.marks[uG9], 2, "G9 reuses oldest finished marker (2)")
	eq(DR.SummonMarkerOf("Guard G4"), nil, "G4 untracked after reuse")
	eq(DR.SummonMarkerOf("Guard G9"), 2, "G9 tracked with 2")
	-- Next rider Guard G10 must reuse Guard G3's marker (1)
	DR.CastFinish(false)
	fireCastStart(ana, "Guard G10", "cast-r8")
	eq(ms.marks[uR[1]], nil, "next oldest finished rider (G3) cleared")
	eq(ms.marks[uG10], 1, "G10 reuses marker 1")
	-- Now NO finished Wuber markers remain; Guard G11 must skip quietly
	DR.CastFinish(false)
	ms.calls = {}
	fireCastStart(ana, "Guard G11", "cast-r9")
	eq(#ms.calls, 0, "skips quietly when all 8 markers in use and none finished")
	eq(ms.marks[uG11], nil, "G11 left unmarked")
	-- Edge case: if oldest finished marker was changed by group and moved onto someone else, skip it
	DR.CastFinish(true)
	-- Mark G9 done (earlier) and G10 done (later); hijack G9's marker 2 onto G11 and put 6 on G9
	ana.W.Fire("DRIVE_STATE", { key = key("Guard G9"), name = "Guard G9", state = "arrived" })
	w:advance(1)
	ana.W.Fire("DRIVE_STATE", { key = key("Guard G10"), name = "Guard G10", state = "arrived" })
	ms.marks[uG9] = 6
	ms.marks[uG11] = 2
	ms.calls = {}
	fireCastStart(ana, "Guard G12", "cast-r10")
	eq(ms.marks[uG9], 6, "did not clear group-changed marker on G9")
	eq(ms.marks[uG11], 2, "did not steal marker 2 now on G11")
	eq(ms.marks[uG12], 1, "moved on to next oldest finished marker (G10's 1)")
	T.clean(w)
end)

test("drive.marker: never marks in combat, BG, arena, dungeon, raid instance, scenario, or instance group", function()
	local w, ana, _, _, ms = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local uDan = DR.units[key(DAN)]
	-- Combat
	ana.player.combat = true
	fireCastStart(ana, DAN, "cast-combat")
	eq(#ms.calls, 0, "never marks in combat")
	DR.CastFinish(false)
	ana.player.combat = false
	-- BG, dungeon, raid instance, arena
	for _, kind in ipairs({ "pvp", "party", "raid", "arena" }) do
		ana.player.instance = kind
		fireCastStart(ana, DAN, "cast-" .. kind)
		eq(#ms.calls, 0, "never marks in instance type: " .. kind)
		DR.CastFinish(false)
	end
	ana.player.instance = nil
	-- Scenario (inInst == false, instType == "scenario")
	local origInst = ana.env.IsInInstance
	ana.env.IsInInstance = function() return false, "scenario" end -- stub: simulate scenario instance
	fireCastStart(ana, DAN, "cast-scen")
	eq(#ms.calls, 0, "never marks in scenario")
	DR.CastFinish(false)
	ana.env.IsInInstance = origInst
	-- Instance group (LE_PARTY_CATEGORY_INSTANCE = 2)
	local origGroup = ana.env.IsInGroup
	ana.env.LE_PARTY_CATEGORY_INSTANCE = 2
	ana.env.IsInGroup = function(cat) return cat == 2 or origGroup() end -- stub: simulate instance group
	fireCastStart(ana, DAN, "cast-ig")
	eq(#ms.calls, 0, "never marks in instance group")
	DR.CastFinish(false)
	ana.env.IsInGroup = origGroup
	ana.env.LE_PARTY_CATEGORY_INSTANCE = nil
	-- Open world works, then clearing is deferred in combat and runs on PLAYER_REGEN_ENABLED
	fireCastStart(ana, DAN, "cast-ow")
	eq(ms.marks[uDan], 1, "marks in open world")
	DR.CastFinish(true)
	ana.player.combat = true
	DR.SetOpen(false)
	eq(ms.marks[uDan], 1, "does not clear during combat")
	ana.player.combat = false
	ana:fire("PLAYER_REGEN_ENABLED")
	eq(ms.marks[uDan], nil, "clears after combat ends")
	T.clean(w)
end)

test("drive.marker: SetRaidTarget/GetRaidTargetIndex errors never break summon cast, target, or big button", function()
	local w, ana, _, _, ms = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	ms.throwOnSet = true
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local b = ana.env.WuberDriveButton
	ok(b and H.visible(b), "big button visible")
	local clicked = press(ana)
	ok(clicked ~= false, "big button click still succeeds")
	w:advance(0.5)
	ok(DR.cast ~= nil, "DR.cast still created despite SetRaidTarget error")
	eq(key(DR.cast.name or ""), key(DAN), "DR.cast targets Dan")
	eq(DR.SummonMarkerOf(DAN), nil, "failed SetRaidTarget is not tracked")
	eq(#w.errors, 0, "zero uncaught Lua errors on SetRaidTarget throw")
	DR.CastFinish(false)
	-- Also test throwing GetRaidTargetIndex
	ms.throwOnSet = false
	ms.throwOnGet = true
	ms.calls = {}
	fireCastStart(ana, DAN, "cast-geterr")
	ok(DR.cast ~= nil, "DR.cast created despite GetRaidTargetIndex error")
	eq(#ms.calls, 0, "does not call SetRaidTarget when GetRaidTargetIndex throws")
	eq(#w.errors, 0, "zero uncaught Lua errors on GetRaidTargetIndex throw")
	T.clean(w)
end)

test("drive.marker: DR.SameRider yield does not mark rider", function()
	local w, ana, bea, _, ms = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonMarker", true)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local c = DR.customers[key(DAN)]
	ok(c ~= nil, "customer Dan exists")
	local origDo = DR.Do
	DR.Do = function(kind, ...) -- stub: simulate DR.SameRider yielding DR.cast during CAST
		if kind == "CAST" then DR.cast = nil return end
		return origDo(kind, ...)
	end
	fireCastStart(ana, DAN, "cast-yield")
	eq(DR.cast, nil, "DR.cast yielded")
	eq(#ms.calls, 0, "never marks when DR.SameRider yields")
	eq(DR.SummonMarkerOf(DAN), nil, "no tracked marker after yield")
	DR.Do = origDo
	T.clean(w)
end)

test("drive.marker: raid mode marks raider on start, keeps on CastFinish, clears when raid row removed", function()
	local w = H.NewWorld({})
	local LEA, DRU = "Lea Dorn", "Dru Oak"
	w:addBot(LEA, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK" })
	local names = { LEA, DRU, CAL }
	for i = 1, 5 do
		local n = "Raider R" .. i
		w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	setLeader(cal, CAL)
	w:setAssist(DRU, true)
	T.settle(w)
	ok(dru.W.Drive.SetMode("raid"))
	ok(dru.W.Drive.RaidPick(CAL, true))
	w:advance(1)
	cal.W.Drive.AnswerOffer(DRU, true)
	w:advance(3)
	ok(dru.W.Drive.SetOpen(true), "Start raid summons")
	w:advance(2)
	local ms = attachMarkerStubs(cal)
	cal.W.Drive.SetOpt("summonMarker", true)
	ok(dru.W.Drive.RaidAdd("Raider R1"), "R1 queued")
	w:advance(3)
	local uR1 = cal.W.Drive.units[key("Raider R1")]
	ok(uR1 ~= nil, "R1 unit known")
	press(cal)
	w:advance(0.5)
	eq(ms.marks[uR1], 1, "raid mode marks R1 with 1")
	cal.W.Drive.CastFinish(true)
	w:advance(0.5)
	eq(ms.marks[uR1], 1, "raid mode keeps marker after CastFinish(true)")
	ok(dru.W.Drive.RaidDrop("Raider R1", "done"), "remove R1 raid row")
	w:advance(1)
	eq(ms.marks[uR1], nil, "raid mode clears marker when raid row is removed")
	T.clean(w)
end)

test("drive.marker: Settings UI row exists, defaults OFF, toggles, searches, and persists across /reload", function()
	local w = H.NewWorld({ restricted = true })
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK" })
	w:advance(1)
	ana.W.UI.Toggle(true)
	ana.W.UI.OpenSettings("drive")
	w:advance(0.5)
	local st = ana.W.UI.settings
	local ctl = st and st.controls and st.controls["drive.summonMarker"]
	ok(ctl ~= nil, "drive.summonMarker toggle exists in Settings > Driving")
	eq(ctl.get(), false, "toggle starts OFF")
	ctl.put(true)
	eq(ana.W.Drive.Opt("summonMarker"), true, "toggle turns summonMarker ON")
	ctl.put(false)
	eq(ana.W.Drive.Opt("summonMarker"), false, "toggle turns summonMarker OFF")
	ana.W.Drive.SetOpt("summonMarker", true)
	eq(ctl.on, true, "SetOpt(true) syncs switch ON")
	ana.W.Drive.SetOpt("summonMarker", false)
	eq(ctl.on, false, "SetOpt(false) syncs switch OFF")
	local Find = ana.W.Mod("UI.Settings.Find")
	local hits = Find and Find.match("skull") or {}
	local found = false
	for _, m in ipairs(hits) do
		if m.label == "Mark the player being summoned" then
			found = true
			break
		end
	end
	ok(found, "Settings search for 'skull' finds 'Mark the player being summoned'")
	ana.W.Drive.SetOpt("summonMarker", true)
	w:reload(ana)
	w:advance(1)
	eq(ana.W.Drive.Opt("summonMarker"), true, "summonMarker persists ON across /reload")
	ana.W.Drive.SetOpt("summonMarker", false)
	w:reload(ana)
	w:advance(1)
	eq(ana.W.Drive.Opt("summonMarker"), false, "summonMarker persists OFF across /reload")
	eq(#w.errors, 0, "zero Lua errors across UI, search, and /reload")
	T.clean(w)
end)

test("drive.marker: adversarial deferred clear on DRIVE_REMOVED in combat, GROUP_LEFT, paid state, and CanMarkSummon", function()
	local w, ana, _, _, ms = setupSellParty()
	local DR = ana.W.Drive
	-- 1) DR.CanMarkSummon(false) vs DR.CanMarkSummon(true)
	eq(DR.CanMarkSummon(false), false, "CanMarkSummon(false) is false when toggle is OFF")
	eq(DR.CanMarkSummon(true), true, "CanMarkSummon(true) is true in open-world party out of combat")
	DR.SetOpt("summonMarker", true)
	eq(DR.CanMarkSummon(false), true, "CanMarkSummon(false) is true when toggle is ON")
	-- 2) DRIVE_REMOVED during combat defers clear and clears on PLAYER_REGEN_ENABLED while driver stays open
	local uDan = startRealCast(ana, w, DAN)
	eq(ms.marks[uDan], 1, "Dan marked 1")
	DR.CastFinish(true)
	ana.player.combat = true
	eq(DR.CanMarkSummon(false), false, "CanMarkSummon false in combat")
	DR.Remove(DR.customers[key(DAN)], "paid")
	eq(ms.marks[uDan], 1, "DRIVE_REMOVED during combat does not call SetRaidTarget(0)")
	ana.player.combat = false
	ana:fire("PLAYER_REGEN_ENABLED")
	eq(ms.marks[uDan], nil, "deferred DRIVE_REMOVED clears marker immediately on PLAYER_REGEN_ENABLED")
	eq(DR.SummonMarkerOf(DAN), nil, "Dan untracked after deferred clear")
	-- 3) DRIVE_STATE 'paid' marks tracked marker done (eligible for reuse)
	w:addBot(EVA)
	w:botWhisper(EVA, ana, "summon pls")
	w:advance(3.5)
	local uEva = DR.units[key(EVA)]
	fireCastStart(ana, EVA, "cast-eva-paid")
	eq(ms.marks[uEva], 1, "Eva marked 1")
	DR.CastFinish(false) -- failed cast does not set done
	local idxEva, doneEva = DR.SummonMarkerOf(EVA)
	eq(idxEva, 1, "Eva tracked as 1")
	eq(doneEva, false, "not done after failed cast")
	ana.W.Fire("DRIVE_STATE", { key = key(EVA), name = EVA, state = "paid" })
	local _, donePaid = DR.SummonMarkerOf(EVA)
	eq(donePaid, true, "DRIVE_STATE 'paid' marks tracked marker done")
	-- 4) GROUP_LEFT clears tracked state without calling SetRaidTarget on departed units
	local callsBeforeLeave = #ms.calls
	w:leave(ANA)
	ana:fire("GROUP_LEFT")
	w:advance(0.2)
	eq(DR.SummonMarkerOf(EVA), nil, "GROUP_LEFT drops tracked markers")
	eq(#ms.calls, callsBeforeLeave, "GROUP_LEFT never calls SetRaidTarget after leaving group")
	eq(#w.errors, 0, "zero Lua errors in adversarial lifecycle test")
	T.clean(w)
end)
