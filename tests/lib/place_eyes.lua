-- The world as it is, for tests about where drivers are: local Eyes = dofile(T.dir .. "/lib/place_eyes.lua")(T)
--   Eyes.land()            the fake game's zones get the client's own bounds (UiMapAssignment, build 1.60.1); Eyes.back() undoes it
--   Eyes.rider(prepare)    a world and a rider in it, with a dear driver ("Dear Decoy") at Ratchet for the order of the list
--   Eyes.spot(name)        where a place is: { mapID, x, y, text } (text: what a driver standing there sends)
--   Eyes.point(c, wx, wy, map)   the same for a point of the world, on the map of that zone
--   Eyes.say(e, name, spot, o)   a driver's own message, heard now; o: price, state, via, order, ver, bare, f, chan
--   Eyes.standing(e, name)       what the rider gets of that driver: "offered", "left out", "half: ...", or why there is no row
--   Eyes.play(e, name, steps, o) steps of { seconds, spot, o }: says so at once and every o.every s; returns the first moment
--                                the driver was not offered (seconds, step), or nil
return function(T)
local Eyes = {}
local H = T.H
local S = dofile(T.dir .. "/lib/strangers.lua")
-- id = { name, parent, continent, x from, y from, x to, y to } (yards, x north, y west)
local ZONES = {
	[1411] = { "Durotar", 1414, 1, -1716.7, -7250, 1808.3, -1962.5 }, [1412] = { "Mulgore", 1414, 1, -3835.4, -3675, 266.7, 2479.2 },
	[1413] = { "The Barrens", 1414, 1, -5143.8, -7510.4, 1612.5, 2622.9 }, [1416] = { "Alterac Mountains", 1415, 0, -366.7, -2016.7, 1500, 783.3 },
	[1417] = { "Arathi Highlands", 1415, 0, -2533.3, -4466.7, -133.3, -866.7 }, [1418] = { "Badlands", 1415, 0, -7547.9, -4566.7, -5889.6, -2079.2 },
	[1419] = { "Blasted Lands", 1415, 0, -12800, -4591.7, -10566.7, -1241.7 }, [1420] = { "Tirisfal Glades", 1415, 0, 825, -1485.4, 3837.5, 3033.3 },
	[1421] = { "Silverpine Forest", 1415, 0, -1133.3, -750, 1666.7, 3450 }, [1422] = { "Western Plaguelands", 1415, 0, 500, -3883.3, 3366.7, 416.7 },
	[1423] = { "Eastern Plaguelands", 1415, 0, 825, -6558.3, 3691.7, -2256.2 }, [1424] = { "Hillsbrad Foothills", 1415, 0, -1733.3, -2133.3, 400, 1066.7 },
	[1425] = { "The Hinterlands", 1415, 0, -1100, -5425, 1466.7, -1575 }, [1426] = { "Dun Morogh", 1415, 0, -7160.4, -3122.9, -3877.1, 1802.1 },
	[1427] = { "Searing Gorge", 1415, 0, -7587.5, -2554.2, -6100, -322.9 }, [1428] = { "Burning Steppes", 1415, 0, -8983.3, -3195.8, -7031.2, -266.7 },
	[1429] = { "Elwynn Forest", 1415, 0, -10254.2, -1935.4, -7939.6, 1535.4 }, [1430] = { "Deadwind Pass", 1415, 0, -11533.3, -3333.3, -9866.7, -833.3 },
	[1431] = { "Duskwood", 1415, 0, -11516.7, -1866.7, -9716.7, 833.3 }, [1432] = { "Loch Modan", 1415, 0, -6327.1, -4752.1, -4487.5, -1993.7 },
	[1433] = { "Redridge Mountains", 1415, 0, -10022.9, -3852.1, -8575, -1681.2 }, [1434] = { "Stranglethorn Vale", 1415, 0, -15422.9, -4160.4, -11168.8, 2220.8 },
	[1435] = { "Swamp of Sorrows", 1415, 0, -11150, -4516.7, -9620.8, -2222.9 }, [1436] = { "Westfall", 1415, 0, -11733.3, -483.3, -9400, 3016.7 },
	[1437] = { "Wetlands", 1415, 0, -4904.2, -4525, -2147.9, -389.6 }, [1438] = { "Teldrassil", 1414, 1, 8437.5, -1277.1, 11831.2, 3814.6 },
	[1439] = { "Darkshore", 1414, 1, 3966.7, -3608.3, 8333.3, 2941.7 }, [1440] = { "Ashenvale", 1414, 1, 829.2, -4066.7, 4672.9, 1700 },
	[1441] = { "Thousand Needles", 1414, 1, -6900, -4833.3, -3966.7, -433.3 }, [1442] = { "Stonetalon Mountains", 1414, 1, -339.6, -1637.5, 2916.7, 3245.8 },
	[1443] = { "Desolace", 1414, 1, -2545.8, -262.5, 452.1, 4233.3 }, [1444] = { "Feralas", 1414, 1, -7000, -1508.3, -2366.7, 5441.7 },
	[1445] = { "Dustwallow Marsh", 1414, 1, -5533.3, -6225, -2033.3, -975 }, [1446] = { "Tanaris", 1414, 1, -10475, -7118.7, -5875, -218.7 },
	[1447] = { "Azshara", 1414, 1, 1960.4, -8347.9, 5341.7, -3277.1 }, [1448] = { "Felwood", 1414, 1, 3300, -4108.3, 7133.3, 1641.7 },
	[1449] = { "Un'Goro Crater", 1414, 1, -8433.3, -3166.7, -5966.7, 533.3 }, [1450] = { "Moonglade", 1414, 1, 6952.1, -3689.6, 8491.7, -1381.2 },
	[1451] = { "Silithus", 1414, 1, -8281.2, -945.8, -5958.3, 2537.5 }, [1452] = { "Winterspring", 1414, 1, 3800, -7416.7, 8533.3, -316.7 },
	[1453] = { "Stormwind City", 1415, 0, -9154.2, -14.6, -7995.8, 1722.9 }, [1454] = { "Orgrimmar", 1414, 1, 1338.5, -5083.2, 2273.9, -3680.6 },
	[1455] = { "Ironforge", 1415, 0, -5096.8, -1504.2, -4569.2, -713.6 }, [1456] = { "Thunder Bluff", 1414, 1, -1545.8, -527.1, -850, 516.7 },
	[1457] = { "Darnassus", 1414, 1, 9532.6, 1880, 10238.3, 2938.4 }, [1458] = { "Undercity", 1415, 0, 1237.8, -86.2, 1877.9, 873.2 },
	[2482] = { "Mount Hyjal", 1414, 1, 3989.6, -4395.8, 6304.2, -922.9 }, [2548] = { "Riverglades", 1415, 0, -9700, -6741.7, -6466.7, -1891.7 },
}
Eyes.ZONES = ZONES

local kept
function Eyes.land()
	if kept then return end
	kept = {}
	for id, m in pairs(H.MAPS) do kept[id] = m end
	for id, z in pairs(ZONES) do
		local x0, y0 = H.yardsToUnits(z[3], z[6], z[7])
		local x1, y1 = H.yardsToUnits(z[3], z[4], z[5])
		H.MAPS[id] = { z[1], 3, z[2], { x0, y0, x1 - x0, y1 - y0 } }
	end
end
function Eyes.back()
	if not kept then return end
	for id in pairs(H.MAPS) do H.MAPS[id] = nil end
	for id, m in pairs(kept) do H.MAPS[id] = m end
	kept = nil
end

Eyes.DEAR = "Dear Decoy"
function Eyes.rider(opts)
	opts = opts or {}
	local w = T.newWorld(opts.world)
	local r = T.rider(w, opts.name or T.TESTCHAR, opts.rider)
	T.settle(w)
	local e = { w = w, r = r, order = {}, spots = {}, said = {}, last = {} }
	Eyes.decoy(e)
	return e
end
function Eyes.decoy(e)
	if e.dearAt and e.w.time - e.dearAt < 60 then return end
	e.dearAt = e.w.time
	Eyes.say(e, Eyes.DEAR, "Ratchet", { price = 90000 })
end

-- what the game's own words are at a point of the world: as W.DestHere, for the zone whose map is open there
function Eyes.point(e, cont, wx, wy, map)
	local W = e.r.W
	local x, y = H.fromWorld(cont, wx, wy, map)
	local p = W.PlaceAt(map, x, y, true)
	local town = not p and W.TownNear(cont, wx, wy, W.Faction()) or nil
	local name = p and p.name or town and town.name or ZONES[map][1]
	return { mapID = map, x = x, y = y, text = W.PlaceWire(name, true), cont = cont, wx = wx, wy = wy, zone = ZONES[map][1], name = name }
end
function Eyes.spot(e, name)
	local s = e.spots[name]
	if s then return s end
	local W = e.r.W
	local p = W.ExactPlace(name)
	if p then
		local map, x, y = p.mapID, p.x, p.y
		if p.at then map, x, y = p.at[1], p.at[2], p.at[3] end
		local cont, wx, wy
		if map then cont, wx, wy = H.toWorld(map, x, y) end
		s = { mapID = map, x = x, y = y, text = W.PlaceWire(p.name, true), cont = cont, wx = wx, wy = wy, zone = p.zone or p.name, name = p.name }
	else
		for id, z in pairs(ZONES) do
			if z[1] == name then s = { mapID = id, x = 0.5, y = 0.5, text = name, zone = name, name = name, cont = z[3], wx = (z[4] + z[6]) / 2, wy = (z[5] + z[7]) / 2 } end
		end
	end
	assert(s, "no such place: " .. tostring(name))
	e.spots[name] = s
	return s
end

-- o.bare: no map, no position and no version, as one real client sends it. o.order: false (none), a number, or nil: the next.
function Eyes.say(e, name, spot, o)
	o = o or {}
	local r = e.r
	if type(spot) == "string" then spot = Eyes.spot(e, spot) end
	if not e.w:player(name) then S.online(e.w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1] = o.text or spot.text
	if not o.bare then
		f[2] = tostring(spot.mapID or "")
		f[3] = spot.x and tostring(math.floor(spot.x * 1000 + 0.5)) or ""
		f[4] = spot.y and tostring(math.floor(spot.y * 1000 + 0.5)) or ""
		f[11] = o.ver or r.W.VERSION
	end
	f[5], f[6], f[7], f[8], f[9] = tostring(o.price or 20000), "", o.state or "open", tostring(o.team or 3), "20"
	f[13], f[14], f[15], f[16] = "0", "1", o.realm or "", "1"
	if o.order ~= false and not o.bare then
		e.order[name] = (e.order[name] or 4500000) + 1
		f[26] = tostring(o.order or e.order[name])
	end
	for i, v in pairs(o.f or {}) do f[i] = tostring(v) end
	local text = "D~1~" .. table.concat(f, "~"):gsub("~+$", "")
	if o.build then return text end
	local num = tonumber(f[26]) or 0
	if o.chan == nil and (num == 0 or num >= (e.last[name] or 0)) then -- (a late one, by its number, says nothing about now)
		e.said[name], e.last[name] = o.state or "open", num > 0 and num or nil
	end
	if o.via == "CHANNEL" then e.w:inject(o.from or name, text, "CHANNEL", nil, nil, o.chan or r.W.CHANNEL)
	else e.w:inject(o.from or name, text, "WHISPER", r) end
	return text
end

function Eyes.row(e, name) return e.r.W.drivers[e.r.W.Key(name)] end
function Eyes.standing(e, name, place)
	local W = e.r.W
	local d = Eyes.row(e, name)
	if not d then return "no row" end
	if (e.said[name] or "open") ~= "open" then return "not open" end -- (as they said themselves: a pause of their own is no matter)
	local offered, planned = false, false
	for _, o in ipairs(W.DriverList.OpenFor(place or d.dest, nil, true)) do if o.key == d.key then offered = true end end
	for _, o in ipairs(W.Booking.Plan(place or d.dest).drivers) do if o.key == d.key then planned = true end end
	local at, dear
	for i, o in ipairs(W.UI.Drivers()) do
		if o.key == d.key then at = i elseif o.name == Eyes.DEAR then dear = i end
	end
	if not (at and dear) then return "half: not in the list (" .. tostring(at) .. ", " .. tostring(dear) .. ")" end
	if offered and at < dear and (planned or #W.Booking.Plan(place or d.dest).drivers >= 3) then return "offered" end
	if not offered and not planned and at > dear then return "left out" end
	return "half: offered " .. tostring(offered) .. ", planned " .. tostring(planned) .. ", row " .. at .. ", the dear one " .. dear
end

function Eyes.play(e, name, steps, o)
	o = o or {}
	local every, start = o.every or 45, e.w.time
	local first, at, last, n = nil, nil, nil, 0
	for i, s in ipairs(steps) do
		local till = e.w.time + s[1]
		local so = s[3] or o.say
		repeat
			Eyes.decoy(e)
			Eyes.say(e, name, s[2], so)
			n = n + 1
			local wait = math.min(every, till - e.w.time)
			e.w:advance(math.min(1, wait))
			last = Eyes.standing(e, name)
			if o.watch then o.watch(e.w.time - start, i, last) end
			if last ~= "offered" and last ~= "not open" and not first then first, at = e.w.time - start, i end
			if wait > 1 then e.w:advance(wait - 1) end
		until e.w.time >= till - 0.001
	end
	return first, at, last
end

---------------------------------------------------------------------------
-- An evening of honest drivers, moving as roughly as people do (the numbers are made up, and unfriendly on purpose)
---------------------------------------------------------------------------

local function generator(seed)
	local x = (seed * 7919 + 12345) % 2147483646 + 1
	return function(a, b)
		x = (x * 16807) % 2147483647
		local v = (x - 1) / 2147483646
		if v >= 1 then v = 0.999999 end
		if not a then return v end
		return a + math.floor(v * (b - a + 1))
	end
end
Eyes.generator = generator

-- the zone below a point (the smallest whose map holds it)
function Eyes.under(e, cont, wx, wy)
	local best, size
	for id, z in pairs(ZONES) do
		if z[3] == cont and wx > z[4] and wx < z[6] and wy > z[5] and wy < z[7] then
			local a = (z[6] - z[4]) * (z[7] - z[5])
			if not size or a < size then best, size = id, a end
		end
	end
	return best and Eyes.point(e, cont, wx, wy, best)
end
-- a flight in a straight line at a bird's speed: { seconds, spot, o } every `step` seconds
function Eyes.flight(e, out, from, to, o, step)
	local a, b = Eyes.spot(e, from), Eyes.spot(e, to)
	if a.cont ~= b.cont then return end
	local secs = math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) / 32
	local n = math.max(2, math.floor(secs / (step or 12)))
	for i = 1, n - 1 do
		local p = Eyes.under(e, a.cont, a.wx + (b.wx - a.wx) * i / n, a.wy + (b.wy - a.wy) * i / n)
		if p then out[#out + 1] = { secs / n, p, o } end
	end
end

local HUBS = { "Gadgetzan", "Everlook", "Light's Hope Chapel", "Blackrock Mountain", "Booty Bay", "Kargath", "Hammerfall", "Ratchet", "Cenarion Hold",
	"Camp Mojache", "Splintertree Post", "Stonard", "Orgrimmar", "Undercity", "Tarren Mill", "Scarlet Monastery", "Dire Maul", "Zul'Farrak", "Uldaman",
	"Stratholme", "Scholomance", "Maraudon", "Felwood", "Un'Goro Crater", "Thunder Bluff", "Crossroads", "Grom'gol", "Azshara", "Winterspring", "Flame Crest" }
local WEST = { "Orgrimmar", "Gadgetzan", "Everlook", "Ratchet", "Crossroads", "Camp Mojache", "Splintertree Post", "Thunder Bluff", "Cenarion Hold" }
local EAST = { "Undercity", "Tarren Mill", "Hammerfall", "Kargath", "Light's Hope Chapel", "Booty Bay", "Stonard", "Grom'gol", "Flame Crest" }
local CORNERS = { { 1, 1200, -1000, { 1440, 1413, 1442 } }, { 0, 1100, -200, { 1420, 1421, 1422 } }, { 0, 100, -100, { 1424, 1416, 1421 } },
	{ 0, -9900, -100, { 1429, 1431, 1436 } }, { 1, -6500, -2500, { 1446, 1449, 1441 } }, { 1, 1350, -4380, { 1411, 1454, 1413 } }, { 1, 4300, -3700, { 1440, 1448, 1452 } } }

local KINDS = {}
local function add(out, secs, spot, o) out[#out + 1] = { secs, spot, o } end
local function some(R, list) return list[R(1, #list)] end
local function few(R, list, n)
	local out, has = {}, {}
	while #out < n do
		local p = some(R, list)
		if not has[p] then has[p] = true out[#out + 1] = p end
	end
	return out
end
local function stay(R, mean, least) return math.max(least or 20, -math.log(1 - R() * 0.9999) * mean) end
-- one place, with steps out of it into its zone, and a wrong place now and then
function KINDS.sits(R, e, out)
	local p = some(R, HUBS)
	local zone = Eyes.spot(e, p).zone
	add(out, stay(R, 1800, 120), p)
	if R() < 0.4 then for _ = 1, R(1, 8) do add(out, R(5, 90), zone) add(out, R(5, 200), p) end end
	if R() < 0.1 then add(out, R(3, 60), some(R, HUBS)) add(out, R(60, 600), p) end
end
-- a crew that is summoned on, mostly among the same few places
function KINDS.tours(R, e, out, me)
	me.home = me.home or few(R, HUBS, R(3, 5))
	add(out, stay(R, 840, 120), R() < 0.7 and some(R, me.home) or some(R, HUBS))
end
-- by bird between a few towns, driving a little at each
function KINDS.flies(R, e, out, me)
	me.home = me.home or few(R, R() < 0.5 and WEST or EAST, R(3, 5))
	local to = some(R, me.home)
	if me.at and me.at ~= to then Eyes.flight(e, out, me.at, to, me.oldAir and {} or { state = "paused" }, R(10, 40)) end
	me.at = to
	add(out, R(120, 700), to)
end
-- Warlocks at three places; the first open station is named, and a line drops now and then
function KINDS.stations(R, e, out, me)
	me.home = me.home or few(R, HUBS, 3)
	add(out, stay(R, 420, 30), me.home[1])
	add(out, R(15, 70), me.home[2])
	if R() < 0.25 then add(out, R(15, 60), me.home[3]) if R() < 0.5 then add(out, R(10, 40), me.home[2]) end end
end
function KINDS.border(R, e, out, me)
	local c = some(R, CORNERS)
	for _ = 1, R(20, 80) do add(out, R(5, 120), Eyes.point(e, c[1], c[2] + R(-60, 60), c[3] + R(-60, 60), some(R, c[4]))) end
	add(out, R(120, 1500), some(R, HUBS))
end
-- places tried out in the settings of an older version (the text changes, they do not)
function KINDS.tries(R, e, out, me)
	me.home = me.home or { some(R, HUBS) }
	add(out, R(900, 3600), me.home[1])
	for _ = 1, R(2, 5) do
		add(out, R(4, 30), Eyes.spot(e, me.home[1]), { text = Eyes.spot(e, some(R, HUBS)).text })
		if R() < 0.5 then add(out, R(4, 40), me.home[1]) end
	end
end
function KINDS.boats(R, e, out, me)
	local way = R() < 0.5 and { "Ratchet", "Booty Bay" } or { "Orgrimmar", "Undercity", "Grom'gol" }
	for _ = 1, R(1, 3) do for _, p in ipairs(way) do add(out, R(200, 900), p) end end
	add(out, R(600, 2400), some(R, way))
end
function KINDS.raids(R, e, out)
	add(out, R(400, 1200), "Orgrimmar")
	for _, p in ipairs(few(R, { "Booty Bay", "Dire Maul", "Felwood", "Orgrimmar", "Undercity", "Crossroads" }, R(2, 4))) do add(out, R(150, 420), p) end
	local raid = some(R, { "Blackrock Mountain", "Onyxia's Lair", "Zul'Gurub", "Ahn'Qiraj" })
	for _ = 1, R(1, 3) do add(out, R(900, 3600), raid) add(out, R(60, 400), some(R, { "Orgrimmar", "Undercity" })) end
end
local SHARE = { { "sits", 30 }, { "tours", 20 }, { "flies", 15 }, { "stations", 10 }, { "border", 10 }, { "tries", 5 }, { "boats", 5 }, { "raids", 5 } }

-- o: seed, drivers (200), hours (4), each(e, t) once a minute. Returns { caught = { { name, kind, at, steps } }, said, e }
function Eyes.evening(o)
	local e = o.e or Eyes.rider()
	local R, W = generator(o.seed or 1), e.r.W
	local secs, all = (o.hours or 4) * 3600, {}
	local names, kindOf, story = {}, {}, {}
	local A, B = "bcdfglmnprstvz", "aeiou"
	for i = 1, o.drivers or 200 do
		local function syl(n) return A:sub(n % 14 + 1, n % 14 + 1) .. B:sub(math.floor(n / 14) % 5 + 1, math.floor(n / 14) % 5 + 1) end
		local a, b = syl(i), syl(math.floor(i / 70) * 3 + i * 5)
		local name = (a:gsub("^%l", string.upper)) .. b .. "n " .. "Driver"
		local dice, kind = R(1, 100), nil
		for _, k in ipairs(SHARE) do dice = dice - k[2] if dice <= 0 then kind = k[1] break end end
		names[i], kindOf[name] = name, kind
		local me, steps, t = { oldAir = R() < 0.3 }, {}, R(0, 1800)
		local total = t
		while total < secs do
			local from = #steps
			KINDS[kind](R, e, steps, me)
			for k = from + 1, #steps do total = total + steps[k][1] end
		end
		local numbered, twice, order, sloppy = R() < 0.85, R() < 0.3, 1000 * i, R() * 0.25
		local before
		story[name] = {}
		for _, s in ipairs(steps) do
			if t >= secs then break end
			local spot = type(s[2]) == "string" and Eyes.spot(e, s[2]) or s[2]
			local so = {}
			for k, v in pairs(s[3] or {}) do so[k] = v end
			so.price = 20000 + i * 10
			if not numbered then so.order, so.ver = false, so.ver or "2.6.3" end
			story[name][#story[name] + 1] = { t, s[1], spot.name or spot.text, so.text }
			local at = t
			repeat
				order = order + 1
				local mine = {}
				for k, v in pairs(so) do mine[k] = v end
				if numbered then mine.order = order end
				mine.via = R() < 0.8 and "CHANNEL" or nil
				all[#all + 1] = { at, name, spot, mine }
				if twice then all[#all + 1] = { at + R() * 3, name, spot, { price = mine.price, order = mine.order, ver = mine.ver, state = mine.state, text = mine.text } } end
				at = at + R(80, 130)
			until at >= t + s[1]
			-- the last word from the place before comes late
			if before and R() < sloppy then
				local lateSay = { price = so.price, ver = so.ver, state = before[2].state, text = before[2].text, order = numbered and before[3] or false }
				local when = t + 2 + R() * 40
				all[#all + 1] = { when, name, before[1], lateSay }
				local again = {}
				for k, v in pairs(so) do again[k] = v end
				order = order + 1
				if numbered then again.order = order end
				if when + 6 < t + s[1] then all[#all + 1] = { when + 5, name, spot, again } end
			end
			before = { spot, so, order }
			if R() < 0.02 then all[#all + 1] = { t + s[1] - 0.5, name, false } end -- (closed, and open again at the next place)
			t = t + s[1]
		end
	end
	for i, x in ipairs(all) do x[5] = i end
	table.sort(all, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[5] < b[5] end)
	local gap = o.gap or 60
	local start, look, caught, seen = e.w.time, gap, {}, {}
	local function check(now)
		local open, places, inList = {}, {}, {}
		for key, d in pairs(W.drivers) do if e.said[d.name] == "open" and kindOf[d.name] then open[key] = d places[d.dest] = true end end
		for place in pairs(places) do for _, d in ipairs(W.DriverList.OpenFor(place)) do inList[d.key] = true end end
		local sunk, afterDear = {}, false
		for _, d in ipairs(W.UI.Drivers()) do
			if d.name == Eyes.DEAR then afterDear = true elseif afterDear then sunk[d.key] = true end
		end
		for key, d in pairs(open) do
			if (not inList[key] or sunk[key]) and not seen[key] then
				seen[key] = true
				caught[#caught + 1] = { name = d.name, kind = kindOf[d.name], at = now, offered = inList[key], sunk = sunk[key], story = story[d.name] }
			end
		end
		if o.each then o.each(e, now) end
	end
	for _, x in ipairs(all) do
		while x[1] >= look do
			if look > e.w.time - start then e.w:advance(look - (e.w.time - start)) end
			Eyes.decoy(e)
			check(look)
			look = look + gap
		end
		if x[1] > e.w.time - start then e.w:advance(x[1] - (e.w.time - start)) end
		if x[3] then
			Eyes.say(e, x[2], x[3], x[4])
			local d = Eyes.row(e, x[2]) -- (after every message the row says what the driver said; the lists are looked at every `gap` s)
			if d and e.said[x[2]] == "open" and d.state ~= "open" and not seen[d.key] then
				seen[d.key] = true
				caught[#caught + 1] = { name = d.name, kind = kindOf[d.name], at = x[1], story = story[d.name] }
			end
		else e.w:inject(x[2], "X~1", "WHISPER", e.r) end
	end
	return { caught = caught, said = #all, e = e, story = story, kindOf = kindOf, names = names }
end

return Eyes
end
