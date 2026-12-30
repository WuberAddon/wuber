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
		["W.PolestarHandins"] = "function",
		["W.PolestarState"] = "function",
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
	w:move(r.player.name, "Barrens")

	r:setBindLocation("Orgrimmar")
	-- Not on cooldown -> nothing
	r:setItemCooldown(6948, 0, 0, 1)
	eq(#r.W.ForYou(), 0, "ready hearthstone gives no home suggestion")

	-- On cooldown (dur > 1.5, still active) -> home suggestion with best open driver
	addDriver(r, "d1", "Slowlock", "Orgrimmar", 19000, "open")
	addDriver(r, "d2", "Fastlock", "Orgrimmar", 12000, "open")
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

test("net.for_you: home skipped when AlreadyAt the bind location", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	r:setBindLocation("Orgrimmar")
	addDriver(r, "d1", "Fastlock", "Orgrimmar", 2000, "open")
	r:setItemCooldown(6948, r.env.GetTime(), 1800, 1)
	r.W.ForYouInvalidate()
	eq(#r.W.ForYou(), 0, "already in Orgrimmar: no home suggestion")

	w:move(r.player.name, "Barrens")
	r.W.ForYouInvalidate()
	local list = r.W.ForYou()
	eq(#list, 1, "away in The Barrens: home suggestion returns")
	eq(list[1].kind, "home", "kind is home")
	eq(list[1].place, "Orgrimmar", "place is Orgrimmar")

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
	w:move(r.player.name, "Barrens")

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

test("net.for_you: Polestar absent, bad API/Compat shapes, and combat never call Polestar", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	-- Absent
	local st0 = r.W.PolestarState()
	eq(st0.present, false, "absent: present false")
	eq(st0.usable, false, "absent: usable false")
	eq(#r.W.PolestarHandins({ 101 }), 0, "absent: empty")

	-- API.version == 2 -> no call
	local p2 = r:setPolestar({ version = 2, ready = { [101] = true } })
	eq(r.W.PolestarState().usable, false, "version 2: usable false")
	eq(#r.W.PolestarHandins({ 101 }), 0, "version 2: empty")
	eq(p2._calls.ready, 0, "version 2: IsQuestReadyForTurnIn never called")

	-- API is a string -> no call
	local pStr = r:setPolestar({ api = "1", ready = { [101] = true } })
	eq(r.W.PolestarState().usable, false, "API string: usable false")
	eq(#r.W.PolestarHandins({ 101 }), 0, "API string: empty")
	eq(pStr._calls.ready, 0, "API string: never called")

	-- Compat missing -> no call
	local pNoCompat = r:setPolestar({ compat = false })
	eq(r.W.PolestarState().usable, false, "Compat missing: usable false")
	eq(#r.W.PolestarHandins({ 101 }), 0, "Compat missing: empty")

	-- Polestar global nil even when addon loaded -> no call
	r:setPolestar({ loaded = true, raw = false })
	eq(r.W.PolestarState().usable, false, "non-table global: usable false")
	eq(#r.W.PolestarHandins({ 101 }), 0, "non-table global: empty")

	-- Combat -> no call
	local pOk = r:setPolestar({
		codexLoaded = true,
		ready = { [101] = true },
		quests = { [101] = { ["end"] = { npc = { 1 } } } },
		npcs = { [1] = { faction = "H", spawns = { { map = 1454, x = 50, y = 50 } } } },
	})
	r.player.combat = true
	eq(r.W.PolestarState().usable, false, "combat: usable false")
	eq(#r.W.PolestarHandins({ 101 }), 0, "combat: empty")
	eq(pOk._calls.ready, 0, "combat: IsQuestReadyForTurnIn never called")
	eq(pOk._calls.buildGuide, 0, "BuildGuide never called")

	T.clean(w)
end)

local function loadBareHeading(W, env)
	local f = assert(io.open("Wuber/Net/Heading.lua", "r"))
	local src = f:read("*a")
	f:close()
	src = src:gsub("(%-%- %[reader:[^%]]+%])(.-)(%-%- %[/reader:[^%]]+%])", "%1\n%3")
	local fn = assert(loadstring(src, "@Wuber/Net/Heading.lua"))
	if env then setfenv(fn, env) end
	local savedMod = W.Module
	if type(W.modules) == "table" and W.modules["Net.Heading"] then
		W.Module = function() return W.Mod("Net.Heading") end
	end
	local okLoad, err = pcall(fn, "Wuber", W)
	W.Module = savedMod
	if not okLoad then error(err, 0) end
end

test("net.for_you: W.Heading.OnChange invalidates ForYou cache before UI listeners refresh", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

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

test("net.for_you: Polestar Codex.IsLoaded false never calls Quest; miss not cached; error disables for session", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	local codexOn = false
	local throwReady = false
	local p = r:setPolestar({
		ready = { [101] = true },
	})
	p.Compat.IsQuestReadyForTurnIn = function(id)
		p._calls.ready = p._calls.ready + 1
		if throwReady then error("boom") end
		return id == 101
	end
	p.Codex.IsLoaded = function()
		p._calls.isLoaded = p._calls.isLoaded + 1
		return codexOn
	end
	p.Codex.Quest = function(id)
		p._calls.quest = p._calls.quest + 1
		if id == 101 then return { ["end"] = { npc = { 1 } } } end
	end
	p.Codex.Npc = function(id)
		p._calls.npc = p._calls.npc + 1
		if id == 1 then return { faction = "H", spawns = { { map = 1454, x = 50.5, y = 40 } } } end
	end

	-- Codex not loaded -> Quest never called
	eq(r.W.PolestarState().codex, false, "codex not loaded")
	eq(#r.W.PolestarHandins({ 101 }), 0, "codex not loaded: no handins")
	eq(p._calls.quest, 0, "Codex.Quest NEVER called when IsLoaded() is false")

	-- Codex loads later -> miss was not cached, now succeeds
	codexOn = true
	eq(r.W.PolestarState().codex, true, "codex now loaded")
	local res = r.W.PolestarHandins({ 101 })
	eq(#res, 1, "found after codex loaded")
	eq(res[1].place, "Orgrimmar", "mapped to Orgrimmar")
	eq(res[1].x, 0.505, "percent 50.5 -> 0.505")
	eq(res[1].y, 0.4, "percent 40 -> 0.4")
	eq(p._calls.quest, 1, "Quest called once")

	-- Cached on next call -> Quest not called again
	local res2 = r.W.PolestarHandins({ 101 })
	eq(#res2, 1, "cached hit")
	eq(p._calls.quest, 1, "Quest not called again for cached id")

	-- Error in IsQuestReadyForTurnIn -> session flag set, cache cleared, stops asking
	throwReady = true
	local callsBefore = p._calls.ready
	eq(#r.W.PolestarHandins({ 101 }), 0, "error returns empty")
	eq(p._calls.ready, callsBefore + 1, "called once before failing")

	throwReady = false
	eq(#r.W.PolestarHandins({ 101 }), 0, "broken session stays silent")
	eq(p._calls.ready, callsBefore + 1, "never calls Polestar again after error")
	eq(r.W.PolestarState().usable, false, "PolestarState reports usable=false after error")
	eq(p._calls.buildGuide, 0, "BuildGuide never called")

	T.clean(w)
end)

test("net.for_you: Polestar record validation (bad spawns, NaN, Era frame, wrong faction, 0/100 edges, objects, current map, cap)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.player.faction = "Horde"
	r.player.mapID, r.player.x, r.player.y = 1454, 0.5, 0.5 -- Orgrimmar

	local quests = {
		[1] = { ["end"] = {} }, -- empty end
		[2] = { ["end"] = { npc = { 2 } } }, -- non-table spawns
		[3] = { ["end"] = { npc = { 3 } } }, -- string x, NaN y
		[4] = { ["end"] = { npc = { 4 } } }, -- Era-frame only
		[5] = { ["end"] = { npc = { 5 } } }, -- Alliance-only NPC
		[6] = { ["end"] = { npc = { 6 } } }, -- percent 0 and 100 edges (Orgrimmar city map)
		[7] = { ["end"] = { object = { 70 } } }, -- object end (Gadgetzan: 1446, 0.514, 0.264 -> 51.4, 26.4)
		[8] = { ["end"] = { npc = { 8 } } }, -- zone-only (middle of Tanaris 1446, 50, 50 -> no town)
		[9] = { ["end"] = { npc = { 9 } } }, -- prefers spawn on player's current map (1454)
	}
	local npcs = {
		[2] = { faction = "H", spawns = "bad" },
		[3] = { faction = "H", spawns = { { map = 1454, x = "50", y = 50 }, { map = 1454, x = 50, y = 0 / 0 } } },
		[4] = { faction = "H", spawns = { { map = 1454, x = 50, y = 50, f = "e" } } },
		[5] = { faction = "A", spawns = { { map = 1453, x = 50, y = 50 } } },
		[6] = { faction = "AH", spawns = { { map = 1454, x = 0, y = 100 } } },
		[8] = { faction = "H", spawns = { { map = 1446, x = 50, y = 50 } } },
		[9] = { faction = "H", spawns = {
			{ map = 1446, x = 51.4, y = 26.4 }, -- Gadgetzan (not current map)
			{ map = 1454, x = 50, y = 50 },     -- Orgrimmar (current map)
		} },
	}
	local objects = {
		[70] = { spawns = { { map = 1446, x = 51.4, y = 26.4 } } },
	}
	local ready = { [1]=true, [2]=true, [3]=true, [4]=true, [5]=true, [6]=true, [7]=true, [8]=true, [9]=true }
	-- Also add 35 ready quests to test the 30-quest cap
	local ids = { 1, 2, 3, 4, 5, 6, 7, 8, 9 }
	for k = 100, 130 do
		ready[k] = true
		quests[k] = { ["end"] = { npc = { 6 } } }
		ids[#ids + 1] = k
	end

	local p = r:setPolestar({
		codexLoaded = true,
		ready = ready,
		quests = quests,
		npcs = npcs,
		objects = objects,
	})

	local res = r.W.PolestarHandins(ids)
	-- Only 6, 7, 9 plus 21 of the 100..130 quests (total 30 ids checked: 9 + 21 = 30)
	eq(#res, 3 + 21, "cap stops at 30 ids checked, invalid records dropped")
	eq(res[1].id, 6, "0/100 edge accepted")
	eq(res[1].x, 0, "x=0 -> 0")
	eq(res[1].y, 1, "y=100 -> 1")
	eq(res[1].place, "Orgrimmar", "edge mapped to Orgrimmar")
	eq(res[2].id, 7, "object end accepted")
	eq(res[2].place, "Gadgetzan", "object end mapped to Gadgetzan")
	eq(res[3].id, 9, "multi-spawn prefers current map")
	eq(res[3].place, "Orgrimmar", "prefers Orgrimmar on current map")
	eq(p._calls.ready, 30, "MAX_QUESTS = 30 cap enforced")
	eq(p._calls.buildGuide, 0, "BuildGuide never called")

	T.clean(w)
end)

test("net.for_you: W.ForYou groups hand-ins by place, puts handin first, respects 10s throttle", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.player.faction = "Horde"

	addDriver(r, "d_gadg", "GadgLock", "Gadgetzan", 3000, "open")
	r:setBindLocation("Orgrimmar")
	r:setItemCooldown(6948, r.env.GetTime(), 1800, 1)

	r:setPolestar({
		codexLoaded = true,
		ready = { [11] = true, [12] = true, [13] = true },
		quests = {
			[11] = { ["end"] = { npc = { 1 } } }, -- Orgrimmar (1)
			[12] = { ["end"] = { npc = { 2 } } }, -- Gadgetzan (1)
			[13] = { ["end"] = { npc = { 2 } } }, -- Gadgetzan (2 -> wins)
		},
		npcs = {
			[1] = { faction = "H", spawns = { { map = 1454, x = 50, y = 50 } } },
			[2] = { faction = "H", spawns = { { map = 1446, x = 51.4, y = 26.4 } } },
		},
	})
	r:setQuestLog({
		{ title = "Tanaris", isHeader = true },
		{ title = "Q1", isHeader = false, questID = 11 },
		{ title = "Q2", isHeader = false, questID = 12 },
		{ title = "Q3", isHeader = false, questID = 13 },
		{ title = "Winterspring", isHeader = true },
		{ title = "Q4", isHeader = false, questID = 14 },
	})

	local list = r.W.ForYou()
	eq(#list, 3, "capped at 3: handin + 2 quests (home pushed out)")
	eq(list[1].kind, "handin", "handin is first")
	eq(list[1].place, "Gadgetzan", "Gadgetzan has most ready quests (2 vs 1)")
	eq(list[1].count, 2, "handin count is 2")
	eq(list[1].driver and list[1].driver.name, "GadgLock", "open driver attached to handin")
	eq(list[2].kind, "quests", "quests second")
	eq(list[3].kind, "quests", "quests third")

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
		loadBareHeading(mockW)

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
