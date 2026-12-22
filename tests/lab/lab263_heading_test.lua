-- Tests for 2.6.3 step 00b Heading check (MAPPIN, TOMTOM, SPFJOURNEY) in lab/WuberLab/GameFacts7.lua:
--   1. Three ids (MAPPIN, TOMTOM, SPFJOURNEY) in G.IDS as "moment"; exactly one new button ("Heading check")
--   2. Every line that read a spot carries place=, mymap=, tmap= and saved=
--   3. MAPPIN: no pin -> NOT RUN; pin -> PROVEN with fields + mapType; secret x -> REFUSED;
--      in combat -> "skipped, in combat" and GetUserWaypoint not called; Set/Clear never called
--   4. TOMTOM: absent -> NOT RUN & global untouched; no IsCrazyArrowEmpty -> NOT RUN reason=stand-in;
--      RegisterCallback("ArrowTargetChanged") used once (hooksecurefunc not used) & Questie waypoint -> PROVEN
--      with from=Questie & path=callback; without RegisterCallback -> SetCrazyArrow hooked once & path=hook;
--      nil counted; x=55 -> REFUSED; forbidden calls & private/waypoints/db never touched
--   5. SPFJOURNEY: absent -> NOT RUN; version 3 -> REFUSED & Journey never called;
--      nil, "none" -> NOT RUN reason=no journey; valid journey -> PROVEN with fields + leg modes;
--      leg.text never read; Journey throws -> REFUSED; forbidden calls never made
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

test("lab 263 heading: three ids in G.IDS as moment and exactly one Heading check button", function()
	local _, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.MAPPIN, "moment", "MAPPIN is moment")
	eq(ids.TOMTOM, "moment", "TOMTOM is moment")
	eq(ids.SPFJOURNEY, "moment", "SPFJOURNEY is moment")

	local count = 0
	for _, row in ipairs(G.PANEL) do
		if row[1] == "Heading check" then count = count + 1 end
	end
	eq(count, 1, "exactly one Heading check button in G.PANEL")
	ok(findPanelButton(c, "Heading check") ~= nil, "Heading check button exists on panel")
	done()
end)

test("lab 263 heading: MAPPIN no pin -> NOT RUN; valid pin -> PROVEN; secret x -> REFUSED; combat -> skipped", function()
	local prevKnown = H.KNOWN_EVENTS.USER_WAYPOINT_UPDATED
	H.KNOWN_EVENTS.USER_WAYPOINT_UPDATED = true
	local _, c, done = setup()
	installAddonLoaded(c, {})
	local calls = { get = 0, has = 0, set = 0, clear = 0, super = 0 }
	local pin = nil
	c.env.C_Map = c.env.C_Map or {}
	c.env.C_Map.HasUserWaypoint = function() calls.has = calls.has + 1; return pin ~= nil end
	c.env.C_Map.GetUserWaypoint = function() calls.get = calls.get + 1; return pin end
	c.env.C_Map.SetUserWaypoint = function() calls.set = calls.set + 1 end
	c.env.C_Map.ClearUserWaypoint = function() calls.clear = calls.clear + 1 end
	local origGetMapInfo = c.env.C_Map.GetMapInfo
	c.env.C_Map.GetMapInfo = function(id)
		if id == 1454 then return { mapID = 1454, name = "Orgrimmar", mapType = 3 } end
		if origGetMapInfo then return origGetMapInfo(id) end
		return nil
	end
	c.env.C_SuperTrack = {
		SetSuperTrackedUserWaypoint = function() calls.super = calls.super + 1 end,
		SetSuperTrackedMapPin = function() calls.super = calls.super + 1 end,
	}

	local btn = findPanelButton(c, "Heading check")
	c:clickOn(btn)

	local list = facts(c, "MAPPIN")
	ok(#list >= 1, "MAPPIN recorded")
	eq(list[#list].a.status, "NOT RUN")
	eq(list[#list].a.reason, "no pin")
	ok(list[#list].line:find("status=NOT RUN reason=no pin", 1, true), "no pin line")

	-- Fire USER_WAYPOINT_UPDATED twice and set a valid pin
	c:fire("USER_WAYPOINT_UPDATED")
	c:fire("USER_WAYPOINT_UPDATED")
	pin = {
		uiMapID = 1454,
		position = {
			x = 0.505,
			y = 0.505,
			GetXY = function(self) return self.x, self.y end,
		},
	}
	c:clickOn(btn)
	local pRec = facts(c, "MAPPIN")[#facts(c, "MAPPIN")]
	eq(pRec.a.status, "PROVEN")
	eq(pRec.a.mapType, 3)
	eq(pRec.a.events, 2)
	eq(pRec.a.place, "Orgrimmar")
	assertWhereFields(pRec.line)
	ok(pRec.line:find("status=PROVEN", 1, true), "valid pin PROVEN")
	ok(pRec.line:find("mapType=3", 1, true), "line has mapType")

	-- Secret x -> REFUSED
	local secretVal = setmetatable({}, {})
	c.env.issecretvalue = function(v) return v == secretVal end
	pin = {
		uiMapID = 1454,
		position = {
			x = secretVal,
			y = 0.5,
			GetXY = function(self) return self.x, self.y end,
		},
	}
	c:clickOn(btn)
	local sRec = facts(c, "MAPPIN")[#facts(c, "MAPPIN")]
	eq(sRec.a.status, "REFUSED")
	ok(sRec.line:find("status=REFUSED", 1, true), "secret x REFUSED")

	-- Combat -> skipped, in combat, GetUserWaypoint not called
	local getBefore = calls.get
	c.player.combat = true
	c:clickOn(btn)
	eq(calls.get, getBefore, "GetUserWaypoint not called in combat")
	local cRec = facts(c, "MAPPIN")[#facts(c, "MAPPIN")]
	eq(cRec.line, "skipped, in combat")
	eq(cRec.a.inCombat, true)

	eq(calls.set, 0, "SetUserWaypoint never called")
	eq(calls.clear, 0, "ClearUserWaypoint never called")
	eq(calls.super, 0, "C_SuperTrack.Set* never called")
	H.KNOWN_EVENTS.USER_WAYPOINT_UPDATED = prevKnown
	done()
end)

test("lab 263 heading: TOMTOM absent -> NOT RUN & untouched; stand-in -> NOT RUN reason=stand-in", function()
	local _, c, done = setup()
	installAddonLoaded(c, { TomTom = false })
	local touched = false
	c.env.TomTom = setmetatable({}, {
		__index = function() touched = true end,
	})

	local btn = findPanelButton(c, "Heading check")
	c:clickOn(btn)

	eq(touched, false, "TomTom global not touched when addon not loaded")
	local last = facts(c, "TOMTOM")[#facts(c, "TOMTOM")]
	eq(last.a.status, "NOT RUN")
	ok(last.line:find("status=NOT RUN", 1, true))
	done()

	-- Stand-in (Polestar.Nav.tomtomShim)
	local _, c2, done2 = setup()
	installAddonLoaded(c2, { TomTom = true })
	local shim = { SetCrazyArrow = function() end }
	c2.env.TomTom = shim
	c2.env.Polestar = { Nav = { tomtomShim = shim } }
	local btn2 = findPanelButton(c2, "Heading check")
	c2:clickOn(btn2)
	local last2 = facts(c2, "TOMTOM")[#facts(c2, "TOMTOM")]
	eq(last2.a.status, "NOT RUN")
	eq(last2.a.reason, "stand-in")
	ok(last2.line:find("status=NOT RUN reason=stand-in", 1, true))
	done2()
end)

test("lab 263 heading: TOMTOM RegisterCallback -> PROVEN, nil counted, x=55 -> REFUSED, forbidden never touched", function()
	local _, c, done = setup()
	installAddonLoaded(c, { TomTom = true }, { TomTom = "v3.6.0" })
	local calls = { reg = 0, hook = 0, forbidden = 0, readSecret = 0 }
	local savedCb = nil
	c.env.hooksecurefunc = function(tbl, method)
		if tbl == c.env.TomTom and method == "SetCrazyArrow" then
			calls.hook = calls.hook + 1
		end
	end
	local tt = {
		RegisterCallback = function(owner, ev, fn)
			calls.reg = calls.reg + 1
			eq(ev, "ArrowTargetChanged", "registered ArrowTargetChanged")
			savedCb = fn
		end,
		SetCrazyArrow = function() calls.forbidden = calls.forbidden + 1 end,
		IsCrazyArrowEmpty = function(self)
			eq(self, c.env.TomTom, "IsCrazyArrowEmpty called as colon method")
			return savedCb == nil
		end,
		CrazyArrowIsHijacked = function(self)
			eq(self, c.env.TomTom, "CrazyArrowIsHijacked called as colon method")
			return false
		end,
		IsValidWaypoint = function(self, wp)
			eq(self, c.env.TomTom, "IsValidWaypoint called as colon method")
			return type(wp) == "table"
		end,
		AddWaypoint = function() calls.forbidden = calls.forbidden + 1 end,
		RemoveWaypoint = function() calls.forbidden = calls.forbidden + 1 end,
		ClearWaypoint = function() calls.forbidden = calls.forbidden + 1 end,
		ClearAllWaypoints = function() calls.forbidden = calls.forbidden + 1 end,
		SetClosestWaypoint = function() calls.forbidden = calls.forbidden + 1 end,
		ClearCrazyArrowPoint = function() calls.forbidden = calls.forbidden + 1 end,
		HijackCrazyArrow = function() calls.forbidden = calls.forbidden + 1 end,
		ReleaseCrazyArrow = function() calls.forbidden = calls.forbidden + 1 end,
	}
	setmetatable(tt, {
		__index = function(_, k)
			if k == "private" or k == "waypoints" or k == "db" then
				calls.readSecret = calls.readSecret + 1
			end
			return nil
		end,
	})
	c.env.TomTom = tt

	local btn = findPanelButton(c, "Heading check")
	eq(calls.reg, 1, "RegisterCallback called once at panel build")
	eq(calls.hook, 0, "hooksecurefunc not used when RegisterCallback exists")
	ok(savedCb ~= nil, "callback saved")

	-- Questie-shaped waypoint handed to listener
	savedCb("ArrowTargetChanged", { 1454, 0.505, 0.505, from = "Questie", title = "Secret Quest Title" })
	c:clickOn(btn)

	local rec = facts(c, "TOMTOM")[#facts(c, "TOMTOM")]
	eq(rec.a.status, "PROVEN")
	eq(rec.a.path, "callback")
	eq(rec.a.from, "Questie")
	eq(rec.a.isValid, true, "IsValidWaypoint returned true")
	eq(rec.a.isEmpty, false, "IsCrazyArrowEmpty returned false")
	eq(rec.a.isHijacked, false, "CrazyArrowIsHijacked returned false")
	eq(rec.a.blocked, 0)
	eq(rec.a.errors, 0)
	eq(rec.a.place, "Orgrimmar")
	assertWhereFields(rec.line)
	ok(rec.line:find("path=callback", 1, true))
	ok(rec.line:find("from=Questie", 1, true))
	ok(not rec.line:find("Secret Quest Title", 1, true), "title never written")

	-- Nil waypoint counted
	savedCb("ArrowTargetChanged", nil)
	c:clickOn(btn)
	local recNil = facts(c, "TOMTOM")[#facts(c, "TOMTOM")]
	eq(recNil.a.status, "NOT RUN")
	eq(recNil.a.nilCalls, 1)
	eq(recNil.a.calls, 2)

	-- x=55 (0..100 scale) -> REFUSED
	savedCb("ArrowTargetChanged", { 1454, 55, 0.5, from = "Questie" })
	c:clickOn(btn)
	local recBad = facts(c, "TOMTOM")[#facts(c, "TOMTOM")]
	eq(recBad.a.status, "REFUSED")

	eq(calls.forbidden, 0, "no forbidden TomTom calls made")
	eq(calls.readSecret, 0, "private/waypoints/db never read")
	done()
end)

test("lab 263 heading: TOMTOM without RegisterCallback hooks SetCrazyArrow once and path=hook", function()
	local _, c, done = setup()
	installAddonLoaded(c, { TomTom = true }, { TomTom = "v3.5.0" })
	local calls = { hook = 0 }
	local hookFn = nil
	c.env.hooksecurefunc = function(tbl, method, fn)
		if tbl == c.env.TomTom and method == "SetCrazyArrow" then
			calls.hook = calls.hook + 1
			hookFn = fn
		end
	end
	c.env.TomTom = {
		SetCrazyArrow = function() end,
		IsCrazyArrowEmpty = function() return false end,
	}

	local btn = findPanelButton(c, "Heading check")
	eq(calls.hook, 1, "SetCrazyArrow hooked once")
	ok(hookFn ~= nil, "hook function installed")

	hookFn(c.env.TomTom, { 1454, 0.505, 0.505, from = "Questie" })
	c:clickOn(btn)

	local rec = facts(c, "TOMTOM")[#facts(c, "TOMTOM")]
	eq(rec.a.status, "PROVEN")
	eq(rec.a.path, "hook")
	ok(rec.line:find("path=hook", 1, true))
	done()
end)

test("lab 263 heading: SPFJOURNEY absent, bad version, no journey, valid journey, leg.text untouched, throws", function()
	-- 1. Absent
	local _, c1, done1 = setup()
	installAddonLoaded(c1, { ShortestPathForever = false })
	local touched = false
	c1.env.ShortestPathForever = setmetatable({}, { __index = function() touched = true end })
	c1:clickOn(findPanelButton(c1, "Heading check"))
	eq(touched, false, "SPF not touched when absent")
	eq(facts(c1, "SPFJOURNEY")[1].a.status, "NOT RUN")
	done1()

	-- 2. Version 3 -> REFUSED, Journey never called
	local _, c2, done2 = setup()
	installAddonLoaded(c2, { ShortestPathForever = true }, { ShortestPathForever = "1.0.0" })
	local jCalls = 0
	c2.env.ShortestPathForever = {
		API = {
			version = 3,
			minor = 0,
			Journey = function() jCalls = jCalls + 1 end,
		},
	}
	c2:clickOn(findPanelButton(c2, "Heading check"))
	eq(jCalls, 0, "Journey never called for version 3")
	eq(facts(c2, "SPFJOURNEY")[1].a.status, "REFUSED")
	done2()

	-- 3. nil, "none" -> NOT RUN; valid journey -> PROVEN & leg.text never read; throws -> REFUSED
	local _, c3, done3 = setup()
	installAddonLoaded(c3, { ShortestPathForever = true }, { ShortestPathForever = "1.2.0" })
	local forbiddenCalls = 0
	local textRead = false
	local mode = "none"
	local subCb = nil
	local leg1 = setmetatable({ mode = "walk" }, {
		__index = function(_, k) if k == "text" then textRead = true end end,
	})
	local leg2 = setmetatable({ mode = "flight" }, {
		__index = function(_, k) if k == "text" then textRead = true end end,
	})
	c3.env.ShortestPathForever = {
		API = {
			version = 1,
			minor = 2,
			Subscribe = function(fn) subCb = fn; return function() end end,
			Journey = function()
				if mode == "none" then return nil, "none" end
				if mode == "throw" then error("spf boom") end
				return {
					goal = { map = 1454, x = 0.505, y = 0.505 },
					guided = true,
					secondsLeft = 120,
					legs = { leg1, leg2 },
					index = 1,
					owner = "spf",
				}
			end,
			Navigate = function() forbiddenCalls = forbiddenCalls + 1 end,
			NavigateRoute = function() forbiddenCalls = forbiddenCalls + 1 end,
			Cancel = function() forbiddenCalls = forbiddenCalls + 1 end,
			Pause = function() forbiddenCalls = forbiddenCalls + 1 end,
			Resume = function() forbiddenCalls = forbiddenCalls + 1 end,
			SkipLeg = function() forbiddenCalls = forbiddenCalls + 1 end,
			Estimate = function() forbiddenCalls = forbiddenCalls + 1 end,
			WalkPath = function() forbiddenCalls = forbiddenCalls + 1 end,
			PlanRoute = function() forbiddenCalls = forbiddenCalls + 1 end,
			ResumeRestedXP = function() forbiddenCalls = forbiddenCalls + 1 end,
		},
	}

	local btn3 = findPanelButton(c3, "Heading check")
	c3:clickOn(btn3)
	local rNone = facts(c3, "SPFJOURNEY")[#facts(c3, "SPFJOURNEY")]
	eq(rNone.a.status, "NOT RUN")
	eq(rNone.a.reason, "no journey")
	ok(rNone.line:find("status=NOT RUN reason=no journey", 1, true))

	mode = "valid"
	if subCb then subCb("started") end
	c3:clickOn(btn3)
	local rValid = facts(c3, "SPFJOURNEY")[#facts(c3, "SPFJOURNEY")]
	eq(rValid.a.status, "PROVEN")
	eq(rValid.a.legModes, "walk,flight")
	eq(rValid.a.owner, "spf")
	eq(rValid.a.place, "Orgrimmar")
	eq(textRead, false, "leg.text never read")
	assertWhereFields(rValid.line)
	ok(rValid.line:find("modes=walk,flight", 1, true))

	mode = "throw"
	c3:clickOn(btn3)
	local rThrow = facts(c3, "SPFJOURNEY")[#facts(c3, "SPFJOURNEY")]
	eq(rThrow.a.status, "REFUSED")
	eq(forbiddenCalls, 0, "no forbidden SPF calls made")
	done3()
end)

test("lab 263 heading: SPF Subscribe error does not taint TOMTOM and marks SPFJOURNEY REFUSED", function()
	local _, c, done = setup()
	installAddonLoaded(c, { TomTom = true, ShortestPathForever = true }, { TomTom = "v3.6.0", ShortestPathForever = "1.2.0" })
	local savedCb = nil
	local tt
	tt = {
		RegisterCallback = function(_, _, fn) savedCb = fn end,
		IsCrazyArrowEmpty = function(self) return self ~= tt or savedCb == nil end,
		CrazyArrowIsHijacked = function() return false end,
		IsValidWaypoint = function(self, wp) return self == tt and type(wp) == "table" end,
	}
	c.env.TomTom = tt
	c.env.ShortestPathForever = {
		API = {
			version = 1,
			minor = 2,
			Subscribe = function() error("subscribe boom") end,
			Journey = function()
				return {
					goal = { map = 1454, x = 0.505, y = 0.505 },
					guided = true,
					secondsLeft = 60,
					legs = { { mode = "walk" } },
					index = 1,
					owner = "spf",
				}
			end,
		},
	}

	local btn = findPanelButton(c, "Heading check")
	savedCb("ArrowTargetChanged", { 1454, 0.505, 0.505, from = "Questie" })
	c:clickOn(btn)

	local ttRec = facts(c, "TOMTOM")[#facts(c, "TOMTOM")]
	eq(ttRec.a.status, "PROVEN", "TOMTOM stays PROVEN despite SPF Subscribe error")
	eq(ttRec.a.errors, 0, "TOMTOM errors unaffected by SPF Subscribe error")

	local spfRec = facts(c, "SPFJOURNEY")[#facts(c, "SPFJOURNEY")]
	eq(spfRec.a.status, "REFUSED", "SPFJOURNEY REFUSED when Subscribe errored")
	eq(spfRec.a.errors, 1, "SPFJOURNEY reports Subscribe error")
	done()
end)
