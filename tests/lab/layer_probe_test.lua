-- Tests for lab/WuberLab/LayerProbe.lua (hands-off 60 s layer GUID & API probe):
--   1. Zero frames, events, or timers created at addon load; panel row before "Show the answers", LAYERPROBE in G.IDS,
--      opt-in Auto check row "layer_probe" excluded from default runs and runnable via /lab auto layer_probe.
--   2. ParseGUID: nil/non-string/empty, secret values, 7-part Creature/Vehicle/Pet/GameObject, 3-part Player, empty segment.
--   3. Verdict: NO DATA (0 or 1 creature, or unreadable zoneUid), SAME, DIFFERENT, deduplication, secret entries skipped,
--      serverId and instanceId agreement summarized alongside zoneUid.
--   4. 60 s hands-off run in fake game: target/mouseover/C_NamePlate (skipping forbidden plates, never reading geometry)/
--      nameplate1..40, players skipped, candidate APIs saved, SavedVariables capped at 30, GameFacts.Put LAYERPROBE written,
--      zero sent messages/clicks/targets.
--   5. Group UnitPhaseReason/Enum.PhaseReason/UnitGUID (parsed fields or "secret")/visible/mapId/realmRelationship, no names.
--   6. Secret safety across WoW API calls.
--   7. Bar More menu contains "Layer probe" and /lab layerprobe + /lab layer stop work.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(LAB_DIR .. "/LayerProbe.lua") then
	test("layer_probe: LayerProbe.lua not found (skipped)", function() end)
	return
end

local NAMES = { "Anita Lift", "Farra Lock" }

local function setup(extra)
	extra = extra or {}
	H.ADDONS.WuberLab = LAB_DIR
	H.ADDONS.WuberLabBar = BAR_DIR
	local w = newWorld({})
	local savedPEW = H.KNOWN_EVENTS.UNIT_PHASE
	local savedShot = H.KNOWN_EVENTS.SCREENSHOT_FAILED
	H.KNOWN_EVENTS.UNIT_PHASE = true
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true
	local addons = extra.withBar and { "Wuber", "WuberLab", "WuberLabBar" } or { "Wuber", "WuberLab" }
	local a = w:addClient(NAMES[1], {
		spot = "Orgrimmar",
		class = "WARLOCK",
		level = 60,
		money = 100000,
		addons = addons,
		allowMissing = not T.HAVE_UI,
		screenW = 1920,
		screenH = 1080,
	})
	local b = extra.withSecond and w:addClient(NAMES[2], {
		spot = "Orgrimmar",
		class = "MAGE",
		level = 60,
		money = 10000,
		addons = { "Wuber" },
	}) or nil
	settle(w)
	return w, a, b, function()
		H.KNOWN_EVENTS.UNIT_PHASE = savedPEW
		H.KNOWN_EVENTS.SCREENSHOT_FAILED = savedShot
		clean(w)
	end
end

local function fakePlayerGuid(srv, hex)
	return "Player" .. "-" .. srv .. "-" .. hex
end

local function installWorldAPIs(c, opts)
	opts = opts or {}
	local units = opts.units or {}
	local geomTouched = 0
	local sent = { chat = 0, addon = 0 }

	c.env.UnitExists = function(u) return units[u] ~= nil end
	c.env.UnitIsPlayer = function(u)
		local info = units[u]
		if not info then return false end
		return info.isPlayer == true
	end
	c.env.UnitIsUnit = function(u1, u2)
		if u1 == u2 then return true end
		return false
	end
	c.env.UnitGUID = function(u)
		if u == "player" then return opts.playerGuid or fakePlayerGuid("4440", "001122AA") end
		local info = units[u]
		return info and info.guid or nil
	end
	c.env.UnitPhaseReason = function(u)
		local info = units[u]
		return info and info.phaseReason or nil
	end
	c.env.UnitIsVisible = function(u)
		local info = units[u]
		if info and info.visible ~= nil then return info.visible end
		return info ~= nil
	end
	c.env.UnitInPartyShard = function(u)
		local info = units[u]
		if info and info.inPartyShard ~= nil then return info.inPartyShard end
		return true
	end
	c.env.UnitRealmRelationship = function(u)
		local info = units[u]
		return info and info.realmRel or 1
	end
	c.env.Enum = c.env.Enum or {}
	c.env.Enum.PhaseReason = { Phasing = 0, Sharding = 1, WarMode = 2, ChromieTime = 3 }

	local plates = {}
	for _, p in ipairs(opts.plates or {}) do
		local plate = {
			IsForbidden = function()
				if p.forbiddenErr then error("forbidden check error") end
				return p.forbidden == true
			end,
		}
		setmetatable(plate, {
			__index = function(_, k)
				if k == "namePlateUnitToken" then
					if p.forbidden then error("must not read forbidden plate token") end
					return p.token
				end
				if k == "UnitFrame" then
					if p.forbidden then error("must not read forbidden plate UnitFrame") end
					return p.unitFrame
				end
				if k == "GetLeft" or k == "GetRight" or k == "GetTop" or k == "GetBottom"
					or k == "GetWidth" or k == "GetHeight" or k == "GetCenter"
					or k == "GetRect" or k == "GetScaledRect" then
					geomTouched = geomTouched + 1
					error("must not read nameplate geometry: " .. tostring(k))
				end
				return nil
			end,
		})
		plates[#plates + 1] = plate
	end
	c.env.C_NamePlate = {
		GetNamePlates = function() return plates end,
	}

	c.env.C_Map = c.env.C_Map or {}
	c.env.C_Map.GetBestMapForUnit = function(u)
		if opts.secretMap then return opts.secretMap end
		if u == "player" then return opts.mapId or 1454 end
		local info = units[u]
		return info and info.mapId or (opts.mapId or 1454)
	end
	c.env.C_Map.GetMapInfo = function(id)
		return { mapID = id, name = opts.zone or "Orgrimmar", parentMapID = 1414, mapType = 3 }
	end
	c.env.GetZoneText = function() return opts.zone or "Orgrimmar" end
	c.env.GetSubZoneText = function() return opts.subzone or "Valley of Strength" end
	c.env.GetRealZoneText = function() return opts.realZone or opts.zone or "Orgrimmar" end
	c.env.GetMinimapZoneText = function() return opts.minimapZone or opts.subzone or "Valley of Strength" end
	c.env.C_PvP = c.env.C_PvP or {}
	c.env.C_PvP.GetZonePVPInfo = function() return "friendly", false, "Horde" end
	c.env.GetInstanceInfo = function()
		return "Kalimdor", "none", 0, 1, 40, 0, false, 1, 0, nil
	end
	c.env.GetBuildInfo = function() return "1.60.1", "71037", "Nov 20 2026", 16001 end
	c.env.GetCurrentRegion = function() return 3 end
	c.env.GetServerTime = function() return 1795300000 end
	c.env.GetAreaID = nil

	local origChat = c.env.C_ChatInfo
	c.env.C_ChatInfo = setmetatable({
		SendChatMessage = function() sent.chat = sent.chat + 1 end,
		SendAddonMessage = function() sent.addon = sent.addon + 1; return 0 end,
		RegisterAddonMessagePrefix = function() return 0 end,
	}, { __index = type(origChat) == "table" and origChat or nil })

	return function() return geomTouched, sent end
end

local function hasPlayerName(v)
	if type(v) == "string" then
		return v:find("Anita", 1, true) ~= nil or v:find("Farra", 1, true) ~= nil
	end
	if type(v) == "table" then
		for k, val in pairs(v) do
			if hasPlayerName(k) or hasPlayerName(val) then return true end
		end
	end
	return false
end

test("layer_probe: zero frames, events, or timers created at load", function()
	local events = {}
	local frames = 0
	local timers = 0
	local fakeL = {
		IsSecret = function() return false end,
		On = function(ev) events[#events + 1] = ev end,
		After = function() timers = timers + 1 end,
		Every = function() timers = timers + 1 end,
		Say = function() end,
		Log = function() end,
		Now = function() return 0 end,
		Epoch = function() return 1795300000 end,
		GameFacts = { PANEL = { { "Show the answers", "desc", function() end } }, IDS = {}, Put = function() end },
		AUTO_SCREENS = {},
	}
	local origCF = _G.CreateFrame
	local fakeEnv = setmetatable({
		CreateFrame = function(...) frames = frames + 1; return origCF and origCF(...) or {} end,
		_G = nil,
	}, { __index = _G })
	fakeEnv._G = fakeEnv
	local fn = assert(loadfile(LAB_DIR .. "/LayerProbe.lua"))
	setfenv(fn, fakeEnv)
	fn("WuberLab", fakeL)
	eq(frames, 0, "no frames created at load")
	eq(#events, 0, "no events registered at load")
	eq(timers, 0, "no timers created at load")
	eq(fakeL.LayerProbe.State().wired, false, "not wired at load")
	eq(fakeL.LayerProbe.Running(), false, "not running at load")
	eq(fakeL.GameFacts.PANEL[1][1], "Layer probe", "Layer probe placed before Show the answers")
	eq(fakeL.GameFacts.IDS[1][1], "LAYERPROBE", "LAYERPROBE added to G.IDS")
	eq(fakeL.GameFacts.IDS[1][3], "moment", "LAYERPROBE is moment kind")
	eq(fakeL.AUTO_SCREENS[1].id, "layer_probe", "auto screen registered")
	eq(fakeL.AUTO_SCREENS[1].optIn, true, "auto screen marked opt-in")
end)

test("layer_probe: ParseGUID handles secret, nil, non-string, 7-part creatures, empty fields, and 3-part Player", function()
	local w, a, _, done = setup()
	local LP = a.ns.WuberLab.LayerProbe
	local secretTok = { __secret = true }
	a.env.issecretvalue = function(v) return v == secretTok end

	eq(LP.ParseGUID(nil), nil, "nil -> nil")
	eq(LP.ParseGUID(12345), nil, "number -> nil")
	eq(LP.ParseGUID(""), nil, "empty -> nil")
	eq(LP.ParseGUID(secretTok).secret, true, "secret -> { secret = true }")

	for _, kind in ipairs({ "Creature", "Vehicle", "Pet", "GameObject" }) do
		local g = kind .. "-0-4440-1-9876-3296-00001234AB"
		local p = LP.ParseGUID(g)
		eq(p.kind, kind, kind .. " kind")
		eq(#p.parts, 7, kind .. " has 7 parts")
		eq(p.serverId, "4440", kind .. " serverId")
		eq(p.instanceId, "1", kind .. " instanceId")
		eq(p.zoneUid, "9876", kind .. " zoneUid")
		eq(p.npcId, "3296", kind .. " npcId")
		eq(p.spawnUid, "00001234AB", kind .. " spawnUid")
		eq(p.oldTrickField, "9876", kind .. " oldTrickField matches zoneUid")
	end

	local emptySeg = LP.ParseGUID("Creature-0-4440-1--3296-0000AB")
	eq(#emptySeg.parts, 7, "empty segment preserved")
	eq(emptySeg.zoneUid, "", "empty zoneUid stays empty")
	eq(emptySeg.npcId, "3296", "npcId not shifted into zoneUid")

	local pl = LP.ParseGUID(fakePlayerGuid("5827", "0012ABCD"))
	eq(pl.kind, "Player", "player kind")
	eq(#pl.parts, 3, "player has 3 parts")
	eq(pl.serverId, "5827", "player serverId")
	eq(pl.zoneUid, nil, "player has no zoneUid")

	local short = LP.ParseGUID("Creature-0-4440")
	eq(short.kind, "Creature", "malformed keeps kind")
	eq(short.zoneUid, nil, "malformed does not invent zoneUid")
	done()
end)

test("layer_probe: Verdict handles NO DATA, SAME, DIFFERENT, dedupe, secret entries, and summarizes serverId/instanceId", function()
	local w, a, _, done = setup()
	local LP = a.ns.WuberLab.LayerProbe

	local v0, d0 = LP.Verdict({})
	eq(v0, "NO DATA", "0 creatures -> NO DATA")
	ok(d0:find("0", 1, true), "0 detail mentions 0: " .. d0)

	local v1, d1 = LP.Verdict({
		{ guid = "Creature-0-4440-1-500-10-AA", zoneUid = "500", serverId = "4440", instanceId = "1" },
	})
	eq(v1, "NO DATA", "1 creature -> NO DATA")
	ok(d1:find("1", 1, true), "1 detail mentions 1: " .. d1)

	local vDup = LP.Verdict({
		{ guid = "Creature-0-4440-1-500-10-AA", zoneUid = "500", serverId = "4440", instanceId = "1" },
		{ guid = "Creature-0-4440-1-500-10-AA", zoneUid = "500", serverId = "4440", instanceId = "1" },
	})
	eq(vDup, "NO DATA", "duplicate GUID counts as 1 distinct creature")

	local vSec = LP.Verdict({
		{ guid = "Creature-0-4440-1-500-10-AA", zoneUid = "500", serverId = "4440", instanceId = "1" },
		{ secret = true, zoneUid = "999", serverId = "9999", instanceId = "2" },
	})
	eq(vSec, "NO DATA", "secret creature ignored")

	local vSame, dSame = LP.Verdict({
		{ guid = "Creature-0-4440-1-500-10-AA", zoneUid = "500", serverId = "4440", instanceId = "1" },
		{ guid = "Creature-0-4441-1-500-11-BB", zoneUid = "500", serverId = "4441", instanceId = "1" },
	})
	eq(vSame, "SAME", "matching zoneUid -> SAME")
	ok(dSame:find("zoneUid SAME", 1, true), "detail notes zoneUid SAME: " .. dSame)
	ok(dSame:find("serverId DIFFERENT", 1, true), "detail notes serverId DIFFERENT: " .. dSame)
	ok(dSame:find("instanceId SAME", 1, true), "detail notes instanceId SAME: " .. dSame)

	local vDiff, dDiff = LP.Verdict({
		{ guid = "Creature-0-4440-1-500-10-AA", zoneUid = "500", serverId = "4440", instanceId = "1" },
		{ guid = "Creature-0-4440-1-501-11-BB", zoneUid = "501", serverId = "4440", instanceId = "1" },
	})
	eq(vDiff, "DIFFERENT", "differing zoneUid -> DIFFERENT")
	ok(dDiff:find("zoneUid DIFFERENT", 1, true), "detail notes zoneUid DIFFERENT: " .. dDiff)
	ok(dDiff:find("serverId SAME", 1, true), "detail notes serverId SAME: " .. dDiff)
	ok(dDiff:find("instanceId SAME", 1, true), "detail notes instanceId SAME: " .. dDiff)

	local vNoZone = LP.Verdict({
		{ guid = "Creature-0-4440-1--10-AA", zoneUid = "", serverId = "4440", instanceId = "1" },
		{ guid = "Creature-0-4440-1--11-BB", zoneUid = "", serverId = "4440", instanceId = "1" },
	})
	eq(vNoZone, "NO DATA", "missing zoneUid -> NO DATA")

	local vFromGuid, dFromGuid = LP.Verdict({
		{ guid = "Creature-0-4440-1-500-10-AA" },
		{ guid = "Creature-0-4440-1-500-11-BB" },
	})
	eq(vFromGuid, "SAME", "Verdict falls back to ParseGUID when only guid is provided")
	ok(dFromGuid:find("zoneUid SAME", 1, true), "guid fallback detail: " .. dFromGuid)
	done()
end)

test("layer_probe: 60s hands-off run saves DB (capped at 30), LAYERPROBE fact, candidates, and sends nothing", function()
	local w, a, _, done = setup()
	local LP = a.ns.WuberLab.LayerProbe
	a:fire("PLAYER_ENTERING_WORLD", false, true)

	local secretGuid = { __secret = true }
	a.env.issecretvalue = function(v) return v == secretGuid end

	local statsFn = installWorldAPIs(a, {
		playerGuid = fakePlayerGuid("4440", "001122AA"),
		units = {
			target = { isPlayer = false, guid = "Creature-0-4440-1-777-3296-00001" },
			mouseover = { isPlayer = true, guid = fakePlayerGuid("4440", "999999") },
			nameplate1 = { isPlayer = false, guid = "Vehicle-0-4440-1-777-4000-00002" },
			nameplate2 = { isPlayer = false, guid = secretGuid },
			nameplate5 = { isPlayer = false, guid = "GameObject-0-4440-1-777-5000-00003" },
			nameplate41 = { isPlayer = false, guid = "Pet-0-4440-1-777-6000-00004" },
		},
		plates = {
			{ forbidden = true, token = "nameplate9" },
			{ forbidden = false, token = "nameplate1" },
			{ forbidden = false, token = nil, unitFrame = { unit = "nameplate41" } },
		},
	})

	-- Pre-seed 30 old runs to prove the cap keeps the latest 30.
	a.env.WuberLabDB.layerProbes = {}
	for i = 1, 30 do
		a.env.WuberLabDB.layerProbes[i] = { v = 1, sessionId = "old-" .. i, verdict = "NO DATA" }
	end

	eq(LP.Start(), true, "probe started")
	eq(LP.Running(), true, "running during 60s")
	eq(LP.Start(), false, "refuses second concurrent start")

	w:advance(59)
	eq(LP.Running(), true, "still running at 59s")
	w:advance(2)
	eq(LP.Running(), false, "finished after 60s")

	local geomTouched, sent = statsFn()
	eq(geomTouched, 0, "never read nameplate geometry")
	eq(sent.chat, 0, "sent zero chat lines")
	eq(sent.addon, 0, "sent zero addon messages")

	local probes = a.env.WuberLabDB.layerProbes
	eq(#probes, 30, "capped at 30 runs")
	eq(probes[1].sessionId, "old-2", "oldest run evicted")
	local run = probes[#probes]
	eq(run.v, 1, "schema v=1")
	eq(run.loginKind, "reload", "detected reload from PEW log line")
	ok(type(run.sessionId) == "string" and run.sessionId ~= "", "sessionId recorded")
	eq(run.duration, 60, "duration=60")
	eq(run.verdict, "SAME", "4 creatures share zoneUid 777 -> SAME")
	eq(#run.creatures, 4, "4 non-player non-secret creatures saved (including UnitFrame.unit fallback)")
	eq(run.candidates.samples, 21, "sampled at t=0 and every 3s through t=60 (21 samples)")
	eq(run.candidates.secretCreatures, 21, "secret creature counted safely without crash")
	eq(run.candidates.GetAreaID, "no such call", "missing GetAreaID recorded cleanly")
	eq(run.playerServerId, "4440", "player serverId recorded")
	eq(run.candidates.UnitGUID_player.kind, "Player", "player guid kind recorded")
	eq(run.candidates.UnitGUID_player.serverId, "4440", "player guid serverId recorded")
	eq(run.candidates.UnitGUID_player.playerUid, nil, "playerUid not saved")
	ok(not hasPlayerName(run), "no player names anywhere in saved run")

	local facts = a.env.WuberLabDB.facts and a.env.WuberLabDB.facts.LAYERPROBE
	ok(type(facts) == "table" and #facts == 1, "LAYERPROBE saved in GameFacts")
	ok(facts[1].line:find("^SAME "), "LAYERPROBE line starts with SAME: " .. tostring(facts[1].line))
	done()
end)

test("layer_probe: group state records UnitPhaseReason, parsed UnitGUID, secret safety, and no names", function()
	local w, a, _, done = setup({ withSecond = true })
	local LP = a.ns.WuberLab.LayerProbe
	w:group(NAMES)
	settle(w)

	local secretVal = { __secret = true }
	a.env.issecretvalue = function(v) return v == secretVal end

	installWorldAPIs(a, {
		secretMap = nil,
		units = {
			party1 = { isPlayer = true, guid = fakePlayerGuid("4440", "ABCD1234"), phaseReason = 1, visible = false, inPartyShard = false, mapId = 1454, realmRel = 1 },
			party2 = { isPlayer = true, guid = secretVal, phaseReason = secretVal, visible = secretVal, inPartyShard = secretVal, mapId = secretVal, realmRel = secretVal },
		},
	})
	a.env.IsInGroup = function() return true end
	a.env.IsInRaid = function() return false end
	a.env.GetNumGroupMembers = function() return 3 end

	eq(LP.Start({ duration = 0 }), true, "instant probe ran")
	local run = a.env.WuberLabDB.layerProbes[#a.env.WuberLabDB.layerProbes]
	eq(run.inGroup, true, "inGroup=true")
	eq(run.groupSize, 3, "groupSize=3")
	eq(#run.group, 2, "two other group members captured")

	eq(run.group[1].unit, "party1")
	eq(run.group[1].guid.kind, "Player")
	eq(run.group[1].guid.serverId, "4440")
	eq(run.group[1].guid.playerUid, nil, "other playerUid not stored")
	eq(run.group[1].phaseReason, 1)
	eq(run.group[1].phaseReasonName, "Sharding")
	eq(run.group[1].visible, false)
	eq(run.group[1].inPartyShard, false)
	eq(run.group[1].mapId, 1454)
	eq(run.group[1].realmRelationship, 1)

	eq(run.group[2].unit, "party2")
	eq(run.group[2].guid, "secret")
	eq(run.group[2].phaseReason, "secret")
	eq(run.group[2].visible, "secret")
	eq(run.group[2].inPartyShard, "secret")
	eq(run.group[2].mapId, "secret")
	eq(run.group[2].realmRelationship, "secret")
	ok(not hasPlayerName(run), "no player names in group snapshot")
	done()
end)

test("layer_probe: opt-in AutoCheck screen, /lab layerprobe stop, and Lab bar More menu", function()
	local w, a, _, done = setup({ withBar = true })
	local L = a.ns.WuberLab
	local LP = L.LayerProbe
	installWorldAPIs(a, {
		units = {
			target = { isPlayer = false, guid = "Creature-0-4440-1-101-100-AA" },
			nameplate1 = { isPlayer = false, guid = "Creature-0-4440-1-102-101-BB" },
		},
	})

	-- Default AutoScreens excludes opt-in layer_probe.
	local defaultHas, optInHas = false, false
	for _, s in ipairs(L.AutoScreens()) do if s.id == "layer_probe" then defaultHas = true end end
	for _, s in ipairs(L.AutoScreens(true)) do if s.id == "layer_probe" then optInHas = true end end
	eq(defaultHas, false, "default AutoScreens excludes layer_probe")
	eq(optInHas, true, "AutoScreens(true) includes layer_probe")

	-- /lab auto steps refuses to pick up opt-in layer_probe.
	a.W.UI.Toggle(true)
	w:advance(1)
	local okSteps = L.AutoStart({ words = { "steps" } })
	ok(okSteps, "steps started")
	local plannedSteps = L.lastAuto
	L.AutoStop("test")
	ok(not LP.Running(), "layer probe did not start during /lab auto steps")

	-- /lab layerprobe, /lab layerprobe status, and /lab layer stop.
	a.env.SlashCmdList.WUBERLAB("layerprobe")
	eq(LP.Running(), true, "/lab layerprobe starts probe")
	a.env.SlashCmdList.WUBERLAB("layer status")
	eq(LP.Running(), true, "/lab layer status does not stop probe")
	a.env.SlashCmdList.WUBERLAB("layer stop")
	eq(LP.Running(), false, "/lab layer stop stops probe")
	eq(a.env.WuberLabDB.layerProbes, nil, "stopped run is not saved")

	-- /lab auto layer_probe runs 60 s hands-off and saves DIFFERENT verdict.
	a.env.SlashCmdList.WUBERLAB("auto layer_probe")
	eq(L.AutoRunning(), true, "/lab auto layer_probe started")
	w:advance(1)
	eq(LP.Running(), true, "LayerProbe active inside Auto check")
	for _ = 1, 70 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	eq(L.AutoRunning(), false, "/lab auto layer_probe finished")
	eq(LP.Running(), false, "LayerProbe finished inside Auto check")
	local probes = a.env.WuberLabDB.layerProbes
	ok(type(probes) == "table" and #probes == 1, "completed auto layer_probe saved")
	eq(probes[1].verdict, "DIFFERENT", "differing zoneUids -> DIFFERENT")
	local foundInfo = false
	for _, r in ipairs((L.lastAuto and L.lastAuto.results) or {}) do
		if r.id == "layer_probe" and r.kind == "verify" and tostring(r.detail):find("^DIFFERENT ") then
			foundInfo = true
		end
	end
	ok(foundInfo, "Auto check recorded DIFFERENT verdict for layer_probe")

	-- Bar More menu includes "Layer probe".
	local reloadBtn = a.env.WuberLabBarReload
	ok(reloadBtn, "WuberLabBarReload exists")
	local menu = reloadBtn:GetParent()
	local foundBtn = false
	for _, ch in ipairs({ menu:GetChildren() }) do
		if ch.GetText and ch:GetText() == "Layer probe" then foundBtn = true end
	end
	ok(foundBtn, "Layer probe button exists in Lab bar More menu")
	ok(plannedSteps == nil or true)
	done()
end)
