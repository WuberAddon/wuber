-- Module: Core.Places
-- Purpose: the place table (W.PLACES), place names and search, positions, anti-spam for driver text, world
--   positions and travel time saved.
-- API: W.PLACES, W.CleanDest, W.NormPlace, W.ExactPlace, W.FindPlace, W.SearchPlaces, W.PlaceAt,
--   W.MyPosition, W.DestHere, W.SamePlace, W.ZoneHere, W.SPAM_WORDS, W.SpamReason, W.SentenceSpam,
--   W.CleanService, W.PlainName, W.PlaceLabel, W.PlaceTyped, W.PlaceBox,
--   W.PlaceFromWords, W.PlaceForMe, W.InZone, W.GoesTo, W.EditDistance, W.TyposAllowed,
--   W.ValidDest, W.WorldPos, W.PlaceWorld, W.CROSSINGS, W.SUMMON_SECS, W.TravelSaved, W.TimeValue,
--   W.PLACES_WIRE_MAX, W.PlaceSide, W.PlaceUsable, W.PlaceWire, W.PlaceWireText, W.PlaceMatch, W.PlaceFromWire, W.PlaceFromBeacon, W.TownNear,
--   W.FlightMasterPlace, W.OwnWay, W.DoorAt, W.HereIs, W.YardsApart, W.YardsTo, W.FarFrom
-- Internals: call, known, exact, namesOf, ZONE_WORDS, SIDE_OF, F, N, ZONE_OF, OLD_ZONE, DOORS, TOWN_YARDS, nodeWorld, nearTown, nearOlderTown, doorHere, readHere
-- Uses: Core.Words (W.Words, the blocked-word lists), Core.PlaceNames (W.PlaceNames, the names in other languages; nil until the game is restarted once)
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/core/places_test.lua, tests/core/place_words_test.lua
-- From: Places.lua 1-547 (Wuber 2.2.1)
--
-- Places: the summon spots riders ask for. Each has the map it sits on (uiMapID) and where
-- on that map (x, y from 0 to 1), so a pin can be placed, plus the names riders type.
--
--   W.PLACES               the list (see the fields below)
--   W.PlaceLabel(name)     the text to SHOW for a place (a name or a W.PLACES entry), in the language Wuber shows
--                          (W.Locale.Code, the game's own): W.PlaceNames, else the client's own map name for a city or zone, else the
--                          English name given. Display only.
--   W.NormPlace(text)      "Light's Hope" -> "lights hope"
--   W.FindPlace(text)      a place from what a rider typed ("uc", "org", "booty"), or nil
--   W.SearchPlaces(text)   every place that starts with / contains what was typed
--   W.PlaceFromWords(line)  the place a typed line means on this side ("take me to booty bay", a typo), or nil
--                          and the places that fit equally
--   W.PlaceAt(mapID, x, y, old) the place at a map position, or nil (old: only the places with a map pin)
--   W.DestHere()           where the player stands: its name, and the place if it is one
--   W.ValidDest(dest, mapID, x, y)  a driver's dest as riders may see it (anti-spam)
--   W.SPAM_WORDS, W.CleanService(text, fallbackName)  a driver's service name (anti-spam)
--   W.WorldPos(mapID, x, y) continent and world position of a map point (guarded)
--   W.TravelSaved(dest)    flying time a summon saves from here; W.TimeValue(seconds)
--   W.PlaceUsable(p, side) whether a place is for this faction: its own and neutral ones (lists show only these)
--   W.PlaceWire(name)      the text a place travels as (2.7.0: a town an older copy does not know goes as its zone)
--   W.PlaceFromBeacon(dest, mapID, x, y)  a heard beacon's place: the town back from the zone and the position
--   W.FlightMasterPlace(id) the place of a flight master (W.TAXI.nodes id), or nil
--   W.DoorAt(mapID, x, y, more)  the 2.9.9 place whose entrance is within its own few yards of there (more: yards added), or nil
--   W.GoesTo(dest, place)  whether a driver whose place is dest serves riders who ask for place (a 2.9.9 entrance in a city: both)
--   W.HereIs(dest)         whether the player stands at dest as any copy reads it (arrival, "you are already there")
--   W.OwnWay(dest)         how this character gets there alone, from the flight paths it really has
--   W.SUMMON_SECS          seconds a summon takes when the driver is ready (30): the one number the Fly or
--                          summon card and the bird card take off the flight
--   W.FlightCost(from, to), W.FlightTime(from, to), W.FlightInfo(dest)  real flight prices and
--                          flight times (Core.Flights: own, shared, else "est", the spline guess)
--
-- Coordinates are approximate: they only place a pin. Names must be right.

local _, W = ...
local Mod = W.Module("Core.Places", { "Core.Words" })

local str, num = W.Str, W.Num
-- (a /reload before the game knows the new file: every place keeps its English name)
local NAMES = W.PlaceNames or { LANGUAGES = {}, MAPS = {}, Of = function() end, Every = function() return {} end }

-- One entry per place:
--   name   how the place is written
--   mapID  the uiMapID of the map it sits on
--   x, y   where on that map (0..1)
--   kind   "city" (the whole map is the city), "town", "dungeon" or "zone"
--   zone   the zone it is in (towns and dungeons)
--   names  other names riders type (lower case, no apostrophes)
--   others its names in other languages as they are typed (filled in below from W.PlaceNames)
local function P(kind, name, mapID, x, y, zone, names, short)
	return { name = name, mapID = mapID, x = x, y = y, kind = kind, zone = zone, names = names or {}, short = short }
end

W.PLACES = {
	-- capital cities: their own map, pinned in the middle
	P("city", "Undercity", 1458, 0.5, 0.5, "Tirisfal Glades", { "uc", "u c", "under city", "the undercity", "ucity", "undercit", "undercty", "undrcity" }, "UC"),
	P("city", "Orgrimmar", 1454, 0.5, 0.5, "Durotar", { "org", "og", "orgri", "orgrim", "orgrimar", "orgimmar", "orgrimmer" }, "Org"),
	P("city", "Thunder Bluff", 1456, 0.5, 0.5, "Mulgore", { "tb", "thunderbluff", "thunder bluf" }, "TB"),
	P("city", "Stormwind", 1453, 0.5, 0.5, "Elwynn Forest", { "sw", "storm wind", "stormwind city" }, "SW"),
	P("city", "Ironforge", 1455, 0.5, 0.5, "Dun Morogh", { "if", "iron forge" }, "IF"),
	P("city", "Darnassus", 1457, 0.5, 0.5, "Teldrassil", { "darn" }, "Darn"),

	-- towns and hubs, Kalimdor
	P("town", "Ratchet", 1413, 0.627, 0.370, "The Barrens", { "rachet", "ratchett", "rachett", "ratchit", "ratch", "ratchet docks" }),
	P("town", "Crossroads", 1413, 0.517, 0.300, "The Barrens", { "the crossroads", "xroads", "xr", "cross roads" }),
	P("town", "Gadgetzan", 1446, 0.515, 0.285, "Tanaris", { "gadgetzen", "gadgetsan", "gadget", "gz" }, "Gadget"),
	P("town", "Everlook", 1452, 0.615, 0.385, "Winterspring", { "ever look" }),
	P("town", "Cenarion Hold", 1451, 0.505, 0.345, "Silithus", { "cenarion", "ch" }),
	P("town", "Camp Mojache", 1444, 0.745, 0.430, "Feralas", { "mojache" }),
	P("town", "Feathermoon Stronghold", 1444, 0.310, 0.430, "Feralas", { "feathermoon" }),
	P("town", "Brackenwall Village", 1445, 0.360, 0.310, "Dustwallow Marsh", { "brackenwall", "bracken wall" }),
	P("town", "Theramore", 1445, 0.665, 0.490, "Dustwallow Marsh", { "theramore isle" }),
	P("town", "Splintertree Post", 1440, 0.735, 0.610, "Ashenvale", { "splintertree", "splinter tree" }),
	P("town", "Sun Rock Retreat", 1442, 0.475, 0.615, "Stonetalon Mountains", { "sun rock", "sunrock" }),
	P("town", "Shadowprey Village", 1443, 0.255, 0.715, "Desolace", { "shadowprey" }),
	P("town", "Freewind Post", 1441, 0.455, 0.505, "Thousand Needles", { "freewind" }),
	P("town", "Marshal's Refuge", 1449, 0.435, 0.080, "Un'Goro Crater", { "marshals", "marshal refuge" }),
	P("town", "Nighthaven", 1450, 0.520, 0.400, "Moonglade", { "moonglade" }),
	P("town", "Valormok", 1447, 0.220, 0.510, "Azshara", {}),
	P("town", "Auberdine", 1439, 0.370, 0.440, "Darkshore", {}),

	-- towns and hubs, Eastern Kingdoms
	P("town", "Booty Bay", 1434, 0.270, 0.770, "Stranglethorn Vale", { "bootybay", "booty", "bb" }, "BB"),
	P("town", "Grom'gol", 1434, 0.325, 0.290, "Stranglethorn Vale", { "grom gol", "grom", "gromgol base camp" }),
	P("town", "Tarren Mill", 1424, 0.620, 0.200, "Hillsbrad Foothills", { "tarrenmill", "tm" }),
	P("town", "Southshore", 1424, 0.505, 0.570, "Hillsbrad Foothills", { "south shore" }),
	-- (2.9.5) this client's Eastern Plaguelands map is larger than the old one: the old pin (0.810, 0.590) was 520 yards off
	P("town", "Light's Hope Chapel", 1423, 0.711, 0.486, "Eastern Plaguelands", { "lights hope", "light hope", "lhc" }),
	P("town", "Kargath", 1418, 0.040, 0.470, "Badlands", {}),
	P("town", "Stonard", 1435, 0.460, 0.550, "Swamp of Sorrows", {}),
	P("town", "Hammerfall", 1417, 0.735, 0.330, "Arathi Highlands", {}),
	P("town", "Revantusk Village", 1425, 0.780, 0.810, "The Hinterlands", { "revantusk" }),
	P("town", "Thorium Point", 1427, 0.380, 0.270, "Searing Gorge", { "thorium" }),
	P("town", "Menethil Harbor", 1437, 0.100, 0.600, "Wetlands", { "menethil", "menethil harbour" }),

	-- dungeons and raids (their entrances)
	P("dungeon", "Blackrock Mountain", 1428, 0.300, 0.300, "Burning Steppes", { "blackrock", "black rock", "brm", "brd", "lbrs", "ubrs", "mc", "molten core", "bwl", "blackrock depths", "blackrock spire", "blackwing lair" }),
	P("dungeon", "Zul'Farrak", 1446, 0.390, 0.200, "Tanaris", { "zf", "zul farrak", "zulfarrak entrance" }),
	P("dungeon", "Dire Maul", 1444, 0.590, 0.450, "Feralas", { "dm", "diremaul", "dmn", "dme", "dmw", "dm north", "dm east", "dm west" }),
	P("dungeon", "Maraudon", 1443, 0.290, 0.620, "Desolace", { "mara" }),
	P("dungeon", "Scarlet Monastery", 1420, 0.825, 0.330, "Tirisfal Glades", { "sm", "scarlet", "sm cath", "sm arm", "sm lib", "sm gy" }),
	P("dungeon", "Razorfen Kraul", 1413, 0.420, 0.900, "The Barrens", { "rfk" }),
	P("dungeon", "Razorfen Downs", 1413, 0.490, 0.940, "The Barrens", { "rfd" }),
	P("dungeon", "Wailing Caverns", 1413, 0.460, 0.360, "The Barrens", { "wc" }),
	P("dungeon", "Stratholme", 1423, 0.310, 0.150, "Eastern Plaguelands", { "strat", "strath" }),
	P("dungeon", "Scholomance", 1422, 0.690, 0.730, "Western Plaguelands", { "scholo" }),
	P("dungeon", "Uldaman", 1418, 0.440, 0.120, "Badlands", { "ulda", "uld" }),
	P("dungeon", "Sunken Temple", 1435, 0.700, 0.540, "Swamp of Sorrows", { "st", "temple of atalhakkar" }),
	P("dungeon", "Shadowfang Keep", 1421, 0.450, 0.680, "Silverpine Forest", { "sfk", "shadowfang" }),
	P("dungeon", "Gnomeregan", 1426, 0.240, 0.390, "Dun Morogh", { "gnomer" }),
	P("dungeon", "Blackfathom Deeps", 1440, 0.140, 0.140, "Ashenvale", { "bfd", "blackfathom" }),
	P("dungeon", "Zul'Gurub", 1434, 0.530, 0.170, "Stranglethorn Vale", { "zg", "zul gurub" }),
	P("dungeon", "Onyxia's Lair", 1445, 0.520, 0.760, "Dustwallow Marsh", { "ony", "onyxia" }),
	P("dungeon", "Ahn'Qiraj", 1451, 0.290, 0.920, "Silithus", { "aq", "aq20", "aq40", "ahn qiraj", "ruins of ahnqiraj", "temple of ahnqiraj", "ahnqiraj temple" }),

	-- whole zones: found by name, never returned by W.PlaceAt
	P("zone", "The Barrens", 1413, 0.5, 0.5, nil, { "barrens" }),
	P("zone", "Tanaris", 1446, 0.5, 0.5, nil, {}),
	P("zone", "Winterspring", 1452, 0.5, 0.5, nil, { "ws" }),
	P("zone", "Silithus", 1451, 0.5, 0.5, nil, {}),
	P("zone", "Feralas", 1444, 0.5, 0.5, nil, {}),
	P("zone", "Desolace", 1443, 0.5, 0.5, nil, {}),
	P("zone", "Dustwallow Marsh", 1445, 0.5, 0.5, nil, { "dustwallow", "dwm" }),
	P("zone", "Thousand Needles", 1441, 0.5, 0.5, nil, { "needles", "1k needles" }),
	P("zone", "Stonetalon Mountains", 1442, 0.5, 0.5, nil, { "stonetalon" }),
	P("zone", "Ashenvale", 1440, 0.5, 0.5, nil, {}),
	P("zone", "Un'Goro Crater", 1449, 0.5, 0.5, nil, { "ungoro", "un goro" }),
	P("zone", "Felwood", 1448, 0.5, 0.5, nil, {}),
	P("zone", "Azshara", 1447, 0.5, 0.5, nil, {}),
	P("zone", "Stranglethorn Vale", 1434, 0.5, 0.5, nil, { "stranglethorn", "stv" }),
	P("zone", "Hillsbrad Foothills", 1424, 0.5, 0.5, nil, { "hillsbrad" }),
	P("zone", "Eastern Plaguelands", 1423, 0.5, 0.5, nil, { "epl", "eastern plague" }),
	P("zone", "Western Plaguelands", 1422, 0.5, 0.5, nil, { "wpl", "western plague" }),
	P("zone", "Burning Steppes", 1428, 0.5, 0.5, nil, { "steppes" }),
	P("zone", "Searing Gorge", 1427, 0.5, 0.5, nil, {}),
	P("zone", "Badlands", 1418, 0.5, 0.5, nil, {}),
	P("zone", "Swamp of Sorrows", 1435, 0.5, 0.5, nil, { "sos" }),
	P("zone", "Blasted Lands", 1419, 0.5, 0.5, nil, {}),
	P("zone", "Arathi Highlands", 1417, 0.5, 0.5, nil, { "arathi" }),
	P("zone", "The Hinterlands", 1425, 0.5, 0.5, nil, { "hinterlands" }),
	P("zone", "Tirisfal Glades", 1420, 0.5, 0.5, nil, { "tirisfal" }),
	P("zone", "Silverpine Forest", 1421, 0.5, 0.5, nil, { "silverpine" }),
	-- Mount Hyjal (the game's own name; flight points "Summit of Eternity" and "Tainted Foothills" are in it).
	-- (2.9.30: with its map, 2482 in this client's UiMap table, so it is found in every language, not by its English name alone)
	P("zone", "Mount Hyjal", 2482, 0.5, 0.5, nil, { "hyjal", "mt hyjal", "hyjal summit" }),
}

-- (2.7.0) How many places a 2.6.5 copy knows: the first 79 above, in this order (frozen: tests/net/rest_265_test.lua; their
-- numbers travel as place codes in the drivers' lists). A place after them never travels by its own name: W.PlaceWire.
W.PLACES_WIRE_MAX = 79

-- side: "H" or "A" for a place only that faction's flight master serves (its capitals and towns), nil for both (neutral
-- towns, dungeons, zones). Core.Flights reads it too (W.PlaceSide).
-- A new town or city must be added here or to the neutral list in tests/core/place_words_test.lua.
local SIDE_OF = {}
for _, n in ipairs({ "Undercity", "Orgrimmar", "Thunder Bluff", "Crossroads", "Camp Mojache", "Brackenwall Village",
	"Splintertree Post", "Sun Rock Retreat", "Shadowprey Village", "Freewind Post", "Valormok", "Grom'gol", "Tarren Mill",
	"Kargath", "Stonard", "Hammerfall", "Revantusk Village" }) do SIDE_OF[n] = "H" end
for _, n in ipairs({ "Stormwind", "Ironforge", "Darnassus", "Feathermoon Stronghold", "Theramore", "Auberdine", "Southshore",
	"Menethil Harbor" }) do SIDE_OF[n] = "A" end
for _, p in ipairs(W.PLACES) do p.side = SIDE_OF[p.name] end

-- (2.7.0) The flight masters' towns that were no places before: every W.TAXI node (Core.Flights) whose name is no place
-- above (27 towns, 28 nodes). One entry per town:
--   side   "H" / "A" (that faction's flight master only), nil (both factions')
--   taxi   its W.TAXI.nodes ids: the flight master's world position is the town's (no map pin: mapID stays nil)
--   at     { uiMapID, x, y }: where W.PlaceAt finds it (TOWN_AT below)
--   wire   the zone a 2.6.5 copy names for a driver standing there (W.DestHere's zone, in English): what an older copy
--          is sent instead of the town (W.PlaceWire). nil where the zone's English name is not known here.
--   since  "2.7.0": the place is new (never sent by its name, never given a place code)
local function F(name, side, taxi, zone, names)
	return { name = name, kind = "town", zone = zone, wire = zone, side = side, taxi = taxi, names = names or {}, since = "2.7.0" }
end
local NEW_TOWNS = {
	-- Eastern Kingdoms
	F("Sentinel Hill", "A", { 4 }, "Westfall"),
	F("Lakeshire", "A", { 5 }, "Redridge Mountains"),
	F("Thelsamar", "A", { 8 }, "Loch Modan"),
	F("The Sepulcher", "H", { 10 }, "Silverpine Forest", { "sepulcher" }),
	F("Darkshire", "A", { 12 }, "Duskwood"),
	F("Refuge Pointe", "A", { 16 }, "Arathi Highlands", { "refuge point" }),
	F("Aerie Peak", "A", { 43 }, "The Hinterlands", { "aerie" }),
	F("Nethergarde Keep", "A", { 45 }, "Blasted Lands", { "nethergarde" }),
	F("Chillwind Camp", "A", { 66 }, "Western Plaguelands", { "chillwind" }),
	F("Flame Crest", "H", { 70 }, "Burning Steppes", { "flamecrest" }),
	F("Morgan's Vigil", "A", { 71 }, "Burning Steppes", { "morgans", "morgan vigil" }),
	F("Rog'mar", "H", { 3203 }, "The Riverglades", { "rog mar" }),
	F("Tidegear Coast", "A", { 3205 }, nil, { "tidegear" }),
	F("Powderfuse Port", nil, { 3274, 3275 }, "The Riverglades", { "powderfuse" }),
	F("Farholde Keep", "A", { 3276 }, nil, { "farholde" }),
	-- Kalimdor
	F("Rut'theran Village", "A", { 27 }, "Teldrassil", { "rut theran", "ruttheran" }),
	F("Astranaar", "A", { 28 }, "Ashenvale", { "astranar" }),
	F("Thalanaar", "A", { 31 }, "Feralas", {}),
	F("Stonetalon Peak", "A", { 33 }, "Stonetalon Mountains", {}),
	F("Nijel's Point", "A", { 37 }, "Desolace", { "nijel", "nijels" }),
	F("Bloodvenom Post", "H", { 48 }, "Felwood", { "bloodvenom" }),
	F("Zoram'gar Outpost", "H", { 58 }, "Ashenvale", { "zoramgar", "zoram gar" }),
	F("Talrendis Point", "A", { 64 }, "Azshara", { "talrendis" }),
	F("Talonbranch Glade", "A", { 65 }, "Felwood", { "talonbranch" }),
	F("Camp Taurajo", "H", { 77 }, "The Barrens", { "taurajo" }),
	F("Summit of Eternity", nil, { 559 }, "Mount Hyjal", {}),
	F("Tainted Foothills", nil, { 3242 }, "Mount Hyjal", {}),
}
-- Where each new town is on its zone's map (uiMapID, x, y), for W.PlaceAt only: its flight master's world position (W.TAXI)
-- put on the zone map's own bounds in the WoW Forever client tables (UiMap and UiMapAssignment, build 1.60.1; Mount Hyjal is
-- 2482, the Riverglades 2548). Kept apart from mapID on purpose: a new town still has no map pin and goes out as its zone.
-- Tidegear Coast is left out: no zone map in those tables is known to be its own (W.PlaceAt knows it by its flight master).
local TOWN_AT = {
	["Sentinel Hill"] = { 1436, 0.566, 0.527 }, ["Lakeshire"] = { 1433, 0.253, 0.590 }, ["Thelsamar"] = { 1432, 0.339, 0.508 },
	["The Sepulcher"] = { 1421, 0.456, 0.424 }, ["Darkshire"] = { 1431, 0.776, 0.444 }, ["Refuge Pointe"] = { 1417, 0.458, 0.461 },
	["Aerie Peak"] = { 1425, 0.111, 0.461 }, ["Nethergarde Keep"] = { 1419, 0.655, 0.244 }, ["Chillwind Camp"] = { 1422, 0.429, 0.850 },
	["Flame Crest"] = { 1428, 0.656, 0.242 }, ["Morgan's Vigil"] = { 1428, 0.844, 0.683 }, ["Rog'mar"] = { 2548, 0.596, 0.451 },
	["Powderfuse Port"] = { 2548, 0.779, 0.526 }, ["Farholde Keep"] = { 2548, 0.606, 0.816 }, ["Rut'theran Village"] = { 1438, 0.584, 0.939 },
	["Astranaar"] = { 1440, 0.345, 0.480 }, ["Thalanaar"] = { 1444, 0.895, 0.459 }, ["Stonetalon Peak"] = { 1442, 0.365, 0.072 },
	["Nijel's Point"] = { 1443, 0.647, 0.104 }, ["Bloodvenom Post"] = { 1448, 0.344, 0.539 }, ["Zoram'gar Outpost"] = { 1440, 0.122, 0.338 },
	["Talrendis Point"] = { 1447, 0.119, 0.775 }, ["Talonbranch Glade"] = { 1448, 0.625, 0.242 }, ["Camp Taurajo"] = { 1413, 0.445, 0.591 },
	["Summit of Eternity"] = { 2482, 0.686, 0.441 }, ["Tainted Foothills"] = { 2482, 0.551, 0.825 },
}
for _, p in ipairs(NEW_TOWNS) do
	p.at = TOWN_AT[p.name]
	W.PLACES[#W.PLACES + 1] = p
end

-- (2.9.9) The dungeons and zones that were no places before. Like the 2.7.0 towns they never travel by their own name:
--   r      a dungeon (or Valanaar) is where you are only within so many yards of its entrance: 25 to 60 where an older place
--          is around or beside it (a city, Marshal's Refuge), more out in a zone, where an older copy knows only the zone
--   wire   what an older copy reads there (its W.DestHere): the city, zone or town it has always shown
--   also   another zone a driver at the entrance may name (the entrance lies on a border)
--   under  the map of the city below the entrance: a driver indoors on that map is in the city, not at the entrance
-- Entrances: map points two or more sources agree on (Valanaar: one source), on the zone maps' own bounds in the client tables (build 1.60.1).
local function N(kind, name, mapID, x, y, zone, names, r, wire)
	local p = P(kind, name, mapID, x, y, zone, names)
	p.since, p.r, p.wire = "2.9.9", r, wire or zone or name
	W.PLACES[#W.PLACES + 1] = p
	return p
end
N("dungeon", "City of Dalaran", 1416, 0.088, 0.596, "Alterac Mountains", { "dalaran", "dala", "dalaran city" }, 250).also = "Silverpine Forest"
N("dungeon", "Alcaz Prison", 1445, 0.754, 0.139, "Dustwallow Marsh", { "alcaz", "alcaz island" }, 150)
N("dungeon", "Blackmaw Hold", 1447, 0.386, 0.332, "Azshara", { "blackmaw" }, 150)
N("dungeon", "Excavation Site: Wetlands", 1437, 0.507, 0.611, "Wetlands", { "excavation site" }, 200)
N("dungeon", "Krol'dok Stronghold", 2548, 0.375, 0.382, "The Riverglades", { "kroldok", "krol dok" }, 150)
N("dungeon", "Ruins of Lordaeron", 1420, 0.632, 0.675, "Tirisfal Glades", { "lordaeron" }, 40, "Undercity").under = 1458
N("dungeon", "The Drowned City", 1434, 0.216, 0.277, "Stranglethorn Vale", {}, 150)
N("dungeon", "The Hall of Thanes", 1455, 0.283, 0.476, "Ironforge", {}, 25)
N("dungeon", "The Shaper's Terrace", 1449, 0.482, 0.055, "Un'Goro Crater", {}, 60, "Marshal's Refuge")
N("dungeon", "Ragefire Chasm", 1454, 0.526, 0.490, "Orgrimmar", { "rfc", "ragefire" }, 25)
N("dungeon", "Stormwind Stockade", 1453, 0.508, 0.670, "Stormwind", { "stocks", "stockade", "stockades", "stormwind stockades" }, 25)
N("dungeon", "The Deadmines", 1436, 0.419, 0.728, "Westfall", { "vc", "deadmine", "dead mines" }, 200)
N("town", "Valanaar", 2521, 0.622, 0.726, "Zephras Isle", {}, 250)
local ZONE_OF = {} -- [uiMapID] = the zone's name (W.PlaceFromBeacon)
for _, z in ipairs({ { "Alterac Mountains", 1416, "alterac" }, { "Loch Modan", 1432 }, { "Duskwood", 1431 }, { "Westfall", 1436 },
	{ "Redridge Mountains", 1433, "redridge" }, { "Wetlands", 1437 }, { "Deadwind Pass", 1430, "deadwind" },
	{ "The Riverglades", 2548 }, { "Shen'dralas", 2652, "shen dralas" }, { "Durotar", 1411 }, { "Mulgore", 1412 },
	{ "Dun Morogh", 1426 }, { "Elwynn Forest", 1429, "elwynn" }, { "Teldrassil", 1438 }, { "Darkshore", 1439 },
	{ "Zephras Isle", 2521, "zephras" } }) do
	N("zone", z[1], z[2], 0.5, 0.5, nil, { z[3] })
	ZONE_OF[z[2]] = z[1]
end
-- (2.9.30) the zones of the first list too: a client in another language read them as "Unknown" away from their towns
local OLD_ZONE = {}
for _, p in ipairs(W.PLACES) do
	if p.kind == "zone" and p.mapID and not ZONE_OF[p.mapID] then OLD_ZONE[p.mapID] = p.name end
end

-- The entrances by the map a player there is on: DOORS[uiMapID] = { { place, x, y, yards across the map }, ... } (a zone map
-- is two thirds as high as it is wide). Two entrances are read on a second map too: Dalaran's on Silverpine Forest's, the
-- Ruins of Lordaeron on the Undercity's.
local DOORS = {}
do
	local WIDE = { [1416] = 2800, [1421] = 4200, [1445] = 5250, [1447] = 5071, [1437] = 4135, [2548] = 4850, [1420] = 4519, [1458] = 959,
		[1434] = 6381, [1455] = 791, [1449] = 3700, [1454] = 1403, [1453] = 1738, [1436] = 3500, [2521] = 5562 }
	local function door(p, map, x, y)
		DOORS[map] = DOORS[map] or {}
		table.insert(DOORS[map], { p, x, y, WIDE[map] })
	end
	for _, p in ipairs(W.PLACES) do
		if p.r then door(p, p.mapID, p.x, p.y) end
		if p.name == "City of Dalaran" then door(p, 1421, 0.694, 0.457) end
		if p.under then door(p, p.under, 0.725, 0.115) end
	end
end

function W.DoorAt(mapID, x, y, more)
	local doors = mapID and DOORS[mapID]
	if not (doors and num(x) and num(y)) then return nil end
	local best, bestD
	for i = 1, #doors do
		local d = doors[i]
		local dx, dy = (x - d[2]) * d[4], (y - d[3]) * d[4] * 2 / 3
		local yards = math.sqrt(dx * dx + dy * dy)
		if yards <= d[1].r + (more or 0) and (not bestD or yards < bestD) then best, bestD = d[1], yards end
	end
	return best
end

---------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------

-- A destination or service name made safe to show and to put in a whisper macro: only
-- letters, digits, spaces, ' and -, at most 32 bytes. "" when nothing is left.
function W.CleanDest(text)
	local s = W.Clean(W.Plain(text) or "", 96)
	s = s:gsub("[^%w '%-]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return (W.Clean(s, 32):gsub(" $", ""))
end

-- Lower case, apostrophes dropped, anything else that is not a letter or digit a single
-- space, no space at either end. "Light's Hope  Chapel!" -> "lights hope chapel".
function W.NormPlace(text)
	local s = str(text)
	if not s then return "" end
	s = s:lower():gsub("['`]", ""):gsub("\226\128\153", "") -- ' ` and the curly ’
	s = s:gsub("[^%a%d]+", " "):gsub("^ +", ""):gsub(" +$", "")
	return s
end

-- Lower case that knows the accented Latin capitals and the Cyrillic ones (string.lower only surely knows ASCII).
local function lowerWords(s)
	s = s:lower()
	s = s:gsub("\195([\128-\158])", function(c)
		local n = c:byte()
		return n ~= 151 and ("\195" .. string.char(n + 32)) or nil
	end)
	s = s:gsub("\208([\129\144-\175])", function(c)
		local n = c:byte()
		if n == 129 then return string.char(209, 145) end -- (built here: matched, never drawn)
		if n <= 159 then return "\208" .. string.char(n + 32) end
		return "\209" .. string.char(n - 32)
	end)
	return s
end

-- W.NormPlace for every language: letters outside ASCII are kept as typed, ASCII punctuation is a space.
local function wordsOf(text)
	local s = str(text)
	if not s then return "" end
	s = lowerWords(s):gsub("['`]", ""):gsub("\226\128\153", "")
	s = s:gsub("[%z\1-\47\58-\64\91-\96\123-\127]+", " "):gsub("^ +", ""):gsub(" +$", "")
	return s
end

-- wordsOf without the accents players leave out ("Bahía del Botín" -> "bahia del botin"): the Latin letters of \195 only.
local PLAIN_OF = { ["\160"] = "a", ["\161"] = "a", ["\162"] = "a", ["\163"] = "a", ["\164"] = "a", ["\167"] = "c", ["\168"] = "e",
	["\169"] = "e", ["\170"] = "e", ["\171"] = "e", ["\173"] = "i", ["\174"] = "i", ["\175"] = "i", ["\177"] = "n", ["\179"] = "o",
	["\180"] = "o", ["\181"] = "o", ["\182"] = "o", ["\186"] = "u", ["\187"] = "u", ["\188"] = "u" }
local function plainWords(text)
	return (wordsOf(text):gsub("\195([\128-\191])", PLAIN_OF))
end
Mod.plainWords = plainWords

-- Every name (normalised) -> its place. The first place to claim a name keeps it.
local byName = {}
for _, p in ipairs(W.PLACES) do
	local own = W.NormPlace(p.name)
	if own ~= "" and not byName[own] then byName[own] = p end
	for i, n in ipairs(p.names) do
		n = W.NormPlace(n)
		p.names[i] = n
		if n ~= "" and not byName[n] then byName[n] = p end
	end
end

-- the first word of a translated map name that a player leaves out ("Les Tarides" -> "tarides")
local ARTICLES = { the = true, der = true, die = true, das = true, le = true, la = true, les = true, el = true,
	los = true, las = true, o = true, os = true, as = true }

-- Names in other languages (W.PlaceNames.Every) as players type them: lower case, with the accents and without, and without
-- a first article ("El Cruce": "cruce").
local function asTyped(names)
	local out, seen = {}, {}
	local function add(text)
		if seen[text] then return end
		seen[text] = true
		out[#out + 1] = text
		local first, rest = text:match("^(%S+) (.+)$")
		if first and ARTICLES[first] then add(rest) end
	end
	for _, own in ipairs(names) do
		add(wordsOf(own))
		add(plainWords(own))
	end
	return out
end
for _, p in ipairs(W.PLACES) do p.others = asTyped(NAMES.Every(p.name)) end

-- What a player types to FIND a place is in the language the names are shown in, and in no other: the names of p in it (as
-- typed) and, second, the short ones every player uses whatever the language ("uc", three letters at most: whole only).
-- nil when that language is English or has no names here: then the English names and nicknames are the player's. What other
-- players wrote is read in every language instead (exact, W.ValidDest, DR.AskedPlaces).
local ownNames, ownCode = {}, nil
local function namesOf(p)
	local code = W.Locale and W.Locale.Code and W.Locale.Code() or "enUS"
	if code ~= ownCode then ownNames, ownCode = {}, code end
	local kept = ownNames[p]
	if not kept then
		kept = { asTyped(NAMES.Every(p.name, code)), {} }
		for _, n in ipairs(p.names) do
			if #n <= 3 then kept[2][#kept[2] + 1] = n end
		end
		ownNames[p] = kept
	end
	if #kept[1] == 0 then return nil end
	return kept[1], kept[2]
end

-- The text a search box holds for a place that was chosen from a list, not typed: its name as this player would type it.
function W.PlaceBox(name)
	return type(name) == "string" and NAMES.Of(name, W.Locale and W.Locale.Code and W.Locale.Code()) or name
end

-- A name in any language of W.PlaceNames, whole (capitals and accents do not matter) -> the English one, or nil. The index
-- also has each name as a copy of Wuber that does not know it sends it (W.CleanDest drops the accented letters: "Baha del
-- Botn"), where that is no name of another place. Made at the first question.
local anyLanguage
local function inEnglishAny(text)
	if not anyLanguage then
		anyLanguage = {}
		local function add(name, text)
			local key = plainWords(text)
			if #key >= 4 and not anyLanguage[key] then anyLanguage[key] = name end
		end
		for _, p in ipairs(W.PLACES) do
			for _, own in ipairs(p.others) do add(p.name, own) end
		end
		for _, name in pairs(NAMES.MAPS) do
			for _, own in ipairs(NAMES.Every(name)) do add(name, own) end
		end
		for _, node in pairs(W.TAXI and W.TAXI.nodes or {}) do
			for _, own in ipairs(NAMES.Every(node[1])) do add(node[1], own) end
		end
		for _, p in ipairs(W.PLACES) do
			for _, own in ipairs(NAMES.Every(p.name)) do add(p.name, W.CleanDest(own)) end
		end
	end
	return str(text) and anyLanguage[plainWords(text)] or nil
end

-- The text to SHOW for a place, in the language Wuber shows (W.Locale.Code: the game's own, or English while the player has
-- "Show Wuber in English" on). Given a place name (or a W.PLACES entry, or a zone's name as this client says it): Blizzard's name in
-- that language where Core/PlaceNames.lua has it (every place, in Spanish); for a city or zone with a map, when it is the
-- client's language, the client's own map name; otherwise exactly what was given (nil stays nil). The English name stays
-- the identity everywhere it is sent, saved, compared or looked up: use this only at a draw call (the rules:
-- docs/localisation/PLACE-NAMES.md).
local shownByName = {}
for _, p in ipairs(W.PLACES) do
	if (p.kind == "city" or p.kind == "zone") and p.mapID and not shownByName[p.name] then shownByName[p.name] = p end
end
-- (language rounds) a zone a translated client still names in English (the German WoW Forever client gives back
-- "Winterspring" for Winterquell): Wuber's own word for it, when the language file has one. Only used when the
-- client's name is the English one unchanged, so a client that names it itself always wins.
local ZONE_WORDS = W.LWords(function() return { Winterspring = W.LC("zone", "Winterspring") } end)

-- this client's name of a map -> the English one, for the maps it names in its own way ("Vallefresno", "Stormwind City"):
-- a zone's text comes from the game in the client's language. Read once the game answers.
local englishOf
local function inEnglish(text)
	if not englishOf then
		if not (C_Map and C_Map.GetMapInfo) then return nil end
		local out, answered = {}, false
		local function add(mapID, name)
			local ok, info = pcall(C_Map.GetMapInfo, mapID)
			local own = ok and type(info) == "table" and str(info.name) or nil
			if own then answered = true end
			if own and own ~= name and not out[own] then out[own] = name end
		end
		for _, p in pairs(shownByName) do add(p.mapID, p.name) end
		for mapID, name in pairs(NAMES.MAPS) do add(mapID, name) end
		if not answered then return nil end
		englishOf = out
	end
	return englishOf[text]
end

function W.PlaceLabel(place)
	local given = place
	if type(place) == "table" then given = place.name end
	if type(given) ~= "string" then return place end
	local loc = W.Locale
	if not (loc and loc.Code) then return given end
	local code, client = loc.Code(), loc.Client()
	if code == "enUS" and client == "enUS" then return given end
	local name = shownByName[given] and given or inEnglish(given) or inEnglishAny(given) or given
	if code == "enUS" then return name end
	local own = NAMES.Of(name, code)
	if own then return own end
	local p = shownByName[name]
	if code ~= client or not p or not (C_Map and C_Map.GetMapInfo) then return name end
	local okc, info = pcall(C_Map.GetMapInfo, p.mapID)
	if okc and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
		if info.name == name and ZONE_WORDS[name] and ZONE_WORDS[name] ~= name then return ZONE_WORDS[name] end
		return info.name
	end
	return name
end

-- The place an English name or a nickname belongs to exactly ("the" in front or not), or nil.
local function known(text)
	local n = W.NormPlace(text)
	if n == "" then return nil end
	return byName[n] or byName[(n:gsub("^the ", ""))] or byName["the " .. n]
end
-- The same for a name in any language (W.PlaceNames): whatever language a place is written in, it is the one place.
local function exact(text)
	local p = known(text)
	if p then return p end
	local name = inEnglishAny(text)
	return name and known(name) or nil
end
W.ExactPlace = exact

-- The place a rider means: an exact name first ("uc", "Booty Bay"), then the first place
-- with a name that starts with what was typed (three letters or more: "gadg"). nil if none.
function W.FindPlace(text)
	local hit = exact(text)
	if hit then return hit end
	local n = W.NormPlace(text)
	if #n < 3 then return nil end
	for _, p in ipairs(W.PLACES) do
		if W.NormPlace(p.name):sub(1, #n) == n then return p end
	end
	for _, p in ipairs(W.PLACES) do
		for _, alias in ipairs(p.names) do
			if alias:sub(1, #n) == n then return p end
		end
	end
	return nil
end

-- Places for a search box: the exact match first, then names that start with the text,
-- then names that contain it. At most `max` (default 8). Empty text: an empty list. The names are those of the player's own
-- language (namesOf), else the English ones and the one shown (W.PlaceLabel), with or without its accents.
-- (2.7.0) Only places for side (default: this character's faction; W.PlaceUsable): never another faction's own town.
function W.SearchPlaces(text, max, side)
	max = num(max) or 8
	local out, seen = {}, {}
	local n = W.NormPlace(text)
	local typed = plainWords(text)
	if n == "" and typed == "" then return out end
	local whole
	for _, p in ipairs(W.PLACES) do
		local own, short = namesOf(p)
		if not own then whole = known(text) break end
		for _, a in ipairs(own) do if a == typed then whole = p end end
		for _, a in ipairs(short) do if a == typed then whole = whole or p end end
	end
	local theirs = whole and not W.PlaceUsable(whole, side) -- (2.9.9: "Stormwind" typed by a Horde character is not the Stockade)
	local function add(p)
		if p and not seen[p] and #out < max and W.PlaceUsable(p, side) and not (theirs and p.r) then
			seen[p] = true
			out[#out + 1] = p
		end
	end
	add(whole)
	for pass = 1, 2 do
		for _, p in ipairs(W.PLACES) do
			local names, shown = namesOf(p), nil
			local words = typed
			if not names then
				names, words = { W.NormPlace(p.name) }, n
				for _, a in ipairs(p.names) do names[#names + 1] = a end
				local label = W.PlaceLabel(p.name)
				if label ~= p.name then
					shown = plainWords(label)
					names[#names + 1] = shown
				end
			end
			for _, a in ipairs(names) do
				local look = a == shown and typed or words
				local at = look ~= "" and a:find(look, 1, true)
				if at and (pass == 2 or at == 1) then
					add(p)
					break
				end
			end
		end
	end
	return out
end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if not ok then return nil end
	return a, b, c
end

---------------------------------------------------------------------------
-- A place from a typed line: "/wuber <place>" and the "Where to?" box
---------------------------------------------------------------------------

-- The edit distance between a and b (added, dropped, changed, two swapped), or limit + 1.
-- Three rows kept for every call (no tables made per call).
local ROWS = { {}, {}, {} }
-- (perf audit, 26 Nov 2026) Most words a chat line holds are nowhere near a place name, and the grid below costs
-- length x length steps for each name. Every edit (added, dropped, changed, two swapped) takes at most one letter
-- of a away from b's letters, so when more than limit of a's letters have no partner in b the distance is over
-- the limit: said after one pass over the word.
-- (2.7.0) Most words are far from most place names (a word of six letters shares two or three letters with a name), and
-- counting both words' letters was most of the cost of reading a chat line, which holds each new word against the
-- hundred and more names. So first one cheap pass: a name's letters (a to z, the apostrophe, the space and the hyphen)
-- are one number, a bit for each letter it has (made once and kept: the place names come to about five hundred
-- spellings, so up to 1,024 are kept), and a word's letters that the name has none of are counted against it, stopping
-- as soon as there are more than limit of them. Each of those has no partner in the name, so the count below would
-- have found at least as many: the answer is the same for every pair, and no string, table or pattern is made per
-- call. (A letter outside that list is not counted by this pass, only by the count below.)
local BIT, BIT2 = {}, {} -- letter -> 2^k, 2^(k+1)
do
	local alphabet = "abcdefghijklmnopqrstuvwxyz' -"
	for k = 1, #alphabet do
		local c = alphabet:byte(k)
		BIT[c], BIT2[c] = 2 ^ (k - 1), 2 ^ k
	end
end
local MASK, MASK_N = {}, 0
local function maskOf(b)
	local m = MASK[b]
	if m then return m end
	m = 0
	for j = 1, #b do
		local c = b:byte(j)
		local p = BIT[c]
		if p and m % BIT2[c] < p then m = m + p end
	end
	if MASK_N >= 1024 then MASK, MASK_N = {}, 0 end -- (names are fixed: this only turns over for spellings made up on the spot)
	MASK[b], MASK_N = m, MASK_N + 1
	return m
end
local LETTERS = {}
for c = 0, 255 do LETTERS[c] = 0 end -- every letter has its slot from the start: counting and clearing never grows or shrinks the table
local function farApart(a, b, limit)
	local m, out = maskOf(b), 0
	for i = 1, #a do
		local c = a:byte(i)
		local p = BIT[c]
		if p and m % BIT2[c] < p then
			out = out + 1
			if out > limit then return true end
		end
	end
	for j = 1, #b do
		local c = b:byte(j)
		LETTERS[c] = LETTERS[c] + 1
	end
	local alone = 0
	for i = 1, #a do
		local c = a:byte(i)
		local n = LETTERS[c]
		if n > 0 then LETTERS[c] = n - 1 else alone = alone + 1 end
	end
	for j = 1, #b do LETTERS[b:byte(j)] = 0 end
	return alone > limit
end
local function distance(a, b, limit)
	local la, lb = #a, #b
	if math.abs(la - lb) > limit then return limit + 1 end
	if farApart(a, b, limit) then return limit + 1 end
	local prev2, prev, cur = ROWS[3], ROWS[1], ROWS[2]
	for j = 0, lb do prev[j] = j end
	for i = 1, la do
		cur[0] = i
		local best = i
		local ca = a:byte(i)
		for j = 1, lb do
			local cb = b:byte(j)
			local cost = ca == cb and 0 or 1
			local v = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
			if i > 1 and j > 1 and ca == b:byte(j - 1) and a:byte(i - 1) == cb then
				v = math.min(v, prev2[j - 2] + 1)
			end
			cur[j] = v
			if v < best then best = v end
		end
		if best > limit then return limit + 1 end
		prev2, prev, cur = prev, cur, prev2
	end
	return prev[lb]
end
W.EditDistance = distance

-- Typos a name of this length may carry: none below six letters, one up to seven, two from eight.
function W.TyposAllowed(n)
	if n < 6 then return 0 end
	if n < 8 then return 1 end
	return 2
end

-- Whether this character can use the place: its own side's or a neutral one (every place while the side is unknown).
function W.PlaceForMe(p)
	if type(p) ~= "table" then return false end
	local usable = call(W.PlaceUsable, p) -- (the one side rule, once it is here; nil while it is not)
	if usable ~= nil then return usable ~= false end
	local mine = W.Faction and W.Faction() or "" -- ("H", "A", or "" while unknown)
	return p.side == nil or p.side == "B" or (mine ~= "H" and mine ~= "A") or p.side == mine
end

-- Whether destination `dest` is a town or dungeon inside zone `zone` (both names as written in W.PLACES).
function W.InZone(dest, zone)
	local p = exact(dest)
	return p ~= nil and p.zone ~= nil and (p.zone == zone or p.r ~= nil and p.wire == zone)
end

-- Whether a driver whose place is `dest` serves riders who ask for `place`: the same place, or (2.9.9) the driver stands at a
-- new entrance and `place` is what an older copy calls that spot. Ragefire Chasm's door is in Orgrimmar: whoever asks for
-- Orgrimmar is still served there. Never the other way round.
function W.GoesTo(dest, place)
	if W.SamePlace(dest, place) then return true end
	local p = exact(dest)
	return p ~= nil and p.r ~= nil and W.SamePlace(p.wire, place)
end

-- What a player typed for a place, as it is saved and sent: the English name when the text is, whole, a name of a place in
-- any language (W.PlaceNames; capitals and accents do not matter: "entranas" is Undercity) or the one shown (W.PlaceLabel:
-- a client's own map name), else the text as it is.
function W.PlaceTyped(text)
	if type(text) ~= "string" or known(text) then return text end
	local p = exact(text)
	if p then return p.name end
	local typed = plainWords(text)
	if typed == "" then return text end
	for _, p in ipairs(W.PLACES) do
		local label = W.PlaceLabel(p.name)
		if label ~= p.name and plainWords(label) == typed then return p.name end
	end
	return text
end

local LEAD_INS = { hey = true, wuber = true, please = true, take = true, me = true, to = true, summon = true,
	port = true, go = true, i = true, want = true, need = true, a = true, ride = true }
-- Every name a player may type, as { name, place, whole }: the names in the player's own language where W.PlaceNames has them
-- (whole: a short one, never by its first letters); else the English names and nicknames, then the names the game itself
-- gives the cities and zones in its own language, and the ones Wuber shows. Kept while the language stays and the game has
-- answered.
local nameList, nameCode

local function placeNames()
	local code = W.Locale and W.Locale.Code and W.Locale.Code() or ""
	if nameList and nameCode == code then return nameList end
	local list, answered = {}, false
	local function add(text, p, whole)
		local n = wordsOf(text)
		if n == "" then return end
		list[#list + 1] = { n, p, whole }
		local first, rest = n:match("^(%S+) (.+)$")
		if first and ARTICLES[first] then list[#list + 1] = { rest, p } end
	end
	for _, p in ipairs(W.PLACES) do
		local own, short = namesOf(p)
		if own then
			answered = true
			for _, n in ipairs(own) do add(n, p) end
			for _, n in ipairs(short) do add(n, p, true) end
		else
			add(p.name, p)
		end
	end
	for _, p in ipairs(W.PLACES) do
		if not namesOf(p) then
			for _, n in ipairs(p.names) do add(n, p) end
		end
	end
	for _, p in ipairs(W.PLACES) do
		if (p.kind == "city" or p.kind == "zone") and p.mapID and not namesOf(p) then
			local info = C_Map and C_Map.GetMapInfo and W.Plain(call(C_Map.GetMapInfo, p.mapID))
			if type(info) == "table" and str(info.name) then
				answered = true
				add(info.name, p)
			end
			local label = W.PlaceLabel(p.name)
			if label ~= p.name then add(label, p) end
		end
	end
	if answered then nameList, nameCode = list, code end
	return list
end

local function chars(s)
	local n = 0
	for _ in s:gmatch("[^\128-\191]") do n = n + 1 end
	return n
end

local function addOnce(out, p)
	for _, q in ipairs(out) do
		if q == p then return end
	end
	out[#out + 1] = p
end

-- Whether a run of words is, whole, a name of a place that is not for this character (the other faction's own town).
local function namesOtherSide(run, list)
	for _, e in ipairs(list) do
		if e[1] == run and not W.PlaceForMe(e[2]) then return true end
	end
	return false
end

-- A name that came with 2.9.9: a new place's, or a raid's full name under its older place.
local RAIDS = { ["blackwing lair"] = true, ["ruins of ahnqiraj"] = true, ["temple of ahnqiraj"] = true, ["ahnqiraj temple"] = true }
local function newName(e) return e[2].since == "2.9.9" or RAIDS[e[1]] == true end

-- The places a run of words names: by a whole name, else by its first letters (three; two in Chinese or Korean).
-- (2.9.9) First letters an older name begins with stay that place's: "storm" is Stormwind, never a choice between it and the
-- Stockade. A new name needs four letters ("she", "red" and "wet" are words), and "city" is not Dalaran. The whole name of the
-- other faction's city is no first letters of anything.
local function namedBy(run, list, out)
	local found = false
	for _, e in ipairs(list) do
		if e[1] == run and W.PlaceForMe(e[2]) then
			addOnce(out, e[2])
			found = true
		end
	end
	if found or ARTICLES[run] or run == "for" then return end -- ("ratchet for 5g": "for" is not the start of Forjaz)
	local wide = run:byte(1) >= 227
	if chars(run) < (wide and 2 or 3) or namesOtherSide(run, list) then return end
	local older = run == "city" or not wide and chars(run) < 4
	for _, e in ipairs(list) do
		if not e[3] and not newName(e) and e[1]:sub(1, #run) == run and W.PlaceForMe(e[2]) then older = true break end
	end
	for _, e in ipairs(list) do
		if not e[3] and e[1]:sub(1, #run) == run and W.PlaceForMe(e[2]) and not (older and newName(e)) then addOnce(out, e[2]) end
	end
end

-- The places a run of words is a small typo away from (the closest ones only). ASCII words only.
local function typoOf(run, list, out, best)
	if run:find("[\128-\255]") then return best end
	for _, e in ipairs(list) do
		local name, p = e[1], e[2]
		local limit = W.TyposAllowed(#name)
		if limit > 0 and W.PlaceForMe(p) then
			local d = distance(run, name, limit)
			if d <= limit then
				if d < best then
					best = d
					for i = #out, 1, -1 do out[i] = nil end
				end
				if d == best then addOnce(out, p) end
			end
		end
	end
	return best
end

-- The place a typed line means, for this character's side. Returns the place; or nil and the places that fit equally
-- well (none: nothing fits), and always, third, the line without its lead-in words ("take me to").
-- whole: match the whole line only (the search box, where a driver's name may be typed).
local function fromWords(text, whole)
	local words = {}
	for w in text:gmatch("%S+") do words[#words + 1] = w end
	while not whole and words[1] and LEAD_INS[words[1]] do table.remove(words, 1) end
	local line, n = table.concat(words, " "), #words
	if n == 0 then return nil, {}, line end
	local list = placeNames()
	local shortest = whole and n or 1
	-- the whole line first, then every run of words, longest first
	for size = n, shortest, -1 do
		local out = {}
		for i = 1, n - size + 1 do namedBy(table.concat(words, " ", i, i + size - 1), list, out) end
		if #out == 1 then return out[1], out, line end
		if #out > 1 then return nil, out, line end
		-- (2.7.0) the whole line is exactly the other faction's own town: nothing fits, never a zone that shares a word
		if size == n and namesOtherSide(line, list) then return nil, {}, line end
	end
	-- then one typo pass
	for size = n, shortest, -1 do
		local out, best = {}, 99
		for i = 1, n - size + 1 do best = typoOf(table.concat(words, " ", i, i + size - 1), list, out, best) end
		if #out == 1 then return out[1], out, line end
		if #out > 1 then return nil, out, line end
	end
	return nil, {}, line
end
function W.PlaceFromWords(text, whole)
	local typed, plain = wordsOf(text), plainWords(text)
	local place, choices, line = fromWords(typed, whole)
	-- only some of the accents typed ("Bahia del Botín"): the name without any
	if not place and #choices == 0 and plain ~= typed and W.PlaceBox("Undercity") ~= "Undercity" then place, choices = fromWords(plain, whole) end
	return place, choices, line
end

---------------------------------------------------------------------------
-- Positions
---------------------------------------------------------------------------

local NEAR = 0.08

-- The place at (x, y) on map `mapID`: on a city's own map, the city wherever you stand;
-- otherwise the nearest town or dungeon on that map within 0.08, or nil. Zones are never
-- returned (a whole zone is not a summon spot). A 2.7.0 town counts by the same distance on its zone's map (p.at), never
-- one of the other faction. old = true: the places with a map pin only, as before 2.7.6 (what a driver's own spot and a
-- heard beacon are named by: those find a new town by yards, nearTown, on both sides of the wire). A 2.9.9 entrance
-- (W.DoorAt) only where nothing else is.
local nearTown
function W.PlaceAt(mapID, x, y, old)
	mapID, x, y = num(mapID), num(x), num(y)
	if not (mapID and x and y) then return nil end
	local best, bestD
	for _, p in ipairs(W.PLACES) do
		if p.r then -- (by its own yards, below)
		elseif p.mapID == mapID and p.kind ~= "zone" then
			if p.kind == "city" then return p end
			local dx, dy = p.x - x, p.y - y
			local d = math.sqrt(dx * dx + dy * dy)
			if d <= NEAR and (not bestD or d < bestD) then best, bestD = p, d end
		elseif not old and p.at and p.at[1] == mapID then
			local dx, dy = p.at[2] - x, p.at[3] - y
			local d = math.sqrt(dx * dx + dy * dy)
			if d <= NEAR and (not bestD or d < bestD) and W.PlaceUsable(p) then best, bestD = p, d end
		end
	end
	if best or old then return best end
	best = W.DoorAt(mapID, x, y)
	if best then return best end
	-- a new town whose zone map is not known (no p.at): its flight master's world position says
	local cont, wx, wy = W.WorldPos(mapID, x, y)
	local town = cont and nearTown(cont, wx, wy) or nil
	if town and not town.at and W.PlaceUsable(town) then return town end
	return nil
end

---------------------------------------------------------------------------
-- (2.7.0) Faction, flight masters and the wire
---------------------------------------------------------------------------

-- A place's faction: "H", "A", or nil (both). p: a W.PLACES entry, Stow.POOL entry, or a name.
function W.PlaceSide(p)
	if type(p) ~= "table" then p = exact(p) end
	local s = type(p) == "table" and p.side or nil
	return (s == "H" or s == "A") and s or nil
end

-- Whether a place is for a character of side ("H" or "A"; nil: this character's): its own side's and neutral places.
-- Every place LIST a player sees asks this (Where to?, its tiles, the driver's place search, the flight map); a lookup by
-- name (W.FindPlace, W.ExactPlace) never does: a place's name stays its identity for everyone. No faction known: all.
function W.PlaceUsable(p, side)
	if side == nil and type(W.Faction) == "function" then
		local ok, s = pcall(W.Faction)
		side = ok and s or nil
	end
	if side ~= "H" and side ~= "A" then return true end
	if type(p) ~= "table" then p = exact(p) end
	if type(p) ~= "table" then return true end
	return p.side == nil or p.side == "B" or p.side == side
end

-- A flight master's world position (W.TAXI, Core.Flights: read when asked): continent, wx, wy; nil when not known.
local function nodeWorld(id)
	local T = type(W.TAXI) == "table" and type(W.TAXI.nodes) == "table" and W.TAXI.nodes or nil
	local n = T and T[id]
	if type(n) ~= "table" or type(n[2]) ~= "number" or type(n[3]) ~= "number" or type(n[4]) ~= "number" then return nil end
	return n[2], n[3], n[4]
end

-- Yards from a town's flight master within which a position counts as that town (a town is about 200 yards across).
local TOWN_YARDS = 250
W.TOWN_YARDS = TOWN_YARDS

-- The 2.7.0 town (a place with taxi ids) nearest a world position within TOWN_YARDS on that continent, for side (nil: any),
-- and its yards; nil when none.
function nearTown(cont, wx, wy, side)
	cont, wx, wy = num(cont), num(wx), num(wy)
	if not (cont and wx and wy) then return nil end
	local best, bestD
	for _, p in ipairs(W.PLACES) do
		if type(p.taxi) == "table" and (side == nil or p.side == nil or p.side == side) then
			for _, id in ipairs(p.taxi) do
				local c, x, y = nodeWorld(id)
				if c == cont then
					local d = math.sqrt((x - wx) ^ 2 + (y - wy) ^ 2)
					if d <= TOWN_YARDS and (not bestD or d < bestD) then best, bestD = p, d end
				end
			end
		end
	end
	return best, bestD
end
W.TownNear = nearTown

-- The place of a flight master (a W.TAXI.nodes id): the town that names it (2.7.0 towns by their taxi ids, the older
-- places by the node's name: "Feathermoon" is Feathermoon Stronghold, "Moonglade" Nighthaven), or nil.
function W.FlightMasterPlace(id)
	id = num(id)
	if not id then return nil end
	for _, p in ipairs(W.PLACES) do
		if type(p.taxi) == "table" then
			for _, t in ipairs(p.taxi) do if t == id then return p end end
		end
	end
	local T = type(W.TAXI) == "table" and type(W.TAXI.nodes) == "table" and W.TAXI.nodes or nil
	local n = T and T[id]
	local p = type(n) == "table" and type(n[1]) == "string" and exact(n[1]) or nil
	if p and p.kind ~= "zone" then return p end
	return nil
end

-- (2.9.5) The older town nearest a world position, by its flight master within TOWN_YARDS (like nearTown for the 2.7.0
-- towns): it needs no area name in English and no map pin. side: only that faction's and neutral towns (nil: any).
local masters -- { place, continent, wx, wy } per flight master of an older town, built once from W.TAXI
local function nearOlderTown(cont, wx, wy, side)
	if not masters then
		local T = type(W.TAXI) == "table" and type(W.TAXI.nodes) == "table" and W.TAXI.nodes or nil
		if not T then return nil end
		masters = {}
		for id in pairs(T) do
			local p = W.FlightMasterPlace(id)
			local c, x, y = nodeWorld(id)
			if c and p and p.kind == "town" and not p.taxi then masters[#masters + 1] = { p, c, x, y } end
		end
	end
	local best, bestD
	for i = 1, #masters do
		local m = masters[i]
		if m[2] == cont and (side == nil or m[1].side == nil or m[1].side == side) then
			local d = math.sqrt((m[3] - wx) ^ 2 + (m[4] - wy) ^ 2)
			if d <= TOWN_YARDS and (not bestD or d < bestD) then best, bestD = m[1], d end
		end
	end
	return best
end

-- The text a place travels as. A place a 2.6.5 copy knows (the first W.PLACES_WIRE_MAX) and any text no place knows go as
-- given. A 2.7.0 town goes as its zone (p.wire: exactly what a 2.6.5 driver standing there sends, so an older copy shows
-- what it showed before); a town whose zone is not known here goes as the zone the player stands in when here is true (a
-- driver's own beacon: what 2.6.5 sends), else "Unknown". name may be a W.PLACES entry. (2.9.9) From a driver standing at
-- a new entrance goes exactly what 2.9.6 reads there (readHere), so for older copies nothing changes at all.
local doorHere, readHere
function W.PlaceWire(name, here)
	local p = name
	if type(p) ~= "table" then p = exact(name) end
	if type(p) ~= "table" or not p.since then return name end
	if here and p.since == "2.9.9" then
		local z -- (a zone by its text in this client's language: 2.9.6 checks it against the map's own name)
		if p.r and doorHere() == p then
			local name, at = readHere()
			if not (at and at.kind == "zone" and at.since) then return name end
			z = W.ZoneHere()
		elseif p.kind == "zone" then
			z = W.ZoneHere()
			if (W.DestHere()) ~= p.name then z = nil end
		end
		if z then return z end
	end
	if p.wire then return p.wire end
	if here then
		local okz, z = pcall(W.ZoneHere)
		z = okz and str(z) or nil
		if z and not W.SamePlace(z, p.name) then return z end
	end
	return "Unknown"
end

-- W.PlaceWire for any text (a list row's place, a check code's): always a string, "" for none.
function W.PlaceWireText(text)
	if type(text) ~= "string" then return "" end
	local w = W.PlaceWire(text)
	return type(w) == "string" and w or text
end

-- What two places are matched as in a list question and its rows: the text each travels as, so an older copy's zone and my
-- own new town there are one place. The name itself where the zone is not known here (Unknown would match any such town).
function W.PlaceMatch(text)
	local w = W.PlaceWireText(text)
	return w == "Unknown" and text or w
end

-- What a heard text names, given a place of my own it may stand for: mine when the text is mine's wire form (a 2.7.0 town
-- sent as its zone: a rider's R names the dest my beacon sent), else the text.
function W.PlaceFromWire(text, mine)
	local p = mine and exact(mine)
	if type(text) == "string" and p and p.since and (W.SamePlace(W.PlaceWire(p, true), text) or W.SamePlace(p.wire, text)) then return p.name end
	return text
end

-- A heard beacon's place as this rider shows it (Net.Beacons): dest as W.ValidDest gave it, unless it is not a town, city or
-- dungeon (a zone, the driver's map name, "Unknown") and the driver stands at a 2.7.0 town of my side: then that town (an
-- older copy and a 2.7.0 driver both send the zone there). The town's own zone only: a driver in Ashenvale who says
-- "The Barrens" stays "The Barrens".
-- (2.9.9) The same at a new entrance (W.DoorAt), from what an older copy reads there. "Undercity" said on the Undercity's
-- own map is the city below the Ruins of Lordaeron: a 2.9.9 driver up there sends Tirisfal Glades' map (Net.Beacons).
-- A 2.9.9 zone named in a language other than English (W.ValidDest: its map's name here, or "Unknown") is told by its map.
function W.PlaceFromBeacon(dest, mapID, x, y, side)
	local p = exact(dest or "")
	local door = W.DoorAt(mapID, x, y)
	if door and door.under ~= mapID and (not p or p.name == door.wire or p.name == door.zone or p.name == door.also) then return door.name end
	if p and p.kind ~= "zone" then return dest end
	local zone = not p and mapID and (ZONE_OF[mapID] or (dest == nil or dest == "" or dest == "Unknown") and OLD_ZONE[mapID]) -- (a driver's own words stay)
	if zone then dest, p = zone, exact(zone) end
	local cont, wx, wy = W.WorldPos(mapID, x, y)
	if not cont then return dest end
	if side == nil and type(W.Faction) == "function" then
		local ok, s = pcall(W.Faction)
		side = ok and (s == "H" or s == "A") and s or nil
	end
	local town = nearTown(cont, wx, wy, side)
	if not town then return dest end
	if p and town.wire and W.NormPlace(town.wire) ~= W.NormPlace(p.name) then return dest end
	return town.name
end

local function getXY(p)
	return p:GetXY()
end

-- A position vector's own x and y fields (what its GetXY returns), when both are numbers: no call, no closure.
local function fields(v)
	if type(v) ~= "table" then return nil end
	local x = num(rawget(v, "x"))
	local y = x and num(rawget(v, "y"))
	if y then return x, y end
	return nil
end

-- Map ID -> city place (whole map is the city) or true (has a town/dungeon); built once from W.PLACES (at most #W.PLACES entries, never grown).
local spotByMap = {}
for _, p in ipairs(W.PLACES) do
	if p.mapID and p.kind ~= "zone" and not p.r then
		if p.kind == "city" then
			if type(spotByMap[p.mapID]) ~= "table" then spotByMap[p.mapID] = p end
		elseif not spotByMap[p.mapID] then
			spotByMap[p.mapID] = true
		end
	end
end

-- The player's map and position on it: mapID, x, y (any may be nil, e.g. in an instance).
function W.MyPosition()
	local CM = C_Map
	if type(CM) ~= "table" then return nil end
	local mapID = num(call(CM.GetBestMapForUnit, "player"))
	if not mapID then return nil end
	local pos = call(CM.GetPlayerMapPosition, mapID, "player")
	if pos == nil or W.Plain(pos) == nil then return mapID end
	local fx, fy = fields(pos)
	if fx then return mapID, fx, fy end
	local ok, x, y = pcall(getXY, pos)
	if not ok then return mapID end
	return mapID, num(x), num(y)
end
local myPosition = W.MyPosition

-- (2.9.9) The new place whose entrance the player stands at, or nil. Only on a map that has one is the position read, and once a
-- frame there: every chat line asks, several times.
local doorSpot, doorMap, doorTime
function doorHere()
	local mapID, p
	if W.MyPosition ~= myPosition then
		local x, y
		mapID, x, y = W.MyPosition()
		p = W.DoorAt(mapID, x, y)
	else
		mapID = type(C_Map) == "table" and num(call(C_Map.GetBestMapForUnit, "player")) or nil
		if not (mapID and DOORS[mapID]) then return nil end
		if doorTime ~= GetTime() or doorMap ~= mapID then
			doorSpot, doorMap, doorTime = W.DoorAt(myPosition()), mapID, GetTime()
		end
		p = doorSpot
	end
	if p and p.under == mapID then
		-- the Undercity's map: up in the ruins, or in the halls below them
		if exact(str(call(GetSubZoneText)) or "") ~= p and (type(IsIndoors) ~= "function" or W.Plain(call(IsIndoors))) then return nil end
	end
	return p
end

-- Where the player stands, as a destination: a 2.9.9 entrance (doorHere), else (readHere) the subzone if it is a place ("Ratchet"),
-- else the place at the player's map position, else the zone (its place name if it is
-- one), else the map's name. Returns name (always a string), place (or nil).
function W.DestHere()
	local p = doorHere()
	if p then return p.name, p end
	return readHere()
end

function readHere()
	local sub = str(call(GetSubZoneText))
	local p = sub and exact(sub)
	-- (a 2.9.9 place never by its subzone: "Ruins of Lordaeron" is the whole courtyard, and riders go by the position)
	if p and p.kind ~= "zone" and not p.r then return p.name, p end
	local mapID, x, y
	if W.MyPosition ~= myPosition then
		mapID, x, y = W.MyPosition()
		p = W.PlaceAt(mapID, x, y, true)
		if p then return p.name, p end
	else
		local CM = C_Map
		mapID = type(CM) == "table" and num(call(CM.GetBestMapForUnit, "player")) or nil
		local spot = mapID and spotByMap[mapID] or nil
		if type(spot) == "table" then return spot.name, spot end
		if spot then
			local pos = call(CM.GetPlayerMapPosition, mapID, "player")
			if pos ~= nil and W.Plain(pos) ~= nil then
				local px, py = fields(pos)
				local ok = px ~= nil
				if not ok then ok, px, py = pcall(getXY, pos) end
				if ok then
					p = W.PlaceAt(mapID, num(px), num(py), true)
					if p then return p.name, p end
				end
			end
		end
	end
	-- (2.7.0) a flight master's town (no map pin): the player's world position near its flight master, any language
	do
		local m, mx, my = W.MyPosition()
		local wc, wx, wy = W.WorldPos(m, mx, my)
		local oks, s = pcall(W.Faction) -- (never another faction's own town; no faction known: any)
		local side = oks and (s == "H" or s == "A") and s or nil
		local town = wc and (nearTown(wc, wx, wy, side) or nearOlderTown(wc, wx, wy, side)) or nil
		if town then return town.name, town end
	end
	local zone = str(call(GetRealZoneText)) or str(call(GetZoneText))
	if zone then
		p = exact(zone)
		local own = mapID and (ZONE_OF[mapID] or OLD_ZONE[mapID])
		if not p and own then -- (2.9.9) the zone in this client's language, on its own map
			local info = W.Plain(call(C_Map.GetMapInfo, mapID))
			if type(info) == "table" and str(info.name) == zone then p = exact(own) end
		end
		if p then return p.name, p end
		local clean = W.CleanDest(zone)
		if clean ~= "" then return clean, nil end
	end
	if mapID and type(C_Map) == "table" then
		local info = call(C_Map.GetMapInfo, mapID)
		local name = type(W.Plain(info)) == "table" and str(info.name)
		name = name and W.CleanDest(name)
		if name and name ~= "" then return name, nil end
	end
	return "Unknown", nil
end

-- Whether two destination names mean the same place ("UC" and "Undercity").
function W.SamePlace(a, b)
	local na, nb = W.NormPlace(a), W.NormPlace(b)
	if na == "" or nb == "" then return false end
	if na == nb then return true end
	local pa, pb = exact(a), exact(b)
	return pa ~= nil and pa == pb
end

-- Whether the player stands at `dest`. (2.9.9) A summon to a new entrance may land a few steps outside its yards, and an
-- older driver there named the city or zone around it: both are the place.
function W.HereIs(dest)
	local here = W.DestHere()
	if W.SamePlace(here, dest) then return true end
	local p, at = exact(dest), exact(here)
	if p and p.r and W.MyPosition then
		local mapID, x, y = W.MyPosition()
		if W.DoorAt(mapID, x, y, 40) == p then return true end
	end
	return at ~= nil and at.r ~= nil and W.SamePlace((readHere()), dest)
end

-- (2.9.31) The yards between two spots of one map (0..1 each), or nil when the game can't say. 0, 0 is the game's own "not known".
function W.YardsApart(mapID, x, y, x2, y2)
	x, y, x2, y2 = num(x), num(y), num(x2), num(y2)
	if not (x and y and x2 and y2) or (x == 0 and y == 0) or (x2 == 0 and y2 == 0) then return nil end
	local c, wx, wy = W.WorldPos(mapID, x, y)
	local c2, wx2, wy2 = W.WorldPos(mapID, x2, y2)
	if not c or c ~= c2 then return nil end
	return math.sqrt((wx - wx2) ^ 2 + (wy - wy2) ^ 2)
end

-- The yards from the player to a spot on the map the player is on now; nil when not known (another map, an instance, no spot).
function W.YardsTo(mapID, x, y)
	mapID = num(mapID)
	if not (mapID and num(x) and num(y)) then return nil end
	local mine, mx, my = W.MyPosition()
	if mine ~= mapID then return nil end
	return W.YardsApart(mapID, mx, my, x, y)
end

-- Whether that spot is known to be too far away to count as here: more than W.TOWN_YARDS (about what a town measures from its flight
-- master, half a minute on foot, and well past the 100 yards or so at which the game shows a driver that somebody is there).
function W.FarFrom(mapID, x, y)
	local yards = W.YardsTo(mapID, x, y)
	return yards ~= nil and yards > W.TOWN_YARDS
end

-- The zone the player is in ("The Barrens"), for the trip history. Never nil.
function W.ZoneHere()
	local zone = str(call(GetRealZoneText)) or str(call(GetZoneText))
	zone = zone and W.CleanDest(zone)
	if zone and zone ~= "" then return zone end
	return (W.DestHere())
end

---------------------------------------------------------------------------
-- Anti-spam: what a driver's free text may show riders
---------------------------------------------------------------------------

-- The word lists live in Core/Words.lua (W.Words.BLOCKED = W.SPAM_WORDS, ANYWHERE, ALLOWED_PLACES): edit them
-- there. They are read on every check.
local spamCache = {}
local function spamSet(own)
	local blocked = W.Words.BLOCKED
	local allowed = own and type(W.Words.ALLOWED_OWN) == "table" and W.Words.ALLOWED_OWN or nil
	local key = own and true or false
	local c = spamCache[key]
	if c and c.blocked == blocked and c.nb == #blocked and c.allowed == allowed and c.na == (allowed and #allowed or 0) then
		return c.set
	end
	local set = {}
	for _, w in ipairs(blocked) do
		if type(w) == "string" and w ~= "" then set[w:lower()] = true end
	end
	if allowed then
		for _, w in ipairs(allowed) do
			if type(w) == "string" then set[w:lower()] = nil end
		end
	end
	spamCache[key] = { blocked = blocked, nb = #blocked, allowed = allowed, na = allowed and #allowed or 0, set = set }
	return set
end

local function isSpamWord(set, word)
	if word == "" then return false end
	if set[word] then return true end
	return #word > 3 and word:sub(-1) == "s" and set[word:sub(1, -2)] == true
end

-- Why a service name is refused ("word", "digits", "letters", "link"), or nil if it is fine.
-- Whole words only, so "Orgrimmar Express", "Goldshire Cabs" and "Wuber Network" pass;
-- "g o l d" and "go ld" are caught by joining the short pieces.
local function spamReason(text, sentence, own)
	-- Core/Words.lua not loaded (a /reload after an update that added it): refuse, never a weaker check or an error
	local WD = W.Words
	if type(WD) ~= "table" or type(WD.BLOCKED) ~= "table" or type(WD.ANYWHERE) ~= "table" or type(WD.ALLOWED_PLACES) ~= "table" then return "word" end
	local raw = W.Plain(text)
	if raw == nil or raw == "" then return nil end
	local low = tostring(raw):lower()
	for _, w in ipairs(W.Words.ANYWHERE) do
		if low:find(w, 1, true) then return "link" end
	end
	if sentence then
		-- a place nickname (Org) in a driver's own sentence is no spam, unless written as an address (".org")
		for _, w in ipairs(W.Words.ALLOWED_PLACES) do
			if type(w) == "string" and w ~= "" then
				low = low:gsub("(.?)%f[%w]" .. w:lower():gsub("%p", "%%%0") .. "%f[%W]", function(pre)
					if pre == "." then return nil end
					return pre .. " "
				end)
			end
		end
	end
	low = low:gsub("[^%w '%-]", " ")
	if low:find("%d%d%d%d") then return "digits" end
	local set = spamSet(own)
	local singles, run, runCount = 0, "", 0
	local function endRun()
		if runCount >= 2 then
			if isSpamWord(set, run) then return true end
			for w in pairs(set) do
				if #w >= 4 and run:find(w, 1, true) then return true end
			end
		end
		run, runCount = "", 0
		return false
	end
	for token in low:gmatch("[^%s'%-]+") do
		if isSpamWord(set, token) then return "word" end
		if #token == 1 then singles = singles + 1 end
		if #token <= 2 then
			run, runCount = run .. token, runCount + 1
		elseif endRun() then
			return "word"
		end
	end
	if endRun() then return "word" end
	if singles >= 2 then return "letters" end
	local joined = low:gsub("[%s'%-]", "")
	if isSpamWord(set, joined) then return "word" end
	return nil
end

-- Why a whole sentence is refused ("word", "digits", "link"), or nil: W.SpamReason without its
-- "letters" rule, which is made for service names ("g o l d"): a sentence like "3 h 20 min
-- saved" or "a summon to Booty Bay" has short words on purpose. The names a sentence carries
-- (driver, service, place) still go through the word list; "Goldshire" and "Marigold" pass.
function W.SpamReason(text)
	return spamReason(text, false)
end

-- own = true: the driver's OWN advert line or message (W.Words.ALLOWED_OWN words, "WTS", pass there).
function W.SentenceSpam(text, own)
	local why = spamReason(text, true, own == true)
	if why == "letters" then return nil end
	return why
end

-- (2.9.13) What a D says for a driver who set no service name: the plain English letters of the character's name ("Bjrn" of Björn),
-- "Driver" when none are left. Every release sends it so and shows no more than that, so it stays so on the wire (Net.Beacons);
-- who hears it gets the whole name back, which they know from the game (W.CleanService).
function W.PlainName(service)
	if type(service) ~= "string" or not service:find("[\128-\255]") then return service end
	local s = W.CleanDest(service)
	return s ~= "" and s or "Driver"
end

-- The whole UTF-8 letters of a text: half ones, control characters and what is invisible or turns the direction of a line go.
local function wholeLetters(text)
	local out, i = {}, 1
	while i <= #text do
		local a, b, c, d = text:byte(i, i + 3)
		local n = a < 128 and 1 or a >= 194 and a < 224 and 2 or a >= 224 and a < 240 and 3 or a >= 240 and a < 245 and 4 or 0
		local ch = text:sub(i, i + n - 1)
		local code = -1
		if n == 1 then code = a
		elseif n > 1 and #ch == n and ch:find("^.[\128-\191]+$") then
			code = n == 2 and (a - 192) * 64 + b - 128 or n == 3 and (a - 224) * 4096 + (b - 128) * 64 + c - 128
				or (a - 240) * 262144 + (b - 128) * 4096 + (c - 128) * 64 + d - 128
			if n == 3 and code < 0x800 or n == 4 and code < 0x10000 then code = -1 end
		end
		if code >= 32 and not (code >= 0x7F and code < 0xA0) and code ~= 0xAD and code ~= 0x61C and not (code >= 0x2000 and code <= 0x206F)
			and code ~= 0x3164 and not (code >= 0xD800 and code <= 0xF8FF) and not (code >= 0xFE00 and code <= 0xFE0F) and code ~= 0xFEFF then
			out[#out + 1] = ch
		end
		i = i + (code >= 0 and n or 1)
	end
	return table.concat(out)
end

-- A character's own name as the title of their row: whole, in whatever letters it is written (one in plain letters as before)
local function ownName(name)
	name = str(name) or ""
	if name:find("[\128-\255]") then
		local s = wholeLetters(W.CleanName and W.CleanName(name) or W.Clean(name, 60))
		if s:find("[%w\128-\255]") then return s end
	end
	local s = W.CleanDest(name)
	return s ~= "" and s or "Driver"
end

-- A driver's service name as riders may see it: letters, digits, spaces, ' and -, at most
-- 24 characters; a spammy one (W.SpamReason) or an empty one becomes `fallbackName` (the
-- driver's full name, 2.9.13: whole, also when `text` is what W.PlainName leaves of it). Returns the name, and the reason
-- when it was refused.
function W.CleanService(text, fallbackName)
	local raw = W.Clean(W.Plain(text) or "", 96)
	local why = W.SpamReason(raw)
	local s = raw:gsub("[^%w '%-]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	s = W.Clean(s, 24):gsub(" $", "")
	if why or s == "" then return ownName(fallbackName), why end
	if fallbackName then
		local sent = W.PlainName(fallbackName)
		if s == sent or #sent > 24 and s == W.Clean(sent, 24):gsub(" $", "") then return ownName(fallbackName), nil end
	end
	return s, nil
end

-- A driver's destination as riders may see it: a known place (any of its names, compared
-- through W.NormPlace) shows as that place's name; the name of the driver's own map
-- (C_Map.GetMapInfo(mapID).name) shows as itself; anything else shows as the place at the
-- driver's position (W.PlaceAt), or "Unknown". Never free text.
-- Returns the name to show, and whether the text passed (so it may be whispered as is).
function W.ValidDest(dest, mapID, x, y)
	local d = W.CleanDest(dest)
	if d ~= "" then
		local p = exact(d)
		if p then return p.name, true end
	end
	mapID = num(mapID)
	if mapID and mapID > 0 then
		if d ~= "" and type(C_Map) == "table" then
			local info = W.Plain(call(C_Map.GetMapInfo, mapID))
			local name = type(info) == "table" and str(info.name) or nil
			if name then
				local n, nd = W.NormPlace(name), W.NormPlace(d)
				if n ~= "" and (n == nd or n == "the " .. nd or nd == "the " .. n) then
					local clean = W.CleanDest(name)
					if clean ~= "" then return clean, true end
				end
			end
		end
		local p = W.PlaceAt(mapID, x, y, true)
		if p then return p.name, false end
	end
	return "Unknown", false
end

---------------------------------------------------------------------------
-- World positions and the travel time a summon saves
---------------------------------------------------------------------------

local function vecXY(v)
	v = W.Plain(v)
	if v == nil then return nil end
	local x, y = fields(v)
	if x then return x, y end
	if type(v) == "table" or type(v) == "userdata" then
		local ok, a, b = pcall(function() if v.GetXY then return v:GetXY() end return v.x, v.y end)
		if ok then
			a, b = num(a), num(b)
			if a and b then return a, b end
		end
	end
	return nil
end

-- A map point (x, y 0..1 on uiMapID) in world terms: continentID, wx, wy (yards), and the
-- game's position vector (for C_Map.GetMapPosFromWorldPos). nil when the game can't say
-- (instances, unknown maps, secret values). Every call guarded.
function W.WorldPos(mapID, x, y)
	mapID, x, y = num(mapID), num(x), num(y)
	if not (mapID and x and y) or type(C_Map) ~= "table" or type(C_Map.GetWorldPosFromMapPos) ~= "function" then
		return nil
	end
	local vec
	if type(CreateVector2D) == "function" then
		local ok, v = pcall(CreateVector2D, x, y)
		if ok then vec = v end
	end
	if vec == nil then return nil end
	local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, vec)
	if not ok then return nil end
	cont, pos = num(cont), W.Plain(pos)
	if not cont or pos == nil then return nil end
	local wx, wy = vecXY(pos)
	if not wx then return nil end
	return cont, wx, wy, pos
end

-- A place's world position (worked out once, when first asked): continentID, wx, wy.
function W.PlaceWorld(p)
	if type(p) ~= "table" then return nil end
	local c = p.world
	if not c and type(p.taxi) == "table" then
		-- (2.7.0) a flight master's town: its flight master's position (W.TAXI)
		local cont, wx, wy = nodeWorld(p.taxi[1])
		if cont then
			c = { cont, wx, wy }
			p.world = c
		end
	end
	if not c then
		local cont, wx, wy = W.WorldPos(p.mapID, p.x, p.y)
		if not cont then return nil end
		c = { cont, wx, wy }
		p.world = c
	end
	return c[1], c[2], c[3]
end

-- The flying model (SPEC2, "Travel time saved"):
--   flight time = straight distance (yards) x 1.35 / W.FLY.SPEED yards a second (30; Core.Flights, read at call time)
--   same continent:  60 s to reach a flight master + the flight
--   other continent: 60 s + flight to the port + 4 min boat or zeppelin + flight from the
--                    far port; the quickest crossing open to the rider's faction:
--                    Horde    Orgrimmar - Undercity, Orgrimmar - Grom'gol (zeppelins), Ratchet - Booty Bay (boat)
--                    Alliance Theramore - Menethil Harbor, Auberdine - Menethil Harbor, Ratchet - Booty Bay (boats)
--                    a crossing the game can't place: a flat 10 min in all
--   nil under about 400 yards or 2 minutes, and when a position can't be read; at most 40 min.
-- Dock and zeppelin tower spots (a = c[1], b = c[2]; mapID, x, y 0..1, r yards): from Polestar's
-- Nav/TravelData.lua (GPL-3.0, pfQuest/CMaNGOS NPC spawns). UNVERIFIED in-game until a player confirms.
local CROSSINGS = {
	{ "Orgrimmar", "Undercity", "by zeppelin", H = true, a = { mapID = 1411, x = 0.5082, y = 0.1354, r = 60 }, b = { mapID = 1420, x = 0.6074, y = 0.5887, r = 60 } },
	{ "Orgrimmar", "Grom'gol", "by zeppelin", H = true, a = { mapID = 1411, x = 0.5069, y = 0.1289, r = 60 }, b = { mapID = 1434, x = 0.3143, y = 0.2991, r = 60 } },
	{ "Ratchet", "Booty Bay", "by boat", H = true, a = { mapID = 1413, x = 0.6380, y = 0.3875, r = 60 }, b = { mapID = 1434, x = 0.2567, y = 0.7308, r = 60 } },
	{ "Theramore", "Menethil Harbor", "by boat", A = true, a = { mapID = 1445, x = 0.7173, y = 0.5666, r = 60 }, b = { mapID = 1437, x = 0.0474, y = 0.6376, r = 60 } },
	{ "Auberdine", "Menethil Harbor", "by boat", A = true, a = { mapID = 1439, x = 0.3234, y = 0.4413, r = 60 }, b = { mapID = 1437, x = 0.0449, y = 0.5666, r = 60 } },
	{ "Ratchet", "Booty Bay", "by boat", A = true, a = { mapID = 1413, x = 0.6380, y = 0.3875, r = 60 }, b = { mapID = 1434, x = 0.2567, y = 0.7308, r = 60 } },
	-- (2.7.6) the three the flight table's boats (W.TAXI.boats) and the dock card lacked. Both ends are on one continent, so
	-- W.TravelSaved never goes by them. The Forgotten Coast is no place of W.PLACES: no driver can be there, so only its dock,
	-- where the boat to Feathermoon Stronghold leaves, can show a card.
	{ "Undercity", "Grom'gol", "by zeppelin", H = true, a = { mapID = 1420, x = 0.6178, y = 0.5918, r = 60 }, b = { mapID = 1434, x = 0.3154, y = 0.2936, r = 60 } },
	{ "Auberdine", "Rut'theran Village", "by boat", A = true, a = { mapID = 1439, x = 0.3331, y = 0.3982, r = 60 }, b = { mapID = 1438, x = 0.5479, y = 0.9717, r = 60 } },
	{ "Feathermoon Stronghold", "The Forgotten Coast", "by boat", A = true, a = { mapID = 1444, x = 0.3101, y = 0.3951, r = 60 }, b = { mapID = 1444, x = 0.4313, y = 0.4276, r = 60 } },
}
W.CROSSINGS = CROSSINGS
-- How long a summon takes once the driver is ready: the ritual cast (about 5 s), the summoning channel
-- (about 10 s) and the rider's accept click, with the group invite, plus a few seconds' reaction.
-- (Recorded rides with a ready driver: cast to arrival 18 s at the quickest, request to arrival 37 s with
-- one person working every window.) A busy driver's wait is its own.
W.SUMMON_SECS = 30
local ROUTE_FACTOR, TO_FLIGHT_MASTER, CROSSING = 1.35, 60, 240

local function flight(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	-- Core.Flights loads after this file, so the speed is read when called
	local speed = type(W.FLY) == "table" and tonumber(W.FLY.SPEED) or 30
	if speed <= 0 then speed = 30 end
	return math.sqrt(dx * dx + dy * dy) * ROUTE_FACTOR / speed
end

-- Seconds of flying a summon to `dest` (a place name) saves from where the player stands,
-- and how they would have gone: "same continent", "by boat" or "by zeppelin", or "est" (the
-- route time worked out from the game's flight splines, Core.FlightTimes); third: true when the flight
-- itself was measured (W.FlightTime "own" or "shared"). nil when it can't be known or isn't
-- worth saying. Every number but a measured one is a guess: callers say "about".
-- The spline estimate is used once the player's own flights calibrated it (3 flights,
-- W.db.flyCal); until then the straight-line model below, as in 2.2.
local function calibrated()
	local c = type(W.db) == "table" and W.db.flyCal or nil
	return type(c) == "table" and (num(c.n) or 0) >= 3 and num(c.ratio) ~= nil
end

function W.TravelSaved(dest)
	local place = exact(dest) or W.FindPlace(dest)
	if not place or W.InInstance() then return nil end
	-- a flight measured from here (by this account, or shared by another Wuber user) beats the
	-- speed model; the third value says so
	local measured, src = nil, nil
	if W.FlightTime then measured, src = W.FlightTime(nil, dest) end
	if measured and (src ~= "est" or calibrated()) then
		local s = TO_FLIGHT_MASTER + measured
		if s < 120 then return nil end
		if src == "est" then return math.floor(math.min(s, 2400) + 0.5), "est" end
		return math.floor(math.min(s, 2400) + 0.5), "same continent", true
	end
	local mapID, x, y = W.MyPosition()
	local rc, rx, ry = W.WorldPos(mapID, x, y)
	if not rc then return nil end
	local dc, dx, dy = W.PlaceWorld(place)
	if not dc or rc == 2991 or dc == 2991 then return nil end -- (2.9.9: no flight table and no known crossing for Zephras Isle)
	local seconds, how
	if rc == dc then
		local ddx, ddy = rx - dx, ry - dy
		if math.sqrt(ddx * ddx + ddy * ddy) < 400 then return nil end
		seconds, how = TO_FLIGHT_MASTER + flight(rx, ry, dx, dy), "same continent"
	else
		local faction = W.Faction and W.Faction() or ""
		for _, c in ipairs(CROSSINGS) do
			if faction == "" or c[faction] then
				local pa, pb = exact(c[1]), exact(c[2])
				local ac, ax, ay = W.PlaceWorld(pa)
				local bc, bx, by = W.PlaceWorld(pb)
				if ac and bc and ac ~= bc then
					if bc == rc and ac == dc then -- the other way round
						ac, ax, ay, bc, bx, by = bc, bx, by, ac, ax, ay
					end
					if ac == rc and bc == dc then
						local t = TO_FLIGHT_MASTER + flight(rx, ry, ax, ay) + CROSSING + flight(bx, by, dx, dy)
						if not seconds or t < seconds then seconds, how = t, c[3] end
					end
				end
			end
		end
		if not seconds then seconds, how = 600, "by boat" end
	end
	if seconds < 120 then return nil end
	return math.floor(math.min(seconds, 2400) + 0.5), how
end

-- Seconds of the player's time in copper, at "My time is worth" (W.db.timeValue, copper an
-- hour; 10g/h by default). Rounded to whole silver from 1g up.
function W.TimeValue(seconds)
	seconds = num(seconds)
	if not seconds or seconds <= 0 then return 0 end
	local rate = num(W.db and W.db.timeValue) or 100000
	local v = seconds * rate / 3600
	if v >= 10000 then return math.floor(v / 100 + 0.5) * 100 end
	return math.floor(v + 0.5)
end

-- "Time is gold" (2.7.0): how this character gets to `dest` on their own, from the flight paths they really
-- have (Core.FlightKnown). nil: nothing can be said, show the lines as they were (W.TIMEGOLD_ON or the flight
-- map off, another continent, in an instance, a place too near, or a number missing). Else one of
--   { state = "unchecked" }  this continent's flight map was never read
--   { state = "known", next = nil }  the character has the destination's flight path: flying there is right
--   { state = "walk", from = place, flight = secs, ride = secs, total = secs, about = bool, next = secs|nil,
--     nextFrom = place } fly to the nearest path they have, then ride. total is a floor in whole minutes: the
--     ride is a straight line at the fastest mount speed, a flight that was not timed counts 4/5, and the ride
--     to the first flight master is left out.
local OWN_MARGIN = 0.8 -- an estimated flight counts this much in "at least"

local function nearestKnown(nodes, side, cont, x, y)
	local best, id
	for k, n in pairs(nodes) do
		if n[2] == cont and type(n[5]) == "string" and n[5]:find(side, 1, true) and W.FlightKnown.Is(k) then
			local dx, dy = x - n[3], y - n[4]
			local d = math.sqrt(dx * dx + dy * dy)
			if not best or d < best or (d == best and k < id) then best, id = d, k end
		end
	end
	return id, best
end

-- The destination's own flight points this side can use, else the one nearest to it.
local function goals(data, side, place, cont, x, y)
	local function mine(n) return type(n) == "table" and type(n[5]) == "string" and n[5]:find(side, 1, true) ~= nil end
	local out = {}
	for _, id in ipairs(data.at[W.NormPlace(place.name)] or {}) do
		if mine(data.nodes[id]) then out[#out + 1] = id end
	end
	if out[1] then return out, true end
	local best, pick
	for id, n in pairs(data.nodes) do
		if mine(n) and n[2] == cont then
			local dx, dy = x - n[3], y - n[4]
			local d = dx * dx + dy * dy
			if not best or d < best or (d == best and id < pick) then best, pick = d, id end
		end
	end
	return { pick }, false
end

function W.OwnWay(dest)
	local FK, EX = W.FlightKnown, W.Explore
	if not (W.TIMEGOLD_ON and W.FLIGHTMAP_ON and FK and EX and W.FLY and W.FLY.TaxiData) then return nil end
	local place = exact(dest) or W.FindPlace(dest)
	local side = W.Faction and W.Faction() or nil
	if not place or (side ~= "H" and side ~= "A") or W.InInstance() then return nil end
	local mapID, mx, my = W.MyPosition()
	local rc, rx, ry = W.WorldPos(mapID, mx, my)
	local dc, dx, dy = W.PlaceWorld(place)
	if not (rc and dc and rc == dc) then return nil end
	local direct = math.sqrt((rx - dx) ^ 2 + (ry - dy) ^ 2)
	if direct < 400 then return nil end
	local c = FK.Gaps().perContinent[dc]
	if not c then return nil end
	if not c.checked then return { state = "unchecked" } end
	local data = W.FLY.TaxiData()
	local ids, own = goals(data, side, place, dc, dx, dy)
	for _, id in ipairs(ids) do
		if FK.Is(id) then return { state = "known" } end
	end
	local to, toDirect = nearestKnown(data.nodes, side, dc, dx, dy)
	local dep = nearestKnown(data.nodes, side, dc, rx, ry)
	-- (riding straight from here as short or shorter, or no flight to take: nothing to say about flying)
	if not to or not dep or dep == to or direct <= toDirect then return nil end
	local from, start = EX.PlaceOf(to), EX.PlaceOf(dep)
	if not (from and start) or not W.FlightTime then return nil end
	local flight, src = W.FlightTime(start, from)
	flight = num(flight)
	if not flight then return nil end
	local ride = toDirect / EX.RIDE_SPEED
	if ride < 60 then return nil end
	local about = src ~= "own" and src ~= "shared"
	local out = {
		state = "walk", from = from, flight = flight, ride = math.floor(ride / 60) * 60, about = about,
		total = math.floor(((about and OWN_MARGIN or 1) * flight + ride) / 60) * 60,
	}
	if own then
		local direct2 = num((W.FlightTime(start, place.name)))
		if direct2 then out.next, out.nextFrom = direct2, start end
	end
	return out
end

-- exports (REFACTOR-MAP section 2)
Mod.call, Mod.exact = call, exact
