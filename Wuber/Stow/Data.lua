-- Module: Stow.Data
-- Purpose: Stowaways' data: the eight creatures, the zone colour table, the frozen pool (v1: rows of spots, a spot per side),
--   the positions the place table does not have, and the numbers of the daily timetable.
-- API: Stow.CREATURES, Stow.BY_ID, Stow.ZONE_COLOR, Stow.ZoneColor, Stow.POOL, Stow.PINS, Stow.ALWAYS, Stow.POOL_V2_FROM, Stow.TIMES, Stow.HERE_YARDS
-- Internals: (none)
-- Uses: Stow.Core
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/stow/fairness_test.lua
-- From: new in Wuber 2.7.0
--
-- The timetable is worked out on each PC from the date, this file and the generator, and nothing else: it must never read
-- W.PLACES or W.TAXI, so a later change to the place table cannot move a spot. THE POOL IS FROZEN: a change to it (or to
-- the creatures) is a pool v2 that starts on a day number written in Stow.POOL_V2_FROM, at least 14 days after its release.
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("Stow.Data", { "Stow.Core" })
if not Stow.ENABLED then return end

-- The creatures. name: shown as written in every language; game: "lift" or "address"; hint and joke: the English lines
-- (the screens send them through W.L); col: its column on the sheet.
local function C(id, name, rarity, game, hint, joke, col)
	return { id = id, name = name, rarity = rarity, game = game, hint = hint, joke = joke, col = col }
end
Stow.CREATURES = {
	C("s1", "Fizzle", "common", "lift", "Likes thunderstorms. Out all day.", "\"Did someone order a spark?\"", 1),
	C("s2", "Hitch", "common", "lift", "Waits where the roads meet.", "\"Going my way?\"", 2),
	C("s3", "Shortcut", "uncommon", "address", "Knows a quicker way. Always.", "\"Trust me, it's faster.\"", 3),
	C("s4", "Backseat", "common", "address", "Has a map. Has opinions.", "\"You missed the turn.\"", 4),
	C("s5", "Roundabout", "uncommon", "lift", "Goes round and round the hills.", "\"Wheee. Again!\"", 5),
	C("s6", "Detour", "common", "address", "Never takes the straight road.", "\"Scenic route it is.\"", 6),
	C("s7", "Layover", "common", "lift", "Naps wherever it lands.", "\"Five more minutes.\"", 7),
	C("s8", "Jetlag", "rare", "address", "Only out when it should be asleep.", "\"What day is it?\"", 8),
}
Stow.BY_ID = {}
for _, c in ipairs(Stow.CREATURES) do Stow.BY_ID[c.id] = c end

-- The colour a zone gives the game's backdrop (r, g, b), 27 rows.
local DESERT, SNOW, JUNGLE, FOREST, SWAMP, ASH = { 0.72, 0.52, 0.28 }, { 0.62, 0.72, 0.86 }, { 0.16, 0.46, 0.28 },
	{ 0.22, 0.42, 0.30 }, { 0.30, 0.38, 0.26 }, { 0.42, 0.28, 0.26 }
Stow.ZONE_COLOR = {
	["The Barrens"] = DESERT, ["Tanaris"] = DESERT, ["Winterspring"] = SNOW, ["Silithus"] = DESERT, ["Feralas"] = FOREST,
	["Desolace"] = ASH, ["Dustwallow Marsh"] = SWAMP, ["Thousand Needles"] = DESERT, ["Stonetalon Mountains"] = FOREST,
	["Ashenvale"] = FOREST, ["Un'Goro Crater"] = JUNGLE, ["Felwood"] = SWAMP, ["Azshara"] = DESERT,
	["Stranglethorn Vale"] = JUNGLE, ["Hillsbrad Foothills"] = FOREST, ["Eastern Plaguelands"] = ASH,
	["Western Plaguelands"] = ASH, ["Burning Steppes"] = ASH, ["Searing Gorge"] = ASH, ["Badlands"] = DESERT,
	["Swamp of Sorrows"] = SWAMP, ["Blasted Lands"] = ASH, ["Arathi Highlands"] = FOREST, ["The Hinterlands"] = FOREST,
	["Tirisfal Glades"] = SWAMP, ["Silverpine Forest"] = FOREST, ["Mount Hyjal"] = FOREST,
}
local PLAIN = { 0.24, 0.20, 0.40 }
function Stow.ZoneColor(zone)
	local c = Stow.ZONE_COLOR[zone] or PLAIN
	return c[1], c[2], c[3]
end

-- The pool, version 1: 83 spots in 63 rows. A row is one line of the daily draw: a shared place (side "B"), or a Horde
-- place ("H") and its Alliance twin ("A") with the same row id, kind, creatures and job in the draw. The date picks rows
-- and each side reads its own spot of a row, so both sides always get the same creatures, rarity and hours.
-- kind: "zone" (anywhere in the zone counts), "town", "dungeon" (the door). band: the level of the zone it stands in.
-- first: a first-stop row (a low town of the side's own, one common creature every day). guards = false: a town without
-- guards, so it never takes the block's guarded-town slot. who: the creatures' numbers ("35" is s3 and s5).
local function P(kind, row, side, name, band, who, more)
	local p = { kind = kind, row = row, side = side, name = name, band = band, creatures = {}, guards = true }
	for n in who:gmatch("%d") do p.creatures[#p.creatures + 1] = "s" .. n end
	if more then
		for k, v in pairs(more) do p[k] = v end
	end
	return p
end
local function Z(row, name, band, who) return P("zone", row, "B", name, band, who) end
local function N(row, name, band, who, more) return P("town", row, "B", name, band, who, more) end
local function D(row, name, band, who) return P("dungeon", row, "B", name, band, who) end
local function H(row, name, band, who, more) return P("town", row, "H", name, band, who, more) end
local function A(row, name, band, who, more) return P("town", row, "A", name, band, who, more) end
local FIRST, OPEN = { first = true }, { guards = false }

Stow.POOL = {
	-- shared zones: common creatures
	Z("z01", "Ashenvale", "low", "42"), Z("z02", "Stonetalon Mountains", "low", "14"),
	Z("z03", "Hillsbrad Foothills", "low", "27"), Z("z04", "Thousand Needles", "mid", "12"),
	Z("z05", "Desolace", "mid", "167"), Z("z06", "Arathi Highlands", "mid", "12"),
	Z("z07", "Stranglethorn Vale", "mid", "64"), Z("z08", "Dustwallow Marsh", "mid", "61"),
	Z("z09", "Badlands", "mid", "72"), Z("z10", "Swamp of Sorrows", "mid", "64"),
	Z("z11", "Feralas", "mid", "46"), Z("z12", "Tanaris", "mid", "72"),
	Z("z13", "The Hinterlands", "mid", "41"), Z("z14", "Azshara", "high", "67"),
	Z("z15", "Searing Gorge", "high", "17"), Z("z16", "Un'Goro Crater", "high", "64"),
	Z("z17", "Felwood", "high", "46"), Z("z18", "Blasted Lands", "high", "17"),
	Z("z19", "Burning Steppes", "high", "12"), Z("z20", "Western Plaguelands", "high", "24"),
	Z("z21", "Eastern Plaguelands", "high", "26"), Z("z22", "Winterspring", "high", "74"),
	Z("z23", "Silithus", "high", "72"),
	-- neutral towns: uncommon creatures, and the rare one in the six with guards that list it
	N("n01", "Ratchet", "low", "35"), N("n02", "Booty Bay", "mid", "538"), N("n03", "Gadgetzan", "mid", "358"),
	N("n04", "Everlook", "high", "358"), N("n05", "Cenarion Hold", "high", "38"),
	N("n06", "Light's Hope Chapel", "high", "38"), N("n07", "Marshal's Refuge", "high", "5", OPEN),
	N("n08", "Thorium Point", "high", "35", OPEN), N("n09", "Nighthaven", "high", "58"),
	-- dungeon doors both sides use: uncommon creatures
	D("d01", "Blackfathom Deeps", "low", "35"), D("d02", "Uldaman", "mid", "3"), D("d03", "Zul'Farrak", "mid", "3"),
	D("d04", "Sunken Temple", "mid", "35"), D("d05", "Zul'Gurub", "mid", "3"), D("d06", "Dire Maul", "mid", "35"),
	D("d07", "Onyxia's Lair", "mid", "35"), D("d08", "Blackrock Mountain", "high", "35"),
	D("d09", "Scholomance", "high", "35"), D("d10", "Stratholme", "high", "3"), D("d11", "Ahn'Qiraj", "high", "3"),
	-- twin rows: the five first stops
	H("t01", "Crossroads", "low", "2743", FIRST), A("t01", "Sentinel Hill", "low", "2743", FIRST),
	H("t02", "Camp Taurajo", "low", "4765", FIRST), A("t02", "Lakeshire", "low", "4765", FIRST),
	H("t03", "The Sepulcher", "low", "163", FIRST), A("t03", "Auberdine", "low", "163", FIRST),
	H("t04", "Zoram'gar Outpost", "low", "2675", FIRST), A("t04", "Darkshire", "low", "2675", FIRST),
	H("t05", "Tarren Mill", "low", "145", FIRST), A("t05", "Southshore", "low", "145", FIRST),
	-- twin rows: the other towns, and one pair of doors
	H("t06", "Sun Rock Retreat", "low", "53"), A("t06", "Stonetalon Peak", "low", "53"),
	H("t07", "Splintertree Post", "low", "35"), A("t07", "Astranaar", "low", "35"),
	H("t08", "Freewind Post", "mid", "35"), A("t08", "Thalanaar", "mid", "35"),
	H("t09", "Shadowprey Village", "mid", "5"), A("t09", "Nijel's Point", "mid", "5"),
	H("t10", "Hammerfall", "mid", "35"), A("t10", "Refuge Pointe", "mid", "35"),
	H("t11", "Brackenwall Village", "mid", "35"), A("t11", "Theramore", "mid", "35"),
	H("t12", "Camp Mojache", "mid", "53"), A("t12", "Feathermoon Stronghold", "mid", "53"),
	H("t13", "Revantusk Village", "mid", "5"), A("t13", "Aerie Peak", "mid", "5"),
	H("t14", "Valormok", "high", "53"), A("t14", "Talrendis Point", "high", "53"),
	H("t15", "Bloodvenom Post", "high", "3"), A("t15", "Talonbranch Glade", "high", "3"),
	H("t16", "Flame Crest", "high", "35", OPEN), A("t16", "Morgan's Vigil", "high", "35", OPEN),
	H("t17", "Grom'gol", "mid", "35"), A("t17", "Menethil Harbor", "low", "35"),
	H("t18", "Stonard", "mid", "3"), A("t18", "Nethergarde Keep", "high", "3"),
	H("t19", "Kargath", "mid", "35"), A("t19", "Chillwind Camp", "high", "35"),
	P("dungeon", "t20", "H", "Shadowfang Keep", "low", "3"), P("dungeon", "t20", "A", "Gnomeregan", "low", "3"),
}

-- Where Stowaways stands a town when the place table cannot: { continent, x north, y west } in world yards, from the
-- flight masters. For the flight masters' towns this is used only while the place table has no such place; Light's Hope
-- Chapel and Nighthaven always use it (ALWAYS), because the table's map pin is not where their flight masters stand.
Stow.PINS = {
	["Light's Hope Chapel"] = { 0, 2299.3, -5313.9 }, ["Nighthaven"] = { 1, 7793.6, -2403.5 },
	["Sentinel Hill"] = { 0, -10628.9, 1036.7 }, ["Camp Taurajo"] = { 1, -2380.7, -1882.7 },
	["Lakeshire"] = { 0, -9429.1, -2231.4 }, ["The Sepulcher"] = { 0, 478.9, 1536.6 },
	["Zoram'gar Outpost"] = { 1, 3374.7, 997 }, ["Darkshire"] = { 0, -10515.5, -1261.7 },
	["Stonetalon Peak"] = { 1, 2681.1, 1461.7 }, ["Astranaar"] = { 1, 2827.3, -289.2 },
	["Thalanaar"] = { 1, -4491.9, -775.9 }, ["Nijel's Point"] = { 1, 139.2, 1325.8 },
	["Refuge Pointe"] = { 0, -1240.5, -2515.1 }, ["Aerie Peak"] = { 0, 283.7, -2002.8 },
	["Talrendis Point"] = { 1, 2722, -3880.6 }, ["Bloodvenom Post"] = { 1, 5068.4, -337.2 },
	["Talonbranch Glade"] = { 1, 6205.9, -1949.6 }, ["Flame Crest"] = { 0, -7504, -2187.5 },
	["Morgan's Vigil"] = { 0, -8364.6, -2738.4 }, ["Nethergarde Keep"] = { 0, -11112.2, -3435.7 },
	["Chillwind Camp"] = { 0, 931.3, -1430.1 },
}
Stow.ALWAYS = { ["Light's Hope Chapel"] = true, ["Nighthaven"] = true }

Stow.POOL_V2_FROM = nil -- the day number a pool v2 starts (none yet)

-- The timetable numbers (UTC days and hours).
Stow.TIMES = {
	day = 86400,
	commons = 4,        -- common spots all day
	blockHours = 4,     -- the uncommon spots change every blockHours hours
	perBlock = 2,       -- uncommon spots per block
	rareWindow = 3600,  -- seconds of each rare window
	rareGap = 12,       -- hours between the two rare windows
}
Stow.HERE_YARDS = 300  -- a town or door counts within this many yards of its pin (or by its name)
