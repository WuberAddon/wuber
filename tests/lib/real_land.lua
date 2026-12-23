-- tests/lib/real_land.lua: the zones where the game has them. The fake game's own land (tests/harness.lua H.MAPS) is drawn at
-- about half its size and lacks some zones; a test about how far apart two places are needs the real yards.
--   local L = dofile(T.dir .. "/lib/real_land.lua")
--   L.use(client)                 this client's C_Map.GetWorldPosFromMapPos answers with the real land from now on
--   L.world(mapID, x, y)          continent, world x (north), world y (west)
--   L.on(mapID, wx, wy)           where that is on a zone's map (0..1), or nil outside it
--   L.zoneAt(cont, wx, wy)        the zone map a spot is on: the one whose middle is nearest among those that hold it
-- ZONES: uiMapID = { continent (0 Eastern Kingdoms, 1 Kalimdor), left, right, top, bottom } in yards, as the client tables have them.
local L = {}
L.ZONES = {
	[1411] = { 1, -1962, -7250, 1808, -1717 }, [1412] = { 1, 2048, -3090, -273, -3698 }, [1413] = { 1, 2623, -7510, 1613, -5144 },
	[1438] = { 1, 3815, -1277, 11831, 8438 }, [1439] = { 1, 2942, -3608, 8333, 3967 }, [1440] = { 1, 1700, -4067, 4673, 829 },
	[1441] = { 1, -433, -4833, -3967, -6900 }, [1442] = { 1, 3246, -1638, 2917, -340 }, [1443] = { 1, 4233, -262, 452, -2546 },
	[1444] = { 1, 5442, -1508, -2367, -7000 }, [1445] = { 1, -975, -6225, -2033, -5533 }, [1446] = { 1, -219, -7119, -5875, -10475 },
	[1447] = { 1, -3277, -8348, 5342, 1960 }, [1448] = { 1, 1642, -4108, 7133, 3300 }, [1449] = { 1, 533, -3167, -5967, -8433 },
	[1450] = { 1, -1381, -3690, 8492, 6952 }, [1451] = { 1, 2538, -946, -5958, -8281 }, [1452] = { 1, -317, -7417, 8533, 3800 },
	[1454] = { 1, -3681, -5083, 2274, 1338 }, [1456] = { 1, 517, -527, -850, -1546 }, [1457] = { 1, 2938, 1880, 10238, 9533 },
	[1416] = { 0, 783, -2017, 1500, -367 }, [1417] = { 0, -867, -4467, -133, -2533 }, [1418] = { 0, -2079, -4567, -5890, -7548 },
	[1419] = { 0, -1242, -4592, -10567, -12800 }, [1420] = { 0, 3033, -1485, 3838, 825 }, [1421] = { 0, 3450, -750, 1667, -1133 },
	[1422] = { 0, 417, -3883, 3367, 500 }, [1423] = { 0, -2288, -6319, 3704, 1016 }, [1424] = { 0, 1067, -2133, 400, -1733 },
	[1425] = { 0, -1575, -5425, 1467, -1100 }, [1426] = { 0, 1802, -3123, -3877, -7160 }, [1427] = { 0, -323, -2554, -6100, -7588 },
	[1428] = { 0, -267, -3196, -7031, -8983 }, [1429] = { 0, 1535, -1935, -7940, -10254 }, [1430] = { 0, -833, -3333, -9867, -11533 },
	[1431] = { 0, 833, -1867, -9717, -11517 }, [1432] = { 0, -1994, -4752, -4488, -6327 }, [1433] = { 0, -1571, -3742, -8575, -10023 },
	[1434] = { 0, 2221, -4160, -11169, -15423 }, [1435] = { 0, -2223, -4517, -9621, -11150 }, [1436] = { 0, 3017, -483, -9400, -11733 },
	[1437] = { 0, -390, -4525, -2148, -4904 }, [1453] = { 0, 1723, -15, -7995, -9154 }, [1455] = { 0, -714, -1504, -4569, -5097 },
	[1458] = { 0, 873, -86, 1878, 1238 },
}

function L.world(mapID, x, y)
	local z = L.ZONES[mapID]
	if not z then return nil end
	return z[1], z[4] + (z[5] - z[4]) * y, z[2] + (z[3] - z[2]) * x
end

function L.on(mapID, wx, wy)
	local z = L.ZONES[mapID]
	local x, y = (wy - z[2]) / (z[3] - z[2]), (wx - z[4]) / (z[5] - z[4])
	if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
	return x, y
end

function L.zoneAt(cont, wx, wy)
	local best, bestD
	for id, z in pairs(L.ZONES) do
		if z[1] == cont then
			local x, y = L.on(id, wx, wy)
			local d = x and (x - 0.5) ^ 2 + (y - 0.5) ^ 2
			if d and (not best or d < bestD or d == bestD and id < best) then best, bestD = id, d end
		end
	end
	return best
end

function L.use(client)
	client.env.C_Map.GetWorldPosFromMapPos = function(id, pos)
		local cont, wx, wy = L.world(id, pos.x, pos.y)
		if cont then return cont, client.env.CreateVector2D(wx, wy) end
	end
	for _, p in ipairs(client.W.PLACES) do p.world = nil end -- (worked out from the other land before)
end
return L
