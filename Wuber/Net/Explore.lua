-- Module: Net.Explore
-- Purpose: which open summon drivers can take a rider to a flight master they don't have yet, and how long
--   the ride there is without one. Reads only: never sends anything.
-- API: W.Explore, W.Explore.PlaceOf, W.Explore.For, W.Explore.Floor, W.Explore.RIDE_SPEED
-- Internals: (none)
-- Uses: Core.Places, Core.Flights, Core.FlightKnown, Net.DriverList
-- Later: UI.Rider.FlightMap (the page)
-- Events: listens (none)
-- Standalone: no
-- Test: tests/net/explore_test.lua
-- From: new in Wuber 2.7.0
--
-- A flight master is a node of W.TAXI ({ name, continent, world x, world y, sides }). Drivers, best first in
-- the driver list's own order (favourites first), in tiers:
--   1  drives to the flight master's town (a Wuber place), or says they stand within NEAR yards of it
--   2  their destination or position is within REACH yards, same continent
--   3  nobody
-- Summon drivers only: what is listed comes from W.drivers, which never holds a Mage or a portal.

local _, W = ...
local Mod = W.Module("Net.Explore", { "Core.Places", "Core.Flights", "Core.FlightKnown", "Net.DriverList" })
local PlacesMod = W.Mod("Core.Places")
local exact = PlacesMod.exact
local num = W.Num

local NEAR, REACH = 150, 1500
-- the fastest ground mount, yards a second: the floor under a ride's time
local RIDE_SPEED = 14

local EX = {}
W.Explore = EX
EX.RIDE_SPEED = RIDE_SPEED

local function node(id)
	return W.FLY.TaxiData().nodes[id]
end

-- The Wuber place of a flight master's town, or nil. The one place this is decided: a town that becomes a
-- place is matched by name here, with no other change.
function EX.PlaceOf(id)
	local n = node(id)
	if not n then return nil end
	-- (the name Core.Flights files it under comes first: Rut'theran Village is Darnassus, Moonglade is Nighthaven)
	local k = W.FLY.TaxiData().place[id]
	local p = k and exact(k) or nil
	if not (p and (p.kind == "town" or p.kind == "city")) then
		p = exact(W.NormPlace(W.FLY.NodePlace(n[1]) or n[1]))
	end
	if p and (p.kind == "town" or p.kind == "city") then return p.name end
	return nil
end

local function yards(cont, x, y, n)
	if not (cont and cont == n[2]) then return nil end
	local dx, dy = x - n[3], y - n[4]
	return math.sqrt(dx * dx + dy * dy)
end

-- where a driver says they stand, and where they summon to: the nearer of the two, or nil
local function positionYards(d, n)
	if not (d.mapID and d.x and d.y) then return nil end
	local cont, x, y = W.WorldPos(d.mapID, d.x, d.y)
	return cont and yards(cont, x, y, n) or nil
end

local function destYards(d, n)
	local p = d.dest and W.FindPlace(d.dest)
	if not p then return nil end
	local cont, x, y = W.PlaceWorld(p)
	return cont and yards(cont, x, y, n) or nil
end

local function takes(d)
	if type(d) ~= "table" or d.state ~= "open" or d.key == W.myKey then return false end
	if W.RINGS_ON and W.Mod("Net.RingRider").isTold(d) then return false end -- rings
	if W.IsHidden and W.IsHidden(d.key) then return false end
	if W.InGroup and W.InGroup() and not (W.InGroupWith and W.InGroupWith(d.key)) then return false end
	return true
end

-- Explore.For(nodeId) -> { tier = 1|2|3, place = the town's place or nil,
--   drivers = { { d = driver, byPlace = true|nil, yards = n|nil }, ... } (best first) }
function EX.For(id)
	local n = node(id)
	local out = { tier = 3, place = n and EX.PlaceOf(id) or nil, drivers = {} }
	if not n then return out end
	local near, far, seen = {}, {}, {}
	-- (the flight master's town may be a place of its own too: Rut'theran Village beside Darnassus)
	local names, own = { out.place }, W.FlightMasterPlace(id)
	if own and own.name ~= out.place then names[#names + 1] = own.name end
	for _, name in ipairs(names) do
		for _, d in ipairs(W.DriverList.OpenFor(name)) do
			if not seen[d.key] then
				seen[d.key] = true
				near[#near + 1] = { d = d, byPlace = true }
			end
		end
	end
	for _, d in ipairs(W.DriverList.Sorted("best", takes)) do
		if not seen[d.key] then
			local here, there = positionYards(d, n), destYards(d, n)
			if here and here <= NEAR then
				near[#near + 1] = { d = d, yards = here }
			else
				local y = math.min(here or math.huge, there or math.huge)
				if y <= REACH then far[#far + 1] = { d = d, yards = y } end
			end
		end
	end
	if near[1] then
		out.tier, out.drivers = 1, near
	elseif far[1] then
		out.tier, out.drivers = 2, far
	end
	return out
end

-- Explore.Floor(nodeId) -> minutes, fromName: a straight line at mount speed from this character's nearest
-- flight path on that continent, rounded down; nil under 2 minutes, with no flight path there, or when the
-- player stands nearer than any of them (then "at least" from a flight path would not be true).
function EX.Floor(id)
	local n = node(id)
	if not n then return nil end
	local best, from
	for k, other in pairs(W.FLY.TaxiData().nodes) do
		if k ~= id and W.FlightKnown.Is(k) then
			local y = yards(other[2], other[3], other[4], n)
			if y and (not best or y < best) then best, from = y, other[1] end
		end
	end
	if not best then return nil end
	local mapID, x, y = W.MyPosition()
	if mapID and x and y then
		local cont, wx, wy = W.WorldPos(mapID, x, y)
		local mine = cont and yards(cont, wx, wy, n)
		if mine and mine < best then return nil end
	end
	local minutes = math.floor((num(best) or 0) / RIDE_SPEED / 60)
	if minutes < 2 then return nil end
	return minutes, from
end
