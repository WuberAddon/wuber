-- Tests for 2.6.3 step 00c Guide check (RXPARROW, GUIDELIME, QUESTWAY) in lab/WuberLab/GameFacts7.lua:
--   1. Three ids (RXPARROW, GUIDELIME, QUESTWAY) in G.IDS as "moment"; exactly one new button ("Guide check")
--   2. Every line that read a spot carries place=, mymap=, tmap= and saved=
--   3. RXPARROW: absent -> NOT RUN & RXPG_ARROW untouched; far quest step -> PROVEN dest=yes flykey=no tags=goto,turnin;
--      same zone -> dest=no; fly step -> flykey=yes tags=goto,fly; finished fly sibling -> tags=goto,fly* flykey=no;
--      hidden arrow -> NOT RUN reason=arrow hidden; wrongContinent + hidden + good element -> othercontinent=shown-false-element-ok;
--      element.x string -> REFUSED; text/tooltipText/location/RXP/RXPCData never read
--   4. GUIDELIME: absent -> NOT RUN; far quest step -> PROVEN dest=yes; specialLocation -> flykey=yes;
--      attached.t="FLY" -> flykey=yes; completed element -> dest=no; hidden -> NOT RUN reason=arrow hidden;
--      x string -> REFUSED; text/GuidelimeData/GuidelimeDataChar never read
--   5. QUESTWAY: no finished quest -> NOT RUN; Orgrimmar waypoint -> PROVEN + place; no answers -> REFUSED;
--      secret value -> REFUSED; no title in line or record; tracking setters never called;
--      in combat -> "skipped, in combat" and reads nothing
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

local function installAddonLoaded(c, loadedMap, versions)
	versions = versions or {}
	c.env.C_AddOns = c.env.C_AddOns or {}
	c.env.C_AddOns.IsAddOnLoaded = function(name)
		return loadedMap[name] == true, loadedMap[name] == true
	end
	c.env.C_AddOns.GetAddOnMetadata = function(name, key)
		if key == "Version" then return versions[name] end
		return nil
	end
end

local function assertWhereFields(line)
	ok(line:find("place=", 1, true), "line has place=: " .. line)
	ok(line:find("mymap=", 1, true), "line has mymap=: " .. line)
	ok(line:find("tmap=", 1, true), "line has tmap=: " .. line)
	ok(line:find("saved=", 1, true), "line has saved=: " .. line)
end

local function makeSecret()
	local u = newproxy(true)
	local mt = getmetatable(u)
	mt.__tostring = function() error("secret value read") end
	return u
end

local function trapProxy(tbl, forbiddenKeys, label)
	return setmetatable({}, {
		__index = function(_, k)
			if forbiddenKeys[k] then
				error("forbidden read of " .. label .. "." .. tostring(k))
			end
			return tbl[k]
		end,
	})
end

test("lab 263 guide: three ids in G.IDS as moment and exactly one Guide check button", function()
	local _, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.RXPARROW, "moment", "RXPARROW is moment")
	eq(ids.GUIDELIME, "moment", "GUIDELIME is moment")
	eq(ids.QUESTWAY, "moment", "QUESTWAY is moment")

	local count = 0
	for _, row in ipairs(G.PANEL) do
		if row[1] == "Guide check" then count = count + 1 end
	end
	eq(count, 1, "exactly one Guide check button in G.PANEL")
	ok(findPanelButton(c, "Guide check") ~= nil, "Guide check button exists on panel")
	done()
end)

test("lab 263 guide: RXPARROW absent -> NOT RUN and RXPG_ARROW untouched", function()
	local _, c, done = setup()
	installAddonLoaded(c, {})
	local touched = false
	c.env.RXPG_ARROW = setmetatable({}, {
		__index = function() touched = true; return nil end,
	})
	-- Also check rawget(_G, "RXPG_ARROW") does not trigger __index; we just ensure probe doesn't index it
	local btn = findPanelButton(c, "Guide check")
	c:clickOn(btn)

	eq(touched, false, "RXPG_ARROW not indexed when RXPGuides not loaded")
	local list = facts(c, "RXPARROW")
	ok(#list >= 1, "RXPARROW recorded")
	eq(list[#list].a.status, "NOT RUN")
	eq(list[#list].a.reason, "RXPGuides not loaded")
	ok(list[#list].line:find("status=NOT RUN reason=RXPGuides not loaded", 1, true), "absent line")
	done()
end)

test("lab 263 guide: RXPARROW far quest, same zone, fly step, finished fly sibling, hidden, wrongContinent, bad x, no forbidden reads", function()
	local _, c, done = setup({ spot = "Orgrimmar" })
	installAddonLoaded(c, { RXPGuides = true }, { RXPGuides = "4.11" })

	c.env.RXP = setmetatable({}, { __index = function() error("forbidden read of RXP") end })
	c.env.RXPCData = setmetatable({}, { __index = function() error("forbidden read of RXPCData") end })

	-- Durotar (1411) vs Crossroads / Barrens (1413)
	-- Player is in Orgrimmar (1454). Let's check a far zone: Crossroads is in 1413 (0.515, 0.303)
	local shown = true
	local elem = trapProxy({
		zone = 1413,
		x = 51.5,
		y = 30.3,
		tag = "goto",
		arrow = 1,
		generated = nil,
		skip = false,
		hidden = false,
		completed = false,
		step = {
			active = true,
			elements = {
				{ tag = "goto" },
				{ tag = "turnin" },
			},
		},
		parent = { completed = false, skip = false },
	}, { text = true, tooltipText = true, location = true }, "rxp.element")

	c.env.RXPG_ARROW = {
		IsShown = function() return shown end,
		wrongContinent = false,
		element = elem,
	}

	local btn = findPanelButton(c, "Guide check")
	c:clickOn(btn)

	local list = facts(c, "RXPARROW")
	local rec = list[#list]
	eq(rec.a.status, "PROVEN", "far quest step is PROVEN")
	assertWhereFields(rec.line)
	ok(rec.line:find("dest=yes", 1, true), "far quest dest=yes: " .. rec.line)
	ok(rec.line:find("flykey=no", 1, true), "far quest flykey=no: " .. rec.line)
	ok(rec.line:find("tags=goto,turnin", 1, true), "tags=goto,turnin: " .. rec.line)

	-- Same zone (Orgrimmar = 1454, 0.50, 0.50) -> dest=no
	elem = trapProxy({
		zone = 1454, x = 50.0, y = 50.0, tag = "goto", arrow = 1,
		step = { active = true, elements = { { tag = "goto" } } },
		parent = {},
	}, { text = true, tooltipText = true, location = true }, "rxp.element")
	c.env.RXPG_ARROW.element = elem
	c:clickOn(btn)
	rec = facts(c, "RXPARROW")[#facts(c, "RXPARROW")]
	eq(rec.a.status, "PROVEN")
	ok(rec.line:find("dest=no", 1, true), "same zone dest=no: " .. rec.line)

	-- Fly step -> flykey=yes, tags=goto,fly
	elem = trapProxy({
		zone = 1454, x = 45.1, y = 63.9, tag = "goto", arrow = 1,
		step = { active = true, elements = { { tag = "goto" }, { tag = "fly" } } },
		parent = {},
	}, { text = true, tooltipText = true, location = true }, "rxp.element")
	c.env.RXPG_ARROW.element = elem
	c:clickOn(btn)
	rec = facts(c, "RXPARROW")[#facts(c, "RXPARROW")]
	ok(rec.line:find("flykey=yes", 1, true), "fly step flykey=yes: " .. rec.line)
	ok(rec.line:find("tags=goto,fly", 1, true), "fly step tags=goto,fly: " .. rec.line)

	-- Finished fly sibling -> tags=goto,fly* and flykey=no
	elem = trapProxy({
		zone = 1454, x = 45.1, y = 63.9, tag = "goto", arrow = 1,
		step = { active = true, elements = { { tag = "goto" }, { tag = "fly", completed = true } } },
		parent = {},
	}, { text = true, tooltipText = true, location = true }, "rxp.element")
	c.env.RXPG_ARROW.element = elem
	c:clickOn(btn)
	rec = facts(c, "RXPARROW")[#facts(c, "RXPARROW")]
	ok(rec.line:find("tags=goto,fly*", 1, true), "finished fly tags=goto,fly*: " .. rec.line)
	ok(rec.line:find("flykey=no", 1, true), "finished fly flykey=no: " .. rec.line)

	-- Hidden arrow -> NOT RUN reason=arrow hidden
	shown = false
	elem = trapProxy({
		zone = 1413, x = 51.5, y = 30.3, tag = "goto", arrow = 1,
		step = { active = true, elements = { { tag = "goto" } } },
		parent = {},
	}, { text = true, tooltipText = true, location = true }, "rxp.element")
	c.env.RXPG_ARROW.element = elem
	c:clickOn(btn)
	rec = facts(c, "RXPARROW")[#facts(c, "RXPARROW")]
	eq(rec.a.status, "NOT RUN")
	eq(rec.a.reason, "arrow hidden")
	ok(rec.line:find("status=NOT RUN reason=arrow hidden", 1, true), "hidden arrow line")

	-- wrongContinent=true with hidden frame and good element -> othercontinent=shown-false-element-ok
	c.env.RXPG_ARROW.wrongContinent = true
	c:clickOn(btn)
	rec = facts(c, "RXPARROW")[#facts(c, "RXPARROW")]
	eq(rec.a.status, "NOT RUN")
	ok(rec.line:find("othercontinent=shown-false-element-ok", 1, true), "othercontinent=shown-false-element-ok: " .. rec.line)

	-- element.x a string -> REFUSED
	shown = true
	c.env.RXPG_ARROW.wrongContinent = false
	c.env.RXPG_ARROW.element = {
		zone = 1413, x = "51.5", y = 30.3, tag = "goto", arrow = 1,
		step = { active = true, elements = {} },
	}
	c:clickOn(btn)
	rec = facts(c, "RXPARROW")[#facts(c, "RXPARROW")]
	eq(rec.a.status, "REFUSED", "string x -> REFUSED")
	done()
end)

test("lab 263 guide: GUIDELIME absent, far quest, specialLocation, attached FLY, completed, hidden, bad x, no forbidden reads", function()
	local _, c, done = setup({ spot = "Orgrimmar" })
	installAddonLoaded(c, {})

	local btn = findPanelButton(c, "Guide check")
	c:clickOn(btn)
	local rec = facts(c, "GUIDELIME")[#facts(c, "GUIDELIME")]
	eq(rec.a.status, "NOT RUN")
	eq(rec.a.reason, "Guidelime not loaded")

	installAddonLoaded(c, { Guidelime = true }, { Guidelime = "6.027" })
	c.env.GuidelimeData = setmetatable({}, { __index = function() error("forbidden read of GuidelimeData") end })
	c.env.GuidelimeDataChar = setmetatable({}, { __index = function() error("forbidden read of GuidelimeDataChar") end })

	local shown = true
	local elem = trapProxy({
		t = "GOTO",
		mapID = 1413,
		x = 51.5,
		y = 30.3,
		completed = false,
		generated = false,
		specialLocation = nil,
		attached = nil,
		step = { elements = { { t = "GOTO" }, { t = "TURNIN" } } },
	}, { text = true, title = true }, "guidelime.element")

	c.env.GuidelimeArrow = {
		IsShown = function() return shown end,
		element = elem,
	}

	c:clickOn(btn)
	rec = facts(c, "GUIDELIME")[#facts(c, "GUIDELIME")]
	eq(rec.a.status, "PROVEN")
	assertWhereFields(rec.line)
	ok(rec.line:find("dest=yes", 1, true), "guidelime far quest dest=yes: " .. rec.line)
	ok(rec.line:find("flykey=no", 1, true), "guidelime far quest flykey=no: " .. rec.line)
	ok(rec.line:find("ts=GOTO,TURNIN", 1, true), "guidelime ts: " .. rec.line)

	-- specialLocation set -> flykey=yes, dest=no
	elem.specialLocation = "NEAREST_FLIGHT_MASTER"
	c:clickOn(btn)
	rec = facts(c, "GUIDELIME")[#facts(c, "GUIDELIME")]
	ok(rec.line:find("flykey=yes", 1, true), "specialLocation flykey=yes: " .. rec.line)
	ok(rec.line:find("dest=no", 1, true), "specialLocation dest=no: " .. rec.line)

	-- attached.t == "FLY" -> flykey=yes
	elem.specialLocation = nil
	elem.attached = { t = "FLY" }
	c:clickOn(btn)
	rec = facts(c, "GUIDELIME")[#facts(c, "GUIDELIME")]
	ok(rec.line:find("flykey=yes", 1, true), "attached FLY flykey=yes: " .. rec.line)

	-- completed element -> dest=no
	elem.attached = nil
	elem.completed = true
	c:clickOn(btn)
	rec = facts(c, "GUIDELIME")[#facts(c, "GUIDELIME")]
	ok(rec.line:find("dest=no", 1, true), "completed dest=no: " .. rec.line)

	-- hidden -> NOT RUN reason=arrow hidden
	shown = false
	elem.completed = false
	c:clickOn(btn)
	rec = facts(c, "GUIDELIME")[#facts(c, "GUIDELIME")]
	eq(rec.a.status, "NOT RUN")
	eq(rec.a.reason, "arrow hidden")

	-- x a string -> REFUSED
	shown = true
	c.env.GuidelimeArrow.element = {
		t = "GOTO", mapID = 1413, x = "51.5", y = 30.3,
		step = { elements = {} },
	}
	c:clickOn(btn)
	rec = facts(c, "GUIDELIME")[#facts(c, "GUIDELIME")]
	eq(rec.a.status, "REFUSED", "guidelime string x -> REFUSED")
	done()
end)

test("lab 263 guide: QUESTWAY no finished quest -> NOT RUN; Orgrimmar -> PROVEN; no answer -> REFUSED; secret -> REFUSED; combat -> skipped", function()
	local _, c, done = setup({ spot = "Orgrimmar" })
	installAddonLoaded(c, {})

	local trackSetCalls = 0
	local quests = {}
	local waypoints = {}
	local trackedId = 0

	c.env.C_QuestLog = {
		GetNumQuestLogEntries = function() return #quests end,
		GetInfo = function(i) return quests[i] end,
		ReadyForTurnIn = function(id) return quests[1] and quests[1].questID == id and quests[1].ready or false end,
		IsComplete = function(id) return quests[1] and quests[1].questID == id and quests[1].isComplete or false end,
		GetNextWaypoint = function(id)
			local w = waypoints[id]
			if w then return w[1], w[2], w[3] end
		end,
		GetNextWaypointText = function(id) return nil end,
		SetSelectedQuest = function() trackSetCalls = trackSetCalls + 1 end,
	}
	c.env.C_SuperTrack = {
		GetSuperTrackedQuestID = function() return trackedId end,
		SetSuperTrackedQuestID = function() trackSetCalls = trackSetCalls + 1 end,
	}
	c.env.AddQuestWatch = function() trackSetCalls = trackSetCalls + 1 end

	local btn = findPanelButton(c, "Guide check")
	c:clickOn(btn)
	local rec = facts(c, "QUESTWAY")[#facts(c, "QUESTWAY")]
	eq(rec.a.status, "NOT RUN")
	eq(rec.a.reason, "no finished quest")

	-- Finished quest with Orgrimmar waypoint -> PROVEN and place=Orgrimmar
	quests = { { questID = 789, title = "SECRET_QUEST_TITLE", isHeader = false, isComplete = true, ready = true } }
	waypoints[789] = { 1454, 0.50, 0.50 }
	trackedId = 789
	c:clickOn(btn)
	rec = facts(c, "QUESTWAY")[#facts(c, "QUESTWAY")]
	eq(rec.a.status, "PROVEN")
	assertWhereFields(rec.line)
	ok(rec.line:find("place=Orgrimmar", 1, true), "place=Orgrimmar: " .. rec.line)
	ok(rec.line:find("tracked", 1, true), "tracked marked: " .. rec.line)
	eq(rec.line:find("SECRET_QUEST_TITLE", 1, true), nil, "no quest title in line")
	eq(trackSetCalls, 0, "tracking setters never called")

	-- Calls exist but answer nothing -> REFUSED
	waypoints[789] = nil
	c:clickOn(btn)
	rec = facts(c, "QUESTWAY")[#facts(c, "QUESTWAY")]
	eq(rec.a.status, "REFUSED")

	-- Secret value -> REFUSED
	waypoints[789] = { makeSecret(), 0.50, 0.50 }
	c:clickOn(btn)
	rec = facts(c, "QUESTWAY")[#facts(c, "QUESTWAY")]
	eq(rec.a.status, "REFUSED")

	-- In combat -> skipped, in combat and reads nothing
	local readInCombat = false
	c.env.C_QuestLog.GetNumQuestLogEntries = function() readInCombat = true; return 0 end
	c.player.combat = true
	c:clickOn(btn)
	c.player.combat = false
	eq(readInCombat, false, "combat skips without reading")
	for _, id in ipairs({ "RXPARROW", "GUIDELIME", "QUESTWAY" }) do
		local r = facts(c, id)[#facts(c, id)]
		eq(r.a.status, "skipped, in combat", id .. " skipped in combat")
	end
	done()
end)
