-- Tests of Net.Heading Polestar reader (2.6.3 step 04c: Next stop from Polestar.Nav.API.Target).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FORBIDDEN_NAV = { "Follow", "Unfollow", "Estimate", "Navigate", "Cancel", "Dismiss" }

local function setPlayerPos(c, mapID, x, y)
	c.env.C_Map.GetBestMapForUnit = function(unit)
		if unit == "player" then return mapID end
		return nil
	end
	c.env.C_Map.GetPlayerMapPosition = function(m, unit)
		if unit == "player" and m == mapID and x and y then
			return { GetXY = function() return x, y end }
		end
		return nil
	end
end

local function setPolestarAddonLoaded(c, loaded)
	local kept = {}
	for _, a in ipairs(c.addons) do
		if a ~= "Polestar" then kept[#kept + 1] = a end
	end
	if loaded then kept[#kept + 1] = "Polestar" end
	c.addons = kept
end

local function makeNavApi(cfg)
	local calls = { target = 0, forbidden = 0, forbiddenNames = {} }
	local navApi = {
		version = cfg.navVersion ~= nil and cfg.navVersion or 1,
		minor = cfg.navMinor ~= nil and cfg.navMinor or 1,
	}
	if cfg.targetField ~= nil then
		navApi.Target = cfg.targetField
	else
		navApi.Target = function()
			calls.target = calls.target + 1
			if cfg.throwTarget then error("polestar target boom") end
			if type(cfg.getTarget) == "function" then return cfg.getTarget() end
			return cfg.target
		end
	end
	for _, name in ipairs(FORBIDDEN_NAV) do
		navApi[name] = function()
			calls.forbidden = calls.forbidden + 1
			calls.forbiddenNames[#calls.forbiddenNames + 1] = name
			error("forbidden Polestar.Nav.API." .. name .. " called")
		end
	end
	return navApi, calls
end

local function installFakePolestar(c, cfg)
	setPolestarAddonLoaded(c, cfg.loaded ~= false)
	local navApi, calls = makeNavApi(cfg)
	calls.on = 0
	calls.onEvents = {}
	calls.onFns = {}
	calls.getRoute = 0
	calls.worldToMap = 0
	calls.zoneOf = 0
	calls.getWaypoint = 0
	local nav = nil
	if not cfg.noNav then
		nav = { API = cfg.noNavApi and nil or navApi }
		if cfg.getRoute ~= nil then
			if type(cfg.getRoute) == "function" then
				nav.GetRoute = function()
					calls.getRoute = calls.getRoute + 1
					return cfg.getRoute()
				end
			else
				nav.GetRoute = cfg.getRoute
			end
		end
		if cfg.zoneOf ~= nil then
			nav.travel = {
				ZoneOf = type(cfg.zoneOf) == "function" and function(...)
					calls.zoneOf = calls.zoneOf + 1
					return cfg.zoneOf(...)
				end or cfg.zoneOf,
			}
		end
		if cfg.navExtra then
			for k, v in pairs(cfg.navExtra) do nav[k] = v end
		end
	end
	local p = {
		API = cfg.api ~= nil and cfg.api or { version = cfg.apiVersion ~= nil and cfg.apiVersion or 1 },
		Nav = nav,
		On = cfg.onField ~= nil and cfg.onField or function(ev, fn)
			calls.on = calls.on + 1
			calls.onEvents[#calls.onEvents + 1] = ev
			calls.onFns[#calls.onFns + 1] = fn
		end,
	}
	if cfg.worldToMap ~= nil then
		p.Compat = {
			WorldToMap = type(cfg.worldToMap) == "function" and function(...)
				calls.worldToMap = calls.worldToMap + 1
				return cfg.worldToMap(...)
			end or cfg.worldToMap,
		}
	end
	if cfg.getWaypoint ~= nil then
		p.Engine = {
			GetWaypoint = type(cfg.getWaypoint) == "function" and function()
				calls.getWaypoint = calls.getWaypoint + 1
				return cfg.getWaypoint()
			end or cfg.getWaypoint,
		}
	end
	c.env.Polestar = p
	return p, calls
end

test("net.heading.polestar: not loaded never touches global Polestar table", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	setPlayerPos(r, 1413, 0.5, 0.5)
	setPolestarAddonLoaded(r, false)

	local touched = 0
	r.env.Polestar = setmetatable({}, {
		__index = function()
			touched = touched + 1
			error("Polestar global was read while addon is not loaded")
		end,
	})

	r.W.Heading.OnChange(function() end)
	eq(#r.W.Heading.Targets(), 0, "no targets when Polestar not loaded")
	eq(#r.W.ForYou(), 0, "no ForYou suggestions when Polestar not loaded")
	eq(touched, 0, "Polestar global table never touched when not loaded")

	T.clean(w)
end)

test("net.heading.polestar: missing Nav, bad version/minor, non-function Target, nil Target stay quiet and keep reader on", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	setPlayerPos(r, 1413, 0.5, 0.5)

	-- Nav missing
	local _, c1 = installFakePolestar(r, { noNav = true })
	eq(#r.W.Heading.Targets(), 0, "Nav missing -> empty")
	eq(c1.forbidden, 0, "no forbidden Nav calls")

	-- Nav.API.version == 2
	w:advance(11)
	local _, c2 = installFakePolestar(r, { navVersion = 2, target = { map = 1446, x = 0.515, y = 0.285, next = {} } })
	eq(#r.W.Heading.Targets(), 0, "version 2 -> empty")
	eq(c2.target, 0, "Target not called for version 2")
	eq(c2.forbidden, 0, "no forbidden Nav calls")

	-- minor == 0
	w:advance(11)
	local _, c3 = installFakePolestar(r, { navMinor = 0, target = { map = 1446, x = 0.515, y = 0.285, next = {} } })
	eq(#r.W.Heading.Targets(), 0, "minor 0 -> empty")
	eq(c3.target, 0, "Target not called for minor 0")
	eq(c3.forbidden, 0, "no forbidden Nav calls")

	-- minor a string
	w:advance(11)
	local _, c4 = installFakePolestar(r, { navMinor = "1", target = { map = 1446, x = 0.515, y = 0.285, next = {} } })
	eq(#r.W.Heading.Targets(), 0, "minor string -> empty")
	eq(c4.target, 0, "Target not called for string minor")
	eq(c4.forbidden, 0, "no forbidden Nav calls")

	-- Target not a function
	w:advance(11)
	local _, c5 = installFakePolestar(r, { targetField = "not_a_fn" })
	eq(#r.W.Heading.Targets(), 0, "non-function Target -> empty")
	eq(c5.forbidden, 0, "no forbidden Nav calls")

	-- Target returns nil
	w:advance(11)
	local _, c6 = installFakePolestar(r, { target = nil })
	eq(#r.W.Heading.Targets(), 0, "nil Target -> empty")
	eq(c6.target, 1, "Target called once when returning nil")
	eq(c6.forbidden, 0, "no forbidden Nav calls")

	-- Reader is STILL enabled after all the above shape mismatches and nil returns
	w:advance(11)
	local _, c7 = installFakePolestar(r, { target = { map = 1446, x = 0.515, y = 0.285, next = {} } })
	local list = r.W.Heading.Targets()
	eq(#list, 1, "reader still enabled and reads valid target")
	eq(list[1].place, "Gadgetzan", "Gadgetzan")
	eq(list[1].source, "polestar", "source is polestar")
	eq(c7.target, 1, "Target called once")
	eq(c7.forbidden, 0, "no forbidden Nav calls")

	T.clean(w)
end)

test("net.heading.polestar: Target throwing switches reader off for the session", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	setPlayerPos(r, 1413, 0.5, 0.5)
	local shouldThrow = true
	local _, calls = installFakePolestar(r, {
		getTarget = function()
			if shouldThrow then error("target exploded") end
			return { map = 1446, x = 0.515, y = 0.285, next = {} }
		end,
	})

	eq(#r.W.Heading.Targets(), 0, "throwing Target returns empty")
	eq(calls.target, 1, "Target called once before disabling")

	w:advance(15)
	shouldThrow = false
	eq(#r.W.Heading.Targets(), 0, "disabled reader stays off after TTL")
	eq(calls.target, 1, "Target not called again after error")
	eq(calls.forbidden, 0, "no forbidden Nav calls")

	T.clean(w)
end)

test("net.heading.polestar: worth-it (next table vs TravelSaved 60/180), turnin handin, fly rule, open country, combat", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	setPlayerPos(r, 1413, 0.5, 0.5)
	local currentTarget = nil
	local _, calls = installFakePolestar(r, {
		getTarget = function() return currentTarget end,
	})

	-- Combat: Target is NOT called
	r.env.InCombatLockdown = function() return true end
	currentTarget = { map = 1446, x = 0.515, y = 0.285, next = {} }
	eq(#r.W.Heading.Targets(), 0, "combat returns empty")
	eq(calls.target, 0, "Target not called in combat")
	r.env.InCombatLockdown = function() return false end

	-- Town Wuber lists with next a table -> one "next" suggestion even when TravelSaved is 60
	r.W.TravelSaved = function() return 60 end
	currentTarget = { map = 1446, x = 0.515, y = 0.285, kind = "accept", next = { map = 1413, x = 0.5, y = 0.5 } }
	local fy1 = r.W.ForYou()
	eq(#fy1, 1, "one ForYou suggestion with next table")
	eq(fy1[1].kind, "next", "kind is next")
	eq(fy1[1].place, "Gadgetzan", "place is Gadgetzan")
	eq(fy1[1].source, "polestar", "source is polestar")
	eq(fy1[1].handin, false, "non-turnin kind gives handin false")

	-- Same town with next nil and TravelSaved 60 -> none; then TravelSaved 180 -> one
	w:advance(11)
	currentTarget = { map = 1446, x = 0.515, y = 0.285, kind = "manual", next = nil }
	r.W.TravelSaved = function() return 60 end
	eq(#r.W.Heading.Targets(), 0, "next nil + TravelSaved 60 -> none")
	eq(#r.W.ForYou(), 0, "ForYou empty when TravelSaved 60")

	w:advance(11)
	r.W.TravelSaved = function() return 180 end
	local fy2 = r.W.ForYou()
	eq(#fy2, 1, "next nil + TravelSaved 180 -> one suggestion")
	eq(fy2[1].kind, "next", "kind is next")
	eq(fy2[1].place, "Gadgetzan", "place is Gadgetzan")
	eq(fy2[1].handin, false, "manual kind gives handin false")

	-- kind == "turnin" -> handin true
	w:advance(11)
	currentTarget = { map = 1446, x = 0.515, y = 0.285, kind = "turnin", next = {} }
	local listTurnin = r.W.Heading.Targets()
	eq(#listTurnin, 1, "turnin target present")
	eq(listTurnin[1].handin, true, "turnin sets handin true")
	local fyTurnin = r.W.ForYou()
	eq(fyTurnin[1].handin, true, "ForYou carries handin true")

	-- kind == "fly" with next nil -> none (even with high TravelSaved)
	w:advance(11)
	r.W.TravelSaved = function() return 600 end
	currentTarget = { map = 1446, x = 0.515, y = 0.285, kind = "fly", next = nil }
	eq(#r.W.Heading.Targets(), 0, "fly with next nil -> none")
	eq(#r.W.ForYou(), 0, "ForYou empty for fly with next nil")

	-- kind == "fly" with next a table -> one
	w:advance(11)
	currentTarget = { map = 1446, x = 0.515, y = 0.285, kind = "fly", next = { map = 1413, x = 0.5, y = 0.5 } }
	local listFly = r.W.Heading.Targets()
	eq(#listFly, 1, "fly with next table -> one target")
	eq(listFly[1].place, "Gadgetzan", "fly landing place is Gadgetzan")
	eq(listFly[1].handin, false, "fly kind gives handin false")

	-- Open country (no place) -> none
	w:advance(11)
	currentTarget = { map = 1446, x = 0.50, y = 0.50, kind = "accept", next = {} }
	eq(#r.W.Heading.Targets(), 0, "open country gives no target")

	eq(calls.forbidden, 0, "no forbidden Nav calls in any case")
	T.clean(w)
end)

local function reloadHeading(W, env)
	local fn, err = loadfile("Wuber/Net/Heading.lua")
	if not fn then error("reloadHeading: " .. tostring(err), 0) end
	setfenv(fn, env)
	local savedMod = W.Module
	W.Module = function() return {} end
	local okLoad, rerr = pcall(fn, "Wuber", W)
	W.Module = savedMod
	if not okLoad then error(rerr, 0) end
end

test("net.heading.polestar: watch registers STEP_CHANGED once only after OnChange; API.version 2 skips On but still reads", function()
	-- Case A: API.version 1 -> On("STEP_CHANGED", fire) called once after OnChange
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	reloadHeading(r.W, r.env)

	setPlayerPos(r, 1413, 0.5, 0.5)
	local currentTarget = { map = 1446, x = 0.515, y = 0.285, next = {} }
	local _, calls = installFakePolestar(r, {
		apiVersion = 1,
		getTarget = function() return currentTarget end,
	})

	eq(calls.on, 0, "Polestar.On not called before W.Heading.OnChange")

	local notified = 0
	r.W.Heading.OnChange(function() notified = notified + 1 end)
	eq(calls.on, 1, "Polestar.On called once after OnChange")
	eq(calls.onEvents[1], "STEP_CHANGED", "registered event is STEP_CHANGED")
	eq(type(calls.onFns[1]), "function", "callback is a function")

	-- Second OnChange does not re-register
	r.W.Heading.OnChange(function() end)
	eq(calls.on, 1, "Polestar.On still called only once")

	-- Firing STEP_CHANGED notifies listener
	calls.onFns[1]()
	w:advance(0.1)
	eq(notified, 1, "STEP_CHANGED signal notifies Heading listener")
	eq(calls.forbidden, 0, "no forbidden Nav calls")
	T.clean(w)

	-- Case B: Polestar.API.version 2 -> On not called, reading still works
	local w2 = T.newWorld()
	local r2 = T.rider(w2)
	T.settle(w2)

	setPlayerPos(r2, 1413, 0.5, 0.5)
	local _, calls2 = installFakePolestar(r2, {
		apiVersion = 2,
		navVersion = 1,
		navMinor = 1,
		target = { map = 1446, x = 0.515, y = 0.285, next = {} },
	})

	r2.W.Heading.OnChange(function() end)
	eq(calls2.on, 0, "Polestar.On not called when Polestar.API.version == 2")

	local list2 = r2.W.Heading.Targets()
	eq(#list2, 1, "reading still works when Polestar.API.version == 2")
	eq(list2[1].place, "Gadgetzan", "place is Gadgetzan")
	eq(calls2.forbidden, 0, "no forbidden Nav calls")
	T.clean(w2)
end)

test("net.heading.polestar: next stop in same place as 04b hand-in merges into one ForYou suggestion", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	r.player.faction = "Horde"
	setPlayerPos(r, 1413, 0.5, 0.5)

	local p = r:setPolestar({
		codexLoaded = true,
		ready = { [42] = true },
		quests = {
			[42] = { ["end"] = { npc = { 7 } } },
		},
		npcs = {
			[7] = { faction = "H", spawns = { { map = 1446, x = 51.4, y = 26.4 } } }, -- Gadgetzan
		},
	})
	local navApi, calls = makeNavApi({
		target = { map = 1446, x = 0.515, y = 0.285, kind = "turnin", next = {} },
	})
	p.Nav = { API = navApi }
	p.On = function() end

	r:setQuestLog({
		{ title = "Tanaris", isHeader = true },
		{ title = "Ready Quest", isHeader = false, questID = 42 },
	})

	local list = r.W.ForYou()
	local gadgCount = 0
	local gadgItem = nil
	for i = 1, #list do
		if list[i].place == "Gadgetzan" then
			gadgCount = gadgCount + 1
			gadgItem = list[i]
		end
	end
	eq(gadgCount, 1, "hand-in and next stop at Gadgetzan collapse to one suggestion")
	eq(gadgItem.kind, "handin", "merged entry keeps handin kind")
	eq(gadgItem.next, true, "merged entry marked next = true")
	eq(calls.target, 1, "Nav.API.Target called once")
	eq(calls.forbidden, 0, "no forbidden Nav calls")

	T.clean(w)
end)

local function installRealEkWorld(c)
	-- Map a few real Eastern Kingdoms positions so W.PlaceWorld/W.WorldPos match W.TAXI.nodes[10] (The Sepulcher).
	c.env.C_Map.GetWorldPosFromMapPos = function(mapID, vec)
		if type(vec) ~= "table" then return nil end
		local x, y = vec.x, vec.y
		if mapID == 1458 then return 0, { x = 1568.6, y = 268.0, GetXY = function() return 1568.6, 268.0 end } end -- Undercity
		if mapID == 1424 and y > 0.4 then return 0, { x = -711.5, y = -515.5, GetXY = function() return -711.5, -515.5 end } end -- Southshore
		if mapID == 1424 and y <= 0.4 then return 0, { x = -0.1, y = -859.9, GetXY = function() return -0.1, -859.9 end } end -- Tarren Mill
		if mapID == 1454 then return 1, { x = 1677.6, y = -4315.7, GetXY = function() return 1677.6, -4315.7 end } end -- Orgrimmar
		if mapID == 1411 then return 1, { x = 1350.0, y = -4350.0, GetXY = function() return 1350.0, -4350.0 end } end -- Durotar
		if mapID == 1421 and x and y then return 0, { x = 600.0, y = 1400.0, GetXY = function() return 600.0, 1400.0 end } end -- Silverpine open country
		return nil
	end
end

test("net.heading.polestar: multi-leg zeppelin route to Silverpine NW hills resolves nearest usable summon place (Horde vs Alliance)", function()
	-- Case 1: Horde, final stop closer to The Sepulcher -> The Sepulcher
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.player.faction = "Horde"
	setPlayerPos(r, 1411, 0.508, 0.138) -- Durotar zeppelin tower
	installRealEkWorld(r)
	r.W.TravelSaved = function() return 60 end

	local routeSep = {
		{ from = { c = 1, wx = 1320, wy = -4380, map = 1411 }, to = { c = 0, wx = 2060, wy = 290, map = 1420 }, mode = "zeppelin" },
		{ from = { c = 0, wx = 2060, wy = 290, map = 1420 }, to = { c = 0, wx = 600.0, wy = 1400.0, map = 1421 }, mode = "walk" },
	}
	local _, c1 = installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = { map = 1420, x = 0.61, y = 0.59 } },
		getRoute = function() return routeSep, 1 end,
		worldToMap = function(cont, wx, wy, mapID)
			if cont == 0 and mapID == 1421 and wx == 600.0 and wy == 1400.0 then
				return 38.0, 18.0 -- Silverpine NW hills (open country, > 0.08 from The Sepulcher & SFK)
			end
			return nil
		end,
	})

	local listSep = r.W.Heading.Targets()
	eq(#listSep, 1, "Horde zeppelin route gives one target")
	eq(listSep[1].place, "The Sepulcher", "final stop near Sepulcher maps to The Sepulcher")
	eq(listSep[1].source, "polestar", "source is polestar")
	eq(c1.getRoute, 1, "GetRoute called once")
	eq(c1.worldToMap, 1, "Compat.WorldToMap called once")
	eq(c1.forbidden, 0, "no forbidden Nav calls")
	eq(routeSep[2].to.map, 1421, "route table not mutated")
	T.clean(w)

	-- Case 2: Horde, final stop closer to Undercity -> Undercity
	local w2 = T.newWorld()
	local r2 = T.rider(w2)
	T.settle(w2)
	r2.player.faction = "Horde"
	setPlayerPos(r2, 1411, 0.508, 0.138)
	installRealEkWorld(r2)
	r2.W.TravelSaved = function() return 60 end

	local routeUC = {
		{ to = { c = 0, wx = 1350.0, wy = 650.0, map = 1421 }, mode = "walk" },
	}
	local _, c2 = installFakePolestar(r2, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = { map = 1420, x = 0.61, y = 0.59 } },
		getRoute = function() return routeUC, 1 end,
		worldToMap = function(cont, wx, wy, mapID)
			if cont == 0 and mapID == 1421 then return 38.0, 18.0 end
			return nil
		end,
	})

	local listUC = r2.W.Heading.Targets()
	eq(#listUC, 1, "Horde route closer to UC gives one target")
	eq(listUC[1].place, "Undercity", "final stop near UC maps to Undercity")
	eq(c2.forbidden, 0, "no forbidden Nav calls")
	T.clean(w2)

	-- Case 3: Alliance, same route -> skips Horde-only Undercity/The Sepulcher/Tarren Mill, picks Southshore
	local w3 = T.newWorld()
	local r3 = T.rider(w3)
	T.settle(w3)
	r3.player.faction = "Alliance"
	setPlayerPos(r3, 1411, 0.508, 0.138)
	installRealEkWorld(r3)
	r3.W.TravelSaved = function() return 60 end

	local _, c3 = installFakePolestar(r3, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "boat", next = { map = 1421, x = 0.38, y = 0.18 } },
		getRoute = function() return routeSep, 1 end,
		worldToMap = function(cont, wx, wy, mapID)
			if cont == 0 and mapID == 1421 then return 38.0, 18.0 end
			return nil
		end,
	})

	local listA = r3.W.Heading.Targets()
	eq(#listA, 1, "Alliance route gives one target")
	eq(listA[1].place, "Southshore", "Alliance gets nearest usable Alliance town (Southshore)")
	eq(c3.forbidden, 0, "no forbidden Nav calls")
	T.clean(w3)

	-- Case 4: Alliance when final stop lands directly on Undercity (city) -> skips unusable city, picks Southshore
	local w4 = T.newWorld()
	local r4 = T.rider(w4)
	T.settle(w4)
	r4.player.faction = "Alliance"
	setPlayerPos(r4, 1411, 0.508, 0.138)
	installRealEkWorld(r4)
	r4.W.TravelSaved = function() return 60 end

	local _, c4 = installFakePolestar(r4, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = { map = 1458, x = 0.5, y = 0.5 } },
		getRoute = function() return { { to = { c = 0, wx = 1568.6, wy = 268.0, map = 1458 } } }, 1 end,
		worldToMap = function(cont, wx, wy, mapID)
			if cont == 0 and mapID == 1458 then return 50.0, 50.0 end
			return nil
		end,
	})

	local listA2 = r4.W.Heading.Targets()
	eq(#listA2, 1, "Alliance route ending on Undercity gives one target")
	eq(listA2[1].place, "Chillwind Camp", "unusable enemy city falls back to nearest usable Alliance town (Chillwind Camp)")
	eq(c4.forbidden, 0, "no forbidden Nav calls")
	T.clean(w4)
end)

test("net.heading.polestar: ZoneOf candidate map, onlyTownOn fallback, and Engine.GetWaypoint fallback", function()
	-- ZoneOf resolves nil to.map -> Horde Silverpine without world coords uses sole usable town (The Sepulcher)
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.player.faction = "Horde"
	setPlayerPos(r, 1411, 0.508, 0.138)
	r.env.C_Map.GetWorldPosFromMapPos = function() return nil end

	local _, c1 = installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = { map = 1420, x = 0.61, y = 0.59 } },
		getRoute = function() return { { to = { c = 0, wx = 600, wy = 1400 } } }, 1 end,
		zoneOf = function(toMap, cont, wx, wy)
			if toMap == nil and cont == 0 then return 1421 end
			return nil
		end,
		worldToMap = function(cont, wx, wy, mapID)
			if cont == 0 and mapID == 1421 then return 38.0, 18.0 end
			return nil
		end,
	})

	local l1 = r.W.Heading.Targets()
	eq(#l1, 1, "ZoneOf + onlyTownOn fallback yields one target")
	eq(l1[1].place, "The Sepulcher", "sole usable Horde town on Silverpine is The Sepulcher")
	eq(c1.zoneOf, 1, "ZoneOf called")
	eq(c1.forbidden, 0, "no forbidden Nav calls")

	-- GetRoute absent -> falls back to Engine.GetWaypoint (with 0..100 normalization)
	w:advance(11)
	local _, c2 = installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = { map = 1420, x = 0.61, y = 0.59 } },
		getWaypoint = function() return { map = 1446, x = 51.5, y = 28.5 } end, -- Gadgetzan in 0..100
	})
	local l2 = r.W.Heading.Targets()
	eq(#l2, 1, "GetWaypoint fallback yields one target")
	eq(l2[1].place, "Gadgetzan", "GetWaypoint resolves to Gadgetzan")
	eq(c2.getWaypoint, 1, "Engine.GetWaypoint called")
	eq(c2.forbidden, 0, "no forbidden Nav calls")

	-- GetRoute absent and Compat.WorldToMap absent -> direct to.map/to.x/to.y normalized
	w:advance(11)
	installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "boat", next = { map = 1446, x = 0.5, y = 0.3 } },
		getRoute = function() return { { to = { map = 1446, x = 51.5, y = 28.5 } } }, 1 end,
	})
	local l3 = r.W.Heading.Targets()
	eq(#l3, 1, "direct to.map/x/y fallback yields one target")
	eq(l3[1].place, "Gadgetzan", "direct to.map/x/y resolves to Gadgetzan")

	T.clean(w)
end)

test("net.heading.polestar: missing or throwing internals fall back cleanly without disabling reader", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	setPlayerPos(r, 1413, 0.5, 0.5)

	-- All internals throw errors on a travel target -> falls back to t (Gadgetzan) and keeps reader enabled
	local _, c1 = installFakePolestar(r, {
		target = { map = 1446, x = 0.515, y = 0.285, kind = "zeppelin", next = { map = 1420, x = 0.5, y = 0.5 } },
		getRoute = function() error("GetRoute boom") end,
		zoneOf = function() error("ZoneOf boom") end,
		worldToMap = function() error("WorldToMap boom") end,
		getWaypoint = function() error("GetWaypoint boom") end,
	})
	local l1 = r.W.Heading.Targets()
	eq(#l1, 1, "throwing internals fall back to Target() result")
	eq(l1[1].place, "Gadgetzan", "fallback keeps Gadgetzan")
	eq(c1.getRoute, 1, "GetRoute was attempted")
	eq(c1.getWaypoint, 1, "GetWaypoint was attempted as fallback")
	eq(c1.forbidden, 0, "no forbidden Nav calls")

	-- Reader still enabled after throwing internals: WorldToMap/ZoneOf throw inside valid GetRoute
	w:advance(11)
	r.player.faction = "Horde"
	r.env.C_Map.GetWorldPosFromMapPos = function() return nil end
	local _, c2 = installFakePolestar(r, {
		target = { map = 1446, x = 0.515, y = 0.285, kind = "zeppelin", next = { map = 1420, x = 0.5, y = 0.5 } },
		getRoute = function() return { { to = { c = 0, wx = 600, wy = 1400, map = 1421 } } }, 1 end,
		zoneOf = function() error("ZoneOf boom 2") end,
		worldToMap = function() error("WorldToMap boom 2") end,
		getWaypoint = function() error("GetWaypoint boom 2") end,
	})
	local l2 = r.W.Heading.Targets()
	eq(#l2, 1, "reader still enabled after throwing internals")
	eq(l2[1].place, "The Sepulcher", "still resolves via onlyTownOn(1421) when WorldToMap throws")
	eq(c2.worldToMap, 2, "WorldToMap was attempted for each distinct candidate map (to.map and t.map)")
	eq(c2.zoneOf, 1, "ZoneOf was attempted")
	eq(c2.forbidden, 0, "no forbidden Nav calls")

	-- Missing internals completely -> falls back cleanly
	w:advance(11)
	installFakePolestar(r, {
		target = { map = 1446, x = 0.515, y = 0.285, kind = "boat", next = { map = 1434, x = 0.27, y = 0.77 } },
	})
	local l3 = r.W.Heading.Targets()
	eq(#l3, 1, "missing internals fall back to Target()")
	eq(l3[1].place, "Gadgetzan", "fallback keeps Gadgetzan")

	T.clean(w)
end)

test("net.heading.polestar: manual pin ignores GetRoute; travel kind with next=nil uses route when present", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.player.faction = "Horde"
	setPlayerPos(r, 1413, 0.5, 0.5)
	r.W.TravelSaved = function() return 180 end

	-- Manual pin with no travel leg ignores GetRoute / GetWaypoint
	local _, c1 = installFakePolestar(r, {
		target = { map = 1446, x = 0.515, y = 0.285, kind = "manual", next = nil },
		getRoute = function() return { { to = { map = 1458, x = 0.5, y = 0.5 } } }, 1 end,
		getWaypoint = function() return { map = 1458, x = 0.5, y = 0.5 } end,
	})
	local l1 = r.W.Heading.Targets()
	eq(#l1, 1, "manual pin returns target")
	eq(l1[1].place, "Gadgetzan", "manual pin keeps Target() place")
	eq(c1.getRoute, 0, "GetRoute not called for manual pin")
	eq(c1.getWaypoint, 0, "GetWaypoint not called for manual pin")

	-- Travel kind (fly) with next = nil and a route -> resolves to route's final stop
	w:advance(11)
	r.W.TravelSaved = function() return 60 end
	local _, c2 = installFakePolestar(r, {
		target = { map = 1446, x = 0.515, y = 0.285, kind = "fly", next = nil },
		getRoute = function() return { { to = { map = 1458, x = 0.5, y = 0.5 } } }, 1 end,
	})
	local l2 = r.W.Heading.Targets()
	eq(#l2, 1, "fly with next=nil and route resolves final stop")
	eq(l2[1].place, "Undercity", "fly route resolves to Undercity")
	eq(c2.getRoute, 1, "GetRoute called for fly with next=nil")

	-- Travel kind (fly) with next = nil and NO internals -> still returns nil
	w:advance(11)
	r.W.TravelSaved = function() return 600 end
	installFakePolestar(r, {
		target = { map = 1446, x = 0.515, y = 0.285, kind = "fly", next = nil },
	})
	eq(#r.W.Heading.Targets(), 0, "fly with next=nil and no internals still returns nil")

	-- Travel kind (hearth) with next = nil and a route -> resolves to route's final stop
	w:advance(11)
	r.W.TravelSaved = function() return 60 end
	installFakePolestar(r, {
		target = { map = 1411, x = 0.5, y = 0.5, kind = "hearth", next = nil },
		getRoute = function() return { { to = { map = 1434, x = 0.27, y = 0.77 } } }, 1 end,
	})
	local l3 = r.W.Heading.Targets()
	eq(#l3, 1, "hearth with next=nil and route resolves final stop")
	eq(l3[1].place, "Booty Bay", "hearth route resolves to Booty Bay")

	-- All 8 travel kinds with next = nil resolve via GetRoute
	for _, kind in ipairs({ "fly", "boat", "zeppelin", "airship", "tram", "portal", "hearth", "teleport" }) do
		w:advance(11)
		installFakePolestar(r, {
			target = { map = 1411, x = 0.508, y = 0.138, kind = kind, next = nil },
			getRoute = function() return { { to = { map = 1458, x = 0.5, y = 0.5 } } }, 1 end,
		})
		local lk = r.W.Heading.Targets()
		eq(#lk, 1, kind .. " with next=nil resolves one target")
		eq(lk[1].place, "Undercity", kind .. " with next=nil resolves to Undercity")
	end

	-- turnin multi-leg route preserves handin = true
	w:advance(11)
	installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "turnin", next = { map = 1420, x = 0.61, y = 0.59 } },
		getRoute = function() return { { to = { map = 1458, x = 0.5, y = 0.5 } } }, 1 end,
	})
	local lt = r.W.Heading.Targets()
	eq(#lt, 1, "turnin multi-leg route gives one target")
	eq(lt[1].place, "Undercity", "turnin multi-leg route resolves to Undercity")
	eq(lt[1].handin, true, "turnin multi-leg route keeps handin = true")

	eq(c1.forbidden + c2.forbidden, 0, "no forbidden Nav calls")
	T.clean(w)
end)

test("net.heading.polestar: WorldToMap -> C_Map fallthrough, nil-override fallback, malformed legs, Alliance onlyTownOn", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.player.faction = "Horde"
	setPlayerPos(r, 1411, 0.508, 0.138)
	r.W.TravelSaved = function() return 60 end

	local cUC, wxUC, wyUC = r.W.WorldPos(1458, 0.5, 0.5)
	ok(cUC ~= nil, "harness has Undercity world coords")

	-- WorldToMap throws -> falls through to C_Map.GetMapPosFromWorldPos
	installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = {} },
		getRoute = function() return { { to = { c = cUC, wx = wxUC, wy = wyUC, map = 1458 } } }, 1 end,
		worldToMap = function() error("WorldToMap exploded") end,
	})
	local l1 = r.W.Heading.Targets()
	eq(#l1, 1, "WorldToMap throw falls through to C_Map.GetMapPosFromWorldPos")
	eq(l1[1].place, "Undercity", "resolved to Undercity via C_Map fallthrough")

	-- No candidate maps at all (to.map nil, ZoneOf nil, t.map invalid) -> C_Map.GetMapPosFromWorldPos(c, vec, nil)
	w:advance(11)
	installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = {} },
		getRoute = function() return { { to = { c = cUC, wx = wxUC, wy = wyUC } } }, 1 end,
	})
	local l2 = r.W.Heading.Targets()
	eq(#l2, 1, "nil-override GetMapPosFromWorldPos resolves without to.map")
	eq(l2[1].place, "Undercity", "nil-override resolves to Undercity")

	-- Malformed legs tables fall back cleanly to Target()
	local fallbackTarget = { map = 1446, x = 0.515, y = 0.285, kind = "accept", next = {} }
	for i, badLegs in ipairs({ {}, { "not_a_table" }, { { to = "not_a_table" } }, { { to = { c = -1, wx = 1, wy = 2 } } } }) do
		w:advance(11)
		installFakePolestar(r, {
			target = fallbackTarget,
			getRoute = function() return badLegs, 1 end,
		})
		local lb = r.W.Heading.Targets()
		eq(#lb, 1, "malformed legs #" .. i .. " falls back")
		eq(lb[1].place, "Gadgetzan", "malformed legs #" .. i .. " keeps Gadgetzan")
	end

	-- Alliance onlyTownOn on Silverpine Forest (1421) returns none when world positions unavailable
	w:advance(11)
	r.player.faction = "Alliance"
	local origGetWorld = r.env.C_Map.GetWorldPosFromMapPos
	r.env.C_Map.GetWorldPosFromMapPos = function() return nil end
	installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = {} },
		getRoute = function() return { { to = { map = 1421, x = 0.25, y = 0.12 } } }, 1 end,
	})
	eq(#r.W.Heading.Targets(), 0, "Alliance onlyTownOn on Silverpine returns empty")
	r.env.C_Map.GetWorldPosFromMapPos = origGetWorld

	T.clean(w)
end)

test("net.heading.polestar: Case 6 — Ride tab quick places surface Undercity for Orgrimmar->Silverpine Polestar route", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde" })
	T.settle(w)
	local W = r.W

	r.player.faction = "Horde"
	setPlayerPos(r, 1411, 0.508, 0.138) -- Orgrimmar zeppelin tower in Durotar
	installRealEkWorld(r)
	W.TravelSaved = function() return 60 end

	-- Open driver in Undercity plus competing drivers elsewhere so Undercity only leads via ForYou
	local now = r.env.GetTime()
	W.drivers = {
		["bb1"] = { name = "Bob One", key = "bb1", dest = "Booty Bay", price = 5000, state = "open", team = 3, heard = now },
		["bb2"] = { name = "Bob Two", key = "bb2", dest = "Booty Bay", price = 5000, state = "open", team = 3, heard = now },
		["gz1"] = { name = "Gaz One", key = "gz1", dest = "Gadgetzan", price = 5000, state = "open", team = 3, heard = now },
		["gz2"] = { name = "Gaz Two", key = "gz2", dest = "Gadgetzan", price = 5000, state = "open", team = 3, heard = now },
		["kg1"] = { name = "Kar One", key = "kg1", dest = "Kargath", price = 5000, state = "open", team = 3, heard = now },
		["kg2"] = { name = "Kar Two", key = "kg2", dest = "Kargath", price = 5000, state = "open", team = 3, heard = now },
		["uc1"] = { name = "Mia Runner", key = "uc1", dest = "Undercity", price = 10000, state = "open", team = 3, heard = now },
	}

	local route = {
		{ from = { c = 1, wx = 1320, wy = -4380, map = 1411 }, to = { c = 0, wx = 2060, wy = 290, map = 1420 }, mode = "zeppelin" },
		{ from = { c = 0, wx = 2060, wy = 290, map = 1420 }, to = { c = 0, wx = 1350.0, wy = 650.0, map = 1421 }, mode = "walk" },
	}
	installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = { map = 1420, x = 0.61, y = 0.59 } },
		getRoute = function() return route, 1 end,
		worldToMap = function(cont, wx, wy, mapID)
			if cont == 0 and mapID == 1421 then return 38.0, 18.0 end
			return nil
		end,
	})
	W.ForYouInvalidate()

	local fy = W.ForYou()
	local hasUC = false
	for _, it in ipairs(fy or {}) do
		if it.place == "Undercity" and it.kind == "next" then hasUC = true end
	end
	ok(hasUC, "W.ForYou includes Undercity next-stop suggestion")

	local CardsMod = W.Mod("UI.Rider.Cards")
	local vis = CardsMod.forYouVisible()
	local visUC = false
	for _, it in ipairs(vis or {}) do
		if it.place == "Undercity" then visUC = true end
	end
	ok(visUC, "CardsMod.forYouVisible includes Undercity")

	-- Open Simple mode Ride tab ("Where to?") and verify Undercity appears in quick-place tiles
	W.db.coach = true
	W.db.advanced = false
	W.UI.state.homeList = false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	local home = W.UI.state.screens.home
	ok(home and home.where and home.where:IsShown(), "Ride tab Where to? quick places shown")
	local tileUC = false
	for i = 1, 3 do
		local t = home.where.tiles[i]
		if t and t.place == "Undercity" then tileUC = true end
	end
	ok(tileUC, "Undercity appears among Ride tab quick-place tiles")

	T.clean(w)
end)
