-- Module: Stow.Data
-- Purpose: Stowaways' data: the eight creatures, the zone colour table, the frozen place pool (v1) with each place's side
--   and the reason for it, and the numbers of the daily timetable.
-- API: Stow.CREATURES, Stow.BY_ID, Stow.ZONE_COLOR, Stow.ZoneColor, Stow.POOL, Stow.POOL_V2_FROM, Stow.TIMES, Stow.HERE_YARDS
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

-- The creatures. name: shown as written in every language; game: "lift" or "address"; words: the habitat words that tilt
-- where it turns up; hint and joke: the English lines (the screens send them through W.L); col: its column on the sheet.
local function C(id, name, rarity, game, words, hint, joke, col)
	return { id = id, name = name, rarity = rarity, game = game, words = words, hint = hint, joke = joke, col = col }
end
Stow.CREATURES = {
	C("s1", "Fizzle", "common", "lift", { "storms", "highlands" }, "Likes thunderstorms. Out all day.", "\"Did someone order a spark?\"", 1),
	C("s2", "Hitch", "common", "lift", { "roads", "crossroads" }, "Waits where the roads meet.", "\"Going my way?\"", 2),
	C("s3", "Shortcut", "uncommon", "address", { "towns", "doors" }, "Knows a quicker way. Always.", "\"Trust me, it's faster.\"", 3),
	C("s4", "Backseat", "common", "address", { "forests", "roads" }, "Has a map. Has opinions.", "\"You missed the turn.\"", 4),
	C("s5", "Roundabout", "uncommon", "lift", { "hills", "coasts" }, "Goes round and round the hills.", "\"Wheee. Again!\"", 5),
	C("s6", "Detour", "common", "address", { "swamps", "jungles" }, "Never takes the straight road.", "\"Scenic route it is.\"", 6),
	C("s7", "Layover", "common", "lift", { "deserts", "towns" }, "Naps wherever it lands.", "\"Five more minutes.\"", 7),
	C("s8", "Jetlag", "rare", "address", { "snow", "far" }, "Only out when it should be asleep.", "\"What day is it?\"", 8),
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

-- The pool, version 1. side: "H" Horde only, "A" Alliance only, "B" both. why: the one-word reason. words: the habitat
-- words. near: the sides for which it is within 1,500 yards of one of their own capitals (the rare one never goes there).
-- kind "zone" carries the common spots; "town" and "dungeon" carry the uncommon and rare ones.
local function P(kind, name, side, why, words, near)
	return { kind = kind, name = name, side = side, why = why, words = words, near = near }
end
local function Z(name, side, why, ...) return P("zone", name, side, why, { ... }) end
local function T(name, side, why, ...) return P("town", name, side, why, { "towns", ... }) end
local function D(name, side, why, ...) return P("dungeon", name, side, why, { "doors", ... }) end

Stow.POOL = {
	-- zones (anywhere in the zone counts)
	Z("The Barrens", "H", "home", "roads", "deserts"),
	Z("Tanaris", "B", "contested", "deserts"),
	Z("Winterspring", "B", "contested", "snow", "far"),
	Z("Silithus", "B", "contested", "deserts", "far"),
	Z("Feralas", "B", "contested", "forests", "coasts", "jungles"),
	Z("Desolace", "B", "contested", "deserts", "roads"),
	Z("Dustwallow Marsh", "B", "contested", "swamps", "coasts", "storms"),
	Z("Thousand Needles", "B", "contested", "highlands", "deserts"),
	Z("Stonetalon Mountains", "B", "contested", "hills", "highlands", "forests"),
	Z("Ashenvale", "B", "contested", "forests", "roads"),
	Z("Un'Goro Crater", "B", "contested", "jungles", "far"),
	Z("Felwood", "B", "contested", "forests"),
	Z("Azshara", "B", "contested", "coasts", "far", "storms"),
	Z("Stranglethorn Vale", "B", "contested", "jungles", "coasts"),
	Z("Hillsbrad Foothills", "B", "contested", "hills", "coasts", "roads"),
	Z("Eastern Plaguelands", "B", "contested", "far"),
	Z("Western Plaguelands", "B", "contested", "hills"),
	Z("Burning Steppes", "B", "contested", "highlands", "storms"),
	Z("Searing Gorge", "B", "contested", "highlands", "hills"),
	Z("Badlands", "B", "contested", "deserts", "highlands"),
	Z("Swamp of Sorrows", "B", "contested", "swamps"),
	Z("Blasted Lands", "B", "contested", "storms", "far", "deserts"),
	Z("Arathi Highlands", "B", "contested", "highlands", "crossroads", "hills"),
	Z("The Hinterlands", "B", "contested", "hills", "forests", "far"),
	Z("Tirisfal Glades", "H", "home", "forests"),
	Z("Silverpine Forest", "H", "home", "forests", "coasts"),
	-- neutral towns (flight masters or welcome for both)
	T("Gadgetzan", "B", "neutral", "deserts"),
	T("Booty Bay", "B", "neutral", "coasts", "jungles"),
	T("Everlook", "B", "neutral", "snow", "far"),
	T("Ratchet", "B", "neutral", "coasts", "roads"),
	T("Cenarion Hold", "B", "neutral", "deserts", "far"),
	T("Light's Hope Chapel", "B", "neutral", "far"),
	T("Marshal's Refuge", "B", "neutral", "jungles", "far"),
	T("Thorium Point", "B", "neutral", "highlands"),
	T("Nighthaven", "B", "neutral", "forests", "snow"),
	-- Horde towns
	T("Crossroads", "H", "Horde", "crossroads", "roads"),
	T("Camp Mojache", "H", "Horde", "forests"),
	T("Brackenwall Village", "H", "Horde", "swamps"),
	T("Splintertree Post", "H", "Horde", "forests", "roads"),
	T("Sun Rock Retreat", "H", "Horde", "hills"),
	T("Shadowprey Village", "H", "Horde", "coasts"),
	T("Freewind Post", "H", "Horde", "highlands"),
	T("Valormok", "H", "Horde", "coasts", "far"),
	T("Grom'gol", "H", "Horde", "jungles", "coasts"),
	T("Tarren Mill", "H", "Horde", "hills"),
	T("Kargath", "H", "Horde", "deserts", "highlands"),
	T("Stonard", "H", "Horde", "swamps"),
	T("Hammerfall", "H", "Horde", "highlands", "crossroads"),
	T("Revantusk Village", "H", "Horde", "coasts", "forests"),
	-- Alliance towns
	T("Feathermoon Stronghold", "A", "Alliance", "coasts", "forests"),
	T("Theramore", "A", "Alliance", "coasts", "swamps"),
	T("Auberdine", "A", "Alliance", "coasts", "forests"),
	T("Southshore", "A", "Alliance", "coasts", "hills"),
	T("Menethil Harbor", "A", "Alliance", "coasts", "swamps"),
	-- dungeon and raid doors
	D("Blackrock Mountain", "B", "contested", "highlands", "storms"),
	D("Zul'Farrak", "B", "contested", "deserts"),
	D("Dire Maul", "B", "contested", "forests"),
	D("Maraudon", "B", "contested", "deserts", "hills"),
	D("Scarlet Monastery", "H", "Tirisfal", "forests"),
	D("Razorfen Kraul", "H", "Barrens", "deserts"),
	D("Razorfen Downs", "H", "Barrens", "deserts"),
	D("Wailing Caverns", "H", "Barrens", "jungles", "swamps"),
	D("Stratholme", "B", "contested", "far"),
	D("Scholomance", "B", "contested", "hills"),
	D("Uldaman", "B", "contested", "deserts", "highlands"),
	D("Sunken Temple", "B", "contested", "swamps", "jungles"),
	D("Shadowfang Keep", "H", "Silverpine", "forests", "storms"),
	D("Gnomeregan", "A", "Dun Morogh", "snow"),
	D("Blackfathom Deeps", "B", "contested", "coasts"),
	D("Zul'Gurub", "B", "contested", "jungles"),
	D("Onyxia's Lair", "B", "contested", "swamps", "storms"),
	D("Ahn'Qiraj", "B", "contested", "deserts", "far"),
}
-- (near: hand-checked against the flight masters, within 1,500 yards of that side's own capital; fairness_test measures it)
Stow.NEAR = { ["Menethil Harbor"] = "A" }
for _, p in ipairs(Stow.POOL) do p.near = Stow.NEAR[p.name] or "" end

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
