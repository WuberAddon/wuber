-- A driver who stands in a zone is listed under that zone's name in every client language (Wuber/Core/Places.lua: W.DestHere), also in the zones
-- that came with this version of the game; and a rider reads the zone from the map of a driver whose own Wuber still sends "Unknown".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("zones: every zone with a map has its name on a client in another language", function()
	local w = T.H.NewWorld({})
	w:setLocale("ruRU")
	local d = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	local W, env = d.W, d.env
	local foreign, map = "\208\147\208\190\209\128\208\176", nil -- (a name in Cyrillic letters no place knows)
	env.GetRealZoneText = function() return foreign end
	env.GetZoneText = env.GetRealZoneText
	env.C_Map.GetBestMapForUnit = function() return map end
	env.C_Map.GetPlayerMapPosition = function() return nil end -- (the middle of the zone, away from its towns)
	env.C_Map.GetMapInfo = function(id) return { mapID = id, name = foreign, mapType = 3, parentMapID = 1414, flags = 0 } end
	local n, bad = 0, {}
	for _, p in ipairs(W.PLACES) do
		if p.kind == "zone" and p.mapID then
			n, map = n + 1, p.mapID
			local here = W.DestHere()
			if here ~= p.name then bad[#bad + 1] = p.name .. " reads " .. tostring(here) end
			local heard = W.PlaceFromBeacon("Unknown", p.mapID, 0.5, 0.5)
			if heard == "Unknown" then bad[#bad + 1] = p.name .. " heard as Unknown" end
		end
	end
	-- (version 3: a driver's own words for a spot never reach a rider, W.ValidDest reads the zone from the map; 2.9.30 showed "Unknown" there)
	eq(W.PlaceFromBeacon((W.ValidDest("Kolkar Crag", 1413, 0.5, 0.5)), 1413, 0.5, 0.5), "The Barrens", "a driver's own words for a spot in the zone")
	eq(W.PlaceFromBeacon("Ratchet", 1413, 0.5, 0.5), "Ratchet", "a town a driver names stays")
	ok(n > 20, "control: zones with a map, " .. n)
	eq(table.concat(bad, "\n"), "", "every zone by its name")
	map = 2482
	eq(W.DestHere(), "Mount Hyjal", "Mount Hyjal")
	T.clean(w)
end)
