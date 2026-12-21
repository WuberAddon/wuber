-- Wuber Lab (developer only, never ship): LayerProbe.lua - hands-off 60 s layer GUID & API probe.
-- Load order: after GameFacts7.lua, before Panel.lua (WuberLab.toc). New file: close the game fully and start it again once.
--
-- Why: docs/FIELD-NOTES-WOW-FOREVER.md 13.4 reports that from build 71037 creature GUIDs may no longer share a layer id
-- in serverID (part 3), while classic clients exposed zoneUID (part 5). This probe samples nearby non-player creatures
-- from "target", "mouseover", and nameplates for 60 s (at t=0 and every 3 s) with zero clicking, targeting, or sending,
-- records candidate zone/map/instance/group/build APIs verified in Blizzard 1.60.1.71037 docs, saves the completed run
-- to WuberLabDB.layerProbes (last 30 runs), and writes a one-line summary to WuberLabDB.facts["LAYERPROBE"].
--
-- No frame, event, or timer is created at addon load (Wuber's own tests load the Lab on every branch): event wiring
-- and timers start only when LayerProbe.Start() is called. Every WoW API call runs under pcall and L.IsSecret.
-- Exports: L.LayerProbe (LP), panel row "Layer probe", G.IDS entry "LAYERPROBE", opt-in Auto check row "layer_probe".

local _, L = ...

local LP = {}
L.LayerProbe = LP

local secret = L.IsSecret
local NOCALL = "no such call"
local MAX_RUNS = 30
local MAX_CREATURES = 60
local MAX_DETAIL_VALS = 6
local CREATURE_KINDS = { Creature = true, Vehicle = true, Pet = true, GameObject = true }

local S = {
	wired = false,
	sessionId = nil,
	loginKind = nil,
	run = nil,
	gen = 0,
	last = nil,
	lastLine = nil,
}

local function gfn(name) return rawget(_G, name) end
local function tfn(tname, name)
	local t = rawget(_G, tname)
	return type(t) == "table" and t[name] or nil
end
local function say(text)
	if L.Say then L.Say(text) else print(text) end
end
local function short(s, n)
	return tostring(s or ""):sub(1, n or 80)
end
local function pack(...)
	return { n = select("#", ...), ... }
end

local function isSecret(v)
	if type(secret) ~= "function" then return false end
	return secret(v) == true
end

-- call(fn, ...): { n, [1..n] } or nil, reason ("no such call" / "error: ...")
local function call(fn, ...)
	if type(fn) ~= "function" then return nil, NOCALL end
	local r = pack(pcall(fn, ...))
	if not r[1] then
		local okS, msg = pcall(tostring, r[2])
		return nil, "error: " .. short(okS and msg or "?", 100)
	end
	local out = { n = r.n - 1 }
	for i = 2, r.n do out[i - 1] = r[i] end
	return out
end

-- plainv(v): safe printable scalar (never a table/function/secret)
local function plainv(v)
	if isSecret(v) then return "secret" end
	if v == nil then return "nil" end
	local t = type(v)
	if t == "number" or t == "boolean" then return v end
	if t == "string" then return short(v, 64) end
	return t
end

local function firstVal(fn, ...)
	local r, why = call(fn, ...)
	if not r then return why end
	return plainv(r[1])
end

local function firstRawBool(fn, ...)
	local r = call(fn, ...)
	if not r or isSecret(r[1]) or type(r[1]) ~= "boolean" then return nil end
	return r[1]
end

local function splitDash(s)
	local parts = {}
	local pos = 1
	while true do
		local idx = s:find("-", pos, true)
		if not idx then
			parts[#parts + 1] = s:sub(pos)
			break
		end
		parts[#parts + 1] = s:sub(pos, idx - 1)
		pos = idx + 1
	end
	return parts
end

local function sortedKeys(set)
	local out = {}
	for k in pairs(set) do out[#out + 1] = tostring(k) end
	table.sort(out)
	return out
end

local function formatFieldSummary(label, vals)
	local n = #vals
	if n == 0 then return label .. " NONE" end
	local shown = {}
	for i = 1, math.min(n, MAX_DETAIL_VALS) do shown[#shown + 1] = vals[i] end
	local body = table.concat(shown, ", ") .. (n > MAX_DETAIL_VALS and ", ..." or "")
	return string.format("%s %s (%d: %s)", label, n == 1 and "SAME" or "DIFFERENT", n, body)
end

---------------------------------------------------------------------------
-- Pure testable functions: ParseGUID and Verdict
---------------------------------------------------------------------------

-- Parses a WoW GUID safely:
--   secret value -> { secret = true }
--   nil / non-string / empty -> nil
--   Creature/Vehicle/Pet/GameObject 7-part: <kind>-0-<serverID>-<instanceID>-<zoneUID>-<npcID>-<spawnUID>
--   Player 3-part: Player-<serverID>-<hex>
function LP.ParseGUID(guid)
	if isSecret(guid) then return { secret = true } end
	if type(guid) ~= "string" or guid == "" then return nil end
	local parts = splitDash(guid)
	local kind = parts[1] or ""
	if kind == "Player" and #parts == 3 then
		return {
			kind = "Player",
			parts = parts,
			serverId = parts[2],
			instanceId = nil,
			zoneUid = nil,
			npcId = nil,
			spawnUid = nil,
			oldTrickField = nil,
		}
	end
	if CREATURE_KINDS[kind] and #parts == 7 then
		return {
			kind = kind,
			parts = parts,
			serverId = parts[3],
			instanceId = parts[4],
			zoneUid = parts[5],
			npcId = parts[6],
			spawnUid = parts[7],
			oldTrickField = parts[5],
		}
	end
	return {
		kind = kind ~= "" and kind or "Unknown",
		parts = parts,
		serverId = nil,
		instanceId = nil,
		zoneUid = nil,
		npcId = nil,
		spawnUid = nil,
		oldTrickField = nil,
	}
end

-- Verdict(creatures) -> verdict ("SAME" | "DIFFERENT" | "NO DATA"), detail, stats
-- Uses zoneUid (part 5, classic old trick) for SAME/DIFFERENT and also summarizes
-- serverId (part 3, Forever pre-71037 per FIELD-NOTES 13.4) and instanceId (part 4).
function LP.Verdict(creatures)
	local seenGuid = {}
	local count = 0
	local zoneSet, serverSet, instSet = {}, {}, {}
	local zoneCount = 0
	local singleZone, singleServer, singleInst

	for _, c in ipairs(type(creatures) == "table" and creatures or {}) do
		if type(c) == "table" and not isSecret(c) and c.secret ~= true then
			local g = c.guid
			local dup = false
			if not isSecret(g) and type(g) == "string" and g ~= "" then
				if seenGuid[g] then dup = true else seenGuid[g] = true end
			end
			if not dup then
				count = count + 1
				local z = not isSecret(c.zoneUid) and type(c.zoneUid) == "string" and c.zoneUid ~= "" and c.zoneUid or nil
				local sv = not isSecret(c.serverId) and type(c.serverId) == "string" and c.serverId ~= "" and c.serverId or nil
				local ins = not isSecret(c.instanceId) and type(c.instanceId) == "string" and c.instanceId ~= "" and c.instanceId or nil
				if (z == nil or sv == nil or ins == nil) and not isSecret(g) and type(g) == "string" and g ~= "" then
					local parsed = LP.ParseGUID(g)
					if parsed and not parsed.secret then
						if z == nil and type(parsed.zoneUid) == "string" and parsed.zoneUid ~= "" then z = parsed.zoneUid end
						if sv == nil and type(parsed.serverId) == "string" and parsed.serverId ~= "" then sv = parsed.serverId end
						if ins == nil and type(parsed.instanceId) == "string" and parsed.instanceId ~= "" then ins = parsed.instanceId end
					end
				end
				if z then
					zoneSet[z] = true
					zoneCount = zoneCount + 1
					singleZone = z
				end
				if sv then serverSet[sv] = true; singleServer = sv end
				if ins then instSet[ins] = true; singleInst = ins end
			end
		end
	end

	local zoneUids = sortedKeys(zoneSet)
	local serverIds = sortedKeys(serverSet)
	local instanceIds = sortedKeys(instSet)
	local stats = {
		count = count,
		zoneCount = zoneCount,
		zoneUids = zoneUids,
		serverIds = serverIds,
		instanceIds = instanceIds,
	}

	if count == 0 then
		return "NO DATA", "0 non-secret creatures seen; cannot compare", stats
	end
	if count == 1 then
		return "NO DATA", string.format(
			"only 1 non-secret creature seen (zoneUid=%s, serverId=%s, instanceId=%s); need >= 2 to compare",
			tostring(singleZone or "nil"),
			tostring(singleServer or "nil"),
			tostring(singleInst or "nil")
		), stats
	end
	if zoneCount < 2 then
		return "NO DATA", string.format(
			"%d creatures seen but only %d had a readable zoneUid; cannot compare",
			count, zoneCount
		), stats
	end

	local verdict = (#zoneUids == 1) and "SAME" or "DIFFERENT"
	local detail = string.format(
		"%d creatures: %s; %s; %s",
		count,
		formatFieldSummary("zoneUid", zoneUids),
		formatFieldSummary("serverId", serverIds),
		formatFieldSummary("instanceId", instanceIds)
	)
	return verdict, detail, stats
end

---------------------------------------------------------------------------
-- Session tracking (no load-time frames, events, or timers)
---------------------------------------------------------------------------

local function ensureDB()
	local db = L.db
	if type(db) ~= "table" and type(L.InitDB) == "function" then
		local ok, res = pcall(L.InitDB)
		if ok and type(res) == "table" then db = res end
	end
	if type(db) ~= "table" then
		db = rawget(_G, "WuberLabDB")
		if type(db) ~= "table" then
			db = { v = 1, chars = {} }
			_G.WuberLabDB = db
		end
	end
	return db
end

local function ensureSessionId(db)
	if S.sessionId then return S.sessionId end
	local seq = (tonumber(db and db.layerProbeSeq) or 0) + 1
	if type(db) == "table" then db.layerProbeSeq = seq end
	local ep = math.floor(tonumber(L.Epoch and L.Epoch() or 0) or 0)
	local ms = math.floor((tonumber(L.Now and L.Now() or 0) or 0) * 1000)
	S.sessionId = string.format("s%d-%d-%d", seq, ep, ms)
	return S.sessionId
end

-- Reads Log.lua's existing PLAYER_ENTERING_WORLD timeline line for this session
-- without registering any event at addon load.
local function detectLoginKind(override)
	if override == "login" or override == "reload" or override == "unknown" then return override end
	if S.loginKind == "login" or S.loginKind == "reload" then return S.loginKind end
	local lines
	local c = type(L.Char) == "function" and L.Char() or nil
	if type(c) == "table" and type(c.lines) == "table" then
		lines = c.lines
	elseif type(L.Tail) == "function" then
		lines = L.Tail(600)
	end
	if type(lines) ~= "table" then return "unknown" end
	local stopAt = math.max(1, #lines - 2000)
	for i = #lines, stopAt, -1 do
		local entry = lines[i]
		if type(entry) == "string" then
			local kind, text = entry:match("^[^|]*|[^|]*|([^|]*)|(.*)$")
			if kind == "ev" then
				local li, lr = text:match("^PLAYER_ENTERING_WORLD login=(%S+) reload=(%S+)")
				if lr == "true" then return "reload" end
				if li == "true" and lr == "false" then return "login" end
			elseif kind == "login" then
				return "unknown"
			end
		end
	end
	return "unknown"
end

local function wire()
	if S.wired then return end
	S.wired = true
	if type(L.On) == "function" then
		L.On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
			if isSecret(isReload) or isSecret(isLogin) then return end
			if isReload == true then
				S.loginKind = "reload"
			elseif isLogin == true and isReload == false then
				S.loginKind = "login"
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Candidate API & group snapshots (verified in Blizzard 1.60.1.71037 docs)
---------------------------------------------------------------------------

local function enumPhaseReasonName(v)
	local en = rawget(_G, "Enum")
	local pr = type(en) == "table" and type(en.PhaseReason) == "table" and en.PhaseReason or nil
	if not pr or type(v) ~= "number" then return nil end
	for k, n in pairs(pr) do
		if n == v then return tostring(k) end
	end
	return nil
end

local function safeBuildInfo()
	local r, why = call(gfn("GetBuildInfo"))
	if not r then return why, { status = why } end
	local info = {
		version = plainv(r[1]),
		build = plainv(r[2]),
		date = plainv(r[3]),
		toc = plainv(r[4]),
	}
	local text = string.format("%s (%s)", tostring(info.version), tostring(info.build))
	return text, info
end

local function safeMapInfo(mapId)
	if type(mapId) ~= "number" then return nil end
	local r, why = call(tfn("C_Map", "GetMapInfo"), mapId)
	if not r then return { status = why } end
	local info = r[1]
	if isSecret(info) then return "secret" end
	if type(info) ~= "table" then return plainv(info) end
	return {
		mapID = plainv(info.mapID),
		name = plainv(info.name),
		parentMapID = plainv(info.parentMapID),
		mapType = plainv(info.mapType),
	}
end

local function safeInstanceInfo()
	local r, why = call(gfn("GetInstanceInfo"))
	if not r then return why end
	return {
		name = plainv(r[1]),
		instanceType = plainv(r[2]),
		difficultyID = plainv(r[3]),
		difficultyName = plainv(r[4]),
		maxPlayers = plainv(r[5]),
		dynamicDifficulty = plainv(r[6]),
		isDynamic = plainv(r[7]),
		instanceID = plainv(r[8]),
		instanceMapID = plainv(r[8]),
		instanceGroupSize = plainv(r[9]),
		lfgDungeonID = plainv(r[10]),
	}
end

local function safePvpInfo()
	local fn = tfn("C_PvP", "GetZonePVPInfo") or gfn("GetZonePVPInfo")
	local r, why = call(fn)
	if not r then return why end
	return {
		pvpType = plainv(r[1]),
		isSubZonePvP = plainv(r[2]),
		factionName = plainv(r[3]),
	}
end

local function safePlayerGuidFields()
	local r, why = call(gfn("UnitGUID"), "player")
	if not r then return nil, { status = why } end
	local parsed = LP.ParseGUID(r[1])
	if not parsed then return nil, { status = "nil" } end
	if parsed.secret then return "secret", { secret = true } end
	return parsed.serverId, { kind = parsed.kind, serverId = parsed.serverId }
end

local function groupUnits()
	local out = {}
	local n = firstVal(gfn("GetNumGroupMembers"))
	n = type(n) == "number" and n or 0
	if firstRawBool(gfn("IsInRaid")) == true then
		for i = 1, math.min(n, 40) do
			local u = "raid" .. i
			if firstRawBool(gfn("UnitIsUnit"), u, "player") ~= true then
				out[#out + 1] = u
			end
		end
	else
		for i = 1, math.min(math.max(n - 1, 0), 4) do
			out[#out + 1] = "party" .. i
		end
	end
	return out
end

local function snapshotGroup(inGroup)
	if not inGroup then return {} end
	local out = {}
	for _, u in ipairs(groupUnits()) do
		local entry = { unit = u }
		local gr, gwhy = call(gfn("UnitGUID"), u)
		if not gr then
			entry.guid = gwhy
		elseif isSecret(gr[1]) then
			entry.guid = "secret"
		else
			local parsed = LP.ParseGUID(gr[1])
			if parsed and not parsed.secret then
				-- Keep non-identifying parsed fields only (no playerUid or names).
				entry.guid = {
					kind = parsed.kind,
					serverId = parsed.serverId,
					instanceId = parsed.instanceId,
					zoneUid = parsed.zoneUid,
				}
			else
				entry.guid = "nil"
			end
		end

		local pr, pwhy = call(gfn("UnitPhaseReason"), u)
		if not pr then
			entry.phaseReason = pwhy
		else
			entry.phaseReason = plainv(pr[1])
			if not isSecret(pr[1]) and type(pr[1]) == "number" then
				entry.phaseReasonName = enumPhaseReasonName(pr[1])
			end
		end

		entry.visible = firstVal(gfn("UnitIsVisible"), u)
		entry.inPartyShard = firstVal(gfn("UnitInPartyShard"), u)
		entry.mapId = firstVal(tfn("C_Map", "GetBestMapForUnit"), u)
		entry.realmRelationship = firstVal(gfn("UnitRealmRelationship"), u)
		out[#out + 1] = entry
	end
	return out
end

local function captureContext()
	local buildText, buildInfo = safeBuildInfo()
	local mapId = firstVal(tfn("C_Map", "GetBestMapForUnit"), "player")
	local mapInfo = safeMapInfo(mapId)
	local zone = firstVal(gfn("GetZoneText"))
	local subzone = firstVal(gfn("GetSubZoneText"))
	local realZone = firstVal(gfn("GetRealZoneText"))
	local minimapZone = firstVal(gfn("GetMinimapZoneText"))
	local pvpInfo = safePvpInfo()
	local instance = safeInstanceInfo()
	local playerServerId, playerGuidInfo = safePlayerGuidFields()
	local inGroup = firstRawBool(gfn("IsInGroup")) == true
	local inRaid = firstRawBool(gfn("IsInRaid")) == true
	local groupSize = firstVal(gfn("GetNumGroupMembers"))
	if type(groupSize) ~= "number" then groupSize = 0 end
	local group = snapshotGroup(inGroup)
	local region = firstVal(gfn("GetCurrentRegion"))
	local serverTime = firstVal(gfn("GetServerTime"))
	local areaId = firstVal(gfn("GetAreaID"))

	local candidates = {
		["C_Map.GetBestMapForUnit"] = mapId,
		["C_Map.GetMapInfo"] = mapInfo or "nil",
		["GetZoneText"] = zone,
		["GetSubZoneText"] = subzone,
		["GetRealZoneText"] = realZone,
		["GetMinimapZoneText"] = minimapZone,
		["GetZonePVPInfo"] = pvpInfo,
		["GetInstanceInfo"] = instance,
		["UnitGUID_player"] = playerGuidInfo,
		["IsInGroup"] = firstVal(gfn("IsInGroup")),
		["IsInRaid"] = firstVal(gfn("IsInRaid")),
		["GetNumGroupMembers"] = groupSize,
		["GetBuildInfo"] = buildInfo,
		["GetCurrentRegion"] = region,
		["GetServerTime"] = serverTime,
		["GetAreaID"] = areaId,
		["C_NamePlate.GetNamePlates"] = (type(tfn("C_NamePlate", "GetNamePlates")) == "function") and "present" or NOCALL,
		["UnitPhaseReason"] = (type(gfn("UnitPhaseReason")) == "function") and "present" or NOCALL,
		["UnitInPartyShard"] = (type(gfn("UnitInPartyShard")) == "function") and "present" or NOCALL,
		["UnitRealmRelationship"] = (type(gfn("UnitRealmRelationship")) == "function") and "present" or NOCALL,
	}

	return {
		build = buildText,
		mapId = mapId,
		zone = zone,
		subzone = subzone,
		realZone = realZone,
		minimapZone = minimapZone,
		inGroup = inGroup,
		inRaid = inRaid,
		groupSize = groupSize,
		instance = instance,
		playerServerId = playerServerId,
		group = group,
		candidates = candidates,
	}
end

---------------------------------------------------------------------------
-- Hands-off creature sampler (target, mouseover, nameplates only)
---------------------------------------------------------------------------

local function addSource(list, source)
	for _, s in ipairs(list) do
		if s == source then return end
	end
	list[#list + 1] = source
end

local function recordCreatureUnit(run, unit, source, seenThisTick)
	if isSecret(unit) or type(unit) ~= "string" or unit == "" then return end
	if seenThisTick[unit] then
		local rec = seenThisTick[unit]
		if type(rec) == "table" then addSource(rec.sources, source) end
		return
	end
	seenThisTick[unit] = true

	if firstRawBool(gfn("UnitExists"), unit) ~= true then return end
	if firstRawBool(gfn("UnitIsPlayer"), unit) ~= false then return end

	local gr = call(gfn("UnitGUID"), unit)
	if not gr then return end
	local rawGuid = gr[1]
	if isSecret(rawGuid) then
		run.secretCount = run.secretCount + 1
		return
	end
	if type(rawGuid) ~= "string" or rawGuid == "" then return end

	local parsed = LP.ParseGUID(rawGuid)
	if not parsed or parsed.secret or not CREATURE_KINDS[parsed.kind] then return end
	if not parsed.zoneUid then return end

	local rec = run.byGuid[rawGuid]
	if not rec then
		if run.creatureCount >= MAX_CREATURES then
			run.overflowCount = run.overflowCount + 1
			return
		end
		rec = {
			guid = rawGuid,
			parts = parsed.parts,
			kind = parsed.kind,
			npcId = parsed.npcId,
			zoneUid = parsed.zoneUid,
			serverId = parsed.serverId,
			instanceId = parsed.instanceId,
			spawnUid = parsed.spawnUid,
			sources = { source },
			seen = 1,
		}
		run.byGuid[rawGuid] = rec
		run.creatures[#run.creatures + 1] = rec
		run.creatureCount = run.creatureCount + 1
	else
		addSource(rec.sources, source)
		rec.seen = rec.seen + 1
	end
	seenThisTick[unit] = rec
end

local function sampleOnce(run)
	local seenThisTick = {}
	recordCreatureUnit(run, "target", "target", seenThisTick)
	recordCreatureUnit(run, "mouseover", "mouseover", seenThisTick)

	local npFn = tfn("C_NamePlate", "GetNamePlates")
	if type(npFn) == "function" then
		local r = call(npFn)
		local list = r and r[1]
		if not isSecret(list) and type(list) == "table" then
			for i = 1, math.min(#list, 80) do
				local plate = list[i]
				if not isSecret(plate) and type(plate) == "table" then
					local forbidden = false
					local okIsF, isFFn = pcall(function() return plate.IsForbidden end)
					if not okIsF or isSecret(isFFn) then
						forbidden = true
					elseif type(isFFn) == "function" then
						local okF, valF = pcall(isFFn, plate)
						if not okF or isSecret(valF) or valF == true then forbidden = true end
					end
					if not forbidden then
						-- Only read unit token; never read nameplate geometry.
						local okTok, tok = pcall(function() return plate.namePlateUnitToken end)
						if not okTok or isSecret(tok) or type(tok) ~= "string" or tok == "" then
							local okUf, uf = pcall(function() return plate.UnitFrame end)
							if okUf and not isSecret(uf) and type(uf) == "table" then
								local okU, u = pcall(function() return uf.unit end)
								if okU and not isSecret(u) and type(u) == "string" and u ~= "" then
									tok = u
								else
									tok = nil
								end
							else
								tok = nil
							end
						end
						if type(tok) == "string" and tok ~= "" then
							recordCreatureUnit(run, tok, "nameplate", seenThisTick)
						end
					end
				end
			end
		end
	end

	for i = 1, 40 do
		recordCreatureUnit(run, "nameplate" .. i, "nameplate", seenThisTick)
	end

	-- Refresh group state during the run; retain grouped snapshot if player was in a group at any point.
	local ig = firstRawBool(gfn("IsInGroup")) == true
	local ir = firstRawBool(gfn("IsInRaid")) == true
	local gs = firstVal(gfn("GetNumGroupMembers"))
	gs = type(gs) == "number" and gs or 0
	if ig or ir or not run.inGroup then
		run.inGroup = ig
		run.inRaid = ir
		run.groupSize = gs
		run.group = snapshotGroup(ig or ir)
	end

	run.samples = run.samples + 1
end

local function finishRun(run)
	if S.run == run then S.run = nil end
	run.gen = -1

	run.candidates.secretCreatures = run.secretCount
	run.candidates.samples = run.samples
	run.candidates.overflowCreatures = run.overflowCount

	local verdict, detail, stats = LP.Verdict(run.creatures)
	local endedAt = math.floor(tonumber(L.Epoch and L.Epoch() or 0) or 0)
	local entry = {
		v = 1,
		sessionId = run.sessionId,
		loginKind = run.loginKind,
		startedAt = run.startedAt,
		endedAt = endedAt,
		duration = run.duration,
		build = run.build,
		mapId = run.mapId,
		zone = run.zone,
		subzone = run.subzone,
		realZone = run.realZone,
		minimapZone = run.minimapZone,
		inGroup = run.inGroup,
		inRaid = run.inRaid,
		groupSize = run.groupSize,
		instance = run.instance,
		playerServerId = run.playerServerId,
		group = run.group,
		creatures = run.creatures,
		verdict = verdict,
		verdictDetail = detail,
		candidates = run.candidates,
	}

	local db = ensureDB()
	if type(db.layerProbes) ~= "table" then db.layerProbes = {} end
	db.layerProbes[#db.layerProbes + 1] = entry
	while #db.layerProbes > MAX_RUNS do table.remove(db.layerProbes, 1) end

	local oneLine = string.format(
		"%s (%s; %d samples, %d secret, map=%s zone=%s group=%s)",
		verdict,
		detail,
		run.samples,
		run.secretCount,
		tostring(entry.mapId),
		tostring(entry.zone),
		entry.inGroup and tostring(entry.groupSize) or "solo"
	)

	local summary = {
		v = 1,
		sessionId = entry.sessionId,
		loginKind = entry.loginKind,
		startedAt = entry.startedAt,
		endedAt = entry.endedAt,
		duration = entry.duration,
		mapId = entry.mapId,
		zone = entry.zone,
		subzone = entry.subzone,
		inGroup = entry.inGroup,
		groupSize = entry.groupSize,
		playerServerId = entry.playerServerId,
		creatureCount = #entry.creatures,
		secretCount = run.secretCount,
		samples = run.samples,
		verdict = verdict,
		verdictDetail = detail,
		zoneUids = stats.zoneUids,
		serverIds = stats.serverIds,
		instanceIds = stats.instanceIds,
	}

	local G = L.GameFacts
	if type(G) == "table" and type(G.Put) == "function" then
		G.Put("LAYERPROBE", oneLine, summary)
	end
	if run.fromAuto and L.photo and type(L.Log) == "function" then
		L.Log("auto", "LAYERPROBE: " .. oneLine)
	end

	S.last = entry
	S.lastLine = oneLine
	say("Layer probe: " .. oneLine)
	return entry, oneLine
end

function LP.Running()
	return S.run ~= nil
end

function LP.IsAuto()
	return S.run ~= nil and S.run.fromAuto == true
end

function LP.State()
	return S
end

function LP.Stop(reason)
	local run = S.run
	if not run then return false end
	S.run = nil
	run.gen = -1
	say("Layer probe stopped" .. (reason and (": " .. tostring(reason)) or "") .. ".")
	return true
end

function LP.Start(opts)
	if S.run then
		say("Layer probe is already running (/lab layerprobe stop).")
		return false, "already running"
	end
	opts = type(opts) == "table" and opts or {}
	wire()

	local duration = tonumber(opts.duration) or 60
	if duration < 0 then duration = 0 end
	local interval = tonumber(opts.interval) or 3
	if interval < 0.1 then interval = 0.1 end

	local db = ensureDB()
	local ctx = captureContext()
	S.gen = S.gen + 1
	local gen = S.gen

	local run = {
		gen = gen,
		fromAuto = opts.fromAuto == true,
		sessionId = ensureSessionId(db),
		loginKind = detectLoginKind(opts.loginKind),
		startedAt = math.floor(tonumber(L.Epoch and L.Epoch() or 0) or 0),
		startedNow = L.Now(),
		duration = duration,
		interval = interval,
		samples = 0,
		secretCount = 0,
		creatureCount = 0,
		overflowCount = 0,
		byGuid = {},
		creatures = {},
		build = ctx.build,
		mapId = ctx.mapId,
		zone = ctx.zone,
		subzone = ctx.subzone,
		realZone = ctx.realZone,
		minimapZone = ctx.minimapZone,
		inGroup = ctx.inGroup,
		inRaid = ctx.inRaid,
		groupSize = ctx.groupSize,
		instance = ctx.instance,
		playerServerId = ctx.playerServerId,
		group = ctx.group,
		candidates = ctx.candidates,
	}
	S.run = run
	S.last = nil
	S.lastLine = nil

	if duration > 0 then
		say(string.format("Layer probe started (%d s hands off, sampling every %.1f s). Sends nothing.", duration, interval))
	end

	sampleOnce(run)

	if duration <= 0 then
		finishRun(run)
		return true
	end

	local function tick()
		if S.run ~= run or run.gen ~= gen then return end
		if run.fromAuto and type(L.AutoRunning) == "function" and not L.AutoRunning() then
			LP.Stop("auto check stopped")
			return
		end
		sampleOnce(run)
		local elapsed = L.Now() - run.startedNow
		if elapsed >= duration - 0.001 then
			finishRun(run)
			return
		end
		local remaining = duration - elapsed
		local delay = math.min(interval, remaining)
		if delay <= 0.001 then
			finishRun(run)
			return
		end
		L.After(delay, tick)
	end

	L.After(math.min(interval, duration), tick)
	return true
end

function LP.Slash(rest)
	local a = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if a == "stop" or a == "off" then
		if not LP.Stop("/lab layerprobe stop") then
			say("Layer probe is not running.")
		end
	elseif a == "status" then
		if S.run then
			local elapsed = math.floor(math.max(0, (L.Now() - S.run.startedNow)) + 0.5)
			say(string.format("Layer probe running (%ds / %ds, %d samples).", elapsed, S.run.duration, S.run.samples))
		elseif S.lastLine then
			say("Layer probe last: " .. tostring(S.lastLine))
		else
			say("Layer probe: not run yet.")
		end
	else
		LP.Start()
	end
end

---------------------------------------------------------------------------
-- Registration: Game facts panel, G.IDS, and opt-in Auto check screen
---------------------------------------------------------------------------

local G = L.GameFacts
if type(G) == "table" then
	if type(G.PANEL) == "table" then
		local row = {
			"Layer probe",
			"Stand still for 60 s (hands off). Reads nearby creature GUIDs from target, mouseover and nameplates plus group phase and zone APIs every 3 s. Never targets, clicks or sends anything.",
			function() return LP.Start() end,
		}
		local at = #G.PANEL + 1
		for i, r in ipairs(G.PANEL) do
			if r[1] == "Show the answers" then at = i break end
		end
		table.insert(G.PANEL, at, row)
	end
	if type(G.IDS) == "table" then
		G.IDS[#G.IDS + 1] = { "LAYERPROBE", "Layer probe (creature GUIDs & phase)", "moment", "not run yet (press Layer probe or /lab layerprobe)" }
	end
end

if type(L.AUTO_SCREENS) == "table" then
	L.AUTO_SCREENS[#L.AUTO_SCREENS + 1] = {
		id = "layer_probe",
		title = "Layer probe",
		side = "rider",
		auto = true,
		optIn = true,
		noWin = true,
		only = "folded",
		wait = 0.1,
		maxWait = 70,
		duration = 60,
		run = function()
			local okStart, why = LP.Start({ duration = 60, interval = 3, fromAuto = true })
			if not okStart then return tostring(why or "could not start") end
			return true
		end,
		ready = function()
			return not LP.Running()
		end,
		verify = function()
			local line = S.lastLine or "NO DATA (layer probe did not finish)"
			return "info", line
		end,
	}
end
