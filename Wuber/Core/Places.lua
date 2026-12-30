-- Module: Core.Places
-- Purpose: the place table (W.PLACES), place names and search, positions, anti-spam for driver text, world
--   positions and travel time saved.
-- API: W.PLACES, W.CleanDest, W.NormPlace, W.ExactPlace, W.FindPlace, W.SearchPlaces, W.PlaceAt,
--   W.MyPosition, W.DestHere, W.SamePlace, W.ZoneHere, W.SPAM_WORDS, W.SpamReason, W.SentenceSpam,
--   W.CleanService, W.PlainName, W.ServiceWire, W.SameLook, W.HasLook, W.PlaceLabel,
--   W.PlaceFromWords, W.PlaceForMe, W.InZone, W.GoesTo, W.EditDistance, W.TyposAllowed,
--   W.ValidDest, W.WorldPos, W.PlaceWorld, W.CROSSINGS, W.SUMMON_SECS, W.TravelSaved, W.TimeValue,
--   W.PLACES_WIRE_MAX, W.PlaceSide, W.PlaceUsable, W.PlaceWire, W.PlaceWireText, W.PlaceMatch, W.PlaceFromWire, W.PlaceFromBeacon, W.TownNear,
--   W.FlightMasterPlace, W.OwnWay, W.DoorAt, W.HereIs, W.YardsApart, W.YardsTo, W.FarFrom, W.PlaceNamed, W.PlaceOfMap, W.PlaceBefore, W.ZoneSaid, W.INSTANCE_PLACE,
--   W.NICKS, W.PlaceWords (3.0.0: a text's words, lower case, the letters of every language kept); Mod.nickList (Drive.Places)
-- Internals: call, exact, english, latin, otherWords, bare, bareWhole, among, ownNames, gameName, TOWN_LANGS, instanceHere, zoneAt, typedWhole, WINGS, MAP_PLACE, AREAS, LATIN, ZONE_WORDS, SIDE_OF, F, N,
--   DOORS, SECOND, secondDoor, TOWN_YARDS, nodeWorld, nearTown, nearOlderTown, zoneWords, doorHere, readHere
-- Uses: Core.Words (W.Words, the blocked-word lists)
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/core/places_test.lua, tests/core/place_words_test.lua, tests/localisation/place_*_test.lua (every place in every language)
-- From: Places.lua 1-547 (Wuber 2.2.1)
--
-- Places: the summon spots riders ask for. Each has the map it sits on (uiMapID) and where
-- on that map (x, y from 0 to 1), so a pin can be placed, plus the names riders type.
--
--   W.PLACES               the list (see the fields below)
--   W.PlaceLabel(name)     the text to SHOW for a place (a name or a W.PLACES entry): the client's own map name for a
--                          city or zone when Wuber shows a language, on a Spanish client the game's name of a town or dungeon too,
--                          else the English name given. Display only.
--   W.NormPlace(text)      "Light's Hope" -> "lights hope"
--   W.FindPlace(text)      a place from what a rider typed ("uc", "org", "booty"), or nil
--   W.SearchPlaces(text)   every place that starts with / contains what was typed
--   W.PlaceFromWords(line)  the place a typed line means on this side ("take me to booty bay", a typo), or nil
--                          and the places that fit equally
--   W.PlaceAt(mapID, x, y, old) the place at a map position, or nil (old: only the places with a map pin)
--   W.DestHere()           where the player stands: its name, and the place if it is one
--   W.ValidDest(dest, mapID, x, y)  a driver's dest as riders may see it (anti-spam)
--   W.PlaceNamed(text)     the one known place a longer text names, in any language ("Stratholme - Main Gate"), or nil
--   W.PlaceOfMap(mapID, x, y)  the name of the city or zone a map is or lies in, or nil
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

-- One entry per place:
--   name   how the place is written
--   mapID  the uiMapID of the map it sits on
--   x, y   where on that map (0..1)
--   kind   "city" (the whole map is the city), "town", "dungeon" or "zone"
--   zone   the zone it is in (towns and dungeons)
--   names  other names riders type (lower case, no apostrophes)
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
	-- (3.0.0) its main gate: the old pin (0.310, 0.150) was 230 yards off (three sources and drivers there). The service gate: SECOND
	P("dungeon", "Stratholme", 1423, 0.266, 0.105, "Eastern Plaguelands", { "strat", "strath" }),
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
	-- (3.0.0: with its map, 2482 in this client's UiMap table and in drivers' own messages, so it has its name in every language)
	P("zone", "Mount Hyjal", 2482, 0.5, 0.5, nil, { "hyjal", "mt hyjal" }),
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
N("dungeon", "Blackmaw Hold", 1447, 0.386, 0.332, "Azshara", { "blackmaw" }, 200) -- (its cave's mouth; the door inside is 375 yards on)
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
for _, z in ipairs({ { "Alterac Mountains", 1416, "alterac" }, { "Loch Modan", 1432 }, { "Duskwood", 1431 }, { "Westfall", 1436 },
	{ "Redridge Mountains", 1433, "redridge" }, { "Wetlands", 1437 }, { "Deadwind Pass", 1430, "deadwind" },
	{ "The Riverglades", 2548 }, { "Shen'dralas", 2652, "shen dralas" }, { "Durotar", 1411 }, { "Mulgore", 1412 },
	{ "Dun Morogh", 1426 }, { "Elwynn Forest", 1429, "elwynn" }, { "Teldrassil", 1438 }, { "Darkshore", 1439 },
	{ "Zephras Isle", 2521, "zephras" } }) do
	N("zone", z[1], z[2], 0.5, 0.5, nil, { z[3] })
end
-- (3.0.0) The two raids of December. Mount Hyjal's map is in two sources; the raids' ways in are in one (OpenMap's table), and a second
-- one names the same zones. The Barrow Deeps have a door in each of two zones, so each is a place of its own (an older copy is told that
-- zone): who asks for the raid is served at both (main: W.GoesTo, W.InZone). A third way is inside Blackmaw Hold.
N("dungeon", "The Barrow Deeps", 2482, 0.689, 0.625, "Mount Hyjal", { "barrow deeps" }, 200)
N("dungeon", "Barrow Deeps: Winterspring", 1452, 0.498, 0.472, "Winterspring", {}, 200).main = "The Barrow Deeps"
N("dungeon", "Hyjal Summit", 2482, 0.898, 0.327, "Mount Hyjal", {}, 200)
for i = #W.PLACES - 2, #W.PLACES do W.PLACES[i].since = "3.0.0" end

-- The entrances by the map a player there is on: DOORS[uiMapID] = { { place, x, y, yards across the map }, ... } (a zone map
-- is two thirds as high as it is wide). Two entrances are read on a second map too: Dalaran's on Silverpine Forest's, the
-- Ruins of Lordaeron on the Undercity's. (3.0.0) Two more have a second spot: Blackmaw Hold's door deep in its cave, and the Stockade's
-- as another source has it.
local DOORS = {}
do
	local WIDE = { [1416] = 2800, [1421] = 4200, [1445] = 5250, [1447] = 5071, [1437] = 4135, [2548] = 4850, [1420] = 4519, [1458] = 959,
		[1434] = 6381, [1455] = 791, [1449] = 3700, [1454] = 1403, [1453] = 1738, [1436] = 3500, [2521] = 5562, [2482] = 3473, [1452] = 7100 }
	local function door(p, map, x, y)
		DOORS[map] = DOORS[map] or {}
		table.insert(DOORS[map], { p, x, y, WIDE[map] })
	end
	for _, p in ipairs(W.PLACES) do
		if p.r then door(p, p.mapID, p.x, p.y) end
		if p.name == "City of Dalaran" then door(p, 1421, 0.694, 0.457) end
		if p.name == "Blackmaw Hold" then door(p, 1447, 0.350, 0.235) end
		if p.name == "Stormwind Stockade" then door(p, 1453, 0.524, 0.700) end
		if p.under then door(p, p.under, 0.725, 0.115) end
	end
end

-- (3.0.0) Ways into a dungeon far from its pin above: { place, x, y, yards across the map, yards around it }. Two sources or more
-- each: the installed dungeon guides, Questie's data, the game's own door objects, and where drivers have stood. A driver that near
-- to one is at that dungeon (W.PlaceAt). They are no pins: the maps show the place at its own.
local SECOND = {
	-- the service gate. Older guides write it 47.9 / 23.8: that is this same door on the smaller map of the older game
	[1423] = { { "Stratholme", 0.416, 0.165, 4302, 250 } },
	[1444] = { { "Dire Maul", 0.648, 0.301, 6950, 250 }, { "Dire Maul", 0.603, 0.301, 6950, 250 }, { "Dire Maul", 0.626, 0.249, 6950, 250 } }, -- east, west, north
	[1418] = { { "Uldaman", 0.665, 0.440, 2487, 150 }, { "Uldaman", 0.352, 0.110, 2487, 150 } }, -- the back door (two sources 65 yards apart), and west of the front
	-- the south way in, and the doors inside the mountain; the game puts those on Searing Gorge's map as well (Blackchar Cave is next to one)
	[1428] = { { "Blackrock Mountain", 0.294, 0.383, 2929, 250 }, { "Blackrock Mountain", 0.284, 0.173, 2929, 150 }, { "Blackrock Mountain", 0.223, 0.076, 2929, 150 } },
	[1427] = { { "Blackrock Mountain", 0.348, 0.853, 2231, 160 }, { "Blackrock Mountain", 0.321, 0.947, 2231, 160 }, { "Blackrock Mountain", 0.268, 0.726, 2231, 80 },
		{ "Blackrock Mountain", 0.408, 0.956, 2231, 160 } },
}
local function secondDoor(mapID, x, y)
	local doors = mapID and SECOND[mapID]
	if not (doors and num(x) and num(y)) then return nil end
	for i = 1, #doors do
		local d = doors[i]
		local dx, dy = (x - d[2]) * d[4], (y - d[3]) * d[4] * 2 / 3
		if dx * dx + dy * dy <= d[5] * d[5] then return d[1] end
	end
	return nil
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

-- (3.0.0) What else players call the places, from the word lists of the group finder addons: words that are a place only as a whole, never
-- a typo of one, and by their first letters only where no older name begins so (the names in W.PLACES are read all these ways).
-- W.NICKS[word] = { word, place, nick = how }; Mod.nickList: the same in order, for "Where to?", which takes them all. How a chat line
-- (Drive.Places) reads one:
--   any    wherever it stands
--   near   other words too: only after "to", or next to the word summon in a line that names no other place
--   to     everyday words: only after "to"
--   ask    a second place for a word that has one: "Where to?" lists the drivers to both, a chat line is never sure
--   box    never in chat
W.NICKS, Mod.nickList = {}, {}
for _, l in ipairs({ { "any", [[
lorda=Ruins of Lordaeron;thanes=The Hall of Thanes;wailing,hdw=Wailing Caverns;van cleef,vancleef,todesminen,mortemines=The Deadmines;
bsf,schattenfang,ombrecroc=Shadowfang Keep;bft,tsg,brassenoire=Blackfathom Deeps;rfa,ragefeu=Ragefire Chasm;
excavation=Excavation Site: Wetlands;kraul=Razorfen Kraul;monastery,smgy,smlib,smarm,smcath,smc,sma,smg,sml=Scarlet Monastery;tdc,drowned city=The Drowned City;
krol=Krol'dok Stronghold;farrak,zulfa=Zul'Farrak;princess run=Maraudon;sunken,atal=Sunken Temple;
brs,jed,molten,arena run,brt=Blackrock Mountain;dmt=Dire Maul;bmh=Blackmaw Hold;shapers=The Shaper's Terrace;
service entrance,service gate,baron run=Stratholme;sholo=Scholomance;gurub=Zul'Gurub;naxx,naxxramas,nax=Eastern Plaguelands;
razor hill,razorhill,senjin village,senjin=Durotar;bloodhoof village,bloodhoof=Mulgore;kharanos=Dun Morogh;goldshire=Elwynn Forest;
dolanaar=Teldrassil;dark portal,the dark portal=Blasted Lands;deso=Desolace;sili=Silithus;tana=Tanaris;tiris=Tirisfal Glades;
darna=Darnassus;wspring=Winterspring;1kn=Thousand Needles]] }, { "near", [[
rol=Ruins of Lordaeron;mines=The Deadmines;es=Excavation Site: Wetlands;dal=City of Dalaran;gno=Gnomeregan;kral=Razorfen Kraul;
downs=Razorfen Downs;cath,cathedral,library,lib,armory,armoury,herod,kloster=Scarlet Monastery;verlies=Stormwind Stockade;
drowned,dc=The Drowned City;ks=Krol'dok Stronghold;ap=Alcaz Prison;temple,tempel=Sunken Temple;rend,emperor,emp=Blackrock Mountain;
tribute,tribut=Dire Maul;ud,baron=Stratholme;barrow,bd=The Barrow Deeps;hs=Hyjal Summit;mg=Nighthaven;lh=Light's Hope Chapel;
hb=Hillsbrad Foothills;brill=Tirisfal Glades]] }, { "to", [[
hot=The Hall of Thanes;live,undead=Stratholme;terrace=The Shaper's Terrace]] }, { "ask", [[
dm=The Deadmines]] }, { "box", [[
sunken city=Sunken Temple;sunken city=The Drowned City;main gate,living=Stratholme;gnome=Gnomeregan;gy,graveyard,arm=Scarlet Monastery;
fathom=Blackfathom Deeps;jail=Blackrock Mountain]] } }) do
	for words, name in l[2]:gmatch("([^=;\n]+)=([^;\n]+)") do
		for word in words:gmatch("[^,]+") do
			local e = { word, byName[W.NormPlace(name)], nick = l[1] }
			W.NICKS[word], Mod.nickList[#Mod.nickList + 1] = W.NICKS[word] or e, e
		end
	end
end

-- The text to SHOW for a place. Given a place name (or a W.PLACES entry): for a city or zone with a map, on a client whose
-- language Wuber shows, the client's own map name; for a town or dungeon on a Spanish client, the game's own name of it (gameName);
-- otherwise exactly what was given (nil stays nil). The English name
-- stays the identity everywhere it is sent, saved, compared or looked up: use this only at a draw call.
local shownByName = {}
for _, p in ipairs(W.PLACES) do
	if (p.kind == "city" or p.kind == "zone") and p.mapID and not shownByName[p.name] then shownByName[p.name] = p end
end
-- (language rounds) a zone a translated client still names in English (the German WoW Forever client gives back
-- "Winterspring" for Winterquell): Wuber's own word for it, when the language file has one. Only used when the
-- client's name is the English one unchanged, so a client that names it itself always wins.
local ZONE_WORDS = W.LWords(function() return { Winterspring = W.LC("zone", "Winterspring") } end)
-- The languages whose towns and dungeons are shown by the game's own name too (gameName): the ones whose screens were read with them.
-- Another one is its code here; the names come from the game.
local TOWN_LANGS = { esES = true, esMX = true }
local gameName -- (below)
function W.PlaceLabel(place)
	local given = place
	if type(place) == "table" then given = place.name end
	if type(given) ~= "string" then return place end
	local loc = W.Locale
	if not (loc and loc.Active and loc.Active()) then return given end
	local p = shownByName[given]
	if not p then return loc.Code and TOWN_LANGS[loc.Code()] and gameName(given) or given end
	if not (C_Map and C_Map.GetMapInfo) then return given end
	local okc, info = pcall(C_Map.GetMapInfo, p.mapID)
	if okc and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
		if info.name == given and ZONE_WORDS[given] and ZONE_WORDS[given] ~= given then return ZONE_WORDS[given] end
		return info.name
	end
	return given
end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if not ok then return nil end
	return a, b, c
end

-- (3.0.0) Every client names the places in its own language, and a driver's text may come from any of them. The English name in
-- W.PLACES stays the one identity; a name in another language is told here, by four things:
--   W.INSTANCE_PLACE  the inside of a dungeon: its number, too.
--   MAP_PLACE   the map: [uiMapID] = the city or zone that map is. The same number in every language.
--   AREAS       the game's own area numbers of a place (AreaTable: C_Map.GetAreaInfo gives the name this client uses, as its zone and
--               subzone texts do). Only a client in another language asks, once (ownNames). Only areas whose English name is one of
--               that place's names above (Blackmaw Hold's, 1216, was "Timbermaw Hold" in the older game: left out).
--   LATIN       what the drivers of other languages send: the game's German, French, Spanish and Portuguese names of the cities, zones,
--               dungeons and towns, both spellings where a language has two, as they arrive here: W.NormPlace(W.CleanDest(name)), without
--               the article; and four of the later game that players type (Ratschet, Cabestan, Beutebucht, Wegekreuz). (Russian,
--               Korean and Chinese names have no letter that travels.) tests/localisation/place_grid_test.lua holds them against
--               tests/lib/locales.
local MAP_PLACE = {}
for _, p in ipairs(W.PLACES) do
	if (p.kind == "city" or p.kind == "zone") and p.mapID then MAP_PLACE[p.mapID] = p end
end
MAP_PLACE[1450] = byName["nighthaven"] -- (Moonglade: one of its names, as in English)
MAP_PLACE[2665] = byName["zephras isle"] -- (the island has two maps)

local AREAS = [[
Undercity 1497;Orgrimmar 1637;Thunder Bluff 1638;Stormwind 1519;Ironforge 1537;Darnassus 1657;Ratchet 392;Crossroads 380;
Gadgetzan 976;Everlook 2255;Cenarion Hold 3425;Camp Mojache 1099;Feathermoon Stronghold 1116;Brackenwall Village 496;Theramore 513;
Splintertree Post 431;Sun Rock Retreat 460;Shadowprey Village 2408;Freewind Post 484;Marshal's Refuge 541;Nighthaven 2361 493;
Valormok 1237;Auberdine 442;Booty Bay 35;Grom'gol 117;Tarren Mill 272;Southshore 271;Light's Hope Chapel 2268;Kargath 340;Stonard 75;
Hammerfall 321;Revantusk Village 3317;Thorium Point 1446;Menethil Harbor 150;Blackrock Mountain 25 254 1445 1584 1583 2717 2677;
Zul'Farrak 978 1176;Dire Maul 2557 2577;Maraudon 2100;Scarlet Monastery 796;Razorfen Kraul 491 1717;Razorfen Downs 722 1316;
Wailing Caverns 718;Stratholme 2017 2279 5916 5917;Scholomance 2057;Uldaman 1337 1517;Sunken Temple 1477 1417;Shadowfang Keep 209 236;
Gnomeregan 721 133;Blackfathom Deeps 719 2797;Zul'Gurub 1977;Onyxia's Lair 2159;Ahn'Qiraj 3428 3429 3454;The Barrens 17;Tanaris 440;
Winterspring 618;Silithus 1377;Feralas 357;Desolace 405;Dustwallow Marsh 15;Thousand Needles 400;Stonetalon Mountains 406;Ashenvale 331;
Un'Goro Crater 490;Felwood 361;Azshara 16;Stranglethorn Vale 33;Hillsbrad Foothills 267;Eastern Plaguelands 139;Western Plaguelands 28;
Burning Steppes 46;Searing Gorge 51;Badlands 3;Swamp of Sorrows 8;Blasted Lands 4;Arathi Highlands 45;The Hinterlands 47;
Tirisfal Glades 85;Silverpine Forest 130;Mount Hyjal 616;Sentinel Hill 108;Lakeshire 69;Thelsamar 144;The Sepulcher 228;Darkshire 42;
Refuge Pointe 320;Aerie Peak 348;Nethergarde Keep 1438;Chillwind Camp 3197;Flame Crest 251;Morgan's Vigil 2418;Rog'mar 16743;
Powderfuse Port 16727;Farholde Keep 16724;Rut'theran Village 702;Astranaar 415;Thalanaar 489;Stonetalon Peak 467;Nijel's Point 608;
Bloodvenom Post 1997;Zoram'gar Outpost 2897;Talrendis Point 3137;Talonbranch Glade 1998;Camp Taurajo 378;Summit of Eternity 16849;
Tainted Foothills 16853;City of Dalaran 16544;Alcaz Prison 2079;Excavation Site: Wetlands 16732;
Ruins of Lordaeron 16611 153;The Hall of Thanes 16919;Ragefire Chasm 2437;Stormwind Stockade 717;The Deadmines 1581;Valanaar 16638;
Alterac Mountains 36;Loch Modan 38;Duskwood 10;Westfall 40;Redridge Mountains 44;Wetlands 11;Deadwind Pass 41;The Riverglades 16591;
Shen'dralas 16651;Durotar 14;Mulgore 215;Dun Morogh 1;Elwynn Forest 12;Teldrassil 141;Darkshore 148;Zephras Isle 16593]]

-- The game's own number of each dungeon's inside (its map id), the same in every language: where a player is in one, no text is
-- needed (instanceHere), and the game names it by that number (GetRealZoneText(id)): the maps' dungeon card and ownNames ask so.
W.INSTANCE_PLACE = {
	[33] = "Shadowfang Keep", [43] = "Wailing Caverns", [47] = "Razorfen Kraul", [48] = "Blackfathom Deeps",
	[70] = "Uldaman", [90] = "Gnomeregan", [109] = "Sunken Temple", [129] = "Razorfen Downs",
	[189] = "Scarlet Monastery", [209] = "Zul'Farrak", [229] = "Blackrock Mountain", [230] = "Blackrock Mountain",
	[249] = "Onyxia's Lair", [289] = "Scholomance", [309] = "Zul'Gurub", [329] = "Stratholme", [349] = "Maraudon",
	[409] = "Blackrock Mountain", [429] = "Dire Maul", [469] = "Blackrock Mountain", [509] = "Ahn'Qiraj", [531] = "Ahn'Qiraj",
	-- (2.9.9)
	[34] = "Stormwind Stockade", [36] = "The Deadmines", [389] = "Ragefire Chasm", [2959] = "City of Dalaran",
	[2970] = "The Drowned City", [2974] = "Blackmaw Hold", [2994] = "Alcaz Prison", [2998] = "Excavation Site: Wetlands",
	[2999] = "Ruins of Lordaeron", [3001] = "The Shaper's Terrace", [3039] = "Krol'dok Stronghold", [3065] = "The Hall of Thanes",
	[2981] = "Hyjal Summit", [3052] = "The Barrow Deeps", -- (3.0.0)
}
local function instanceId()
	if type(GetInstanceInfo) ~= "function" then return nil end
	local good, _, _, _, _, _, _, _, id = pcall(GetInstanceInfo)
	return good and num(id) or nil
end
local function instanceHere()
	local id = instanceId()
	local name = id and W.INSTANCE_PLACE[id]
	return name and byName[W.NormPlace(name)] or nil
end

local LATIN = [[
|entraas|cidade baixa|unterstadt|fossoyeuse|=Undercity
|cima del trueno|penhasco do trovo|donnerfels|pitons du tonnerre|=Thunder Bluff
|cit de stormwind|ciudad de ventormenta|ventobravo|sturmwind|hurlevent|=Stormwind
|forjaz|altaforja|eisenschmiede|forgefer|=Ironforge
|reflet de lune|claro de la luna|clareira da lua|mondlichtung|=Nighthaven
|mont blackrock|montaa roca negra|montanha rocha negra|schwarzfels|mont rochenoire|blackrocktiefen|profondeurs de blackrock|=Blackrock Mountain
|profundidades de roca negra|abismo rocha negra|schwarzfelstiefen|profondeurs de rochenoire|blackrockspitze|pic blackrock|cumbre de roca negra|=Blackrock Mountain
|pico da rocha negra|schwarzfelsspitze|pic rochenoire|untere blackrockspitze|bas du pic blackrock|cumbre de roca negra inferior|=Blackrock Mountain
|pico da rocha negra inferior|untere schwarzfelsspitze|bas du pic rochenoire|obere blackrockspitze|sommet du pic blackrock|=Blackrock Mountain
|cumbre de roca negra superior|pico da rocha negra superior|obere schwarzfelsspitze|sommet du pic rochenoire|geschmolzener kern|cur du magma|=Blackrock Mountain
|ncleo de magma|ncleo derretido|pechschwingenhort|repaire de laile noire|guarida alanegra|guarida de alanegra|covil asa negra|=Blackrock Mountain
|dsterbruch|hache tripes|masacre|gldio cruel|=Dire Maul
|scharlachrote kloster|monastre carlate|monasterio escarlata|monastrio escarlate|scharlachrotes kloster|=Scarlet Monastery
|kral von razorfen|kraal de tranchebauge|horado rajacieno|urzal dos tuscos|kral der klingenhauer|=Razorfen Kraul
|hgel von razorfen|souilles de tranchebauge|zahrda rajacieno|urzal dos mortos|hgel der klingenhauer|=Razorfen Downs
|hhlen des wehklagens|cavernes des lamentations|cuevas de los lamentos|caverna ululante|=Wailing Caverns
|scolomntia|=Scholomance
|versunkener tempel|temple englouti|templo sumergido|templo submerso|tempel von atalhakkar|temple datalhakkar|templo de atalhakkar|=Sunken Temple
|burg shadowfang|donjon dombrecroc|castillo de colmillo oscuro|bastilha da presa negra|burg schattenfang|=Shadowfang Keep
|blackfathom tiefe|profondeurs de brassenoire|cavernas de brazanegra|profundezas negras|tiefschwarze grotte|=Blackfathom Deeps
|onyxias hort|repaire donyxia|guarida de onyxia|covil da onyxia|covil de onyxia|=Onyxia's Lair
|ruinen von ahnqiraj|ruines dahnqiraj|ruinas de ahnqiraj|runas de ahnqiraj|tempel von ahnqiraj|temple dahnqiraj|templo de ahnqiraj|=Ahn'Qiraj
|brachland|tarides|baldos|sertes|=The Barrens
|berceau de lhiver|cuna del invierno|hibrnia|winterquell|=Winterspring
|fralas|=Feralas
|dsolace|desolao|=Desolace
|marschen von dustwallow|marcage dprefange|marjal revolcafango|pntano vadeoso|dstermarschen|=Dustwallow Marsh
|tausend nadeln|mille pointes|mil agujas|mil agulhas|=Thousand Needles
|steinkrallengebirge|serres rocheuses|sierra espoln|cordilheira das torres de pedra|=Stonetalon Mountains
|vallefresno|vale gris|eschental|orneval|=Ashenvale
|ungoro krater|cratre dungoro|crter de ungoro|cratera ungoro|krater von ungoro|=Un'Goro Crater
|teufelswald|gangrebois|frondavil|selva maleva|=Felwood
|schlingendorntal|valle de strangleronce|vega de tuercespina|selva do espinhao|=Stranglethorn Vale
|vorgebirge von hillsbrad|contreforts dhillsbrad|laderas de trabalomas|contraforte de eira dos montes|vorgebirge des hgellands|=Hillsbrad Foothills
|contreforts de hautebrande|=Hillsbrad Foothills
|stliche pestlnder|maleterres de lest|tierras de la peste del este|terras pestilentas orientais|=Eastern Plaguelands
|westliche pestlnder|maleterres de louest|tierras de la peste del oeste|terras pestilentas ocidentais|=Western Plaguelands
|brennende steppe|steppes ardentes|estepas ardientes|estepes ardentes|=Burning Steppes
|sengende schlucht|gorge des vents brlants|garganta de fuego|garganta abrasadora|=Searing Gorge
|dland|terres ingrates|tierras inhspitas|ermos|=Badlands
|smpfe des elends|marais des chagrins|pantano de las penas|pntano das mgoas|=Swamp of Sorrows
|verwstete lande|terres foudroyes|tierras devastadas|barreira do inferno|=Blasted Lands
|arathihochland|hautes terres darathi|tierras altas de arathi|planalto arathi|=Arathi Highlands
|hinterland|tierras del interior|terras agrestes|=The Hinterlands
|clairires de tirisfal|claros de tirisfal|clareiras de tirisfal|=Tirisfal Glades
|silberwald|fort des pins argents|bosque de argnteos|floresta de pinhaprata|=Silverpine Forest
|mont hyjal|monte hyjal|=Mount Hyjal
|cit de dalaran|ciudad de dalaran|=City of Dalaran
|ausgrabungssttte sumpfland|excavations les paluns|excavacin los humedales|sitio de excavacin los humedales|stio de escavao pantanal|=Excavation Site: Wetlands
|ruinen von lordaeron|ruines de lordaeron|ruinas de lordaeron|runas de lordaeron|=Ruins of Lordaeron
|halle der thanen|salle des thanes|saln de los feudales|saln de seores feudales|salo dos thanes|=The Hall of Thanes
|ragefireabgrund|gouffre de ragefeu|sima gnea|cavernas gneas|flammenschlund|=Ragefire Chasm
|das verlies|la prison|las mazmorras|o crcere|verlies von stormwind|prison de stormwind|mazmorras de ventormenta|crcere de ventobravo|=Stormwind Stockade
|todesminen|mortemines|minas de la muerte|minas mortas|=The Deadmines
|alteracgebirge|montagnes dalterac|montaas de alterac|montanhas de alterac|=Alterac Mountains
|dmmerwald|bois de la pnombre|bosque del ocaso|floresta do crepsculo|=Duskwood
|marche de louest|pramos de poniente|cerro oeste|=Westfall
|rotkammgebirge|carmines|montaas crestagrana|montanhas cristarrubra|=Redridge Mountains
|sumpfland|paluns|humedales|pantanal|=Wetlands
|gebirgspass der totenwinde|dfil de deuillevent|paso de la muerte|trilha do vento morto|=Deadwind Pass
|flusslande|rives claires|clarofluvial|claros del ro|sendas do rio|=The Riverglades
|wald von elwynn|fort delwynn|bosque de elwynn|floresta de elwynn|=Elwynn Forest
|dunkelkste|sombrivage|costa oscura|costa negra|=Darkshore
|insel zephras|de zphras|le de zphras|isla de zephras|isla zephras|ilha de zefras|=Zephras Isle
|ratschet|cabestan|trinquete|vila catraca|=Ratchet
|wegekreuz|croise|cruce|a encruzilhada|=Crossroads
|geringontzan|=Gadgetzan
|long guet|vista eterna|visteterna|=Everlook
|burg cenarius|fort cnarien|fuerte cenarion|forte cenariano|=Cenarion Hold
|campamento mojache|aldeia mojache|=Camp Mojache
|festung feathermoon|bastion de feathermoon|bastin plumaluna|domnio de plumaluna|=Feathermoon Stronghold
|brackenwall|mur de fougres|poblado murohelecho|aldeia muralha verde|=Brackenwall Village
|isla theramore|ilha theramore|=Theramore
|splintertreeposten|poste de bois bris|puesto del hachazo|posto machadada|=Splintertree Post
|sonnenfels|retraite de roche soleil|refugio roca del sol|retiro rocha do sol|=Sun Rock Retreat
|shadowprey|proie de lombre|aldea cazasombras|aldeia pescassombra|=Shadowprey Village
|freiwindposten|poste de librevent|poblado viento libre|aldeia vento livre|=Freewind Post
|marshals zuflucht|refuge des marshal|refugio de marshal|refgio do marshal|=Marshal's Refuge
|havrenuit|amparo de la noche|refgio noturno|=Nighthaven
|beutebucht|baie du butin|baha del botn|angra do butim|=Booty Bay
|campamento gromgol|acampamento gromgol|=Grom'gol
|tarrens mhle|moulin de tarren|molino tarren|serraria tarren|=Tarren Mill
|costasur|costa sul|=Southshore
|kapelle des hoffnungsvollen lich|chapelle de lespoir de lumire|capilla de la esperanza de la lu|capela esperana da luz|=Light's Hope Chapel
|karrath|=Kargath
|pierrche|rocal|pedregal|=Stonard
|trpas dorgrim|sentencia|runa do martelo|=Hammerfall
|revantusk|village des revantusk|poblado saadiente|aldeia revatusco|=Revantusk Village
|thoriumspitze|halte du thorium|puesto del torio|posto de trio|=Thorium Point
|hafen von menethil|port de menethil|puerto de menethil|porto de menethil|=Menethil Harbor
|spherkuppe|colline des sentinelles|colina del centinela|morro da sentinela|=Sentinel Hill
|seenhain|comt du lac|villa del lago|vila plcida|=Lakeshire
|grabmal|spulcre|sepulcro|=The Sepulcher
|dunkelhain|villa oscura|vila sombria|=Darkshire
|zuflucht|refuge de lornire|refugio de la zaga|ponta do refgio|=Refuge Pointe
|nid de laigle|pico nidal|ninho da guia|=Aerie Peak
|burg nethergarde|rempart du nant|castillo de nethergarde|bastilha de etergarde|=Nethergarde Keep
|chillwind lager|camp du norot|campamento del orvallo|acampamento ventogelante|=Chillwind Camp
|flammenkamm|corniches des flammes|peasco llamarada|monte candente|=Flame Crest
|morgans wacht|veille de morgan|vigilia de morgan|vigia de morgan|=Morgan's Vigil
|burg farholde|donjon de fort lointain|castillo de farholde|fortaleza de farholde|bastilha de ermoforte|=Farholde Keep
|ruttheran|aldea ruttheran|vila de ruttheran|=Rut'theran Village
|steinkrallengipfel|pic des serres rocheuses|cima del espoln|morro das torres de pedra|=Stonetalon Peak
|nijelspitze|combe de nijel|punta de nijel|posto do nijel|=Nijel's Point
|blutgiftposten|poste de la vnneuse|puesto del veneno|posto peonha|=Bloodvenom Post
|zoramgar auenposten|avant poste de zoramgar|avanzada de zoramgar|assentamento zoramgar|=Zoram'gar Outpost
|talrendisspitze|halte de talrendis|punta talrendis|campo talrendis|=Talrendis Point
|nachtlaublichtung|clairire de griffebranche|claro ramaespoln|clareira da galhaa|=Talonbranch Glade
|campamento taurajo|acampamento taurajo|=Camp Taurajo
|gipfel der ewigkeit|sommet dternit|cima de la eternidad|pico da eternidade|=Summit of Eternity
|besudeltes vorgebirge|contreforts souills|laderas mculas|laderas maculadas|contraforte maculado|=Tainted Foothills
]]

local lowerWords, wordsOf -- (below: this client's own letters kept)

-- (3.0.3) Many players type a name without its accents ("bahia del botin"). bare(n), n as wordsOf gives it: the plain letters under the
-- accents of the game's languages (the Russian yo is ye, the German sharp s is ss). Only what a player types is read so, and only where it
-- finds nothing as it is written: what a driver or a chat line says is read as before.
local PLAIN = {}
do
	local at = 160
	for to in ("a a a a a a ae c e e e e i i i i d n o o o o o - o u u u u y th y"):gmatch("%S+") do PLAIN["\195" .. string.char(at)], at = to, at + 1 end
	PLAIN["\195\159"], PLAIN["\197\146"], PLAIN["\197\147"], PLAIN["\209\145"] = "ss", "oe", "oe", "\208\181" -- (matched, never drawn)
end
local function bare(n)
	if not n:find("[\195\197\209]") then return n end
	return (n:gsub("[\195\197\209][\128-\191]", PLAIN))
end
-- the first word of a translated map name that a player leaves out ("Les Tarides" -> "tarides")
local ARTICLES = { the = true, der = true, die = true, das = true, le = true, la = true, les = true, el = true,
	los = true, las = true, o = true, os = true, as = true }
local function noArticle(n)
	local first, rest = n:match("^(%S+) (.+)$")
	return first and ARTICLES[first] and rest or nil
end

-- The names this client itself has for the places, when it plays in another language than English: [name] = the place, and the same
-- as a list { name, place, bare = its plain letters, where it has others }. nil on an English client, and until the game answers.
-- gameName(name): the game's name of a town or dungeon as it writes it: a dungeon's by the number of its inside where it has one alone,
-- else the first area's.
local ownNames
do
	local names, list, lang, written
	function ownNames()
		local code = str(call(GetLocale)) or "enUS"
		if code == "enUS" or code == "enGB" then return nil end
		if names and lang == code then return names, list end
		local CM = C_Map
		if type(CM) ~= "table" then return nil end
		local t, l, areas, insides = {}, {}, {}, {}
		local function add(text, p)
			local n = wordsOf(text)
			while n and n ~= "" do
				if not t[n] then
					local plain = bare(n)
					t[n] = p
					l[#l + 1] = { n, p, bare = plain ~= n and plain or nil }
				end
				n = noArticle(n)
			end
		end
		for name, ids in AREAS:gmatch("([^;%d\n]+) ([%d ]+)") do
			for id in ids:gmatch("%d+") do
				local own = str(W.Plain(call(CM.GetAreaInfo, tonumber(id))))
				add(own, byName[W.NormPlace(name)])
				areas[name] = areas[name] or own
			end
		end
		for id, p in pairs(MAP_PLACE) do
			local info = W.Plain(call(CM.GetMapInfo, id))
			add(type(info) == "table" and info.name or nil, p)
		end
		-- (a game that answers only where the player stands says "here" to every number; inside that very dungeon it is its name)
		local here, inside = W.Plain(call(GetRealZoneText)), instanceId()
		for id, name in pairs(W.INSTANCE_PLACE) do
			local zone = W.Plain(call(GetRealZoneText, id))
			if zone ~= here or id == inside then
				add(zone, byName[W.NormPlace(name)])
				insides[name] = insides[name] == nil and str(zone) or false -- (false: a place with more than one inside)
			end
		end
		if #l == 0 then return nil end
		for name, own in pairs(insides) do areas[name] = own and own ~= "" and own or areas[name] end
		names, list, lang, written = t, l, code, areas
		return names, list
	end
	function gameName(name)
		local own = ownNames() and written[name]
		return own ~= "" and own or nil
	end
end

local function english(n)
	if n == "" then return nil end
	return byName[n] or byName[(n:gsub("^the ", ""))] or byName["the " .. n]
end
local function latin(n)
	local at = n ~= "" and LATIN:find("|" .. n .. "|", 1, true)
	return at and byName[W.NormPlace(LATIN:match("=([^\n]+)", at))] or nil
end

-- A name in another language: this client's own, else one of LATIN's. What it was is kept (a driver says the same text for hours).
local kept, keptN, keptOwn = {}, 0, nil
local function keep(t, text, p)
	if keptN >= 200 then for k in pairs(kept) do kept[k] = nil end keptN = 0 end
	if not kept[text] then kept[text], keptN = {}, keptN + 1 end
	kept[text][t] = p or false
	return p
end
local function otherWords(text)
	local own = ownNames()
	if own ~= keptOwn then kept, keptN, keptOwn = {}, 0, own end
	local k = kept[text]
	if k and k.name ~= nil then return k.name or nil end
	local p = own and own[wordsOf(text)]
	if not p then
		local n = W.NormPlace(W.CleanDest(text))
		p = latin(n)
		local rest = not p and noArticle(n)
		if rest then p = english(rest) or latin(rest) end -- ("Der Blackrock")
	end
	return keep("name", text, p)
end

-- The place a name belongs to exactly (any of its names, "the" in front or not; 3.0.0: in any language of the game), or nil.
local function exact(text)
	text = str(text)
	if not text or text == "" then return nil end
	return english(W.NormPlace(text)) or otherWords(text)
end
W.ExactPlace = exact

-- (3.0.3) The place a typed text is, whole, but for its accents: asked last. In LATIN each such letter is simply missing ("baha del botn"),
-- so there any letter that can have one may be missing.
local ACCENTED = "[aeiouycns]"
local function bareWhole(text)
	local _, mine = ownNames()
	local k = kept[text]
	if k and k.bare ~= nil then return k.bare or nil end
	local n = bare(wordsOf(text))
	if n == "" then return nil end
	local p = english(W.NormPlace(n))
	for i = 1, not p and mine and #mine or 0 do
		if (mine[i].bare or mine[i][1]) == n then p = mine[i][2] break end
	end
	n = W.NormPlace(n)
	while not p and n and #n >= 5 do
		local at = LATIN:find("|" .. n:gsub(ACCENTED, "%0?") .. "|")
		p = at and byName[W.NormPlace(LATIN:match("=([^\n]+)", at))] or nil
		n = noArticle(n)
	end
	return keep("bare", text, p)
end

-- (3.0.0) The one known place a text names: exactly, or among other words ("Stratholme - Main Gate", "Strat UD", "Loch
-- Modan-Thelsamar", a zone said in two languages at once and cut at 32 bytes). A place goes before the zone it is in. nil: it names
-- none, or more than one. Always one of W.PLACES, so nothing a driver writes is shown for it.
local function among(text)
	local own, words, used, found = ownNames(), {}, {}, {}
	for w in wordsOf(text):gmatch("%S+") do words[#words + 1] = w end
	for size = math.min(#words, 7), 1, -1 do
		for i = 1, #words - size + 1 do
			local free = true
			for j = i, i + size - 1 do free = free and not used[j] end
			local run = free and table.concat(words, " ", i, i + size - 1) or ""
			local p = #run >= 3 and (english(run) or own and own[run]) or nil
			if not p and #run >= 3 then
				-- (3.0.0) as LATIN keeps them, without the letters outside ASCII; a word that is nothing without them is not passed over
				local n = W.NormPlace(W.CleanDest(run))
				p = #n >= 3 and select(2, n:gsub("%S+", "")) == size and latin(n) or nil
				if p and size == 1 and p.kind == "town" then p = nil end -- (one word of another language among others can be any word)
			end
			if p then
				for j = i, i + size - 1 do used[j] = true end
				found[#found + 1] = p
			end
		end
	end
	if #found == 0 and #text >= 30 then -- (cut on the way: its last words are the start of a name)
		for i = 1, #words do
			local run = table.concat(words, " ", i)
			for _, p in ipairs(W.PLACES) do
				if #run >= 6 and W.NormPlace(p.name):sub(1, #run) == run then found[#found + 1] = p end
			end
			if #found > 0 then break end
		end
	end
	local one
	for _, p in ipairs(found) do
		local around = false
		for _, q in ipairs(found) do around = around or q ~= p and (q.zone == p.name or q.wire == p.name) end
		if not around then
			if one and one ~= p then return nil end
			one = p
		end
	end
	return one
end
function W.PlaceNamed(text)
	text = str(text)
	if not text or text == "" then return nil end
	local p = exact(text)
	if p then return p end
	local k = kept[text] -- (exact has just made it)
	if k and k.words ~= nil then return k.words or nil end
	return keep("words", text, among(text))
end

-- The city or zone a map is, or lies in: a cave's or a dungeon's own map is in its zone's, and a point (x, y) of a continent's map in
-- the zone there. nil: none that Wuber knows.
local function zoneAt(mapID, x, y)
	mapID = num(mapID)
	if not mapID or MAP_PLACE[mapID] or type(C_Map) ~= "table" then return mapID and MAP_PLACE[mapID] or nil end
	local info = W.Plain(call(C_Map.GetMapInfo, mapID))
	local kind = type(info) == "table" and num(info.mapType)
	local up = kind and kind >= 4 and num(info.parentMapID) -- (Enum.UIMapType: 4 a dungeon's map, 5 a cave's)
	if up and MAP_PLACE[up] then return MAP_PLACE[up] end
	info = num(x) and num(y) and W.Plain(call(C_Map.GetMapInfoAtPosition, mapID, x, y))
	local at = type(info) == "table" and num(info.mapID)
	return at and MAP_PLACE[at] or nil
end
function W.PlaceOfMap(mapID, x, y)
	local p = zoneAt(mapID, x, y)
	return p and p.name or nil
end

-- (3.0.0) The place a typed text is, whole: by its name in any language, by one of W.NICKS, or by a dungeon's name with one of its
-- wings or doors ("strat ud", "Dire Maul East", "sm library run").
local WINGS = {}
for w in ("main service gate entrance entry front back door side live living ud undead baron east west north south library lib cathedral cath armory armoury arm graveyard gy princess orange purple tribute run dungeon raid instance"):gmatch("%a+") do WINGS[w] = true end
local function typedWhole(text)
	local n = W.NormPlace(text)
	local p = exact(text) or W.NICKS[n] and W.NICKS[n][2]
	if p then return p end
	local rest, words = {}, 0
	for w in n:gmatch("%S+") do
		words = words + 1
		if not WINGS[w] then rest[#rest + 1] = w end
	end
	return #rest > 0 and #rest < words and exact(table.concat(rest, " ")) or nil
end

-- The place a rider means: an exact name first ("uc", "Booty Bay"), then the first place
-- with a name that starts with what was typed (three letters or more: "gadg"). nil if none.
function W.FindPlace(text)
	local hit = typedWhole(text)
	if hit then return hit end
	local n = W.NormPlace(text)
	for _, p in ipairs(#n >= 3 and W.PLACES or {}) do
		if W.NormPlace(p.name):sub(1, #n) == n then return p end
	end
	for _, p in ipairs(#n >= 3 and W.PLACES or {}) do
		for _, alias in ipairs(p.names) do
			if alias:sub(1, #n) == n then return p end
		end
	end
	return bareWhole(text)
end

-- Places for a search box: the exact match first, then names that start with the text,
-- then names that contain it. At most `max` (default 8). Empty text: an empty list.
-- (2.7.0) Only places for side (default: this character's faction; W.PlaceUsable): never another faction's own town.
function W.SearchPlaces(text, max, side)
	max = num(max) or 8
	local out, seen = {}, {}
	local n, own = W.NormPlace(text), wordsOf(text)
	if own == "" then return out end
	local whole = typedWhole(text) or bareWhole(text)
	local theirs = whole and not W.PlaceUsable(whole, side) -- (2.9.9: "Stormwind" typed by a Horde character is not the Stockade)
	local function add(p)
		if p and not seen[p] and #out < max and W.PlaceUsable(p, side) and not (theirs and p.r) then
			seen[p] = true
			out[#out + 1] = p
		end
	end
	add(whole)
	for _, e in ipairs(Mod.nickList) do if e[1] == n then add(e[2]) end end
	local _, mine = ownNames() -- (3.0.0: the names this client has for the places, in its own language and letters)
	for pass = 1, 2 do
		for i = 1, mine and #mine or 0 do
			local at = mine[i][1]:find(own, 1, true)
			if (pass == 1 and at == 1) or (pass == 2 and at) then add(mine[i][2]) end
		end
		for _, p in ipairs(n ~= "" and W.PLACES or {}) do
			local names = { W.NormPlace(p.name) }
			for _, a in ipairs(p.names) do names[#names + 1] = a end
			for _, a in ipairs(names) do
				local at = a:find(n, 1, true)
				if (pass == 1 and at == 1) or (pass == 2 and at) then
					add(p)
					break
				end
			end
		end
	end
	-- (3.0.3) after all of those: the same without the accents
	own = bare(own)
	for pass = 1, 2 do
		for i = 1, mine and #mine or 0 do
			local at = (mine[i].bare or mine[i][1]):find(own, 1, true)
			if (pass == 1 and at == 1) or (pass == 2 and at) then add(mine[i][2]) end
		end
	end
	return out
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
	local bit, bit2 = BIT, BIT2
	for j = 1, #b do
		local c = b:byte(j)
		local p = bit[c]
		if p and m % bit2[c] < p then m = m + p end
	end
	if MASK_N >= 1024 then MASK, MASK_N = {}, 0 end -- (names are fixed: this only turns over for spellings made up on the spot)
	MASK[b], MASK_N = m, MASK_N + 1
	return m
end
local LETTERS = {}
for c = 0, 255 do LETTERS[c] = 0 end -- every letter has its slot from the start: counting and clearing never grows or shrinks the table
local function farApart(a, b, limit)
	local m, out, bit, bit2 = MASK[b] or maskOf(b), 0, BIT, BIT2
	for i = 1, #a do
		local c = a:byte(i)
		local p = bit[c]
		if p and m % bit2[c] < p then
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
	if la - lb > limit or lb - la > limit then return limit + 1 end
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

-- Whether destination `dest` is a town or dungeon inside zone `zone` (both names as written in W.PLACES), or another door of it.
function W.InZone(dest, zone)
	local p = exact(dest)
	return p ~= nil and p.zone ~= nil and (p.zone == zone or p.r ~= nil and p.wire == zone or p.main ~= nil and p.main == zone)
end

-- Whether a driver whose place is `dest` serves riders who ask for `place`: the same place, or (2.9.9) the driver stands at a
-- new entrance and `place` is what an older copy calls that spot. Ragefire Chasm's door is in Orgrimmar: whoever asks for
-- Orgrimmar is still served there. Never the other way round. (3.0.0) And a door in another zone (main) is the raid itself.
function W.GoesTo(dest, place)
	if W.SamePlace(dest, place) then return true end
	local p = exact(dest)
	return p ~= nil and p.r ~= nil and (W.SamePlace(p.wire, place) or p.main ~= nil and W.SamePlace(p.main, place))
end

-- Lower case that knows the accented Latin capitals and the Cyrillic ones (string.lower only surely knows ASCII).
function lowerWords(s)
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
function wordsOf(text)
	local s = str(text)
	if not s then return "" end
	s = lowerWords(s):gsub("['`]", ""):gsub("\226\128\153", "")
	s = s:gsub("[%z\1-\47\58-\64\91-\96\123-\127]+", " "):gsub("^ +", ""):gsub(" +$", "")
	return s
end
W.PlaceWords = wordsOf

local LEAD_INS = { hey = true, wuber = true, please = true, take = true, me = true, to = true, summon = true,
	port = true, go = true, i = true, want = true, need = true, a = true, ride = true }

-- Every name of every place as { name, place }: the English names and nicknames, then the names the game itself gives
-- the cities and zones in its own language, and the ones Wuber shows. Kept while the language stays and the game has
-- answered.
local nameList, nameCode

local function placeNames()
	local code = W.Locale and W.Locale.Code and W.Locale.Code() or ""
	if nameList and nameCode == code then return nameList end
	local list, answered = {}, false
	local function add(text, p)
		local n = wordsOf(text)
		if n == "" then return end
		local function put(name)
			local plain = bare(name)
			list[#list + 1] = { name, p, bare = plain ~= name and plain or nil }
			list.bare = list.bare or plain ~= name
		end
		put(n)
		local first, rest = n:match("^(%S+) (.+)$")
		if first and ARTICLES[first] then put(rest) end
	end
	for _, p in ipairs(W.PLACES) do add(p.name, p) end
	for _, p in ipairs(W.PLACES) do
		for _, n in ipairs(p.names) do add(n, p) end
	end
	local _, mine = ownNames() -- (3.0.0: towns and dungeons too, not only the cities and zones)
	for i = 1, mine and #mine or 0 do list[#list + 1] = mine[i] end
	for _, e in ipairs(Mod.nickList) do list[#list + 1] = e end
	for _, p in ipairs(W.PLACES) do -- (what only the chat reader knew: Drive.Places)
		for _, a in ipairs(p.aliases or {}) do if not byName[a] then list[#list + 1] = { a, p, nick = "any" } end end
	end
	for _, p in ipairs(W.PLACES) do
		if (p.kind == "city" or p.kind == "zone") and p.mapID then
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
local function namesOtherSide(run, list, plain)
	for _, e in ipairs(list) do
		if (plain and e.bare or e[1]) == run and not W.PlaceForMe(e[2]) then return true end
	end
	return false
end

-- A name that came with 2.9.9 or later: a new place's, a raid's full name under its older place, a nickname (W.NICKS).
local RAIDS = { ["blackwing lair"] = true, ["ruins of ahnqiraj"] = true, ["temple of ahnqiraj"] = true, ["ahnqiraj temple"] = true }
local function newName(e) return e.nick or e[2].r ~= nil or e[2].kind == "zone" and e[2].since ~= nil or RAIDS[e[1]] == true end

-- The places a run of words names: by a whole name, else by its first letters (three; two in Chinese or Korean).
-- (2.9.9) First letters an older name begins with stay that place's: "storm" is Stormwind, never a choice between it and the
-- Stockade. A new name needs four letters ("she", "red" and "wet" are words), and "city" is not Dalaran. The whole name of the
-- other faction's city is no first letters of anything. (3.0.3) plain: run has its plain letters (bare), and the names are read so too.
local function namedBy(run, list, out, plain)
	local found = false
	for _, e in ipairs(list) do
		if (plain and e.bare or e[1]) == run and W.PlaceForMe(e[2]) then
			addOnce(out, e[2])
			found = true
		end
	end
	out.whole = out.whole or found
	if found or run == "the" then return end
	local wide = run:byte(1) >= 227
	if chars(run) < (wide and 2 or 3) or namesOtherSide(run, list, plain) then return end
	local older = run == "city" or not wide and chars(run) < 4
	for _, e in ipairs(list) do
		if not newName(e) and (plain and e.bare or e[1]):sub(1, #run) == run and W.PlaceForMe(e[2]) then older = true break end
	end
	for _, e in ipairs(list) do
		if (plain and e.bare or e[1]):sub(1, #run) == run and W.PlaceForMe(e[2]) and not (older and newName(e)) then addOnce(out, e[2]) end
	end
end

-- The places a run of words is a small typo away from (the closest ones only). ASCII words only.
local function typoOf(run, list, out, best)
	if run:find("[\128-\255]") then return best end
	for _, e in ipairs(list) do
		local name, p = e[1], e[2]
		local limit = e.nick and 0 or W.TyposAllowed(#name)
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
-- well (none: nothing fits; choices.whole: the words are a whole name of each, as "dm" is), and always, third, the line without its
-- lead-in words ("take me to").
-- whole: match the whole line only (the search box, where a driver's name may be typed).
function W.PlaceFromWords(text, whole)
	local words = {}
	for w in wordsOf(text):gmatch("%S+") do words[#words + 1] = w end
	while not whole and words[1] and LEAD_INS[words[1]] do table.remove(words, 1) end
	local line, n = table.concat(words, " "), #words
	if n == 0 then return nil, {}, line end
	local list = placeNames()
	local shortest = whole and n or 1
	local function chosen(out)
		if #out == 1 then return out[1], out, line end
		if #out == 2 and out.whole and (num(call(UnitLevel, "player")) or 60) < 45 then out[1], out[2] = out[2], out[1] end -- (the one of their level first)
		return nil, out, line
	end
	-- the whole line first, then every run of words, longest first
	for size = n, shortest, -1 do
		local out = {}
		for i = 1, n - size + 1 do namedBy(table.concat(words, " ", i, i + size - 1), list, out) end
		if #out > 0 then return chosen(out) end
		-- (2.7.0) the whole line is exactly the other faction's own town: nothing fits, never a zone that shares a word
		if size == n and namesOtherSide(line, list) then return nil, {}, line end
		if size == n then -- (3.0.0)
			local p = typedWhole(line)
			if p and W.PlaceForMe(p) then return p, { p }, line end
		end
		-- (3.0.3) the same without the accents, where there are any
		for i = 1, (list.bare or bare(line) ~= line) and n - size + 1 or 0 do namedBy(bare(table.concat(words, " ", i, i + size - 1)), list, out, true) end
		if #out > 0 then return chosen(out) end
		if size == n then
			if namesOtherSide(bare(line), list, true) then return nil, {}, line end
			local p = bareWhole(line)
			if p and W.PlaceForMe(p) then return p, { p }, line end
		end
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

---------------------------------------------------------------------------
-- Positions
---------------------------------------------------------------------------

local NEAR = 0.08

-- The place at (x, y) on map `mapID`: on a city's own map, the city wherever you stand;
-- otherwise the nearest town or dungeon on that map within 0.08, or nil. Zones are never
-- returned (a whole zone is not a summon spot). A 2.7.0 town counts by the same distance on its zone's map (p.at), never
-- one of the other faction. old = true: the places with a map pin only, as before 2.7.6 (what a driver's own spot and a
-- heard beacon are named by: those find a new town by yards, nearTown, on both sides of the wire). A 2.9.9 entrance
-- (W.DoorAt) within its own yards, but in a city it is the city. (3.0.0) The second ways into the older dungeons too (SECOND), except for old = "before".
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
	if not best and old ~= "before" then
		best = secondDoor(mapID, x, y) -- (3.0.0)
		best = best and exact(best)
	end
	if old then return best end
	best = W.DoorAt(mapID, x, y) or best -- (3.0.0: its own yards before a town 110 yards off: the Shaper's Terrace, Marshal's Refuge)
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
-- (3.0.0) This client's own words for the zone are sent only where 2.9.6 could read them (it holds them against its own map's
-- name): letters outside a to z are lost on the way, and "Dmmerwald" is no name in any language. Else the zone goes in English.
local doorHere, readHere
local function zoneWords()
	local z = str(call(GetRealZoneText)) or str(call(GetZoneText))
	if z and (z:find("[\128-\255]") or #z > 32) then return nil end
	z = z and W.CleanDest(z) or ""
	return z ~= "" and z or nil
end
function W.PlaceWire(name, here)
	local p = name
	if type(p) ~= "table" then p = exact(name) end
	if type(p) ~= "table" or not p.since then return name end
	if here and p.since ~= "2.7.0" then
		local z -- (a zone by its text in this client's language: 2.9.6 checks it against the map's own name)
		if p.r and doorHere() == p then
			local name, at = readHere()
			if not (at and at.kind == "zone" and at.since) then return name end
			z = zoneWords()
		elseif p.kind == "zone" and (W.DestHere()) == p.name then
			z = zoneWords()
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
-- (3.0.0) What no text told (W.ValidDest: "Unknown") the map does: the city or zone it is. And a zone said at a second way into a
-- dungeon of that zone (SECOND) is the dungeon: an older copy knows only the pin of the first.
function W.PlaceFromBeacon(dest, mapID, x, y, side)
	local p = exact(dest or "")
	local door = W.DoorAt(mapID, x, y)
	if door and door.under ~= mapID and (not p or p.name == door.wire or p.name == door.zone or p.name == door.also) then return door.name end
	if p and p.kind ~= "zone" then return dest end
	local zone, told = zoneAt(mapID, x, y), p
	if not p and zone then
		if zone.kind ~= "zone" then return zone.name end
		dest, p = zone.name, zone
	end
	local second = p and p == zone and secondDoor(mapID, x, y)
	if second then return second end
	local cont, wx, wy = W.WorldPos(mapID, x, y)
	if not cont then return dest end
	if side == nil and type(W.Faction) == "function" then
		local ok, s = pcall(W.Faction)
		side = ok and (s == "H" or s == "A") and s or nil
	end
	local town = nearTown(cont, wx, wy, side)
	if not town then return dest end
	if told and town.wire and W.NormPlace(town.wire) ~= W.NormPlace(told.name) then return dest end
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

-- The same spot in the world's yards (W.WorldPos: the answer hangs on these three numbers alone). The last one is kept: a driver
-- who waits stands still, and is asked where a hundred times a minute.
local lastSpot = {}
local function worldOf(mapID, x, y)
	local l = lastSpot
	if not (mapID and x and y) then return nil end
	local game = type(C_Map) == "table" and C_Map.GetWorldPosFromMapPos or nil -- (who answers: another one is asked anew)
	if l.cont and l.mapID == mapID and l.x == x and l.y == y and l.by == W.WorldPos and l.game == game then return l.cont, l.wx, l.wy end
	local cont, wx, wy = W.WorldPos(mapID, x, y)
	l.cont, l.wx, l.wy, l.mapID, l.x, l.y, l.by, l.game = cont, wx, wy, mapID, x, y, W.WorldPos, game
	return cont, wx, wy
end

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

-- before = true (W.PlaceBefore): as 2.9.9 read it, with English texts, no second door, and a zone in this client's words.
function readHere(before)
	local function said(text) if before then return english(W.NormPlace(text)) end return exact(text) end
	local pins = before and "before" or true
	local p = not before and instanceHere() -- (3.0.0)
	if p then return p.name, p end
	local sub = str(call(GetSubZoneText))
	p = sub and said(sub) -- (3.0.0: in this client's own language too)
	-- (a 2.9.9 place never by its subzone: "Ruins of Lordaeron" is the whole courtyard, and riders go by the position)
	if p and p.kind ~= "zone" and not p.r then return p.name, p end
	local mapID, x, y
	local known = false -- x and y are read already
	if W.MyPosition ~= myPosition then
		mapID, x, y = W.MyPosition()
		p = W.PlaceAt(mapID, x, y, pins)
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
					x, y, known = num(px), num(py), true
					p = W.PlaceAt(mapID, x, y, pins)
					if p then return p.name, p end
				end
			end
		end
	end
	-- (2.7.0) a flight master's town (no map pin): the player's world position near its flight master, any language
	do
		local m, mx, my = mapID, x, y
		if not known then m, mx, my = W.MyPosition() end
		local wc, wx, wy = worldOf(m, mx, my)
		local oks, s = pcall(W.Faction) -- (never another faction's own town; no faction known: any)
		local side = oks and (s == "H" or s == "A") and s or nil
		local town = wc and (nearTown(wc, wx, wy, side) or nearOlderTown(wc, wx, wy, side)) or nil
		if town then return town.name, town end
	end
	local zone = str(call(GetRealZoneText)) or str(call(GetZoneText))
	-- (3.0.0) in any language of the game; a text no place has ("Caverns of Time") is told by the map, and never by its letters
	p = zone and (said(zone) or not before and W.PlaceNamed(zone)) or zoneAt(mapID) -- ("Stratholme - Service Entrance", inside)
	if p and before and not p.since and not (zone and said(zone)) then p = nil end -- (2.9.9 told only its own new zones by the map)
	if p then return p.name, p end
	if zone then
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

-- (3.0.0) What a copy of 2.9.9 says where the player stands, for a crew window that old: it holds a mate's place against its own
-- words for the spot, and one place under two names would be two stations to it. older: the crew has a copy before 2.9.9 as well.
function W.PlaceBefore(older)
	local door = doorHere()
	if door and not older and door.since ~= "3.0.0" then return door.name end -- (a door it does not know: as it reads the ground there)
	local name, at = readHere(true)
	if not (older and at and at.since) then return name end
	local zone = at.kind == "zone" and W.CleanDest(str(call(GetRealZoneText)) or str(call(GetZoneText)) or "") or ""
	return zone ~= "" and zone or W.PlaceWire(at, true)
end

-- (3.0.0) Whether a text is the game's own word for the zone the player is in: a driver who typed a zone Wuber has no place for stands there.
function W.ZoneSaid(text)
	local n = W.NormPlace(text)
	return n ~= "" and n == W.NormPlace(str(call(GetRealZoneText)) or "")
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
		local door = W.DoorAt(mapID, x, y, 40)
		if door and (door == p or door.main and W.SamePlace(door.main, dest)) then return true end -- (one spot, two names)
	end
	return at ~= nil and at.r ~= nil and W.SamePlace((readHere()), dest)
end

-- (3.0.0) The yards between two spots of one map (0..1 each), or nil when the game can't say. 0, 0 is the game's own "not known".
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

-- The zone the player is in ("The Barrens"), for the trip history. Never nil. (3.0.0: on a client in another language the
-- English name too, as every place is kept; the screens say it in the player's own, W.PlaceLabel.)
function W.ZoneHere()
	local zone = str(call(GetRealZoneText)) or str(call(GetZoneText))
	local clean = zone and W.CleanDest(zone) or ""
	local p = zone and (ownNames() or not english(W.NormPlace(clean))) and exact(zone)
	if p then return p.name end
	if clean ~= "" and not zone:find("[\128-\255]") then return clean end
	return (W.DestHere())
end

---------------------------------------------------------------------------
-- (3.0.0) The letters of a name: which a driver may type, and what each looks like
---------------------------------------------------------------------------

-- A plain letter for each letter with marks and each Greek or Cyrillic one: what it looks like (Cyrillic "H" is "h", "P" is "p"), else
-- what it sounds like. { the first code point, one for each from there on } (a space: no letter). The spam check and the comparing of
-- names go by these; what is drawn and sent keeps its own letters.
local LOOKS = {
	{ 0xC0, "aaaaaaaceeeeiiiidnooooo ouuuuypsaaaaaaaceeeeiiiidnooooo ouuuuypyaaaaaaccccccccddddeeeeeeeeeegggggggghhhhiiiiiiiiiiiijjkkkllllllllllnnnnnnnnnoooooooorrrrrrssssssssttttttuuuuuuuuuuuuwwyyyzzzzzzs" },
	{ 0x218, "sstt" },
	{ 0x386, "a ehi o yoiabraezhoikamneonp etyoxyoiyaeniuabydeznoikluveonpcotuoxywiuouw" },
	{ 0x401, "ehresiijlhhknyuabbrdexznnklmhonpctyfxuywwbbbeorabbrdexzuuklmhonpctyfxuywwbbbeoreehresiijlhhkuyu" },
	{ 0x490, "rr" },
	{ 0x1EA0, "aaaaaaaaaaaaaaaaaaaaaaaaeeeeeeeeeeeeeeeeiiiioooooooooooooooooooooooouuuuuuuuuuuuuuyyyyyyyy" },
}
local LOOKS_TWO = { [0xC6] = "ae", [0xE6] = "ae", [0xDF] = "ss", [0x132] = "ij", [0x133] = "ij", [0x152] = "oe", [0x153] = "oe" }
-- Chinese and Japanese signs that pass for a plain letter
local LOOKS_FAR = { [0x4E01] = "t", [0x4E28] = "l", [0x53E3] = "o", [0x56D7] = "o", [0x5DE5] = "i", [0x30A8] = "i", [0x30ED] = "o" }
local function look(code)
	if LOOKS_TWO[code] then return LOOKS_TWO[code] end
	for i = 1, #LOOKS do
		local from, all = LOOKS[i][1], LOOKS[i][2]
		if code >= from and code < from + #all then
			local ch = all:sub(code - from + 1, code - from + 1)
			return ch ~= " " and ch or nil
		end
	end
end
-- the small letter of a Greek or Cyrillic capital (the others look the same to look())
local function small(code)
	if code >= 0x410 and code <= 0x42F or code >= 0x391 and code <= 0x3AB then return code + 32 end
	if code >= 0x400 and code <= 0x40F then return code + 80 end
	if code >= 0x386 and code <= 0x38F then return code == 0x386 and 0x3AC or code <= 0x38A and code + 37 or code == 0x38C and 0x3CC or code + 63 end
	return code
end
-- Chinese characters, Korean syllables, kana (without the sound marks and dots between them)
local function farLetter(code)
	return code >= 0x4E00 and code <= 0x9FA5 or code >= 0xAC00 and code <= 0xD7A3 or code >= 0x3041 and code <= 0x3093
		or code >= 0x30A1 and code <= 0x30F6 or code == 0x30FC
end

-- The text with fn(letter, code point) for each whole UTF-8 letter (nil: left out). Half and overlong ones go.
local function eachLetter(text, fn)
	local out, i = {}, 1
	while i <= #text do
		local a, b, c, d = text:byte(i, i + 3)
		local n = a < 128 and 1 or a >= 194 and a < 224 and 2 or a >= 224 and a < 240 and 3 or a >= 240 and a < 245 and 4 or 0
		local ch = text:sub(i, i + n - 1)
		local code
		if n == 1 then code = a
		elseif n > 1 and #ch == n and ch:find("^.[\128-\191]+$") then
			code = n == 2 and (a - 192) * 64 + b - 128 or n == 3 and (a - 224) * 4096 + (b - 128) * 64 + c - 128
				or (a - 240) * 262144 + (b - 128) * 4096 + (c - 128) * 64 + d - 128
			if n == 3 and code < 0x800 or n == 4 and code < 0x10000 then code = nil end
		end
		if code then out[#out + 1] = fn(ch, code) end
		i = i + (code and n or 1)
	end
	return table.concat(out)
end

-- a letter that can be seen: no control character, nothing invisible, nothing that turns the direction of a line
local function seen(ch, code)
	if code < 32 or code >= 0x7F and code < 0xA0 or code == 0xAD or code == 0x61C or code >= 0x2000 and code <= 0x206F or code == 0x3164
		or code >= 0xD800 and code <= 0xF8FF or code >= 0xFE00 and code <= 0xFE0F or code == 0xFEFF then return nil end
	return ch
end
-- what a typed service name may have: letters of any script the game's fonts have, digits, spaces, ' and -
local function typed(ch, code)
	if code < 128 then return ch:find("[%w '%-]") and ch or nil end
	if code == 0xA0 or code == 0x3000 then return " " end
	return (look(code) or farLetter(code)) and ch or nil
end
local function asDrawn(ch, code)
	if code < 128 then return ch:lower() end
	return look(code) or LOOKS_FAR[code] or ch
end
local function asSmall(_, code)
	if code < 128 then return string.char(code):lower() end
	code = small(code)
	return look(code) or LOOKS_FAR[code] or ""
end

-- Whether two names pass for the same: the letters by what they look like ("Aнita" with a Cyrillic H-shape, "Björn" and "Bjorn", l, I and 1,
-- o and 0, rn and m), as they stand and as small letters; spaces, ' and - count for nothing.
local looked, lookedN = {}, 0
local function lookOf(name)
	local hit = looked[name]
	if not hit then
		hit = {}
		for i, fn in ipairs({ asDrawn, function(ch, code) return code >= 128 and farLetter(code) and not LOOKS_FAR[code] and ch or asSmall(ch, code) end }) do
			hit[i] = eachLetter(name, fn):gsub("[^%w\128-\255]", ""):gsub("0", "o"):gsub("[1i]", "l"):gsub("rn", "m"):gsub("vv", "w")
		end
		if lookedN >= 1000 then looked, lookedN = {}, 0 end
		looked[name], lookedN = hit, lookedN + 1
	end
	return hit
end
-- title: as W.CleanService gives it. One of 24 bytes or more may be cut: then the beginning of the name is enough.
function W.SameLook(title, name)
	if type(title) ~= "string" or type(name) ~= "string" then return false end
	local cut, a, b = #title >= 24, lookOf(title), lookOf(name)
	if a[1] == "" then return false end
	for i = 1, 2 do
		for j = 1, 2 do
			if a[i] == b[j] or cut and a[i] ~= "" and b[j]:sub(1, #a[i]) == a[i] then return true end
		end
	end
	return false
end
-- ... and whether a text has a name in it, so
function W.HasLook(text, name)
	text, name = lookOf(text), lookOf(name)
	return #name[1] >= 3 and (text[1]:find(name[1], 1, true) or text[2]:find(name[2], 1, true)) ~= nil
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
	-- (3.0.0) a service name by what its letters look like: "g\195\182ld" and one with a Cyrillic o are "gold"
	local low = sentence and tostring(raw):lower() or eachLetter(tostring(raw), asDrawn)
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
		if sentence and #token == 1 then singles = singles + 1 end
		if #token <= 2 then
			run, runCount = run .. token, runCount + 1
		elseif endRun() then
			return "word"
		end
	end
	if endRun() then return "word" end
	if not sentence then
		-- (plain letters that stand alone; short words of one Cyrillic letter are words)
		for word in tostring(raw):gsub("[^%w\128-\255]", " "):gmatch("%S+") do if #word == 1 then singles = singles + 1 end end
	end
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
	local why = spamReason(text, false)
	if why then return why end
	-- (3.0.0) and what is left of it to show; "letters" too for scripts that no one font of the game has together
	local raw = W.Clean(W.Plain(text) or "", 96)
	local s = eachLetter(raw, typed)
	if s ~= raw then why = spamReason(s, false) end
	if not why and s:find("[\128-\255]") and not W.Locale.OneFont(s) then why = "letters" end
	return why
end

-- own = true: the driver's OWN advert line or message (W.Words.ALLOWED_OWN words, "WTS", pass there).
function W.SentenceSpam(text, own)
	local why = spamReason(text, true, own == true)
	if why == "letters" then return nil end
	return why
end

-- What is left of a character's name in plain English letters ("Bjrn" of Björn), "Driver" when none are: until 3.0.0 a driver
-- who set no service name was shown by that, and older copies still show it.
function W.PlainName(name)
	if type(name) ~= "string" or not name:find("[\128-\255]") then return name end
	local s = W.CleanDest(name)
	return s ~= "" and s or "Driver"
end

-- A character's own name as the title of their row: whole, in whatever letters it is written (one in plain letters as before)
local function ownName(name)
	name = str(name) or ""
	if name:find("[\128-\255]") then
		local s = eachLetter(W.CleanName and W.CleanName(name) or W.Clean(name, 60), seen)
		if s:find("[%w\128-\255]") then return s end
	end
	local s = W.CleanDest(name)
	return s ~= "" and s or "Driver"
end

-- What a message says for my service name: a typed one as it is; my character's name, when I set none, as every release sends it
-- (W.PlainName: byte for byte the same; who hears it knows the whole name from the game and shows that, W.CleanService).
function W.ServiceWire(service)
	if type(service) ~= "string" or not service:find("[\128-\255]") then return service end
	local mine = ownName(W.Me())
	if service == mine or service == W.Clean(mine, 32):gsub(" $", "") then return W.PlainName(mine) end
	return service
end

-- A driver's service name as riders may see it: letters (3.0.0: of every script the game's fonts have), digits, spaces, ' and -, at
-- most 24 of them and 32 bytes; a spammy one (W.SpamReason) or an empty one becomes `fallbackName` (the driver's full name: whole,
-- also when `text` is what W.PlainName leaves of it). Returns the name, and the reason when it was refused.
function W.CleanService(text, fallbackName)
	local raw = W.Clean(W.Plain(text) or "", 96)
	local why = W.SpamReason(raw)
	local s = eachLetter(raw, typed):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	local n, whole = 0, s
	s = W.Clean(s, 32):gsub("[%z\1-\127\194-\244][\128-\191]*", function()
		n = n + 1
		return n > 24 and "" or nil
	end):gsub(" $", "")
	if why or s == "" then return ownName(fallbackName), why end
	if fallbackName then
		local sent = W.PlainName(fallbackName)
		if s == sent or #sent > 24 and s == W.Clean(sent, 24):gsub(" $", "") then return ownName(fallbackName), nil end
	end
	-- (3.0.0) the cut may end in the middle of a word: what is shown is checked too
	if s ~= whole and W.SpamReason(s) == "word" then return ownName(fallbackName), "word" end
	return s, nil
end

-- A driver's destination as riders may see it: never free text, always a place Wuber knows (or this client's own name for a map
-- that is none). In this order: the text is a place's English name or nickname; the place at the driver's position (W.PlaceAt)
-- when the text is a zone or nothing known; the place it names in another language (exact); this client's own name for the
-- driver's map; a known place among the text's words (W.PlaceNamed), on that map only; the city or zone the map is; "Unknown".
-- Returns the name to show, and whether the text passed (so it may be whispered as is).
function W.ValidDest(dest, mapID, x, y)
	local d = W.CleanDest(dest)
	local p = d ~= "" and english(W.NormPlace(d)) or nil
	if p then return p.name, true end
	p = d ~= "" and exact(d) or nil
	mapID = num(mapID)
	if not (mapID and mapID > 0) then
		p = p or W.PlaceNamed(d)
		return p and p.name or "Unknown", p ~= nil and exact(d) == p
	end
	if not p or p.kind == "zone" then
		local at = W.PlaceAt(mapID, x, y, true)
		if at and (not p or at.zone == p.name) then return at.name, p ~= nil end
	end
	if p then return p.name, true end
	local here = zoneAt(mapID, x, y)
	if d ~= "" and not here and type(C_Map) == "table" then
		local info = W.Plain(call(C_Map.GetMapInfo, mapID))
		local name = type(info) == "table" and str(info.name) or nil
		local n, nd = W.NormPlace(name), W.NormPlace(d)
		if n ~= "" and (n == nd or n == "the " .. nd or nd == "the " .. n) then
			local clean = W.CleanDest(name)
			if clean ~= "" then return clean, true end
		end
	end
	p = W.PlaceNamed(d)
	if p and (not here or p == here or p.zone == here.name or p.wire == here.name or here.zone == p.name) then return p.name, false end
	return here and here.name or "Unknown", false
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

-- Seconds of the player's time in copper, at 10g an hour (3.0.0: the same for everybody, no setting). Rounded to
-- whole silver from 1g up.
function W.TimeValue(seconds)
	seconds = num(seconds)
	if not seconds or seconds <= 0 then return 0 end
	local v = seconds * 100000 / 3600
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

-- The destination's own flight points this side can use, else the nearest to it that a flight goes to.
local function goals(data, side, place, cont, x, y)
	local function mine(n) return type(n) == "table" and type(n[5]) == "string" and n[5]:find(side, 1, true) ~= nil end
	local out = {}
	for _, id in ipairs(data.at[W.NormPlace(place.name)] or {}) do
		if mine(data.nodes[id]) then out[#out + 1] = id end
	end
	if out[1] then return out, true end
	local best, pick
	for id, n in pairs(data.nodes) do
		if mine(n) and n[2] == cont and W.FLY.Linked(id, side) then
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
