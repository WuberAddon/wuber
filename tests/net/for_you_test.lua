-- Tests of Net.ForYou (2.6.3 step 04a: Hearthstone & quests, own game only).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function addDriver(c, key, name, dest, price, state)
	c.W.drivers[key] = {
		key = key,
		name = name,
		addr = name,
		dest = dest,
		price = price or 5000,
		state = state or "open",
		heard = c.env.GetTime(),
	}
end

test("net.for_you: contract (registered, deps, header, public names); idle with no hearth cooldown and no quests", function()
	local W, w, r, Mod = T.contract("Net.ForYou", "tests/net/for_you_test.lua", {
		["W.ForYou"] = "function",
	})
	ok(Mod, "W.Mod(\"Net.ForYou\")")
	local sent = #w.addonLog
	local list = W.ForYou()
	eq(type(list), "table", "returns a list")
	eq(#list, 0, "empty when no cooldown and no quests")
	eq(#w.addonLog, sent, "nothing sent")
	T.clean(w)
end)

test("net.for_you: home only while Hearthstone (6948) is on cooldown; secret/unreadable or unknown bind gives nothing", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	r:setBindLocation("Orgrimmar")
	-- Not on cooldown -> nothing
	r:setItemCooldown(6948, 0, 0, 1)
	eq(#r.W.ForYou(), 0, "ready hearthstone gives no home suggestion")

	-- On cooldown (dur > 1.5, still active) -> home suggestion with best open driver
	addDriver(r, "d1", "Slowlock", "Orgrimmar", 9000, "open")
	addDriver(r, "d2", "Fastlock", "Orgrimmar", 2000, "open")
	addDriver(r, "d3", "Busylock", "Orgrimmar", 500, "busy")
	local t0 = r.env.GetTime()
	r:setItemCooldown(6948, t0, 1800, 1)
	local list = r.W.ForYou()
	eq(#list, 1, "one home suggestion")
	eq(list[1].kind, "home", "kind is home")
	eq(list[1].place, "Orgrimmar", "place is Orgrimmar")
	eq(list[1].driver.name, "Fastlock", "best open driver picked (busy skipped)")

	-- Secret cooldown -> treated as not on cooldown (nothing)
	r:secret("GetItemCooldown")
	r:fire("BAG_UPDATE_COOLDOWN")
	eq(#r.W.ForYou(), 0, "secret cooldown gives nothing")
	r:unsecret()

	-- Unreadable cooldown (missing API) -> nothing
	local savedCItem, savedGlobal, savedCont = r.env.C_Item.GetItemCooldown, r.env.GetItemCooldown, r.env.C_Container
	r.env.C_Item.GetItemCooldown = false
	r.env.GetItemCooldown = false
	r.env.C_Container = false
	r:fire("BAG_UPDATE_COOLDOWN")
	eq(#r.W.ForYou(), 0, "missing cooldown API gives nothing")
	r.env.C_Item.GetItemCooldown, r.env.GetItemCooldown, r.env.C_Container = savedCItem, savedGlobal, savedCont

	-- Bind location Wuber has no place for -> nothing
	r:setBindLocation("Nowhere Inn")
	r:setItemCooldown(6948, r.env.GetTime(), 1800, 1)
	eq(#r.W.ForYou(), 0, "unknown bind location gives nothing")

	-- Secret bind location -> nothing
	r:secret("GetBindLocation")
	r:fire("BAG_UPDATE_COOLDOWN")
	eq(#r.W.ForYou(), 0, "secret bind location gives nothing")
	r:unsecret()

	T.clean(w)
end)

test("net.for_you: quest counts per zone (headers present/absent, unknown dropped, Tanaris -> Gadgetzan, no titles stored)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	-- Headers absent: quests without a header above them produce nothing
	r:setQuestLog({
		{ title = "Secret Quest Title Alpha", isHeader = false },
		{ title = "Secret Quest Title Beta", isHeader = false },
	})
	eq(#r.W.ForYou(), 0, "quests without headers produce no zone suggestion")

	-- Headers present: Tanaris (2 quests), Unknown Zone (3 quests -> dropped), Winterspring (1 quest)
	addDriver(r, "dg", "GadgLock", "Gadgetzan", 4000, "open")
	r:setQuestLog({
		{ title = "Unknown Zone", isHeader = true },
		{ title = "Hidden Title One", isHeader = false },
		{ title = "Hidden Title Two", isHeader = false },
		{ title = "Hidden Title Three", isHeader = false },
		{ title = "Tanaris", isHeader = true },
		{ title = "Wastewander Justice", isHeader = false },
		{ title = "Water Pouch Bounty", isHeader = false },
		{ title = "Winterspring", isHeader = true },
		{ title = "Winterfall Activity", isHeader = false },
	})
	local list = r.W.ForYou()
	eq(#list, 2, "unknown zone dropped, 2 known zones kept")
	eq(list[1].kind, "quests", "first is quests")
	eq(list[1].place, "Gadgetzan", "Tanaris quests count for open Gadgetzan driver")
	eq(list[1].count, 2, "Tanaris count is 2")
	eq(list[1].driver.name, "GadgLock", "Gadgetzan driver attached")
	eq(list[2].kind, "quests", "second is quests")
	eq(list[2].place, "Winterspring", "Winterspring zone kept even with no driver")
	eq(list[2].count, 1, "Winterspring count is 1")
	eq(list[2].driver, nil, "no driver for Winterspring -> nil")

	-- Never keep quest titles anywhere in the returned suggestion tables
	for _, item in ipairs(list) do
		for _, v in pairs(item) do
			if type(v) == "string" then
				ok(v ~= "Wastewander Justice" and v ~= "Water Pouch Bounty" and v ~= "Winterfall Activity" and v ~= "Hidden Title One",
					"no quest title stored in suggestion: " .. v)
			end
		end
	end

	T.clean(w)
end)

test("net.for_you: never in combat, 10s cache throttle, event invalidation, 3-item cap and order", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	r:setBindLocation("Orgrimmar")
	r:setItemCooldown(6948, r.env.GetTime(), 1800, 1)
	r:setQuestLog({
		{ title = "Tanaris", isHeader = true },
		{ title = "Q1", isHeader = false },
		{ title = "Q2", isHeader = false },
		{ title = "Q3", isHeader = false },
		{ title = "Winterspring", isHeader = true },
		{ title = "Q4", isHeader = false },
		{ title = "Q5", isHeader = false },
		{ title = "Silithus", isHeader = true },
		{ title = "Q6", isHeader = false },
	})

	-- 3 quest zones + 1 home -> capped at 3, quests before home (so 3 quests, home pushed out)
	local list = r.W.ForYou()
	eq(#list, 3, "capped at 3 items")
	eq(list[1].place, "Tanaris", "1st by count")
	eq(list[2].place, "Winterspring", "2nd by count")
	eq(list[3].place, "Silithus", "3rd by count (home pushed out by 3-item cap)")

	-- Within 10s with no invalidating event -> returns cached result even if quest log mutated silently
	r:setQuestLog({
		{ title = "Tanaris", isHeader = true },
		{ title = "Q1", isHeader = false },
	}, false) -- fire=false: no QUEST_LOG_UPDATE
	local cached = r.W.ForYou()
	eq(#cached, 3, "cached within 10s without event")

	-- Advance 10s -> rebuilds and sees new quest log + home
	w:advance(10)
	local rebuilt = r.W.ForYou()
	eq(#rebuilt, 2, "rebuilt after 10s: 1 quest zone + 1 home")
	eq(rebuilt[1].kind, "quests", "quests before home")
	eq(rebuilt[1].place, "Tanaris", "Tanaris")
	eq(rebuilt[2].kind, "home", "home after quests")
	eq(rebuilt[2].place, "Orgrimmar", "Orgrimmar")

	-- In combat -> never rebuilds even if QUEST_LOG_UPDATE fired
	r.player.combat = true
	r:setQuestLog({}, true) -- fires QUEST_LOG_UPDATE while in combat
	local duringCombat = r.W.ForYou()
	eq(#duringCombat, 2, "never rebuilds in combat")

	-- Out of combat -> rebuilds on next call
	r.player.combat = false
	local afterCombat = r.W.ForYou()
	eq(#afterCombat, 1, "rebuilds out of combat (only home left)")
	eq(afterCombat[1].kind, "home", "home remains")

	-- DRIVERS event invalidates cache immediately (< 10s)
	addDriver(r, "dorg", "OrgLock", "Orgrimmar", 1000, "open")
	r.W.Fire("DRIVERS")
	local withDriver = r.W.ForYou()
	eq(withDriver[1].driver and withDriver[1].driver.name, "OrgLock", "DRIVERS event invalidates cache immediately")

	T.clean(w)
end)

test("net.for_you: W.Heading.OnChange invalidates ForYou cache before UI listeners refresh", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	r.env.C_Map.GetBestMapForUnit = function(unit)
		if unit == "player" then return 1413 end
		return nil
	end
	r.env.C_Map.GetPlayerMapPosition = function(m, unit)
		if unit == "player" and m == 1413 then
			return { GetXY = function() return 0.5, 0.5 end }
		end
		return nil
	end

	local target = { map = 1446, x = 0.515, y = 0.285, far = true } -- Gadgetzan
	local fire
	r.W.Heading.Register({
		id = "polestar",
		read = function() return target end,
		watch = function(f) fire = f end,
	})

	-- Populate cache first
	local initial = r.W.ForYou()
	eq(initial[1] and initial[1].place, "Gadgetzan", "initial ForYou is Gadgetzan")

	-- UI listener refreshes ForYou when Heading changes
	local uiList = nil
	r.W.Heading.OnChange(function()
		uiList = r.W.ForYou()
	end)

	-- Signal within 10s CACHE_TTL (past 2s MIN_READ_GAP)
	w:advance(2.5)
	target = { map = 1451, x = 0.505, y = 0.345, far = true } -- Cenarion Hold
	fire()
	w:advance(0.1)

	eq(uiList and uiList[1] and uiList[1].place, "Cenarion Hold", "UI listener sees fresh Cenarion Hold inside 10s TTL")

	T.clean(w)
end)

test("net.for_you: top-level OnChange listener before OnLogin sees fresh data (cache invalidated first)", function()
	local t = 100
	local savedGetTime = _G.GetTime
	_G.GetTime = function() return t end

	local loginCallbacks = {}
	local scheduled = {}
	local target = { map = 1446, x = 0.515, y = 0.285, far = true } -- Gadgetzan
	local placesByMap = {
		[1413] = { name = "The Barrens", kind = "zone", mapID = 1413 },
		[1446] = { name = "Gadgetzan", kind = "town", mapID = 1446 },
		[1451] = { name = "Cenarion Hold", kind = "town", mapID = 1451 },
	}
	local mockW = {
		Module = function() return {} end,
		Plain = function(v) return v end,
		Str = function(v) return type(v) == "string" and v or nil end,
		Num = function(v) return type(v) == "number" and v or nil end,
		Debug = function() end,
		InCombat = function() return false end,
		InInstance = function() return false end,
		OnLogin = function(fn) loginCallbacks[#loginCallbacks + 1] = fn end,
		On = function() end,
		Listen = function() end,
		After = function(_, fn) scheduled[#scheduled + 1] = fn end,
		MyPosition = function() return 1413, 0.5, 0.5 end,
		PlaceAt = function(m) return placesByMap[m] end,
		ExactPlace = function(name)
			for _, p in pairs(placesByMap) do
				if p.name == name then return p end
			end
			return nil
		end,
		TravelSaved = function() return 600 end,
	}

	local okLoad, errLoad = pcall(function()
		assert(loadfile("Wuber/Net/ForYou.lua"))("Wuber", mockW)
		assert(loadfile("Wuber/Net/Heading.lua"))("Wuber", mockW)

		local fire
		mockW.Heading.Register({
			id = "polestar",
			read = function() return target end,
			watch = function(f) fire = f end,
		})

		-- UI module subscribes at top-level file load (before PLAYER_LOGIN)
		local uiList = nil
		mockW.Heading.OnChange(function()
			uiList = mockW.ForYou()
		end)

		-- Now PLAYER_LOGIN fires
		for _, fn in ipairs(loginCallbacks) do fn() end

		-- Populate 10s cache
		local initial = mockW.ForYou()
		eq(initial[1] and initial[1].place, "Gadgetzan", "initial ForYou is Gadgetzan")

		-- Signal within 10s CACHE_TTL (past 2s MIN_READ_GAP)
		t = t + 2.5
		target = { map = 1451, x = 0.505, y = 0.345, far = true } -- Cenarion Hold
		fire()
		local pending = scheduled
		scheduled = {}
		for _, fn in ipairs(pending) do fn() end

		eq(uiList and uiList[1] and uiList[1].place, "Cenarion Hold", "top-level UI listener sees fresh Cenarion Hold inside 10s TTL")
	end)

	_G.GetTime = savedGetTime
	if not okLoad then error(errLoad) end
end)
