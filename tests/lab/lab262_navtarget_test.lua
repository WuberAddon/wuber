-- Tests for 2.6.2 step 01e NAVTARGET in lab/WuberLab/GameFacts6.lua:
--   1. NAVTARGET in G.IDS as "moment"; no extra button added
--   2. Polestar absent -> REFUSED, no calls on _G.Polestar
--   3. Nav.API.version == 2 (or minor < 1) -> REFUSED, Target/Follow/Estimate/Navigate never called
--   4. Target throws -> REFUSED, Follow/Estimate/Navigate never called
--   5. Target loads Polestar_Codex -> REFUSED; ADDON_ACTION_BLOCKED -> REFUSED
--   6. In combat -> "skipped, in combat", Target never called
--   7. Valid Target -> PROVEN, fields with type(), title <= 30 chars, next & next.kind, W.PlaceAt or "none",
--      Follow/Estimate/Navigate never called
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

test("lab 262 navtarget: NAVTARGET in G.IDS as moment and no extra panel button", function()
	local _, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.NAVTARGET, "moment", "NAVTARGET is moment")

	local count = 0
	for _, row in ipairs(G.PANEL) do
		if row[1]:find("Polestar", 1, true) then count = count + 1 end
	end
	eq(count, 1, "only the existing Polestar check button exists")
	done()
end)

test("lab 262 navtarget: absent Polestar records REFUSED and makes no call", function()
	local _, c, done = setup()
	installAddonLoaded(c, { Polestar = false })
	local touched = false
	c.env.Polestar = setmetatable({}, {
		__index = function() touched = true end,
	})

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(touched, false, "Polestar table not touched when addon not loaded")
	local list = facts(c, "NAVTARGET")
	ok(#list >= 1, "NAVTARGET fact recorded")
	local last = list[#list]
	eq(last.a.status, "REFUSED")
	ok(last.line:find("REFUSED", 1, true) or last.line:find("Polestar not loaded", 1, true), "line explains refusal")
	done()
end)

test("lab 262 navtarget: Nav.API.version == 2 is REFUSED and never calls Target/Follow/Estimate/Navigate", function()
	local _, c, done = setup()
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = false })
	local calls = { target = 0, follow = 0, estimate = 0, navigate = 0 }
	c.env.Polestar = {
		API = { version = 1 },
		Compat = { IsQuestReadyForTurnIn = function() return false end },
		Codex = { IsLoaded = function() return false end },
		Nav = {
			API = {
				version = 2,
				minor = 1,
				Target = function() calls.target = calls.target + 1; return nil end,
				Follow = function() calls.follow = calls.follow + 1 end,
				Estimate = function() calls.estimate = calls.estimate + 1; return 10 end,
				Navigate = function() calls.navigate = calls.navigate + 1; return true end,
			},
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(calls.target, 0, "Target not called when Nav.API.version == 2")
	eq(calls.follow, 0, "Follow never called")
	eq(calls.estimate, 0, "Estimate never called")
	eq(calls.navigate, 0, "Navigate never called")
	local last = facts(c, "NAVTARGET")[#facts(c, "NAVTARGET")]
	ok(last ~= nil, "NAVTARGET fact recorded")
	eq(last.a.status, "REFUSED")
	eq(last.a.navVersion, 2)
	ok(last.line:find("REFUSED", 1, true), "line reports REFUSED")
	done()
end)

test("lab 262 navtarget: Target throws is REFUSED and never calls Follow/Estimate/Navigate", function()
	local _, c, done = setup()
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = false })
	local calls = { target = 0, follow = 0, estimate = 0, navigate = 0 }
	c.env.Polestar = {
		API = { version = 1 },
		Compat = { IsQuestReadyForTurnIn = function() return false end },
		Codex = { IsLoaded = function() return false end },
		Nav = {
			API = {
				version = 1,
				minor = 1,
				Target = function()
					calls.target = calls.target + 1
					error("nav boom")
				end,
				Follow = function() calls.follow = calls.follow + 1 end,
				Estimate = function() calls.estimate = calls.estimate + 1; return 10 end,
				Navigate = function() calls.navigate = calls.navigate + 1; return true end,
			},
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(calls.target, 1, "Target called once")
	eq(calls.follow, 0, "Follow never called")
	eq(calls.estimate, 0, "Estimate never called")
	eq(calls.navigate, 0, "Navigate never called")
	local last = facts(c, "NAVTARGET")[#facts(c, "NAVTARGET")]
	ok(last ~= nil, "NAVTARGET fact recorded")
	eq(last.a.status, "REFUSED")
	ok(last.a.errors >= 1, "error counted")
	ok(last.line:find("REFUSED", 1, true), "line reports REFUSED")
	done()
end)

test("lab 262 navtarget: loading Polestar_Codex or ADDON_ACTION_BLOCKED makes status REFUSED", function()
	local _, c, done = setup()
	local loaded = { Polestar = true, Polestar_Codex = false }
	installAddonLoaded(c, loaded)
	c.env.Polestar = {
		API = { version = 1 },
		Compat = { IsQuestReadyForTurnIn = function() return false end },
		Codex = { IsLoaded = function() return false end },
		Nav = {
			API = {
				version = 1,
				minor = 1,
				Target = function()
					loaded.Polestar_Codex = true
					return { map = 1454, x = 0.5, y = 0.5, kind = "goto", title = "Bank" }
				end,
			},
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	local last = facts(c, "NAVTARGET")[#facts(c, "NAVTARGET")]
	ok(last ~= nil, "NAVTARGET fact recorded")
	eq(last.a.status, "REFUSED", "REFUSED when Polestar_Codex loaded during Target")
	eq(last.a.codexAddonLoadedBefore, false)
	eq(last.a.codexAddonLoadedAfter, true)

	-- Now test ADDON_ACTION_BLOCKED
	loaded.Polestar_Codex = false
	c.env.Polestar.Nav.API.Target = function()
		c:fire("ADDON_ACTION_BLOCKED", "WuberLab", "NavTargetTest")
		return { map = 1454, x = 0.5, y = 0.5, kind = "goto", title = "Bank" }
	end
	c:clickOn(btn)
	local last2 = facts(c, "NAVTARGET")[#facts(c, "NAVTARGET")]
	eq(last2.a.status, "REFUSED", "REFUSED when ADDON_ACTION_BLOCKED fires")
	eq(last2.a.blocked, 1)
	done()
end)

test("lab 262 navtarget: in combat records skipped, in combat and never calls Target", function()
	local _, c, done = setup()
	c.player.combat = true
	local calls = { target = 0, follow = 0, estimate = 0, navigate = 0 }
	c.env.Polestar = {
		Nav = {
			API = {
				version = 1,
				minor = 1,
				Target = function() calls.target = calls.target + 1; return nil end,
				Follow = function() calls.follow = calls.follow + 1 end,
				Estimate = function() calls.estimate = calls.estimate + 1 end,
				Navigate = function() calls.navigate = calls.navigate + 1 end,
			},
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(calls.target, 0, "Target never called in combat")
	eq(calls.follow, 0, "Follow never called")
	eq(calls.estimate, 0, "Estimate never called")
	eq(calls.navigate, 0, "Navigate never called")
	local last = facts(c, "NAVTARGET")[#facts(c, "NAVTARGET")]
	ok(last ~= nil, "NAVTARGET fact recorded")
	eq(last.line, "skipped, in combat")
	eq(last.a.inCombat, true)
	done()
end)

test("lab 262 navtarget: valid Target is PROVEN, records types/place/next, and never calls Follow/Estimate/Navigate", function()
	local _, c, done = setup()
	installAddonLoaded(c, { Polestar = true, Polestar_Codex = false })
	local calls = { target = 0, follow = 0, estimate = 0, navigate = 0 }
	local longTitle = "123456789012345678901234567890EXTRA_CHARS"
	c.env.Polestar = {
		API = { version = 1 },
		Compat = { IsQuestReadyForTurnIn = function() return false end },
		Codex = { IsLoaded = function() return false end },
		Nav = {
			API = {
				version = 1,
				minor = 1,
				Target = function()
					calls.target = calls.target + 1
					return {
						map = 1454,
						x = 0.505,
						y = 0.505,
						kind = "turnin",
						quest = 42,
						title = longTitle,
						next = { map = 1454, x = 0.45, y = 0.63, kind = "fly", title = "Flight Master" },
					}
				end,
				Follow = function() calls.follow = calls.follow + 1 end,
				Estimate = function() calls.estimate = calls.estimate + 1; return 10 end,
				Navigate = function() calls.navigate = calls.navigate + 1; return true end,
			},
		},
	}

	local btn = findPanelButton(c, "Polestar check")
	c:clickOn(btn)

	eq(calls.target, 1, "Target called exactly once")
	eq(calls.follow, 0, "Follow NEVER called")
	eq(calls.estimate, 0, "Estimate NEVER called")
	eq(calls.navigate, 0, "Navigate NEVER called")

	local last = facts(c, "NAVTARGET")[#facts(c, "NAVTARGET")]
	ok(last ~= nil, "NAVTARGET fact recorded")
	eq(last.a.status, "PROVEN")
	eq(last.a.navType, "table")
	eq(last.a.navVersion, 1)
	eq(last.a.navMinor, 1)
	eq(last.a.targetType, "function")
	eq(last.a.map, 1454)
	eq(last.a.mapType, "number")
	eq(last.a.x, 0.505)
	eq(last.a.xType, "number")
	eq(last.a.y, 0.505)
	eq(last.a.yType, "number")
	eq(last.a.kind, "turnin")
	eq(last.a.kindType, "string")
	eq(last.a.quest, 42)
	eq(last.a.questType, "number")
	eq(last.a.title, "123456789012345678901234567890")
	eq(#last.a.title, 30)
	eq(last.a.titleType, "string")
	eq(last.a.hasNext, true)
	eq(last.a.nextKind, "fly")
	eq(last.a.place, "Orgrimmar")
	eq(last.a.codexAddonLoadedBefore, false)
	eq(last.a.codexAddonLoadedAfter, false)
	eq(last.a.blocked, 0)
	eq(last.a.errors, 0)
	ok(type(last.a.ms) == "number" and last.a.ms >= 0, "ms recorded")
	ok(type(last.a.memDeltaKB) == "number", "memDeltaKB recorded")
	ok(last.line:find("PROVEN", 1, true), "line reports PROVEN")

	-- Also test unplaced coordinates and nil next
	c.env.Polestar.Nav.API.Target = function()
		return { map = 999999, x = 0.1, y = 0.2, kind = "kill", quest = nil, title = "Mobs", next = nil }
	end
	c:clickOn(btn)
	local last2 = facts(c, "NAVTARGET")[#facts(c, "NAVTARGET")]
	eq(last2.a.status, "PROVEN")
	eq(last2.a.place, "none")
	eq(last2.a.hasNext, false)
	eq(last2.a.nextKind, nil)
	done()
end)
