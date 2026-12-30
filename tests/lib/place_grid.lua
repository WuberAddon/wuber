-- Every place of W.PLACES at every spot a driver of it may stand, for clients in every language of the game
-- (tests/localisation/place_grid_test.lua, place_grid_old_test.lua, place_doors_test.lua):
--   local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
--   G.with(fn)            the real zone maps' bounds (tests/lib/place_eyes.lua) and the maps that lacks, while fn runs
--   G.world(langs, o)     a world with one Horde and one Alliance client for each language: { w, H = { [lang] = client }, A = ... };
--                         o.dir: an older Wuber folder for them; o.side: only that faction
--   G.spots(W)            the list of { want, bare, how, side, mapID, x, y, zone, sub, blank, inside }
--   G.stand(c, s)         puts a client there; G.drive(c, s) also gives what it says: name, wire fields f
--   G.read(c, f, bare)    what that client's rider side reads of the fields (bare: a table or list of others, without the map)
-- want: the one place it is. bare: what the text alone can say (a town or door the older copies do not know goes as its zone).
-- The texts are English here; the fake client shows them in its own language (tests/lib/locales.lua).
return function(T)
local G, H = {}, T.H
local Eyes = dofile(T.dir .. "/lib/place_eyes.lua")(T)
H.locales = H.locales or dofile(H.root .. "/tests/lib/locales.lua")(H)
G.LANGS = H.locales.LOCALES
G.L = H.locales

-- the maps place_eyes has no bounds for (client table UiMapAssignment; Zephras Isle is a world of its own, so no world position)
local LENT = { [2521] = { "Zephras Isle", 3, 947 }, [2665] = { "Zephras Isle", 3, 947 } }
local CAVE, INSTANCE = 90000, 95000 -- (made-up numbers: a cave's own map and a dungeon's, each in its zone's map)
function G.with(fn)
	Eyes.land()
	local x0, y0 = H.yardsToUnits(1, -1900, 2025)
	local x1, y1 = H.yardsToUnits(1, -3266.7, -25)
	H.MAPS[2652] = { "Shen'dralas", 3, 1414, { x0, y0, x1 - x0, y1 - y0 } }
	for id, m in pairs(LENT) do H.MAPS[id] = m end
	local add = {}
	for id, m in pairs(H.MAPS) do
		if m[2] == 3 then add[CAVE + id] = { "Cave", 5, id } add[INSTANCE + id] = { "Halls", 4, id } end
	end
	for id, m in pairs(add) do H.MAPS[id] = m end
	local good, err = pcall(fn)
	Eyes.back()
	if not good then error(err, 0) end
end

local NAMES = { "Alder", "Birch", "Cedar", "Dogwood", "Elm", "Fir", "Gorse", "Hazel", "Iris", "Juniper" }
function G.world(langs, o)
	o = o or {}
	local g = { w = T.newWorld(), H = {}, A = {}, all = {} }
	for i, lang in ipairs(langs) do
		g.w:setLocale(lang)
		for _, side in ipairs({ "H", "A" }) do
			if not o.side or o.side == side then
				local c = T.rider(g.w, NAMES[i] .. (side == "H" and " Hollow" or " Abbey"), { faction = side == "H" and "Horde" or "Alliance",
					addonDirs = o.dir and { Wuber = o.dir } or nil, spot = side == "H" and "Orgrimmar" or "Stormwind" })
				g[side][lang], g.all[#g.all + 1] = c, c
			end
		end
	end
	T.settle(g.w)
	g.w.localeLayer = true
	return g
end

-- the game's own words where they are not the place's name in W.PLACES
local TEXT = { ["Stormwind"] = "Stormwind City", ["Crossroads"] = "The Crossroads", ["Theramore"] = "Theramore Isle",
	["Grom'gol"] = "Grom'gol Base Camp", ["Stormwind Stockade"] = "The Stockade", ["The Riverglades"] = "Riverglades" }
local function text(name) return TEXT[name] or name end
G.text = text

-- Ways into a dungeon away from its own pin: { place, map, x, y, the zone's text, where it is from }
G.DOORS = {
	{ "Stratholme", 1423, 0.416, 0.160, "Eastern Plaguelands", "service gate: Polestar" },
	{ "Stratholme", 1423, 0.415, 0.177, "Eastern Plaguelands", "service gate: Questie, and the game's door object 3185/-4039" },
	{ "Stratholme", 1423, 0.436, 0.195, "Eastern Plaguelands", "service gate: Forever++" },
	{ "Stratholme", 1423, 0.414, 0.171, "Eastern Plaguelands", "service gate: a German client's driver" },
	{ "Stratholme", 1423, 0.459, 0.143, "Eastern Plaguelands", "the path to the service gate: a French client's driver" },
	{ "Stratholme", 1423, 0.469, 0.182, "Eastern Plaguelands", "the path to the service gate: a French client's driver" },
	{ "Stratholme", 1423, 0.266, 0.106, "Eastern Plaguelands", "main gate: Polestar, Questie" },
	{ "Stratholme", 1423, 0.274, 0.106, "Eastern Plaguelands", "main gate: a driver" },
	{ "Stratholme", 1423, 0.278, 0.116, "Eastern Plaguelands", "main gate: Forever++" },
	{ "Dire Maul", 1444, 0.648, 0.300, "Feralas", "east: Polestar, Forever++" },
	{ "Dire Maul", 1444, 0.603, 0.301, "Feralas", "west: Polestar, Forever++" },
	{ "Dire Maul", 1444, 0.627, 0.249, "Feralas", "north: Polestar, Forever++" },
	{ "Dire Maul", 1444, 0.605, 0.345, "Feralas", "the courtyard: a driver" },
	{ "Dire Maul", 1444, 0.592, 0.451, "Feralas", "the way in from the south" },
	{ "Scarlet Monastery", 1420, 0.849, 0.307, "Tirisfal Glades", "graveyard: Polestar" },
	{ "Scarlet Monastery", 1420, 0.853, 0.321, "Tirisfal Glades", "library: Polestar" },
	{ "Scarlet Monastery", 1420, 0.856, 0.316, "Tirisfal Glades", "armory: Polestar" },
	{ "Scarlet Monastery", 1420, 0.853, 0.307, "Tirisfal Glades", "cathedral: Polestar" },
	{ "Scarlet Monastery", 1420, 0.826, 0.338, "Tirisfal Glades", "the way in: Forever++" },
	{ "Maraudon", 1443, 0.291, 0.625, "Desolace", "the way in: Forever++" },
	{ "Maraudon", 1443, 0.310, 0.608, "Desolace", "the doors inside the cave: Polestar" },
	{ "Blackrock Mountain", 1428, 0.294, 0.383, "Burning Steppes", "south: Polestar, Forever++" },
	{ "Blackrock Mountain", 1428, 0.284, 0.173, "Burning Steppes", "Blackrock Spire: Polestar" },
	{ "Blackrock Mountain", 1428, 0.223, 0.076, "Burning Steppes", "Blackrock Depths: Polestar" },
	{ "Blackrock Mountain", 1428, 0.264, 0.245, "Burning Steppes", "Molten Core: Polestar" },
	{ "Blackrock Mountain", 1427, 0.348, 0.853, "Searing Gorge", "from Searing Gorge: Polestar, Forever++" },
	{ "Blackrock Mountain", 1427, 0.268, 0.726, "Searing Gorge", "Blackrock Depths: Polestar" },
	{ "Blackrock Mountain", 1427, 0.321, 0.947, "Searing Gorge", "Molten Core: Polestar" },
	{ "Uldaman", 1418, 0.445, 0.122, "Badlands", "front: Polestar, Forever++" },
	{ "Uldaman", 1418, 0.352, 0.110, "Badlands", "west of the front: Polestar" },
	{ "Uldaman", 1418, 0.678, 0.444, "Badlands", "back: Polestar" },
	{ "Uldaman", 1418, 0.652, 0.435, "Badlands", "back: Questie" },
	{ "Gnomeregan", 1426, 0.243, 0.398, "Dun Morogh", "Forever++" },
	{ "Gnomeregan", 1426, 0.220, 0.387, "Dun Morogh", "Polestar" },
	{ "Gnomeregan", 1426, 0.177, 0.392, "Dun Morogh", "where its dead come back: the client's own table" },
	{ "Sunken Temple", 1435, 0.699, 0.535, "Swamp of Sorrows", "Polestar, Forever++" },
	{ "Ahn'Qiraj", 1451, 0.286, 0.923, "Silithus", "the gates" },
	{ "Blackrock Mountain", 1427, 0.408, 0.956, "Searing Gorge", "Blackrock Spire: the client's own table" },
	{ "Blackrock Mountain", 1428, 0.330, 0.252, "Burning Steppes", "Blackrock Spire: the client's own table" },
	{ "Blackmaw Hold", 1447, 0.390, 0.337, "Azshara", "the cave's mouth: Polestar" },
	{ "Blackmaw Hold", 1447, 0.368, 0.284, "Azshara", "the way between its mouth and its door" },
	{ "Blackmaw Hold", 1447, 0.350, 0.235, "Azshara", "the door deep in the cave: a recording" },
	{ "City of Dalaran", 1416, 0.147, 0.630, "Alterac Mountains", "the Alliance's way in: Questie" },
	{ "The Shaper's Terrace", 1449, 0.482, 0.055, "Un'Goro Crater", "a recording" },
	{ "Stormwind Stockade", 1453, 0.524, 0.700, "Stormwind City", "Questie" },
	{ "The Deadmines", 1436, 0.425, 0.717, "Westfall", "the mine's mouth: Questie" },
	{ "The Deadmines", 1436, 0.382, 0.775, "Westfall", "deep in the mine: the client's own table" },
	{ "The Barrow Deeps", 2482, 0.689, 0.625, "Mount Hyjal", "OpenMap" },
	{ "Barrow Deeps: Winterspring", 1452, 0.498, 0.472, "Winterspring", "OpenMap" },
	{ "Hyjal Summit", 2482, 0.898, 0.327, "Mount Hyjal", "OpenMap" },
	{ "Wailing Caverns", 1413, 0.466, 0.357, "The Barrens", "a recording" },
	{ "Shadowfang Keep", 1421, 0.448, 0.678, "Silverpine Forest", "the client's own table" },
	{ "Blackfathom Deeps", 1440, 0.145, 0.142, "Ashenvale", "Questie" },
	{ "Razorfen Kraul", 1413, 0.429, 0.902, "The Barrens", "Questie" },
	{ "Razorfen Downs", 1413, 0.490, 0.939, "The Barrens", "Questie" },
	{ "Zul'Farrak", 1446, 0.387, 0.201, "Tanaris", "the client's own table" },
	{ "Scholomance", 1422, 0.697, 0.732, "Western Plaguelands", "the client's own table" },
	{ "Onyxia's Lair", 1445, 0.526, 0.768, "Dustwallow Marsh", "the client's own table" },
	{ "Zul'Gurub", 1434, 0.539, 0.176, "Stranglethorn Vale", "the client's own table" },
}

function G.spots(W, old) -- old: an older Wuber, which does not know every door's place
	local out = {}
	local function add(p, how, s)
		s.place, s.want, s.how, s.side = p, p.name, how, p.side == "A" and "A" or "H"
		if s.sub == nil then s.sub = "" end
		s.bare = p.name
		if p.since and p.kind ~= "zone" then s.bare = p.wire or p.at and H.MAPS[p.at[1]][1] == "Riverglades" and "The Riverglades" or false end -- (false: no older name for it: "Unknown" is all it can be)
		if how == "at the door" and p.under then s.bare = p.zone end -- (the Ruins of Lordaeron: above ground it is Tirisfal Glades)
		out[#out + 1] = s
	end
	local function zoneText(map) return H.MAPS[map][1] end
	for _, p in ipairs(W.PLACES) do
		local own = text(p.name)
		if p.kind == "city" then
			add(p, "in the city", { mapID = p.mapID, x = 0.5, y = 0.5, zone = own })
			add(p, "in the city, no position", { mapID = p.mapID, x = 0.5, y = 0.5, zone = own, blank = true })
		elseif p.kind == "town" then
			local map, x, y = p.mapID, p.x, p.y
			if p.at then map, x, y = p.at[1], p.at[2], p.at[3] end
			if map then
				add(p, "in the town", { mapID = map, x = x, y = y, zone = zoneText(map), sub = own })
				add(p, "in the town, no subzone", { mapID = map, x = x, y = y, zone = zoneText(map) })
			end
			if not p.r then add(p, "in the town, no position", { mapID = map or 1429, x = x or 0.5, y = y or 0.5, zone = map and zoneText(map) or "", sub = own, blank = true }) end
		elseif p.kind == "dungeon" then
			add(p, "at the door", { mapID = p.mapID, x = p.x, y = p.y, zone = zoneText(p.mapID) })
			if not p.r then add(p, "at the door, its subzone", { mapID = p.mapID, x = p.x, y = p.y, zone = zoneText(p.mapID), sub = own }) end
			add(p, "inside", { mapID = p.mapID, x = p.x, y = p.y, zone = own, sub = own, inside = true })
			add(p, "inside, on its own map", { mapID = INSTANCE + p.mapID, x = 0.4, y = 0.6, zone = own })
		else
			-- out in the country: a point that is no town's and no door's
			local map = p.mapID or 2482 -- (Mount Hyjal had no map before 3.0.0)
			local spot
			for _, xy in ipairs({ { 0.5, 0.5 }, { 0.5, 0.3 }, { 0.3, 0.5 }, { 0.7, 0.5 }, { 0.5, 0.7 }, { 0.3, 0.7 }, { 0.7, 0.3 }, { 0.8, 0.8 } }) do
				local cont, wx, wy = W.WorldPos(map, xy[1], xy[2])
				local free = not W.PlaceAt(map, xy[1], xy[2]) and not (cont and (W.TownNear(cont, wx, wy, "H") or W.TownNear(cont, wx, wy, "A")))
				if free and not spot then spot = xy end
			end
			assert(spot, "no open country in " .. p.name)
			add(p, "in the country", { mapID = map, x = spot[1], y = spot[2], zone = zoneText(map) })
			add(p, "in the country, an unknown subzone", { mapID = map, x = spot[1], y = spot[2], zone = zoneText(map), sub = "Old Mill Field" })
			add(p, "in a cave with its own map", { mapID = CAVE + map, x = 0.5, y = 0.5, zone = zoneText(map), sub = "Old Mill Cave" })
			add(p, "in the country, no position", { mapID = map, x = spot[1], y = spot[2], zone = zoneText(map), blank = true })
			add(p, "no texts, only the map", { mapID = map, x = spot[1], y = spot[2], zone = "" })
		end
	end
	for _, d in ipairs(G.DOORS) do
		local p = W.ExactPlace(d[1])
		if not old or p and p.name == d[1] then add(p, d[6], { mapID = d[2], x = d[3], y = d[4], zone = d[5], door = true }) end
	end
	return out
end

function G.stand(c, s)
	c.world:placePlayer(c.player, s)
	c.player.inInstance = s.inside or nil
	c.mapBlankUntil = s.blank and c.world.time + 3600 or nil
	c.world.time = c.world.time + 0.05 -- (a later frame: what was read a moment ago is not kept)
end
function G.drive(c, s)
	G.stand(c, s)
	local W = c.W
	local name = W.DestHere()
	local mapID, x, y = W.MyPosition()
	local args = W.Mod("Net.Beacons").beaconArgs
	if args then return name, { args({ dest = name, mapID = mapID, x = x, y = y, price = 10000, state = "open" }) } end
	return name, { W.PlaceWire and W.PlaceWire(name, true) or name, mapID, x and math.floor(x * 1000 + 0.5), y and math.floor(y * 1000 + 0.5) }
end
function G.read(c, f, bare)
	local W = c.W
	local map, x, y = tonumber(f[2]), tonumber(f[3]), tonumber(f[4])
	if bare then map, x, y = nil, nil, nil end
	x, y = x and x / 1000, y and y / 1000
	local name = W.ValidDest(W.CleanDest(f[1]), map, x, y)
	if W.PlaceFromBeacon and not bare then name = W.PlaceFromBeacon(name, map, x, y) end
	return name
end

-- Wrong cells counted, with the first of each kind to read: local n = G.tally() n:cell(kind, good, where) ... n:sum()
function G.tally()
	local n = { cells = 0, wrong = 0, kinds = {}, order = {}, lines = {} }
	function n:cell(kind, good, where, ...)
		self.cells = self.cells + 1
		if good then return end
		self.wrong = self.wrong + 1
		if not self.kinds[kind] then self.kinds[kind] = 0 self.order[#self.order + 1] = kind end
		self.kinds[kind] = self.kinds[kind] + 1
		if self.kinds[kind] <= 6 then self.lines[#self.lines + 1] = kind .. ": " .. where:format(...) end
		if self.all then self.all(kind, where:format(...)) end
	end
	function n:sum()
		local k = {}
		for _, kind in ipairs(self.order) do k[#k + 1] = kind .. " " .. self.kinds[kind] end
		return self.wrong .. " of " .. self.cells .. " wrong" .. (#k > 0 and " (" .. table.concat(k, ", ") .. ")\n  " .. table.concat(self.lines, "\n  ") or "")
	end
	return n
end
return G
end
