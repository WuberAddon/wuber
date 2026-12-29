-- Price-first booking. The same quote must reach the button, map and request.
-- lua tests/run.lua "lowest fare:"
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

test("lowest fare: verified status cannot raise the quote or receive the first request", function()
	local w, r = rider(1)
	plain(w, r)
	vig(w, r, VIG, 9000)
	eq(plan(r), "Plain Aa", "only drivers at the quoted minimum")
	eq(tile(r), 5000, "destination tile")
	eq(named(r), "Plain Aa", "fare label")
	eq(select(2, r.W.Map.DriversTo({ name = SPOT })), 5000, "map")
	ok(r.W.Booking.Start(SPOT, 9000), "started")
	w:advance(1)
	eq(asked(w), "Plain Aa", "first request")
	eq(lastPrice(w), 5000, "quoted price")
	T.clean(w)
end)

test("lowest fare: a one copper cut beats status, favourites, history and queue length", function()
	local w, r = rider(2)
	local W = r.W
	say(w, r, "Plain Aa", 12000)
	w:advance(61) -- beyond the one-minute correction window for accidental prices
	vig(w, r, VIG, 6001)
	W.ToggleFav(VIG)
	say(w, r, "Plain Aa", 6000, { queue = 4, f = { [28] = "2" } })
	local cheap = row(r, "Plain Aa")
	ok(W.OrderPrice(cheap) > cheap.price, "test includes a recent price cut")
	for _, order in ipairs({ "price", "best", "ready", "offer" }) do
		eq(W.DriverList.Sorted(order)[1].key, cheap.key, order)
	end
	eq(W.UI.Drivers()[1].key, cheap.key, "cards")
	eq(plan(r), cheap.name, "current minimum")
	eq(plan(r, 5999), "", "cap")
	W.HideDriver(cheap.key, true)
	eq(plan(r), VIG, "a hidden driver is ineligible")
	T.clean(w)
end)

test("lowest fare: a cheaper live offer wins on retry and no price increase is automatic", function()
	local w, r = rider(3)
	local W = r.W
	say(w, r, "Plain Aa", 7000)
	say(w, r, "Plain Bb", 7000)
	vig(w, r, VIG, 9000)
	local first = W.Booking.Plan(SPOT, 10000)
	eq(#first.drivers, 2, "only the two tied minimum fares")
	local ride = W.Booking.Start(SPOT, 10000)
	w:advance(1)
	eq(ride.price, 7000, "first quote")
	say(w, r, "New Offer", 5000)
	w:inject(ride.driver, W.Encode("N", ride.id, "busy"), "WHISPER", r)
	w:advance(1)
	local retry = W.ride
	eq(retry.driver, "New Offer", "fresh comparison before retry")
	eq(retry.price, 5000, "new fare")
	eq(W.Booking.State().maxCopper, 5000, "limit follows the drop")
	w:inject(retry.driver, W.Encode("N", retry.id, "busy"), "WHISPER", r)
	w:advance(1)
	eq(W.Booking.State().active, false, "stopped")
	eq(asked(w), ride.driver .. ",New Offer", "no dearer fallback")
	T.clean(w)
end)

test("lowest fare: tied drivers are tried once each, with no dearer fallback", function()
	local w, r = rider(4)
	local W = r.W
	say(w, r, "Plain Aa", 5000)
	say(w, r, "Plain Bb", 5000)
	vig(w, r, VIG, 9000)
	local first = W.Booking.Plan(SPOT, 10000).drivers
	local ride = W.Booking.Start(SPOT, 10000)
	for i = 1, 2 do
		w:advance(1)
		eq(ride.driver, first[i].name, "tied driver " .. i)
		w:inject(ride.driver, W.Encode("N", ride.id, "busy"), "WHISPER", r)
		ride = W.ride
	end
	w:advance(1)
	eq(asked(w), names(first), "no extra driver")
	eq(W.Booking.State().active, false, "stopped")
	T.clean(w)
end)

test("lowest fare: a driver cannot accept at a price above the locked quote", function()
	local w, r = rider(9)
	local W = r.W
	say(w, r, "Plain Aa", 5000)
	vig(w, r, VIG, 9000)
	local ride = W.Booking.Start(SPOT, 10000)
	w:advance(1)
	w:inject(ride.driver, W.Encode("A", ride.id, 5001, 5), "WHISPER", r)
	w:advance(1)
	eq(W.Booking.State().active, false, "no other driver at the quote")
	eq(W.ride.state, "declined", "refused the higher price")
	eq(asked(w), "Plain Aa", "no automatic switch to a dearer driver")
	T.clean(w)
end)

test("lowest fare: verified status leaves the cheaper driver first", function()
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
	eq(best(), "Plain Aa", "proven status cannot override a lower fare")
	T.clean(w)
end)

-- the two buttons that ask for a place: the place's own page and "Where to?" on Home
for _, home in ipairs({ false, true }) do
	local where = home and "Where to?" or "the place's page"
	test("lowest fare: " .. where .. " quotes and requests only the lowest fare", function()
		local w, r = rider(2, { screenW = 1365, screenH = 768 })
		local W = r.W
		V.online(w, "Plain Aa")
		w:addBot("Plain Aa", { spot = SPOT, class = "WARLOCK" }) -- (the click's chat whisper needs somebody it can reach)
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
		ok(text:find("50s", 1, true), "lowest quote: " .. text)
		eq(button.shownMax, 5000, "and that is the limit of the booking")
		eq(r:topAt(button), r.env.WuberRequestButton, "setup: the secure button takes the click")
		all(true) -- (a second VIG and somebody else, both dearer than the button said, just before the click)
		r:clickOn(button)
		w:advance(1)
		eq(asked(w), "Plain Aa", "the cheapest is asked first")
		eq(lastPrice(w), 5000, "at that fare")
		for _ = 1, 7 do w:advance(9) all(true) end
		eq(asked(w), "Plain Aa", "no automatic increase")
		T.clean(w)
	end)
end

test("lowest fare: a missed request demotes a favourite only within the same fare", function()
	local w, r = rider(3)
	local function all() plain(w, r) vig(w, r, VIG, 5000) end
	all()
	r.W.ToggleFav(VIG)
	eq(plan(r), VIG .. ",Plain Aa", "setup: a favourite wins the tie")
	r.W.RequestRide(r.W.Key(VIG))
	for _ = 1, 5 do w:advance(9) all() end
	eq(r.W.ride.state, "timeout", "setup: no answer")
	eq(r.W.LetDown(r.W.Key(VIG)), true, "missed request recorded")
	local order = "Plain Aa," .. VIG .. ",Plain Bb,Plain Cc"
	eq(plan(r), "Plain Aa," .. VIG, "the other driver at the same fare goes first")
	eq(names(r.W.DriverList.OpenFor(SPOT)), order, "the two tied drivers precede higher fares")
	eq(names(r.W.DriverList.Sorted("ready")), order, "in Ready now")
	eq(names(r.W.UI.Drivers()), order, "and in the driver list")
	eq(tile(r), 5000, "the tile")
	eq(named(r), "Plain Aa", "the fare to name")
	say(w, r, "Plain Aa", 5001)
	eq(plan(r), VIG, "a missed request cannot promote a higher fare")
	T.clean(w)
end)

test("lowest fare: verified drivers keep their price position with and without a queue", function()
	local w, r = rider(4)
	plain(w, r)
	vig(w, r, VIG, 9000)
	vig(w, r, VIG2, 8000)
	local order = "Plain Aa,Plain Bb,Plain Cc," .. VIG2 .. "," .. VIG
	eq(names(r.W.DriverList.OpenFor(SPOT)), order, "all five drivers in fare order")
	eq(tile(r), 5000, "the tile")
	vig(w, r, VIG2, 8000, { queue = 1 })
	eq(names(r.W.DriverList.OpenFor(SPOT)), order, "a shorter queue cannot outweigh price")
	eq(tile(r), 5000, "the tile says the fare of the one who is asked")
	vig(w, r, VIG2, 5000, { queue = 1 })
	eq(plan(r), "Plain Aa," .. VIG2, "the shorter queue wins an exact tie")
	vig(w, r, VIG2, 5000)
	say(w, r, "Plain Aa", 5000, { queue = 1 })
	eq(plan(r), VIG2 .. ",Plain Aa", "reversing the queues reverses the tie")
	T.clean(w)
end)

test("lowest fare: a rider favourite can win an exact tie but cannot raise the quote", function()
	local w, r = rider(5)
	plain(w, r)
	vig(w, r, VIG, 9000)
	r.W.ToggleFav("Plain Cc")
	eq(plan(r), "Plain Aa", "the favourite costs more")
	eq(tile(r), 5000, "the tile")
	say(w, r, "Plain Cc", 5000, { queue = 1 })
	eq(plan(r), "Plain Cc,Plain Aa", "a favourite wins the tie before queue length")
	eq(tile(r), 5000, "the same quote after the cut")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Availability and eligibility
---------------------------------------------------------------------------

test("lowest fare: queue, seats and verified status never promote a higher fare", function()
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
		eq(W.UI.Drivers()[1].name, "Plain Aa", what .. ": the cheapest driver leads the list")
		eq(W.DriverList.Sorted("ready")[1].name, "Plain Aa", what .. ": and Ready now")
		vig(w, r, VIG, 9000, { f = { [9] = "" } })
		eq(W.DriverList.FreeOnly(row(r, VIG)), true, what .. ": available again with seats unknown")
		eq(plan(r), "Plain Aa", what .. ": availability cannot promote a higher fare")
		T.clean(w)
	end
	-- With equal fares the mark must not affect the order even when a driver has no seats.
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

test("lowest fare: a claimed mark never affects the order at equal or higher prices", function()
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

test("lowest fare: initial booking excludes busy, paused and second-hand listings", function()
	for _, state in ipairs({ "busy", "paused" }) do
		local w, r = rider(6)
		plain(w, r)
		vig(w, r, VIG, 5000, { state = state })
		eq(plan(r), "Plain Aa", state .. ": excluded from the minimum fare tie")
		eq(r.W.DriverList.Sorted("best")[1].name, "Plain Aa", state .. ": not first")
		eq(r.W.UI.Drivers()[4].name, VIG, state .. ": last in the list")
		eq(tile(r), 5000, state .. ": the tile")
		T.clean(w)
	end
	local w, r = rider(7)
	plain(w, r)
	vig(w, r, VIG, 5000)
	row(r, VIG).told = true
	eq(names(r.W.DriverList.Sorted("best")), "Plain Aa,Plain Bb,Plain Cc," .. VIG, "eligible drivers precede indirect leads")
	eq(named(r), "Plain Aa", "the directly heard fare wins the tie")
	eq(plan(r), "Plain Aa", "only directly heard drivers may be booked")
	say(w, r, "Plain Aa", 5001)
	eq(plan(r), "Plain Aa", "a lower second-hand listing remains ineligible")
	eq(tile(r), 5001, "the tile quotes the lowest eligible driver")
	eq(named(r), "Plain Aa", "a lower second-hand price cannot become the map quote")
	T.clean(w)
end)

test("lowest fare: raising the rider limit cannot promote a dearer verified driver", function()
	local w, r = rider(8)
	r.W.db.bookMaxGold = 1
	plain(w, r)
	vig(w, r, VIG, 12000)
	eq(names(r.W.DriverList.OpenFor(SPOT, 10000)), "Plain Aa,Plain Bb,Plain Cc", "the cap excludes the higher offer")
	eq(plan(r, 10000), "Plain Aa", "only the cheapest in the plan")
	eq(tile(r), 5000, "the tile")
	eq(named(r), "Plain Aa", "the fare to name")
	-- the lines that name the first open driver of a place without a limit of their own
	eq(r.W.DriverList.OpenFor(SPOT)[1].name, "Plain Aa", "the first one for the place is who a booking asks")
	ok(r.W.Booking.Start(SPOT, 10000), "started")
	w:advance(1)
	eq(asked(w), "Plain Aa", "asked")
	r.W.CancelRide()
	r.W.db.bookMaxGold = 2
	eq(names(r.W.DriverList.OpenFor(SPOT, 20000)), "Plain Aa,Plain Bb,Plain Cc," .. VIG, "the higher offer is now eligible")
	eq(plan(r, 20000), "Plain Aa", "the lowest quote still wins")
	T.clean(w)
end)

test("lowest fare: Wuber Hour and verified status cannot outweigh a cheaper offer", function()
	local w, r = rider(9)
	local clock = { 16, 30 }
	r.env.GetGameTime = function() return clock[1], clock[2] end
	say(w, r, "Hour Hh", 6700, { f = HOUR })
	say(w, r, "Plain Aa", 5000)
	vig(w, r, VIG, 9000)
	eq(row(r, "Hour Hh").wuberHour, true, "setup: the hour's mark counts")
	eq(names(r.W.DriverList.OpenFor(SPOT)), "Plain Aa,Hour Hh," .. VIG, "all three by price")
	eq(plan(r), "Plain Aa", "only the minimum fare")
	eq(tile(r), 5000, "the tile names the lowest fare")
	eq(named(r), "Plain Aa", "the fare to name")
	vig(w, r, VIG2, 6700, { f = HOUR })
	eq(plan(r), "Plain Aa", "the combined marks cannot raise the price")
	vig(w, r, VIG2, 6000)
	eq(names(r.W.DriverList.OpenFor(SPOT)), "Plain Aa," .. VIG2 .. ",Hour Hh," .. VIG, "the new quote takes effect immediately")
	eq(plan(r), "Plain Aa", "a discount above the current minimum still loses")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wherever Wuber picks one driver by itself
---------------------------------------------------------------------------

test("lowest fare: a watched place announces the cheaper driver", function()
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
	eq(got, "Plain Aa of 2", "the news")
	T.clean(w)
end)

test("lowest fare: flight and minimap cards pick the cheapest offer", function()
	local w, r = rider(11, { spot = "Undercity", screenW = 1365, screenH = 768 })
	local W = r.W
	local TO = "Tarren Mill"
	say(w, r, "Plain Aa", 5000, { dest = TO })
	say(w, r, "Plain Bb", 6000, { dest = TO })
	vig(w, r, VIG, 9000, { dest = TO })
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	eq(W.Mod("UI.Bird").Pick().name, "Plain Aa", "the card beside the flight map")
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
	eq(card.key, W.Key("Plain Aa"), "the card in the air")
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
	ok(text:find(W.PlaceLabel(TO) .. " " .. W.Money(5000), 1, true), "the minimap names the lowest fare: " .. text)
	-- A missed request matters only within a price tie.
	local down = W.LetDown
	W.LetDown = function(key) return key == W.Key(VIG) end
	eq(W.Mod("UI.Bird").Pick().name, "Plain Aa", "a VIG who let this player down is not picked")
	W.LetDown = function(key) return key == W.Key("Plain Aa") end
	eq(W.Mod("UI.Bird").Pick().name, "Plain Aa", "a missed request cannot raise the price")
	vig(w, r, VIG, 5000, { dest = TO })
	eq(W.Mod("UI.Bird").Pick().name, VIG, "the reachable driver wins the tie")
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

test("lowest fare: the world map pin selects availability then current price", function()
	local w, r = rider(12)
	local W = r.W
	local map = worldMap(r)
	local function pin() return (select(2, map())) end
	say(w, r, "Plain Aa", 5000)
	vig(w, r, VIG, 9000)
	eq(pin(), W.Key("Plain Aa"), "the pin opens the lowest fare")
	say(w, r, "Plain Aa", 9001)
	eq(pin(), W.Key(VIG), "the pin follows a one copper difference")
	vig(w, r, VIG, 9000, { state = "busy" })
	eq(pin(), W.Key("Plain Aa"), "a busy VIG does not speak for the place")
	say(w, r, "Plain Aa", 5000, { state = "busy" })
	vig(w, r, VIG, 9000, { state = "paused" })
	eq(pin(), W.Key("Plain Aa"), "nor a paused one ahead of a busy driver")
	T.clean(w)
end)

test("lowest fare: a higher verified fare leaves the cheaper driver's map tag intact", function()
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
	ok(after[W.Key("Plain Aa")] and after[W.Key("Plain Aa")] ~= "-", "the place keeps the cheapest driver's tag")
	eq(after[W.Key("Plain Aa")], before[W.Key("Plain Aa")], "the displayed price stays the same")
	eq(after[W.Key(VIG)], nil, "the dearer driver has no separate pin")
	eq(after[W.Key("Plain Dd")], "-", "and the dearest place has none")
	T.clean(w)
end)
