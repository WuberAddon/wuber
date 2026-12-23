-- (2.7.0) The flight masters' new towns never reach a 2.6.5 copy by a name or a code it does not know.
-- A 2.6.5 copy knows 79 places (tests/net/rest_265_test.lua pins their order). What it does with a place it does not know:
--   a beacon's dest (2.6.5 Net/Beacons.lua:144 -> Core/Places.lua:499 W.ValidDest): not a place, not its map's name ->
--     the place at the driver's position or "Unknown" (never an error, but no longer the zone it showed before);
--   a ring list's place code (2.6.5 Net/RingList.lua:519-525 placeRead): a number past its 79 -> false, and every row at
--     that place is dropped as bad (parseZ 583-591): the driver would vanish from its list;
--   a wish (2.6.5 Net/Bounty.lua:286-289): knownPlace -> nil -> the W is dropped quietly;
--   a shared flight price (2.6.5 Core/Flights.lua:111-126, 226-229): FLY.places -> nil -> that one entry is dropped.
-- So a new town travels as its zone (W.PlaceWire), exactly what a 2.6.5 driver standing there sends, and gets no code.
-- The 2.6.5 decoder here is the real one: tests/fixtures/v265/Places.lua is git show v2.6.5:Wuber/Core/Places.lua,
-- loaded beside the live client; the ring lists are read by the live parseZ (unchanged since v2.6.5) over a place
-- table of the 79.
-- lua tests/run.lua "flight places wire"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

-- The 2.6.5 Core.Places, loaded into a copy of this client's W (its own W.PLACES, W.ValidDest, W.ExactPlace).
local function places265(c)
	local chunk = assert(loadfile(T.dir .. "/fixtures/v265/Places.lua"))
	setfenv(chunk, c.env)
	local old = setmetatable({}, { __index = c.W })
	old.Module = function() return {} end
	chunk("Wuber", old)
	return old
end

local function nodeSpot(W, id, dx)
	local n = W.TAXI.nodes[id]
	local mapID = n[2] == 1 and 1414 or 1415
	local x, y = H.fromWorld(n[2], n[3] + (dx or 0), n[4], mapID)
	return { mapID = mapID, x = x, y = y, zone = "Somewhere", sub = "" }
end

local function pair(faction)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = faction or "Alliance" })
	return w, r
end

test("flight places wire: the fixture is 2.6.5's place table (79 places, no new town)", function()
	local w, r = pair()
	local old = places265(r)
	eq(#old.PLACES, 79, "79 places")
	for i = 1, 79 do eq(old.PLACES[i].name, r.W.PLACES[i].name, "place " .. i .. " as today") end
	eq(old.ExactPlace("Astranaar"), nil, "2.6.5 does not know Astranaar")
	eq(select(1, old.ValidDest("Astranaar")), "Unknown", "so a beacon naming it would show Unknown there")
	eq(select(2, old.ValidDest("Astranaar")), false, "and a wish for it is dropped (Bounty knownPlace needs ok)")
	T.clean(w)
end)

test("flight places wire: every new town's beacon reads on 2.6.5 as before (its zone), never the new name, never an error", function()
	local w, r = pair()
	local W, old = r.W, places265(r)
	local Beacons = W.Mod("Net.Beacons")
	for i = W.PLACES_WIRE_MAX + 1, W.PLACES_WIRE_MAX + 27 do -- (the 2.9.8 places: tests/v297/places_new_test.lua)
		local p = W.PLACES[i]
		eq(p.since, "2.7.0", p.name .. " is one of the 27 towns")
		local s = nodeSpot(W, p.taxi[1], 30)
		local args = { Beacons.beaconArgs({ dest = p.name, mapID = s.mapID, x = s.x, y = s.y, price = 10000, service = "",
			state = "open", team = 1, seats = 0, badge = "", queue = 0 }) }
		local sent = args[1]
		ok(sent ~= p.name, p.name .. " is not sent by its name (sent: " .. tostring(sent) .. ")")
		if p.wire then eq(sent, p.wire, p.name .. " goes as its zone") end
		local okV, shown, passed = pcall(old.ValidDest, old.CleanDest(sent), s.mapID, s.x, s.y)
		ok(okV, p.name .. ": 2.6.5 reads it without an error")
		ok(shown ~= p.name, p.name .. ": 2.6.5 never shows a name it does not know")
		if p.wire and old.ExactPlace(p.wire) then
			eq(shown, old.ExactPlace(p.wire).name, p.name .. ": 2.6.5 shows the zone, as a 2.6.5 driver there makes it")
			eq(passed, true, p.name .. ": and may whisper it")
		end
		-- the same beacon on 2.7.0: the town again (same faction only: an Alliance rider here)
		local LET = "abcdefghijklmnopqrstuvwxyz"
		local dname = "Zz Dr" .. LET:sub(i % 26 + 1, i % 26 + 1) .. LET:sub(math.floor(i / 26) + 1, math.floor(i / 26) + 1)
		local key = W.Key(dname)
		Beacons.heardBeacon(dname, dname, key, { sent, tostring(s.mapID), tostring(math.floor(s.x * 1000 + 0.5)),
			tostring(math.floor(s.y * 1000 + 0.5)), "10000", "", "open", "1", "3", "A", "2.7.0", "", "0" }, "2", "CHANNEL", false)
		local d = W.drivers[key]
		if p.side ~= "H" and p.wire then
			eq(d and d.dest, p.name, p.name .. ": a 2.7.0 Alliance rider sees the town")
		elseif p.side ~= "H" then
			ok(d ~= nil, p.name .. ": heard (its zone is not known here: the driver's own zone went, as 2.6.5 sends it)")
		else
			ok(d and d.dest ~= p.name, p.name .. ": a Horde town is never an Alliance rider's place")
		end
		eq(d and d.destWire, W.CleanDest(sent), p.name .. ": the R names what was sent")
	end
	-- a place 2.6.5 knows is sent as before
	eq((Beacons.beaconArgs({ dest = "Ratchet", price = 10000, state = "open" })), "Ratchet", "Ratchet as Ratchet")
	T.clean(w)
end)

test("flight places wire: the R names the zone; the 2.7.0 driver takes it as her town", function()
	local w, r = pair()
	local W = r.W
	eq(W.PlaceFromWire("Ashenvale", "Astranaar"), "Astranaar", "my beacon's town, named back as its zone")
	eq(W.PlaceFromWire("Ashenvale", "Splintertree Post"), "Ashenvale", "an older town: the text as it came")
	eq(W.PlaceFromWire("The Barrens", "Astranaar"), "The Barrens", "another zone: as it came")
	eq(W.PlaceFromWire("Ratchet", nil), "Ratchet", "no beacon: as it came")
	T.clean(w)
end)

test("flight places wire: ring lists carry no place code 2.6.5 does not know; 2.6.5's reader keeps every row", function()
	local w, r = pair("Horde")
	local W = r.W
	local RL = W.Mod("Net.RingList")
	local rows = {
		{ name = "Aa Test", state = "o", price = 5000, age = 10, mark = 1, place = "Camp Taurajo" },
		{ name = "Ab Test", state = "o", price = 5000, age = 10, mark = 1, place = "Ratchet" },
		{ name = "Ac Test", state = "o", price = 5000, age = 10, mark = 1, place = "Bloodvenom Post" },
		{ name = "Ad Test", state = "o", price = 5000, age = 10, mark = 1, place = "Rog'mar" },
	}
	local fz = RL.buildZ("f", rows)
	for code in fz[3]:gmatch("#(%w%w)") do
		local n = 0
		for k = 1, W.PLACES_WIRE_MAX do if RL.placeCode(k) == code then n = k end end
		ok(n >= 1 and n <= W.PLACES_WIRE_MAX, "code #" .. code .. " is one of the 79")
	end
	ok(not fz[3]:find("Taurajo", 1, true) and not fz[3]:find("Bloodvenom", 1, true), "no new name in the places field: " .. fz[3])
	-- read by 2.6.5: the same parseZ over its 79 places
	local all = W.PLACES
	local old = {}
	for i = 1, W.PLACES_WIRE_MAX do old[i] = all[i] end
	W.PLACES = old
	local okZ, m = pcall(RL.parseZ, fz) -- (the fields as W.Decode gives them: rest_265_test reads its Z the same way)
	W.PLACES = all
	ok(okZ and m, "2.6.5 reads the Z: " .. tostring(m) .. " / f3 " .. tostring(fz[3]))
	eq(m and m.bad, 0, "no row dropped")
	eq(m and #m.rows, 4, "every row read")
	local at = {}
	for _, row in ipairs(m and m.rows or {}) do at[row.name] = row.place end
	eq(at["Aa Test"], "The Barrens", "Camp Taurajo reads as its zone")
	eq(at["Ab Test"], "Ratchet", "Ratchet as Ratchet")
	eq(at["Ac Test"], "Felwood", "Bloodvenom Post as Felwood")
	eq(at["Ad Test"], "The Riverglades", "Rog'mar as its zone (a text: 2.6.5 has no code for it)")
	-- the 2.6.4 form (M): the same places as text
	local fm = RL.buildM("f", rows)
	ok(not fm[3]:find("Taurajo", 1, true), "M: no new name: " .. fm[3])
	-- the check codes hash what travels, so a 2.7.0 rider's code for a driver at Astranaar is a 2.6.5 driver's for Ashenvale
	eq(RL.code("aa test", "o", 5000, "Astranaar"), RL.code("aa test", "o", 5000, "Ashenvale"), "one code for the town and its zone")
	ok(RL.code("aa test", "o", 5000, "Ratchet") ~= RL.code("aa test", "o", 5000, "The Barrens"), "an older town keeps its own")
	T.clean(w)
end)

local ASTRANAAR_NODE = 28

local function astranaar(W)
	local s = nodeSpot(W, ASTRANAAR_NODE, 40)
	s.zone = "Ashenvale"
	return s
end

local function table270()
	local w, r = pair()
	local W = r.W
	T.clean(w)
	return W
end

-- a real Alliance driver standing at Astranaar's flight master (version "2.7.0" unless given)
local function driverThere(w, N, version)
	local d = T.driver(w, T.ANA, { spot = astranaar(N), faction = "Alliance", version = version or "2.7.0" })
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	return d
end

-- every addon message of one client, decoded
local function sentBy(w, c, kind)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == c.player.name and e.prefix == "WUBER" then
			local k, _, f = c.W.Decode(e.text)
			if k == kind then out[#out + 1] = { f = f, text = e.text, to = e.target } end
		end
	end
	return out
end

test("flight places wire: a real driver in Astranaar is listed there for my faction; 2.6.5 reads her line as Ashenvale", function()
	local N = table270()
	local w = T.newWorld()
	local a = T.rider(w, T.TESTCHAR, { faction = "Alliance", spot = "Stormwind", version = "2.7.0" })
	local h = T.rider(w, T.BEA, { faction = "Horde", spot = "Orgrimmar", version = "2.7.0" })
	T.settle(w)
	local d = driverThere(w, N)
	w:advance(30)
	eq(d.W.DestHere(), "Astranaar", "the driver stands in the town")
	local list = a.W.DriverList.OpenFor("Astranaar")
	eq(#list, 1, "the Alliance rider has one driver for Astranaar")
	eq(list[1] and list[1].name, T.ANA, "that driver")
	a:slash("/wuber")
	w:advance(3)
	ok(table.concat(a:visibleTexts(), "\n"):find("Astranaar", 1, true), "her window names Astranaar")
	eq(#h.W.DriverList.OpenFor("Astranaar"), 0, "the Horde rider has nobody there")
	eq(#h.W.SearchPlaces("Astranaar"), 0, "and is not offered Astranaar")
	h:slash("/wuber")
	w:advance(3)
	ok(not table.concat(h:visibleTexts(), "\n"):find("Astranaar", 1, true), "the Horde window does not name it")
	-- the line she really sent, read by 2.6.5's own place table
	local old = places265(a)
	local lines = sentBy(w, d, "D")
	ok(#lines > 0, "she sent her beacon")
	for _, m in ipairs(lines) do
		local f = m.f
		eq(f[1], "Ashenvale", "the zone on the wire")
		local shown = old.ValidDest(old.CleanDest(f[1]), tonumber(f[2]), tonumber(f[3]) / 1000, tonumber(f[4]) / 1000)
		eq(shown, "Ashenvale", "2.6.5 shows the zone, never another town")
	end
	T.clean(w)
end)

test("flight places wire: a rider's list question for a new town, and the list back, name it as 2.6.5 knows it", function()
	local N = table270()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", spot = "Stormwind", version = "2.7.0" })
	T.settle(w)
	local d = driverThere(w, N)
	w:advance(30)
	ok(r.W.DriverList.OpenFor("Astranaar")[1], "she is heard")
	-- cut off from the channel from here: the second driver can only reach the rider through the first one's list
	w:splitChannel(r, "lonely")
	local d2 = T.driver(w, T.BOB, { spot = astranaar(N), faction = "Alliance", version = "2.7.0" })
	T.settle(w)
	T.goOnline(d2, { price = 9000 })
	w:advance(30)
	-- a list question names one place only while riders keep one list driver (2.6.5+ asks each driver in turn for every place)
	for _, c in ipairs({ r, d, d2 }) do c.W.Mod("Net.RingList").K.TURN_ON = false end
	r.W.Mod("Net.RingRider").want("Astranaar")
	r.W.UI.Toggle(true)
	w:advance(120)
	local asked = 0
	for _, m in ipairs(sentBy(w, r, "Q")) do
		if m.f[5] and m.f[5] ~= "" then
			asked = asked + 1
			eq(m.f[4], "Ashenvale", "the town travels by its zone's name: " .. m.text)
		end
	end
	ok(asked > 0, "a list question left")
	local codes, zone = {}, nil
	for k = 1, r.W.PLACES_WIRE_MAX do
		codes[r.W.Mod("Net.RingList").placeCode(k)] = true
		if r.W.PLACES[k].name == "Ashenvale" then zone = k end
	end
	ok(zone, "Ashenvale is one of the 79")
	for _, c in ipairs({ r, d, d2 }) do
		for _, e in ipairs(w.addonLog) do
			if e.from == c.player.name and e.prefix == "WUBER" and not e.text:find("^F~") then
				for code in e.text:gmatch("#(%w%w)") do
					ok(codes[code], "a code of one of the 79: " .. e.text)
				end
				ok(not e.text:find("Astranaar", 1, true), "no new name on the wire: " .. e.text)
			end
		end
	end
	local lists = 0
	for _, kind in ipairs({ "I", "M", "Z" }) do
		for _, m in ipairs(sentBy(w, d, kind)) do
			if m.to == r.player.name and m.text:find("Bob Stone", 1, true) then
				lists = lists + 1
				ok(m.text:find("~Ashenvale~", 1, true) or m.text:find(r.W.Mod("Net.RingList").placeCode(zone), 1, true),
					"the list names the zone: " .. m.text)
			end
		end
	end
	ok(lists > 0, "a list with the second driver came back")
	ok(r.W.drivers[r.W.Key(T.BOB)], "the second driver reached the rider by that list")
	T.clean(w)
end)

test("flight places wire: a ride asked of a driver in a new town names the town on the driver's side", function()
	local N = table270()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", spot = "Stormwind", version = "2.7.0" })
	T.settle(w)
	local d = driverThere(w, N)
	w:advance(30)
	local ride, why = r.W.RequestRide(r.W.Key(T.ANA))
	ok(ride, "the ride is asked: " .. tostring(why))
	w:advance(5)
	local lines = sentBy(w, r, "R")
	eq(lines[1] and lines[1].f[2], "Ashenvale", "the request names the zone on the wire")
	local inc = d.W.incoming[1]
	ok(inc, "the driver has the request")
	eq(inc and inc.dest, "Astranaar", "the driver's side says the town")
	local text = table.concat(d:visibleTexts(), "\n")
	ok(text:find("Astranaar", 1, true), "the driver's screen names Astranaar: " .. text)
	T.clean(w)
end)
