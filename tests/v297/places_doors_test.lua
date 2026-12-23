-- (2.9.8) A driver at a new entrance inside a city (Ragefire Chasm in Orgrimmar, the Stockade in Stormwind, the Hall of Thanes in
-- Ironforge, the Ruins of Lordaeron above the Undercity) keeps the riders who ask for the city, as in 2.9.6; a crew beside a
-- 2.9.7 window, which has no new places, is one station; and words of ordinary chat are no new place.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, RIDER = T.ANITA, T.TESTCHAR
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local VER = "2.9.8"

local DOORS = {
	{ "Ragefire Chasm", "Orgrimmar", "Horde", { mapID = 1454, x = 0.526, y = 0.490, zone = "Orgrimmar", sub = "" }, "org" },
	{ "Ruins of Lordaeron", "Undercity", "Horde", { mapID = 1458, x = 0.725, y = 0.115, zone = "Undercity", sub = "" }, "uc" },
	{ "Stormwind Stockade", "Stormwind", "Alliance", { mapID = 1453, x = 0.508, y = 0.670, zone = "Stormwind City", sub = "" }, "sw" },
	{ "The Hall of Thanes", "Ironforge", "Alliance", { mapID = 1455, x = 0.283, y = 0.476, zone = "Ironforge", sub = "" }, "ironforge" },
}

for _, d in ipairs(DOORS) do
	test("298 doors: a driver at " .. d[1] .. " is booked, searched and asked for by " .. d[2], function()
		local w = T.newWorld()
		local a = T.driver(w, ANITA, { spot = d[4], faction = d[3], version = VER })
		a.env.IsIndoors = function() return false end
		local r = T.rider(w, RIDER, { spot = "Gadgetzan", faction = d[3], version = VER })
		T.settle(w)
		T.goOnline(a)
		w:advance(8)
		local W, DR = r.W, a.W.Drive
		eq(W.drivers[W.Key(ANITA)].dest, d[1], "the rider reads the entrance")
		eq(W.Booking.Plan(d[2]).count, 1, "the Request button of " .. d[2])
		eq(W.Booking.Plan(d[1]).count, 1, "the Request button of " .. d[1])
		eq(W.Booking.Plan("Thunder Bluff").count, 0, "no other place")
		ok(W.Mod("Net.RingRider").served(d[2]), "no bounty is needed for " .. d[2])
		eq(W.UI.BountyPlace(d[2]), nil, "and none is offered")
		W.UI.Toggle(true) w:advance(2)
		W.UI.Show("home") w:advance(1)
		local e = W.UI.state.screens.home.search.edit
		e:SetText(d[2]) e:GetScript("OnEnterPressed")(e)
		w:advance(1)
		ok(T.list(r:visibleTexts()):find("Anita", 1, true), "listed under Drivers to " .. d[2])
		eq(DR.PublicWant("wtb summon " .. d[5]), "match", "a trade line for the city")
		eq(DR.PublicWant("wtb summon to " .. d[2]), "match", "the city's whole name")
		eq(DR.PublicWant("wtb summon to ratchet"), "elsewhere", "another town")
		eq(DR.PublicWant("in " .. d[5] .. " need summon to ratchet"), "elsewhere", "leaving the city")
		T.clean(w)
	end)
end

test("298 doors: a place is served one way round only", function()
	local w = T.newWorld()
	local W = T.rider(w, RIDER).W
	ok(W.GoesTo("Ragefire Chasm", "Orgrimmar"), "the entrance serves the city")
	ok(not W.GoesTo("Orgrimmar", "Ragefire Chasm"), "a driver somewhere in the city is not at the entrance")
	ok(W.GoesTo("The Shaper's Terrace", "Marshal's Refuge"), "the town beside an entrance")
	ok(not W.GoesTo("Astranaar", "Ashenvale"), "an older town and its zone as before")
	ok(not W.GoesTo("Stormwind Stockade", "Orgrimmar"), "another city")
	T.clean(w)
end)

-- Two Warlocks of one crew and a clicker; bea: the options of the second Warlock's window
local function crew(anaSpot, beaSpot, bea)
	local BEA, CAL = "Bea Jones", "Cal Brown"
	local w, c = H.NewWorld({}), {}
	w.helperEvents = false
	w:addBot(CAL, { spot = anaSpot, class = "MAGE" })
	for _, me in ipairs({ ANITA, BEA }) do
		c[me] = w:addClient(me, { spot = me == BEA and beaSpot or anaSpot, class = "WARLOCK", shards = 10,
			version = me == BEA and bea.version or VER, addonDirs = me == BEA and bea.addonDirs or nil,
			saved = { Wuber = { chars = { [me:lower()] = { wizard = true, price = 50000,
				crew = { { name = me == ANITA and BEA or ANITA, role = "lock", app = true }, { name = CAL, role = "helper", app = false } }, captain = me == BEA and ANITA or "" } } } } })
	end
	w:group({ ANITA, BEA, CAL })
	w:advance(3)
	ok(c[ANITA].W.Drive.SetOpen(true), "the crew opens")
	w:advance(60)
	return w, c[ANITA], c[BEA]
end
local function stations(c)
	local names = {}
	for _, st in ipairs(c.W.Drive.Stations()) do names[#names + 1] = st.place end
	return table.concat(names, ", ")
end

test("298 doors: a crew at an entrance beside a 2.9.7 window is one station in both", function()
	local dir, why = release("v2.9.6") -- (2.9.7 has the place table of 2.9.6: the same files, under its own number)
	if not dir then print("SKIP 298 doors, beside 2.9.7: " .. tostring(why)) return end
	local w, a, b = crew(DOORS[1][4], DOORS[1][4], { version = "2.9.7", addonDirs = { Wuber = dir } })
	eq(stations(a), "Ragefire Chasm", "the new window")
	eq(stations(b), "Orgrimmar", "the 2.9.7 window")
	T.clean(w)
end)

test("298 doors: with stations at an entrance and in another city, a rider for the entrance's city is taken there", function()
	local w, a = crew(DOORS[1][4], "Undercity", { version = VER })
	local DR = a.W.Drive
	eq(#DR.Stations(), 2, "two stations")
	local function route(text) local c = {} return DR.Route(c, text), c.station end
	local how, where = route("summon org pls")
	eq(how, "ok", "org is taken") eq(where, "Ragefire Chasm", "at the entrance")
	how, where = route("summon to uc")
	eq(how, "ok", "uc is taken") eq(where, "Undercity", "in the Undercity")
	eq((route("summon to ratchet")), "elsewhere", "nobody is in Ratchet")
	T.clean(w)
end)

test("298 doors: words of ordinary chat are no new place", function()
	local w = T.newWorld()
	local DR = T.driver(w, ANITA, { spot = "Orgrimmar", version = VER }).W.Drive
	w:advance(2)
	for _, line in ipairs({ "vc pode me dar um summon pra org?", "wtb summon org, vc on discord", "on est en vc, besoin summon org",
		"wtb sticks, summon org", "wtb summon org, blackmage here", "wtb summon org, shocks for sale later" }) do
		eq(DR.PublicWant(line), "match", line)
	end
	eq(DR.PublicWant("wtb summon to deadmines"), "elsewhere", "The Deadmines by its name")
	eq(DR.PublicWant("wtb summon stocks"), "elsewhere", "the Stockade by its short name")
	T.clean(w)
end)

test("298 doors: on a zone's or a continent's map a city's spot is the city, not an entrance inside it", function()
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = DOORS[1][4], version = VER })
	local r = T.rider(w, RIDER, { spot = "Gadgetzan", version = VER })
	T.settle(w)
	T.goOnline(a)
	w:advance(5)
	local wm, M = r.env.WorldMapFrame, r.W.Map
	local function seen(map)
		wm:SetMapID(map) wm:Show() w:advance(1)
		r.mouseOver = wm.ScrollContainer
		local n = {}
		for ix = 0, 100 do
			for iy = 0, 100 do
				r.mapCursorX, r.mapCursorY = ix / 100, iy / 100
				local p = M.PlaceUnderCursor(false)
				if p then n[p.name] = (n[p.name] or 0) + 1 end
			end
		end
		return n
	end
	for _, map in ipairs({ 1414, 1411 }) do
		local n = seen(map)
		ok((n["Orgrimmar"] or 0) > (n["Ragefire Chasm"] or 0) * 3, "map " .. map .. ": Orgrimmar " .. tostring(n["Orgrimmar"]) .. ", Ragefire Chasm " .. tostring(n["Ragefire Chasm"]))
	end
	local n = seen(1454)
	ok(n["Ragefire Chasm"] and n["Orgrimmar"], "both are found on the city's own map")
	eq((M.DriversTo(r.W.ExactPlace("Orgrimmar"))), 1, "the driver at the entrance is one to Orgrimmar")
	eq((M.DriversTo(r.W.ExactPlace("Ragefire Chasm"))), 1, "and one to Ragefire Chasm")
	T.clean(w)
end)
