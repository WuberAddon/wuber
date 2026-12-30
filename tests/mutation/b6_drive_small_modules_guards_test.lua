-- Mutation run guards for Wuber/Drive/Cut.lua, Danger.lua, Rank.lua, Kitchen.lua,
-- Careful.lua, AutoLines.lua, and Places.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupDriver(spot)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = spot or "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W, c.W.Drive
end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [me:lower()] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

local function setupTwoStations(spot1, spot2)
	local w = T.newWorld()
	local names = { "Ana Smith", "Bea Jones" }
	local c1 = w:addClient("Ana Smith", { spot = spot1, class = "WARLOCK", faction = "Horde",
		saved = { Wuber = crewSaved("Ana Smith", names, "Ana Smith") } })
	local c2 = w:addClient("Bea Jones", { spot = spot2, class = "WARLOCK", faction = "Horde",
		saved = { Wuber = crewSaved("Bea Jones", names, "Ana Smith") } })
	w:group(names)
	w:advance(1)
	c1.W.Drive.SetOpen(true)
	w:advance(3)
	return w, c1, c2, c1.W, c1.W.Drive
end

-- Drive.Places

-- guards Wuber/Drive/Places.lua:990 (local value -> nil: StationList names table nil)
-- guards Wuber/Drive/Places.lua:992 (return -> nil: StationList returns nil)
-- guards Wuber/Drive/Places.lua:1030 (swap or->and: ForMyStation ignores single-station or missing station)
-- guards Wuber/Drive/Places.lua:1031 (local value -> nil: ForMyStation mine nil)
-- guards Wuber/Drive/Places.lua:1033 (return -> nil: ForMyStation returns nil instead of boolean)
test("mutation b6 drive: StationList and ForMyStation respect multi-station assignments", function()
	local w, c1, _, _, DR = setupTwoStations("Orgrimmar", "Undercity")
	ok(DR.MultiStation(), "multi-station active")
	local list = DR.StationList()
	ok(list:find("Orgrimmar", 1, true) ~= nil, "StationList includes Orgrimmar")
	ok(list:find("Undercity", 1, true) ~= nil, "StationList includes Undercity")
	eq(DR.ForMyStation({ station = "Orgrimmar" }), true, "ForMyStation true for own station")
	eq(DR.ForMyStation({ station = "Undercity" }), false, "ForMyStation false for other station")
	eq(DR.ForMyStation({}), true, "ForMyStation true when rider has no station")
	T.clean(w)
end)

-- guards Wuber/Drive/Places.lua:1068 (return -> nil: Route returns nil when relayStation is set)
-- guards Wuber/Drive/Places.lua:1082 (return -> nil: Route returns nil for unserved destination)
-- guards Wuber/Drive/Places.lua:1087 (swap and->or: Route crashes when c.station is nil)
-- guards Wuber/Drive/Places.lua:1091 (return -> nil: Route returns nil when asking where)
test("mutation b6 drive: Route handles relayStation, elsewhere destination, and closed prior station", function()
	local w, c1, _, _, DR = setupTwoStations("Orgrimmar", "Undercity")
	DR.relayStation = "Ratchet"
	local rRelay = { name = "Dan Miller" }
	eq(DR.Route(rRelay, "to Undercity"), "ok", "relayStation routes to ok")
	eq(rRelay.station, "Ratchet", "relayStation assigned")
	DR.relayStation = nil

	local rElse = { name = "Dan Miller" }
	eq(DR.Route(rElse, "to Booty Bay"), "elsewhere", "unserved destination returns elsewhere")

	local rAsk = { name = "Dan Miller", station = "Booty Bay" }
	eq(DR.Route(rAsk, "summon please"), "ask", "closed prior station asks where")
	ok(rAsk.station == "Orgrimmar" or rAsk.station == "Undercity", "replaced closed station with an open station")
	eq(rAsk.askWhere, true, "askWhere set")

	T.clean(w)
end)

-- guards Wuber/Drive/Places.lua:803 (local value -> nil: placeOfMap CM nil)
-- guards Wuber/Drive/Places.lua:806 (swap and->or: placeOfMap skips Plain)
-- guards Wuber/Drive/Places.lua:807 (cmp ==->~=: placeOfMap ignores table info)
-- guards Wuber/Drive/Places.lua:810 (return -> nil: placeOfMap returns nil)
-- guards Wuber/Drive/Places.lua:1107 (if cond negated: ArrivedAt skips remote station)
-- guards Wuber/Drive/Places.lua:1108 (local value -> nil: ArrivedAt mapOf nil)
-- guards Wuber/Drive/Places.lua:1109 (if cond negated: ArrivedAt skips when mapOf is nil)
-- guards Wuber/Drive/Places.lua:1110 (cmp ~=->==: ArrivedAt accepts wrong map)
-- guards Wuber/Drive/Places.lua:1111 (local value -> nil: ArrivedAt zone nil)
-- guards Wuber/Drive/Places.lua:1112 (swap and->or: ArrivedAt matches zone incorrectly)
-- guards Wuber/Drive/Places.lua:1113 (local value -> nil: ArrivedAt town nil)
-- guards Wuber/Drive/Places.lua:1114 (cmp ==->~=: ArrivedAt rejects unknown position on town map)
-- guards Wuber/Drive/Places.lua:1115 (swap and->or: ArrivedAt accepts wrong town)
test("mutation b6 drive: ArrivedAt checks remote zone and town stations by map and position", function()
	local w, c1, c2, _, DR = setupTwoStations("Orgrimmar", "Ratchet")
	w:addBot("Dan Miller", { spot = "Ratchet", class = "WARRIOR", faction = "Horde" })
	w:group({ "Ana Smith", "Bea Jones", "Dan Miller" })
	w:advance(1)
	local unit = DR.units["dan miller"]
	ok(unit ~= nil, "rider unit present")

	local cust = { name = "Dan Miller", station = "Ratchet" }
	eq(DR.ArrivedAt(cust, unit), true, "arrived at remote town Ratchet")

	-- Move rider to Crossroads (same map 1413, different town) -> false
	w:move("Dan Miller", "Crossroads")
	w:advance(1)
	eq(DR.ArrivedAt(cust, unit), false, "not arrived when at Crossroads on Ratchet map")

	-- Unknown position on Ratchet map -> true
	local origPos = c1.env.C_Map.GetPlayerMapPosition
	c1.env.C_Map.GetPlayerMapPosition = function() return nil end
	eq(DR.ArrivedAt(cust, unit), true, "arrived on remote town map when position is unknown")
	c1.env.C_Map.GetPlayerMapPosition = origPos

	-- Remote zone station: The Barrens on map 1413. (3.0.0) Far from its Warlock -> false; where they stand not known -> true; beside the Warlock -> true
	T.clean(w)
	local w2, c1b, c2b, _, DR2 = setupTwoStations("Orgrimmar", { mapID = 1413, x = 0.2, y = 0.2, zone = "The Barrens", sub = "" })
	w2:addBot("Dan Miller", { spot = "Crossroads", class = "WARRIOR", faction = "Horde" })
	w2:group({ "Ana Smith", "Bea Jones", "Dan Miller" })
	w2:advance(1)
	local unit2 = DR2.units["dan miller"]
	local cust2 = { name = "Dan Miller", station = "The Barrens" }
	eq(DR2.ArrivedAt(cust2, unit2), false, "in the zone, but far from the Warlock there")
	local origPos2 = c1b.env.C_Map.GetPlayerMapPosition
	c1b.env.C_Map.GetPlayerMapPosition = function() return nil end
	eq(DR2.ArrivedAt(cust2, unit2), true, "arrived at remote zone station when position is unknown")
	c1b.env.C_Map.GetPlayerMapPosition = origPos2
	w2:move("Dan Miller", { mapID = 1413, x = 0.2, y = 0.2, zone = "The Barrens", sub = "" })
	w2:advance(1)
	eq(DR2.ArrivedAt(cust2, unit2), true, "arrived beside the Warlock of the remote zone station")

	-- Rider on a different map -> false
	w2:move("Dan Miller", "Stormwind")
	w2:advance(1)
	eq(DR2.ArrivedAt(cust2, unit2), false, "not arrived when on a different map")

	T.clean(w2)
end)

-- Drive.Cut

-- guards Wuber/Drive/Cut.lua:71 (swap and->or: nameOf skips DR.units lookup)
-- guards Wuber/Drive/Cut.lua:72 (swap and->or: nameOf fails when unit is nil)
-- guards Wuber/Drive/Cut.lua:131 (swap or->and: sync loses saved unlogged shift cut gold)
test("mutation b6 drive: Cut sync logs saved unlogged shift with unit name fallback", function()
	local w, c, W, DR = setupDriver("Orgrimmar")
	w:addBot("Bea Jones", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:group({ "Ana Smith", "Bea Jones" })
	w:advance(1)

	local db = W.InitDB()
	local log = db.drive.log
	local oldSince = c.env.time() - 1000
	local newStart = c.env.time() - 100
	log.cut = {}
	log.shift = {
		start = newStart,
		cut = {
			since = oldSince,
			gold = 50000,
			casts = { ["bea jones"] = 2 },
			clicks = {},
			names = {},
		},
	}
	local origNameOf = DR.NameOf
	DR.NameOf = nil
	DR.Cut()
	DR.NameOf = origNameOf
	eq(DR.cut.gold, 0, "new shift starts at 0 gold")
	eq(#log.cut, 1, "previous unlogged shift was written to log.cut")
	eq(log.cut[1].gold, 50000, "previous shift gold preserved")
	eq(log.cut[1].casts["Bea Jones"], 2, "cast helper resolved from DR.units")
	T.clean(w)
end)

-- Drive.Danger

-- Expired peer danger report within TTL drops to 0
test("mutation b6 drive: Danger ignores expired peer danger report within TTL", function()
	local w, c1, _, W, DR = setupTwoStations("Orgrimmar", "Orgrimmar")
	DR.DangerHeard("bea jones", 2, 0)
	-- Advance past DANGER.SEEN (30s) but within PEER_TTL (45s)
	w:advance(35)
	eq(DR.DangerLevel(), 0, "expired peer danger report drops to 0")
	T.clean(w)
end)

-- Drive.AutoLines

-- guards Wuber/Drive/AutoLines.lua:191 (return -> nil: CanLine returns nil when rider not in group)
-- guards Wuber/Drive/AutoLines.lua:213 (return -> nil: CanLine returns nil when rider already greeted)
test("mutation b6 drive: AutoLines CanLine refuses rider not in group or already greeted", function()
	local w, c, W, DR = setupDriver("Orgrimmar")
	DR.SetOpen(true)
	w:advance(1)
	DR.SetLineOn("greet", true)
	local cust = { name = "Dan Miller", key = "dan miller", state = "joined", source = "wuber", at = W.Now() }
	DR.customers["dan miller"] = cust
	local ok1, why1 = DR.CanLine("greet", cust)
	eq(ok1, false, "refused when not in group")
	eq(why1, "not in your group", "reason is not in your group")

	w:addBot("Dan Miller", { spot = "Orgrimmar", class = "WARRIOR", faction = "Horde" })
	w:group({ "Ana Smith", "Dan Miller" })
	w:advance(1)
	cust.greeted = true
	local ok2, why2 = DR.CanLine("greet", cust)
	eq(ok2, false, "refused when already greeted")
	eq(why2, "already greeted", "reason is already greeted")
	T.clean(w)
end)

-- Drive.Kitchen

-- guards Wuber/Drive/Kitchen.lua:72 (swap and->or: Kitchen nameOf skips DR.units)
-- guards Wuber/Drive/Kitchen.lua:73 (return -> nil: Kitchen nameOf returns nil)
test("mutation b6 drive: Kitchen resolves helper name from DR.units when NameOf is absent", function()
	local w, c, W, DR = setupDriver("Orgrimmar")
	w:addBot("Bea Jones", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	w:group({ "Ana Smith", "Bea Jones" })
	w:advance(1)
	local cust = { name = "Dan Miller", key = "dan miller", state = "joined", wuberRide = "r1", wuberBuyer = "Dan Miller", wuberVer = "2.4.0" }
	DR.customers["dan miller"] = cust
	local origNameOf, origSend = DR.NameOf, W.SendRitual
	local gotCaster
	DR.NameOf = nil
	W.SendRitual = function(ride, buyer, phase, tapped, need, caster) gotCaster = caster end
	DR.KitchenSend(cust, "cast", { caster = "bea jones", need = 2 })
	DR.NameOf, W.SendRitual = origNameOf, origSend
	eq(gotCaster, "Bea", "caster resolved from DR.units")
	T.clean(w)
end)

-- Drive.Rank

-- guards Wuber/Drive/Rank.lua:66 (drop statement: countedIds evicts oldest id past MAX_IDS)
test("mutation b6 drive: Rank evicts oldest ride id after 100 distinct rides", function()
	local w, c, W, DR = setupDriver("Orgrimmar")
	W.InitDB()
	local RankMod = W.Mod("Drive.Rank")
	for i = 1, 102 do
		local a = string.char(65 + math.floor((i - 1) / 26))
		local b = string.char(65 + ((i - 1) % 26))
		local name = "Rider" .. a .. b .. " Test"
		local key = W.Key(name)
		local rid = "ride-" .. i
		DR.customers[key] = { name = name, key = key, wuberRide = rid, tries = 1 }
		ok(RankMod.heard(name, name, key, { rid }), "counted ride " .. i)
	end
	eq(DR.RankCount(), 102, "all 102 rides counted")
	-- ride-1 was evicted after 100 entries, so a new rider with ride-1 can be counted
	DR.customers["fresh rider"] = { name = "Fresh Rider", key = "fresh rider", wuberRide = "ride-1", tries = 1 }
	eq(RankMod.heard("Fresh Rider", "Fresh Rider", "fresh rider", { "ride-1" }), true, "evicted ride-1 accepted for a new rider")
	eq(DR.RankCount(), 103, "count incremented to 103")
	T.clean(w)
end)
