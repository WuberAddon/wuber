-- A driver in WUBER HOUR is at the top, also when they ask more: asked first by a booking, named first wherever a fare is said
-- before the click, and picked first wherever Wuber picks one driver by itself.
--   before that   open before busy before paused, heard first-hand before told, who let this player down goes back
--   the price     the fare said before the click is the fare of the driver who is asked, and nobody dearer is asked after them
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2932 hour first"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local V = dofile(T.dir .. "/lib/hear.lua")
local ME, SPOT = T.TESTCHAR, "Ratchet"
local FIRST, SECOND = "Hour Hh", "Hour Ii"

local function say(w, r, name, price, o)
	o = o or {}
	if not w:player(name) then V.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = o.dest or SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(price), o.state or "open", "1", "4", r.W.VERSION
	f[13], f[14], f[16] = tostring(o.queue or 0), "1", "1"
	if o.hour then f[33] = "1" end
	for i, v in pairs(o.f or {}) do f[i] = tostring(v) end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "WHISPER", r)
	if o.hour then eq(r.W.drivers[r.W.Key(name)].wuberHour, true, "setup: " .. name .. " wears the hour's mark") end
end
local function hourly(w, r, name, price, o)
	o = o or {}
	o.hour = true
	say(w, r, name, price, o)
end

local function rider(seed, opts)
	local w = T.newWorld({ seed = seed or 1 })
	opts = opts or {}
	opts.rewrite, opts.packed, opts.turn = R.onLists, true, true
	local r = R.rider(w, ME, opts)
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	r.W.DriverList.CLOSE_FARE = 0 -- (2.9.8: here every copper counts; who shares close fares: tests/v2961/close_fares_test.lua)
	r.env.GetGameTime = function() return 16, 30 end -- (WUBER HOUR runs)
	T.settle(w)
	return w, r
end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end
local function plan(r, cap) return names(r.W.Booking.Plan(SPOT, cap or 100000).drivers) end
-- the drivers who got a request, in order, each once
local function asked(w)
	local out, seen = {}, {}
	for _, e in ipairs(T.msgs(w, "R", ME)) do
		if not seen[e.target] then
			seen[e.target] = true
			out[#out + 1] = e.target
		end
	end
	return table.concat(out, ",")
end
local function lastPrice(w)
	local e = T.msgs(w, "R", ME)
	return e[#e] and tonumber(T.fields(e[#e])[5])
end
local function tile(r, place)
	for _, pk in ipairs((r.W.Mod("UI.Rider.Home").pickWhereTiles(r.W.UI.Drivers()))) do
		if r.W.SamePlace(pk.place, place or SPOT) then return pk.minPrice end
	end
end
local function named(r) -- the fare every map, tip and pin names for the place
	local best
	for _, d in pairs(r.W.drivers) do
		if d.state == "open" and r.W.LowerFare(d, best) then best = d end
	end
	return best.name
end
local function plain(w, r)
	say(w, r, "Plain Aa", 5000)
	say(w, r, "Plain Bb", 6000)
	say(w, r, "Plain Cc", 6500)
end

---------------------------------------------------------------------------
-- The booking
---------------------------------------------------------------------------

test("2932 hour first: a dearer driver in the hour is asked first, and the button, the tile and the map say that fare", function()
	local w, r = rider(1)
	plain(w, r)
	eq(plan(r), "Plain Aa,Plain Bb,Plain Cc", "setup: by the price")
	hourly(w, r, FIRST, 6700)
	eq(plan(r), FIRST .. ",Plain Aa,Plain Bb", "the hour's driver first, then by the price")
	eq(tile(r), 6700, "the tile says from 67 silver: who is asked")
	eq(named(r), FIRST, "the fare to name for the place")
	eq(select(2, r.W.Map.DriversTo({ name = SPOT })), 6700, "on the map's tag too")
	ok(r.W.Booking.Start(SPOT, 6700), "started")
	w:advance(1)
	eq(asked(w), FIRST, "asked first")
	eq(lastPrice(w), 6700, "at the fare that was said")
	T.clean(w)
end)

-- the two buttons that ask for a place: the place's own page and "Where to?" on Home
for _, home in ipairs({ false, true }) do
	local where = home and "Where to?" or "the place's page"
	test("2932 hour first: " .. where .. ": the click asks the hour's driver at the fare the button said, then nobody dearer", function()
		local w, r = rider(2, { screenW = 1365, screenH = 768 })
		local W = r.W
		V.online(w, FIRST)
		w:addBot(FIRST, { spot = SPOT, class = "WARLOCK" }) -- (the click's chat whisper needs somebody it can reach)
		local function all(late)
			plain(w, r)
			hourly(w, r, FIRST, 6500)
			if late then say(w, r, "Dear Dd", 9500) hourly(w, r, SECOND, 6700) end
		end
		all()
		W.db.coach, W.db.advanced = true, false
		W.UI.Toggle(true)
		if home then W.UI.state.wherePlace = SPOT W.UI.Show("home") else W.UI.Show("place", SPOT) end
		if W.UI.state.splashing then W.UI.EndSplash() end
		W.UI.RefreshNow()
		w:advance(1.5)
		W.UI.state.animUntil = 0
		W.UI.SyncSecure()
		local s = W.UI.state.screens
		local button = home and s.home.where.go or s.confirm.request
		local text = home and button.sub:GetText() or button.label:GetText()
		ok(text:find("65s", 1, true), "the button says that driver's fare: " .. text)
		eq(button.shownMax, 6500, "and that is the limit of the booking")
		eq(r:topAt(button), r.env.WuberRequestButton, "setup: the secure button takes the click")
		all(true) -- (a second one in the hour and somebody else, both dearer than the button said, just before the click)
		r:clickOn(button)
		w:advance(1)
		eq(asked(w), FIRST, "the hour's driver is asked first")
		eq(lastPrice(w), 6500, "at that fare")
		for _ = 1, 7 do w:advance(9) all(true) end
		eq(asked(w), FIRST .. ",Plain Aa,Plain Bb,Plain Cc", "then the others by the price, nobody above it")
		T.clean(w)
	end)
end

test("2932 hour first: a driver in the hour who does not answer goes back; the next booking asks the others first", function()
	local w, r = rider(3)
	local function all() plain(w, r) hourly(w, r, FIRST, 5000) end
	all()
	eq(plan(r), FIRST .. ",Plain Aa,Plain Bb", "setup: first")
	r.W.RequestRide(r.W.Key(FIRST))
	for _ = 1, 5 do w:advance(9) all() end
	eq(r.W.ride.state, "timeout", "setup: no answer")
	eq(names(r.W.DriverList.OpenFor(SPOT)), "Plain Aa,Plain Bb,Plain Cc," .. FIRST, "behind the others in a booking")
	eq(names(r.W.DriverList.Sorted("ready")), "Plain Aa,Plain Bb,Plain Cc," .. FIRST, "in Ready now")
	eq(names(r.W.UI.Drivers()), "Plain Aa,Plain Bb,Plain Cc," .. FIRST, "and in the driver list")
	eq(tile(r), 5000, "the tile")
	eq(named(r), "Plain Aa", "the fare to name")
	T.clean(w)
end)

test("2932 hour first: two in the hour go by the price between them", function()
	local w, r = rider(4)
	plain(w, r)
	hourly(w, r, FIRST, 6700)
	hourly(w, r, SECOND, 6600)
	eq(names(r.W.DriverList.OpenFor(SPOT)), SECOND .. "," .. FIRST .. ",Plain Aa,Plain Bb,Plain Cc", "the cheaper one first")
	eq(tile(r), 6600, "the tile")
	hourly(w, r, SECOND, 6600, { queue = 1 })
	eq(names(r.W.DriverList.OpenFor(SPOT)), FIRST .. "," .. SECOND .. ",Plain Aa,Plain Bb,Plain Cc", "with a rider waiting the cheaper one is behind the other")
	eq(tile(r), 6700, "the tile says the fare of the one who is asked")
	T.clean(w)
end)

test("2932 hour first: a favourite of the rider's own is still asked before anybody, and their fare is the one that is said", function()
	local w, r = rider(5)
	plain(w, r)
	hourly(w, r, FIRST, 6700)
	r.W.ToggleFav("Plain Cc")
	eq(plan(r), "Plain Cc," .. FIRST .. ",Plain Aa", "the favourite, the hour's driver, the rest")
	eq(tile(r), 6500, "the tile")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What comes before the hour
---------------------------------------------------------------------------

test("2932 hour first: a busy or paused driver in the hour stands behind who is open; one only told of behind who was heard", function()
	for _, state in ipairs({ "busy", "paused" }) do
		local w, r = rider(6)
		plain(w, r)
		hourly(w, r, FIRST, 5000, { state = state })
		eq(plan(r), "Plain Aa,Plain Bb,Plain Cc", state .. ": not asked")
		eq(r.W.DriverList.Sorted("best")[1].name, "Plain Aa", state .. ": not first")
		eq(r.W.UI.Drivers()[4].name, FIRST, state .. ": last in the list")
		eq(tile(r), 5000, state .. ": the tile")
		T.clean(w)
	end
	local w, r = rider(7)
	plain(w, r)
	hourly(w, r, FIRST, 5000)
	row(r, FIRST).told = true
	eq(r.W.DriverList.Sorted("best")[4].name, FIRST, "told: last")
	eq(named(r), "Plain Aa", "told: names no fare")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wherever Wuber picks one driver by itself
---------------------------------------------------------------------------

test("2932 hour first: the news of a watched place names the hour's driver", function()
	local w, r = rider(10)
	local got
	r.W.Listen("WATCH_HIT", function(d, n) got = d.name .. " of " .. n end)
	r.W.db.watch = r.W.db.watch or {}
	r.W.UI.ToggleWatch(SPOT)
	local fighting = true
	r.env.InCombatLockdown = function() return fighting end
	say(w, r, "Plain Aa", 5000)
	hourly(w, r, FIRST, 6700)
	w:advance(15)
	fighting = false
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(1)
	eq(got, FIRST .. " of 2", "the news")
	T.clean(w)
end)

test("2932 hour first: the small cards at a flight master, in the air and on the maps take the hour's driver", function()
	local w, r = rider(11, { spot = "Undercity", screenW = 1365, screenH = 768 })
	local W = r.W
	local TO = "Tarren Mill"
	say(w, r, "Plain Aa", 5000, { dest = TO })
	say(w, r, "Plain Bb", 6000, { dest = TO })
	hourly(w, r, FIRST, 6700, { dest = TO })
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	eq(W.Mod("UI.Bird").Pick().name, FIRST, "the card beside the flight map")
	-- in the air
	local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
		{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 } }
	W.db.flights = W.db.flights or {}
	W.db.flights["H|undercity|tarren mill"] = { t = 240, tat = r.env.time(), tsrc = "own" }
	w:openTaxiMap(r, NODES)
	w:fly(r, 2, 240, TO)
	w:advance(3)
	local card = r.env.WuberInFlight
	ok(card and card:IsShown(), "setup: the card in the air")
	eq(card.key, W.Key(FIRST), "the card in the air")
	-- the minimap button's line
	local lines
	local real = W.Theme.TipShow
	W.Theme.TipShow = function(_, _, l) lines = l end
	local b = r.env.WuberMinimapButton
	b:GetScript("OnEnter")(b)
	W.Theme.TipShow = real
	local text = {}
	for _, l in ipairs(lines or {}) do text[#text + 1] = tostring(type(l) == "table" and l[1] or l) end
	text = table.concat(text, " | ")
	ok(text:find(W.PlaceLabel(TO) .. " " .. W.Money(6700), 1, true), "the minimap names their fare: " .. text)
	-- a driver who let this player down is no pick, in the hour or not
	local down = W.LetDown
	W.LetDown = function(key) return key == W.Key(FIRST) end
	eq(W.Mod("UI.Bird").Pick().name, "Plain Aa", "a driver in the hour who let this player down is not picked")
	W.LetDown = down
	T.clean(w)
end)

-- the world map alone, drawn: a function that draws it again and gives { [driver key] = price tag or "-" }, and the keys
local function worldMap(r)
	local W = r.W
	local Mod = W.Mod("UI.Rider.WorldMap")
	Mod.Reset()
	W.UI.Fold.IsUnfolded = function() return true end
	local holder = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	holder:SetSize(360, 544)
	holder:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 400, -100)
	Mod.Build(holder)
	return function()
		Mod.Show("world")
		Mod.Refresh()
		local tags, keys = {}, {}
		for _, p in ipairs(Mod.cache.maps[holder].pins) do
			if p:IsShown() then
				keys[#keys + 1] = p.key
				tags[p.key] = p.tag and p.tag:IsShown() and p.tag.label and p.tag.label:GetText() or "-"
			end
		end
		return tags, table.concat(keys, ",")
	end
end

test("2932 hour first: the world map's pin for a place speaks for the hour's driver, and for who is open first", function()
	local w, r = rider(12)
	local W = r.W
	local map = worldMap(r)
	local function pin() return (select(2, map())) end
	say(w, r, "Plain Aa", 5000)
	hourly(w, r, FIRST, 6700)
	eq(pin(), W.Key(FIRST), "the pin opens the hour's driver")
	hourly(w, r, FIRST, 6700, { state = "busy" })
	eq(pin(), W.Key("Plain Aa"), "a busy driver in the hour does not speak for the place")
	say(w, r, "Plain Aa", 5000, { state = "busy" })
	hourly(w, r, FIRST, 6700, { state = "paused" })
	eq(pin(), W.Key("Plain Aa"), "nor a paused one ahead of a busy driver")
	T.clean(w)
end)

test("2932 hour first: a dear driver in the hour does not cost their place its price tag on the world map", function()
	local w, r = rider(12)
	local W = r.W
	local map = worldMap(r)
	say(w, r, "Plain Aa", 5000)
	say(w, r, "Plain Bb", 6000, { dest = "Undercity" })
	say(w, r, "Plain Cc", 7000, { dest = "Booty Bay" })
	say(w, r, "Plain Dd", 8000, { dest = "Gadgetzan" })
	local before = map()
	ok(before[W.Key("Plain Aa")] ~= "-", "setup: the place has a tag")
	eq(before[W.Key("Plain Dd")], "-", "setup: the dearest place has none")
	hourly(w, r, FIRST, 6700)
	local after = map()
	ok(after[W.Key(FIRST)] and after[W.Key(FIRST)] ~= "-", "their place keeps its tag: " .. tostring(after[W.Key(FIRST)]))
	eq(after[W.Key("Plain Dd")], "-", "and the dearest place has none")
	T.clean(w)
end)
