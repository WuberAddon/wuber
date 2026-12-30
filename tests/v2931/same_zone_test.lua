-- A driver out in a zone says only the zone, and a zone is miles wide: a rider of the same zone who is far from the driver can book and is
-- brought there like any other; one who stands by the driver cannot (W.AlreadyAt with a driver, W.FarFrom; the landing: Net/Rides.lua,
-- landedThere; another station of the crew: Drive/Places.lua, DR.ArrivedAt). Sight ends at 100 yards here, as the game's does.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local L = dofile(T.dir .. "/lib/real_land.lua")
local WORDS = "This driver summons to %s, where you are now. Go back and pick a driver going somewhere else."

local function at(mapID, x, y, zone, sub) return { mapID = mapID, x = x, y = y, zone = zone, sub = sub or "" } end
local STONE = "Stonetalon Mountains"
local MILL, LAKE = at(1442, 0.70, 0.85, STONE), at(1442, 0.45, 0.40, STONE)   -- 2,500 yards apart
local BESIDE = at(1442, 0.72, 0.85, STONE)                                     -- 98 yards from the first
local STEP = at(1442, 0.70 + 0.04, 0.85, STONE)                                -- 195 yards

local function yards(a, b)
	local c, x, y = L.world(a.mapID, a.x, a.y)
	local c2, x2, y2 = L.world(b.mapID, b.x, b.y)
	return c and c == c2 and math.sqrt((x - x2) ^ 2 + (y - y2) ^ 2) or nil
end
-- the real land for this window
local function land(c) L.use(c) return c end
-- a driver with two clickers at one spot and a rider at another.
local function scene(there, mine)
	local w = H.NewWorld({})
	function w.sight(a, b) return (yards(a, b) or 1e9) <= 100 end
	local d = land(P.driver(w, nil, { spot = there }))
	local r = land(P.rider(w, nil, { spot = mine }))
	P.noEats(d, r)
	P.open(w, d)
	P.look(r)
	P.knows(w, r, P.DRIVER)
	return w, d, r, r.W.drivers[P.key(P.DRIVER)]
end
-- the game's own box or Wuber's button, landed beside the driver
local function take(w, d, r, wuber)
	P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
	w:advance(3)
	eq(P.state(r), "portal", "the box is up and nobody has landed")
	eq(P.rowState(d, P.RIDER) ~= "arrived", true, "nor for the driver")
	if wuber then ok(r.W.AcceptSummon()) else r.env.C_SummonInfo.ConfirmSummon() end
	w:advance(3)
	ok(yards(r.player, d.player) < 1, "control: beside the driver")
end
local function whole(w, d, r, wuber)
	P.reach(w, r, "ingroup")
	w:advance(12)
	eq(P.state(r), "ingroup", "in the group, and not landed before the summon")
	eq(P.rowState(d, P.RIDER), "joined", "the driver has somebody to summon")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	take(w, d, r, wuber)
	P.reach(w, r, "arrived", 5)
	eq(P.rowState(d, P.RIDER), "arrived", "landed for the driver too")
	eq(r.popups.CONFIRM_SUMMON, nil, "the game's box is gone")
	eq(P.row(d, P.RIDER).walked, nil, "and by the summon")
	P.pay(w, d, r, 10000)
	eq(P.state(r), "done", "paid and over")
	eq(d.W.Drive.session.copper, 10000, "the driver has the fare")
end

for _, wuber in ipairs({ true, false }) do
	test("same zone 2931: far from the driver a rider books, is summoned, lands and pays (" .. (wuber and "Wuber's button" or "the game's box") .. ")", function()
		local w, d, r, row = scene(MILL, LAKE)
		eq(row.dest, STONE, "control: the driver says the zone")
		eq(r.W.DestHere(), STONE, "control: and the rider is in it")
		P.request(w, r, P.DRIVER)
		whole(w, d, r, wuber)
		T.clean(w)
	end)
end

test("same zone 2931: the place's button books the driver who is far, and leaves out the one beside the rider", function()
	local w, d, r = scene(MILL, LAKE)
	local n = land(P.driver(w, P.SECOND, { spot = LAKE, clickerNames = { "Eli Helper", "Flo Helper" }, price = 5000 }))
	P.open(w, n)
	P.knows(w, r, P.SECOND)
	eq(r.W.AlreadyAt(STONE), STONE, "by its name the rider is there (nothing suggests it)")
	local plan = r.W.Booking.Plan(STONE, 100000)
	eq(#plan.drivers, 1) eq(plan.drivers[1].key, P.key(P.DRIVER))
	r.W.UI.Show("place", STONE)
	w:advance(3)
	P.answer(w, r)
	P.clickWords(r, { "Summon me · up to %s", "Summon me · %s" }, "WuberRequestButton")
	w:advance(0.3)
	eq(r.W.ride.driverKey, P.key(P.DRIVER))
	whole(w, d, r, true)
	T.clean(w)
end)

test("same zone 2931: Where to? names the zone for a driver who is far, not for the one beside the rider", function()
	for _, spot in ipairs({ LAKE, BESIDE }) do
		local w, _, r = scene(MILL, spot)
		local picks, open, reach = r.W.Mod("UI.Rider.Confirm").pickWhereTiles(r.W.UI.Drivers())
		eq(#reach, spot == LAKE and 1 or 0, "places somebody goes to")
		eq(open, #reach, "drivers to ride with")
		eq(picks[1] and picks[1].place == STONE and picks[1].minPrice ~= nil, spot == LAKE, "a tile with a fare")
		T.clean(w)
	end
end)

for name, spot in pairs({ ["beside the driver"] = BESIDE, ["a short walk away"] = STEP }) do
	test("same zone 2931: " .. name .. " a rider is there already", function()
		local w, _, r = scene(MILL, spot)
		r.W.UI.Show("confirm", P.key(P.DRIVER))
		w:advance(3)
		ok(P.sees(r, WORDS), "says why")
		local ride, why = r.W.RequestRide(P.DRIVER)
		eq(ride, nil) eq(why, "here")
		eq(select(2, r.W.Booking.Start(STONE, 100000)), "here")
		T.clean(w)
	end)
end

test("same zone 2931: how far is not known: as before", function()
	local w, _, r, row = scene(MILL, LAKE)
	local x, y, map = row.x, row.y, row.mapID
	local function blocked(what) eq(select(2, r.W.RequestRide(P.DRIVER)), "here", what) end
	row.x, row.y = nil, nil
	blocked("a driver who sends no spot")
	row.x, row.y = 0, 0
	blocked("the game's own 'not known'")
	row.x, row.y, row.mapID = x, y, 1414
	blocked("a spot on another map")
	row.mapID = map
	local real = r.env.C_Map.GetPlayerMapPosition
	r.env.C_Map.GetPlayerMapPosition = function() return nil end
	blocked("the rider's own spot is not known")
	r.env.C_Map.GetPlayerMapPosition = real
	eq(r.W.AlreadyAt(STONE, row), nil, "control: all known again")
	T.clean(w)
end)

test("same zone 2931: a town, a city and a dungeon entrance stay as they were, also hundreds of yards from the driver", function()
	for _, s in ipairs({
		{ "Orgrimmar", at(1454, 0.80, 0.20, "Orgrimmar"), at(1454, 0.45, 0.85, "Orgrimmar") },
		{ "Camp Mojache", at(1444, 0.745, 0.430, "Feralas", "Camp Mojache"), at(1444, 0.700, 0.470, "Feralas") },
		{ "Dire Maul", at(1444, 0.590, 0.450, "Feralas"), at(1444, 0.640, 0.470, "Feralas") },
		{ "The Deadmines", at(1436, 0.419, 0.728, "Westfall"), at(1436, 0.455, 0.728, "Westfall") },
	}) do
		local w, _, r, row = scene(s[2], s[3])
		eq(row.dest, s[1], "control: the driver's place")
		eq(r.W.AlreadyAt(row.dest, row), s[1], s[1])
		eq(select(2, r.W.RequestRide(P.DRIVER)), "here", s[1])
		T.clean(w)
	end
end)

-- The report: brought to Feralas, come out of Dire Maul, and the next ride there "jumps to arrived" as soon as the invite is taken.
for _, s in ipairs({
	{ "to a driver out in Feralas", at(1444, 0.45, 0.20, "Feralas"), "Feralas", at(1444, 0.50, 0.60, "Feralas") },
	{ "to Camp Mojache", at(1444, 0.745, 0.430, "Feralas", "Camp Mojache"), "Camp Mojache", at(1444, 0.675, 0.460, "Feralas") },
}) do
	test("same zone 2931: asked at Dire Maul for a ride " .. s[1] .. ", then on foot in the zone: not landed before the summon", function()
		local w, d, r, row = scene(s[2], at(1444, 0.590, 0.450, "Feralas"))
		eq(row.dest, s[3], "control: the driver's place")
		eq(r.W.DestHere(), "Dire Maul", "control: the rider's")
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:move(P.RIDER, s[4])
		eq(r.W.HereIs(s[3]), true, "control: by the name they are there")
		w:advance(3)
		whole(w, d, r, false)
		T.clean(w)
	end)
end

test("same zone 2931: who walks up to the driver instead has arrived", function()
	local w, _, r = scene(MILL, LAKE)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	w:move(P.RIDER, STEP)
	w:advance(2)
	eq(P.state(r), "arrived")
	T.clean(w)
end)

test("same zone 2931: a summon by somebody of the crew far from the driver: landed a few seconds after the yes", function()
	local w, _, r = scene(MILL, LAKE)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:addBot("Gus Lock", { spot = at(1442, 0.35, 0.10, STONE), class = "WARLOCK" })
	w:join(w:player(P.DRIVER), w:player("Gus Lock"))
	w:summon(w:player("Gus Lock"), P.RIDER)
	w:advance(2)
	ok(r.W.AcceptSummon())
	w:advance(4)
	eq(P.state(r), "portal", "not at once")
	w:advance(9)
	eq(P.state(r), "arrived", "but soon")
	T.clean(w)
end)

test("same zone 2931: a summon that ran out after a yes that did not take: not landed, and the next one brings the rider", function()
	local w, d, r = scene(MILL, LAKE)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
	local real = r.env.C_SummonInfo.ConfirmSummon
	r.env.C_SummonInfo.ConfirmSummon = function() end
	r.W.AcceptSummon()
	r.env.C_SummonInfo.ConfirmSummon = real
	w:advance(1)
	r.player.pendingSummon, r.popups.CONFIRM_SUMMON = nil, nil
	r:fire("CANCEL_SUMMON")
	w:advance(30)
	eq(P.state(r), "ingroup", "still waiting in the group")
	w:summon(w:player(P.DRIVER), P.RIDER)
	take(w, d, r, true)
	P.reach(w, r, "arrived", 5)
	T.clean(w)
end)

test("same zone 2931: far from the driver after a /reload the ride is still on its way", function()
	local w, _, r = scene(MILL, at(1444, 0.590, 0.450, "Feralas"))
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:move(P.RIDER, LAKE)
	w:advance(2)
	eq(P.state(r), "ingroup", "control: before it")
	r = land(w:reload(r))
	for _ = 1, 10 do
		w:advance(1)
		eq(P.state(r), "ingroup", "the driver's spot is remembered")
	end
	T.clean(w)
end)

-- The driver sells at two stations of the crew: one Warlock out in the Barrens, one in Orgrimmar with the driver. A rider for the
-- Barrens who is in the Barrens, far from that Warlock, waits for the summon.
test("same zone 2931: another station of the crew out in a zone: a rider far from it has not arrived, one beside it has", function()
	local WEST, NORTH = at(1413, 0.30, 0.75, "The Barrens"), at(1413, 0.45, 0.15, "The Barrens")
	local w = H.NewWorld({})
	function w.sight(a, b) return (yards(a, b) or 1e9) <= 100 end
	local locks, helpers = { P.DRIVER, P.SECOND }, { P.THIRD }
	local cs = {}
	for i, n in ipairs({ P.DRIVER, P.SECOND, P.THIRD }) do
		cs[i] = land(w:addClient(n, { spot = i == 2 and WEST or "Orgrimmar", class = i < 3 and "WARLOCK" or "MAGE", shards = 20, saved = P.crewSaved(n, locks, helpers) }))
	end
	w:addBot("Dan Miller", { spot = NORTH, class = "ROGUE" })
	w:group({ P.DRIVER, P.SECOND, P.THIRD })
	w:advance(8)
	local DR = cs[1].W.Drive
	ok(DR.SetOpen(true) ~= false, "control: open")
	w:advance(5)
	eq(DR.MultiStation(), true, "control: two stations")
	w:join(w:player(P.DRIVER), w:player("Dan Miller"))
	w:advance(1)
	local unit = DR.units[P.key("Dan Miller")]
	local c = { station = "The Barrens" }
	eq(DR.ArrivedAt(c, unit), false, "in the zone, far from the Warlock")
	w:move("Dan Miller", at(1413, 0.31, 0.75, "The Barrens"))
	eq(DR.ArrivedAt(c, unit), true, "beside the Warlock")
	w:move("Dan Miller", NORTH)
	local real = cs[1].env.C_Map.GetPlayerMapPosition
	cs[1].env.C_Map.GetPlayerMapPosition = function() return nil end
	eq(DR.ArrivedAt(c, unit), true, "not known: the zone decides, as before")
	cs[1].env.C_Map.GetPlayerMapPosition = real
	T.clean(w)
end)
