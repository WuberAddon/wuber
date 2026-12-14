-- Stowaways spots for Wuber 2.7.0: a PROPOSAL for pool v1 (job 5277, 14 Dec 2026). Data only; nothing here is built.
-- The words (the reason lines) are proposals: they need the maintainer's yes and nine languages before a player sees them.
-- Read with (a local file) (the rules, the fairness proof, what was left out and why).
--
-- 83 spots in 63 rows. A row is one line of the daily draw. A shared row ("B") is one place for both factions.
-- A twin row is two places, one Horde ("H") and one Alliance ("A"), with the same row id, the same kind, the same
-- creatures and the same job in the draw. The date picks ROWS; each faction reads its own spot of the row. So both
-- factions always get the same number of spots, the same creatures, the same rarity and the same hours.
-- Per faction: 63 spots (43 shared + 20 of its own): 23 zones, 28 towns, 12 dungeon doors.
--
-- Fields of a spot:
--   id        its own id ("z04", "n02", "d07", "t01h", "t01a")
--   row       the row it belongs to (twins share it)
--   faction   "H" Horde only, "A" Alliance only, "B" both
--   place     the place's name, exactly as Wuber's place list writes it (W.PLACES on the flight places branch,
--             claude/266-flight-places; W.ExactPlace(place) finds it). The game position always comes from there.
--   kind      "zone" (anywhere in the zone counts), "town" or "dungeon" (the door; within Stow.HERE_YARDS or by name)
--   band      "low", "mid" or "high": the level of the zone it stands in (classic zone levels, see the document;
--             Wuber's files hold no level numbers, so this is the one field not taken from Wuber's own data)
--   first     true: a "first stop" row (slot c1: a low town of the player's own faction, every day)
--   cont      0 Eastern Kingdoms, 1 Kalimdor (as W.TAXI)
--   x, y      world yards (x north, y west, as W.TAXI). For paper and tests only: distance sums without a game.
--   pin       where x, y came from: "taxi" = exact, the flight master(s) in W.TAXI named in taxi = { ids }
--             (two ids: the middle of the Horde and the Alliance flight master); "hand" = approximate, the hand table
--             in tests/stow/fairness_test.lua of the core job
--   map, mx, my   Wuber's own map pin for the place (uiMapID and 0..1), where W.PLACES has one. The flight masters' new
--             towns have none (no map id is guessed).
--   creatures who can turn up there (s1 Fizzle, s2 Hitch, s3 Shortcut, s4 Backseat, s5 Roundabout, s6 Detour,
--             s7 Layover, s8 Jetlag). The same list for both twins of a row.
--   reason    one line for the spot row or the stage; %s is the creature's name. Written to fit every creature listed.
--
-- The slots of a day (the full rules are in the document):
--   c1        a common creature at a "first" row (the player's own low town), all day
--   c2        a common creature at a zone row with band "low" or "mid", all day
--   c3        a common creature at a zone row with band "high", all day
--   c4        a common creature at any zone row, all day
--   x         the surprise: the fifth common creature, at the spot of one of c1..c4, shown after that pickup
--   u<b>-1    an uncommon creature at a town row (shared or twin), for 4-hour block b = 1..6
--   u<b>-2    the other uncommon creature at any town or dungeon row, same block
--   r         Jetlag at a shared town row that lists s8, two one-hour windows 12 hours apart
-- A slot takes a row that lists its creature and is not used yet that day.
return {
	version = 1,
	rows = 63,
	slots = {
		c1 = { rarity = "common", kinds = { "town" }, first = true },
		c2 = { rarity = "common", kinds = { "zone" }, bands = { "low", "mid" } },
		c3 = { rarity = "common", kinds = { "zone" }, bands = { "high" } },
		c4 = { rarity = "common", kinds = { "zone" } },
		x = { rarity = "common", at = { "c1", "c2", "c3", "c4" } },
		u1 = { rarity = "uncommon", kinds = { "town" } },
		u2 = { rarity = "uncommon", kinds = { "town", "dungeon" } },
		r = { rarity = "rare", kinds = { "town" }, shared = true },
	},
	spots = {
	-- Shared zones: anywhere in the zone counts. Common creatures only.
	{ id = "z01", row = "z01", faction = "B", place = "Ashenvale", kind = "zone", band = "low", cont = 1, x = 2500, y = -900, pin = "hand", map = 1440, mx = 0.5, my = 0.5, creatures = { "s4", "s2" },
		reason = "%s is somewhere along the long road through Ashenvale. It is a very long road." },
	{ id = "z02", row = "z02", faction = "B", place = "Stonetalon Mountains", kind = "zone", band = "low", cont = 1, x = 1300, y = 700, pin = "hand", map = 1442, mx = 0.5, my = 0.5, creatures = { "s1", "s4" },
		reason = "%s went up Stonetalon for the view and can't find the road back down." },
	{ id = "z03", row = "z03", faction = "B", place = "Hillsbrad Foothills", kind = "zone", band = "low", cont = 0, x = -700, y = -500, pin = "hand", map = 1424, mx = 0.5, my = 0.5, creatures = { "s2", "s7" },
		reason = "%s is out in the Hillsbrad fields, where a cart always comes by sooner or later." },
	{ id = "z04", row = "z04", faction = "B", place = "Thousand Needles", kind = "zone", band = "mid", cont = 1, x = -5300, y = -2000, pin = "hand", map = 1441, mx = 0.5, my = 0.5, creatures = { "s1", "s2" },
		reason = "%s is on top of one of the Needles, waiting for somebody to give it a lift down." },
	{ id = "z05", row = "z05", faction = "B", place = "Desolace", kind = "zone", band = "mid", cont = 1, x = -900, y = 1800, pin = "hand", map = 1443, mx = 0.5, my = 0.5, creatures = { "s1", "s6", "s7" },
		reason = "%s is in Desolace, where the sky rumbles all day and nobody comes on purpose." },
	{ id = "z06", row = "z06", faction = "B", place = "Arathi Highlands", kind = "zone", band = "mid", cont = 0, x = -1300, y = -2600, pin = "hand", map = 1417, mx = 0.5, my = 0.5, creatures = { "s1", "s2" },
		reason = "%s is up in the Arathi Highlands, where the roads cross and the wind never stops." },
	{ id = "z07", row = "z07", faction = "B", place = "Stranglethorn Vale", kind = "zone", band = "mid", cont = 0, x = -12500, y = -100, pin = "hand", map = 1434, mx = 0.5, my = 0.5, creatures = { "s6", "s4" },
		reason = "%s is in Stranglethorn: one road, a hundred side paths, and it has tried them all." },
	{ id = "z08", row = "z08", faction = "B", place = "Dustwallow Marsh", kind = "zone", band = "mid", cont = 1, x = -3500, y = -3700, pin = "hand", map = 1445, mx = 0.5, my = 0.5, creatures = { "s6", "s1" },
		reason = "%s is in Dustwallow Marsh. The road sank years ago, which suits it fine." },
	{ id = "z09", row = "z09", faction = "B", place = "Badlands", kind = "zone", band = "mid", cont = 0, x = -6700, y = -3300, pin = "hand", map = 1418, mx = 0.5, my = 0.5, creatures = { "s7", "s2" },
		reason = "%s is in the Badlands, where the next ride is always a long wait away." },
	{ id = "z10", row = "z10", faction = "B", place = "Swamp of Sorrows", kind = "zone", band = "mid", cont = 0, x = -10300, y = -3300, pin = "hand", map = 1435, mx = 0.5, my = 0.5, creatures = { "s6", "s4" },
		reason = "%s is in the Swamp of Sorrows. The map said it was dry land." },
	{ id = "z11", row = "z11", faction = "B", place = "Feralas", kind = "zone", band = "mid", cont = 1, x = -4600, y = 1500, pin = "hand", map = 1444, mx = 0.5, my = 0.5, creatures = { "s4", "s6" },
		reason = "%s is deep in Feralas, sure the road was right behind that big tree." },
	{ id = "z12", row = "z12", faction = "B", place = "Tanaris", kind = "zone", band = "mid", cont = 1, x = -7600, y = -3900, pin = "hand", map = 1446, mx = 0.5, my = 0.5, creatures = { "s7", "s2" },
		reason = "%s is out on the warm sand of Tanaris. Nothing passes. It doesn't mind." },
	{ id = "z13", row = "z13", faction = "B", place = "The Hinterlands", kind = "zone", band = "mid", cont = 0, x = 100, y = -3300, pin = "hand", map = 1425, mx = 0.5, my = 0.5, creatures = { "s4", "s1" },
		reason = "%s is up in the Hinterlands, where the paths wind and the clouds sit low." },
	{ id = "z14", row = "z14", faction = "B", place = "Azshara", kind = "zone", band = "high", cont = 1, x = 3500, y = -5200, pin = "hand", map = 1447, mx = 0.5, my = 0.5, creatures = { "s6", "s7" },
		reason = "%s took the cliff path in Azshara and ended up on a beach. Good beach." },
	{ id = "z15", row = "z15", faction = "B", place = "Searing Gorge", kind = "zone", band = "high", cont = 0, x = -6800, y = -1200, pin = "hand", map = 1427, mx = 0.5, my = 0.5, creatures = { "s1", "s7" },
		reason = "%s is in the Searing Gorge. Sparks everywhere, and the ground is lovely and warm." },
	{ id = "z16", row = "z16", faction = "B", place = "Un'Goro Crater", kind = "zone", band = "high", cont = 1, x = -6900, y = -1500, pin = "hand", map = 1449, mx = 0.5, my = 0.5, creatures = { "s6", "s4" },
		reason = "%s is in Un'Goro Crater. Every path here was made by something much bigger." },
	{ id = "z17", row = "z17", faction = "B", place = "Felwood", kind = "zone", band = "high", cont = 1, x = 5200, y = -700, pin = "hand", map = 1448, mx = 0.5, my = 0.5, creatures = { "s4", "s6" },
		reason = "%s is in Felwood, where the one road twists so much it meets itself." },
	{ id = "z18", row = "z18", faction = "B", place = "Blasted Lands", kind = "zone", band = "high", cont = 0, x = -11400, y = -3000, pin = "hand", map = 1419, mx = 0.5, my = 0.5, creatures = { "s1", "s7" },
		reason = "%s is in the Blasted Lands, under a red sky that crackles all day." },
	{ id = "z19", row = "z19", faction = "B", place = "Burning Steppes", kind = "zone", band = "high", cont = 0, x = -8100, y = -2000, pin = "hand", map = 1428, mx = 0.5, my = 0.5, creatures = { "s1", "s2" },
		reason = "%s is on the road across the Burning Steppes, where embers drift past like fireflies." },
	{ id = "z20", row = "z20", faction = "B", place = "Western Plaguelands", kind = "zone", band = "high", cont = 0, x = 1500, y = -1900, pin = "hand", map = 1422, mx = 0.5, my = 0.5, creatures = { "s2", "s4" },
		reason = "%s is by the road in the Western Plaguelands. Carts used to stop here." },
	{ id = "z21", row = "z21", faction = "B", place = "Eastern Plaguelands", kind = "zone", band = "high", cont = 0, x = 2200, y = -4300, pin = "hand", map = 1423, mx = 0.5, my = 0.5, creatures = { "s2", "s6" },
		reason = "%s is in the Eastern Plaguelands, about as far from anywhere as a road goes." },
	{ id = "z22", row = "z22", faction = "B", place = "Winterspring", kind = "zone", band = "high", cont = 1, x = 6500, y = -4400, pin = "hand", map = 1452, mx = 0.5, my = 0.5, creatures = { "s7", "s4" },
		reason = "%s is snowed in somewhere in Winterspring and has stopped minding." },
	{ id = "z23", row = "z23", faction = "B", place = "Silithus", kind = "zone", band = "high", cont = 1, x = -7200, y = 800, pin = "hand", map = 1451, mx = 0.5, my = 0.5, creatures = { "s7", "s2" },
		reason = "%s is in Silithus, at the very end of the road, where the sand starts humming." },

	-- Neutral towns: both factions have a flight master there. Uncommon creatures; Jetlag where s8 is listed.
	{ id = "n01", row = "n01", faction = "B", place = "Ratchet", kind = "town", band = "low", cont = 1, x = -894.6, y = -3773, pin = "taxi", taxi = { 80 }, map = 1413, mx = 0.627, my = 0.37, creatures = { "s3", "s5" },
		reason = "%s is on the Ratchet docks, watching the boat go there and back and there again." },
	{ id = "n02", row = "n02", faction = "B", place = "Booty Bay", kind = "town", band = "mid", cont = 0, x = -14458.6, y = 486.9, pin = "taxi", taxi = { 18, 19 }, map = 1434, mx = 0.27, my = 0.77, creatures = { "s5", "s3", "s8" },
		reason = "%s is on the Booty Bay boardwalk, which goes up, down and round with no end to it." },
	{ id = "n03", row = "n03", faction = "B", place = "Gadgetzan", kind = "town", band = "mid", cont = 1, x = -7136.4, y = -3757.5, pin = "taxi", taxi = { 39, 40 }, map = 1446, mx = 0.515, my = 0.285, creatures = { "s3", "s5", "s8" },
		reason = "%s is in Gadgetzan, the one town in the desert where every road ends up." },
	{ id = "n04", row = "n04", faction = "B", place = "Everlook", kind = "town", band = "high", cont = 1, x = 6806.1, y = -4676.8, pin = "taxi", taxi = { 52, 53 }, map = 1452, mx = 0.615, my = 0.385, creatures = { "s3", "s5", "s8" },
		reason = "%s is in Everlook, where it's too cold to stand still and too snowy to leave." },
	{ id = "n05", row = "n05", faction = "B", place = "Cenarion Hold", kind = "town", band = "high", cont = 1, x = -6786.6, y = 804.4, pin = "taxi", taxi = { 72, 73 }, map = 1451, mx = 0.505, my = 0.345, creatures = { "s3", "s8" },
		reason = "%s is at Cenarion Hold, the last lamp before the sand goes on for ever." },
	{ id = "n06", row = "n06", faction = "B", place = "Light's Hope Chapel", kind = "town", band = "high", cont = 0, x = 2299.3, y = -5313.9, pin = "taxi", taxi = { 67, 68 }, map = 1423, mx = 0.81, my = 0.59, creatures = { "s3", "s8" },
		reason = "%s is at Light's Hope Chapel, the one safe doorstep at the far end of the Plaguelands." },
	{ id = "n07", row = "n07", faction = "B", place = "Marshal's Refuge", kind = "town", band = "high", cont = 1, x = -6113.8, y = -1142.7, pin = "taxi", taxi = { 79 }, map = 1449, mx = 0.435, my = 0.08, creatures = { "s5", "s8" },
		reason = "%s is at Marshal's Refuge, at the top end of a crater it would rather not cross." },
	{ id = "n08", row = "n08", faction = "B", place = "Thorium Point", kind = "town", band = "high", cont = 0, x = -6553.8, y = -1134.2, pin = "taxi", taxi = { 74, 75 }, map = 1427, mx = 0.38, my = 0.27, creatures = { "s3", "s5" },
		reason = "%s is at Thorium Point, up the cliff path above the gorge. There is a quicker way down. Don't." },
	{ id = "n09", row = "n09", faction = "B", place = "Nighthaven", kind = "town", band = "high", cont = 1, x = 7464.4, y = -2305.3, pin = "taxi", taxi = { 49, 69 }, map = 1450, mx = 0.52, my = 0.4, creatures = { "s5", "s8" },
		reason = "%s is in Nighthaven, where it's always night and the lake path goes all the way round." },

	-- Dungeon doors both factions use. Uncommon creatures.
	{ id = "d01", row = "d01", faction = "B", place = "Blackfathom Deeps", kind = "dungeon", band = "low", cont = 1, x = 4250, y = 740, pin = "hand", map = 1440, mx = 0.14, my = 0.14, creatures = { "s3", "s5" },
		reason = "%s is on the beach by Blackfathom Deeps, where the old stairs go down into the sea." },
	{ id = "d02", row = "d02", faction = "B", place = "Uldaman", kind = "dungeon", band = "mid", cont = 0, x = -6070, y = -2955, pin = "hand", map = 1418, mx = 0.44, my = 0.12, creatures = { "s3" },
		reason = "%s is at the Uldaman dig, sure the back door is quicker." },
	{ id = "d03", row = "d03", faction = "B", place = "Zul'Farrak", kind = "dungeon", band = "mid", cont = 1, x = -6800, y = -2890, pin = "hand", map = 1446, mx = 0.39, my = 0.2, creatures = { "s3" },
		reason = "%s is at the gates of Zul'Farrak, the only shade for a mile." },
	{ id = "d04", row = "d04", faction = "B", place = "Sunken Temple", kind = "dungeon", band = "mid", cont = 0, x = -10170, y = -3990, pin = "hand", map = 1435, mx = 0.7, my = 0.54, creatures = { "s3", "s5" },
		reason = "%s is at the lake over the Sunken Temple. The door is at the bottom. It is going round instead." },
	{ id = "d05", row = "d05", faction = "B", place = "Zul'Gurub", kind = "dungeon", band = "mid", cont = 0, x = -11920, y = -1200, pin = "hand", map = 1434, mx = 0.53, my = 0.17, creatures = { "s3" },
		reason = "%s is on the steps of Zul'Gurub, counting them. It has lost count twice." },
	{ id = "d06", row = "d06", faction = "B", place = "Dire Maul", kind = "dungeon", band = "mid", cont = 1, x = -4030, y = 1280, pin = "hand", map = 1444, mx = 0.59, my = 0.45, creatures = { "s3", "s5" },
		reason = "%s is in the old arena outside Dire Maul, which has more doors than signposts." },
	{ id = "d07", row = "d07", faction = "B", place = "Onyxia's Lair", kind = "dungeon", band = "mid", cont = 1, x = -4710, y = -3730, pin = "hand", map = 1445, mx = 0.52, my = 0.76, creatures = { "s3", "s5" },
		reason = "%s is outside Onyxia's Lair. It is staying outside." },
	{ id = "d08", row = "d08", faction = "B", place = "Blackrock Mountain", kind = "dungeon", band = "high", cont = 0, x = -7520, y = -1220, pin = "hand", map = 1428, mx = 0.3, my = 0.3, creatures = { "s3", "s5" },
		reason = "%s is at Blackrock Mountain, where one ring of rock leads to five different doors." },
	{ id = "d09", row = "d09", faction = "B", place = "Scholomance", kind = "dungeon", band = "high", cont = 0, x = 1270, y = -2560, pin = "hand", map = 1422, mx = 0.69, my = 0.73, creatures = { "s3", "s5" },
		reason = "%s is on the bridge to Scholomance. The island is small enough to walk right round." },
	{ id = "d10", row = "d10", faction = "B", place = "Stratholme", kind = "dungeon", band = "high", cont = 0, x = 3360, y = -3380, pin = "hand", map = 1423, mx = 0.31, my = 0.15, creatures = { "s3" },
		reason = "%s is at the gates of Stratholme, as far north as the road goes." },
	{ id = "d11", row = "d11", faction = "B", place = "Ahn'Qiraj", kind = "dungeon", band = "high", cont = 1, x = -8400, y = 1500, pin = "hand", map = 1451, mx = 0.29, my = 0.92, creatures = { "s3" },
		reason = "%s is at the gates of Ahn'Qiraj, as far south as the sand goes." },

	-- Twin rows, first stops (slot c1 and the uncommon slots): each side's own low town.
	{ id = "t01h", row = "t01", faction = "H", place = "Crossroads", kind = "town", band = "low", first = true, cont = 1, x = -441.8, y = -2596.1, pin = "taxi", taxi = { 25 }, map = 1413, mx = 0.517, my = 0.3, creatures = { "s2", "s7", "s4", "s3" },
		reason = "%s waits at the Crossroads because everyone passes through." },
	{ id = "t01a", row = "t01", faction = "A", place = "Sentinel Hill", kind = "town", band = "low", first = true, cont = 0, x = -10628.9, y = 1036.7, pin = "taxi", taxi = { 4 }, creatures = { "s2", "s7", "s4", "s3" },
		reason = "%s waits on Sentinel Hill because every road in Westfall runs past the tower." },
	{ id = "t02h", row = "t02", faction = "H", place = "Camp Taurajo", kind = "town", band = "low", first = true, cont = 1, x = -2380.7, y = -1882.7, pin = "taxi", taxi = { 77 }, creatures = { "s4", "s7", "s6", "s5" },
		reason = "%s is at Camp Taurajo, a quiet stop on the long road south." },
	{ id = "t02a", row = "t02", faction = "A", place = "Lakeshire", kind = "town", band = "low", first = true, cont = 0, x = -9429.1, y = -2231.4, pin = "taxi", taxi = { 5 }, creatures = { "s4", "s7", "s6", "s5" },
		reason = "%s is in Lakeshire, a quiet stop by the long bridge over the lake." },
	{ id = "t03h", row = "t03", faction = "H", place = "The Sepulcher", kind = "town", band = "low", first = true, cont = 0, x = 478.9, y = 1536.6, pin = "taxi", taxi = { 10 }, creatures = { "s1", "s6", "s3" },
		reason = "%s is at the Sepulcher, where the fog never lifts and a little light goes a long way." },
	{ id = "t03a", row = "t03", faction = "A", place = "Auberdine", kind = "town", band = "low", first = true, cont = 1, x = 6341.4, y = 557.7, pin = "taxi", taxi = { 26 }, map = 1439, mx = 0.37, my = 0.44, creatures = { "s1", "s6", "s3" },
		reason = "%s is on the pier at Auberdine, where the fog never lifts and a little light goes a long way." },
	{ id = "t04h", row = "t04", faction = "H", place = "Zoram'gar Outpost", kind = "town", band = "low", first = true, cont = 1, x = 3374.7, y = 997, pin = "taxi", taxi = { 58 }, creatures = { "s2", "s6", "s7", "s5" },
		reason = "%s is on the beach at Zoram'gar Outpost, waiting for a boat. No boat stops there." },
	{ id = "t04a", row = "t04", faction = "A", place = "Darkshire", kind = "town", band = "low", first = true, cont = 0, x = -10515.5, y = -1261.7, pin = "taxi", taxi = { 12 }, creatures = { "s2", "s6", "s7", "s5" },
		reason = "%s is in the square at Darkshire, waiting for morning. It's always night there." },
	{ id = "t05h", row = "t05", faction = "H", place = "Tarren Mill", kind = "town", band = "low", first = true, cont = 0, x = -0.1, y = -859.9, pin = "taxi", taxi = { 13 }, map = 1424, mx = 0.62, my = 0.2, creatures = { "s1", "s4", "s5" },
		reason = "%s is at Tarren Mill, up the hill road, keeping an eye on the town down the river." },
	{ id = "t05a", row = "t05", faction = "A", place = "Southshore", kind = "town", band = "low", first = true, cont = 0, x = -711.5, y = -515.5, pin = "taxi", taxi = { 14 }, map = 1424, mx = 0.505, my = 0.57, creatures = { "s1", "s4", "s5" },
		reason = "%s is in Southshore, down by the water, keeping an eye on the town up the river." },

	-- Twin rows, the other towns and the one pair of doors: uncommon creatures.
	{ id = "t06h", row = "t06", faction = "H", place = "Sun Rock Retreat", kind = "town", band = "low", cont = 1, x = 966.6, y = 1040.3, pin = "taxi", taxi = { 29 }, map = 1442, mx = 0.475, my = 0.615, creatures = { "s5", "s3" },
		reason = "%s is at Sun Rock Retreat, halfway up Stonetalon, where the road turns into a path." },
	{ id = "t06a", row = "t06", faction = "A", place = "Stonetalon Peak", kind = "town", band = "low", cont = 1, x = 2681.1, y = 1461.7, pin = "taxi", taxi = { 33 }, creatures = { "s5", "s3" },
		reason = "%s is at Stonetalon Peak, right at the top, where the road gives up altogether." },
	{ id = "t07h", row = "t07", faction = "H", place = "Splintertree Post", kind = "town", band = "low", cont = 1, x = 2302.4, y = -2524.6, pin = "taxi", taxi = { 61 }, map = 1440, mx = 0.735, my = 0.61, creatures = { "s3", "s5" },
		reason = "%s is at Splintertree Post, where the forest road has a place to stop at last." },
	{ id = "t07a", row = "t07", faction = "A", place = "Astranaar", kind = "town", band = "low", cont = 1, x = 2827.3, y = -289.2, pin = "taxi", taxi = { 28 }, creatures = { "s3", "s5" },
		reason = "%s is in Astranaar, the island in the middle of the forest road." },
	{ id = "t08h", row = "t08", faction = "H", place = "Freewind Post", kind = "town", band = "mid", cont = 1, x = -5407.7, y = -2414.3, pin = "taxi", taxi = { 30 }, map = 1441, mx = 0.455, my = 0.505, creatures = { "s3", "s5" },
		reason = "%s is at Freewind Post, on top of a needle, sure the lift is the slow way down." },
	{ id = "t08a", row = "t08", faction = "A", place = "Thalanaar", kind = "town", band = "mid", cont = 1, x = -4491.9, y = -775.9, pin = "taxi", taxi = { 31 }, creatures = { "s3", "s5" },
		reason = "%s is at Thalanaar, the quiet gate between the forest and the Needles." },
	{ id = "t09h", row = "t09", faction = "H", place = "Shadowprey Village", kind = "town", band = "mid", cont = 1, x = -1767.6, y = 3263.9, pin = "taxi", taxi = { 38 }, map = 1443, mx = 0.255, my = 0.715, creatures = { "s5" },
		reason = "%s is at Shadowprey Village, going round the fishing piers and back again." },
	{ id = "t09a", row = "t09", faction = "A", place = "Nijel's Point", kind = "town", band = "mid", cont = 1, x = 139.2, y = 1325.8, pin = "taxi", taxi = { 37 }, creatures = { "s5" },
		reason = "%s is at Nijel's Point, going round the hilltop and back again." },
	{ id = "t10h", row = "t10", faction = "H", place = "Hammerfall", kind = "town", band = "mid", cont = 0, x = -916.3, y = -3496.9, pin = "taxi", taxi = { 17 }, map = 1417, mx = 0.735, my = 0.33, creatures = { "s3", "s5" },
		reason = "%s is at Hammerfall, tucked in a far corner of the highlands behind its big wall." },
	{ id = "t10a", row = "t10", faction = "A", place = "Refuge Pointe", kind = "town", band = "mid", cont = 0, x = -1240.5, y = -2515.1, pin = "taxi", taxi = { 16 }, creatures = { "s3", "s5" },
		reason = "%s is at Refuge Pointe, tucked in a hollow of the highlands behind its rocks." },
	{ id = "t11h", row = "t11", faction = "H", place = "Brackenwall Village", kind = "town", band = "mid", cont = 1, x = -3147.4, y = -2842.2, pin = "taxi", taxi = { 55 }, map = 1445, mx = 0.36, my = 0.31, creatures = { "s3", "s5" },
		reason = "%s is at Brackenwall Village, the only dry ground on its side of the marsh." },
	{ id = "t11a", row = "t11", faction = "A", place = "Theramore", kind = "town", band = "mid", cont = 1, x = -3825.4, y = -4516.6, pin = "taxi", taxi = { 32 }, map = 1445, mx = 0.665, my = 0.49, creatures = { "s3", "s5" },
		reason = "%s is in Theramore, the only dry streets on its side of the marsh." },
	{ id = "t12h", row = "t12", faction = "H", place = "Camp Mojache", kind = "town", band = "mid", cont = 1, x = -4419.9, y = 199.3, pin = "taxi", taxi = { 42 }, map = 1444, mx = 0.745, my = 0.43, creatures = { "s5", "s3" },
		reason = "%s is at Camp Mojache, by the river, where the forest paths all come down to the water." },
	{ id = "t12a", row = "t12", faction = "A", place = "Feathermoon Stronghold", kind = "town", band = "mid", cont = 1, x = -4373.8, y = 3338.6, pin = "taxi", taxi = { 41 }, map = 1444, mx = 0.31, my = 0.43, creatures = { "s5", "s3" },
		reason = "%s is at Feathermoon Stronghold, on its island, where every path ends at the water." },
	{ id = "t13h", row = "t13", faction = "H", place = "Revantusk Village", kind = "town", band = "mid", cont = 0, x = -635.3, y = -4720.5, pin = "taxi", taxi = { 76 }, map = 1425, mx = 0.78, my = 0.81, creatures = { "s5" },
		reason = "%s is at Revantusk Village, at the bottom of the cliffs, as far down as the Hinterlands go." },
	{ id = "t13a", row = "t13", faction = "A", place = "Aerie Peak", kind = "town", band = "mid", cont = 0, x = 283.7, y = -2002.8, pin = "taxi", taxi = { 43 }, creatures = { "s5" },
		reason = "%s is at Aerie Peak, at the top of the cliffs, as far up as the Hinterlands go." },
	{ id = "t14h", row = "t14", faction = "H", place = "Valormok", kind = "town", band = "high", cont = 1, x = 3661.5, y = -4390.4, pin = "taxi", taxi = { 44 }, map = 1447, mx = 0.22, my = 0.51, creatures = { "s5", "s3" },
		reason = "%s is at Valormok, a small camp at the gate of Azshara, with the cliffs all to itself." },
	{ id = "t14a", row = "t14", faction = "A", place = "Talrendis Point", kind = "town", band = "high", cont = 1, x = 2722, y = -3880.6, pin = "taxi", taxi = { 64 }, creatures = { "s5", "s3" },
		reason = "%s is at Talrendis Point, a small camp at the gate of Azshara, with the river all to itself." },
	{ id = "t15h", row = "t15", faction = "H", place = "Bloodvenom Post", kind = "town", band = "high", cont = 1, x = 5068.4, y = -337.2, pin = "taxi", taxi = { 48 }, creatures = { "s3" },
		reason = "%s is at Bloodvenom Post, the one place in Felwood with a clear way out." },
	{ id = "t15a", row = "t15", faction = "A", place = "Talonbranch Glade", kind = "town", band = "high", cont = 1, x = 6205.9, y = -1949.6, pin = "taxi", taxi = { 65 }, creatures = { "s3" },
		reason = "%s is at Talonbranch Glade, the one place in Felwood with clean air." },
	{ id = "t16h", row = "t16", faction = "H", place = "Flame Crest", kind = "town", band = "high", cont = 0, x = -7504, y = -2187.5, pin = "taxi", taxi = { 70 }, creatures = { "s3", "s5" },
		reason = "%s is at Flame Crest, on a ledge above the Steppes, out of the way of the embers." },
	{ id = "t16a", row = "t16", faction = "A", place = "Morgan's Vigil", kind = "town", band = "high", cont = 0, x = -8364.6, y = -2738.4, pin = "taxi", taxi = { 71 }, creatures = { "s3", "s5" },
		reason = "%s is at Morgan's Vigil, on a rise above the Steppes, out of the way of the embers." },
	{ id = "t17h", row = "t17", faction = "H", place = "Grom'gol", kind = "town", band = "mid", cont = 0, x = -12414.2, y = 146.3, pin = "taxi", taxi = { 20 }, map = 1434, mx = 0.325, my = 0.29, creatures = { "s3", "s5" },
		reason = "%s is at Grom'gol, under the zeppelin tower, watching the quickest way across the sea come and go." },
	{ id = "t17a", row = "t17", faction = "A", place = "Menethil Harbor", kind = "town", band = "low", cont = 0, x = -3792.3, y = -783.3, pin = "taxi", taxi = { 7 }, map = 1437, mx = 0.1, my = 0.6, creatures = { "s3", "s5" },
		reason = "%s is at Menethil Harbor, on the pier, watching the quickest way across the sea come and go." },
	{ id = "t18h", row = "t18", faction = "H", place = "Stonard", kind = "town", band = "mid", cont = 0, x = -10457, y = -3279.2, pin = "taxi", taxi = { 56 }, map = 1435, mx = 0.46, my = 0.55, creatures = { "s3" },
		reason = "%s is in Stonard, the last dry stop before the road to the Dark Portal." },
	{ id = "t18a", row = "t18", faction = "A", place = "Nethergarde Keep", kind = "town", band = "high", cont = 0, x = -11112.2, y = -3435.7, pin = "taxi", taxi = { 45 }, creatures = { "s3" },
		reason = "%s is at Nethergarde Keep, the last safe stop before the road to the Dark Portal." },
	{ id = "t19h", row = "t19", faction = "H", place = "Kargath", kind = "town", band = "mid", cont = 0, x = -6634, y = -2180.1, pin = "taxi", taxi = { 21 }, map = 1418, mx = 0.04, my = 0.47, creatures = { "s3", "s5" },
		reason = "%s is at Kargath, a lonely camp at the edge of the Badlands. Visitors are an event." },
	{ id = "t19a", row = "t19", faction = "A", place = "Chillwind Camp", kind = "town", band = "high", cont = 0, x = 931.3, y = -1430.1, pin = "taxi", taxi = { 66 }, creatures = { "s3", "s5" },
		reason = "%s is at Chillwind Camp, a lonely camp at the edge of the Plaguelands. Visitors are an event." },
	{ id = "t20h", row = "t20", faction = "H", place = "Shadowfang Keep", kind = "dungeon", band = "low", cont = 0, x = -230, y = 1570, pin = "hand", map = 1421, mx = 0.45, my = 0.68, creatures = { "s3" },
		reason = "%s is at the gate of Shadowfang Keep. It says the front door is the slow way in." },
	{ id = "t20a", row = "t20", faction = "A", place = "Gnomeregan", kind = "dungeon", band = "low", cont = 0, x = -5160, y = 930, pin = "hand", map = 1426, mx = 0.24, my = 0.39, creatures = { "s3" },
		reason = "%s is at the gate of Gnomeregan. It says the front door is the slow way in." },
	},
	-- Left out of pool v1, with the reason (the document has the full list):
	--   every capital, and Rut'theran Village (Darnassus' own flight point)
	--   Mount Hyjal, Summit of Eternity, Tainted Foothills (no map id for Hyjal; the plan keeps Hyjal out)
	--   Rog'mar, Tidegear Coast, Farholde Keep, Powderfuse Port (new towns of this game: levels and guards not known)
	--   The Barrens, Tirisfal Glades, Silverpine Forest as wide spots (Horde home zones; the place list has no
	--     Alliance home zone to match them)
	--   Wailing Caverns, Razorfen Kraul, Razorfen Downs, Scarlet Monastery (Horde-side doors; the Alliance has one
	--     door of its own in the list, Gnomeregan, and it is paired with Shadowfang Keep)
	--   Maraudon (about 450 yards from Shadowprey Village by the approximate positions: too near to call safe)
	--   Thelsamar (the Alliance has 20 usable towns of its own, the Horde 19: one waits on the bench)
}
