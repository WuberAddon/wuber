-- Stowaways' timetable (Stow.Timetable): a pure function of the date and the side. THE FREEZE: three written-down days, both
-- sides. A change to the generator, the pool or the creature table fails here; after the release a new timetable is a pool v2
-- that starts on a day written in Stow.POOL_V2_FROM (Stow/Data.lua), at least 14 days after its release. The days were
-- recorded again once, before the release, with the 2.7.0 pool of rows.
-- lua tests/run.lua "stow timetable"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FROZEN = {
	{ 20820, "H", "u1-1 s5 0-4 Freewind Post; u1-2 s3 0-4 Brackenwall Village; u2-1 s5 4-8 Splintertree Post; u2-2 s3 4-8 Sun Rock Retreat; u3-1 s5 8-12 Ratchet; u3-2 s3 8-12 Gadgetzan; u4-1 s5 12-16 Everlook; u4-2 s3 12-16 Shadowfang Keep; u5-1 s3 16-20 Kargath; u5-2 s5 16-20 Flame Crest; u6-1 s3 20-24 Light's Hope Chapel; u6-2 s5 20-24 Revantusk Village; c1 s1 0-24 The Sepulcher; c2 s6 0-24 Feralas; c3 s4 0-24 Winterspring; c4 s7 0-24 Azshara; x s2 0-24 Azshara; r s8 8-9 Booty Bay; r s8 20-21 Booty Bay" },
	{ 20820, "A", "u1-1 s5 0-4 Thalanaar; u1-2 s3 0-4 Theramore; u2-1 s5 4-8 Astranaar; u2-2 s3 4-8 Stonetalon Peak; u3-1 s5 8-12 Ratchet; u3-2 s3 8-12 Gadgetzan; u4-1 s5 12-16 Everlook; u4-2 s3 12-16 Gnomeregan; u5-1 s3 16-20 Chillwind Camp; u5-2 s5 16-20 Morgan's Vigil; u6-1 s3 20-24 Light's Hope Chapel; u6-2 s5 20-24 Aerie Peak; c1 s1 0-24 Auberdine; c2 s6 0-24 Feralas; c3 s4 0-24 Winterspring; c4 s7 0-24 Azshara; x s2 0-24 Azshara; r s8 8-9 Booty Bay; r s8 20-21 Booty Bay" },
	{ 21000, "H", "u1-1 s3 0-4 Stonard; u1-2 s5 0-4 Brackenwall Village; u2-1 s3 4-8 Cenarion Hold; u2-2 s5 4-8 Sunken Temple; u3-1 s5 8-12 Valormok; u3-2 s3 8-12 Blackrock Mountain; u4-1 s5 12-16 Gadgetzan; u4-2 s3 12-16 Thorium Point; u5-1 s5 16-20 Tarren Mill; u5-2 s3 16-20 Dire Maul; u6-1 s5 20-24 Sun Rock Retreat; u6-2 s3 20-24 Light's Hope Chapel; c1 s7 0-24 Crossroads; c2 s6 0-24 Stranglethorn Vale; c3 s4 0-24 Un'Goro Crater; c4 s1 0-24 Dustwallow Marsh; x s2 0-24 Un'Goro Crater; r s8 4-5 Booty Bay; r s8 16-17 Booty Bay" },
	{ 21000, "A", "u1-1 s3 0-4 Nethergarde Keep; u1-2 s5 0-4 Theramore; u2-1 s3 4-8 Cenarion Hold; u2-2 s5 4-8 Sunken Temple; u3-1 s5 8-12 Talrendis Point; u3-2 s3 8-12 Blackrock Mountain; u4-1 s5 12-16 Gadgetzan; u4-2 s3 12-16 Thorium Point; u5-1 s5 16-20 Southshore; u5-2 s3 16-20 Dire Maul; u6-1 s5 20-24 Stonetalon Peak; u6-2 s3 20-24 Light's Hope Chapel; c1 s7 0-24 Sentinel Hill; c2 s6 0-24 Stranglethorn Vale; c3 s4 0-24 Un'Goro Crater; c4 s1 0-24 Dustwallow Marsh; x s2 0-24 Un'Goro Crater; r s8 4-5 Booty Bay; r s8 16-17 Booty Bay" },
	{ 21500, "H", "u1-1 s3 0-4 Grom'gol; u1-2 s5 0-4 Freewind Post; u2-1 s5 4-8 Shadowprey Village; u2-2 s3 4-8 Valormok; u3-1 s5 8-12 Brackenwall Village; u3-2 s3 8-12 Sunken Temple; u4-1 s3 12-16 Stonard; u4-2 s5 12-16 Camp Taurajo; u5-1 s3 16-20 Hammerfall; u5-2 s5 16-20 Flame Crest; u6-1 s3 20-24 Booty Bay; u6-2 s5 20-24 Marshal's Refuge; c1 s7 0-24 Zoram'gar Outpost; c2 s1 0-24 Desolace; c3 s6 0-24 Eastern Plaguelands; c4 s4 0-24 Un'Goro Crater; x s2 0-24 Eastern Plaguelands; r s8 5-6 Everlook; r s8 17-18 Everlook" },
	{ 21500, "A", "u1-1 s3 0-4 Menethil Harbor; u1-2 s5 0-4 Thalanaar; u2-1 s5 4-8 Nijel's Point; u2-2 s3 4-8 Talrendis Point; u3-1 s5 8-12 Theramore; u3-2 s3 8-12 Sunken Temple; u4-1 s3 12-16 Nethergarde Keep; u4-2 s5 12-16 Lakeshire; u5-1 s3 16-20 Refuge Pointe; u5-2 s5 16-20 Morgan's Vigil; u6-1 s3 20-24 Booty Bay; u6-2 s5 20-24 Marshal's Refuge; c1 s7 0-24 Darkshire; c2 s1 0-24 Desolace; c3 s6 0-24 Eastern Plaguelands; c4 s4 0-24 Un'Goro Crater; x s2 0-24 Eastern Plaguelands; r s8 5-6 Everlook; r s8 17-18 Everlook" },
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
