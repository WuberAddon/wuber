-- 2.9.8: a proven VIG is at the top, also when they ask more: asked first by a booking, named first wherever a fare is said
-- before the click, and picked first wherever Wuber picks one driver by itself.
--   before that   open before busy before paused, heard first-hand before told, who let this player down goes back
--   only free     with riders waiting or ahead, or no seat, a VIG goes by the price like everybody
--   never         a mark nobody has proven; above the rider's own price limit; above WUBER HOUR's price in WUBER HOUR
--   the price     the fare said before the click is the fare of the driver who is asked, and nobody dearer is asked after them
-- The lists as they were: tests/ride/vig_first_test.lua. Loaded by tests/run.lua with its helper table T;
-- lua tests/run.lua "298 vig first"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local V = dofile(T.dir .. "/lib/vig.lua")
local ME, SPOT = T.TESTCHAR, "Ratchet"
local VIG, VIG2 = "Vig Lock", "Pop Lock"
local HOUR = { [33] = "1" }

local function say(w, r, name, price, o)
	o = o or {}
	if not w:player(name) then V.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = o.dest or SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(price), o.state or "open", "1", "4", r.W.VERSION
	f[13], f[14], f[16] = tostring(o.queue or 0), "1", "1"
	if o.vig or o.claim then f[25] = "1" end
	for i, v in pairs(o.f or {}) do f[i] = tostring(v) end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "WHISPER", r)
	if o.vig then
		V.mark(r.W, name)
		ok(r.W.IsVig(r.W.Key(name)), "setup: " .. name .. " is a proven VIG")
	end
end
local function vig(w, r, name, price, o)
	o = o or {}
	o.vig = true
	say(w, r, name, price, o)
end

local function rider(seed, opts)
	local w = T.newWorld({ seed = seed or 1 })
	opts = opts or {}
	opts.rewrite, opts.packed, opts.turn = R.onLists, true, true
	local r = R.rider(w, ME, opts)
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	r.W.DriverList.CLOSE_FARE = 0 -- (2.9.8: here every copper counts; who shares close fares: tests/v2961/close_fares_test.lua)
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
	say(w, r, "Plain Cc", 7000)
end

---------------------------------------------------------------------------
-- The booking
---------------------------------------------------------------------------

test("298 vig first: a dearer proven VIG is asked first, and the button, the tile and the map say that fare", function()
	local w, r = rider(1)
	plain(w, r)
	eq(plan(r), "Plain Aa,Plain Bb,Plain Cc", "setup: by the price")
	vig(w, r, VIG, 9000)
	eq(plan(r), VIG .. ",Plain Aa,Plain Bb", "the VIG first, then by the price")
	eq(tile(r), 9000, "the tile says from 90 silver: who is asked")
	eq(named(r), VIG, "the fare to name for the place")
	eq(select(2, r.W.Map.DriversTo({ name = SPOT })), 9000, "on the map's tag too")
	ok(r.W.Booking.Start(SPOT, 9000), "started")
	w:advance(1)
	eq(asked(w), VIG, "asked first")
	eq(lastPrice(w), 9000, "at the fare that was said")
	T.clean(w)
end)

test("298 vig first: with a real proof, and not before it", function()
	local w = T.newWorld()
	local r = T.rider(w, "Gold Rider")
	T.settle(w)
	V.use(r.W)
	local function best() return r.W.DriverList.OpenFor(SPOT)[1].name end
	local CLAIM = { flag = "1", held = "1", ver = r.W.VERSION, price = 9000 }
	V.hear(w, r, "Plain Aa", { price = 5000, ver = r.W.VERSION })
	V.hear(w, r, VIG, CLAIM)
	eq(best(), "Plain Aa", "claimed only")
	V.prove(w, r, VIG, (V.proof(VIG)))
	w:advance(12)
	V.hear(w, r, "Plain Aa", { price = 5000, ver = r.W.VERSION })
	V.hear(w, r, VIG, CLAIM)
	eq(r.W.IsVig(r.W.Key(VIG)), true, "setup: the proof checked out")
	eq(best(), VIG, "proven")
	T.clean(w)
end)

-- the two buttons that ask for a place: the place's own page and "Where to?" on Home
for _, home in ipairs({ false, true }) do
	local where = home and "Where to?" or "the place's page"
	test("298 vig first: " .. where .. ": the click asks the VIG at the fare the button said, then nobody dearer", function()
		local w, r = rider(2, { screenW = 1365, screenH = 768 })
		local W = r.W
		V.online(w, VIG)
		w:addBot(VIG, { spot = SPOT, class = "WARLOCK" }) -- (the click's chat whisper needs somebody it can reach)
		local function all(late)
			plain(w, r)
			vig(w, r, VIG, 9000)
			if late then say(w, r, "Dear Dd", 9500) vig(w, r, VIG2, 12000) end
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
		ok(text:find("90s", 1, true), "the button says the VIG's fare: " .. text)
		eq(button.shownMax, 9000, "and that is the limit of the booking")
		eq(r:topAt(button), r.env.WuberRequestButton, "setup: the secure button takes the click")
		all(true) -- (a second VIG and somebody else, both dearer than the button said, just before the click)
		r:clickOn(button)
		w:advance(1)
		eq(asked(w), VIG, "the VIG is asked first")
		eq(lastPrice(w), 9000, "at that fare")
		for _ = 1, 7 do w:advance(9) all(true) end
		eq(asked(w), VIG .. ",Plain Aa,Plain Bb,Plain Cc", "then the others by the price, nobody above it")
		T.clean(w)
	end)
end

test("298 vig first: a VIG who does not answer goes back; the next booking asks the others first", function()
	local w, r = rider(3)
	local function all() plain(w, r) vig(w, r, VIG, 5000) end
	all()
	eq(plan(r), VIG .. ",Plain Aa,Plain Bb", "setup: first")
	r.W.RequestRide(r.W.Key(VIG))
	for _ = 1, 5 do w:advance(9) all() end
	eq(r.W.ride.state, "timeout", "setup: no answer")
	eq(names(r.W.DriverList.OpenFor(SPOT)), "Plain Aa,Plain Bb,Plain Cc," .. VIG, "behind the others in a booking")
	eq(names(r.W.DriverList.Sorted("ready")), "Plain Aa,Plain Bb,Plain Cc," .. VIG, "in Ready now")
	eq(names(r.W.UI.Drivers()), "Plain Aa,Plain Bb,Plain Cc," .. VIG, "and in the driver list")
	eq(tile(r), 5000, "the tile")
	eq(named(r), "Plain Aa", "the fare to name")
	T.clean(w)
end)

test("298 vig first: two VIGs go by the price between them", function()
	local w, r = rider(4)
	plain(w, r)
	vig(w, r, VIG, 9000)
	vig(w, r, VIG2, 8000)
	eq(names(r.W.DriverList.OpenFor(SPOT)), VIG2 .. "," .. VIG .. ",Plain Aa,Plain Bb,Plain Cc", "the cheaper VIG first")
	eq(tile(r), 8000, "the tile")
	vig(w, r, VIG2, 8000, { queue = 1 })
	eq(names(r.W.DriverList.OpenFor(SPOT)), VIG .. ",Plain Aa,Plain Bb,Plain Cc," .. VIG2, "with a rider waiting the cheaper one goes by the price")
	eq(tile(r), 9000, "the tile says the fare of the one who is asked")
	T.clean(w)
end)

test("298 vig first: a favourite of the rider's own is still asked before anybody, and their fare is the one that is said", function()
	local w, r = rider(5)
	plain(w, r)
	vig(w, r, VIG, 9000)
	r.W.ToggleFav("Plain Cc")
	eq(plan(r), "Plain Cc," .. VIG .. ",Plain Aa", "the favourite, the VIG, the rest")
	eq(tile(r), 7000, "the tile")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What comes before the mark
---------------------------------------------------------------------------

test("298 vig first: only while free: with riders waiting or ahead, or no seat, a VIG goes by the price like everybody", function()
	for what, o in pairs({ waiting = { queue = 1 }, ahead = { f = { [28] = "1" } }, full = { f = { [9] = "0" } } }) do
		local w, r = rider(13)
		local W = r.W
		plain(w, r)
		vig(w, r, VIG, 9000, o)
		eq(row(r, VIG).state, "open", "setup: " .. what)
		eq(names(W.DriverList.OpenFor(SPOT)), "Plain Aa,Plain Bb,Plain Cc," .. VIG, what .. ": who is free and cheaper is asked first")
		eq(tile(r), 5000, what .. ": the tile")
		eq(named(r), "Plain Aa", what .. ": the fare to name")
		local best -- (the same on the screens' views of the drivers)
		for _, d in ipairs(W.UI.Drivers()) do if W.LowerFare(d, best) then best = d end end
		eq(best.name, "Plain Aa", what .. ": on a screen's view")
		eq(W.UI.Drivers()[1].name, VIG, what .. ": the mark keeps its place in the driver list")
		eq(W.DriverList.Sorted("ready")[1].name, VIG, what .. ": and in Ready now")
		vig(w, r, VIG, 9000, { f = { [9] = "" } })
		eq(plan(r), VIG .. ",Plain Aa,Plain Bb", what .. ": free again (seats unknown is room): first")
		T.clean(w)
	end
	-- no seat at the same price: the one who has room, whatever this player's own order at one price says
	for seed = 1, 6 do
		local w, r = rider(seed)
		say(w, r, "Plain Aa", 5000)
		vig(w, r, VIG, 5000, { f = { [9] = "0" } })
		local with = names(r.W.DriverList.Sorted("best"))
		r.W.IsVig = function() return false end
		eq(with, names(r.W.DriverList.Sorted("best")), "seed " .. seed .. ": at one price the mark of a full VIG moves nobody")
		T.clean(w)
	end
end)

test("298 vig first: a mark nobody has proven moves nobody, dearer or at the same price", function()
	for _, price in ipairs({ 9000, 5000 }) do
		for seed = 1, 3 do
			local w, r = rider(seed)
			for _, n in ipairs({ "Plain Aa", "Plain Bb", "Plain Cc" }) do say(w, r, n, 5000) end
			say(w, r, VIG, price)
			local before = names(r.W.DriverList.Sorted("best"))
			local list, fare = names(r.W.UI.Drivers()), named(r)
			say(w, r, VIG, price, { claim = true, f = { [22] = "9999" } })
			eq(r.W.IsVig(r.W.Key(VIG)), false, "setup: a claim, no proof")
			eq(names(r.W.DriverList.Sorted("best")), before, "seed " .. seed .. " at " .. price .. ": the same order")
			eq(names(r.W.UI.Drivers()), list, "the list too")
			eq(named(r), fare, "and the fare that is named")
			if price == 9000 then eq(names(r.W.DriverList.Sorted("best")):match("[^,]+$"), VIG, "dearer: last") end
			T.clean(w)
		end
	end
end)

test("298 vig first: a busy or paused VIG stands behind who is open; one only told of behind who was heard", function()
	for _, state in ipairs({ "busy", "paused" }) do
		local w, r = rider(6)
		plain(w, r)
		vig(w, r, VIG, 5000, { state = state })
		eq(plan(r), "Plain Aa,Plain Bb,Plain Cc", state .. ": not asked")
		eq(r.W.DriverList.Sorted("best")[1].name, "Plain Aa", state .. ": not first")
		eq(r.W.UI.Drivers()[4].name, VIG, state .. ": last in the list")
		eq(tile(r), 5000, state .. ": the tile")
		T.clean(w)
	end
	local w, r = rider(7)
	plain(w, r)
	vig(w, r, VIG, 5000)
	row(r, VIG).told = true
	eq(r.W.DriverList.Sorted("best")[4].name, VIG, "told: last")
	eq(named(r), "Plain Aa", "told: names no fare")
	T.clean(w)
end)

test("298 vig first: a VIG above the rider's own price limit is not asked and not named", function()
	local w, r = rider(8)
	r.W.db.bookMaxGold = 1
	plain(w, r)
	vig(w, r, VIG, 12000)
	eq(plan(r, 10000), "Plain Aa,Plain Bb,Plain Cc", "not in the plan")
	eq(tile(r), 5000, "the tile")
	eq(named(r), "Plain Aa", "the fare to name")
	-- the lines that name the first open driver of a place without a limit of their own
	eq(r.W.DriverList.OpenFor(SPOT)[1].name, "Plain Aa", "the first one for the place is who a booking asks")
	ok(r.W.Booking.Start(SPOT, 10000), "started")
	w:advance(1)
	eq(asked(w), "Plain Aa", "asked")
	r.W.CancelRide()
	r.W.db.bookMaxGold = 2
	eq(plan(r, 20000), VIG .. ",Plain Aa,Plain Bb", "with a limit that allows it: first")
	T.clean(w)
end)

test("298 vig first: WUBER HOUR: a VIG above the hour's price does not come before the hour's drivers", function()
	local w, r = rider(9)
	local clock = { 16, 30 }
	r.env.GetGameTime = function() return clock[1], clock[2] end
	say(w, r, "Hour Hh", 6700, { f = HOUR })
	say(w, r, "Plain Aa", 5000)
	vig(w, r, VIG, 9000)
	eq(row(r, "Hour Hh").wuberHour, true, "setup: the hour's mark counts")
	eq(plan(r), "Hour Hh," .. VIG .. ",Plain Aa", "the hour's driver, the VIG, the rest")
	eq(tile(r), 6700, "the tile says the hour's fare")
	eq(named(r), "Hour Hh", "the fare to name")
	vig(w, r, VIG2, 6700, { f = HOUR })
	eq(plan(r), VIG2 .. ",Hour Hh," .. VIG, "a VIG in the hour is first")
	vig(w, r, VIG2, 6000)
	eq(plan(r), VIG2 .. ",Hour Hh," .. VIG, "and one who asks no more than the hour's price anyway")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wherever Wuber picks one driver by itself
---------------------------------------------------------------------------

test("298 vig first: the news of a watched place names the VIG", function()
	local w, r = rider(10)
	local got
	r.W.Listen("WATCH_HIT", function(d, n) got = d.name .. " of " .. n end)
	r.W.db.watch = r.W.db.watch or {}
	r.W.UI.ToggleWatch(SPOT)
	local fighting = true
	r.env.InCombatLockdown = function() return fighting end
	say(w, r, "Plain Aa", 5000)
	vig(w, r, VIG, 9000)
	w:advance(15)
	fighting = false
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(1)
	eq(got, VIG .. " of 2", "the news")
	T.clean(w)
end)

test("298 vig first: the small cards at a flight master, in the air and on the maps take the VIG", function()
	local w, r = rider(11, { spot = "Undercity", screenW = 1365, screenH = 768 })
	local W = r.W
	local TO = "Tarren Mill"
	say(w, r, "Plain Aa", 5000, { dest = TO })
	say(w, r, "Plain Bb", 6000, { dest = TO })
	vig(w, r, VIG, 9000, { dest = TO })
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	eq(W.Mod("UI.Bird").Pick().name, VIG, "the card beside the flight map")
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
	eq(card.key, W.Key(VIG), "the card in the air")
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
	ok(text:find(W.PlaceLabel(TO) .. " " .. W.Money(9000), 1, true), "the minimap names their fare: " .. text)
	-- a driver who let this player down is no pick, with the mark or without
	local down = W.LetDown
	W.LetDown = function(key) return key == W.Key(VIG) end
	eq(W.Mod("UI.Bird").Pick().name, "Plain Aa", "a VIG who let this player down is not picked")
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

test("298 vig first: the world map's pin for a place speaks for the VIG, and for who is open first", function()
	local w, r = rider(12)
	local W = r.W
	local map = worldMap(r)
	local function pin() return (select(2, map())) end
	say(w, r, "Plain Aa", 5000)
	vig(w, r, VIG, 9000)
	eq(pin(), W.Key(VIG), "the pin opens the VIG")
	vig(w, r, VIG, 9000, { state = "busy" })
	eq(pin(), W.Key("Plain Aa"), "a busy VIG does not speak for the place")
	say(w, r, "Plain Aa", 5000, { state = "busy" })
	vig(w, r, VIG, 9000, { state = "paused" })
	eq(pin(), W.Key("Plain Aa"), "nor a paused one ahead of a busy driver")
	T.clean(w)
end)

test("298 vig first: a dear VIG does not cost their place its price tag on the world map", function()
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
	vig(w, r, VIG, 9000)
	local after = map()
	ok(after[W.Key(VIG)] and after[W.Key(VIG)] ~= "-", "the VIG's place keeps its tag: " .. tostring(after[W.Key(VIG)]))
	eq(after[W.Key("Plain Dd")], "-", "and the dearest place has none")
	T.clean(w)
end)
