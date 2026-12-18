-- Module: Core.FlightKnown
-- Purpose: which flight paths this character has, so the Ride page can later say which are still missing:
--   read from the flight map when the player has it open, and from the player's own landings. Kept per
--   character; reads only: never sends anything, never clicks, never opens the map.
-- API: W.FlightKnown, W.FlightKnown.MapOpened, W.FlightKnown.Landed, W.FlightKnown.Is,
--   W.FlightKnown.Gaps, W.FLIGHTMAP_ON
-- Internals: (none)
-- Uses: Core.Places, Core.Flights
-- Later: (none)
-- Events: listens (none: Core.Flights calls MapOpened when the map opens, Core.FlightTimes calls Landed)
-- Standalone: no
-- Test: tests/core/flightknown_test.lua
-- From: new in Wuber 2.7.0
--
-- W.Char().fly = { side = "H"|"A", known = { [nodeId] = true }, seen = { [continent] = time } }.
-- A node id is a key of W.TAXI.nodes; a continent is that node's (0 Eastern Kingdoms, 1 Kalimdor).
-- Known never goes back (the game never takes a flight path away); a character of the other side under
-- the same name starts again.
--
-- A flight map lists every flight master of its continent for the side: "CURRENT" and "REACHABLE" are
-- ones the character has, "DISTANT" says nothing. A row's node id: the C_TaxiMap.GetAllTaxiNodes row of
-- the same name (both are the game's own words, so any language), else the English town name. A row
-- neither knows is left out. A continent counts as seen only when at least half of the rows got an id,
-- so a map Wuber can't read shows as not checked, never as missing flight paths.

local _, W = ...
local Mod = W.Module("Core.FlightKnown", { "Core.Places", "Core.Flights" })
local PlacesMod = W.Mod("Core.Places")
local call, exact = PlacesMod.call, PlacesMod.exact

local str, num = W.Str, W.Num

W.FLIGHTMAP_ON = true -- the code switch (false: nothing is read or remembered)

local FK = {}
W.FlightKnown = FK

local function side()
	local s = W.Faction and W.Faction() or nil
	if s == "H" or s == "A" then return s end
	return nil
end

-- This character's record for side s (made, or made afresh after a change of side).
local function record(s)
	local c = W.Char()
	local f = c.fly
	if type(f) ~= "table" or f.side ~= s then
		f = { side = s }
		c.fly = f
	end
	if type(f.known) ~= "table" then f.known = {} end
	if type(f.seen) ~= "table" then f.seen = {} end
	return f
end

local function nodes() return W.FLY.TaxiData().nodes end

local function mine(n, s) return type(n) == "table" and type(n[5]) == "string" and n[5]:find(s, 1, true) ~= nil end

-- "Ratchet, The Barrens" -> "ratchet"
local function head(name)
	return W.NormPlace((name:match("^([^,]+)") or name):gsub("%s+$", ""))
end

-- The open map's node ids by the game's name for them (side s only: another side's node of the same name never
-- hides this side's one).
local function idsByName(all, s)
	local out = {}
	local fn = type(C_TaxiMap) == "table" and C_TaxiMap.GetAllTaxiNodes
	if type(fn) ~= "function" then return out end
	local here = num(call(GetTaxiMapID))
	-- (no map id: both continents are asked; a name must still be the one on the open map)
	for _, mapID in ipairs(here and { here } or { 1414, 1415 }) do
		local list = W.Plain((call(fn, mapID)))
		if type(list) == "table" then
			for i, node in ipairs(list) do
				if i > 300 then break end
				node = W.Plain(node)
				if type(node) == "table" then
					local id, name = num(node.nodeID), str(node.name)
					if id and name and not out[name] and mine(all[id], s) then out[name] = id end
				end
			end
		end
	end
	return out
end

-- The node ids an English row name stands for, for side s (empty: unknown).
local function idsByEnglish(name, s)
	local all, key, out = nodes(), head(name), {}
	for id, n in pairs(all) do
		if mine(n, s) and W.NormPlace(n[1]) == key then out[#out + 1] = id end
	end
	if out[1] then return out end
	-- a town under another name ("Nighthaven" is the game's "Moonglade" node)
	local p = exact(key)
	if p and (p.kind == "town" or p.kind == "city") then
		for _, id in ipairs(W.FLY.TaxiData().at[W.NormPlace(p.name)] or {}) do
			if mine(all[id], s) then out[#out + 1] = id end
		end
	end
	return out
end

-- The open flight map's rows. Returns how many flight paths were new to this character.
function FK.MapOpened()
	local s = W.FLIGHTMAP_ON and side()
	local n = num(call(NumTaxiNodes))
	if not s or not n or n <= 0 then return 0 end
	local all = nodes()
	local byName = idsByName(all, s)
	local rows, read, added = 0, 0, 0
	local conts, f = {}, nil
	for i = 1, math.min(n, 200) do
		local name = str(call(TaxiNodeName, i))
		if name then
			rows = rows + 1
			local id = byName[name]
			local ids = (id and mine(all[id], s)) and { id } or idsByEnglish(name, s)
			if ids[1] then
				read = read + 1
				local cont = all[ids[1]][2]
				conts[cont] = (conts[cont] or 0) + 1
				local kind = str(call(TaxiNodeGetType, i))
				if kind == "CURRENT" or kind == "REACHABLE" then
					f = f or record(s)
					for _, k in ipairs(ids) do
						if not f.known[k] then
							f.known[k] = true
							added = added + 1
						end
					end
				end
			end
		end
	end
	if read == 0 or read * 2 < rows then return added end
	local best
	for cont, count in pairs(conts) do
		if not best or count > conts[best] then best = cont end
	end
	f = f or record(s)
	f.seen[best] = num(call(time)) or 0
	return added
end

-- A flight ended at the flight point of place key `to` (Core.FlightTimes, after its own checks).
function FK.Landed(to)
	local s = W.FLIGHTMAP_ON and side()
	if not s or not str(to) then return end
	local d = W.FLY.TaxiData()
	for _, id in ipairs(d.at[to] or {}) do
		if mine(d.nodes[id], s) then record(s).known[id] = true end
	end
end

-- The saved record when it is this side's, without making or changing one.
local function saved(s)
	local f = s and W.Char().fly
	if type(f) == "table" and f.side == s then return f end
	return nil
end

function FK.Is(id)
	local f = saved(side())
	return f ~= nil and type(f.known) == "table" and f.known[id] == true
end

-- { total, known, perContinent = { [c] = { checked, total, known, missing = { ids, sorted } } } } for
-- this character's side. Nothing is "missing" on a continent whose flight map was never read.
function FK.Gaps()
	local out = { total = 0, known = 0, perContinent = {} }
	local s = side()
	if not s then return out end
	local f = saved(s)
	local known = f and type(f.known) == "table" and f.known or {}
	local seen = f and type(f.seen) == "table" and f.seen or {}
	for id, n in pairs(nodes()) do
		if mine(n, s) then
			local c = out.perContinent[n[2]]
			if not c then
				c = { checked = seen[n[2]] ~= nil, total = 0, known = 0, missing = {} }
				out.perContinent[n[2]] = c
			end
			c.total, out.total = c.total + 1, out.total + 1
			if known[id] then
				c.known, out.known = c.known + 1, out.known + 1
			elseif c.checked then
				c.missing[#c.missing + 1] = id
			end
		end
	end
	for _, c in pairs(out.perContinent) do table.sort(c.missing) end
	return out
end
