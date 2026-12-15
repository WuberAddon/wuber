-- Module: Stow.Data
-- Purpose: Stowaways' data: the eight creatures, the zone colour table, the frozen pool (v1: rows of spots, a spot per side),
--   the two positions the place table has wrong, and the numbers of the daily timetable.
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
-- (2.7.0 is not released yet, so the pool was cut again in place before it: capitals and served places only. No saved
-- value holds a pool version or a row: a saved pickup is "day:slot" and the Passenger list keeps the place's name as text.)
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

-- The colour a zone gives the game's backdrop (r, g, b), 32 rows (the 27 zones, and the five a capital stands in).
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
	-- the zones the capitals stand in (the game's backdrop of a capital's spot)
	["Durotar"] = DESERT, ["Mulgore"] = FOREST, ["Elwynn Forest"] = FOREST, ["Dun Morogh"] = SNOW, ["Teldrassil"] = FOREST,
}
local PLAIN = { 0.24, 0.20, 0.40 }
function Stow.ZoneColor(zone)
	local c = Stow.ZONE_COLOR[zone] or PLAIN
	return c[1], c[2], c[3]
end

-- The pool, version 1 (cut again on 15 Dec, before 2.7.0's release): 32 spots in 29 rows. A row is one line of the daily draw:
-- a shared place (side "B"), or a Horde capital ("H") and its Alliance twin ("A") with the same row id, kind and creatures.
-- The date picks rows and each side reads its own spot of a row, so both sides always get the same creatures, rarity and
-- hours. At least half of a day's spots are in the player's own capitals (Stow.TIMES.cityBoth, Stow.Spots); the rest are
-- places drivers really offer: only places of the place table that a 2.6.5 copy already knew (never a flight master's town
-- that came with 2.7.0), neutral ones (so no side has a town the other lacks), and only those that the demand lines in the
-- repository name (docs/corpus-270, the chat gauntlet) or that are one of the six guarded towns the rare creature needs.
-- kind: "city" (the side's own capital: anywhere in it counts), "zone" (anywhere in the zone counts), "town", "dungeon" (the
-- door). band: the level of the zone it stands in. guards: false for a town without guards (none left in the pool; the
-- rare creature and a capital's slot ask for it). who: the creatures' numbers ("35" is s3 and s5).
local function P(kind, row, side, name, band, who, more)
	local p = { kind = kind, row = row, side = side, name = name, band = band, creatures = {}, guards = true }
	for n in who:gmatch("%d") do p.creatures[#p.creatures + 1] = "s" .. n end
	if more then
		for k, v in pairs(more) do p[k] = v end
	end
	return p
end
local function Z(row, name, band, who) return P("zone", row, "B", name, band, who) end
local function N(row, name, band, who) return P("town", row, "B", name, band, who) end
local function D(row, name, band, who) return P("dungeon", row, "B", name, band, who) end
local function K(row, side, name, who) return P("city", row, side, name, "low", who) end

Stow.POOL = {
	-- each side's own capitals (twin rows): every creature but the rare one
	K("k1", "H", "Orgrimmar", "1234567"), K("k1", "A", "Stormwind", "1234567"),
	K("k2", "H", "Undercity", "1234567"), K("k2", "A", "Ironforge", "1234567"),
	K("k3", "H", "Thunder Bluff", "1234567"), K("k3", "A", "Darnassus", "1234567"),
	-- shared zones: common creatures
	Z("z01", "Desolace", "mid", "167"), Z("z02", "Stranglethorn Vale", "mid", "624"),
	Z("z03", "Badlands", "mid", "712"), Z("z04", "Swamp of Sorrows", "mid", "647"),
	Z("z05", "Tanaris", "mid", "1274"), Z("z06", "Searing Gorge", "high", "174"),
	Z("z07", "Felwood", "high", "462"), Z("z08", "Eastern Plaguelands", "high", "261"),
	Z("z09", "Winterspring", "high", "746"), Z("z10", "Silithus", "high", "721"),
	-- neutral towns (all with guards): uncommon creatures, and the rare one in the six that list it
	N("n01", "Ratchet", "low", "35"), N("n02", "Booty Bay", "mid", "538"), N("n03", "Gadgetzan", "mid", "358"),
	N("n04", "Everlook", "high", "358"), N("n05", "Cenarion Hold", "high", "38"),
	N("n06", "Light's Hope Chapel", "high", "38"), N("n07", "Nighthaven", "high", "58"),
	-- dungeon doors both sides use: uncommon creatures
	D("d01", "Uldaman", "mid", "3"), D("d02", "Zul'Farrak", "mid", "3"), D("d03", "Zul'Gurub", "mid", "3"),
	D("d04", "Dire Maul", "mid", "35"), D("d05", "Maraudon", "mid", "35"), D("d06", "Onyxia's Lair", "mid", "35"),
	D("d07", "Blackrock Mountain", "high", "35"), D("d08", "Stratholme", "high", "3"), D("d09", "Ahn'Qiraj", "high", "3"),
}

-- Where Stowaways stands a town when the place table's map pin is not where its flight masters stand: { continent, x north,
-- y west } in world yards, from the flight masters. Light's Hope Chapel and Nighthaven always use it (ALWAYS).
Stow.PINS = {
	["Light's Hope Chapel"] = { 0, 2299.3, -5313.9 }, ["Nighthaven"] = { 1, 7793.6, -2403.5 },
}
Stow.ALWAYS = { ["Light's Hope Chapel"] = true, ["Nighthaven"] = true }

Stow.POOL_V2_FROM = nil -- the day number a pool v2 starts (none yet)

-- The timetable numbers (UTC days and hours).
Stow.TIMES = {
	day = 86400,
	commons = 4,        -- common spots all day
	blockHours = 4,     -- the uncommon spots change every blockHours hours
	perBlock = 2,       -- uncommon spots per block
	cityBoth = 3,       -- blocks (of six) whose second uncommon spot is in a capital too: with the first stop and the six first
	                    -- uncommon spots that is 10 of a day's 19 spots in the side's own capitals, never fewer than half
	rareWindow = 3600,  -- seconds of each rare window
	rareGap = 12,       -- hours between the two rare windows
}
Stow.HERE_YARDS = 300  -- a town or door counts within this many yards of its pin (or by its name)
