-- Module: Drive.Cast
-- Purpose: Big-button helpers and state, stations, raid assignment, the ritual watcher (spellcast
--   events, DR.CastWatch).
-- API: W.Drive, DR.Button, DR.RITUAL_ID, DR.MACRO_MAX, B.state, DR.ButtonStation, DR.calls,
--   DR.RaidAssign, DR.cast, DR.RitualBusy, DR.NextSummon, DR.CastFinish, DR.watching, DR.CastWatch,
--   DR.CasterBusy, DR.PortalClickers, DR.PortalSpare, DR.TurnHold (two Warlocks in one crew: who is in the middle
--   of a summon, who clicks their portal, and whether this Warlock may take the next rider meanwhile; all of it only
--   while DR.TakesNext, "Take the next rider while one is on the way", is on), DR.PortalWhy (why this Warlock clicks all
--   the same: an id, a name, the crew clickers counted here; the words are DR.PortalWhyLine, Drive.Plan),
--   DR.SummonLook, DR.SummonSeen (2.4: the game's own word on a group member's summon,
--   C_IncomingSummon; looked at once a second from DR.CastWatch, never from painting),
--   DR.SummonUnderWay (2.9.13: a rider another Warlock of the group is seen to summon, in the crew or not, is not offered
--   until they land; every sign and how long it holds: UNDER_WAY),
--   DR.SummonTrouble (#394: why a cast now would fail, for the button's words),
--   DR.SummonPending, DR.SummonHeld (2.4, the double-summon guard: DR.NextSummon never gives a rider
--   the game says has a summon waiting; the button's PreClick looks once more first),
--   DR.SummonCalloutLine, DR.MarkSummonCallout (optional party/raid callout on summon start, 20 s per rider, off in instances),
--   DR.SummonMarkerOf, DR.CanMarkSummon (optional raid marker 1..8 on summon start; off by default, never replaces group markers)
-- Internals: CALL_AGAIN, CALLOUT_COOLDOWN, COLORS, HEIGHT, MARKER_ORDER, SAY, VERB, WIDTH, btnDB, call, calloutAt, calls, due, isLeader, mode,
--   money, myStation, now, opts, raidTold, ritualName, settled, short, sorted, state, str1, units,
--   watching, heldHelpers, holdStart, holdStop (2.3.0: a group member without Wuber who holds my
--   portal 2 s or more is named in HELP field 2, once per summon), SUMMON, seen, summonRead,
--   summonLook (2.4), UNDER_WAY, ways, wayGood, wayOf, wayAim, wayStart, wayPortal, wayBroken, channels, wayLook,
--   wayClosed, wayAnswer (2.9.13), shardCount, shardProof (2.4: a Soul Shard still there a second into my channel
--   and gone when it ends proves the summon went out, where no helper was heard), over (a crew caster's
--   channel this window saw end), ritualsHere, needsClick
-- Uses: (none)
-- Later: (none)
-- Events: listens On UNIT_SPELLCAST_SENT, On UNIT_SPELLCAST_START, On UNIT_SPELLCAST_CHANNEL_START, On
--   UNIT_SPELLCAST_SUCCEEDED, On UNIT_SPELLCAST_CHANNEL_STOP, On UNIT_SPELLCAST_FAILED, On
--   UNIT_SPELLCAST_INTERRUPTED, On BAG_UPDATE_DELAYED, On GROUP_ROSTER_UPDATE, On GROUP_LEFT,
--   On PLAYER_REGEN_ENABLED, Listen DRIVE, Listen DRIVE_RAID, Listen DRIVE_REMOVED, Listen DRIVE_STATE,
--   Listen SETTINGS; fires DRIVE_RITUAL (2.3.0: phase "t" when this window targets a rider
--   for the summon); skinButton and skin (old line 49) moved to Drive.Button
-- Standalone: no
-- Test: tests/drive/cast_test.lua
-- From: Drive_Button.lua 1-525 (Wuber 2.2.1)
--
-- Wuber Drive: the big button (agent B). Ported from Ritual Rides 1.4.1's Button.lua.
--
-- WuberDriveButton is the only secure driver button: a real click (or the key bound to it)
-- runs what it holds, and what it holds is always the next thing due in this window:
--
--   * accept a rider's trade once the amount is right (it presses the game's own Trade
--     button: type "click"), or
--   * a macro: the whispers this window owes ("/w ..."), riders who are done leaving the
--     group ("/uninvite ..."), and the next summon ("/target [@raid4]", "/cast Ritual of
--     Summoning"). A helper who is not a Warlock never gets a cast step.
--
-- A macro holds 255 characters; what does not fit waits for the next click. The game
-- forbids changing a secure button in combat, so a fight empties it first ("Paused during
-- combat") and it catches up afterwards. One click, one action: nothing clicks for you.
--
-- The button is parented to UIParent and never anchored to WuberFrame: docked into the
-- Drive tab's slot by absolute coordinates (UI.SyncSecure's way), floating elsewhere at its
-- saved place. Docking and undocking happen only out of combat.

local _, W = ...
local Mod = W.Module("Drive.Cast", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, num, str = W.Plain, W.Num, W.Str

DR.Button = DR.Button or {}
local B = DR.Button

DR.RITUAL_ID = 698
DR.MACRO_MAX = DR.MACRO_MAX or 255

local WIDTH, HEIGHT = 340, 100 -- floating (scaled by DR.Scale()); docked it takes its slot's size

-- the accent line (bottom and right edge): go = gold, wait = amber, alert = red, off/idle = grey
local COLORS = {
	off = { 0.42, 0.40, 0.52 },
	idle = { 0.42, 0.40, 0.52 },
	go = { 0.98, 0.77, 0.24 },
	wait = { 0.98, 0.64, 0.24 },
	alert = { 1.00, 0.36, 0.48 },
}

-- (localisation) the big button's words for a whisper it holds, shown to the driver only (Drive.Plan puts the
-- rider's name after or between them): looked up by message kind, never saved, sent or compared
local VERB = W.LWords(function() return { thanks = W.L["Thank"], tip = W.L["Thank"], price = W.L["Answer"], offer = W.L["Price for"], refuse = W.L["Refuse"], pay = W.L["Remind"],
	short = W.L["Remind"], busy = W.L["Answer"], greet = W.L["Greet"], getapp = W.L["Wuber tip for"], moved = W.L["Say sorry to"], where = W.L["Ask"],
	mailpay = W.L["Tell"] } end)
local SAY = W.LWords(function() return { thanks = W.L["thanks"], tip = W.L["thanks for the tip"], price = W.L["the price"], offer = W.L["the price"], refuse = W.L["why not"],
	pay = W.L["a reminder to pay"], short = W.L["the rest is due"], busy = W.L["they're in a group"], greet = W.L["the greeting"],
	getapp = W.L["how to get Wuber"], moved = W.L["that you've moved"],
	where = W.L["a question about where to go"], mailpay = W.L["how to pay by mail"] } end)

local state = { docked = nil, sig = nil, due = false, flashing = false }
B.state = state

local function now() return W.Now() end

local function call(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b
end

local function opts()
	local o = call("opts")
	return type(o) == "table" and o or {}
end

-- W.db.drive.button (A's DR.InitDB makes it; a stand-in until then).
local spare = { scale = 1, sizeSet = false, locked = false, shown = true, keepClosed = false }
local function btnDB()
	local d = W.db and W.db.drive
	if type(d) ~= "table" then return spare end
	if type(d.button) ~= "table" then d.button = { scale = 1, sizeSet = false, locked = false, shown = true, keepClosed = false } end
	return d.button
end

local function short(name) return W.ShowName(name, "rider") end -- (2.7.1) drawn by Drive.Plan: W.ShowName ("Streaming: hide names")
local function money(c) return W.Money(c) end
local function sorted()
	local l = call("Sorted")
	return type(l) == "table" and l or {}
end
local function due(c) return tonumber(call("Due", c)) or 0 end
local function units() return type(DR.units) == "table" and DR.units or {} end
local function isLeader()
	local v = call("IsLeader")
	if v == nil then return true end
	return v == true
end

local function str1(v) return type(v) == "string" and v ~= "" and v or nil end
local function mode() return call("Mode") == "raid" and "raid" or "sell" end

---------------------------------------------------------------------------
-- Stations (2.1): with summoners in two or more places, each plans only its own riders
---------------------------------------------------------------------------

local function placeName(v)
	if type(v) == "table" then v = v.place end
	return str1(v) and v:lower() or nil
end

-- The place this window stands at when the crew has 2+ stations, else nil (no filter).
local function myStation()
	local multi = call("MultiStation")
	if multi == false then return nil end
	if multi == nil then
		local list = call("Stations")
		if type(list) ~= "table" or #list < 2 then return nil end
	end
	return placeName(call("MyStation"))
end
DR.ButtonStation = myStation

local function stationOf(c)
	if type(c) ~= "table" then return nil end
	return placeName(call("StationOf", c.name)) or placeName(c.station)
end

local function atStation(c, station)
	if not station then return true end
	local s = stationOf(c)
	return s == nil or s == station
end

---------------------------------------------------------------------------
-- Raid summons (2.1): the queue of raiders, and who takes whom
---------------------------------------------------------------------------

local CALL_AGAIN = 30 -- a summoner without Wuber is asked again after this long
local CALLOUT_COOLDOWN = 20 -- never post a summon callout twice for the same rider within 20 s
local calls = {}      -- [summoner key] = { name, at }: the runner asked them in party/raid chat
DR.calls = calls
local raidTold = {}   -- [raider key] = when the raidsum whisper went
local calloutAt = {}  -- [rider key] = when a summon callout went in party/raid chat

local function inBlockedInstance()
	if type(IsInInstance) == "function" then
		local ok, inInst, instType = pcall(IsInInstance)
		if ok then
			inInst = plain(inInst)
			instType = plain(instType)
			if inInst == true or (type(instType) == "string" and instType ~= "" and instType ~= "none") then
				return true
			end
		end
	end
	if type(IsInGroup) == "function" then
		local instCat = rawget(_G, "LE_PARTY_CATEGORY_INSTANCE")
		local cat = type(instCat) == "number" and instCat or 2
		local ok, inInstGroup = pcall(IsInGroup, cat)
		if ok and plain(inInstGroup) == true then
			if type(instCat) == "number" then return true end
			local okCheck, other = pcall(IsInGroup, -1)
			if not (okCheck and plain(other) == true) then return true end
		end
	end
	return false
end

local function calloutSlash()
	local inRaid = call("InRaid")
	if inRaid == nil and type(IsInRaid) == "function" then
		local ok, v = pcall(IsInRaid)
		inRaid = ok and plain(v) == true
	end
	if inRaid == true then return "/ra " end
	local inGroup = call("InGroup")
	if inGroup == nil and type(IsInGroup) == "function" then
		local ok, v = pcall(IsInGroup)
		inGroup = ok and plain(v) == true
	end
	if inGroup == true then return "/p " end
	return nil
end

local function sayCallout(name)
	if type(W.StreamOn) == "function" and W.StreamOn() then
		if type(DR.SaidLf) == "function" then
			return (DR.SaidLf("Summoning the next rider, please click the portal!"))
		end
		return W.L["Summoning the next rider, please click the portal!"] -- Chat line
	end
	local who = W.Short(name)
	if type(DR.SaidLf) == "function" then
		return (DR.SaidLf("Summoning %s, please click the portal!", who))
	end
	return W.Lf("Summoning %s, please click the portal!", who)
end

function DR.SummonCalloutLine(name, skipOpt, skipCooldown)
	if not skipOpt and call("Opt", "summonCallout") ~= true then return nil end
	if DR.cast ~= nil then return nil end
	if inBlockedInstance() then return nil end
	local slash = calloutSlash()
	if not slash then return nil end
	local k = str1(name) and W.Key(name) or nil
	if not k then return nil end
	if not skipCooldown then
		local prev = calloutAt[k]
		if prev and now() - prev < CALLOUT_COOLDOWN then return nil end
	end
	return slash .. sayCallout(name)
end

function DR.MarkSummonCallout(name, t)
	local k = str1(name) and W.Key(name) or nil
	if k then calloutAt[k] = t or now() end
end

---------------------------------------------------------------------------
-- Summon raid marker (optional, off by default)
---------------------------------------------------------------------------

local MARKER_ORDER = { 1, 2, 3, 4, 5, 6, 7, 8 } -- Star..Square first; Cross (7) and Skull (8) last
-- [rider key] = { index = 1..8, unit, done, doneAt, setAt, seq, inRaidQueue }
local summonMarkers = {}
local summonMarkerSeq = 0
local summonMarkerSawOpen = false

local function isSecret(v)
	if type(v) == "nil" then return false end
	if type(W.IsSecret) == "function" then
		local ok, hidden = pcall(W.IsSecret, v)
		if not ok or hidden == true then return true end
	end
	local fn = rawget(_G, "issecretvalue")
	if type(fn) ~= "function" then return false end
	local ok, is = pcall(fn, v)
	return not ok or is == true
end

local function markerInCombat()
	if type(W.InCombat) == "function" and W.InCombat() then return true end
	if type(InCombatLockdown) == "function" then
		local ok, v = pcall(InCombatLockdown)
		if not ok or plain(v) == true then return true end
	end
	return false
end

local function markerInRaid()
	local r = call("InRaid")
	if r == nil and type(IsInRaid) == "function" then
		local ok, v = pcall(IsInRaid)
		r = ok and plain(v) == true
	end
	return r == true
end

local function markerInGroup()
	if markerInRaid() then return true end
	local g = call("InGroup")
	if g == nil and type(IsInGroup) == "function" then
		local ok, v = pcall(IsInGroup)
		g = ok and plain(v) == true
	end
	return g == true
end

local function hasMarkerPermission()
	if not markerInGroup() then return false end
	if not markerInRaid() then return true end -- in PARTY: any party member may set markers
	for _, fname in ipairs({ "UnitIsGroupLeader", "UnitIsGroupAssistant", "UnitIsRaidOfficer" }) do
		local fn = rawget(_G, fname)
		if type(fn) == "function" then
			local ok, v = pcall(fn, "player")
			if ok and plain(v) == true then return true end
		end
	end
	return false
end

local function canModifyMarkers()
	if markerInCombat() then return false end
	if inBlockedInstance() then return false end
	return hasMarkerPermission()
end

local function canMarkUnit(unit)
	if type(unit) ~= "string" or unit == "" then return false end
	local fn = rawget(_G, "CanBeRaidTarget")
	if type(fn) == "function" then
		local ok, v = pcall(fn, unit)
		if not ok or plain(v) ~= true then return false end
	end
	return true
end

-- Returns (index 1..8 or nil, blocked). blocked = true means secret/error/unexpected: never overwrite or clear.
local function readRaidTarget(unit)
	local fn = rawget(_G, "GetRaidTargetIndex")
	if type(fn) ~= "function" or type(unit) ~= "string" or unit == "" then return nil, true end
	local ok, v = pcall(fn, unit)
	if not ok or isSecret(v) then return nil, true end
	if v == nil then return nil, false end
	local idx = num(v)
	if not idx then return nil, true end
	if idx == 0 then return nil, false end
	idx = math.floor(idx)
	if idx >= 1 and idx <= 8 then return idx, false end
	return nil, true
end

local function writeRaidTarget(unit, index)
	local fn = rawget(_G, "SetRaidTarget")
	if type(fn) ~= "function" or type(unit) ~= "string" or unit == "" then return false end
	local ok = pcall(fn, unit, index)
	return ok == true
end

local function groupUnitList()
	local list, seenU = { "player" }, { player = true }
	local function add(u)
		if type(u) == "string" and u ~= "" and not seenU[u] then
			seenU[u] = true
			list[#list + 1] = u
		end
	end
	for i = 1, 4 do add("party" .. i) end
	for i = 1, 40 do add("raid" .. i) end
	for _, u in pairs(units()) do add(u) end
	return list
end

local function scanUsedMarkers(skipKey)
	local used = {}
	for _, u in ipairs(groupUnitList()) do
		local idx = readRaidTarget(u)
		if idx then used[idx] = true end
	end
	for k, m in pairs(summonMarkers) do
		if k ~= skipKey and m.index then used[m.index] = true end
	end
	return used
end

local function markerIndexInUse(idx, skipKey, skipUnit)
	for _, u in ipairs(groupUnitList()) do
		if u ~= skipUnit then
			local cur = readRaidTarget(u)
			if cur == idx then return true end
		end
	end
	for k, m in pairs(summonMarkers) do
		if k ~= skipKey and m.index == idx then return true end
	end
	return false
end

local function clearSummonMarker(rk)
	local m = rk and summonMarkers[rk]
	if not m then return false end
	local unit = units()[rk]
	-- Rider left the group (or unit token gone): drop without touching recycled unit tokens.
	if type(unit) ~= "string" or unit == "" then
		summonMarkers[rk] = nil
		return false
	end
	if not canModifyMarkers() then
		m.pendingClear = true
		return false
	end
	local cur, blocked = readRaidTarget(unit)
	if blocked then return false end
	if cur ~= m.index then
		-- Already cleared or changed by the group: never clear their marker.
		summonMarkers[rk] = nil
		return false
	end
	if writeRaidTarget(unit, 0) then
		summonMarkers[rk] = nil
		return true
	end
	return false
end

local function pickReusableMarker()
	local finished = {}
	for k, m in pairs(summonMarkers) do
		if m.done and m.index then finished[#finished + 1] = { key = k, m = m } end
	end
	table.sort(finished, function(a, b)
		local da, db = a.m.doneAt or 0, b.m.doneAt or 0
		if da ~= db then return da < db end
		return (a.m.seq or 0) < (b.m.seq or 0)
	end)
	for _, entry in ipairs(finished) do
		local k, m = entry.key, entry.m
		local idx = m.index
		local oldUnit = units()[k]
		if type(oldUnit) ~= "string" or oldUnit == "" then
			summonMarkers[k] = nil
			if not markerIndexInUse(idx, k, nil) then return idx end
		else
			local cur, blocked = readRaidTarget(oldUnit)
			if not blocked then
				if cur == idx then
					if not markerIndexInUse(idx, k, oldUnit) and clearSummonMarker(k) then
						return idx
					end
				else
					summonMarkers[k] = nil
					if not markerIndexInUse(idx, k, nil) then return idx end
				end
			end
		end
	end
	return nil
end

local function markSummonStart(name)
	if call("Opt", "summonMarker") ~= true then return false end
	if not canModifyMarkers() then return false end
	local rk = str1(name) and W.Key(name) or nil
	if not rk then return false end
	local unit = units()[rk]
	if type(unit) ~= "string" or unit == "" then return false end
	if not canMarkUnit(unit) then return false end
	local cur, blocked = readRaidTarget(unit)
	if blocked then return false end
	local existing = summonMarkers[rk]
	if cur then
		if existing and existing.index == cur then
			existing.unit, existing.done, existing.doneAt, existing.setAt, existing.pendingClear = unit, false, nil, now(), nil
			existing.inRaidQueue = mode() == "raid" and type(DR.raidRows) == "table" and DR.raidRows[rk] ~= nil
			if call("IsOpen") == true then summonMarkerSawOpen = true end
			return true
		end
		if existing then summonMarkers[rk] = nil end
		return false
	end
	if existing then summonMarkers[rk] = nil end
	local used = scanUsedMarkers(nil)
	local chosen
	for _, idx in ipairs(MARKER_ORDER) do
		if not used[idx] then chosen = idx break end
	end
	if not chosen then chosen = pickReusableMarker() end
	if not chosen then return false end
	if not writeRaidTarget(unit, chosen) then return false end
	summonMarkerSeq = summonMarkerSeq + 1
	summonMarkers[rk] = {
		index = chosen,
		unit = unit,
		done = false,
		doneAt = nil,
		setAt = now(),
		seq = summonMarkerSeq,
		inRaidQueue = mode() == "raid" and type(DR.raidRows) == "table" and DR.raidRows[rk] ~= nil,
	}
	if call("IsOpen") == true then summonMarkerSawOpen = true end
	return true
end

local function markSummonDoneByKey(rk)
	local m = rk and summonMarkers[rk]
	if m and not m.done then
		m.done = true
		m.doneAt = now()
		return true
	end
	return false
end

local function markSummonDone(name)
	local rk = str1(name) and W.Key(name) or nil
	return rk and markSummonDoneByKey(rk) or false
end

local function markerDriverStopped()
	if call("Active") == false then return true end
	if call("IsPaused") == true then return true end
	if type(DR.Paused) == "function" and call("Paused") == true then return true end
	local open = call("IsOpen")
	if open == true then
		summonMarkerSawOpen = true
	elseif summonMarkerSawOpen and open == false then
		return true
	end
	return false
end

local function clearAllSummonMarkers()
	local keys = {}
	for k in pairs(summonMarkers) do keys[#keys + 1] = k end
	for _, k in ipairs(keys) do clearSummonMarker(k) end
end

local function sweepRaidMarkers()
	if next(summonMarkers) == nil then return end
	if markerDriverStopped() then
		clearAllSummonMarkers()
		if next(summonMarkers) == nil then summonMarkerSawOpen = false end
		return
	end
	local rows = type(DR.raidRows) == "table" and DR.raidRows or {}
	local keys = {}
	for k, m in pairs(summonMarkers) do
		if m.inRaidQueue and not rows[k] then keys[#keys + 1] = k end
	end
	for _, k in ipairs(keys) do clearSummonMarker(k) end
end

local function sweepMarkers()
	if next(summonMarkers) == nil then return end
	if not markerInGroup() then
		for k in pairs(summonMarkers) do summonMarkers[k] = nil end
		summonMarkerSawOpen = false
		return
	end
	if markerDriverStopped() then
		clearAllSummonMarkers()
		if next(summonMarkers) == nil then summonMarkerSawOpen = false end
		return
	end
	local u = units()
	local rows = type(DR.raidRows) == "table" and DR.raidRows or {}
	local keys = {}
	for k, m in pairs(summonMarkers) do
		if m.pendingClear or type(u[k]) ~= "string" or u[k] == "" then
			keys[#keys + 1] = k
		elseif m.inRaidQueue and not rows[k] then
			keys[#keys + 1] = k
		end
	end
	for _, k in ipairs(keys) do clearSummonMarker(k) end
end

-- Read-only lookup: whether this driver can mark a summon right now (skipOpt=true ignores the summonMarker toggle).
function DR.CanMarkSummon(skipOpt)
	if not skipOpt and call("Opt", "summonMarker") ~= true then return false end
	if type(rawget(_G, "SetRaidTarget")) ~= "function" then return false end
	return canModifyMarkers()
end

-- Read-only lookup: the raid marker index Wuber currently tracks for a rider, or nil (and done flag).
function DR.SummonMarkerOf(name)
	local rk = str1(name) and W.Key(name) or nil
	local m = rk and summonMarkers[rk]
	if not m then return nil end
	return m.index, m.done == true
end

local function raidRows()
	local r = call("RaidQueue")
	return type(r) == "table" and r or {}
end

local function rowUnit(row) return type(row) == "table" and row.name and units()[W.Key(row.name) or ""] or nil end
local function settled(s) return s == "waiting" or s == "arrived" or s == "done" or s == "dropped" end

-- Not claimed by any summoner, and not summoned yet.
local function rowFree(row)
	return not str1(row.claimedBy) and not settled(row.state) and row.state ~= "summoning"
end

-- The raid's summoners in cast order that can cast now: { key, free }. A summoner holding a
-- claim (or casting) is not free.
local function raidSummoners(rows)
	local keys = call("Summoners")
	keys = type(keys) == "table" and keys or {}
	if #keys == 0 and W.IsWarlock() then keys = { W.myKey } end
	local info = {}
	local rw = call("RaidWarlocks")
	for _, r in ipairs(type(rw) == "table" and rw or {}) do
		if type(r) == "table" and r.key then info[r.key] = r end
	end
	local out = {}
	for _, k in ipairs(keys) do
		local shards
		if k == W.myKey then
			shards = call("Shards")
		else
			local r, p = info[k], DR.peers and DR.peers[k]
			shards = (r and r.shards) or (p and p.shards)
		end
		local busy = k == W.myKey and DR.cast ~= nil
		for _, row in ipairs(rows) do
			if row.claimedBy == k and not settled(row.state) then busy = true end
		end
		local dry = opts().needShards ~= false and tonumber(shards) == 0
		if (k == W.myKey or (units()[k] and call("Online", units()[k]) ~= false)) and not dry then out[#out + 1] = { key = k, free = not busy } end
	end
	return out
end

-- Who takes whom: the free summoners in order each take the next free raider, so two
-- summoners never plan the same one (every window works this out from the same queue).
-- Returns { {key, row} } in summoner order, and the rows.
function DR.RaidAssign()
	local rows = raidRows()
	local free = {}
	for _, row in ipairs(rows) do
		local unit = rowUnit(row)
		if type(row) == "table" and rowFree(row) and not row.here and unit and call("Online", unit) ~= false then free[#free + 1] = row end
	end
	local out, i = {}, 0
	for _, s in ipairs(raidSummoners(rows)) do
		if s.free then
			i = i + 1
			if free[i] then out[#out + 1] = { key = s.key, row = free[i], index = i } end
		end
	end
	return out, rows
end

---------------------------------------------------------------------------
-- 2.4: the game's own word on a group member's summon (a rider with Wuber or without)
---------------------------------------------------------------------------
-- C_IncomingSummon.IncomingSummonStatus(unit) answers for any group member: a summon is waiting (1), was
-- accepted (2) or was declined (3). Nothing of it is proven in this client yet, so every doubt ends in
-- "nothing is known", which leaves each row and the button exactly as they are without it:
--   * the call may be missing, or raise: nothing is known;
--   * its answer may be secret (in an instance): nothing is known, and the answer found once it is readable
--     again has no known age;
--   * "accepted" and "declined" stay for a couple of minutes after the summon is over, so those two count
--     only when this window saw the answer change to them, after the latest cast on that rider (the crew's
--     c.castAt, or this window's own: seen[key].cast). An answer already there at the first look is of
--     unknown age and never counts, "waiting" included. A "waiting" this window saw appear needs no cast of
--     ours, but a summon box that the game says has been up longer than SUMMON.HOLD_MAX is not believed (a box
--     lasts 2 to 3 minutes).
-- Looked at once a second (DR.CastWatch, the drive tick: no ticker and no event of its own), only for riders
-- in the group who are not here yet. Painting only reads what the last look found.
local SUMMON = { HOLD_MAX = 200, STALE = 3 }
local seen = {} -- [rider key] = { st = "none"|"waiting"|"accepted"|"declined" or nil, at, first, look, cast }

local function summonCode(name, fallback)
	local e = rawget(_G, "Enum")
	local s = type(e) == "table" and rawget(e, "SummonStatus") or nil
	return (type(s) == "table" and num(s[name])) or fallback
end

-- What the game says about this unit's summon now, in Wuber's words; nil when nothing is known.
local function summonRead(unit)
	local api = rawget(_G, "C_IncomingSummon")
	local fn = type(api) == "table" and api.IncomingSummonStatus
	if type(fn) ~= "function" or not unit then return nil end
	local ok, v = pcall(fn, unit)
	v = ok and num(v) or nil
	if not v then return nil end
	if v == summonCode("Pending", 1) then return "waiting" end
	if v == summonCode("Accepted", 2) then return "accepted" end
	if v == summonCode("Declined", 3) then return "declined" end
	return "none"
end

-- (#83) A /reload empties `seen`. A "waiting" this window saw appear is kept in the saved data (W.db.drive.summonWait,
-- [rider key] = { at, look }) and believed again at the first look after a /reload, if that look comes soon
-- after the last one of the window before. The game clock runs on over a /reload and starts again at a relog,
-- so an old record (or one from the future) is never believed.
local RELOAD_GAP = 30
local function waitStore(create)
	local d = W.db and W.db.drive
	if type(d) ~= "table" then return nil end
	if type(d.summonWait) ~= "table" then
		if not create then return nil end
		d.summonWait = {}
	end
	return d.summonWait
end

-- Is this saved record still good at game time t? (its last look was lately, and the summon is not over 200 s old)
local function waitFresh(r, t)
	return type(r) == "table" and num(r.at) and num(r.look) and r.look <= t and t - r.look <= RELOAD_GAP
		and r.at <= t and t - r.at <= SUMMON.HOLD_MAX
end

---------------------------------------------------------------------------
-- 2.9.13: a summon under way as the game itself shows it, with no word from the other Warlock
---------------------------------------------------------------------------
-- Two Warlocks in one group need not be in each other's crew: then no message of theirs counts here (Drive.Team), and the
-- game's status says "waiting" only while the box is up. So this window also keeps what it sees: a Warlock of the group
-- casting on a rider, their portal, and the rider's answer. Meanwhile that rider is not offered here (DR.SummonUnderWay).
-- Every sign has its own end, all of them in this table (seconds since it was last seen); after it the rider is offered again.
-- A cast whose rider the game does not show holds nobody.
local UNDER_WAY = {
	cast = 8,      -- the cast bar (5 s): the portal follows; broken, it ends at once
	portal = 120,  -- the channel: looked for once a second where the client shows it, else from its start; closed, it ends at once
	closed = 3,    -- the portal has closed: until the look of every second has seen whether a box came
	accepted = 45, -- the rider took the summon: the way here, a slow loading screen included
	gone = 20,     -- the box went before its time was up and no answer was seen: they may be on the way
}
local BOX = 115 -- a box that goes later than this ran out (it lasts 2 minutes)

-- W.db.drive.summonWay, saved like summonWait: [caster key] = { by, rider, kind, at, look, shown } for what a Warlock does, and
-- [">" .. rider key] = { rider, kind, at, look } for the rider's answer.
local function ways(create)
	local d = W.db and W.db.drive
	if type(d) ~= "table" then return nil end
	if type(d.summonWay) ~= "table" then
		if not create then return nil end
		d.summonWay = {}
	end
	return d.summonWay
end

local function wayGood(x, t)
	return type(x) == "table" and UNDER_WAY[x.kind] and num(x.at) and num(x.look) and x.at <= t and x.look <= t and t - x.look <= RELOAD_GAP
end

-- What is kept of the group member behind this party or raid unit: their key, and their record or nil.
local function wayOf(unit)
	local u = plain(unit)
	if type(u) ~= "string" or not (u:match("^party%d+$") or u:match("^raid%d+$")) then return nil end
	local name = W.UnitName(u)
	local key = name and W.Key(name)
	if not key or key == W.myKey then return nil end
	local list = ways(false)
	return key, list and list[key]
end

-- Whom this unit has targeted: the key of the rider (or of anybody else), or nil when the game does not show it.
local function wayAim(unit)
	local name = W.UnitName(plain(unit) .. "target")
	local c = name and call("Find", name)
	return type(c) == "table" and (str1(c.key) or W.Key(c.name)) or name and W.Key(name) or nil
end

local function wayStart(unit)
	local key = wayOf(unit)
	local list = key and ways(true)
	if not list then return end
	local t = now()
	local x = { by = key, rider = wayAim(unit), kind = "cast", at = t, look = t }
	list[key] = x
	-- (one click targets and casts: the new target can reach this window a moment after the cast. Later ones are not the rider)
	W.After(0.4, function()
		if x.kind ~= "cast" or wayOf(unit) ~= key then return end
		local late = wayAim(unit)
		if late and late ~= x.rider then x.rider = late call("Changed") end
	end)
	call("Changed")
end

-- Their channel began, or ended. (A clicker's click on a portal is a channel too: only after a cast is it a portal of theirs.)
local function wayPortal(unit, ended)
	local _, x = wayOf(unit)
	if not x or x.kind ~= (ended and "portal" or "cast") then return end
	x.kind, x.at = ended and "closed" or "portal", now()
	call("Changed")
end

local function wayBroken(unit)
	local key, x = wayOf(unit)
	if x and x.kind == "cast" then
		ways(true)[key] = nil
		call("Changed")
	end
end

-- Does the game show the ritual's channel on this unit now?
local function channels(unit)
	if type(UnitChannelInfo) ~= "function" or not unit then return false end
	local ok, name, _, _, _, _, _, _, id = pcall(UnitChannelInfo, unit)
	return ok and str(name) ~= nil and (num(id) == nil or num(id) == DR.RITUAL_ID)
end

-- Once a second, before the status is read: a portal still there, one that went unseen (they left, are out of sight, or it
-- closed during a /reload), and what is over.
local function wayLook(t)
	local list = ways(false)
	for k, x in pairs(list or {}) do
		if not wayGood(x, t) then list[k] = nil
		else
			local blind = t - x.look > SUMMON.STALE -- (a /reload)
			local c = not x.by and DR.customers and DR.customers[x.rider]
			if x.by and x.kind ~= "closed" and channels(units()[k]) then
				x.kind, x.at, x.shown = "portal", t, true
			elseif x.kind == "portal" and (x.shown or blind or not units()[k]) then
				x.kind, x.at = "closed", t
			elseif c and c.state ~= "joined" and c.state ~= "summoning" and c.state ~= "waiting" then
				list[k] = nil -- (they landed)
			end
			x.look = t
			-- (a closed one is kept as long as its box can last: wayClosed)
			if t - x.at >= (x.kind == "closed" and BOX or UNDER_WAY[x.kind]) then list[k] = nil end
		end
	end
end

-- When a portal for this rider was seen to close, if its box can still be up. A box found at the first look is that one's.
local function wayClosed(key)
	for _, x in pairs(ways(false) or {}) do
		if x.rider == key and x.kind == "closed" then return x.at end
	end
	return nil
end

-- The game's status of this rider was `was` (nil: not known) since `since`, and is `st` now.
local function wayAnswer(key, was, since, st, t)
	if not was or st == nil or st == was or st == "none" and was ~= "waiting" then return end
	local kind = st == "accepted" and "accepted" or st == "none" and t - since < BOX and "gone" or nil
	local list = ways(kind ~= nil)
	for k, x in pairs(list or {}) do
		if x.rider == key and (not x.by or x.kind == "closed") then list[k] = nil end
	end
	if kind and list then list[">" .. key] = { rider = key, kind = kind, at = t, look = t } end
end

local function summonLook(key, unit, t)
	local st = summonRead(unit)
	local e = seen[key]
	if not e then
		e = {}
		seen[key] = e
	end
	e.look = t
	local store = waitStore(false)
	local kept = store and store[key]
	-- (2.9.13) known from before the first look: the box a /reload interrupted, or the portal it came from
	local box = e.st == nil and waitFresh(kept, t) and kept.at or nil
	local from = box or e.st == nil and wayClosed(key) or nil
	wayAnswer(key, e.st or (box or from and st == "accepted") and "waiting", e.at or from, st, t)
	if st == nil then
		e.st, e.at, e.first = nil, nil, nil
	elseif e.st == nil and st == "waiting" and from then
		e.st, e.at, e.first = st, from, nil -- seen to appear before the /reload, or its portal was
	elseif e.st == nil then
		e.st, e.at, e.first = st, t, true -- there at the first look: how old it is, nobody knows
	elseif e.st ~= st then
		e.st, e.at, e.first = st, t, nil -- this window saw it change
	end
	if e.st == "waiting" and not e.first then
		store = waitStore(true)
		if store then
			for k, r in pairs(store) do
				if k ~= key and not waitFresh(r, t) then store[k] = nil end -- old records go, so the table cannot grow for ever
			end
			store[key] = { at = e.at, look = t }
		end
	elseif kept then
		store[key] = nil
	end
end

-- One look at every rider in the group who is not here yet (the queue's joined, summoning and waiting riders;
-- in raid mode the raid queue's rows). Riders who left that set are forgotten.
function DR.SummonLook(t)
	wayLook(t or now())
	local api = rawget(_G, "C_IncomingSummon")
	if type(api) ~= "table" or type(api.IncomingSummonStatus) ~= "function" then
		for key in pairs(seen) do seen[key] = nil end -- no such call on this client: nothing is known, ever
		return
	end
	t = t or now()
	local u, live = units(), {}
	if mode() == "raid" then
		for _, r in ipairs(raidRows()) do
			local key = type(r) == "table" and not r.here and r.state ~= "arrived" and r.state ~= "done" and r.state ~= "dropped"
				and r.name and W.Key(r.name)
			if key and u[key] then
				live[key] = true
				summonLook(key, u[key], t)
			end
		end
	else
		for key, c in pairs(DR.customers or {}) do
			local s = type(c) == "table" and c.state
			if u[key] and (s == "joined" or s == "summoning" or s == "waiting") then
				live[key] = true
				summonLook(key, u[key], t)
			end
		end
	end
	for key in pairs(seen) do
		if not live[key] then seen[key] = nil end
	end
end

local function riderKey(c)
	if type(c) == "table" then return str1(c.key) or (str1(c.name) and W.Key(c.name)) or nil end
	return str1(c) and W.Key(c) or nil
end

-- For a rider's row (a queue customer or a raid row): "waiting", "accepted" or "declined" and since when,
-- or nil: the row says what it says without this.
-- A rider WITH Wuber always gets nil. For that rider Wuber's own path (the ritual watcher, the stages their
-- own Wuber shows them, their arrival) is the truth, and the game's sticky answer could contradict it for
-- minutes: one rider never gets two answers, and the one both screens share wins.
function DR.SummonSeen(c)
	local key = riderKey(c)
	local e = key and seen[key]
	if not e or e.st == nil or e.st == "none" then return nil end
	local t = now()
	if t - (e.look or -1e9) > SUMMON.STALE then return nil end -- nobody looked lately (the tick stood still)
	if e.st == "waiting" then
		if e.first or t - e.at > SUMMON.HOLD_MAX then return nil end -- (first: see DR.SummonPending)
	else
		local cast = math.max(type(c) == "table" and num(c.castAt) or -1e9, e.cast or -1e9)
		if e.first or cast == -1e9 or e.at < cast then return nil end -- older than the latest cast, or no cast of ours
	end
	if call("HasWuber", c) then return nil end
	return e.st, e.at
end

-- The double-summon guard: true while the game says this rider (a customer, a raid row or a name; with Wuber
-- or without) has a summon waiting now: another Warlock's, or an earlier one of ours. A second summon would
-- only waste a Soul Shard. False when nothing is known (no such call, a secret answer, no look in the last
-- seconds) or when the game has said "waiting" for longer than a summon box lasts (SUMMON.HOLD_MAX): then the
-- cast goes as it always did.
function DR.SummonPending(c)
	local key = riderKey(c)
	local e = key and seen[key]
	if not e or e.st ~= "waiting" then return false end
	-- A "waiting" that was already there at the first look is not believed either: until this call is proven in the
	-- game, only a summon this window saw APPEAR holds a cast back. (A summon comes from somebody in the rider's own
	-- group, so a real one appears while the rider is in ours and is seen to; an answer that is simply always
	-- "waiting" on some client must never lock a paying rider out.)
	if e.first then return false end
	local t = now()
	return t - (e.look or -1e9) <= SUMMON.STALE and t - e.at <= SUMMON.HOLD_MAX
end

-- (2.9.13) Is a summon of this rider under way as far as this window can see? The sign: "cast" or "portal" and the key of the
-- Warlock at it, "box" (DR.SummonPending), or "closed", "accepted" or "gone" (UNDER_WAY); nil: none, they can be summoned.
function DR.SummonUnderWay(c)
	local key, t, kind = riderKey(c), now(), nil
	for _, x in pairs(key and ways(false) or {}) do
		if wayGood(x, t) and x.rider == key and t - x.at < UNDER_WAY[x.kind] then
			if x.kind == "cast" or x.kind == "portal" then return x.kind, x.by end
			kind = x.kind
		end
	end
	return call("SummonPending", c) == true and "box" or kind
end

---------------------------------------------------------------------------
-- The ritual: who is being summoned right now
---------------------------------------------------------------------------

DR.cast = nil -- my own ritual: { name, at, guid, channel, stopped }

-- [caster key] = when this window saw the channel of a crew member end (the game tells it at once; their END
-- message comes about a second later). Their portal is gone from then on.
local over = {}

local function portalOver(c)
	if c.goneCast and c.goneCast == c.castAt then return true end
	local at = c.caster and over[c.caster]
	return at ~= nil and at > (num(c.castAt) or 0)
end

-- The riders being summoned at this station, the oldest cast first (two Warlocks can have a portal up each).
local function ritualsHere(station)
	local out = {}
	for _, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.state == "summoning" and atStation(c, station) then out[#out + 1] = c end
	end
	table.sort(out, function(a, b)
		local x, y = num(a.castAt) or 0, num(b.castAt) or 0
		if x ~= y then return x < y end
		return tostring(a.name) < tostring(b.name)
	end)
	return out
end

-- Does this portal still wait for a click, as far as this window was told? (Mine counts like any other: who holds a portal
-- that waits for its second clicker stays there; going to the next one would let go of it.)
local function needsClick(c)
	if portalOver(c) then return false end
	local n = 0
	for k in pairs(type(c.helps) == "table" and c.helps or {}) do
		if k ~= c.caster then n = n + 1 end
	end
	return n < (DR.CLICKERS or 2)
end

-- The driver's switch is on here (DR.TakesNext): with it off nothing below comes past this.
local function crewed() return mode() ~= "raid" and call("TakesNext") == true end
function DR.Crewed() return crewed() end
local askedSync = -1e9
-- Only a crew with the switch on says CU (key: who said it). This window thinks it is off, or that the service is closed
-- (a /reload whose answer was lost): asked again.
function DR.CrewHeard(key)
	if (not crewed() or call("IsOpen") == false) and now() - askedSync > 15 and key ~= W.myKey and mode() ~= "raid" then
		askedSync = now()
		call("Hello", true)
	end
end

-- The crew's line takes about one message a second: what is only said to be safe waits until it is free.
local function lineFree()
	return (call("CommBacklog") or 0) == 0
end

-- The customer a ritual is running for and the one casting it, or nil. With `station`, only
-- a ritual for a rider of that station (another station's portal is not ours to click).
-- With two portals up (DR.TakesNext): the oldest that still waits for a click.
function DR.RitualBusy(station)
	if DR.cast then return DR.cast.name or "?", W.myKey end
	if mode() ~= "raid" then -- (sell customers are not served in raid mode: a stale row must not lock the button)
		if call("TakesNext") == true then
			local list = ritualsHere(station)
			for _, c in ipairs(list) do
				if needsClick(c) then return c.name, c.caster end
			end
			-- (a portal seen to close calls no clicker any more, however late its END is)
			if list[1] and not (portalOver(list[1]) and not DR.IsWarlock()) then return list[1].name, list[1].caster end
		else
			for _, c in pairs(DR.customers or {}) do
				if type(c) == "table" and c.state == "summoning" and atStation(c, station) then return c.name, c.caster end
			end
		end
	end
	if mode() == "raid" then
		for _, r in ipairs(raidRows()) do
			if type(r) == "table" and r.state == "summoning" and str1(r.claimedBy) then return r.name, r.claimedBy end
		end
	end
	return nil
end

-- What this window knows about two portals at once. Nobody has proven yet what the game does with a second portal, so
-- Wuber watches, and goes back to one at a time for the session when the game refuses it or ends the first one.
--   up[key]        when a crew Warlock's channel (mine too) was seen to begin
--   starting[key]  { at, rider }: the game says this crew Warlock casts, their CAST message is not here yet
--   one            true: one portal at a time until the next login or /reload
--   misses         casts refused in a row while another portal was up
--   closed         my last portal whose end was seen (castUnder)
--   watch          summons whose box is looked for, for the counts of /wuber debug (DR.PortalFacts; no names are saved)
local two = { up = {}, starting = {}, misses = 0, watch = {} }
local CUT, STARTING = 1.5, 6

local function startingNow(key)
	local s = two.starting[key]
	if s and now() - s.at < (s.channel and 330 or STARTING) then return s end
	return nil
end

function DR.PortalFacts()
	local d = W.db and W.db.drive
	if type(d) ~= "table" then return {} end
	if type(d.portalFacts) ~= "table" then d.portalFacts = {} end
	return d.portalFacts
end

local function fact(name)
	local f = DR.PortalFacts()
	f[name] = math.min(99999, (num(f[name]) or 0) + 1)
end

function DR.OnePortal() return two.one == true end

-- told: another window of the crew saw it (CU with a 1), so each window need not find out by itself.
function DR.BackToOne(told)
	if two.one then return end
	two.one = true
	if not told then call("Send", "CU", "", 1) end
	call("Changed")
end

-- Another crew Warlock whose channel began within CUT seconds of `at`, the moment this one ended?
local function cutBy(key, at)
	for k, t in pairs(two.up) do
		if k ~= key and at and math.abs(t - at) <= CUT then return true end
	end
	return false
end

-- Is another crew Warlock casting, or has their portal just opened?
local function othersCast(at)
	if cutBy(W.myKey, at) then return true end
	-- (by what is seen, not by the cast order: after a /reload the other one may not be known as a peer yet)
	for k in pairs(two.starting) do
		if k ~= W.myKey and startingNow(k) then return true end
	end
	for _, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.state == "summoning" and c.caster and c.caster ~= W.myKey and not portalOver(c) then return true end
	end
	return false
end

-- A crew Warlock's portal closed with no summon (their END 0, or my own) just as another one's opened: the game keeps one.
function DR.PortalEnded(key)
	-- (2.9.13) their own word that nobody was summoned: no box is waited for
	local list = ways(false)
	if list and type(list[key]) == "table" and list[key].kind == "closed" then list[key] = nil end
	local at = over[key]
	if at and now() - at < 30 and cutBy(key, at) and crewed() then
		over[key] = at - 1e-3
		if not two.one then fact("ended") end
		DR.BackToOne(key ~= W.myKey)
	end
end

-- A channel began (key: whose). Another one up beside it, and both still there a moment later: the game allows two.
local function channelBegan(key, rider)
	if not crewed() then return end
	two.up[key] = now()
	if two.starting[key] then two.starting[key].channel = true end -- (their CAST never came: busy until this channel ends)
	local first
	for _, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.state == "summoning" and c.caster and c.caster ~= key and not portalOver(c) and two.up[c.caster]
			and (not first or two.up[c.caster] < two.up[first.caster]) then first = c end
	end
	if not first then return end
	local other, at = first.caster, now()
	W.After(CUT + 0.1, function()
		if over[other] and over[other] >= at - CUT then return end -- closed meanwhile
		two.misses = 0
		fact("two")
		two.watch[#two.watch + 1] = { kind = "twoGot", at = at, riders = { first.key, rider } }
	end)
end

-- In the middle of a summon (sell mode): my own cast, or a crew caster's whose channel was not seen to end.
-- Never with DR.TakesNext off: then nobody's turn passes on while a summon runs.
function DR.CasterBusy(key)
	if not key or mode() == "raid" or call("TakesNext") ~= true then return false end
	if key == W.myKey then return DR.cast ~= nil end
	if startingNow(key) then return true end
	for _, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.state == "summoning" and c.caster == key and not portalOver(c) then return true end
	end
	return false
end

-- How many of the crew stand here and can click a portal while `key` casts another: not `key`, not a caster in the
-- middle of a summon, not someone away, offline or being summoned. Riders never count (they come and go). With no
-- main caster no other Warlock counts either: any of them may start the next summon themselves.
-- None while the game was seen to take only one portal at a time (raw = true: counted all the same).
-- skip: one more who casts (DR.PortalWhy: with the switch off nobody counts as a caster in the middle of a summon).
function DR.PortalClickers(key, raw, skip)
	if two.one and not raw then return 0 end
	local casters = {}
	if call("MainCaster") == nil then
		for _, k in ipairs(call("CastOrder") or {}) do casters[k] = true end
	end
	local n = (key ~= W.myKey and not casters[W.myKey] and not DR.CasterBusy(W.myKey)) and 1 or 0
	for k, unit in pairs(units()) do
		if k ~= key and k ~= skip and k ~= W.myKey and not casters[k] and (call("IsCrewKey", k) == true or call("TrustKey", k) == true)
			and not (DR.customers and DR.customers[k]) and not DR.CasterBusy(k)
			and call("Online", unit) ~= false and call("Here", unit) == true then n = n + 1 end
	end
	return n
end

-- A crew member's portal is up and this Warlock need not click it: "free" (it is my turn to cast and enough others
-- click), "over" (that portal has closed, its END is on the way), "wait" (the game takes one portal at a time and the
-- others click it: nothing to do), or nil (click it, as ever).
function DR.PortalSpare(station)
	if call("TakesNext") ~= true or DR.cast or mode() == "raid" or not W.IsWarlock() or call("CanCast", W.myKey) ~= true then return nil end
	local up = false
	for _, c in ipairs(ritualsHere(station)) do up = up or not portalOver(c) end
	if not up then return "over" end
	if two.one then return DR.PortalClickers(W.myKey, true) >= (DR.CLICKERS or 2) and "wait" or nil end
	if call("MayCast") ~= true or DR.PortalClickers(W.myKey) < (DR.CLICKERS or 2) then return nil end
	if call("MainCaster") == nil then
		-- (whoever clicks) two idle Warlocks would both be offered the same rider: the first by name takes them
		for _, k in ipairs(call("CastOrder", call("MultiStation") and call("MyStation") or nil) or {}) do
			if k == W.myKey then break end
			if call("CanCast", k) == true and not DR.CasterBusy(k) then return nil end
		end
	end
	return "free"
end

-- Why this Warlock clicks the portal of `caster` (a crew key) instead of taking the next rider, though "Take the next rider
-- while one is on the way" is on here: for the crew, or only in this window's own settings. What the driver can change
-- first comes first. Returns an id (its words: DR.PortalWhyLine), the crew leader's key for "old", and how many crew
-- clickers are counted here (always). "off", "unheard" and "turn" have no words on the button.
local WHY_VERSION = "2.7.5" -- the first Wuber that sends the setting to its crew (CFG field 15)
function DR.PortalWhy(caster)
	local n = DR.PortalClickers(W.myKey, true, caster)
	if mode() == "raid" or not W.IsWarlock() or call("CantSummon", W.myKey) == true then return nil, nil, n end -- (clicks, like any other class)
	local on = call("TakesNext") == true
	-- (only who switched it on themselves asks why: the default says nothing about what they expect)
	if not on and opts().takeNextRider ~= true then return "off", nil, n end
	if n < (DR.CLICKERS or 2) then return n == 0 and "nobody" or "clicker", nil, n end
	if not on then
		local cap = call("CaptainKey")
		local peer = cap and DR.peers and DR.peers[cap]
		local ver = peer and str(peer.version)
		if ver and ver:find("^%d") and not W.VerAtLeast(ver, WHY_VERSION) then return "old", cap, n end
		return call("TakeNextKnown") == true and "leader" or "unheard", nil, n
	end
	local chosen, mine = call("Summoners") or {}, false
	for _, k in ipairs(chosen) do mine = mine or k == W.myKey end
	if #chosen > 0 and not mine then return "ticked", nil, n end
	if opts().needShards ~= false and call("Shards") == 0 then return "shards", nil, n end
	if DR.RitualCooldown and (num(DR.RitualCooldown()) or 0) > 0 then return "cooldown", nil, n end
	return "turn", nil, n
end

-- My summon just ended and another Warlock here may have taken the next rider in the same moment: for TURN_HOLD
-- seconds the button waits for their message, so two never cast on one rider. Alone: never.
-- "Whoever clicks" with two idle Warlocks: the first by name has the rider (`up`) for AFTER_YOU seconds, then anyone.
local TURN_HOLD, AFTER_YOU = 0.6, 3
function DR.TurnHold(up)
	-- the game says another Warlock casts and not on whom: their message says it in a moment
	if crewed() then
		for k in pairs(two.starting) do
			local s = startingNow(k)
			if s and not s.rider and now() - s.at < 2.5 then return true, s.at + 2.5 - now() end
		end
	end
	-- one portal at a time, and another Warlock is at it
	if two.one and crewed() and othersCast() then return true, 1 end
	if up and crewed() and not call("MainCaster") then
		for _, k in ipairs(call("CastOrder", call("MultiStation") and call("MyStation") or nil) or {}) do
			if k == W.myKey then break end
			if call("IsPlainSummoner", k) ~= true and call("CanCast", k) == true and not DR.CasterBusy(k) then
				if two.offer ~= up.key then two.offer, two.offerAt = up.key, now() end
				if now() - two.offerAt < AFTER_YOU then return true, two.offerAt + AFTER_YOU - now() end
				break
			end
		end
	end
	local at = DR.castOver
	if not at or mode() == "raid" or now() - at >= TURN_HOLD or call("TakesNext") ~= true then return false end
	for _, k in ipairs(call("CastOrder", call("MultiStation") and call("MyStation") or nil) or {}) do
		if k ~= W.myKey and call("IsPlainSummoner", k) ~= true and call("CanCast", k) == true
			and DR.PortalClickers(k) >= (DR.CLICKERS or 2) then return true, at + TURN_HOLD - now() end
	end
	return false
end

-- The game shows another crew Warlock casting on this rider already (their message is late or lost).
function DR.SummonStarting(c)
	for k in pairs(two.starting) do
		local s = startingNow(k)
		if s and s.rider and s.rider == c.key then return true end
	end
	return false
end

-- A rider who could be summoned now: in the group, online, not here, of my station.
-- (run 1 item 8) The second value says which check failed, for DR.NextSummon's debug note.
local function summonable(c, unit, station)
	if c.state ~= "joined" then return false, "state " .. tostring(c.state) end
	if not unit then return false, "not found in the group" end
	if call("Online", unit) == false then return false, "offline" end
	if call("Here", unit) then return false, "already here" end
	if call("Dead", unit) == true then return false, "dead" end -- (#394) they would never see the summon window
	if not atStation(c, station) then return false, "another station" end
	-- never a rider for a place we left (DR.PlaceStale: not summoned, not paying)
	if call("PlaceStale", c) == true then return false, "place changed" end
	return true
end

-- The customer to summon next: in the group, online, not here, of my station. A row
-- clicked first wins. (2.4) Never a rider the game says has a summon waiting already
-- (DR.SummonPending): the plan then holds no cast for them, so the click wastes no Soul Shard.
function DR.NextSummon(station)
	local best
	local u = units()
	-- (run 1 item 8) why each listed rider is not summonable now: DR.whyNoSummon[key] = reason, and one
	-- line in DR.whyNoSummonText ("Dan: already here; ..."), for /w debug; never said in chat
	local why, text = {}, {}
	DR.whyNoSummon, DR.whyNoSummonText = why, nil
	for _, c in ipairs(sorted()) do
		local can, reason = summonable(c, u[c.key], station)
		if can and call("SummonPending", c) == true then can, reason = false, "summon pending" end
		if can and call("SummonUnderWay", c) then can, reason = false, "a summon is under way" end
		if can and call("SummonStarting", c) == true then can, reason = false, "another Warlock casts" end
		if can then
			if c.priority then return c end
			best = best or c
		else
			local wk = riderKey(c) -- a listed rider can lack .key (only a name): never index by nil
			if wk then why[wk] = reason end
			text[#text + 1] = tostring(c.name) .. ": " .. tostring(reason)
		end
	end
	if #text > 0 then
		DR.whyNoSummonText = table.concat(text, "; ")
	elseif not best then
		DR.whyNoSummonText = "nobody listed"
	end
	return best
end

-- (2.4) The first rider DR.NextSummon passes over only because they have a summon waiting already, or nil:
-- what the button says when there is nobody else to summon. (2.9.13: or a summon of theirs is under way)
function DR.SummonHeld(station)
	local u = units()
	for _, c in ipairs(sorted()) do
		if summonable(c, u[c.key], station) and call("SummonUnderWay", c) then return c end
	end
	return nil
end

local function ritualName()
	local n = call("Ritual")
	if type(n) == "string" and n ~= "" then return n end
	return "Ritual of Summoning"
end

-- (#394) Why a summon cast now would fail, as far as the game really says: "cooldown", "mana", "moving" or "clickers"
-- (and how many of the two are near), else nil; "mounted" when the click must dismount first. Only words on the button:
-- the click still casts. A call that is missing, raises or answers with a secret is never a problem.
local function sure(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then return nil end
	return plain(a), plain(b)
end

-- How many of the group could click the portal from here: everyone but me and the rider, except those the game says
-- are offline or out of sight (a portal out of sight cannot be clicked). Who is unknown counts as near.
local function clickersNear(riderKey)
	local n = 0
	for key, unit in pairs(units()) do
		if key ~= W.myKey and key ~= riderKey and call("Online", unit) ~= false
			and sure(rawget(_G, "UnitIsVisible"), unit) ~= false then n = n + 1 end
	end
	return n
end

function DR.SummonTrouble(riderKey)
	if DR.SimHooks then return nil end -- (the test addon's test mode: no real cast)
	if DR.RitualCooldown and DR.RitualCooldown() > 0 then return "cooldown" end
	local _, noMana = sure(C_Spell and C_Spell.IsSpellUsable, ritualName())
	if noMana == true then return "mana" end
	local near = clickersNear(riderKey)
	if near < 2 then return "clickers", near end
	if sure(rawget(_G, "IsPlayerMoving")) == true then return "moving" end
	if sure(rawget(_G, "IsMounted")) == true then return "mounted" end
	return nil
end

local function isRitual(spellID)
	spellID = num(spellID)
	if spellID then
		if spellID == DR.RITUAL_ID then return true end
		local getName = C_Spell and C_Spell.GetSpellName
		if type(getName) == "function" then
			local ok, name = pcall(getName, spellID)
			if ok and str(name) and name == ritualName() then return true end
		end
		return false
	end
	-- the client hides the spell: a cast right after our click is ours, and so is what follows while that
	-- cast of ours is open and has no channel yet (AUD-90: the real cast takes about 5 s before the channel)
	local intent = DR.castIntent
	if intent ~= nil and now() - intent.at < 3 then return true end
	local cast = DR.cast
	return cast ~= nil and not cast.channel and now() - (num(cast.at) or 0) < 12
end

local function findName(name)
	local c = call("Find", name)
	return type(c) == "table" and c or nil
end

local function castTarget()
	local intent = DR.castIntent
	if intent and now() - intent.at < 6 then return intent.name end
	local raid = mode() == "raid"
	local sent = DR.castSent
	if sent and now() - sent.at < 6 then
		local c = findName(sent.name)
		if c then return c.name end
		if raid then return sent.name end
	end
	local target = W.UnitName("target")
	local c = target and findName(target)
	if not c and raid then return target end
	return c and c.name or nil
end

-- 2.4: the Soul Shard as a second proof. The shard is said to go only when the summon completes, not when the
-- cast starts (other addons' code relies on it; not proven in this client). So the count is taken when the cast
-- is first seen (cast.shards) and again a second or more into the channel (cast.shardsMid, DR.CastWatch). Only
-- when both are known, the shard was still there mid-channel, and it is gone a second after the channel ended,
-- did the summon go out. A client that takes the shard with the cast shows it gone mid-channel already: then
-- nothing is proven, ever. An unknown or secret count, or a channel that ended before the second look, proves
-- nothing either. No shard gone is never read as "failed": when the count updates is not proven.
local function shardCount(name) return num(call("Shards", name)) end

local function shardProof(cast)
	local a, b = cast.shards, cast.shardsMid
	if not (a and b) or b < a then return false end
	local n = shardCount(cast.name)
	return n ~= nil and n < b
end

local function begin(guid, channel)
	local t = now()
	local cast = DR.cast
	if cast then
		if channel and not cast.channel then cast.channel = t end
		return
	end
	local name = castTarget()
	DR.cast = { name = name, at = t, guid = plain(guid), channel = channel and t or nil, shards = shardCount(name) }
	-- 2.4: my own latest cast on this rider: an "accepted" or "declined" the game said before now is stale
	local rk = name and W.Key(name)
	if rk then
		seen[rk] = seen[rk] or {}
		seen[rk].cast = t
	end
	if not channel and crewed() then -- another Warlock's portal is open right now (not just being cast)
		for _, c in pairs(DR.customers or {}) do
			if type(c) == "table" and c.state == "summoning" and c.caster and c.caster ~= W.myKey and not portalOver(c)
				and two.up[c.caster] and two.up[c.caster] >= (num(c.castAt) or 0) - 1 then DR.cast.beside = true end
		end
	end
	if name then
		call("Do", "CAST", name)
		if not DR.cast then call("Changed") return end -- (another Warlock has this rider: DR.SameRider)
		local c = findName(name)
		DR.cast.saidAt = c and c.castAt
		pcall(markSummonStart, name)
	end
	local last = two.last
	two.last = nil
	if last and t - last.at <= 3 and crewed() then
		fact("next")
		two.watch[#two.watch + 1] = { kind = "nextGot", at = last.at, riders = { last.rider } }
	end
	-- a raid claim holds once the channel runs (A releases a claim with no channel after 40 s)
	if name and mode() == "raid" then call("Do", "CH", name) end
	call("Changed")
end

-- 2.3.0 / 2.6.3: a group member who holds my portal 2 s or more is a helper mid-summon;
-- on a finished summon (all = true) every noted hold counts regardless of duration;
-- this window (the caster's) names them in HELP's field 2, once per summon
local function heldHelpers(cast, t, all)
	for key, h in pairs(cast.holds or {}) do
		if not h.told and (all or (h.stop or t) - h.at >= 2) then
			h.told = true
			call("Do", "HELP", cast.name, h.name)
		end
	end
end

local function holdStart(unit, spellID)
	local cast = DR.cast
	if not (cast and cast.name and cast.channel) or mode() == "raid" then return false end
	-- only the ritual is a portal click: another channel (Mind Flay...) is not (a hidden spell id still counts)
	if num(spellID) and not isRitual(spellID) then return false end
	local u = plain(unit)
	if type(u) ~= "string" or not (u:match("^party%d+$") or u:match("^raid%d+$")) then return false end
	local name = W.UnitName(u)
	local key = name and W.Key(name)
	if not key or key == W.myKey or call("IsPlainSummoner", key) then
		return false
	end
	local m = call("CrewEntry", key)
	if m and m.role == "lock" then return false end
	cast.holds = cast.holds or {}
	local old = cast.holds[key]
	-- a hold that already ended short and was never told starts afresh on the next click
	if not old or (old.stop and not old.told) then cast.holds[key] = { name = name, at = now() } end
	return true
end

local function holdStop(unit)
	local cast = DR.cast
	local name = cast and cast.holds and W.UnitName(plain(unit))
	local h = name and cast.holds[W.Key(name) or "?"]
	if h and not h.stop then
		h.stop = now()
		heldHelpers(cast, h.stop)
	end
end

local function finish(ok)
	local cast = DR.cast
	if not cast then return end
	if ok and cast.holds then heldHelpers(cast, now(), true) end
	DR.cast, DR.castIntent, DR.castIdle = nil, nil, nil
	two.closed = cast.stopAt and cast or nil
	DR.castOver = cast.stopAt or now()
	if ok and cast.name then pcall(markSummonDone, cast.name) end
	if cast.name then call("Do", "END", cast.name, ok and 1 or 0) end
	if cast.name and crewed() then
		-- said again: a window that missed it would take this rider for "being summoned" for five minutes
		local tries = 0
		local function again()
			tries = tries + 1
			local c = findName(cast.name)
			if not (c and c.caster == W.myKey and c.state ~= "summoning" and c.castAt == cast.saidAt) then return end
			if lineFree() then call("Send", "END", cast.name, ok and 1 or 0, "", "r") elseif tries < 5 then W.After(2, again) end
		end
		W.After(2, again)
		if ok then
			two.last = { rider = W.Key(cast.name), at = now() }
			-- (the box on the rider's screen while my portal was still open: the summon does not need the rest of the channel)
			local e = seen[two.last.rider]
			fact("sum")
			if cast.stopAt and e and e.st == "waiting" and not e.first and num(e.at) and e.at >= cast.at and e.at < cast.stopAt - 0.3 then fact("early") end
		end
	end
	if ok and cast.name and mode() == "raid" then call("LogRaid", cast.name) end
	call("Changed")
end
DR.CastFinish = finish

local function mine(unit) return plain(unit) == "player" end

-- The customer of a crew member's ritual this window is to help with, or nil.
local function helping()
	if DR.cast then return nil end
	-- this window just clicked its own summon (a raid has several casting at once)
	local intent = DR.castIntent
	if intent and now() - intent.at < 6 then return nil end
	-- two stations can channel at once: a click here helps the ritual of this station
	local name, caster = DR.RitualBusy(myStation())
	if name and caster and caster ~= W.myKey then return name end
	return nil
end

-- How many helpers have clicked the portal of the ritual for this customer.
local function helpers(name)
	local c = name and findName(name)
	local n = 0
	for _ in pairs(type(c) == "table" and type(c.helps) == "table" and c.helps or {}) do n = n + 1 end
	return n
end

local function helpSeen()
	local o = opts()
	return o.helpSeen ~= nil and o.helpSeen ~= "" and o.helpSeen == W.Build()
end

-- A portal click never shows as a cast with the summoning spell's own id: that one is mine, also while I could be
-- helping another Warlock of the crew (only a hidden spell id leaves it open). DR.TakesNext off: helping is helping.
local function theirs(spellID)
	return helping() ~= nil and (num(spellID) ~= DR.RITUAL_ID or call("TakesNext") ~= true)
end

W.On("UNIT_SPELLCAST_SENT", function(unit, target, _, spellID)
	if not mine(unit) or theirs(spellID) or not isRitual(spellID) then return end
	target = str(target)
	if target then
		DR.castSent = { name = target, at = now() }
		-- 2.3.0: this window targets a rider for the summon
		local c = findName(target)
		if c and mode() ~= "raid" then
			W.Fire("DRIVE_RITUAL", c.name, "t", { mine = true, key = c.key, rider = c.name, caster = W.myKey,
				ride = c.wuberRide or c.rideId })
		end
	end
end)

-- The key of a crew Warlock with Wuber behind a party or raid unit, else nil.
local function partyLock(unit)
	local u = plain(unit)
	if type(u) ~= "string" or not (u:match("^party%d+$") or u:match("^raid%d+$")) then return nil end
	local name = W.UnitName(u)
	local key = name and W.Key(name)
	local m = key and call("CrewEntry", key)
	if not m or m.role ~= "lock" or call("IsPlainSummoner", key) == true then return nil end
	return key
end

-- true: this CAST is not followed, the rider is being summoned by the other Warlock already.
function DR.SameRider(c, from, mine, t)
	if c.state ~= "summoning" or not c.caster or c.caster == from or not crewed() or t - (num(c.castAt) or 0) >= 6 or portalOver(c) then return false end
	if from > c.caster then
		if mine then DR.cast, two.yielded = nil, t end -- (begin() has just set it) mine is the one too many: my button goes on
		return true
	end
	local cast = DR.cast
	if c.caster == W.myKey and cast and cast.name and W.Key(cast.name) == c.key then DR.cast, two.yielded = nil, t end
	return false
end

function DR.CastOther(key, c)
	for _, x in pairs(DR.customers or {}) do
		if type(x) == "table" and x ~= c and x.state == "summoning" and x.caster == key and crewed() and not portalOver(x) then x.goneCast = x.castAt end
	end
end

-- A CAST was heard (Drive.Queue): from now on the message says who is being summoned.
function DR.CastHeard(key) two.starting[key] = nil end

-- My own portal that a cast starting now falls on: still open, or closed by that very cast (the game may tell its end first, and
-- two clicks this window heard of have it down as done by then). Not one whose Soul Shard has gone: that summon was done.
local function castUnder()
	local cast = DR.cast
	if not cast then
		cast = two.closed
		local had, mid = cast and num(cast.shards), cast and num(cast.shardsMid)
		if not (had and mid and mid >= had) then return nil end -- (the shards cannot tell)
	end
	if not (cast.channel and cast.name) or shardProof(cast) then return nil end
	if (cast.stopped or cast == two.closed) and now() - cast.stopAt >= 0.5 then return nil end
	return cast
end

W.On("UNIT_SPELLCAST_START", function(unit, guid, spellID)
	if not mine(unit) and num(spellID) == DR.RITUAL_ID then wayStart(unit) end
	if mine(unit) and not theirs(spellID) and isRitual(spellID) then
		local cast = crewed() and castUnder()
		if cast then
			-- cast again over my own open portal (the button never does that): does that rider still get the summon?
			two.last = nil -- (it was not done: this is no cast after it)
			fact("over")
			two.watch[#two.watch + 1] = { kind = "overGot", at = cast.at, riders = { W.Key(cast.name) } }
		end
		begin(guid, false)
	elseif not mine(unit) and num(spellID) == DR.RITUAL_ID and crewed() and partyLock(unit) then
		local target = W.UnitName(plain(unit) .. "target")
		over[partyLock(unit)] = nil -- (a new cast: what ended before it is not this one, whichever word came first)
		two.starting[partyLock(unit)] = { at = now(), rider = target and findName(target) and W.Key(target) or nil }
		call("Changed")
	elseif not mine(unit) and DR.OnPartySpellcast then
		DR.OnPartySpellcast("UNIT_SPELLCAST_START", unit, guid, spellID)
	end
end)

-- A channel of this character's own spell (Drain Soul, Arcane Missiles...): not a portal click.
-- Only when the client shows the spell id; the ritual itself always counts as a click.
local function ownChannel(spellID)
	local id = num(spellID)
	if not id or id == DR.RITUAL_ID then return false end
	local known = rawget(_G, "IsPlayerSpell") or rawget(_G, "IsSpellKnown")
	if type(known) ~= "function" then return false end
	local ok, yes = pcall(known, id)
	return ok and plain(yes) == true and not isRitual(id)
end

---------------------------------------------------------------------------
-- A summoner without Wuber (2.1): the runner's window watches their party/raid unit
---------------------------------------------------------------------------

local watching = {} -- [summoner key] = { name, channel, stopped }: their ritual, seen from here
DR.watching = watching

-- The key and unit of a crew summoner without Wuber, when this window is the runner.
local function plainCaster(unit)
	local u = plain(unit)
	if type(u) ~= "string" or not (u:match("^party%d+$") or u:match("^raid%d+$")) then return nil end
	local name = W.UnitName(u)
	local key = name and W.Key(name)
	if not key or key == W.myKey or not (DR.IsPlainSummoner and DR.IsPlainSummoner(key)) then return nil end
	if not (DR.RunnerWindow and DR.RunnerWindow()) then return nil end
	return key, u
end

-- Whom they summon: the rider the runner asked them for, else their target.
local function plainTarget(key, unit)
	local cl = calls[key]
	if cl and now() - cl.at < 90 then return cl.name end
	local tn = W.UnitName(unit .. "target")
	if not tn then return nil end
	local c = findName(tn)
	if c then return c.name end
	return mode() == "raid" and tn or nil
end

local function plainStart(unit, spellID)
	local key, u = plainCaster(unit)
	if not key or watching[key] then return end
	if num(spellID) then
		if not isRitual(spellID) then return end
	elseif not (calls[key] and now() - calls[key].at < 90) then
		return -- the spell is hidden: only right after we asked them
	end
	local name = plainTarget(key, u)
	if not name then return end
	watching[key] = { name = name, channel = now() }
	calls[key] = nil
	if mode() == "raid" then
		-- the call click was the claim; this says their channel started (A's CH)
		local claimed
		for _, r in ipairs(raidRows()) do
			if type(r) == "table" and r.claimedBy == key and W.Key(r.name) == W.Key(name) then claimed = true end
		end
		if not claimed then call("Do", "CAST", name, key) end
		call("Do", "CH", name, key)
	else
		call("Do", "CAST", name, key)
	end
	call("Changed")
end

-- Their channel ended: held 2 s or more (or a helper said they clicked) = the summon went.
local function plainStop(unit)
	local key = plainCaster(unit)
	local wt = key and watching[key]
	if not wt or wt.stopped then return end
	wt.stopped = true
	local held = now() - wt.channel
	W.After(1, function()
		if watching[key] ~= wt then return end
		watching[key] = nil
		call("Do", "END", wt.name, (helpers(wt.name) >= 1 or held >= 2) and 1 or 0, key)
		call("Changed")
	end)
end

W.On("UNIT_SPELLCAST_CHANNEL_START", function(unit, guid, spellID)
	if not mine(unit) then
		if num(spellID) == DR.RITUAL_ID then wayPortal(unit) end
		local lock = num(spellID) == DR.RITUAL_ID and partyLock(unit)
		if lock then
			local rider
			for _, c in pairs(DR.customers or {}) do
				if type(c) == "table" and c.state == "summoning" and c.caster == lock then rider = c.key end
			end
			channelBegan(lock, rider)
		end
		if holdStart(unit, spellID) then return end
		plainStart(unit, spellID)
		return
	end
	local name = helping()
	if name then
		-- clicking a crew member's portal makes this character channel too (any class): the
		-- caster is told
		if ownChannel(spellID) then return end
		call("Do", "HELP", name)
		return
	end
	if not isRitual(spellID) then return end
	if not DR.cast and two.yielded and now() - two.yielded < 12 then return end -- (the one too many: its portal is nobody's)
	begin(guid, true)
	local cast = DR.cast
	if not (cast and cast.name and crewed()) then return end
	if cast.beside then fact("beside") end
	channelBegan(W.myKey, W.Key(cast.name))
	-- quick clickers close a portal in less than the second DR.CastWatch takes to count the shards
	W.After(0.5, function()
		if DR.cast == cast and not cast.stopped and cast.shardsMid == nil then cast.shardsMid = shardCount(cast.name) or false end
	end)
	-- "my portal is up", now and every few seconds: a window that missed the CAST still calls its clicker
	local first = true
	local function say()
		if DR.cast ~= cast or cast.stopped then return end
		if first or lineFree() then first = false call("Send", "CU", cast.name) W.After(5, say) else W.After(1, say) end
	end
	say()
end)

W.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, guid, spellID)
	if not mine(unit) then
		if DR.OnPartySpellcast then DR.OnPartySpellcast("UNIT_SPELLCAST_SUCCEEDED", unit, guid, spellID) end
		return
	end
	if not (not helping() and isRitual(spellID)) then return end
	if not DR.cast and two.yielded and now() - two.yielded < 12 then return end
	begin(guid, false)
	local cast = DR.cast
	-- a ritual that is one cast and no channel is over now
	W.After(1.5, function()
		if DR.cast == cast and cast and not cast.channel then finish(true) end
	end)
end)

W.On("UNIT_SPELLCAST_CHANNEL_STOP", function(unit, _, spellID)
	if not mine(unit) then
		wayPortal(unit, true)
		local u = plain(unit)
		local name = type(u) == "string" and (u:match("^party%d+$") or u:match("^raid%d+$")) and W.UnitName(u)
		local key = name and W.Key(name)
		if key and (not num(spellID) or isRitual(spellID)) and DR.CasterBusy(key) then
			over[key] = now()
			two.starting[key] = nil
			call("Changed")
		end
		holdStop(unit)
		plainStop(unit)
		return
	end
	local cast = DR.cast
	if not (cast and cast.channel) or cast.stopped then return end
	cast.stopAt = now()
	-- (2.7.0) the game said the ritual was interrupted: nothing was summoned, whoever had clicked
	if cast.broken then
		finish(false)
		return
	end
	if cast.holds then heldHelpers(cast, now()) end
	over[W.myKey] = cast.stopAt
	-- The channel is over. Did the summon go out, or was the ritual dropped? A helper who
	-- clicked the portal has said so (HELP): that settles it.
	-- (Another Warlock is at it too: their portal may have ended mine in this very moment, whoever had clicked. The Soul
	-- Shard tells, now, with the bag event, or in the second below.)
	-- One click alone never made a summon either (the caster moved, or a /reload): where the shards can be counted they decide.
	-- A shard gone mid-channel already went with the cast: the count proves nothing (shardProof), so the clicks decide there too.
	local had, mid = num(cast.shards), num(cast.shardsMid)
	local known = crewed() and had and mid and mid >= had
	local maybe = crewed() and othersCast(cast.stopAt) or known and helpers(cast.name) < (DR.CLICKERS or 2)
	if maybe and shardProof(cast) or not maybe and helpers(cast.name) >= 1 then
		finish(true)
		return
	end
	local held = now() - cast.channel
	cast.stopped = true
	-- "Take the next rider while one is on the way": the Soul Shard is already gone, or goes with the bag event that
	-- follows in the same moment (recorded in the game): proven, so the next rider need not wait for the second below
	if call("TakesNext") == true and mode() ~= "raid" then
		cast.quick = true
		if shardProof(cast) then
			finish(true)
			return
		end
	end
	W.After(1, function()
		if DR.cast ~= cast then return end
		if known or crewed() and cutBy(W.myKey, cast.stopAt) then
			-- no shard went: nothing was summoned (another portal ended mine, say), and this rider is next again. The count is
			-- hidden, or the shard went with the cast: the clicks decide.
			finish(shardProof(cast) or not known and helpers(cast.name) >= (DR.CLICKERS or 2))
		elseif helpers(cast.name) >= 1 then
			finish(true)
		elseif shardProof(cast) then
			-- 2.4: no helper was heard (two without Wuber who clicked within a moment of each other are never
			-- heard: a hold counts from 2 s), but the Soul Shard went while the channel ran: the summon went out
			finish(true)
		elseif helpSeen() and mode() ~= "raid" then -- raid HELPs never reach helpers(): fall back to held time
			-- this client does tell when a helper clicks, and none did: nothing was summoned
			finish(false)
		else
			-- never told: held for a while means the helpers clicked, dropped at once cancelled
			finish(held >= 2)
		end
	end)
end)

W.On("BAG_UPDATE_DELAYED", function()
	local cast = DR.cast
	if cast and cast.quick and call("TakesNext") == true and shardProof(cast) then finish(true) end
end)

local function failed(unit, guid, spellID)
	if not mine(unit) then return end
	local cast = DR.cast
	if not cast or cast.channel then return end
	guid = plain(guid)
	if cast.guid and guid and cast.guid ~= guid then return end -- another press during the cast
	if not isRitual(spellID) then return end
	finish(false)
end

-- My summon refused while another Warlock's portal is up: twice in a row and it is one at a time from here on. (Once can be
-- anything: a step, too little mana.) The rider never left the line.
local function refused(unit, guid, spellID)
	if not mine(unit) or not isRitual(spellID) or two.one or not crewed() then return end
	local cast, intent = DR.cast, DR.castIntent
	if cast and (cast.channel or (cast.guid and plain(guid) and cast.guid ~= plain(guid))) then return end -- another press during the cast
	if not cast and not (intent and now() - intent.at < 3) then return end
	if intent and intent.counted then return end
	if not othersCast() then return end
	if intent then intent.counted = true end
	two.misses = two.misses + 1
	fact("refused")
	if two.misses >= 2 then DR.BackToOne() end
end

W.On("UNIT_SPELLCAST_FAILED", function(unit, guid, spellID)
	refused(unit, guid, spellID)
	failed(unit, guid, spellID)
end)
W.On("UNIT_SPELLCAST_INTERRUPTED", function(unit, guid, spellID)
	if not mine(unit) and num(spellID) == DR.RITUAL_ID then
		wayBroken(unit)
		local key = partyLock(unit)
		if key and two.starting[key] then two.starting[key] = nil call("Changed") end
	end
	local cast = DR.cast
	if mine(unit) and cast and cast.channel then
		-- only this very cast's own id counts (another press during the channel carries another)
		if cast.guid and plain(guid) == cast.guid and isRitual(spellID) then cast.broken = true end
		return
	end
	failed(unit, guid, spellID)
end)

local function busyWith(fn)
	if type(fn) ~= "function" then return false end
	local ok, name = pcall(fn, "player")
	if not ok then return true end
	if type(issecretvalue) == "function" then
		local okS, hidden = pcall(issecretvalue, name)
		if not okS or hidden == true then return true end -- a hidden answer still counts as busy
	end
	return name ~= nil
end

-- Did this rider get a summon since `at`: the game showed the box (or its answer), or they are here.
local function gotSummon(key, at)
	local e, c = seen[key], DR.customers and DR.customers[key]
	if e and (e.st == "waiting" or e.st == "accepted" or e.st == "declined") and not e.first and num(e.at) and e.at >= at then return true end
	return type(c) == "table" and num(c.arrivedAt) ~= nil and c.arrivedAt >= at
end

-- The summons looked after for the counts: every rider of it got one -> counted; a minute and a half without -> not, and not
-- either once I cast on that rider again: a box from then on is the new summon's.
local function watchSummons(t)
	for i = #two.watch, 1, -1 do
		local x = two.watch[i]
		x.got = x.got or {}
		local all, again = true, false
		for n = 1, (x.kind == "twoGot" and 2 or 1) do
			local key = x.riders[n]
			local e = key and seen[key]
			if key and not x.got[key] and e and (num(e.cast) or x.at) > x.at then again = true
			elseif key and not x.got[key] and gotSummon(key, x.at) then x.got[key] = true end
			if not (key and x.got[key]) then all = false end
		end
		if all then fact(x.kind) end
		if all or again or t - x.at > 90 then table.remove(two.watch, i) end
	end
end

-- /wuber debug: the crew clickers counted here, and why this Warlock would click the other one's portal and not be offered the
-- next rider (the button's own reason; with no portal up, as if the other Warlock's were).
-- (people paste it: no name in it)
local WHY_DEBUG = { off = "the setting is off here", unheard = "the crew leader's settings were not heard yet",
	old = "the crew leader's Wuber is older than " .. WHY_VERSION }
local function whyLine()
	local _, caster = DR.RitualBusy(myStation())
	if caster == nil or caster == W.myKey then
		caster = nil
		for _, k in ipairs(call("CastOrder") or {}) do
			if k ~= W.myKey then caster = k break end
		end
	end
	local id, _, n = DR.PortalWhy(caster)
	local why
	if not W.IsWarlock() then why = "not a Warlock"
	elseif call("CantSummon", W.myKey) == true then why = "this Warlock does not know the summoning spell"
	elseif mode() == "raid" then why = "raid summons"
	elseif id == "off" then why = WHY_DEBUG.off
	elseif not caster then why = "no other Warlock in your crew"
	elseif id == "turn" and two.one then why = "this game takes one portal at a time"
	elseif id == "turn" then why = DR.PortalSpare(myStation()) and "nothing stands in the way" or "it is another Warlock's turn"
	else why = WHY_DEBUG[id] or call("PortalWhyLine", id) or "not known" end
	return ("Crew clickers counted here: %d. Why click and not the next rider: %s."):format(n, why)
end

-- /wuber debug: what the game did with two portals and with a cast right after the last one. Counts only, on this PC only.
function DR.PortalFactLines()
	local f = DR.PortalFacts()
	local function n(k) return num(f[k]) or 0 end
	return {
		("Cast beside another portal: %d went through, %d refused."):format(n("beside"), n("refused")),
		("Two portals open at once: %d, both riders got a summon: %d. First one ended by the second: %d."):format(n("two"), n("twoGot"), n("ended")),
		("Cast within 3 s of my last portal: %d, the rider before got it: %d. Cast over my own open portal: %d, that rider got it: %d."):format(n("next"), n("nextGot"), n("over"), n("overGot")),
		("Summon box shown before my portal closed: %d of %d."):format(n("early"), n("sum")),
		("Now: %s. Next rider setting: %s."):format(two.one and "one portal at a time" or "two portals allowed", call("TakesNext") == true and "on" or "off"),
		whyLine(),
	}
end

W.On("GROUP_ROSTER_UPDATE", function()
	if next(summonMarkers) == nil then return end
	if DR.SyncRoster then pcall(DR.SyncRoster) end
	pcall(sweepMarkers)
end)
W.On("GROUP_LEFT", function() pcall(sweepMarkers) end)
W.On("PLAYER_REGEN_ENABLED", function() if next(summonMarkers) ~= nil then pcall(sweepMarkers) end end)
W.Listen("DRIVE", function() pcall(sweepMarkers) end)
W.Listen("DRIVE_RAID", function() pcall(sweepRaidMarkers) end)
W.Listen("SETTINGS", function(k) if k == "drive" or k == "paused" then pcall(sweepMarkers) end end)
W.Listen("DRIVE_REMOVED", function(c)
	local rk = riderKey(c)
	if rk then pcall(clearSummonMarker, rk) end
end)
W.Listen("DRIVE_STATE", function(c)
	if type(c) == "table" and (c.state == "arrived" or c.state == "paid" or c.state == "done") then
		local rk = riderKey(c)
		if rk then pcall(markSummonDoneByKey, rk) end
	end
end)

-- Once a second: a ritual whose end the events did not tell.
function DR.CastWatch(t)
	t = t or now()
	call("SummonLook", t) -- 2.4: the game's word on each waiting rider's summon, once a second
	if next(summonMarkers) ~= nil then pcall(sweepMarkers) end
	if two.watch[1] then watchSummons(t) end
	for key, wt in pairs(watching) do
		-- a friend's ritual whose end we never saw (out of range): over after 330 s
		if t - wt.channel > 330 then
			watching[key] = nil
			call("Do", "END", wt.name, 0, key)
		end
	end
	local cast = DR.cast
	-- 2.4: the Soul Shard count a second or more into my channel (shardProof): still there, or gone with the cast
	if cast and cast.channel and not cast.stopped and cast.shardsMid == nil and t - cast.channel >= 1 then
		cast.shardsMid = shardCount(cast.name) or false
	end
	-- The crew says I am summoning somebody and I am not: a /reload ended my channel. They are next again.
	if not cast and crewed() then
		for _, c in pairs(DR.customers or {}) do
			if type(c) == "table" and c.state == "summoning" and c.caster == W.myKey then
				if two.ghost ~= c.key then two.ghost, two.ghostAt = c.key, t
				elseif t - two.ghostAt >= 2 then
					two.ghost = nil
					call("Do", "END", c.name, 0)
				end
				break
			end
		end
	end
	-- My portal is up and its rider has left the group: it can bring nobody, and the next rider need not wait for it.
	if cast and cast.channel and not cast.stopped and cast.name and crewed() and not DR.units[W.Key(cast.name) or ""] then
		cast.goneAt = cast.goneAt or t
		if t - cast.goneAt >= 2 then finish(false) return end
	end
	if not cast or t - cast.at < 3 then return end
	if t - cast.at > 330 then
		finish(false)
		return
	end
	if cast.stopped then return end -- its verdict is on the way
	if busyWith(UnitCastingInfo) or busyWith(UnitChannelInfo) then
		DR.castIdle = nil
		return
	end
	DR.castIdle = (DR.castIdle or 0) + 1
	if DR.castIdle >= 2 then finish(cast.channel ~= nil and t - cast.channel >= 2) end
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.CALL_AGAIN = CALL_AGAIN
Mod.CALLOUT_COOLDOWN = CALLOUT_COOLDOWN
Mod.COLORS = COLORS
Mod.HEIGHT = HEIGHT
Mod.MARKER_ORDER = MARKER_ORDER
Mod.SAY = SAY
Mod.VERB = VERB
Mod.WIDTH = WIDTH
Mod.btnDB = btnDB
Mod.call = call
Mod.calloutAt = calloutAt
Mod.calls = calls
Mod.due = due
Mod.isLeader = isLeader
Mod.mode = mode
Mod.money = money
Mod.myStation = myStation
Mod.now = now
Mod.opts = opts
Mod.raidTold = raidTold
Mod.ritualName = ritualName
Mod.settled = settled
Mod.short = short
Mod.sorted = sorted
Mod.state = state
Mod.str1 = str1
Mod.units = units
Mod.watching = watching
