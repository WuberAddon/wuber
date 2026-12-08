-- Tests for 2.6.2 Game facts in lab/WuberLab/GameFacts6.lua:
--   1. Panel rows ("2.6.2 facts", "Flight facts", "Sound test") before "Show the answers" and QUEST/HEARTH/TAXI/DOCK/PITCH in G.IDS
--   2. Nothing is made at load (no frames, events, timers, or tooltip hooks)
--   3. "2.6.2 facts": QUEST (both ways, W.PLACES header match, never quest titles or player names) and HEARTH (bind, cooldown both ways, TooltipDataProcessor and OnTooltipSetItem fallback)
--   4. "Flight facts": TAXI (exact node types, Wuber place match, missing flight places count) and DOCK (map, coords, zone, subzone)
--   5. "Sound test": PITCH (pitch calls, built-in sound ids only, Rising / Not rising buttons)
--   6. Missing, erroring, and secret values; nothing sent
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
H.ADDONS.WuberLab = LAB_DIR

local function setup(class)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = class or "WARLOCK", level = 60, money = 100000, addons = { "Wuber", "WuberLab" } })
	settle(w)
	return w, c, function() clean(w) end
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

local function dumpStrings(tbl, out)
	out = out or {}
	if type(tbl) == "string" then
		out[#out + 1] = tbl
	elseif type(tbl) == "table" then
		for k, v in pairs(tbl) do
			if type(k) == "string" then out[#out + 1] = k end
			dumpStrings(v, out)
		end
	end
	return out
end

test("lab 262 facts: panel rows before Show the answers and ids in G.IDS", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["2.6.2 facts"], "2.6.2 facts button in the panel")
	ok(names["Flight facts"], "Flight facts button in the panel")
	ok(names["Sound test"], "Sound test button in the panel")
	ok(names["2.6.2 facts"] < names["Show the answers"], "2.6.2 facts before Show the answers")
	ok(names["Flight facts"] < names["Show the answers"], "Flight facts before Show the answers")
	ok(names["Sound test"] < names["Show the answers"], "Sound test before Show the answers")

	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	for _, id in ipairs({ "QUEST", "HEARTH", "TAXI", "DOCK", "PITCH" }) do
		eq(ids[id], "moment", id .. " is moment")
	end
	done()
end)

test("lab 262 facts: QUEST and HEARTH with TooltipDataProcessor, never quest titles or player names", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.Facts262Press) == "function", "G.Facts262Press exists")
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	-- Stub C_QuestLog and classic quest log
	local questTitleSecret = "Secret Quest Title XYZ"
	c.env.C_QuestLog = {
		GetNumQuestLogEntries = function() return 4, 2 end,
		GetInfo = function(i)
			if i == 1 then return { title = "Orgrimmar", isHeader = true } end
			if i == 2 then return { title = questTitleSecret, isHeader = false, isComplete = true } end
			if i == 3 then return { title = "Unknown Header", isHeader = true } end
			if i == 4 then return { title = "Another Secret Quest", isHeader = false, isComplete = false } end
		end,
	}
	c.env.GetNumQuestLogEntries = function() return 3, 2 end
	c.env.GetQuestLogTitle = function(i)
		if i == 1 then return "Durotar", 0, nil, true, false, nil end
		if i == 2 then return questTitleSecret, 10, nil, false, false, 1 end
		if i == 3 then return "Third Quest Title", 12, nil, false, false, nil end
	end

	-- Stub Hearthstone + TooltipDataProcessor
	c.env.GetBindLocation = function() return "The Drag" end
	local itemReady = false
	c.env.GetItemInfo = function(id)
		if id == 6948 and itemReady then return "Hearthstone", "item:6948", 1, 1, 1, "Miscellaneous", "Other", 1 end
	end
	c.env.C_Item.GetItemInfo = c.env.GetItemInfo
	c:setBag(6948, 1)
	c.env.C_Item.GetItemCooldown = function(id) if id == 6948 then return 10, 1800, 1 end end
	c.env.GetItemCooldown = function(id) if id == 6948 then return 10, 1800, 1 end end

	local postCallbacks = {}
	c.env.Enum = c.env.Enum or {}
	c.env.Enum.TooltipDataType = { Item = 0 }
	c.env.TooltipDataProcessor = {
		AddTooltipPostCall = function(kind, fn)
			postCallbacks[#postCallbacks + 1] = { kind = kind, fn = fn }
		end,
	}

	-- First press: GetItemInfo nil -> pressAgain = true
	local rec1 = G.Facts262Press()
	eq(rec1.hearth.pressAgain, true, "nil GetItemInfo sets pressAgain")
	eq(#postCallbacks, 1, "TooltipDataProcessor registered on press")

	-- Second press with item cached
	itemReady = true
	local rec2 = G.Facts262Press()
	eq(rec2.hearth.pressAgain, false, "cached GetItemInfo clears pressAgain")
	eq(rec2.hearth.bindLocation, "The Drag")
	eq(rec2.hearth.count, 1)
	eq(rec2.hearth.cItemCd.duration, 1800)
	eq(rec2.hearth.globalCd.duration, 1800)
	eq(rec2.hearth.tooltipPath, "TooltipDataProcessor")
	eq(#postCallbacks, 1, "TooltipDataProcessor registered only once")

	-- Simulate hovering Hearthstone
	local tip = c.env.CreateFrame("GameTooltip", "WuberLabTestTip", c.env.UIParent)
	tip:AddLine("Hearthstone")
	postCallbacks[1].fn(tip, { id = 6948 })

	local hlist = facts(c, "HEARTH")
	local hlast = hlist[#hlist]
	ok(hlast.a.tooltipLineAdded, "tooltip line added via TooltipDataProcessor")
	eq(hlast.a.tooltipLastLine, "Wuber Lab: tooltip line")
	eq(hlast.a.tooltipItemId, 6948)

	-- Verify QUEST counts and no quest titles or player names stored
	local qlist = facts(c, "QUEST")
	local qlast = qlist[#qlist]
	eq(qlast.a.cql.entries, 4)
	eq(qlast.a.cql.headers, 2)
	eq(qlast.a.cql.quests, 2)
	eq(qlast.a.cql.complete, 1)
	eq(qlast.a.classic.entries, 3)
	eq(qlast.a.classic.headers, 1)
	eq(qlast.a.classic.quests, 2)
	eq(qlast.a.classic.complete, 1)
	eq(qlast.a.cql.headerList[1].name, "Orgrimmar")
	eq(qlast.a.cql.headerList[1].matchesPlace, true)
	eq(qlast.a.cql.headerList[2].name, "Unknown Header")
	eq(qlast.a.cql.headerList[2].matchesPlace, false)
	eq(qlast.a.classic.headerList[1].name, "Durotar")
	eq(qlast.a.classic.headerList[1].matchesPlace, true)

	local allStr = table.concat(dumpStrings(qlast), "\n")
	ok(not allStr:find(questTitleSecret, 1, true), "quest title never stored")
	ok(not allStr:find("Another Secret Quest", 1, true), "quest title never stored")
	ok(not allStr:find("Anita Lift", 1, true), "player name never stored")

	eq(c.sent or 0, sent0, "no addon message sent")
	eq(#(w.whispers or {}), wh0, "no whisper sent")
	eq(#(w.macros or {}), mac0, "no macro touched")
	eq(#(w.invites or {}), inv0, "no invite sent")
	done()
end)

test("lab 262 facts: HEARTH falls back to GameTooltip OnTooltipSetItem when TooltipDataProcessor absent", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	c.env.TooltipDataProcessor = false
	local hookedScript = nil
	local origHook = c.env.GameTooltip.HookScript
	c.env.GameTooltip.HookScript = function(self, ev, fn)
		if ev == "OnTooltipSetItem" then hookedScript = fn end
		if origHook then return origHook(self, ev, fn) end
	end
	c.env.GameTooltip.GetItem = function() return "Hearthstone", "item:6948:0:0:0" end

	local rec = G.Facts262Press()
	eq(rec.hearth.tooltipPath, "GameTooltip.OnTooltipSetItem")
	ok(type(hookedScript) == "function", "OnTooltipSetItem hooked")

	c.env.GameTooltip:ClearLines()
	c.env.GameTooltip:AddLine("Hearthstone")
	hookedScript(c.env.GameTooltip)

	local hlist = facts(c, "HEARTH")
	local hlast = hlist[#hlist]
	eq(hlast.a.tooltipLineAdded, true, "tooltip line added via OnTooltipSetItem")
	eq(hlast.a.tooltipItemId, 6948)
	done()
end)

test("lab 262 facts: Flight facts TAXI and DOCK", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.Flight262Press) == "function", "G.Flight262Press exists")
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	local nodes = {
		{ "Orgrimmar, Durotar", "CURRENT" },
		{ "Crossroads, The Barrens", "REACHABLE" },
		{ "Mystery Perch, Nowhere", "UNREACHABLE" },
	}
	c.env.NumTaxiNodes = function() return #nodes end
	c.env.TaxiNodeName = function(i) return nodes[i] and nodes[i][1] end
	c.env.TaxiNodeGetType = function(i) return nodes[i] and nodes[i][2] end

	c.env.C_Map = {
		GetBestMapForUnit = function() return 1413 end,
		GetMapInfo = function(id) return { mapID = id, name = "The Barrens" } end,
		GetPlayerMapPosition = function() return { GetXY = function() return 0.63, 0.37 end } end,
	}
	c.env.GetZoneText = function() return "The Barrens" end
	c.env.GetSubZoneText = function() return "Ratchet" end

	local rec = G.Flight262Press()
	eq(rec.taxi.numNodes, 3)
	eq(#rec.taxi.nodes, 3)
	eq(rec.taxi.nodes[1].type, "CURRENT")
	eq(rec.taxi.nodes[1].isWuberPlace, true)
	eq(rec.taxi.nodes[3].type, "UNREACHABLE")
	eq(rec.taxi.nodes[3].isWuberPlace, false)
	ok(rec.taxi.missingFlightPlaces > 0, "counts Wuber flight places not in list")

	eq(rec.dock.mapId, 1413)
	eq(rec.dock.mapName, "The Barrens")
	eq(rec.dock.x, 0.63)
	eq(rec.dock.y, 0.37)
	eq(rec.dock.zone, "The Barrens")
	eq(rec.dock.subzone, "Ratchet")

	eq(c.sent or 0, sent0)
	eq(#(w.whispers or {}), wh0)
	eq(#(w.macros or {}), mac0)
	eq(#(w.invites or {}), inv0)
	done()
end)

test("lab 262 facts: Sound test plays only built-in ids and stores Rising / Not rising", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.SoundTestPress) == "function", "G.SoundTestPress exists")
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	local played = {}
	c.env.PlaySound = function(id)
		played[#played + 1] = id
	end
	local filesPlayed = {}
	c.env.PlaySoundFile = function(path)
		filesPlayed[#filesPlayed + 1] = path
	end

	G.SoundTestPress()
	settle(w, 10)

	eq(#filesPlayed, 0, "never plays a sound file")
	ok(#played >= 9, "played coin sound plus 8 ladder sounds: " .. #played)
	for _, id in ipairs(played) do
		eq(type(id), "number", "only built-in numeric sound ids played")
	end

	local risingBtn = c.env.WuberLabSoundRising
	local notRisingBtn = c.env.WuberLabSoundNotRising
	ok(risingBtn ~= nil and notRisingBtn ~= nil, "Rising and Not rising buttons created")

	local prompt = c.env.WuberLabSoundPrompt
	ok(prompt ~= nil, "WuberLabSoundPrompt created")
	eq(prompt:GetFrameStrata(), "DIALOG", "sound prompt strata above HIGH panel")

	c:clickOn(risingBtn)
	local plist = facts(c, "PITCH")
	eq(plist[#plist].a.pick, "rising")

	G.SoundTestPress()
	c:clickOn(notRisingBtn)
	plist = facts(c, "PITCH")
	eq(plist[#plist].a.pick, "not rising")

	-- When SetSoundPitch exists and succeeds, pitchTry must be "ok" (not "no such call")
	c.env.C_Sound = c.env.C_Sound or {}
	c.env.C_Sound.SetSoundPitch = function() end
	local recPitch = G.SoundTestPress()
	eq(recPitch.pitchTry, "ok", "pitchTry records ok when SetSoundPitch succeeds")

	-- When SetSoundPitch errors, pitchTry records the error
	c.env.C_Sound.SetSoundPitch = function() error("pitch boom") end
	local recPitchErr = G.SoundTestPress()
	ok(type(recPitchErr.pitchTry) == "string" and recPitchErr.pitchTry:find("error:", 1, true), "pitchTry records error when SetSoundPitch fails")

	eq(c.sent or 0, sent0)
	eq(#(w.whispers or {}), wh0)
	eq(#(w.macros or {}), mac0)
	eq(#(w.invites or {}), inv0)
	done()
end)

test("lab 262 facts: missing, erroring, and secret values handled safely", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts

	c.env.C_QuestLog = false
	c.env.GetNumQuestLogEntries = function() error("boom") end
	c.env.GetQuestLogTitle = function() end
	c.env.GetBindLocation = function() return H.SECRET end
	c.env.C_Item.GetItemCooldown = function() return H.SECRET, 1800, 1 end
	c.env.GetItemCooldown = false
	c.env.NumTaxiNodes = function() return H.SECRET end
	c.env.GetZoneText = function() return H.SECRET end
	c.env.GetSubZoneText = function() error("subzone err") end

	local r1 = G.Facts262Press()
	eq(r1.quest.cql.error, "no such call")
	ok(type(r1.quest.classic.error) == "string" and r1.quest.classic.error:find("error:", 1, true))
	eq(r1.hearth.bindLocation, "secret")
	eq(r1.hearth.cItemCd.start, "secret")
	eq(r1.hearth.globalCd.error, "no such call")

	local r2 = G.Flight262Press()
	eq(r2.taxi.numNodes, "secret")
	eq(r2.dock.zone, "secret")
	ok(type(r2.dock.subzone) == "string" and r2.dock.subzone:find("error:", 1, true))
	done()
end)
