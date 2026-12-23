-- 2.9.9: a driver is at one place at a time, looked at from outside (written from the promise alone): what a rider gets of a
-- driver (W.DriverList.OpenFor, W.Booking, the order of UI.Drivers) while that driver's own messages name place after place.
-- The promise: only one who keeps going back and forth among four or more places far apart, a new one every few minutes, is
-- not offered, until about 15 minutes at one place. Everybody else stays as they are, whatever they do in an evening.
--   honest      a crew on tour, places tried out, flights, borders, city gates, stations, raids, boats, reloads, late messages
--   both ways   back and forth, with and without a version, slower and faster; and who tries to put another driver there
--   the evening 200 honest drivers with rough movement (WUBER_EYES_SEEDS: how many, usually 1; WUBER_EYES_HOURS: how long, usually half an hour)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "one place, eyes"
local T = ...
local eq, ok = T.eq, T.ok
local Eyes = dofile(T.dir .. "/lib/place_eyes.lua")(T)
local MIN = 60

local function test(name, fn)
	T.test("one place, eyes: " .. name, function()
		Eyes.land()
		local good, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
		Eyes.back()
		if not good then error(err, 0) end
	end)
end

local DRV = "Tour Driver"
local function clock(s) return s and ("%d:%02d"):format(math.floor(s / 60), s % 60) or "-" end

-- the driver is offered at every moment of these steps
local function fine(e, steps, o, what)
	local at, i = Eyes.play(e, DRV, steps, o)
	ok(not at, (what or "an honest driver") .. ": not offered after " .. clock(at) .. ", at step " .. tostring(i)
		.. " of " .. #steps .. " (" .. Eyes.standing(e, DRV) .. ")")
end
local function honest(name, build, o)
	test("honest, " .. name, function()
		local e = Eyes.rider()
		fine(e, build(e), o, name)
		T.clean(e.w)
	end)
end
local function times(n, list)
	local out = {}
	for _ = 1, n do for _, s in ipairs(list) do out[#out + 1] = s end end
	return out
end

---------------------------------------------------------------------------
-- Honest
---------------------------------------------------------------------------

honest("a crew on tour: ten places in three hours, some of them twice", function()
	return { { 25 * MIN, "Gadgetzan" }, { 20 * MIN, "Everlook" }, { 30 * MIN, "Light's Hope Chapel" }, { 14 * MIN, "Gadgetzan" },
		{ 25 * MIN, "Blackrock Mountain" }, { 9 * MIN, "Everlook" }, { 20 * MIN, "Gadgetzan" }, { 12 * MIN, "Booty Bay" },
		{ 7 * MIN, "Gadgetzan" }, { 20 * MIN, "Blackrock Mountain" } }
end)
honest("a crew summoned on every ten minutes, round the same three places, for two hours", function()
	return times(4, { { 10 * MIN, "Gadgetzan" }, { 10 * MIN, "Everlook" }, { 10 * MIN, "Light's Hope Chapel" } })
end)
honest("a crew looking for riders: twelve places, three minutes each, none of them twice", function()
	local out = {}
	for _, p in ipairs({ "Gadgetzan", "Everlook", "Light's Hope Chapel", "Blackrock Mountain", "Booty Bay", "Kargath", "Hammerfall",
		"Ratchet", "Cenarion Hold", "Camp Mojache", "Splintertree Post", "Stonard" }) do out[#out + 1] = { 3 * MIN, p } end
	out[#out + 1] = { 20 * MIN, "Gadgetzan" }
	return out
end)
honest("the wrong place set and set back, three times in an evening", function()
	return times(3, { { 20 * MIN, "Gadgetzan" }, { 40, "Everlook" }, { 15 * MIN, "Gadgetzan" }, { 15, "Booty Bay" } })
end)
honest("places tried out for a few seconds each, back to the first after every one", function()
	return { { 10 * MIN, "Ratchet" }, { 10, "Gadgetzan" }, { 10, "Ratchet" }, { 8, "Everlook" }, { 12, "Ratchet" }, { 10, "Booty Bay" }, { 20 * MIN, "Ratchet" } }
end)
honest("eight places looked through in two minutes, then the first again", function()
	return { { 10 * MIN, "Ratchet" }, { 15, "Gadgetzan" }, { 15, "Everlook" }, { 15, "Booty Bay" }, { 15, "Kargath" }, { 15, "Stonard" },
		{ 15, "Hammerfall" }, { 15, "Everlook" }, { 15, "Gadgetzan" }, { 20 * MIN, "Ratchet" } }
end)
honest("two places in turn, every two minutes, for an hour", function()
	return times(15, { { 2 * MIN, "Gadgetzan" }, { 2 * MIN, "Everlook" } })
end)
honest("Gadgetzan and its desert, all evening, with two long trips", function()
	local out = {}
	for _ = 1, 3 do
		for _ = 1, 10 do out[#out + 1] = { 40, "Gadgetzan" } out[#out + 1] = { 50, "Tanaris" } end
		out[#out + 1] = { 6 * MIN, "Everlook" }
		out[#out + 1] = { 3 * MIN, "Winterspring" }
	end
	return out
end)

local flight = Eyes.flight
for what, o in pairs({ ["paused in the air"] = { state = "paused" }, ["open in the air, as older ones are"] = { ver = "2.6.5" } }) do
	honest("three round trips by bird between Orgrimmar and Gadgetzan (" .. what .. ")", function(e)
		local out = {}
		for _ = 1, 3 do
			out[#out + 1] = { 5 * MIN, "Orgrimmar" }
			flight(e, out, "Orgrimmar", "Gadgetzan", o)
			out[#out + 1] = { 6 * MIN, "Gadgetzan" }
			flight(e, out, "Gadgetzan", "Orgrimmar", o)
		end
		return out
	end)
	honest("a rider who drives between errands: four cities and towns by bird (" .. what .. ")", function(e)
		local out, way = {}, { "Undercity", "Tarren Mill", "Hammerfall", "Undercity", "Light's Hope Chapel", "Undercity", "Kargath", "Booty Bay" }
		for i = 1, #way - 1 do
			out[#out + 1] = { 4 * MIN, way[i] }
			flight(e, out, way[i], way[i + 1], o)
		end
		out[#out + 1] = { 10 * MIN, "Booty Bay" }
		return out
	end)
end

-- standing where several zones meet: the game says now this zone, now that one
local function border(name, cont, wx, wy, maps, secs)
	honest("standing where zones meet, " .. name, function(e)
		local out, n = {}, 0
		while n < 40 * MIN do
			for _, m in ipairs(maps) do
				out[#out + 1] = { secs, type(m) == "string" and m or Eyes.point(e, cont, wx, wy, m) }
				n = n + secs
			end
		end
		return out
	end)
end
border("Ashenvale, the Barrens and Stonetalon every 12 seconds", 1, 1200, -1000, { 1440, 1413, 1442 }, 12)
border("Ashenvale, the Barrens and Stonetalon every two minutes", 1, 1200, -1000, { 1440, 1413, 1442, 1413 }, 120)
border("Tirisfal, Silverpine and the Western Plaguelands", 0, 1100, -200, { 1420, 1421, 1422 }, 100)
border("Hillsbrad, Alterac and Silverpine", 0, 100, -100, { 1424, 1416, 1421 }, 100)
border("Elwynn, Duskwood, Westfall and Redridge", 0, -9900, -100, { 1429, 1431, 1436 }, 100)
border("Tanaris, Un'Goro and the Needles", 1, -6500, -2500, { 1446, 1449, 1441 }, 100)
border("inside Blackrock Mountain", 0, -7400, -1100, { 1427, 1428, "Blackrock Mountain" }, 100)
honest("in and out of the gates: Orgrimmar and Durotar, and once an hour the Barrens", function(e)
	local gate = Eyes.point(e, 1, 1350, -4380, 1411)
	local out = {}
	for _ = 1, 2 do
		for _ = 1, 12 do out[#out + 1] = { 70, "Orgrimmar" } out[#out + 1] = { 50, gate } end
		out[#out + 1] = { 4 * MIN, "Crossroads" }
	end
	return out
end)
honest("Undercity, the glades above it and the Monastery, all evening", function(e)
	local above = Eyes.point(e, 0, 1900, 250, 1420)
	return times(12, { { 150, "Undercity" }, { 60, above }, { 150, "Scarlet Monastery" }, { 60, above } })
end)
honest("towns of one zone: Ratchet, Crossroads, Wailing Caverns", function()
	return times(10, { { 3 * MIN, "Ratchet" }, { 3 * MIN, "Crossroads" }, { 3 * MIN, "Wailing Caverns" } })
end)

-- a crew with Warlocks at several places: the message names the first station that is open now
honest("stations: the first one drops out for half a minute now and then, the second too", function()
	return { { 12 * MIN, "Orgrimmar" }, { 40, "Gadgetzan" }, { 8 * MIN, "Orgrimmar" }, { 30, "Gadgetzan" }, { 14 * MIN, "Orgrimmar" },
		{ 30, "Gadgetzan" }, { 35, "Everlook" }, { 30, "Gadgetzan" }, { 10 * MIN, "Orgrimmar" }, { 45, "Gadgetzan" }, { 12 * MIN, "Orgrimmar" } }
end)
honest("stations: a bad line, the first two in and out for ten minutes", function()
	return { { 12 * MIN, "Orgrimmar" }, { 45, "Gadgetzan" }, { 60, "Orgrimmar" }, { 45, "Gadgetzan" }, { 30, "Everlook" }, { 90, "Orgrimmar" },
		{ 40, "Gadgetzan" }, { 20 * MIN, "Orgrimmar" } }
end)
honest("captain and summoner change: the crew's place is where the one who summons stands", function()
	return { { 15 * MIN, "Gadgetzan" }, { 5 * MIN, "Everlook" }, { 60, "Gadgetzan" }, { 10 * MIN, "Everlook" }, { 5 * MIN, "Light's Hope Chapel" },
		{ 90, "Everlook" }, { 20 * MIN, "Light's Hope Chapel" } }
end)
honest("a raid evening: gather, buffs in four places, the raid, the city, the raid again", function()
	return { { 15 * MIN, "Orgrimmar" }, { 5 * MIN, "Booty Bay" }, { 6 * MIN, "Dire Maul" }, { 5 * MIN, "Felwood" }, { 4 * MIN, "Orgrimmar" },
		{ 25 * MIN, "Blackrock Mountain" }, { 4 * MIN, "Orgrimmar" }, { 40 * MIN, "Blackrock Mountain" }, { 5 * MIN, "Onyxia's Lair" }, { 15 * MIN, "Orgrimmar" } }
end)
honest("the boat between Ratchet and Booty Bay, six crossings, the zeppelin to Grom'gol once", function()
	return { { 6 * MIN, "Ratchet" }, { 4 * MIN, "Booty Bay" }, { 5 * MIN, "Ratchet" }, { 5 * MIN, "Booty Bay" }, { 4 * MIN, "Grom'gol" }, { 6 * MIN, "Booty Bay" },
		{ 5 * MIN, "Ratchet" }, { 6 * MIN, "Booty Bay" }, { 20 * MIN, "Ratchet" } }
end)
honest("place names of other versions and languages", function(e)
	local out = {}
	local at = {}
	for _, p in ipairs({ "Ratchet", "Feathermoon Stronghold", "Camp Taurajo", "Crossroads" }) do at[p] = Eyes.spot(e, p) end
	for _ = 1, 8 do
		for _, t in ipairs({ { "Ratchet", "Ratchet" }, { "Ratchet", "Ratschet" }, { "Ratchet", "Das Brachland" }, { "Ratchet", "The Barrens" }, { "Ratchet", "ratchet docks" } }) do
			out[#out + 1] = { 70, at[t[1]], { text = t[2] } }
		end
	end
	return out
end)
honest("one town by its old and its new name, its zone and nothing", function(e)
	local s = Eyes.spot(e, "Feathermoon Stronghold")
	return times(8, { { 70, s, { text = "Feathermoon" } }, { 70, s, { text = "Feralas" } }, { 70, s, { text = "Feathermoon Stronghold" } }, { 70, s, { text = "Unknown" } }, { 70, s, { text = "" } } })
end)
honest("a new town, which goes out as its zone", function(e)
	local s = Eyes.spot(e, "Camp Taurajo")
	return times(10, { { 70, s }, { 70, s, { text = "Camp Taurajo" } }, { 70, s, { text = "Die Brachen" } } })
end)

test("honest, a crew on tour whose messages come late, twice and on every way there is", function()
	for _, numbered in ipairs({ true, false }) do
		local e = Eyes.rider()
		local way = { "Gadgetzan", "Everlook", "Light's Hope Chapel", "Blackrock Mountain", "Gadgetzan", "Booty Bay", "Everlook" }
		local bad
		for i, p in ipairs(way) do
			for n = 1, 12 do -- (twelve minutes)
				Eyes.decoy(e)
				local num = numbered and 100 * i + n or false
				Eyes.say(e, DRV, p, { order = num, via = "CHANNEL" })
				Eyes.say(e, DRV, p, { order = num })
				if n <= 2 and i > 1 then -- the last word from the place before comes late: half a minute, a minute
					e.w:advance(4)
					Eyes.say(e, DRV, way[i - 1], { order = numbered and 100 * (i - 1) + 12 or false })
					e.w:advance(4)
					Eyes.say(e, DRV, p, { order = num })
				end
				e.w:advance(3)
				local s = Eyes.standing(e, DRV)
				if s ~= "offered" and not bad then bad = "stop " .. i .. ", minute " .. n .. ": " .. s end
				e.w:advance(50)
			end
		end
		ok(not bad, (numbered and "with" or "without") .. " order numbers: " .. tostring(bad))
		T.clean(e.w)
	end
end)

test("honest, closed and open again at every place, reloads and a short logout", function()
	local e = Eyes.rider()
	for i, p in ipairs({ "Gadgetzan", "Gadgetzan", "Everlook", "Everlook", "Gadgetzan", "Light's Hope Chapel", "Light's Hope Chapel", "Gadgetzan", "Everlook" }) do
		e.order[DRV] = nil -- (a client that starts anew counts anew)
		fine(e, { { (i % 3 + 4) * MIN, p } }, nil, "stop " .. i)
		e.w:inject(DRV, "X~1", "WHISPER", e.r)
		e.w:advance(i % 2 == 0 and 5 or 90)
	end
	T.clean(e.w)
end)

-- (found by trying 20,000 tours of eleven: one in 300 is like it. No place twice, but a few lie in the same part of the land)
honest("a crew summoned on every three minutes: ten places, none of them twice", function()
	local out = {}
	for _, p in ipairs({ "Crossroads", "Tarren Mill", "Light's Hope Chapel", "Wailing Caverns", "Scarlet Monastery", "Splintertree Post",
		"Onyxia's Lair", "Revantusk Village", "Brackenwall Village", "Zul'Farrak" }) do out[#out + 1] = { 170, p } end
	return out
end)
honest("a crew at four places: the captain clicks where the next rider is, four to seven minutes at each, for two hours", function(e)
	local R, out, at = Eyes.generator(4), {}, nil
	local set = { "Orgrimmar", "Gadgetzan", "Booty Bay", "Everlook" }
	for _ = 1, 22 do
		local p repeat p = set[R(1, 4)] until p ~= at
		at = p
		out[#out + 1] = { R(4 * MIN, 7 * MIN), p }
	end
	return out
end)
honest("a crew at four places, each of the first three away for a minute or two every ten minutes", function(e)
	local R, out, t, last = Eyes.generator(8), {}, 0, nil
	local set, back, gone = { "Orgrimmar", "Gadgetzan", "Booty Bay", "Everlook" }, { 0, 0, 0 }, {}
	for i = 1, 3 do gone[i] = R(60, 600) end
	while t < 7200 do
		for i = 1, 3 do if t >= gone[i] then back[i] = t + R(60, 120) gone[i] = back[i] + R(300, 900) end end
		local p = t >= back[1] and set[1] or t >= back[2] and set[2] or t >= back[3] and set[3] or set[4]
		if p == last then out[#out][1] = out[#out][1] + 10 else out[#out + 1] = { 10, p } end
		last, t = p, t + 10
	end
	return out
end, { every = 60 })

---------------------------------------------------------------------------
-- Back and forth
---------------------------------------------------------------------------

-- an order of places (F Feathermoon, B Booty Bay, H Mount Hyjal, L Light's Hope): minutes, place
local REAL = { { 2, "Feathermoon" }, { 2, "Booty Bay" }, { 4, "Mount Hyjal" }, { 8, "Feathermoon" }, { 6, "Light's Hope" }, { 2, "Feathermoon" },
	{ 2, "Light's Hope" }, { 2, "Booty Bay" }, { 2, "Light's Hope" }, { 16, "Feathermoon", quiet = true }, { 6, "Mount Hyjal" }, { 2, "Light's Hope" }, { 2, "Booty Bay" },
	{ 2, "Light's Hope" }, { 2, "Mount Hyjal" }, { 2, "Feathermoon" }, { 2, "Booty Bay" }, { 2, "Light's Hope" }, { 2, "Mount Hyjal" }, { 2, "Feathermoon" } }

local function pattern(e, unit, o, skipQuiet)
	local out = {}
	for _, s in ipairs(REAL) do
		local spot = Eyes.spot(e, s[2])
		if o and o.bare then spot = { text = s[2] } end
		out[#out + 1] = { (skipQuiet and s.quiet and 2 or s[1]) * unit, spot }
	end
	return out
end
-- runs the pattern (as often as asked) and says when the driver was first left out; from then on they stay out while it goes on
local function outAfter(e, unit, say, rounds, skipQuiet, every)
	local first, back
	local t0 = e.w.time
	for _ = 1, rounds or 1 do
		Eyes.play(e, DRV, pattern(e, unit, say, skipQuiet), { every = every or math.min(120, 2 * unit), say = say, watch = function(_, _, s)
			if s == "left out" and not first then first = e.w.time - t0 end
			if first and s == "offered" and not back then back = e.w.time - t0 end
			ok(not s:find("^half"), "the list, the booking and the order of the rows agree: " .. s)
		end })
	end
	return first, back
end

test("back and forth (no version, no position, every two minutes) is left out within the hour", function()
	local e = Eyes.rider()
	local at, back = outAfter(e, MIN, { bare = true })
	print("      real pattern: left out after " .. clock(at) .. (back and ", offered again at " .. clock(back) or ""))
	ok(at, "left out")
	T.clean(e.w)
end)
for _, c in ipairs({ { "with a version, a position and order numbers", MIN, {} }, { "every minute", 30, {} }, { "every twenty seconds", 10, {} },
	{ "every two and a half minutes", 75, {}, 2 }, { "over the channel", MIN, { via = "CHANNEL" } } }) do
	test("the same places in turn, " .. c[1] .. ": left out", function()
		local e = Eyes.rider()
		local at, back = outAfter(e, c[2], c[3], c[4] or (c[2] < 30 and 3 or 2), true, c[2] < 30 and 10 or nil)
		print("      " .. c[1] .. ": left out after " .. clock(at) .. (back and ", offered again at " .. clock(back) or ""))
		ok(at, "left out")
		ok(not back, "and stays out while it goes on (offered again after " .. clock(back) .. ")")
		T.clean(e.w)
	end)
end

test("who was left out is offered again after about 15 minutes at one place, not sooner", function()
	local e = Eyes.rider()
	ok(outAfter(e, MIN, {}, 2, true), "setup: left out")
	local t0, at = e.w.time, nil
	Eyes.play(e, DRV, { { 25 * MIN, "Gadgetzan" } }, { every = 40, watch = function(_, _, s) if s == "offered" and not at then at = e.w.time - t0 end end })
	print("      offered again after " .. clock(at) .. " at one place")
	ok(at and at >= 12 * MIN and at <= 18 * MIN, "offered again after " .. clock(at))
	fine(e, { { 10 * MIN, "Gadgetzan" }, { 20 * MIN, "Everlook" } }, nil, "one honest move after that")
	T.clean(e.w)
end)

-- somebody else's words about a driver
local VICTIM, BAD = "Good Driver", "Bad Neighbour"
local FAR = { "Everlook", "Booty Bay", "Light's Hope Chapel", "Stonard" }
local function hold(e) Eyes.decoy(e) Eyes.say(e, VICTIM, "Gadgetzan") end
test("nobody puts another driver there: messages over the community, the guild and the group, and from a name like theirs", function()
	local e = Eyes.rider()
	for i = 1, 60 do
		if i % 2 == 1 then hold(e) end
		local spot = FAR[i % 4 + 1]
		local text = Eyes.say(e, VICTIM, spot, { build = true, order = false })
		for _, chat in ipairs({ "GUILD", "PARTY", "RAID" }) do e.w:inject(VICTIM, text, chat, e.r) end
		for _, name in ipairs({ "Good Drivers", "Good Drive", "Good Drivér", "Goode Driver", "Bad Neighbour" }) do e.w:inject(name, text, "WHISPER", e.r) end
		e.w:advance(30)
		local s = Eyes.standing(e, VICTIM)
		eq(s, "offered", "after " .. i .. " rounds")
		eq(Eyes.row(e, VICTIM).dest, "Gadgetzan", "their row stays at their place")
	end
end)

test("nobody puts another driver there: names passed on and tables that place them elsewhere", function()
	local e = Eyes.rider()
	local W = e.r.W
	for i = 1, 60 do
		if i % 2 == 1 then hold(e) end
		local place = FAR[i % 4 + 1]
		Eyes.say(e, BAD, "Everlook")
		-- (every reader of a row somebody else tells of: the calls of the list build itself)
		local RR = W.Mod("Net.RingRider")
		local row = { key = W.Key(VICTIM), name = VICTIM, dest = place, price = 20000, state = "open", age = 0, ver = W.VERSION }
		for _, f in ipairs({ "addTold", "told", "heardM" }) do if type(RR[f]) == "function" then pcall(RR[f], row, W.Key(BAD)) end end
		e.w:inject(BAD, "K~1~" .. VICTIM, "WHISPER", e.r)
		e.w:advance(30)
		eq(Eyes.standing(e, VICTIM), "offered", "after " .. i .. " rounds")
	end
end)

test("two drivers of one name, one here and one in the community from another world: the one here stays", function()
	local e = Eyes.rider()
	local W = e.r.W
	local C = W.Mod("Net.Community")
	local was = W.IsCommunityChannel
	W.IsCommunityChannel = function(_, name) return name == "Elsewhere" end
	e.w:joinChannel(e.r, "Elsewhere")
	ok(C, "setup")
	local bad
	for i = 1, 90 do -- (45 minutes)
		if i % 2 == 1 then hold(e) end
		Eyes.say(e, VICTIM, FAR[i % 4 + 1], { via = "CHANNEL", chan = "Elsewhere", order = false })
		e.w:advance(1)
		hold(e)
		e.w:advance(1)
		local s = Eyes.standing(e, VICTIM)
		if s ~= "offered" and not bad then bad = clock(i * 30) .. ": " .. s end
		e.w:advance(28)
	end
	W.IsCommunityChannel = was
	ok(not bad, tostring(bad))
end)

-- (the row of a name is one: what the other one said last must not count as the first one's own place when their table comes)
test("two drivers of one name: the other one's places do not count when the one here answers with a table of their own", function()
	local e = Eyes.rider()
	local W = e.r.W
	local RL, TT = W.Mod("Net.RingList"), W.Mod("Net.RingTurn").TT
	local was = W.IsCommunityChannel
	W.IsCommunityChannel = function(_, name) return name == "Elsewhere" end
	e.w:joinChannel(e.r, "Elsewhere")
	local read, bad = 0, nil
	for i = 1, 45 do
		hold(e)
		e.w:advance(20)
		Eyes.say(e, VICTIM, FAR[i % 4 + 1], { via = "CHANNEL", chan = "Elsewhere", order = false })
		e.w:advance(2)
		TT.asked[W.Key(VICTIM)] = { at = e.r.env.GetTime() - 1 } -- (asked for the list a moment ago)
		local rows = TT.st.rows
		e.w:inject(VICTIM, W.Encode("Z", unpack((RL.buildZ("f", { { name = VICTIM, state = "o", price = 20000, age = 0, mark = 1 } }, nil, "Gadgetzan")))), "WHISPER", e.r)
		read = read + (TT.st.rows > rows and 1 or 0)
		e.w:advance(8)
		hold(e)
		e.w:advance(1)
		local s = Eyes.standing(e, VICTIM)
		if s ~= "offered" and not bad then bad = clock(i * 31) .. ": " .. s end
		e.w:advance(9)
	end
	W.IsCommunityChannel = was
	ok(read >= 40, "setup: the tables were read: " .. read)
	ok(not bad, "the one who never left Gadgetzan is not offered after " .. tostring(bad))
	T.clean(e.w)
end)

---------------------------------------------------------------------------
-- A ride already agreed
---------------------------------------------------------------------------

-- one world where the pattern runs alone says when the driver is left out; in a second one something is agreed just before that
local function justBefore(secs, fn)
	local steps = function(e) local out = {} for _ = 1, 2 do for _, s in ipairs(pattern(e, 30, {}, true)) do out[#out + 1] = s end end return out end
	local function walk(e, at)
		local t0, done = e.w.time, false
		for _, s in ipairs(steps(e)) do
			local till = e.w.time + s[1]
			while e.w.time < till do
				Eyes.decoy(e)
				Eyes.say(e, DRV, s[2])
				e.w:advance(1)
				local t = e.w.time - t0
				if not at and Eyes.standing(e, DRV) == "left out" then return t end
				if at and not done and t >= at - secs then done = true fn(e, "agree") end
				if at and done and t >= at then fn(e, "look") if t > at + 90 then return Eyes.standing(e, DRV) end end
				e.w:advance(14)
			end
		end
	end
	local at = walk(Eyes.rider())
	ok(at, "setup: left out some time")
	local e = Eyes.rider()
	walk(e, at)
	fn(e, "end")
	T.clean(e.w)
end
-- once nothing is agreed any more, the driver's next word puts them where the first world had them: they were past it all along
local function nowLeftOut(e)
	Eyes.say(e, DRV, "Gadgetzan")
	e.w:advance(1)
	eq(e.r.W.LetDown(e.r.W.Key(DRV)), false, "setup: they let nobody down")
	eq(Eyes.standing(e, DRV), "left out", "once the ride is over")
end

test("a ride already agreed stays as it is when its driver is left out", function()
	local id
	justBefore(20, function(e, what)
		local W = e.r.W
		if what == "agree" then
			local ride = W.RequestRide(W.Key(DRV))
			ok(ride, "setup: the request goes out")
			id = ride.id
			e.w:advance(1)
			e.w:inject(DRV, "A~1~" .. id .. "~20000~" .. DRV, "WHISPER", e.r)
			e.w:advance(1)
			eq(W.ride and W.ride.state, "accepted", "setup: the driver says yes")
		elseif what == "look" then
			ok(W.ride and W.ride.id == id and W.RideActive() and W.ride.state == "accepted", "the ride goes on: " .. tostring(W.ride and W.ride.state))
			eq(Eyes.row(e, DRV) and Eyes.row(e, DRV).state, "open", "and its driver stands as they say")
		else
			ok(W.CancelRide(), "setup: the ride is called off")
			W.ClearRide()
			nowLeftOut(e)
		end
	end)
end)
test("a request on its way is answered as ever when its driver is left out meanwhile", function()
	local id, answered
	justBefore(16, function(e, what)
		local W = e.r.W
		if what == "agree" then
			local ride = W.RequestRide(W.Key(DRV))
			ok(ride, "setup: the request goes out")
			id = ride.id
		elseif what == "look" and not answered then
			answered = true
			eq(W.ride and W.ride.id == id and W.ride.state, "requesting", "the request still waits")
			e.w:inject(DRV, "A~1~" .. id .. "~20000~" .. DRV, "WHISPER", e.r)
			e.w:advance(0.5)
			eq(W.ride and W.ride.id == id and W.ride.state, "accepted", "the driver's yes counts")
		elseif what == "end" then
			eq(W.ride and W.ride.id == id and W.ride.state, "accepted", "the ride stands")
			ok(W.CancelRide(), "setup: the ride is called off")
			W.ClearRide()
			nowLeftOut(e)
		end
	end)
end)
test("a place in the driver's line stays when the driver is left out", function()
	local id
	justBefore(20, function(e, what)
		local W = e.r.W
		if what == "agree" then
			local ride = W.RequestRide(W.Key(DRV))
			ok(ride, "setup: the request goes out")
			id = ride.id
			e.w:advance(1)
			e.w:inject(DRV, "Q~1~" .. id .. "~2", "WHISPER", e.r)
			e.w:inject(DRV, "A~1~" .. id .. "~20000~" .. DRV .. "~2", "WHISPER", e.r)
			e.w:advance(1)
		elseif what == "look" then
			ok(W.ride and W.ride.id == id and W.RideActive(), "still in the line: " .. tostring(W.ride and W.ride.state))
		end
	end)
end)
test("a raincheck already given can be used when its driver is left out", function()
	justBefore(20, function(e, what)
		local W = e.r.W
		if what == "agree" then
			W.db.rainchecks = { abcd1234 = { driverKey = W.Key(DRV), driver = DRV, addr = DRV, service = DRV, cover = 20000, expires = e.r.env.time() + 86400, state = "active",
				rideId = "old1", at = e.r.env.time() - 600 } }
			local id, cover = W.Raincheck.ForDriver(Eyes.row(e, DRV))
			eq(id, "abcd1234", "setup: the rider holds a paid raincheck of this driver")
			eq(cover, 20000, "setup: worth")
		elseif what == "end" then
			local ride, why = W.RequestRide(W.Key(DRV))
			ok(ride, "the raincheck cannot be used: " .. tostring(why))
			eq(ride.voucher, "abcd1234", "the request names it")
		end
	end)
end)

---------------------------------------------------------------------------
-- Every place that shows a driver says the same
---------------------------------------------------------------------------

test("the tile, the map, the prices, the booking, the list and the click agree, left out and offered again", function()
	local e = Eyes.rider()
	local W = e.r.W
	local KEY = nil
	local function look(what)
		local d = Eyes.row(e, DRV)
		KEY = d.key
		local tile
		for _, x in ipairs(W.DriverList.PlaceSummary()) do if W.SamePlace(x.place, d.dest) then tile = x end end
		local out = { tile = (tile and tile.open or 0) > 0, booking = #W.Booking.Plan(d.dest).drivers > 0, offer = #W.DriverList.OpenFor(d.dest) > 0 }
		local M = W.UI.Map
		if type(M) == "table" and type(M.DriversTo) == "function" then out.map = M.DriversTo({ name = W.ExactPlace(d.dest).name }) > 0 end
		local lo = W.DriverList.PriceRange(d.dest)
		out.prices = lo ~= nil and lo ~= 0
		return out, d
	end
	local function agree(want, when)
		local out, d = look()
		for k, v in pairs(out) do eq(v, want, when .. ": " .. k .. " at " .. d.dest) end
		return d
	end
	Eyes.say(e, DRV, "Gadgetzan")
	e.w:advance(5)
	agree(true, "before")
	ok(outAfter(e, MIN, {}, 2, true), "setup: left out")
	e.w:advance(5)
	agree(false, "left out")
	local ride = W.RequestRide(KEY)
	eq(ride, nil, "left out: a click asks nobody")
	Eyes.play(e, DRV, { { 17 * MIN, Eyes.row(e, DRV).dest } }, { every = 60 })
	e.w:advance(5)
	agree(true, "offered again")
	ok(W.RequestRide(KEY), "offered again: a click asks them")
	T.clean(e.w)
end)

-- (what one player's Wuber thinks of a driver stays with that player: the table it gives to another says the driver's own word)
test("a table for somebody else says of a driver who is left out what the driver said", function()
	local e = Eyes.rider()
	local W = e.r.W
	ok(outAfter(e, MIN, {}, 2, true), "setup: left out")
	local RL = W.Mod("Net.RingList")
	local said, was, parse = nil, RL.buildZ, RL.parseQ
	RL.buildZ = function(kind, rows, ...)
		for _, x in ipairs(rows) do if x.name == DRV then said = said or x.state end end
		return was(kind, rows, ...)
	end
	ok(RL.ensure(), "setup: lists are on")
	RL.parseQ = function() return { place = "", turn = true, packed = true } end
	RL.turnTable("cal brown", {}, nil, e.r.env.GetTime())
	RL.parseQ, RL.buildZ = parse, was
	eq(said, "open", "in the table")
	T.clean(e.w)
end)

---------------------------------------------------------------------------
-- An evening
---------------------------------------------------------------------------

local SEEDS, FIRST = tonumber(os.getenv("WUBER_EYES_SEEDS") or "") or 1, tonumber(os.getenv("WUBER_EYES_FIRST") or "") or 1
local HOURS = tonumber(os.getenv("WUBER_EYES_HOURS") or "") or 0.5
for seed = FIRST, FIRST + SEEDS - 1 do
	test("200 honest drivers for an evening, seed " .. seed .. ": every one of them is offered at every moment", function()
		local out = Eyes.evening({ seed = seed, hours = HOURS, gap = 900 })
		local list = {}
		for _, c in ipairs(out.caught) do list[#list + 1] = c.kind .. " after " .. clock(c.at) end
		eq(#out.caught, 0, "left out (" .. table.concat(list, ", ") .. "), of 200 drivers and " .. out.said .. " messages")
	end)
end
