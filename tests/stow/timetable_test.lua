-- Stowaways' timetable (Stow.Timetable): a pure function of the date and the side. THE FREEZE: three written-down days, both
-- sides. A change to the generator, the pool or the creature table fails here; a new timetable is a pool v2 that starts on a
-- day written in Stow.POOL_V2_FROM (Stow/Data.lua), at least 14 days after its release.
-- lua tests/run.lua "stow timetable"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FROZEN = {
	{ 20820, "H", "u1-1 s3 0-4 Wailing Caverns; u1-2 s5 0-4 Grom'gol; u2-1 s5 4-8 Onyxia's Lair; u2-2 s3 4-8 Stonard; u3-1 s5 8-12 Shadowfang Keep; u3-2 s3 8-12 Gadgetzan; u4-1 s3 12-16 Hammerfall; u4-2 s5 12-16 Razorfen Kraul; u5-1 s5 16-20 Tarren Mill; u5-2 s3 16-20 Blackrock Mountain; u6-1 s5 20-24 Sunken Temple; u6-2 s3 20-24 Revantusk Village; c1 s6 0-24 Burning Steppes; c2 s1 0-24 Dustwallow Marsh; c3 s7 0-24 Stranglethorn Vale; c4 s2 0-24 Azshara; x s4 0-24 Dustwallow Marsh; r s8 2-3 Kargath; r s8 14-15 Kargath" },
	{ 20820, "A", "u1-1 s3 0-4 Light's Hope Chapel; u1-2 s5 0-4 Feathermoon Stronghold; u2-1 s5 4-8 Zul'Gurub; u2-2 s3 4-8 Stratholme; u3-1 s5 8-12 Menethil Harbor; u3-2 s3 8-12 Gadgetzan; u4-1 s3 12-16 Blackrock Mountain; u4-2 s5 12-16 Southshore; u5-1 s5 16-20 Sunken Temple; u5-2 s3 16-20 Thorium Point; u6-1 s5 20-24 Ratchet; u6-2 s3 20-24 Dire Maul; c1 s6 0-24 Burning Steppes; c2 s1 0-24 Desolace; c3 s7 0-24 Dustwallow Marsh; c4 s2 0-24 Searing Gorge; x s4 0-24 Desolace; r s8 2-3 Zul'Farrak; r s8 14-15 Zul'Farrak" },
	{ 21000, "H", "u1-1 s3 0-4 Crossroads; u1-2 s5 0-4 Booty Bay; u2-1 s3 4-8 Razorfen Kraul; u2-2 s5 4-8 Kargath; u3-1 s5 8-12 Zul'Gurub; u3-2 s3 8-12 Sun Rock Retreat; u4-1 s3 12-16 Valormok; u4-2 s5 12-16 Shadowprey Village; u5-1 s3 16-20 Camp Mojache; u5-2 s5 16-20 Ratchet; u6-1 s3 20-24 Scholomance; u6-2 s5 20-24 Stonard; c1 s4 0-24 Silithus; c2 s2 0-24 Hillsbrad Foothills; c3 s1 0-24 Feralas; c4 s6 0-24 Arathi Highlands; x s7 0-24 Hillsbrad Foothills; r s8 3-4 Onyxia's Lair; r s8 15-16 Onyxia's Lair" },
	{ 21000, "A", "u1-1 s3 0-4 Maraudon; u1-2 s5 0-4 Sunken Temple; u2-1 s3 4-8 Zul'Farrak; u2-2 s5 4-8 Blackrock Mountain; u3-1 s5 8-12 Menethil Harbor; u3-2 s3 8-12 Marshal's Refuge; u4-1 s3 12-16 Nighthaven; u4-2 s5 12-16 Everlook; u5-1 s3 16-20 Auberdine; u5-2 s5 16-20 Uldaman; u6-1 s3 20-24 Ratchet; u6-2 s5 20-24 Feathermoon Stronghold; c1 s4 0-24 Feralas; c2 s2 0-24 Azshara; c3 s1 0-24 Badlands; c4 s6 0-24 Silithus; x s7 0-24 Azshara; r s8 3-4 Ahn'Qiraj; r s8 15-16 Ahn'Qiraj" },
	{ 21500, "H", "u1-1 s5 0-4 Razorfen Downs; u1-2 s3 0-4 Freewind Post; u2-1 s3 4-8 Marshal's Refuge; u2-2 s5 4-8 Crossroads; u3-1 s5 8-12 Onyxia's Lair; u3-2 s3 8-12 Wailing Caverns; u4-1 s5 12-16 Shadowprey Village; u4-2 s3 12-16 Scarlet Monastery; u5-1 s3 16-20 Gadgetzan; u5-2 s5 16-20 Scholomance; u6-1 s3 20-24 Dire Maul; u6-2 s5 20-24 Splintertree Post; c1 s4 0-24 Swamp of Sorrows; c2 s1 0-24 Felwood; c3 s6 0-24 The Hinterlands; c4 s7 0-24 Badlands; x s2 0-24 Swamp of Sorrows; r s8 3-4 Camp Mojache; r s8 15-16 Camp Mojache" },
	{ 21500, "A", "u1-1 s5 0-4 Light's Hope Chapel; u1-2 s3 0-4 Cenarion Hold; u2-1 s3 4-8 Ratchet; u2-2 s5 4-8 Southshore; u3-1 s5 8-12 Scholomance; u3-2 s3 8-12 Sunken Temple; u4-1 s5 12-16 Theramore; u4-2 s3 12-16 Zul'Farrak; u5-1 s3 16-20 Thorium Point; u5-2 s5 16-20 Dire Maul; u6-1 s3 20-24 Ahn'Qiraj; u6-2 s5 20-24 Everlook; c1 s4 0-24 Swamp of Sorrows; c2 s1 0-24 Stonetalon Mountains; c3 s6 0-24 Stranglethorn Vale; c4 s7 0-24 Tanaris; x s2 0-24 Swamp of Sorrows; r s8 3-4 Nighthaven; r s8 15-16 Nighthaven" },
}

local function written(t)
	local out = {}
	for _, s in ipairs(t.slots) do
		out[#out + 1] = ("%s %s %d-%d %s"):format(s.id, s.creature, (s.from - t.day * 86400) / 3600, (s.to - t.day * 86400) / 3600, s.place)
	end
	return table.concat(out, "; ")
end

-- creatures, rarities and hours, without the places
local function shared(t)
	local out = {}
	for _, s in ipairs(t.slots) do
		out[#out + 1] = table.concat({ s.id, s.creature, s.rarity, s.from, s.to, tostring(s.after), tostring(s.surprise) }, " ")
	end
	return table.concat(out, "; ")
end

test("stow timetable: the three frozen days, both sides", function()
	local w = T.newWorld()
	local S = T.rider(w).W.Stow
	for _, row in ipairs(FROZEN) do
		eq(written(S.Spots(row[1], row[2])), row[3], "day " .. row[1] .. " " .. row[2])
	end
	eq(S.POOL_V2_FROM, nil, "no pool v2 yet")
	T.clean(w)
end)

test("stow timetable: the day is the server clock in whole UTC days", function()
	local w = T.newWorld()
	local S = T.rider(w).W.Stow
	eq(S.Day(86400 * 20820), 20820, "midnight")
	eq(S.Day(86400 * 20821 - 1), 20820, "a second before the next")
	eq(S.Day(nil), nil, "no clock")
	eq(S.Spots(20820, "x"), nil, "no side")
	eq(S.Spots(nil, "H"), nil, "no day")
	T.clean(w)
end)

test("stow timetable: realm, language and faction change no creature or hour, and the game's random numbers are not touched", function()
	local w = T.newWorld()
	local a = T.rider(w, T.TESTCHAR, { faction = "Horde", realm = "Stitches" }).W.Stow
	local b = T.rider(w, T.ANA, { faction = "Alliance", realm = "Living Flame", locale = "deDE", languageOn = true }).W.Stow
	for _, day in ipairs({ 20820, 20833, 21000 }) do
		eq(written(a.Spots(day, "H")), written(b.Spots(day, "H")), "the same day, the same side")
		eq(shared(a.Spots(day, "H")), shared(b.Spots(day, "A")), "both sides: the same creatures at the same hours")
		ok(written(a.Spots(day, "H")) ~= written(a.Spots(day, "A")), "but their own places")
	end
	math.randomseed(7)
	local want = { math.random(), math.random() }
	math.randomseed(7)
	local first = math.random()
	local keep = math.random
	math.random = function() error("Stowaways used math.random") end
	local okc, err = pcall(function() a.Spots(20820, "H") a.NewGame("lift", "rare", 3):tick(0.2) a.NewGame("address", "rare", 3) end)
	math.random = keep
	ok(okc, tostring(err))
	eq(first, want[1], "the first number")
	eq(math.random(), want[2], "the next one is the same as with no timetable in between")
	T.clean(w)
end)

test("stow timetable: the open slots follow the clock, the rare one for two hours a day", function()
	local w = T.newWorld()
	local S = T.rider(w).W.Stow
	local t, rare = S.Spots(20820, "H"), 0
	for h = 0, 23 do
		local open = S.Open(t, 20820 * 86400 + h * 3600)
		local n, r = 0, 0
		for _, s in ipairs(open) do
			n = n + 1
			if s.id == "r" then r = r + 1 end
		end
		eq(n - r, 7, "hour " .. h .. ": 4 common, the surprise, 2 uncommon")
		rare = rare + r
	end
	eq(rare, 2, "two rare windows of an hour")
	T.clean(w)
end)
