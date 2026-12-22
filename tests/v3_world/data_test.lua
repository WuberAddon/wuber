-- Tests of the world view's data half: UI.Rider.WorldMap Mod.Data and Mod.Acts. No window is ever built, except in the last
-- test, which holds the data against what today's drawing of the same scene shows (it goes with that drawing).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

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
		eq(d.me.cont, 1, "you, in Kalimdor")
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
		eq(d.views[2].offer.label, "World") eq(d.views[2].offer.tip, "Both continents: flight routes, drivers and bounties.")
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
		ok(d.drivers[1].offer.tip:find("· busy", 1, true) and d.drivers[1].offer.tip:find("Click to book Cal.", 1, true), "both are named")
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
		eq(d.drivers[1].key, "bob stone") eq(d.drivers[1].cont, 1)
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
		eq(d.own.cont, 0) eq(d.own.tag, "You") eq(d.own.offer.label, "You, as a driver")
		eq(d.own.offer.tip, "Riders see you in Undercity for 50s. You can't book yourself. Click to open the Drive tab.")
		eq(d.own.offer.act, "drive") eq(d.own.offer.arg, nil)
	end },
	{ id = "own_unnamed", set = function(s) s.beacon = { mapID = 1413, x = 0.4, y = 0.4, price = 5000 } end, check = function(d)
		eq(d.own.cont, 1)
		ok(d.own.offer.tip:find("^Riders see you in your place for 50s%."), d.own.offer.tip)
	end },
	{ id = "own_private", set = function(s) s.beacon = { dest = "Undercity", price = 5000, only = { ["cal cole"] = "Cal Cole" } } end,
		check = function(d) eq(d.own, nil, "a private beacon is on no map") end },
	{ id = "own_nowhere", set = function(s) s.beacon = { price = 5000 } end, check = function(d) eq(d.own, nil) end },
	{ id = "wish_one", set = function(s) s.wanted = { { place = "Everlook", riders = 1 } } end, check = function(d)
		eq(#d.wishes, 1) eq(d.wishes[1].count, "1") eq(d.wishes[1].cont, 1) eq(d.wishes[1].mine, false)
		eq(d.wishes[1].title, "Wanted: Everlook")
		eq(d.wishes[1].tip, "1 rider wants to go here. A bounty is a wish, not a payment.")
		eq(d.wishes[1].offer, nil, "a coin has no click")
	end },
	{ id = "wish_many", set = function(s) s.wanted = { { place = "Everlook", riders = 3 }, { place = "Kargath", riders = 120 } } end, check = function(d)
		eq(byId(d.wishes, "everlook").count, "3")
		eq(byId(d.wishes, "everlook").tip, "3 riders want to go here. A bounty is a wish, not a payment.")
		eq(byId(d.wishes, "kargath").count, "99", "the number on the coin stops at 99")
		ok(byId(d.wishes, "kargath").tip:find("120 riders", 1, true), "the words don't")
	end },
	{ id = "wish_mine", set = function(s) s.mine = "Everlook" end, check = function(d)
		eq(d.wishes[1].count, "1") eq(d.wishes[1].mine, true)
		eq(d.wishes[1].tip, "Your bounty. A bounty is a wish, not a payment.", "never \"1 rider\" about yourself")
	end },
	{ id = "wish_mine_and_others", set = function(s) s.wanted, s.mine = { { place = "Everlook", riders = 2 } }, "Everlook" end, check = function(d)
		eq(#d.wishes, 1, "one coin a place") eq(d.wishes[1].count, "3")
		eq(d.wishes[1].tip, "Your bounty. 2 riders want to go here. A bounty is a wish, not a payment.")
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
		eq(d.focus.id, "tarren mill") eq(d.focus.cont, 0)
	end },
	{ id = "route_boat", arg = { route = { from = "Ratchet", to = "Booty Bay" } }, check = function(d)
		local cross = byId(d.route.legs, d.route.crossing)
		eq(cross.kind, "boat") eq(cross.cont, 1) eq(cross.to, 0)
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
	{ id = "arrived", arg = { route = false, focus = false }, check = function(d) eq(d.route, nil) eq(d.focus, nil) end },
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

test("v3.world data: at most 40 pins and 40 coins", function()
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
	eq(#d.drivers, 40) eq(#d.wishes, 40)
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
		eq(table.concat(words, " "), "flight=Flight boat=" .. case[3] .. " driver=Driver bounty=Bounty")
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
	eq(d.wishes[1].tip, "Dein Kopfgeld. Ein Kopfgeld ist ein Wunsch, keine Zahlung.")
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

test("v3.world data: says the same as today's drawing of the same scene", function()
	for _, side in ipairs({ "Horde", "Alliance" }) do
		local s = world({ faction = side, spot = side == "Horde" and "Orgrimmar" or "Stormwind" })
		local Mod, W = s.Mod, s.W
		setup(s, {})
		s.creator, s.vig = "dee dark", "eve ember"
		driver(s, "bob stone", "Ratchet", "open", 5500, { queue = 1 })
		driver(s, "cal cole", "Ratchet", "busy", 100)
		driver(s, "dee dark", "Undercity", "paused", 7000)
		driver(s, "eve ember", "Gadgetzan", "open", 6000)
		driver(s, "fay fern", "Everlook", "open", 9000, { queue = 0 })
		driver(s, "gil gray", "Behind the old mill", "open", 9500, { mapID = 1413, x = 0.40, y = 0.40 })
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
		local pins = {}
		for i = 1, wm.pinCount do pins[wm.pins[i].key] = wm.pins[i] end
		eq(#d.drivers, wm.pinCount, "pins")
		for _, e in ipairs(d.drivers) do
			local p = pins[e.key]
			ok(p, e.key .. " has a pin")
			eq(e.offer.label, p.wuberTip.title) eq(e.offer.tip, p.wuberTip.text)
			eq(e.count or "", p.count:GetText() or "")
			eq(e.crown == "creator", (p.crown and p.crown:IsShown()) == true) eq(e.crown == "vig", (p.vigCrown and p.vigCrown:IsShown()) == true)
			if p.tag and p.tag:IsShown() then ok(e.tag, e.key .. " has a price tag") end
		end
		eq(#d.wishes, wm.coinCount, "coins")
		for i, e in ipairs(d.wishes) do
			eq(e.title, wm.coins[i].wuberTip.title) eq(e.tip, wm.coins[i].wuberTip.text) eq(e.count, wm.coins[i].count:GetText())
		end
		eq(d.own.offer.label, wm.ownPin.wuberTip.title) eq(d.own.offer.tip, wm.ownPin.wuberTip.text)
		eq(#d.lines, wm.routeCount, "lines")
		local n = 0
		for _, p in ipairs(d.points) do
			if p.shown then
				n = n + 1
				eq(p.title, wm.nodes[n].wuberTip.title) eq(p.tip, wm.nodes[n].wuberTip.text)
				local x, y = Mod.Project(p.cont, p.wx, p.wy)
				local _, _, _, px, py = wm.nodes[n]:GetPoint()
				ok(math.abs(px - x) < 0.01 and math.abs(py + y) < 0.01, p.title .. " stands where it is drawn")
			end
		end
		ok(not (wm.nodes[n + 1] and wm.nodes[n + 1]:IsShown()), "no more flight points")
		for i, l in ipairs(d.legend) do eq(l.text, wm.legend[i]:GetText()) end
		eq(d.route ~= nil, wm.gold.used > 0, "a route") eq(d.route and d.route.onward, wm.seaSpec and wm.seaSpec.label)
		eq(d.focus ~= nil, wm.focusRing:IsShown() == true, "the ring") eq(d.me ~= nil, wm.me:IsShown() == true, "the dot")
		T.clean(s.w)
	end
end)
