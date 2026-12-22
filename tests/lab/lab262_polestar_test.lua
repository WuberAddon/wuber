-- Tests for 2.6.2 Polestar check in lab/WuberLab/GameFacts6.lua:
--   1. Panel row ("Polestar check") before "Show the answers", POLESTAR in G.IDS, nothing made at load
--   2. Polestar absent -> "Polestar not loaded", no calls on _G.Polestar
--   3. API.version == 2 or missing Compat.IsQuestReadyForTurnIn -> no quest/Codex calls
--   4. Codex.IsLoaded() false -> Codex.Quest/Npc/Object NEVER called, nothing loaded, BuildGuide never called
--   5. Codex.IsLoaded() true -> end={}, non-table spawns, string/NaN x, Era spawn (f="e"), wrong-side NPC,
--      percent 0 and 100, percent-to-fraction (50.5 -> 0.505), W.PlaceAt mapping, BuildGuide never called
--   6. In combat -> "skipped, in combat", no Polestar call
--   7. pcall error and ADDON_ACTION_BLOCKED counted; no player name or quest title stored
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
H.ADDONS.WuberLab = LAB_DIR

local function setup(opts)
	opts = opts or {}
	local w = newWorld({})
	local c = w:addClient("Anita Lift", {
		spot = opts.spot or "Orgrimmar",
		class = "WARLOCK",
		level = 60,
		money = 100000,
		faction = opts.faction or "Horde",
		addons = { "Wuber", "WuberLab" },
	})
	settle(w)
	return w, c, function() clean(w) end
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

local function findButtonIn(frame, label)
	if not frame or type(frame.GetChildren) ~= "function" then return nil end
	for _, child in ipairs({ frame:GetChildren() }) do
		if (not child.GetObjectType or child:GetObjectType() == "Button") and type(child.GetRegions) == "function" then
			for _, reg in ipairs({ child:GetRegions() }) do
				if reg.GetText and reg:GetText() == label then return child end
			end
		end
		local found = findButtonIn(child, label)
		if found then return found end
	end
	return nil
end

local function findPanelButton(c, label)
	c.ns.WuberLab.GameFacts.Open()
	local b = findButtonIn(c.env.WuberLabFactsPanel, label)
	if b then c:scrollIntoView(b) end -- the list is longer than its window: the player turns the wheel before the click
	return b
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

local function installAddonLoaded(c, loadedMap)
	c.env.C_AddOns = c.env.C_AddOns or {}
	c.env.C_AddOns.IsAddOnLoaded = function(name)
		return loadedMap[name] == true, loadedMap[name] == true
	end
	c.env.C_AddOns.GetAddOnMetadata = function(name, key)
		if name == "Polestar" and key == "Version" then return "0.4.3.1" end
		return nil
	end
end

test("lab 262 polestar: panel row before Show the answers, POLESTAR in G.IDS, nothing made at load", function()
	local _, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.PolestarTest) == "table" and G.PolestarTest.wired == false, "nothing wired at load")

	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["Polestar check"], "Polestar check button in the panel")
	ok(names["Polestar check"] < names["Show the answers"], "Polestar check before Show the answers")

	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.POLESTAR, "moment", "POLESTAR is moment")
	done()
end)

test("lab 262 polestar: absent Polestar stores Polestar not loaded and makes no call", function()
	local _, c, done = setup()
	installAddonLoaded(c, { Polestar = false })
	local touched = false
	c.env.Polestar = setmetatable({}, {
		__index = function() touched = true end,
	})

	local btn = findPanelButton(c, "Polestar check")
	ok(btn ~= nil, "Polestar check button found")
	c:clickOn(btn)

	eq(touched, false, "Polestar table not touched when addon not loaded")
	local list = facts(c, "POLESTAR")
	local last = list[#list]
	eq(last.line, "Polestar not loaded")
	eq(last.a.polestarLoaded, false)
	done()
end)

test("lab 262 polestar: API.version ~= 1 makes no quest or Codex calls", function()
	local _, c, done = setup()
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = true })
	local calls = { ready = 0, quest = 0, buildGuide = 0 }
	c.env.Polestar = {
		API = { version = 2 },
		Compat = {
			IsOnQuest = function() calls.ready = calls.ready + 1; return true end,
			IsQuestReadyForTurnIn = function() calls.ready = calls.ready + 1; return true end,
		},
		Codex = {
			IsLoaded = function() return true end,
			Quest = function() calls.quest = calls.quest + 1; return nil end,
		},
		Lookup = {
			BuildGuide = function() calls.buildGuide = calls.buildGuide + 1; return nil end,
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(calls.ready, 0, "Compat not called when API.version == 2")
	eq(calls.quest, 0, "Codex.Quest not called when API.version == 2")
	eq(calls.buildGuide, 0, "BuildGuide never called")
	local last = facts(c, "POLESTAR")[#facts(c, "POLESTAR")]
	eq(last.a.usable, false)
	eq(last.a.apiVersion, 2)
	done()
end)

test("lab 262 polestar: Codex.IsLoaded() false never calls Codex.Quest or BuildGuide", function()
	local _, c, done = setup()
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = false })
	c.env.C_QuestLog = {
		GetNumQuestLogEntries = function() return 2, 1 end,
		GetInfo = function(i)
			if i == 1 then return { title = "Orgrimmar", isHeader = true } end
			if i == 2 then return { title = "Secret Quest Title", isHeader = false, isComplete = true, questID = 101 } end
		end,
	}
	local calls = { quest = 0, npc = 0, object = 0, buildGuide = 0, load = 0 }
	c.env.Polestar = {
		API = { version = 1 },
		Compat = {
			IsOnQuest = function() return true end,
			IsQuestReadyForTurnIn = function(id) return id == 101 end,
		},
		Codex = {
			IsLoaded = function() return false end,
			Load = function() calls.load = calls.load + 1 end,
			Quest = function() calls.quest = calls.quest + 1; return nil end,
			Npc = function() calls.npc = calls.npc + 1; return nil end,
			Object = function() calls.object = calls.object + 1; return nil end,
		},
		Lookup = {
			BuildGuide = function() calls.buildGuide = calls.buildGuide + 1; return nil end,
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(calls.quest, 0, "Codex.Quest NEVER called when Codex.IsLoaded() is false")
	eq(calls.npc, 0)
	eq(calls.object, 0)
	eq(calls.load, 0)
	eq(calls.buildGuide, 0)
	local last = facts(c, "POLESTAR")[#facts(c, "POLESTAR")]
	eq(last.a.codexIsLoadedBefore, false)
	eq(last.a.codexIsLoadedAfter, false)
	eq(last.a.placed, 0)
	ok(last.line:find("codex=not loaded", 1, true), "line reports codex=not loaded")
	ok(last.line:find("ready=1", 1, true), "line reports ready=1")
	done()
end)

test("lab 262 polestar: Codex.IsLoaded() true handles all quest shapes, scales percent to 0..1, and stores no titles/names", function()
	local _, c, done = setup({ faction = "Horde" })
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = true })
	local secretTitle = "Secret Quest Title 999"
	c.env.C_QuestLog = {
		GetNumQuestLogEntries = function() return 9, 8 end,
		GetInfo = function(i)
			local rows = {
				{ title = "Durotar", isHeader = true },
				{ title = secretTitle, isHeader = false, isComplete = true, questID = 201 },   -- city (Orgrimmar 1454) 50.5, 50.5
				{ title = "Quest 202", isHeader = false, isComplete = true, questID = 202 },     -- end = {}
				{ title = "Quest 203", isHeader = false, isComplete = true, questID = 203 },     -- non-table spawns
				{ title = "Quest 204", isHeader = false, isComplete = true, questID = 204 },     -- x = string / NaN
				{ title = "Quest 205", isHeader = false, isComplete = true, questID = 205 },     -- Era-frame spawn f="e"
				{ title = "Quest 206", isHeader = false, isComplete = true, questID = 206 },     -- wrong-side NPC ("A")
				{ title = "Quest 207", isHeader = false, isComplete = true, questID = 207 },     -- percent 0 and 100 (unplaced on Barrens)
				{ title = "Quest 208", isHeader = false, isComplete = false, questID = 208 },    -- log says false, Polestar says true -> disagree
			}
			return rows[i]
		end,
	}
	local buildGuideCalls = 0
	c.env.Polestar = {
		API = { version = 1 },
		Compat = {
			IsOnQuest = function() return true end,
			IsQuestReadyForTurnIn = function(id) return id >= 201 and id <= 208 end,
		},
		Codex = {
			IsLoaded = function() return true end,
			Quest = function(id)
				if id == 201 then return { ["end"] = { npc = { 301 } } } end
				if id == 202 then return { ["end"] = {} } end
				if id == 203 then return { ["end"] = { npc = { 303 } } } end
				if id == 204 then return { ["end"] = { npc = { 304 } } } end
				if id == 205 then return { ["end"] = { npc = { 305 } } } end
				if id == 206 then return { ["end"] = { npc = { 306 } } } end
				if id == 207 then return { ["end"] = { object = { 407 } } } end
				if id == 208 then return { ["end"] = { npc = { 301 } } } end
			end,
			Npc = function(id)
				if id == 301 then return { id = 301, faction = "H", spawns = { { map = 1454, x = 50.5, y = 50.5 } } } end
				if id == 303 then return { id = 303, faction = "AH", spawns = "bad" } end
				if id == 304 then return { id = 304, faction = "AH", spawns = { { map = 1454, x = "50", y = 10 }, { map = 1454, x = 0/0, y = 10 } } } end
				if id == 305 then return { id = 305, faction = "AH", spawns = { { map = 1454, x = 50, y = 50, f = "e" } } } end
				if id == 306 then return { id = 306, faction = "A", spawns = { { map = 1453, x = 50, y = 50 } } } end
			end,
			Object = function(id)
				if id == 407 then return { id = 407, faction = "AH", spawns = { { map = 1413, x = 0, y = 100 } } } end
			end,
		},
		Lookup = {
			BuildGuide = function() buildGuideCalls = buildGuideCalls + 1; return nil end,
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(buildGuideCalls, 0, "BuildGuide never called")
	local last = facts(c, "POLESTAR")[#facts(c, "POLESTAR")]
	eq(last.a.errors, 0, "malformed records cause 0 errors")
	eq(last.a.codexIsLoadedBefore, true)
	eq(last.a.readyCount, 8)
	eq(last.a.placed, 2, "quests 201 and 208 placed in Orgrimmar")
	eq(last.a.disagreeCount, 1, "quest 208 disagreed with log isComplete")

	-- Check percent -> 0..1 scaling on quest 201
	local q201
	for _, q in ipairs(last.a.places or {}) do
		if q.id == 201 then q201 = q break end
	end
	ok(q201 ~= nil, "quest 201 recorded")
	eq(q201.x01, 0.505, "x=50.5 scaled to 0.505")
	eq(q201.y01, 0.505, "y=50.5 scaled to 0.505")
	eq(q201.place, "Orgrimmar", "mapped to Orgrimmar via W.PlaceAt")

	-- Check quest 207 (0 and 100) scaled without error
	local q207
	for _, q in ipairs(last.a.places or {}) do
		if q.id == 207 then q207 = q break end
	end
	ok(q207 ~= nil, "quest 207 recorded")
	eq(q207.x01, 0, "x=0 scaled to 0")
	eq(q207.y01, 1, "y=100 scaled to 1")

	-- Check Era-frame spawn tag on quest 205
	local q205
	for _, q in ipairs(last.a.places or {}) do
		if q.id == 205 then q205 = q break end
	end
	ok(q205 ~= nil and q205.shape == "era", "quest 205 tagged era")

	-- No quest title or player name stored anywhere
	local allStr = table.concat(dumpStrings(last), "\n")
	ok(not allStr:find(secretTitle, 1, true), "quest title never stored")
	ok(not allStr:find("Anita Lift", 1, true), "player name never stored")
	done()
end)

test("lab 262 polestar: in combat says skipped, in combat and makes no Polestar call", function()
	local _, c, done = setup()
	c.player.combat = true
	local touched = false
	c.env.Polestar = setmetatable({}, {
		__index = function() touched = true end,
	})

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(touched, false, "no Polestar call in combat")
	local last = facts(c, "POLESTAR")[#facts(c, "POLESTAR")]
	eq(last.line, "skipped, in combat")
	eq(last.a.inCombat, true)
	done()
end)

test("lab 262 polestar: pcall error and ADDON_ACTION_BLOCKED counted", function()
	local w, c, done = setup()
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = true })
	c.env.C_QuestLog = {
		GetNumQuestLogEntries = function() return 1, 1 end,
		GetInfo = function() return { title = "Q", isHeader = false, isComplete = true, questID = 501 } end,
	}
	c.env.Polestar = {
		API = { version = 1 },
		Compat = {
			IsOnQuest = function() return true end,
			IsQuestReadyForTurnIn = function()
				c:fire("ADDON_ACTION_BLOCKED", "WuberLab", "PolestarTest")
				error("boom")
			end,
		},
		Codex = { IsLoaded = function() return false end },
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	local last = facts(c, "POLESTAR")[#facts(c, "POLESTAR")]
	ok(last.a.errors >= 1, "pcall error counted")
	ok(last.a.firstError and last.a.firstError:find("boom", 1, true), "firstError recorded: " .. tostring(last.a.firstError))
	eq(last.a.blocked, 1, "ADDON_ACTION_BLOCKED counted")
	done()
end)

test("lab 262 polestar: neutral NPC/object with nil faction keeps its spawns", function()
	local _, c, done = setup({ faction = "Horde" })
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = true })
	c.env.C_QuestLog = {
		GetNumQuestLogEntries = function() return 2, 2 end,
		GetInfo = function(i)
			if i == 1 then return { title = "Quest 601", isHeader = false, isComplete = true, questID = 601 } end
			if i == 2 then return { title = "Quest 602", isHeader = false, isComplete = true, questID = 602 } end
		end,
	}
	c.env.Polestar = {
		API = { version = 1 },
		Compat = {
			IsOnQuest = function() return true end,
			IsQuestReadyForTurnIn = function(id) return id == 601 or id == 602 end,
		},
		Codex = {
			IsLoaded = function() return true end,
			Quest = function(id)
				if id == 601 then return { ["end"] = { npc = { 701 } } } end
				if id == 602 then return { ["end"] = { object = { 702 } } } end
			end,
			Npc = function(id)
				if id == 701 then return { id = 701, spawns = { { map = 1454, x = 50.5, y = 50.5 } } } end
			end,
			Object = function(id)
				if id == 702 then return { id = 702, spawns = { { map = 1413, x = 25, y = 75 } } } end
			end,
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	local last = facts(c, "POLESTAR")[#facts(c, "POLESTAR")]
	eq(last.a.readyCount, 2)
	eq(last.a.placed, 1, "neutral NPC in Orgrimmar placed")
	local byId = {}
	for _, q in ipairs(last.a.places or {}) do byId[q.id] = q end
	ok(byId[601] ~= nil and byId[601].shape ~= "wrong-side" and byId[601].place == "Orgrimmar", "neutral NPC kept spawns and placed")
	ok(byId[602] ~= nil and byId[602].shape == "object" and byId[602].x01 == 0.25 and byId[602].y01 == 0.75, "unfactioned object kept spawns")
	done()
end)
