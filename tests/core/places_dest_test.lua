-- Tests of Core.Places (garage keeper 4): W.DestHere skips GetPlayerMapPosition / pos:GetXY
-- on a capital city map, and still answers right outside capitals.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("Core.Places: W.DestHere skips position calls in a capital city and still answers outside", function()
	local w = T.newWorld()
	local c = T.rider(w, "Bob")
	local W, env = c.W, c.env

	local origSub, origRealZone, origZone = env.GetSubZoneText, env.GetRealZoneText, env.GetZoneText
	local origMap = env.C_Map
	local posCalls, xyCalls = 0, 0
	local curMap, curX, curY = 1454, 0.5, 0.5

	env.GetSubZoneText = function() return "" end
	env.GetRealZoneText = function() return "" end
	env.GetZoneText = function() return "" end
	env.C_Map = {
		GetBestMapForUnit = function() return curMap end,
		GetPlayerMapPosition = function()
			posCalls = posCalls + 1
			return { GetXY = function() xyCalls = xyCalls + 1; return curX, curY end }
		end,
		GetMapInfo = origMap and origMap.GetMapInfo or function() return nil end,
	}

	local name, place = W.DestHere()
	eq(name, "Orgrimmar", "capital city map returns Orgrimmar")
	ok(place and place.kind == "city", "returns city place")
	eq(posCalls, 0, "GetPlayerMapPosition skipped on capital city map")
	eq(xyCalls, 0, "pos:GetXY skipped on capital city map")

	-- Outside capital, in The Barrens (1413) at Ratchet (0.627, 0.370)
	curMap, curX, curY = 1413, 0.627, 0.370
	name, place = W.DestHere()
	eq(name, "Ratchet", "outside capital still resolves town by position")
	ok(place and place.kind == "town", "returns town place")
	eq(posCalls, 1, "GetPlayerMapPosition called outside capital")
	eq(xyCalls, 1, "pos:GetXY called outside capital")

	env.GetSubZoneText, env.GetRealZoneText, env.GetZoneText, env.C_Map = origSub, origRealZone, origZone, origMap
end)
