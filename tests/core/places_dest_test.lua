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
	local curMap, curX, curY = 1456, 0.5, 0.5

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
	eq(name, "Thunder Bluff", "capital city map returns Thunder Bluff")
	ok(place and place.kind == "city", "returns city place")
	eq(posCalls, 0, "GetPlayerMapPosition skipped on capital city map")
	eq(xyCalls, 0, "pos:GetXY skipped on capital city map")

	-- (2.9.9) Orgrimmar holds the entrance of Ragefire Chasm: its map alone no longer says where I stand, one reading does
	curMap = 1454
	eq((W.DestHere()), "Orgrimmar", "the middle of Orgrimmar is Orgrimmar")
	eq(posCalls, 1, "one position reading in a city with an entrance in it")
	posCalls, xyCalls = 0, 0

	-- Outside capital, in The Barrens (1413) at Ratchet (0.627, 0.370)
	curMap, curX, curY = 1413, 0.627, 0.370
	name, place = W.DestHere()
	eq(name, "Ratchet", "outside capital still resolves town by position")
	ok(place and place.kind == "town", "returns town place")
	eq(posCalls, 1, "GetPlayerMapPosition called outside capital")
	eq(xyCalls, 1, "pos:GetXY called outside capital")

	env.GetSubZoneText, env.GetRealZoneText, env.GetZoneText, env.C_Map = origSub, origRealZone, origZone, origMap
end)

-- (2.9.5) A driver at Light's Hope Chapel on a client that is not English: the area and zone names are no names Wuber
-- knows, so only the position can say where they stand. The old map pin was 520 yards off on this client's map.
local HORDE_MASTER, ALLIANCE_MASTER = 68, 67
-- (3.0.0: the chapel's own French name is known too, so what the position alone says is asked with no subzone text)
local function french(env, W, id, dx, dy, x, y, sub)
	local n = W.TAXI.nodes[id]
	local info = env.C_Map.GetMapInfo
	env.GetSubZoneText = function() return sub or "" end
	env.GetRealZoneText = function() return "Maleterres de l'est" end
	env.GetZoneText = env.GetRealZoneText
	env.C_Map.GetBestMapForUnit = function() return 1423 end
	env.C_Map.GetPlayerMapPosition = function() return { x = x, y = y, GetXY = function() return x, y end } end
	env.C_Map.GetMapInfo = function(m)
		if m == 1423 then return { name = "Maleterres de l'est", mapType = 3, mapID = 1423, parentMapID = 1415 } end
		return info(m)
	end
	env.C_Map.GetWorldPosFromMapPos = function() return n[2], { x = n[3] + dx, y = n[4] + dy, GetXY = function() return n[3] + dx, n[4] + dy end } end
end

test("Core.Places: Light's Hope Chapel is known on a French client, by its map pin", function()
	local w = T.newWorld()
	local c = T.rider(w, "Bob")
	french(c.env, c.W, HORDE_MASTER, 5000, 5000, 0.711, 0.486) -- (the world position says nothing here)
	eq((c.W.DestHere()), "Light's Hope Chapel", "the pin is where the chapel is on this client's map")
	french(c.env, c.W, HORDE_MASTER, 5000, 5000, 0.810, 0.590)
	ok(c.W.DestHere() ~= "Light's Hope Chapel", "and no longer 520 yards away")
	french(c.env, c.W, HORDE_MASTER, 5000, 5000, 0.5, 0.5, "Chapelle de l'Espoir de Lumi\195\168re")
	eq((c.W.DestHere()), "Light's Hope Chapel", "and by the name the game gives it there")
	T.clean(w)
end)

test("Core.Places: an older town is known by its flight master, with no English name and no map pin near", function()
	local w = T.newWorld()
	local c = T.rider(w, "Bob")
	for _, id in ipairs({ HORDE_MASTER, ALLIANCE_MASTER }) do
		french(c.env, c.W, id, 60, 40, 0.2, 0.9)
		local name, p = c.W.DestHere()
		eq(name, "Light's Hope Chapel", "near flight master " .. id)
		ok(p and p.kind == "town", "with its place")
	end
	french(c.env, c.W, HORDE_MASTER, 400, 400, 0.2, 0.9)
	ok(c.W.DestHere() ~= "Light's Hope Chapel", "out in the zone it is not the town")
	T.clean(w)
end)

test("Core.Places: a French driver at Light's Hope Chapel who chose it gets no 'go there' warning", function()
	local w = T.newWorld()
	local d = T.driver(w, "Anita-Wuber", { spot = "Ratchet" })
	T.settle(w)
	d.W.Char().dest = "Light's Hope Chapel"
	eq(d.W.Drive.ChosenMismatch(), "Light's Hope Chapel", "standing in Ratchet: the warning shows")
	french(d.env, d.W, HORDE_MASTER, 60, 40, 0.711, 0.486)
	eq(d.W.Drive.ChosenMismatch(), nil, "standing at the chapel: no warning")
	T.clean(w)
end)
