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
	local p = {
		API = cfg.api ~= nil and cfg.api or { version = cfg.apiVersion ~= nil and cfg.apiVersion or 1 },
		Nav = cfg.noNav and nil or { API = cfg.noNavApi and nil or navApi },
		On = cfg.onField ~= nil and cfg.onField or function(ev, fn)
			calls.on = calls.on + 1
			calls.onEvents[#calls.onEvents + 1] = ev
			calls.onFns[#calls.onFns + 1] = fn
		end,
	}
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
