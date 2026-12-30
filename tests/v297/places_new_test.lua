-- (2.9.9) The places Wuber did not know (Dalaran and the other new dungeons, the three old ones, sixteen zones, Valanaar):
-- a rider finds them by name and short name, a driver at one opens there, and a 2.9.6 copy sees what it has always seen.
-- Entrances stand where the client's own maps have them; the harness knows only some of those maps, the rest are lent here.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, RIDER = T.ANITA, T.TESTCHAR
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local NEW, OLD = "2.9.9", "v2.9.6" -- (NEW: what the entries say, p.since)
local VER = "2.9.9" -- the first release that has them

local LENT = {
	[1436] = { "Westfall", 3, 1415, { 3300, 8000, 900, 800 } }, [1437] = { "Wetlands", 3, 1415, { 5000, 4200, 1000, 800 } },
	[1433] = { "Redridge Mountains", 3, 1415, { 4900, 7300, 700, 500 } }, [1447] = { "Azshara", 3, 1414, { 6900, 2000, 1200, 900 } },
	[1449] = { "Un'Goro Crater", 3, 1414, { 3700, 8200, 1000, 900 } }, [2548] = { "The Riverglades", 3, 1415, { 6100, 7000, 900, 700 } },
}
local function case(name, fn)
	test("297 places: " .. name, function()
		local put = {}
		for id, m in pairs(LENT) do if not H.MAPS[id] then H.MAPS[id], put[#put + 1] = m, id end end
		local good, err = pcall(fn)
		for _, id in ipairs(put) do H.MAPS[id] = nil end
		if not good then error(err, 0) end
	end)
end

-- name, map, entrance, zone text there, what 2.9.6 calls the spot, short names
local DOORS = {
	{ "City of Dalaran", 1416, 0.088, 0.596, "Alterac Mountains", "Alterac Mountains", { "Dalaran", "dala" } },
	{ "Alcaz Prison", 1445, 0.754, 0.139, "Dustwallow Marsh", "Dustwallow Marsh", { "alcaz" } },
	{ "Blackmaw Hold", 1447, 0.386, 0.332, "Azshara", "Azshara", { "blackmaw" } },
	{ "Excavation Site: Wetlands", 1437, 0.507, 0.611, "Wetlands", "Wetlands", { "excavation", "excavation site" } },
	{ "Krol'dok Stronghold", 2548, 0.375, 0.382, "The Riverglades", "The Riverglades", { "kroldok", "krol dok" } },
	{ "Ruins of Lordaeron", 1420, 0.632, 0.675, "Tirisfal Glades", "Tirisfal Glades", { "lordaeron" } },
	{ "The Drowned City", 1434, 0.216, 0.277, "Stranglethorn Vale", "Stranglethorn Vale", { "drowned city" } },
	{ "The Hall of Thanes", 1455, 0.283, 0.476, "Ironforge", "Ironforge", { "hall of thanes" } },
	{ "The Shaper's Terrace", 1449, 0.482, 0.055, "Un'Goro Crater", "Marshal's Refuge", { "shapers terrace" } },
	{ "Ragefire Chasm", 1454, 0.526, 0.490, "Orgrimmar", "Orgrimmar", { "rfc", "ragefire" } },
	{ "Stormwind Stockade", 1453, 0.508, 0.670, "Stormwind City", "Stormwind", { "stocks", "stockade", "the stockade", "stockades" } },
	{ "The Deadmines", 1436, 0.419, 0.728, "Westfall", "Westfall", { "vc", "deadmines", "dead mines" } },
}
local ZONES = { "Alterac Mountains", "Loch Modan", "Duskwood", "Westfall", "Redridge Mountains", "Wetlands", "Deadwind Pass",
	"The Riverglades", "Shen'dralas", "Durotar", "Mulgore", "Dun Morogh", "Elwynn Forest", "Teldrassil", "Darkshore", "Zephras Isle" }
local ALLIANCE_AT = { ["The Hall of Thanes"] = true, ["Stormwind Stockade"] = true }

local function spot(d, dx, dy) return { mapID = d[2], x = d[3] + (dx or 0), y = d[4] + (dy or 0), zone = d[5], sub = "" } end
local function at(name) for _, d in ipairs(DOORS) do if d[1] == name then return d end end end
local function rider(faction)
	local w = T.newWorld()
	return w, T.rider(w, RIDER, { faction = faction or "Horde" })
end
local function wordsGive(W, text)
	local p, choices = W.PlaceFromWords(text)
	return p and p.name or (choices and #choices > 0 and "ask") or "none"
end

case("every new place is found by its name and by what players type, after the 106 older ones", function()
	local w, r = rider()
	local W = r.W
	for i = 1, 106 do ok(W.PLACES[i].since ~= NEW, "place " .. i .. " is an older one") end
	eq(W.PLACES_WIRE_MAX, 79, "no new place has a number of its own in a list")
	local n = 0
	for _, d in ipairs(DOORS) do
		n = n + 1
		local p = W.ExactPlace(d[1])
		ok(p and p.since == NEW and p.kind == "dungeon", d[1] .. " is a dungeon of the list")
		eq(W.SearchPlaces(d[1])[1], p, d[1] .. " typed whole")
		for _, a in ipairs(d[7]) do
			eq(W.FindPlace(a), p, a)
			eq(W.SearchPlaces(a)[1], p, a .. " in the search box")
			eq(wordsGive(W, a), d[1], a .. " in words")
		end
		eq(p.mapID, d[2], d[1] .. "'s map") eq(p.x, d[3], d[1] .. "'s pin") eq(p.y, d[4], d[1] .. "'s pin")
	end
	for _, z in ipairs(ZONES) do
		n = n + 1
		local p = W.ExactPlace(z)
		ok(p and p.kind == "zone" and p.since == NEW, z .. " is a zone of the list")
		eq(W.SearchPlaces(z)[1], p, z .. " in the search box")
	end
	eq(W.ExactPlace("Valanaar").kind, "town", "Valanaar")
	local since = 0
	for i = 107, #W.PLACES do if W.PLACES[i].since == NEW then since = since + 1 end end
	eq(since, n + 1, "nothing else is new")
	eq(W.FindPlace("Blackwing Lair").name, "Blackrock Mountain", "Blackwing Lair")
	eq(W.FindPlace("Ruins of Ahn'Qiraj").name, "Ahn'Qiraj", "the 20-player raid")
	eq(W.FindPlace("Temple of Ahn'Qiraj").name, "Ahn'Qiraj", "the 40-player raid")
	T.clean(w)
end)

case("a short name that meant an older place still means it", function()
	local w, r = rider("Alliance")
	local W = r.W
	for text, name in pairs({ temple = "Sunken Temple", storm = "Stormwind", stormwind = "Stormwind", sw = "Stormwind", darn = "Darnassus",
		brm = "Blackrock Mountain", bwl = "Blackrock Mountain", aq = "Ahn'Qiraj", darkshire = "Darkshire", thelsamar = "Thelsamar" }) do
		eq(wordsGive(W, text), name, text)
		eq(W.SearchPlaces(text)[1].name, name, text .. " in the search box")
	end
	local _, both = W.PlaceFromWords("dm") -- (3.0.0: players write it for either)
	eq(#both, 2, "dm") ok(both[1].name == "Dire Maul" or both[2].name == "Dire Maul", "Dire Maul is one of them") ok(both[1].name == "The Deadmines" or both[2].name == "The Deadmines", "and the Deadmines the other")
	local taken = {}
	for i, p in ipairs(W.PLACES) do
		for _, a in ipairs(p.names) do
			local n = W.NormPlace(a)
			ok(i <= 106 or taken[n] == nil or taken[n] == p, p.name .. ": \"" .. a .. "\" means another place already")
			taken[n] = taken[n] or p
		end
	end
	T.clean(w)
	w, r = rider("Horde")
	eq(wordsGive(r.W, "stormwind"), "none", "a Horde character's stormwind is not the Stockade")
	eq(#r.W.SearchPlaces("stormwind"), 0, "nor in the search box")
	eq(wordsGive(r.W, "org"), "Orgrimmar", "org")
	T.clean(w)
end)

case("a driver at an entrance is there; one in the city, the halls below or the town beside it is not", function()
	local w, r = rider()
	local W, p = r.W, w:player(RIDER)
	local function here(s) w:placePlayer(p, s) return (W.DestHere()) end
	for _, d in ipairs(DOORS) do
		eq(here(spot(d)), d[1], "at the entrance of " .. d[1])
		eq(W.PlaceWire(d[1], true), d[6] == "Stormwind" and "Stormwind" or d[6], d[1] .. ": what 2.9.6 has always been sent there")
	end
	-- the middle of each city, and the places of 2.9.6 beside an entrance
	for name in pairs({ Orgrimmar = 1, Stormwind = 1, Ironforge = 1, Undercity = 1, ["Thunder Bluff"] = 1, ["Blackrock Mountain"] = 1 }) do
		eq(here(name), name, "standing in " .. name)
	end
	for _, d in ipairs({ at("Ragefire Chasm"), at("Stormwind Stockade"), at("The Hall of Thanes") }) do
		eq(here(spot(d, 0.05)), d[6], "a few streets from " .. d[1])
	end
	local refuge = W.ExactPlace("Marshal's Refuge")
	eq(here({ mapID = refuge.mapID, x = refuge.x, y = refuge.y, zone = "Un'Goro Crater", sub = "" }), "Marshal's Refuge", "at Marshal's Refuge")
	eq(here({ mapID = 1420, x = 0.60, y = 0.60, zone = "Tirisfal Glades", sub = "" }), "Tirisfal Glades", "outside the ruins")
	eq(here({ mapID = 1416, x = 0.6, y = 0.6, zone = "Alterac Mountains", sub = "Dalaran" }), "Alterac Mountains", "a subzone's name alone is no entrance")
	-- the Undercity's map covers the ruins above it
	local below = { mapID = 1458, x = 0.725, y = 0.115, zone = "Undercity", sub = "" }
	r.env.IsIndoors = function() return true end
	eq(here(below), "Undercity", "in the halls right below the ruins")
	r.env.IsIndoors = function() return false end
	eq(here(below), "Ruins of Lordaeron", "up in the ruins, on the same map")
	r.env.IsIndoors = nil
	eq(W.PlaceWire("Ruins of Lordaeron", true), "Undercity", "sent as 2.9.6 sends it there")
	eq(W.PlaceFromBeacon("Undercity", 1458, 0.725, 0.115), "Undercity", "a driver heard on the city's map is in the city")
	eq(W.PlaceFromBeacon("Undercity", 1420, 0.632, 0.675), "Ruins of Lordaeron", "one heard above ground is at the ruins")
	T.clean(w)
end)

case("a beacon heard from an entrance names it only from what an older copy says there", function()
	local w, r = rider("Neutral")
	local W = r.W
	for _, d in ipairs(DOORS) do
		eq(W.PlaceFromBeacon(d[6], d[2], d[3], d[4]), d[1], "2.9.6 says " .. d[6] .. " at " .. d[1])
		eq(W.PlaceFromBeacon("Gadgetzan", d[2], d[3], d[4]), "Gadgetzan", "a driver who says another town keeps it")
		if d[6] ~= "Marshal's Refuge" then ok(W.PlaceFromBeacon(d[6], d[2], 0.95, 0.95) ~= d[1], d[6] .. " far from " .. d[1]) end
	end
	eq(W.PlaceFromBeacon("Silverpine Forest", 1421, 0.694, 0.457), "City of Dalaran", "Dalaran from the Silverpine side")
	-- a zone named in another language is told by its map
	eq(W.PlaceFromBeacon((W.ValidDest("Rotkammgebirge", 1433, 0.3, 0.6)), 1433, 0.3, 0.6), "Redridge Mountains", "a German driver in Redridge")
	T.clean(w)
end)

-- One ride at Dalaran between a driver and a rider on two versions. o.driver / o.rider: "old" is the released 2.9.6.
local function ride(o)
	local dir, why = release(OLD)
	if (o.driver == "old" or o.rider == "old") and not dir then print("SKIP 297 places, beside 2.9.6: " .. tostring(why)) return end
	local w, d1 = T.newWorld(), at(o.place)
	local function side(who) if o[who] == "old" then return { Wuber = dir } end end
	local d = T.driver(w, ANITA, { spot = spot(d1), addonDirs = side("driver"), version = o.driver ~= "old" and VER or nil })
	local r = T.rider(w, RIDER, { spot = "Ratchet", addonDirs = side("rider"), version = o.rider ~= "old" and VER or nil })
	T.settle(w)
	r.W.db.autoAccept = false
	T.goOnline(d)
	w:advance(5)
	local key = r.W.Key(ANITA)
	local row = r.W.drivers[key]
	ok(row, "the rider hears the driver")
	eq(row.dest, o.rider == "old" and d1[6] or d1[1], "the place the rider reads")
	if o.rider == "old" then eq(row.destOk, true, "a place 2.9.6 understands") end
	eq(d.W.DestHere(), o.driver == "old" and d1[6] or d1[1], "the place the driver's window has")
	local sent = w:messages("D", ANITA)
	for _, e in ipairs(sent) do ok(not e.text:find(d1[1], 1, true), "the new name never travels: " .. e.text) end
	r.W.RequestRide(key)
	w:advance(1)
	T.take(d)
	w:advance(1)
	ok(d.W.Drive.customers[r.W.Key(RIDER)], "the driver has the rider in the queue")
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r:clickText("Accept invite")
	w:advance(1)
	w:summon(d, RIDER)
	w:advance(1)
	r:clickText("Accept summon")
	w:advance(4)
	ok(({ arrived = true, paying = true })[T.rideState(r)], "the rider arrived") -- (or the trade is open already: Wuber opens it a second after they land)
	w:openTrade(d, r)
	w:tradeMoney(r, d.W.Char().price or 5000)
	w:tradeAccept(d)
	w:tradeAccept(r)
	w:advance(2)
	eq(T.rideState(r), "done", "paid: the ride is done")
	for _, v in ipairs(w.violations) do -- (the harness knows the auto-reply's one allowed call only in this copy, not in the released one)
		ok(dir and (o.driver or o.rider) and tostring(v):find("not sent from the auto-reply call site", 1, true), "violation: " .. tostring(v))
	end
	T.clean(w, { violations = true })
end

for _, place in ipairs({ "City of Dalaran", "Ragefire Chasm" }) do
	case(place .. ": a 2.9.6 rider with a 2.9.9 driver, the whole ride", function() ride({ place = place, rider = "old" }) end)
	case(place .. ": a 2.9.9 rider with a 2.9.6 driver, the whole ride", function() ride({ place = place, driver = "old" }) end)
	case(place .. ": both on 2.9.9, the whole ride", function() ride({ place = place }) end)
end

-- Two Warlocks of one crew and a clicker, each at a spot of its own; bea: "old" is the released 2.9.6
local function crew(anaSpot, beaSpot, bea)
	local BEA, CAL = "Bea Jones", "Cal Brown"
	local dir, why = release(OLD)
	if bea == "old" and not dir then print("SKIP 297 places, a mixed crew: " .. tostring(why)) return end
	local w, c = H.NewWorld({}), {}
	w.helperEvents = false
	w:addBot(CAL, { spot = anaSpot, class = "MAGE" })
	for _, me in ipairs({ ANITA, BEA }) do
		local old = me == BEA and bea == "old"
		c[me] = w:addClient(me, { spot = me == BEA and beaSpot or anaSpot, class = "WARLOCK", shards = 10, version = not old and VER or nil,
			addonDirs = old and { Wuber = dir } or nil, saved = { Wuber = { chars = { [me:lower()] = { wizard = true, price = 50000,
				crew = { { name = me == ANITA and BEA or ANITA, role = "lock", app = true }, { name = CAL, role = "helper", app = false } }, captain = me == BEA and ANITA or "" } } } } })
	end
	w:group({ ANITA, BEA, CAL })
	w:advance(3)
	ok(c[ANITA].W.Drive.SetOpen(true), "the crew opens")
	w:advance(60)
	return w, function(who, n)
		local names = {}
		for _, st in ipairs(c[who].W.Drive.Stations()) do names[#names + 1] = st.place end
		eq(#names, n, who .. "'s stations: " .. table.concat(names, ", "))
		eq(c[who].W.Drive.MultiStation(), n > 1, who .. ": whether riders are routed")
	end, BEA
end

case("a crew at Dalaran on 2.9.6 and 2.9.9 is one station in both windows", function()
	local w, stations, BEA = crew(spot(at("City of Dalaran")), spot(at("City of Dalaran")), "old")
	if not w then return end
	stations(ANITA, 1) stations(BEA, 1)
	T.clean(w)
end)

case("a crew on both sides of an entrance's edge is one station; one in two cities is two", function()
	local rfc = at("Ragefire Chasm")
	local w, stations, BEA = crew(spot(rfc), spot(rfc, 0.03))
	stations(ANITA, 1) stations(BEA, 1)
	T.clean(w)
	w, stations, BEA = crew(spot(rfc), "Undercity")
	stations(ANITA, 2) stations(BEA, 2)
	T.clean(w)
end)

case("a place searched lists only the drivers who go there; a city search keeps its drivers", function()
	local w, r = rider()
	local W = r.W
	w:advance(15)
	for i, d in ipairs({ { "Zed Pilot", "City of Dalaran", "Purple Cab" }, { "Hot Baker", "Alterac Mountains", "Snow Taxi" },
		{ "Mia Runner", "Ragefire Chasm", "Fire Rides" }, { "Lee Walker", "Orgrimmar", "Zeppelin Rides" } }) do
		local key = d[1]:lower()
		W.drivers[key] = { name = d[1], key = key, dest = d[2], price = 10000 + i, state = "open", team = 3, service = d[3], heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	end
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.UI.Toggle(true) w:advance(3)
	W.UI.Show("home") w:advance(1.5)
	local function typed(text, want, not1, not2)
		local s = W.UI.state.screens.home
		s.search.edit:SetText(text)
		s.search.edit:GetScript("OnEnterPressed")(s.search.edit)
		w:advance(1)
		local seen = T.list(r:visibleTexts())
		ok(seen:find(want, 1, true), text .. " lists " .. want .. ": " .. seen:sub(1, 400))
		for _, n in ipairs({ not1, not2 }) do ok(not seen:find(n, 1, true), text .. " does not list " .. n) end
		return s.header:GetText()
	end
	eq(typed("Dalaran", "Purple Cab", "Snow Taxi", "Zeppelin Rides"), "Drivers to City of Dalaran", "the title")
	typed("rfc", "Fire Rides", "Zeppelin Rides", "Purple Cab")
	typed("Orgrimmar", "Zeppelin Rides", "Purple Cab", "Snow Taxi")
	T.clean(w)
end)

case("chat lines that ask for one are understood; common words are not", function()
	local w = T.newWorld()
	local function said(faction, name, place, text)
		local d = T.driver(w, name, { spot = spot(at(place)), faction = faction, version = VER })
		w:advance(2)
		eq(d.W.Drive.PublicWant(text), "match", text)
	end
	said("Horde", ANITA, "City of Dalaran", "wtb summon to dalaran")
	said("Horde", T.BEA, "Ragefire Chasm", "LF summon to rfc pls")
	said("Alliance", T.CAL, "Stormwind Stockade", "need a summon to stocks")
	said("Alliance", T.ANA, "The Deadmines", "wtb summon to deadmines")
	local DR = w.clients[1].W.Drive
	for _, text in ipairs({ "the excavation went well", "i drowned again" }) do eq(DR.PublicWant(text), nil, text) end
	-- words one letter from a new name: none of them is a place in a line
	for _, text in ipairs({ "thanks", "stock", "stacks", "socks", "shaper", "drowned", "blackmail", "lock", "data" }) do eq(DR.DestIn("inv " .. text), nil, text) end
	T.clean(w)
end)

case("faction, travel time, flights, bounties, favourites, Where to? and the places page take them", function()
	for _, fac in ipairs({ "Horde", "Alliance" }) do
		local w, r = rider(fac)
		local W = r.W
		T.settle(w)
		r.W.UI.Toggle(true)
		w:advance(2)
		for i = 107, #W.PLACES do
			local p = W.PLACES[i]
			ok(W.PlaceUsable(p), p.name .. " is for a " .. fac .. " character")
			local label = W.PlaceLabel(p.name)
			ok(type(label) == "string" and label ~= "", p.name .. " has a name to show")
			local s = W.TravelSaved(p.name)
			ok(s == nil or type(s) == "number", p.name .. ": a time or none")
			W.OwnWay(p.name)
			if p.kind ~= "zone" and p.mapID ~= 2521 then W.PlaceWorld(p) end
			W.AlreadyAt(p.name)
			W.UI.Show("home", { dest = p.name })
			w:advance(0.3)
		end
		-- Zephras Isle is a continent of its own (2991 in the client's table): no crossing to it is known
		local world = W.PlaceWorld
		W.PlaceWorld = function(p) if p.mapID == 2521 then return 2991, 1848, 569 end return world(p) end
		eq(W.TravelSaved("Valanaar"), nil, "no time is made up for Valanaar") eq(W.TravelSaved("Zephras Isle"), nil, "nor for its zone")
		W.PlaceWorld = world
		local text = W.Mod("Net.RingList").qFields("City of Dalaran", "l", {})[1]
		eq(text, "Alterac Mountains", "a list question asks older copies for what they know")
		w:advance(5)
		T.clean(w)
	end
end)

case("a zone's and a dungeon's name in the client's own language are found", function()
	local w = T.newWorld()
	local was = H.MAPS[1433][1]
	H.MAPS[1433][1] = "Rotkammgebirge"
	local good, err = pcall(function()
		local r = T.rider(w, RIDER, { spot = { mapID = 1433, x = 0.3, y = 0.6, zone = "Rotkammgebirge", sub = "" }, locale = "deDE" })
		local W = r.W
		eq(wordsGive(W, "rotkammgebirge"), "Redridge Mountains", "typed in German")
		eq(W.PlaceLabel("Redridge Mountains"), "Rotkammgebirge", "shown in German")
		eq(W.DestHere(), "Redridge Mountains", "standing there")
		eq(W.PlaceWire("Redridge Mountains", true), "Rotkammgebirge", "sent as a German 2.9.6 sends it")
		eq(W.PlaceFromWire("Rotkammgebirge", "Redridge Mountains"), "Redridge Mountains", "a request that names it so is for here")
		eq(W.PlaceFromBeacon((W.ValidDest("Rotkammgebirge", 1433, 0.3, 0.6)), 1433, 0.3, 0.6), "Redridge Mountains", "a German driver there, heard")
		ok(W.HereIs("Redridge Mountains"), "a rider summoned there has arrived")
		T.clean(w)
	end)
	H.MAPS[1433][1] = was
	if not good then error(err, 0) end
end)
