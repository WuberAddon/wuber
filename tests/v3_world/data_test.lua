-- Tests of the world view's data half: UI.Rider.WorldMap Mod.Data and Mod.Acts. No window is ever built, except in the last
-- test, which holds the data against what today's drawing of the same scene shows (it goes with that drawing).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local PLACES = { ["anita lift"] = T.ANITA, ["bob stone"] = T.BOB, ["cal cole"] = "Cal Cole", ["dee dark"] = "Dee Dark", ["eve ember"] = "Eve Ember" }

-- a rider in Orgrimmar with no drivers, no wishes and no beacon; opts as T.rider's
local function world(opts)
	local w = T.newWorld()
	local r = T.rider(w, nil, opts)
	T.settle(w)
	local s = { w = w, r = r, W = r.W, UI = r.W.UI, Mod = r.W.Mod("UI.Rider.WorldMap"), wanted = {} }
	s.W.Bounty.Demand = function() return s.wanted end
	s.W.Bounty.Mine = function() return s.mine and { place = s.mine, copper = 6000 } or nil end
	s.W.DriverBeacon = function() return s.beacon end
	return s
end

local function driver(s, key, dest, state, price, more)
	local d = { key = key, name = PLACES[key] or key, dest = dest, state = state or "open", price = price or 5000, team = 3,
		service = "Rides", heard = s.r.env.GetTime() }
	for k, v in pairs(more or {}) do d[k] = v end
	s.W.drivers[key] = d
	return d
end

local function clear(s)
	for k in pairs(s.W.drivers) do s.W.drivers[k] = nil end
	s.wanted, s.mine, s.beacon = {}, nil, nil
	s.W.db.mapView = nil
end

local function byId(list, id)
	for _, e in ipairs(list or {}) do if e.id == id then return e end end
end

-- It stands there: a spot of a zone map (typed in here), turned into world yards by the fake game, never by the addon.
local function stands(e, mapID, x, y, what)
	ok(e, what .. ": is there")
	local cont, wx, wy = H.toWorld(mapID, x, y)
	eq(e.cont, cont, what .. ": its continent")
	ok(math.abs(e.wx - wx) < 1 and math.abs(e.wy - wy) < 1, ("%s: stands at %.0f, %.0f, not %.0f, %.0f"):format(what, e.wx, e.wy, wx, wy))
end

-- a table as text, keys sorted; a frame, a function or anything else that is not plain data is an error
local function dump(v, path)
	path = path or "out"
	local kind = type(v)
	if kind ~= "table" then
		ok(kind == "string" or kind == "number" or kind == "boolean" or kind == "nil", path .. " is a " .. kind)
		return kind .. ":" .. tostring(v)
	end
	eq(getmetatable(v), nil, path .. " has a metatable (a frame?)")
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b)
		if type(a) ~= type(b) then return type(a) < type(b) end
		return a < b
	end)
	for i, k in ipairs(keys) do keys[i] = tostring(k) .. "=" .. dump(v[k], path .. "." .. tostring(k)) end
	return "{" .. table.concat(keys, ",") .. "}"
end

-- Every state of the view: set up, what the pane was opened with, what the data must say.
local STATES = {
	{ id = "quiet", check = function(d)
		eq(d.mode, "world", "World is the default")
		eq(#d.drivers, 0) eq(#d.wishes, 0)
		eq(d.own, nil) eq(d.route, nil) eq(d.focus, nil)
		stands(d.me, 1454, 0.5, 0.5, "you, in Orgrimmar")
		eq(d.continents[1].id, 1, "Kalimdor first") eq(d.continents[2].id, 0)
		eq(d.continents[1].name, "Kalimdor") eq(d.continents[2].name, "Eastern Kingdoms")
		eq(d.continents[1].where, "here") eq(d.continents[2].where, "other")
		eq(d.continents[1].tone, "accent") eq(d.continents[2].tone, "muted")
		eq(#d.continents[0 + 1].bounds, 4, "the fallback's box")
	end },
	{ id = "control", check = function(d)
		eq(d.views[1].id, "here") eq(d.views[1].on, false) eq(d.views[2].on, true)
		eq(d.views[1].offer.label, "Here") eq(d.views[1].offer.tip, "The zone you're in, with drivers near you.")
		eq(d.views[1].offer.act, "view") eq(d.views[1].offer.arg, "here")
		eq(d.views[2].offer.label, "World") eq(d.views[2].offer.tip, "Both continents: flight routes, drivers and wanted places.")
		eq(d.views[2].offer.arg, "world")
	end },
	{ id = "here_saved", set = function(s) s.W.db.mapView = "here" driver(s, "bob stone", "Ratchet") end, check = function(d)
		eq(d.mode, "here", "the saved pick") eq(d.views[1].on, true) eq(d.views[2].on, false)
		eq(d.drivers, nil, "nothing of the world view") eq(d.lines, nil) eq(d.continents, nil) eq(d.legend, nil)
	end },
	{ id = "world_told", arg = { mode = "world" }, set = function(s) s.W.db.mapView = "here" end, check = function(d, s)
		eq(d.mode, "world", "a tip's Show me wins over the saved pick") ok(d.lines, "and is whole")
		eq(s.W.db.mapView, "here", "which stays as it was")
	end },
	{ id = "open", set = function(s) driver(s, "bob stone", "Ratchet", "open", 5500, { queue = 0 }) end, check = function(d, s)
		eq(#d.drivers, 1)
		local p = d.drivers[1]
		eq(p.key, "bob stone") eq(p.place, "Ratchet") eq(p.cont, 1) eq(p.state, "open") eq(p.price, 5500)
		eq(p.tone, "accent") eq(p.dim, false) eq(p.crown, nil) eq(p.count, nil, "one driver: no number")
		eq(p.tag, "55s")
		stands(p, 1413, 0.627, 0.370, "Ratchet's pin")
		eq(p.offer.label, "To Ratchet")
		eq(p.offer.tip, s.W.ShowName(T.BOB, "driver") .. " · 55s · No queue\nClick to book " .. s.W.ShowName(T.BOB, "driver") .. ".")
		eq(p.offer.act, "driver") eq(p.offer.arg, "bob stone")
	end },
	{ id = "queue", set = function(s) driver(s, "cal cole", "Ratchet", "open", 5000, { queue = 2 }) end, check = function(d)
		eq(d.drivers[1].offer.tip, "Cal · 50s · 2 in the queue\nClick to book Cal.")
	end },
	{ id = "queue_unknown", set = function(s) driver(s, "cal cole", "Ratchet") end, check = function(d)
		eq(d.drivers[1].offer.tip, "Cal · 50s\nClick to book Cal.")
	end },
	{ id = "busy", set = function(s) driver(s, "cal cole", "Ratchet", "busy", 5000, { queue = 2 }) end, check = function(d)
		local p = d.drivers[1]
		eq(p.tone, "muted") eq(p.dim, true)
		eq(p.offer.tip, "Cal · 50s · busy\nClick to see this driver.")
	end },
	{ id = "paused", set = function(s) driver(s, "cal cole", "Ratchet", "paused") end, check = function(d)
		eq(d.drivers[1].state, "paused") eq(d.drivers[1].dim, true)
		eq(d.drivers[1].offer.tip, "Cal · 50s · paused\nClick to see this driver.", "never called busy")
	end },
	{ id = "creator", set = function(s)
		driver(s, "dee dark", "Ratchet")
		s.creator = "dee dark"
	end, check = function(d)
		eq(d.drivers[1].tone, "gold") eq(d.drivers[1].crown, "creator") eq(d.drivers[1].dim, false)
	end },
	{ id = "vig", set = function(s)
		driver(s, "eve ember", "Ratchet")
		s.vig = "eve ember"
	end, check = function(d)
		eq(d.drivers[1].tone, "accent") eq(d.drivers[1].crown, "vig")
	end },
	{ id = "shared_place", set = function(s)
		driver(s, "bob stone", "Gadgetzan", "busy", 1000)
		driver(s, "cal cole", "Gadgetzan", "open", 9000)
	end, check = function(d)
		eq(#d.drivers, 1, "one pin a place")
		eq(d.drivers[1].count, "2") eq(d.drivers[1].key, "cal cole", "the open driver speaks for it, dearer or not")
		eq(d.drivers[1].tag, "90s", "with her price")
		ok(d.drivers[1].offer.tip:find("· busy", 1, true) and d.drivers[1].offer.tip:find("Click to see every driver here.", 1, true), "both are named, and the click favours neither (3.0.2)")
		eq(d.drivers[1].offer.act, "place") eq(d.drivers[1].offer.arg, "Gadgetzan")
	end },
	{ id = "many_places", set = function(s)
		for i, at in ipairs({ "Gadgetzan", "Ratchet", "Everlook", "Undercity" }) do driver(s, "driver " .. i, at, "open", 4000 + i * 1000) end
		driver(s, "driver 5", "Kargath", "busy", 100)
	end, check = function(d)
		eq(#d.drivers, 5)
		local tags = {}
		for _, p in ipairs(d.drivers) do if p.tag then tags[#tags + 1] = p.id .. " " .. p.tag end end
		eq(table.concat(tags, ", "), "everlook 70s, gadgetzan 50s, ratchet 60s", "the three strongest: open ones, cheapest first")
	end },
	{ id = "unlisted_place", set = function(s)
		driver(s, "bob stone", "Behind the old mill", "open", 5000, { mapID = 1413, x = 0.40, y = 0.40 })
		driver(s, "cal cole", "Somewhere else entirely")
	end, check = function(d)
		eq(#d.drivers, 1, "a place nobody knows gets a pin only where the driver says she stands")
		eq(d.drivers[1].key, "bob stone")
		stands(d.drivers[1], 1413, 0.40, 0.40, "where she says she stands")
		eq(d.drivers[1].offer.label, "To Behind the old mill")
	end },
	{ id = "names_hidden", set = function(s)
		driver(s, "cal cole", "Ratchet")
		s.W.db.streamHide = true
	end, done = function(s) s.W.db.streamHide = nil end, check = function(d)
		eq(d.drivers[1].offer.tip:find("Cal", 1, true), nil, "Streaming: hide names")
		eq(d.drivers[1].offer.arg, "cal cole", "the click still knows her")
	end },
	{ id = "own", set = function(s) s.beacon = { dest = "Undercity", price = 5000 } end, check = function(d)
		stands(d.own, 1458, 0.5, 0.5, "your own pin, Undercity") eq(d.own.tag, "You") eq(d.own.offer.label, "You, as a driver")
		eq(d.own.offer.tip, "Riders see you in Undercity for 50s. You can't book yourself. Click to open the Drive tab.")
		eq(d.own.offer.act, "drive") eq(d.own.offer.arg, nil)
	end },
	{ id = "own_unnamed", set = function(s) s.beacon = { mapID = 1413, x = 0.4, y = 0.4, price = 5000 } end, check = function(d)
		stands(d.own, 1413, 0.40, 0.40, "your own pin, where you stand")
		ok(d.own.offer.tip:find("^Riders see you in your place for 50s%."), d.own.offer.tip)
	end },
	{ id = "own_private", set = function(s) s.beacon = { dest = "Undercity", price = 5000, only = { ["cal cole"] = "Cal Cole" } } end,
		check = function(d) eq(d.own, nil, "a private beacon is on no map") end },
	{ id = "own_nowhere", set = function(s) s.beacon = { price = 5000 } end, check = function(d) eq(d.own, nil) end },
	{ id = "wish_one", set = function(s) s.wanted = { { place = "Everlook", riders = 1 } } end, check = function(d)
		eq(#d.wishes, 1) eq(d.wishes[1].count, "1") eq(d.wishes[1].mine, false)
		stands(d.wishes[1], 1452, 0.615, 0.385, "Everlook's coin")
		eq(d.wishes[1].title, "Wanted: Everlook")
		eq(d.wishes[1].tip, "1 rider wants to go here. Nothing is paid now.")
		eq(d.wishes[1].offer, nil, "a coin has no click")
	end },
	{ id = "wish_many", set = function(s) s.wanted = { { place = "Everlook", riders = 3 }, { place = "Kargath", riders = 120 } } end, check = function(d)
		eq(byId(d.wishes, "everlook").count, "3")
		eq(byId(d.wishes, "everlook").tip, "3 riders want to go here. Nothing is paid now.")
		eq(byId(d.wishes, "kargath").count, "99", "the number on the coin stops at 99")
		ok(byId(d.wishes, "kargath").tip:find("120 riders", 1, true), "the words don't")
	end },
	{ id = "wish_mine", set = function(s) s.mine = "Everlook" end, check = function(d)
		eq(d.wishes[1].count, "1") eq(d.wishes[1].mine, true)
		eq(d.wishes[1].tip, "You asked for it. Nothing is paid now.", "never \"1 rider\" about yourself")
	end },
	{ id = "wish_mine_and_others", set = function(s) s.wanted, s.mine = { { place = "Everlook", riders = 2 } }, "Everlook" end, check = function(d)
		eq(#d.wishes, 1, "one coin a place") eq(d.wishes[1].count, "3")
		eq(d.wishes[1].tip, "You asked for it. 2 riders want to go here. Nothing is paid now.")
	end },
	{ id = "wish_names", set = function(s) s.wanted = { { place = "The Crossroads", riders = 2 }, { place = "Crossroads", riders = 1 } } end, check = function(d)
		eq(#d.wishes, 1, "two names of one place are one coin, not two on the same spot") eq(d.wishes[1].count, "3")
	end },
	{ id = "wishes_off", set = function(s)
		s.wanted, s.mine = { { place = "Everlook", riders = 2 } }, "Undercity"
		s.W.db.drive = s.W.db.drive or {}
		s.W.db.drive.opts = s.W.db.drive.opts or {}
		s.W.db.drive.opts.watchBounty = false
	end, done = function(s) s.W.db.drive.opts.watchBounty = nil end, check = function(d)
		eq(#d.wishes, 1, "Show what riders want is off: only your own") eq(d.wishes[1].id, "undercity")
	end },
	{ id = "wish_unknown", set = function(s) s.wanted = { { place = "Nowhere at all", riders = 2 } } end,
		check = function(d) eq(#d.wishes, 0) end },
	{ id = "route_same_side", arg = { route = { from = "Orgrimmar", to = "Gadgetzan" } }, check = function(d, s)
		ok(#d.route.legs >= 1, "legs")
		eq(d.route.crossing, nil) eq(d.route.onward, nil)
		local nodes, last = s.W.TAXI.nodes, d.route.legs[#d.route.legs]
		for _, leg in ipairs(d.route.legs) do
			eq(leg.kind, "flight") eq(leg.cont, 1) eq(leg.to, 1)
			local a, b = leg.id:match("^(%d+):(%d+)$")
			a, b = nodes[tonumber(a)], nodes[tonumber(b)]
			local p = leg.pts
			ok(math.abs(p[1] - a[3]) + math.abs(p[2] - a[4]) < 200, leg.id .. " starts at " .. a[1])
			ok(math.abs(p[#p - 1] - b[3]) + math.abs(p[#p] - b[4]) < 200, leg.id .. " ends at " .. b[1])
		end
		eq(nodes[tonumber(last.id:match(":(%d+)$"))][1], "Gadgetzan", "the last leg ends there")
		eq(d.focus.id, "gadgetzan", "the end is ringed") eq(d.focus.wish, false)
	end },
	{ id = "route_zeppelin", arg = { route = { from = "Orgrimmar", to = "Tarren Mill" }, focus = "Tarren Mill" }, check = function(d)
		local legs = d.route.legs
		eq(legs[1].id, "23:11") eq(legs[1].kind, "zeppelin") eq(legs[1].cont, 1) eq(legs[1].to, 0)
		eq(d.route.crossing, "23:11") eq(d.route.onward, "continues by zeppelin")
		eq(legs[2].kind, "flight") eq(legs[2].cont, 0)
		eq(d.focus.id, "tarren mill")
		stands(d.focus, 1424, 0.620, 0.200, "the ring, Tarren Mill")
	end },
	{ id = "route_boat", arg = { route = { from = "Ratchet", to = "Booty Bay" } }, check = function(d)
		local cross = byId(d.route.legs, d.route.crossing)
		eq(cross.kind, "boat") eq(cross.cont, 1) eq(cross.to, 0)
		eq(table.concat(cross.pts, " "), "-894.6 -3773 -14444.3 509.6", "from Ratchet to Booty Bay")
		eq(d.route.onward, "continues by boat")
	end },
	{ id = "route_back", arg = { route = { from = "Gadgetzan", to = "Orgrimmar" } }, check = function(d, s)
		local nodes, p = s.W.TAXI.nodes, d.route.legs[1].pts
		local a = nodes[tonumber(d.route.legs[1].id:match("^(%d+)"))]
		eq(a[1], "Gadgetzan")
		ok(math.abs(p[1] - a[3]) + math.abs(p[2] - a[4]) < 200, "a path flown the other way round starts where you do")
	end },
	{ id = "route_from_here", arg = { route = { to = "Gadgetzan" } }, check = function(d) ok(d.route and #d.route.legs >= 1, "from where you stand") end },
	{ id = "route_none", arg = { route = { from = "Gadgetzan", to = "Gadgetzan" }, focus = "Gadgetzan" }, check = function(d)
		eq(d.route, nil, "no way to fly") eq(d.focus.id, "gadgetzan", "the ring stays")
	end },
	-- (what UI/Rider/Confirm.lua hands over there: the route and the ring, wherever you stand)
	{ id = "arrived", spot = "Ratchet", arg = { route = { to = "Ratchet" }, focus = "Ratchet" }, check = function(d)
		stands(d.me, 1413, 0.627, 0.370, "you, in Ratchet")
		eq(d.route, nil, "nothing left to fly") eq(d.focus.id, "ratchet", "the place is still ringed")
	end },
	{ id = "no_destination", arg = { route = false, focus = false }, check = function(d) eq(d.route, nil) eq(d.focus, nil) end },
	{ id = "focus_searched", arg = { focus = "Everlook" }, set = function(s)
		s.mine = "Everlook"
		driver(s, "bob stone", "Everlook")
	end, check = function(d)
		eq(d.route, nil) eq(d.focus.id, "everlook")
		eq(d.focus.wish, true, "a coin lies there: the ring goes round it")
		eq(d.focus.id, d.drivers[1].id, "the drawing knows which pin must not move")
	end },
	{ id = "focus_unknown", arg = { focus = "Nowhere at all" }, check = function(d) eq(d.focus, nil) end },
}

local function setup(s, st)
	clear(s)
	s.creator, s.vig = nil, nil
	s.w:placePlayer(s.r.player, st.spot or "Orgrimmar")
	if st.set then st.set(s) end
	s.W.IsCreator = function(key) return key ~= nil and key == s.creator end
	s.W.IsVig = function(key) return key ~= nil and key == s.vig end
end

for _, st in ipairs(STATES) do
	test("v3.world data: " .. st.id, function()
		local s = world()
		setup(s, st)
		st.check(s.Mod.Data(st.arg), s)
		T.clean(s.w)
	end)
end

test("v3.world data: one table filled again through every state says the same as a new one; nothing is sent, saved or built", function()
	local s = world()
	local out = {}
	for _, order in ipairs({ { 1, #STATES, 1 }, { #STATES, 1, -1 } }) do
		for i = order[1], order[2], order[3] do
			local st = STATES[i]
			setup(s, st)
			local saved, made, sent = dump(s.W.db.drive) .. tostring(s.W.db.mapView), #s.r.widgets, #s.w.addonLog
			local fresh = dump(s.Mod.Data(st.arg))
			eq(dump(s.Mod.Data(st.arg, out)), fresh, st.id .. ": nothing left over from the state before")
			eq(dump(s.Mod.Data(st.arg, out)), fresh, st.id .. ": the same answer twice")
			eq(dump(s.W.db.drive) .. tostring(s.W.db.mapView), saved, st.id .. ": nothing saved")
			eq(#s.r.widgets, made, st.id .. ": no frame made")
			eq(#s.w.addonLog, sent, st.id .. ": nothing sent")
			if st.done then st.done(s) end
		end
	end
	eq(s.Mod.cache.last, nil, "the map was never built")
	T.clean(s.w)
end)

test("v3.world data: a pin keeps its table by place when others come and go", function()
	local s = world()
	setup(s, {})
	driver(s, "bob stone", "Ratchet")
	local out = s.Mod.Data()
	local pin, lines = out.drivers[1], out.lines
	driver(s, "cal cole", "Gadgetzan")
	s.Mod.Data(nil, out)
	eq(out.drivers[1].id, "gadgetzan", "sorted by place") eq(out.drivers[2], pin, "Ratchet's own table")
	eq(pin.offer.arg, "bob stone")
	eq(out.lines, lines, "the flight lines are not made again")
	T.clean(s.w)
end)

test("v3.world data: drivers at an unknown place share a pin by how near they stand, and a walk never changes its id", function()
	local s = world()
	setup(s, {})
	-- (the fake game's Barrens is 2380 yards wide: 0.0004 of it is about a yard)
	local bob = driver(s, "bob stone", "Behind the old mill", "open", 5000, { mapID = 1413, y = 0.40 })
	local cal = driver(s, "cal cole", "Behind the old mill", "open", 6000, { mapID = 1413, y = 0.40 })
	for step = 0, 200 do
		bob.x = 0.40 + step * 0.0004
		cal.x = bob.x + 0.0004
		local d = s.Mod.Data()
		eq(#d.drivers, 1, "a yard apart, one pin, at step " .. step)
		eq(d.drivers[1].id, "at:behind the old mill") eq(d.drivers[1].count, "2")
	end
	cal.x = bob.x + 0.0273
	eq(#s.Mod.Data().drivers, 1, "65 yards apart: still one")
	cal.x = bob.x + 0.0319
	eq(#s.Mod.Data().drivers, 2, "76 yards apart: two")
	cal.x = bob.x + 0.0273
	local pin = s.Mod.Data().drivers[1]
	bob.price = 9000 -- (the list now starts with Cal)
	local after = s.Mod.Data().drivers[1]
	eq(after.key, "cal cole", "the cheaper one speaks") eq(after.id, pin.id, "the same pin")
	eq(after.wx, pin.wx, "in the same place") eq(after.wy, pin.wy)
	driver(s, "abe ash", "Behind the old mill", "open", 6000, { mapID = 1413, y = 0.40, x = bob.x })
	eq(s.Mod.Data().drivers[1].id, pin.id, "nor does a driver who joins them")
	s.W.drivers["bob stone"] = nil
	eq(s.Mod.Data().drivers[1].id, pin.id, "or the first of them leaving")
	T.clean(s.w)
end)

test("v3.world data: a very low fare neither speaks for its place nor gets a price tag; its true price stays in the tooltip", function()
	local s = world()
	setup(s, {})
	driver(s, "bob stone", "Ratchet", "open", 5000)
	driver(s, "cal cole", "Ratchet", "open", 20000)
	driver(s, "dee dark", "Gadgetzan", "open", 5000)
	driver(s, "eve ember", "Everlook", "busy", 20000)
	s.W.DriverList.Quiet = function(d) return d.price == 5000 end
	local d = s.Mod.Data()
	local at = {}
	for _, e in ipairs(d.drivers) do at[e.id] = e end
	eq(at.ratchet.key, "cal cole", "the usual fare speaks") eq(at.ratchet.quiet, nil) eq(at.ratchet.tag, "2g")
	ok(at.ratchet.offer.tip:find("Bob", 1, true) or at.ratchet.offer.tip:find("50s", 1, true), "both are named with their price")
	eq(at.gadgetzan.quiet, true) eq(at.gadgetzan.tag, nil, "no tag") eq(at.gadgetzan.offer.arg, "dee dark", "still there to click")
	T.clean(s.w)
end)

test("v3.world data: a pin for every place that has a driver, and at most 40 coins", function()
	local s = world()
	setup(s, {})
	local n = 0
	for _, p in ipairs(s.W.PLACES) do
		if s.W.PlaceWorld(p) and s.W.FindPlace(p.name) == p then
			n = n + 1
			driver(s, "driver " .. n, p.name)
			s.wanted[n] = { place = p.name, riders = 1 }
		end
	end
	ok(n > 45, "control: enough places: " .. n)
	local d = s.Mod.Data()
	eq(#d.drivers, n, "no place with a driver is left out") eq(#d.wishes, 40)
	T.clean(s.w)
end)

test("v3.world data: each side sees its own lines, flight points and legend; unknown counts as Horde, its boats are just boats", function()
	for _, case in ipairs({ { "Horde", "H", "Boat or zeppelin" }, { "Alliance", "A", "Boat" }, { "Horde", "H", "Boat", unknown = true } }) do
		local s = world({ faction = case[1], spot = case[1] == "Horde" and "Orgrimmar" or "Stormwind" })
		if case.unknown then s.W.Faction = function() return "" end end
		local d, nodes = s.Mod.Data(), s.W.TAXI.nodes
		eq(d.side, case[2])
		local words = {}
		for _, l in ipairs(d.legend) do words[#words + 1] = l.id .. "=" .. l.text end
		eq(table.concat(words, " "), "flight=Flight boat=" .. case[3] .. " driver=Driver bounty=Wanted")
		local seen, boats = {}, 0
		for _, l in ipairs(d.lines) do
			ok(not seen[l.id], "one line each: " .. l.id)
			seen[l.id] = true
			local a, b = l.id:match("^(%d+)[:~](%d+)$")
			ok(nodes[tonumber(a)][5]:find(case[2], 1, true) and nodes[tonumber(b)][5]:find(case[2], 1, true), l.id .. " is " .. case[1])
			ok(#l.pts >= 4 and #l.pts % 2 == 0, l.id .. " has points")
			if l.kind == "boat" then boats = boats + 1 end
		end
		ok(#d.lines - boats > 20 and boats >= 2, "flights and crossings: " .. #d.lines .. ", " .. boats)
		-- where they run: each end lies at its own flight master, a crossing's exactly, on the continents it names
		local at = {}
		for _, p in ipairs(d.points) do at[p.id] = p end
		for _, l in ipairs(d.lines) do
			local a, b = l.id:match("^(%d+)[:~](%d+)$")
			local p, near = l.pts, l.kind == "boat" and 0.01 or 200
			a, b = at[tonumber(a)], at[tonumber(b)]
			eq(l.cont, a.cont) eq(l.to, b.cont)
			ok(math.abs(p[1] - a.wx) + math.abs(p[2] - a.wy) < near, l.id .. " starts at " .. a.place)
			ok(math.abs(p[#p - 1] - b.wx) + math.abs(p[#p] - b.wy) < near, l.id .. " ends at " .. b.place)
		end
		local ratchet, uc = byId(d.points, 80), byId(d.points, 11)
		eq(table.concat({ ratchet.cont, ratchet.wx, ratchet.wy }, " "), "1 -894.6 -3773", "Ratchet's flight master")
		eq(table.concat({ uc.cont, uc.wx, uc.wy }, " "), "0 1568.6 268", "Undercity's")
		local all, shown = 0, 0
		for _ in pairs(nodes) do all = all + 1 end
		eq(#d.points, all, "every flight master, for the crop")
		for _, p in ipairs(d.points) do
			eq(p.shown, nodes[p.id][5]:find(case[2], 1, true) ~= nil)
			if p.shown then shown = shown + 1 eq(p.title, nodes[p.id][1]) eq(p.tip, "A flight master.") else eq(p.title, nil) end
		end
		ok(shown > 20 and shown < all, "yours are shown")
		eq(s.Mod.Data().continents[1].where, case[1] == "Horde" and "here" or "other")
		T.clean(s.w)
	end
end)

test("v3.world data: where you are unknown (an instance): no dot, neither continent brighter", function()
	local s = world()
	s.r.env.C_Map.GetBestMapForUnit = function() return nil end
	local d = s.Mod.Data()
	eq(d.me, nil)
	for _, c in ipairs(d.continents) do eq(c.where, "unknown") eq(c.tone, "muted") end
	T.clean(s.w)
end)

test("v3.world data: what flight masters taught about the map is handed over, and its key changes with it", function()
	local s = world()
	local d = s.Mod.Data()
	eq(d.continents[2].cal, nil) eq(d.continents[2].calKey, nil)
	s.W.db.mapCal = { [0] = { a = -1e-5, b = -6e-5, c = 0.5, d = -4e-5, e = 1e-5, f = 0.4, n = 4, at = 1,
		pts = { [11] = { 0.1, 0.1 }, [13] = { 0.2, 0.2 }, [17] = { 0.3, 0.3 }, [21] = { 0.4, 0.4 } } } }
	s.Mod.Data(nil, d)
	eq(d.continents[2].cal.b, -6e-5)
	ok(d.continents[2].cal ~= s.W.db.mapCal[0], "a copy, never the saved table")
	local key = d.continents[2].calKey
	s.W.db.mapCal[0].b = -7e-5
	s.Mod.Data(nil, d)
	ok(d.continents[2].calKey ~= key and d.continents[2].cal.b == -7e-5, "a better fit")
	T.clean(s.w)
end)

test("v3.world data: in German every word is German", function()
	local s = world({ locale = "deDE", languageOn = true })
	setup(s, {})
	driver(s, "cal cole", "Ratchet", "open", 5000, { queue = 2 })
	s.mine, s.beacon = "Everlook", { dest = "Undercity", price = 5000 }
	local d = s.Mod.Data({ route = { from = "Orgrimmar", to = "Tarren Mill" } })
	eq(d.views[2].offer.label, "Welt")
	eq(d.drivers[1].offer.tip, "Cal · 50s · 2 in der Warteschlange\nKlicke, um Cal zu buchen.")
	eq(d.wishes[1].tip, "Du hast darum gebeten. Jetzt wird nichts bezahlt.")
	eq(d.own.offer.label, "Du, als Fahrer")
	eq(d.route.onward, "weiter per Zeppelin")
	eq(d.legend[2].text, "Boot oder Zeppelin")
	T.clean(s.w)
end)

test("v3.world acts: the view is saved, a driver's pin opens her page and books nothing, your own pin opens Drive", function()
	local s = world()
	local A, got = s.Mod.Acts, {}
	eq(A.view("here"), true) eq(s.W.db.mapView, "here") eq(s.Mod.Wanted(), "here")
	eq(A.view("world"), true) eq(s.W.db.mapView, "world")
	local done, why = A.view("moon")
	eq(done, false) eq(why, "view") eq(s.W.db.mapView, "world", "the pick stands")
	s.UI.Show = function(screen, key) got[#got + 1] = screen .. " " .. tostring(key) return true end
	s.UI.SelectTab = function(name) got[#got + 1] = "tab " .. name return true end
	eq(A.driver("bob stone"), true) eq(A.drive(), true)
	eq(table.concat(got, ", "), "confirm bob stone, tab Drive")
	done, why = A.driver(nil)
	eq(done, false) eq(why, "driver") eq(#got, 2, "no driver: nothing opens")
	s.UI.SelectTab = function() return false end
	done, why = A.drive()
	eq(done, false) eq(why, "closed", "a tab that can't open is said")
	eq(s.W.ride, nil) eq(#T.msgs(s.w, "R"), 0, "nothing asked")
	T.clean(s.w)
end)

test("v3.world acts: every offer in every state names an act that is there", function()
	local s = world()
	local function look(v)
		if type(v) ~= "table" then return end
		if v.act then eq(type(s.Mod.Acts[v.act]), "function", tostring(v.act)) ok(v.label and v.label ~= "" and v.tip and v.tip ~= "", "words") end
		for _, x in pairs(v) do look(x) end
	end
	for _, st in ipairs(STATES) do
		setup(s, st)
		look(s.Mod.Data(st.arg))
		if st.done then st.done(s) end
	end
	T.clean(s.w)
end)

-- A list of lines as today's drawing cuts them up: pane pixels, simplified by eps, one piece for each two points.
local function pieces(Mod, lines, eps)
	local out = {}
	for _, l in ipairs(lines) do
		local px = {}
		for i = 1, #l.pts, 2 do
			local x, y = Mod.Project(i == 1 and l.cont or l.to, l.pts[i], l.pts[i + 1])
			px[#px + 1], px[#px + 2] = x, y
		end
		px = Mod.simplify(px, eps)
		for i = 1, #px - 3, 2 do
			if px[i] ~= px[i + 2] or px[i + 1] ~= px[i + 3] then out[#out + 1] = { l.id, px[i], px[i + 1], px[i + 2], px[i + 3] } end
		end
	end
	return out
end

local function near(ax, ay, bx, by, what)
	ok(ax and ay and bx and by and math.abs(ax - bx) < 0.01 and math.abs(ay - by) < 0.01,
		("%s: %s, %s and not %s, %s"):format(what, tostring(ax), tostring(ay), tostring(bx), tostring(by)))
end

-- a tooltip's words (a part's tip may be asked when it is shown)
local function tipOf(p, k)
	local v = p.wuberTip[k]
	if type(v) == "function" then return v(p) end
	return v
end

local function sameLines(Mod, pool, lines, what)
	-- (the drawing doubles its tolerance until its texture budget holds)
	local eps, want = Mod.WM.EPS, nil
	for _ = 1, 8 do
		want = pieces(Mod, lines, eps)
		if #want <= pool.used then break end
		eps = eps * 2
	end
	eq(#want, pool.used, what .. ": as many pieces")
	for i, p in ipairs(want) do
		local a, b = H.state[pool.list[i]].startPoint, H.state[pool.list[i]].endPoint
		near(a[3], -a[4], p[2], p[3], what .. " " .. p[1] .. " from")
		near(b[3], -b[4], p[4], p[5], what .. " " .. p[1] .. " to")
	end
end

test("v3.world data: what is drawn is what the data says", function()
	for _, side in ipairs({ "Horde", "Alliance" }) do
		local s = world({ faction = side, spot = side == "Horde" and "Orgrimmar" or "Stormwind" })
		local Mod, W = s.Mod, s.W
		setup(s, {})
		s.creator, s.vig = "dee dark", "eve ember"
		-- (no two places so close that the drawing pushes their pins apart: each pin must stand where the data says)
		driver(s, "bob stone", "Ratchet", "open", 5500, { queue = 1 })
		driver(s, "cal cole", "Ratchet", "busy", 100)
		driver(s, "dee dark", "Undercity", "paused", 7000)
		driver(s, "eve ember", "Gadgetzan", "open", 6000)
		driver(s, "fay fern", "Everlook", "open", 9000, { queue = 0 })
		driver(s, "gil gray", "Behind the old mill", "open", 9500, { mapID = 1451, x = 0.40, y = 0.40 })
		s.wanted, s.mine = { { place = "Everlook", riders = 1 }, { place = "Kargath", riders = 4 } }, "Everlook"
		s.beacon = { dest = "Booty Bay", price = 5000 }
		s.UI.Fold.IsUnfolded = function() return true end
		local holder = s.r.env.CreateFrame("Frame", nil, s.r.env.UIParent)
		holder:SetSize(360, 544)
		holder:SetPoint("TOPLEFT", s.r.env.UIParent, "TOPLEFT", 400, -100)
		local arg = { route = { from = side == "Horde" and "Orgrimmar" or "Theramore", to = "Everlook" }, focus = "Everlook" }
		Mod.Build(holder)
		Mod.Show("world", arg)
		local wm, d = Mod.cache.maps[holder], Mod.Data(arg)
		-- where a drawn thing stands in the pane, and where the data's yards put it
		local function drawn(f)
			local _, _, _, x, y = f:GetPoint()
			return x, -y
		end
		local function placed(e, f, dx, dy, what)
			local fx, fy = drawn(f)
			local x, y = Mod.Project(e.cont, e.wx, e.wy)
			ok(x, what .. " is on the map")
			near(fx, fy, x + dx, y + dy, what)
		end
		local pins = {}
		for i = 1, wm.pinCount do pins[wm.pins[i].key] = wm.pins[i] end
		eq(#d.drivers, wm.pinCount, "pins")
		for _, e in ipairs(d.drivers) do
			local p = pins[e.key]
			ok(p, e.key .. " has a pin")
			eq(e.offer.label, tipOf(p, "title")) eq(e.offer.tip, tipOf(p, "text"))
			eq(e.count or "", p.count:GetText() or "")
			eq(e.crown == "creator", (p.crown and p.crown:IsShown()) == true) eq(e.crown == "vig", (p.vigCrown and p.vigCrown:IsShown()) == true)
			if p.tag and p.tag:IsShown() then ok(e.tag, e.key .. " has a price tag") end
			placed(e, p, 0, 2, e.key .. "'s pin") -- (its foot, 2 under the spot)
		end
		eq(#d.wishes, wm.coinCount, "coins")
		for i, e in ipairs(d.wishes) do
			eq(e.title, wm.coins[i].wuberTip.title) eq(e.tip, wm.coins[i].wuberTip.text) eq(e.count, wm.coins[i].count:GetText())
			-- (beside its place: where exactly depends on the pins there)
			local at, px, py = wm.coinAt[e.id], Mod.Project(e.cont, e.wx, e.wy)
			local cx, cy = drawn(wm.coins[i])
			near(cx, cy, at[1], at[2], e.id .. "'s coin")
			ok(math.abs(cx - px) <= 19 and math.abs(cy - py) <= 9, e.id .. "'s coin beside its place")
		end
		eq(d.own.offer.label, tipOf(wm.ownPin, "title")) eq(d.own.offer.tip, tipOf(wm.ownPin, "text"))
		placed(d.own, wm.ownPin, -12, 2, "your own pin")
		eq(#d.lines, wm.routeCount, "lines")
		sameLines(Mod, wm.lines, d.lines, "the line")
		sameLines(Mod, wm.gold, d.route.legs, "the route")
		local n = 0
		for _, p in ipairs(d.points) do
			if p.shown then
				n = n + 1
				eq(p.title, wm.nodes[n].wuberTip.title) eq(p.tip, wm.nodes[n].wuberTip.text)
				placed(p, wm.nodes[n].dot, 0, 0, p.title)
			end
		end
		ok(not (wm.nodes[n + 1] and wm.nodes[n + 1]:IsShown()), "no more flight points")
		for i, l in ipairs(d.legend) do eq(l.text, wm.legend[i]:GetText()) end
		eq(d.route ~= nil, wm.gold.used > 0, "a route") eq(d.route and d.route.onward, wm.seaSpec and wm.seaSpec.label)
		eq(d.focus ~= nil, wm.focusRing:IsShown() == true, "the ring") eq(d.me ~= nil, wm.me:IsShown() == true, "the dot")
		placed(d.me, wm.me, 0, 0, "the dot")
		local rx, ry = drawn(wm.focusRing)
		near(rx, ry, wm.coinAt[d.focus.id][1], wm.coinAt[d.focus.id][2], "the ring round the coin")
		Mod.Show("world", { focus = "Kargath", route = false })
		s.wanted = {}
		Mod.Refresh()
		placed(Mod.Data({ focus = "Kargath" }).focus, wm.focusRing, 0, 0, "the ring where no coin lies")
		T.clean(s.w)
	end
end)
