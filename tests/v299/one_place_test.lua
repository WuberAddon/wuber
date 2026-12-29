-- 2.9.9: a driver stays at one place (Net/Beacons.lua noteStand, standHeard). One who goes back and forth among places far apart,
-- again and again within half an hour, is shown as paused, so not offered, until they have stayed at one place for a quarter of an hour.
--   the rule     what counts and what does not; nobody with eight moves or fewer in half an hour, in whatever order
--   what it does not offered, not to be asked, last in every list; my ride, a raincheck I hold and my favourites as they say; others are told the driver's own word
--   real drivers with their own windows: riding through zones, a border, summoned from place to place, a place by mistake, crews
--   an evening   200 drivers who move as drivers do, none of them paused by it (WUBER_PLACE_SEEDS=n for more evenings,
--                WUBER_PLACE_SAY=1 prints how near the busiest came)
-- The land is the game's own (tests/lib/real_land.lua). Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 one place"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local V = dofile(T.dir .. "/lib/hear.lua")
local L = dofile(T.dir .. "/lib/real_land.lua")
local ME, ANA, BEA, CAL = T.TESTCHAR, "Ana Smith", "Bea Jones", "Cal Brown"
-- nine places, each far from every other one
local FAR = { "Everlook", "Booty Bay", "Ratchet", "Ironforge", "Feathermoon Stronghold", "Light's Hope Chapel", "Thunder Bluff",
	"Stormwind", "Auberdine" }
local A, B, C, D = FAR[1], FAR[2], FAR[3], FAR[4]

local function rider(seed, o)
	local w = T.newWorld({ seed = seed or 1 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = not (o and o.rounds == false) })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	L.use(r)
	return w, r
end
-- The game hands this client a D of that name. o: price, state, chat ("CHANNEL"), n (its number), map, x, y, f (other fields)
local function say(w, r, name, dest, o)
	o = o or {}
	if not w:player(name) then V.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = dest, tostring(o.map or ""), tostring(o.x or ""), tostring(o.y or "")
	f[5], f[7], f[8], f[9], f[11] = tostring(o.price or 20000), o.state or "open", "1", "4", r.W.VERSION
	f[13], f[14], f[16], f[26] = "0", "1", "1", tostring(o.n or "")
	for i, v in pairs(o.f or {}) do f[i] = v end
	w:inject(name, "D~1~" .. table.concat(f, "~"), o.chat or "WHISPER", r)
end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end
local function paused(r, name) local d = row(r, name) return d ~= nil and d.saidState ~= nil end
local function stand(r, name) return r.W.Mod("Net.Base").fb.stands[(name:lower():gsub("[%s%-]+", "-"))] end
-- the places one after the other, "every" s apart; the number of the first one shown as paused
local function go(w, r, name, places, every, o)
	local first
	for i, p in ipairs(places) do
		if i > 1 then w:advance(every) end
		say(w, r, name, p, o)
		if paused(r, name) and not first then first = i end
	end
	return first
end
local function rounds(n, ...)
	local set, out = { ... }, {}
	for i = 1, n do out[i] = set[(i - 1) % #set + 1] end
	return out
end
-- a driver at four places in turn, until they are shown as paused at the last of them
local function roam(w, r, name, o)
	local first = go(w, r, name, rounds(11, A, B, C, D), 120, o)
	eq(first, 11, name .. " is shown as paused at the tenth move")
end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end
local function has(list, name) for i, d in ipairs(list) do if d.name == name then return i end end end

---------------------------------------------------------------------------
-- The rule
---------------------------------------------------------------------------

test("299 one place: back and forth among four or five places is shown as paused after nine to eleven moves; among three never", function()
	local w, r = rider(1)
	for i = 1, #FAR do for j = i + 1, #FAR do
		local a, b = r.W.ExactPlace(FAR[i]), r.W.ExactPlace(FAR[j])
		local ca, ax, ay = r.W.PlaceWorld(a)
		local cb, bx, by = r.W.PlaceWorld(b)
		ok(ca ~= cb or math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) >= 3500, "setup: " .. FAR[i] .. " and " .. FAR[j] .. " are far apart")
	end end
	for i, c in ipairs({ { 12, 11, A, B, C, D }, { 14, 10, A, B, C, D, FAR[5] }, { 14, 11, A, B, C, B, D, A, D, C }, { 60, nil, A, B, C },
		{ 60, nil, A, B, C, A, C, B }, { 60, nil, A, B, C, B } }) do
		eq(go(w, r, "Place Changer" .. string.char(96 + i), rounds(c[1], unpack(c, 3, 10)), 120), c[2], "case " .. i)
	end
	T.clean(w)
end)

test("299 one place: no name, version, summoner or road matters, only the sender the game names", function()
	local w, r = rider(2)
	for i, o in ipairs({ { f = { [11] = "" } }, { f = { [11] = "9.9.9" } }, { f = { [17] = "Some Body" } }, { chat = "CHANNEL" }, { price = 500 * 100 },
		{ map = 1446, x = 500, y = 300 } }) do
		roam(w, r, "Anyone Here" .. string.char(96 + i), o)
	end
	T.clean(w)
end)

test("299 one place: eight moves in half an hour are never enough, in whatever order among however many places; nine can be", function()
	local w, r = rider(3)
	local Mod, fb = r.W.Mod("Net.Beacons"), r.W.Mod("Net.Base").fb
	local cases, seq = 0, { 1 }
	local function roams(list)
		local rec
		for k in pairs(fb.stands) do fb.stands[k] = nil end
		for i, p in ipairs(list) do rec = Mod.noteStand("one", FAR[p], 1000 + i) end
		return rec.roams == true
	end
	-- (every order: a place not seen yet is the next one of the list)
	local function each(len, most, fn)
		if #seq == len then return fn(seq) end
		for p = 1, math.min(most + 1, #FAR) do
			if p ~= seq[#seq] then
				seq[#seq + 1] = p
				each(len, math.max(most, p), fn)
				seq[#seq] = nil
			end
		end
	end
	each(9, 1, function(s)
		cases = cases + 1
		if roams(s) then error("eight moves were enough: " .. table.concat(s, " ")) end
	end)
	ok(cases >= 4000, "orders tried: " .. cases)
	ok(roams({ 1, 2, 3, 4, 5, 1, 2, 3, 4, 5 }), "nine can be")
	T.clean(w)
end)

test("299 one place: the same going to and fro over a longer time is nothing", function()
	local w, r = rider(4)
	eq(go(w, r, "Slow Mover", rounds(30, A, B, C, D), 240), nil, "a move every four minutes, two hours long")
	T.clean(w)
end)

test("299 one place: moving on, trips from a base, two places in turn", function()
	local w, r = rider(5)
	eq(go(w, r, "Moves On", FAR, 60), nil, "nine places, one after the other, a minute each")
	eq(#stand(r, "Moves On"), 8, "control: they were moves")
	local trips = {}
	for i = 1, 24 do trips[i] = i % 2 == 1 and A or FAR[2 + (i / 2) % 7] end
	eq(go(w, r, "Has Base", trips, 60), nil, "out from one place and back to it, all the time")
	eq(go(w, r, "Two Places", rounds(30, A, B), 60), nil, "two places in turn, all the time")
	eq(go(w, r, "Try Return", { A, B, C, D, A }, 60), nil, "tried some and went back to the first")
	eq(go(w, r, "Wrong Pick", { A, B, A, A, C, A }, 20), nil, "picked a wrong one twice, and back")
	T.clean(w)
end)

test("299 one place: ten places one after the other, none twice, though some lie near earlier ones", function()
	local w, r = rider(20)
	local tour = { "Crossroads", "Tarren Mill", "Light's Hope Chapel", "Wailing Caverns", "Scarlet Monastery", "Splintertree Post", "Onyxia's Lair",
		"Revantusk Village", "Brackenwall Village", "Zul'Farrak" }
	eq(go(w, r, "Moves On", tour, 170), nil, "three minutes at each")
	ok(#stand(r, "Moves On") >= 9, "control: enough moves for it: " .. #stand(r, "Moves On"))
	-- any ten or more of the known places, none of them twice, as fast as you like
	local Mod, fb = r.W.Mod("Net.Beacons"), r.W.Mod("Net.Base").fb
	local state = 77
	local function rnd(n) state = (state * 16807) % 2147483647 return 1 + state % n end
	local most = 0
	for tour_n = 1, 3000 do
		for k in pairs(fb.stands) do fb.stands[k] = nil end
		local pool, rec = {}, nil
		for i, p in ipairs(r.W.PLACES) do pool[i] = p.name end
		for i = 1, 24 do
			rec = Mod.noteStand("one", table.remove(pool, rnd(#pool)), 1000 + i * 60) or rec
			if rec and rec.roams then error("tour " .. tour_n .. ": moving on was going back, at place " .. i) end
		end
		most = math.max(most, #rec)
	end
	ok(most >= 20, "control: moves of a tour: " .. most)
	T.clean(w)
end)

test("299 one place: a base at a border, now under the one name and now under the other, is one base", function()
	local w, r = rider(23)
	local trips = {}
	for i = 1, 40 do trips[i] = i % 4 == 1 and "Gadgetzan" or i % 4 == 3 and "Tanaris" or ({ "Everlook", "Booty Bay", "Ironforge" })[(i / 2) % 3 + 1] end
	eq(go(w, r, "Has Base", trips, 60), nil, "out and back, a minute each")
	ok(#stand(r, "Has Base") >= 20, "control: they were moves: " .. #stand(r, "Has Base"))
	T.clean(w)
end)

test("299 one place: the same place by its older or shorter name is the same", function()
	local w, r = rider(21)
	eq(go(w, r, "Place Changer", { "Feathermoon", "Booty Bay", "Light's Hope", "Everlook", "Feathermoon Stronghold", "booty bay", "Light's Hope Chapel",
		"Everlook", "Feathermoon", "Booty Bay", "Light's Hope" }, 120), 11, "as with one name each")
	T.clean(w)
end)

test("299 one place: neighbours, a border, an entrance, names of one spot and unknown places are no move", function()
	local w, r = rider(6)
	for i, c in ipairs({ { "Gadgetzan", "Tanaris" }, { "Orgrimmar", "Durotar", "The Barrens" }, { "Stormwind", "Goldshire", "Westfall" },
		{ "Ironforge", "Dun Morogh", "Loch Modan" }, { "Undercity", "Tirisfal Glades", "Silverpine Forest" }, { "Darnassus", "Teldrassil" },
		{ "Blackrock Mountain", "Burning Steppes", "Searing Gorge" }, { "Light's Hope Chapel", "Eastern Plaguelands", "Stratholme" },
		{ "Light's Hope", "Light's Hope Chapel" }, { "Feathermoon", "Feathermoon Stronghold", "Feralas" }, { "Everlook", "Winterspring" },
		{ "Mount Hyjal", "Summit of Eternity", "Tainted Foothills" }, { "Ratchet", "The Barrens", "Crossroads" }, { "Booty Bay", "Stranglethorn Vale" },
		{ "Nowhere At All", "Somewhere Else", "Another Name" }, { "Крепость", "奥格瑞玛", "Unterstadt" } }) do
		local name = "Border Stander" .. string.char(96 + i)
		eq(go(w, r, name, rounds(20, unpack(c)), 30), nil, c[1])
		eq(stand(r, name) and #stand(r, name) or 0, 0, c[1] .. ": moves")
	end
	T.clean(w)
end)

test("299 one place: closed or busy elsewhere, repeats, late words and signing off are no place", function()
	local w, r = rider(7)
	for i, state in ipairs({ "busy", "paused" }) do
		local name = "Not Open" .. string.char(96 + i)
		for k, p in ipairs(rounds(24, A, B, C, D)) do w:advance(60) say(w, r, name, p, { state = k % 4 == 1 and "open" or state }) end
		eq(paused(r, name), false, state .. " elsewhere")
		eq(#stand(r, name), 0, state .. ": moves")
	end
	-- each word three times, over the channel and by whisper, and the one before it once more after it (its number is older)
	local n = 0
	for _, p in ipairs({ A, B, C, D, FAR[5], FAR[6] }) do
		local before = n
		n = n + 1
		w:advance(60)
		for _, chat in ipairs({ "CHANNEL", "WHISPER", "WHISPER" }) do say(w, r, "Said Often", p, { n = n, chat = chat }) end
		if before > 0 then say(w, r, "Said Often", FAR[before], { n = before }) end
	end
	eq(#stand(r, "Said Often"), 5, "five moves, each once")
	eq(paused(r, "Said Often"), false, "said often and late")
	-- signing off changes nothing either way: it neither makes nor hides a move
	for i, p in ipairs(rounds(11, A, B, C, D)) do
		if i > 1 then w:advance(60) w:inject("Signs Off", "X~1", "WHISPER", r) w:advance(60) end
		say(w, r, "Signs Off", p)
	end
	eq(paused(r, "Signs Off"), true, "in and out at each place")
	T.clean(w)
end)

test("299 one place: only the driver's own word counts: no table, no passed-on name, no other sender, nothing that crosses worlds", function()
	local w, r = rider(8)
	local RL = r.W.Mod("Net.RingList")
	say(w, r, "Stays Put", A)
	say(w, r, "Tia Teller", C, { price = 90000 })
	for i, p in ipairs(rounds(24, A, B, C, D)) do
		w:advance(60)
		for _, from in ipairs({ "Tia Teller", "Tom Teller" }) do
			say(w, r, from, C, { price = 90000 })
			w:inject(from, r.W.Encode("Z", unpack((RL.buildZ("f", { { name = "Stays Put", state = "o", price = 20000, age = 0, mark = 1 },
				{ name = "Only Told", state = "o", price = 20000, age = 0, mark = 1 } }, nil, p)))), "WHISPER", r)
		end
		if i % 3 == 0 then say(w, r, "Stays Put", A) end
	end
	eq(#stand(r, "Stays Put"), 0, "moves others told of")
	eq(paused(r, "Stays Put"), false, "what others said of them")
	eq(stand(r, "Only Told"), nil, "a driver known from tables alone")
	-- another sender whose name reads the same here
	eq(r.W.Key("Same Name-Elsewhere"), r.W.Key("Same Name"), "setup: one name here")
	for _, p in ipairs(rounds(14, A, B, C, D)) do w:advance(60) say(w, r, "Same Name-Elsewhere", p) say(w, r, "Same Name", A) end
	eq(#stand(r, "Same Name"), 0, "moves of the other one")
	eq(row(r, "Same Name").state, "open", "stands as they say")
	-- over the community's channel somebody of another world may have this name
	local real = r.W.IsCommunityChannel
	r.W.IsCommunityChannel = function() return true end
	go(w, r, "Two Worlds", rounds(14, A, B, C, D), 60, { chat = "CHANNEL" })
	r.W.IsCommunityChannel = real
	say(w, r, "Two Worlds", A)
	eq(paused(r, "Two Worlds"), false, "heard over the community's channel")
	eq(#stand(r, "Two Worlds"), 0, "and no move of it")
	T.clean(w)
end)

test("299 one place: staying at one place lifts it, at the next word a quarter of an hour after the last move", function()
	local w, r = rider(9)
	roam(w, r, "Settles Down")
	local at
	for s = 120, 1200, 120 do
		w:advance(120)
		say(w, r, "Settles Down", C)
		if not paused(r, "Settles Down") and not at then at = s end
	end
	eq(at, 960, "seconds after the last move (a word every 120 s)")
	eq(row(r, "Settles Down").state, "open", "open again")
	eq(go(w, r, "Settles Down", rounds(8, A, B, C, D), 120), nil, "and it starts from nothing")
	T.clean(w)
end)

test("299 one place: not heard for a while and then at another place is not staying; half an hour without a move is the end of it", function()
	local w, r = rider(16)
	roam(w, r, "Goes Quiet")
	w:advance(1000)
	say(w, r, "Goes Quiet", A)
	eq(paused(r, "Goes Quiet"), true, "17 minutes later at another place")
	w:advance(1000)
	say(w, r, "Goes Quiet", A)
	eq(paused(r, "Goes Quiet"), false, "17 minutes later at the same place")
	roam(w, r, "Gone Long")
	w:advance(1900)
	say(w, r, "Gone Long", A)
	eq(paused(r, "Gone Long"), false, "back after half an hour, at another place")
	T.clean(w)
end)

test("299 one place: what is kept is short: 24 moves of a driver, 300 drivers, the latest", function()
	local w, r = rider(10)
	local Mod, fb = r.W.Mod("Net.Beacons"), r.W.Mod("Net.Base").fb
	for i = 1, 400 do
		Mod.noteStand("many " .. i, A, 1000 + i)
		for k = 1, i == 400 and 60 or 0 do Mod.noteStand("many 400", FAR[k % 9 + 1], 1400 + k) end
	end
	eq(T.count(fb.stands), 300, "drivers")
	ok(fb.stands["many 400"] and fb.stands["many 101"] and not fb.stands["many 100"], "the latest are kept")
	eq(#fb.stands["many 400"], 24, "moves")
	Mod.noteStand("much later", A, 9000)
	eq(T.count(fb.stands), 1, "half an hour without a word: forgotten")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What it does
---------------------------------------------------------------------------

test("299 one place: not offered, not to be asked, last in every list, though the cheapest", function()
	local w, r = rider(11)
	local W, NAME = r.W, "Place Changer"
	roam(w, r, NAME, { price = 10000 })
	say(w, r, "Stays Here", C, { price = 30000 })
	say(w, r, "Stays Too", A, { price = 40000 })
	eq(row(r, NAME).dest, C, "setup: at the same place")
	eq(row(r, NAME).state, "paused", "the state")
	eq(row(r, NAME).saidState, "open", "as said")
	eq(names(W.DriverList.OpenFor(C, 100000)), "Stays Here", "offered")
	eq(names(W.DriverList.OpenFor(C, 100000, true)), "Stays Here", "offered, busy ones too")
	eq(names(W.Booking.Plan(C, 100000).drivers), "Stays Here", "whom the button asks")
	for _, order in ipairs({ "price", "ready", "best", "offer" }) do
		local list = W.DriverList.Sorted(order)
		if order == "price" then ok(has(list, NAME), "still in the list")
		else eq(list[#list].name, NAME, order .. ": last of " .. names(list)) end
	end
	local all = W.UI.Drivers()
	eq(all[#all].name, NAME, "the driver list: last of " .. names(all))
	local ride, why = W.RequestRide(W.Key(NAME))
	eq(ride, nil, "no request")
	eq(why, "paused", "why")
	eq(#T.msgs(w, "R", ME), 0, "nothing was sent")
	T.clean(w)
end)

test("299 one place: nobody else there: nobody is offered, and once settled they are", function()
	local w, r = rider(12)
	roam(w, r, "Place Changer")
	eq(#r.W.DriverList.OpenFor(C, 100000), 0, "offered")
	for _ = 1, 8 do w:advance(120) say(w, r, "Place Changer", C) end
	eq(names(r.W.DriverList.OpenFor(C, 100000)), "Place Changer", "offered after a quarter of an hour")
	T.clean(w)
end)

test("299 one place: my ride's driver and a favourite stand as they say", function()
	local w, r = rider(13)
	local W = r.W
	say(w, r, "My Driver", A)
	ok(W.RequestRide(W.Key("My Driver")), "a request")
	eq(go(w, r, "My Driver", rounds(16, A, B, C, D), 5), nil, "while my request is open")
	eq(row(r, "My Driver").state, "open", "as they say")
	eq(type(W.ride), "table", "and the ride goes on")
	W.ToggleFav(W.Key("My Favourite"))
	ok(W.IsFav(W.Key("My Favourite")), "setup: a favourite")
	eq(go(w, r, "My Favourite", rounds(16, A, B, C, D), 60), nil, "a favourite")
	T.clean(w)
end)

test("299 one place: a driver whose raincheck I hold stands as they say, and it can be used", function()
	local w, r = rider(22)
	local W, NAME = r.W, "Place Changer"
	roam(w, r, NAME)
	W.db.rainchecks = { abcd1234 = { driverKey = W.Key(NAME), driver = NAME, addr = NAME, service = NAME, cover = 20000, state = "active", rideId = "old1",
		at = r.env.time() - 600, expires = r.env.time() + 86400 } }
	eq(paused(r, NAME), true, "setup: shown as paused")
	w:advance(5)
	say(w, r, NAME, C)
	eq(row(r, NAME).state, "open", "with their raincheck in my hand")
	W.db.rainchecks.abcd1234.state = "used"
	say(w, r, NAME, C)
	eq(row(r, NAME).state, "paused", "once it is used")
	-- an error in there, or no rainchecks at all
	local R, real = W.Raincheck, W.Raincheck.ForDriver
	R.ForDriver = function() error("no") end
	say(w, r, NAME, C)
	eq(row(r, NAME).state, "open", "an error: as they say")
	R.ForDriver = real
	W.Raincheck = nil
	say(w, r, NAME, C)
	W.Raincheck = R
	eq(row(r, NAME).state, "paused", "without that part of Wuber: as before")
	W.db.rainchecks.abcd1234.state = "active"
	say(w, r, NAME, C)
	local ride, why = W.RequestRide(W.Key(NAME))
	ok(ride, "asked: " .. tostring(why))
	eq(ride.voucher, "abcd1234", "with the raincheck")
	T.clean(w)
end)

test("299 one place: what a driver tells others of them is what they said themselves: open", function()
	local w = T.newWorld({ seed = 14 })
	local a = R.driver(w, ANA, { netOnly = true, rewrite = R.onLists, spot = "Ratchet" })
	T.settle(w)
	L.use(a)
	T.goOnline(a)
	local W, NAME, ASKER = a.W, "Place Changer", "Cal Brown"
	W.Mod("Net.Rings").K.MIN_VER = W.VERSION
	w:addBot(ASKER, { spot = "Ratchet" })
	roam(w, a, NAME, { chat = "CHANNEL" })
	eq(row(a, NAME).state, "paused", "shown to this driver")
	w:inject(ASKER, W.Encode("Q", "1", "", "", C, "l", ""), "WHISPER", a)
	w:advance(5)
	local said
	for _, kind in ipairs({ "M", "Z" }) do
		for _, e in ipairs(T.msgs(w, kind, ANA, "WHISPER")) do
			local m = W.Mod("Net.RingList")["parse" .. kind](select(3, W.Decode(e.text)))
			for _, x in ipairs(m and e.target == ASKER and m.rows or {}) do if x.name == NAME then said = x.state end end
		end
	end
	eq(said, "o", "to one who asks for the list")
	for _, m in ipairs(W.Mod("Net.Rings").members()) do if m.name == NAME then eq(m.state, "open", "as a member of the ring") end end
	T.clean(w)
end)

test("299 one place: a table with the driver's own row, or another's that says open, changes nothing and gets nobody asked", function()
	local w, r = rider(17)
	local RL, TT, NAME, TIA = r.W.Mod("Net.RingList"), r.W.Mod("Net.RingTurn").TT, "Place Changer", "Tia Teller"
	roam(w, r, NAME)
	for i, from in ipairs({ TIA, NAME }) do
		say(w, r, TIA, C, { price = 90000 })
		w:advance(10)
		TT.asked[r.W.Key(from)] = { at = r.env.GetTime() - 1 } -- (this driver was asked for the list a moment ago)
		local rows = TT.st.rows
		w:inject(from, r.W.Encode("Z", unpack((RL.buildZ("f", { { name = NAME, state = "o", price = 20000 + i - 1, age = 0, mark = 1 } }, nil, C)))), "WHISPER", r)
		eq(TT.st.rows, rows + 1, "setup: the table was read")
		local d = row(r, NAME)
		eq(d.state, "paused", "after the table of " .. from)
		eq(d.saidState, "open", "as said")
		eq(d.price, 20000 + i - 1, "the price: their own word")
		eq(TT.st.conflicts or 0, 0, "tables that seem to say otherwise")
	end
	T.clean(w)
end)

test("299 one place: a rider who asks for the list says of the driver what they said: open", function()
	local w, r = rider(19, { rounds = false }) -- (a rider who has one driver keep the list: these questions carry codes)
	local RL, NAME, TIA = r.W.Mod("Net.RingList"), "Place Changer", "Tia Teller"
	r.W.UI.Toggle(true)
	roam(w, r, NAME)
	say(w, r, TIA, C, { price = 90000 })
	local at = #T.msgs(w, "Q", ME, "WHISPER")
	local open, shut = RL.code(r.W.Key(NAME), "o", 20000, C), RL.code(r.W.Key(NAME), "p", 20000, C)
	local lists, said, wrong = 0, 0, 0
	for s = 1, 240 do
		w:advance(1)
		if s % 60 == 0 then say(w, r, NAME, C) say(w, r, TIA, C, { price = 90000 }) end
	end
	for i, e in ipairs(T.msgs(w, "Q", ME, "WHISPER")) do
		local f = select(3, r.W.Decode(e.text))
		if i > at and f and f[5] == "l" and (f[6] or "") ~= "" then
			lists = lists + 1
			for k = 1, #f[6] - 1, 2 do
				if f[6]:sub(k, k + 1) == open then said = said + 1 elseif f[6]:sub(k, k + 1) == shut then wrong = wrong + 1 end
			end
		end
	end
	ok(lists > 0 and said > 0, "list questions with it: " .. said .. " of " .. lists)
	eq(wrong, 0, "told as paused")
	T.clean(w)
end)

test("299 one place: a table that says the driver is gone makes it a told row with no trace of this", function()
	local w, r = rider(18)
	local RL, TT, NAME, TIA = r.W.Mod("Net.RingList"), r.W.Mod("Net.RingTurn").TT, "Place Changer", "Tia Teller"
	roam(w, r, NAME, { chat = "CHANNEL" })
	say(w, r, TIA, C, { price = 90000 })
	eq(paused(r, NAME), true, "setup")
	row(r, NAME).whisperAt = nil -- (heard over the channel alone)
	TT.asked[r.W.Key(TIA)] = { at = r.env.GetTime() }
	w:inject(TIA, r.W.Encode("Z", unpack((RL.buildZ("f", { { name = NAME, state = "g", price = 0, age = 0, mark = 1 } }, nil, C)))), "WHISPER", r)
	-- (2.9.23: the driver is asked first, and the row stays as heard for the 12 s an answer has)
	eq(row(r, NAME).told, nil, "not on that table's word alone")
	eq(paused(r, NAME), true, "as heard, so not offered either")
	w:advance(20)
	local d = row(r, NAME)
	eq(d.told, true, "no answer: a told row now")
	eq(d.state, "open", "as it was said")
	eq(d.saidState, nil, "nothing left of it")
	eq(#r.W.DriverList.OpenFor(C, 80000), 0, "and not offered")
	say(w, r, NAME, C)
	eq(row(r, NAME).state, "paused", "their own next word: as before")
	T.clean(w)
end)

test("299 one place: Wuber Eats is not in it", function()
	local E = dofile(T.dir .. "/eats/lib.lua")(T)
	local w = T.newWorld({ seed = 15 })
	local m = E.mage(w, ANA)
	local b = T.rider(w, BEA, { class = "WARRIOR" })
	T.settle(w)
	L.use(b)
	for _, spot in ipairs({ "Orgrimmar", "Ironforge", "Undercity", "Thunder Bluff", "Orgrimmar", "Undercity", "Ironforge", "Orgrimmar" }) do
		w:move(ANA, H.SPOTS[spot])
		w:advance(60)
	end
	eq(T.count(b.W.Mod("Net.Base").fb.stands), 0, "a Mage's places")
	ok(m.W, "setup")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Real drivers, with their own windows
---------------------------------------------------------------------------

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function at(mapID, x, y, zone, sub) return { mapID = mapID, x = x, y = y, zone = zone, sub = sub or "" } end
local function town(r, name)
	local p = r.W.ExactPlace(name)
	local z = r.env.C_Map.GetMapInfo(p.mapID)
	return at(p.mapID, p.x, p.y, p.zone or z and z.name or name, name)
end
-- a driver open for riders, and a rider who hears them
local function pair(seed, spot)
	local w = T.newWorld({ seed = seed })
	local a = T.driver(w, ANA, { spot = spot or "Orgrimmar", shards = 28 })
	local r = T.rider(w, ME, { spot = "Orgrimmar" })
	T.settle(w)
	L.use(r)
	a.W.Drive.SetPrice(20000)
	ok(a.W.Drive.SetOpen(true), "open")
	w:advance(3)
	ok(row(r, ANA), "setup: the rider hears the driver")
	return w, a, r
end
-- each second of the way: never shown as paused by it. Returns the moves and the places heard
local function watch(w, r, seconds, seen)
	for _ = 1, seconds do
		w:advance(1)
		ok(not paused(r, ANA), "shown as paused at " .. tostring(row(r, ANA) and row(r, ANA).dest))
		local d = row(r, ANA)
		if d and d.state == "open" and seen and seen[#seen] ~= d.dest then seen[#seen + 1] = d.dest end
	end
end

test("299 one place, real driver: riding through eight zones and back with Wuber open", function()
	local w, a, r = pair(21)
	local way = { at(1411, 0.5, 0.5, "Durotar"), at(1413, 0.5, 0.3, "The Barrens"), at(1440, 0.6, 0.6, "Ashenvale"), at(1448, 0.5, 0.5, "Felwood"),
		at(1452, 0.6, 0.4, "Winterspring", "Everlook"), at(1448, 0.5, 0.5, "Felwood"), at(1440, 0.6, 0.6, "Ashenvale"), at(1413, 0.5, 0.3, "The Barrens"),
		at(1411, 0.5, 0.5, "Durotar"), at(1454, 0.5, 0.5, "Orgrimmar") }
	local seen = {}
	for _ = 1, 3 do
		for _, p in ipairs(way) do w:move(ANA, p) watch(w, r, 75, seen) end
	end
	ok(#seen >= 10, "the place changed by itself: " .. table.concat(seen, " > "))
	ok(a.W.Drive, "setup")
	T.clean(w)
end)

test("299 one place, real driver: standing at a border, a step here and a step there", function()
	local w, _, r = pair(22, "Gadgetzan")
	local seen = {}
	for i = 1, 40 do
		w:move(ANA, i % 2 == 1 and at(1446, 0.40, 0.60, "Tanaris") or H.SPOTS.Gadgetzan)
		watch(w, r, 20, seen)
	end
	ok(#seen >= 6, "the place changed by itself: " .. #seen)
	eq(#stand(r, ANA), 0, "moves")
	T.clean(w)
end)

test("299 one place, real driver: summoned by the crew from place to place all evening", function()
	local w, _, r = pair(23)
	local seen = {}
	for _, name in ipairs({ "Everlook", "Booty Bay", "Gadgetzan", "Light's Hope Chapel", "Everlook", "Gadgetzan", "Booty Bay", "Light's Hope Chapel", "Gadgetzan",
		"Everlook" }) do
		w:move(ANA, town(r, name))
		watch(w, r, 300, seen)
	end
	ok(#seen >= 10, "heard at each place: " .. table.concat(seen, " > "))
	ok(#stand(r, ANA) >= 4, "control: they were moves: " .. #stand(r, ANA))
	T.clean(w)
end)

test("299 one place, real driver: a place typed by mistake and back", function()
	local w, a, r = pair(24)
	for _ = 1, 6 do
		for _, p in ipairs({ "Booty Bay", "Everlook", "Orgrimmar" }) do a.W.Drive.SetDest(p) watch(w, r, 20) end
	end
	eq(#stand(r, ANA), 0, "a place counts only where the driver stands")
	T.clean(w)
end)

local function crewSaved(me, all, captain)
	local crew = {}
	for _, n in ipairs(all) do if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end end
	return { Wuber = { chars = { [key(me)] = { wizard = true, captain = (me == captain) and "" or captain, runner = (me == captain), crew = crew } } } }
end
local function crewWorld(seed)
	local w = T.newWorld({ seed = seed })
	local all = { ANA, BEA, CAL }
	local c = {}
	for i, spot in ipairs({ "Orgrimmar", "Undercity", "Booty Bay" }) do
		c[i] = w:addClient(all[i], { spot = spot, class = "WARLOCK", shards = 28, saved = crewSaved(all[i], all, ANA) })
	end
	local r = T.rider(w, ME, { spot = "Orgrimmar" })
	w:group(all)
	w:advance(12)
	L.use(r)
	local DR = c[1].W.Drive
	ok(DR.SetOpen(true), "open")
	w:advance(5)
	eq(#DR.Stations(), 3, "setup: three stations")
	return w, c, r, DR
end

test("299 one place, real driver: a crew at three places whose Warlocks come and go and whose captain switches places off and on", function()
	local w, c, r, DR = crewWorld(25)
	local off, real = {}, c[1].env.UnitIsConnected
	c[1].env.UnitIsConnected = function(u)
		for n in pairs(off) do if u == DR.units[key(n)] then return false end end
		return real(u)
	end
	-- each turn: is the captain's place on, who is away. The list says the first place that is open
	local seen, most = {}, 0
	for i = 1, 4 do
		for _, step in ipairs({ { false }, { false, BEA }, { false }, { true }, { true, CAL }, { false, BEA }, { false, CAL }, { true } }) do
			DR.SetStation("Orgrimmar", step[1])
			off = step[2] and { [step[2]] = true } or {}
			watch(w, r, i == 1 and 150 or 100, seen)
			most = math.max(most, stand(r, ANA) and #stand(r, ANA) or 0)
		end
	end
	c[1].env.UnitIsConnected = real
	ok(#seen >= 16, "the list changed the place by itself: " .. table.concat(seen, " > "))
	ok(most >= 10, "control: more moves in half an hour than the rule needs: " .. most)
	T.clean(w)
end)

test("299 one place, real driver: raid mode, /reload, another captain", function()
	local w, a, r = pair(26)
	local DR = a.W.Drive
	local mode = DR.Mode
	DR.Mode = function() return "raid" end
	for _, name in ipairs({ "Everlook", "Booty Bay", "Gadgetzan", "Everlook", "Booty Bay", "Gadgetzan" }) do w:move(ANA, town(r, name)) watch(w, r, 30) end
	DR.Mode = mode
	w:move(ANA, H.SPOTS.Orgrimmar)
	watch(w, r, 60)
	eq(#stand(r, ANA) <= 4, true, "moves: " .. #stand(r, ANA))
	-- two captains of one crew, each open at a place of their own: two senders, two places
	for i, p in ipairs(rounds(24, A, B)) do w:advance(60) say(w, r, i % 2 == 1 and BEA or CAL, p) end
	eq(#stand(r, BEA) + #stand(r, CAL), 0, "two captains, a place each")
	-- the one who summons changes, the place does not
	for _, n in ipairs(rounds(24, BEA, CAL, "Dan Miller")) do w:advance(30) say(w, r, "One Captain", A, { f = { [17] = n } }) end
	eq(#stand(r, "One Captain"), 0, "another one summons")
	T.clean(w)
end)

test("299 one place: another type of server, relogs and a version change make no move", function()
	local w, r = rider(27)
	for i = 1, 24 do
		w:advance(60)
		if i % 3 == 0 then w:inject("Comes Back", "X~1", "CHANNEL") end
		say(w, r, "Comes Back", A, { chat = i % 2 == 0 and "CHANNEL" or "WHISPER", n = (i % 6) + 1, f = { [11] = i < 12 and "2.9.4" or "2.9.8", [29] = i % 5 == 0 and "n" or "" } })
	end
	eq(#stand(r, "Comes Back"), 0, "moves")
	eq(paused(r, "Comes Back"), false, "as they say")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- An evening of 200 drivers
---------------------------------------------------------------------------

local SAY = os.getenv("WUBER_PLACE_SAY") == "1"
local SEEDS = tonumber(os.getenv("WUBER_PLACE_SEEDS") or "") or 2
local HOURS = 4

-- how near these moves come: { returns left without the place that leaves the fewest, pairs of places among them }
local function nearness(moves)
	local been, named, backs, low, pairsLeft = { [moves[1].from] = true }, {}, {}, 99, 0
	for _, m in ipairs(moves) do
		named[m.left] = true
		if named[m.named] then backs[#backs + 1] = m end
		named[m.named], been[m.to] = true, true
	end
	for base in pairs(been) do
		local n, seen, p = 0, {}, 0
		for _, m in ipairs(backs) do
			if m.from ~= base and m.to ~= base then
				n = n + 1
				if not (seen[m.from] and seen[m.from][m.to]) then
					p = p + 1
					for _, e in ipairs({ { m.from, m.to }, { m.to, m.from } }) do seen[e[1]] = seen[e[1]] or {} seen[e[1]][e[2]] = true end
				end
			end
		end
		if n < low or n == low and p < pairsLeft then low, pairsLeft = n, p end
	end
	return low, pairsLeft
end

-- How drivers move: { share of them, fn(rnd, all) -> list of { seconds, place } }. Each list is one evening.
local function kinds(all, zones, near)
	local function any(rnd) return all[rnd(#all)] end
	local function steps(rnd, first, gapLo, gapHi, nextPlace)
		local out, t, p = { { 0, first } }, 0, first
		while t < HOURS * 3600 do
			t = t + rnd(gapLo, gapHi)
			p = nextPlace(p, #out)
			out[#out + 1] = { t, p }
		end
		return out
	end
	return {
		{ "stays", 0.42, function(rnd) return { { 0, any(rnd) } } end },
		{ "moves now and then", 0.12, function(rnd) return steps(rnd, any(rnd), 1200, 5400, function() return any(rnd) end) end },
		{ "summoned on every 5 to 15 min", 0.08, function(rnd)
			local four = { any(rnd), any(rnd), any(rnd), any(rnd) }
			return steps(rnd, four[1], 300, 900, function() return four[rnd(4)] end)
		end },
		{ "a base and trips every 2 to 6 min", 0.08, function(rnd)
			local home, away = any(rnd), { any(rnd), any(rnd), any(rnd) }
			return steps(rnd, home, 120, 360, function(p) return p == home and away[rnd(3)] or home end)
		end },
		{ "at a border", 0.08, function(rnd)
			local pr = near[rnd(#near)]
			return steps(rnd, pr[1], 20, 300, function(p) return p == pr[1] and pr[2] or pr[1] end)
		end },
		{ "rides through zones every 1 to 4 min", 0.08, function(rnd)
			local i, dir = rnd(#zones), 1
			return steps(rnd, zones[i], 60, 240, function()
				if i >= #zones then dir = -1 elseif i <= 1 then dir = 1 end
				i = i + dir
				return zones[i]
			end)
		end },
		-- (Drive/Net.lua: a crew at several places is on the list at the first one that is open)
		{ "a crew at 3 places, Warlocks away often", 0.08, function(rnd)
			local at, up, out = { any(rnd), any(rnd), any(rnd) }, { true, true, true }, {}
			for t = 0, HOURS * 3600, 60 do
				for i = 1, 3 do if up[i] then up[i] = rnd(10) > 1 else up[i] = rnd(3) == 1 end end -- (away every 10 minutes, for 3)
				local p = up[1] and at[1] or up[2] and at[2] or up[3] and at[3]
				if p and (not out[1] or out[#out][2] ~= p) then out[#out + 1] = { t, p } end
			end
			return out
		end },
		{ "a wrong place and back", 0.06, function(rnd)
			local home = any(rnd)
			return steps(rnd, home, 15, 1500, function(p) return p == home and any(rnd) or home end)
		end },
	}
end

test("299 one place, an evening: none of 200 drivers who move as drivers do is shown as paused by it", function()
	local w, r = rider(31)
	local Mod, fb = r.W.Mod("Net.Beacons"), r.W.Mod("Net.Base").fb
	local all, zones = {}, { "Durotar", "The Barrens", "Thousand Needles", "Tanaris", "Un'Goro Crater", "Silithus", "Un'Goro Crater", "Feralas", "Desolace",
		"Stonetalon Mountains", "Ashenvale", "Felwood", "Winterspring" }
	for _, p in ipairs(r.W.PLACES) do if p.kind == "city" or p.kind == "town" then all[#all + 1] = p.name end end
	local near = { { "Gadgetzan", "Tanaris" }, { "Orgrimmar", "Durotar" }, { "Undercity", "Tirisfal Glades" }, { "Light's Hope Chapel", "Eastern Plaguelands" },
		{ "Everlook", "Winterspring" }, { "Booty Bay", "Stranglethorn Vale" }, { "Ratchet", "The Barrens" }, { "Blackrock Mountain", "Burning Steppes" } }
	local worst = {}
	for seed = 1, SEEDS do
		local state = seed * 7919 + 13
		local function rnd(lo, hi) -- (its own numbers, the same on every machine)
			if not hi then lo, hi = 1, lo end
			state = (state * 16807) % 2147483647
			return lo + state % (hi - lo + 1)
		end
		for k in pairs(fb.stands) do fb.stands[k] = nil end
		local events, n = {}, 0
		for _, kind in ipairs(kinds(all, zones, near)) do
			for _ = 1, math.floor(200 * kind[2] + 0.5) do
				n = n + 1
				local who, start, plan = kind[1] .. "|" .. n, rnd(0, 1800), kind[3](rnd)
				for i, s in ipairs(plan) do
					-- told at the change, and again every two minutes until the next; one word in six is lost, one in ten comes late
					local till = plan[i + 1] and plan[i + 1][1] or HOURS * 3600
					for t = s[1], math.min(till, HOURS * 3600) - 1, 120 do
						if rnd(6) > 1 then events[#events + 1] = { start + t + (rnd(10) == 1 and rnd(1, 40) or 0), who, s[2], kind[1], #events } end
					end
				end
			end
		end
		eq(n, 200, "drivers")
		table.sort(events, function(x, y) if x[1] ~= y[1] then return x[1] < y[1] end return x[5] < y[5] end)
		for _, e in ipairs(events) do
			local rec = Mod.noteStand(e[2], e[3], 1000 + e[1]) -- (nil: open at a place that is not on Wuber's list so far)
			local b = worst[e[4]] or { 0, 0, {} }
			worst[e[4]] = b
			if rec and SAY and rec[1] then
				b[1] = math.max(b[1], #rec)
				local n, p = nearness(rec)
				b[2] = math.max(b[2], n)
				if n > 0 and p > 1 then b[3][seed .. e[2]] = math.max(b[3][seed .. e[2]] or 0, n) end
			end
			if rec and rec.roams then error(("evening %d: %s is shown as paused after %d s"):format(seed, e[2], e[1])) end
		end
	end
	if SAY then
		for k, b in pairs(worst) do
			local by = {}
			for _, n in pairs(b[3]) do by[n] = (by[n] or 0) + 1 end
			print(("  %-36s most moves in half an hour %2d, most returns off any one place %d; of 3 needed between more than one pair: 1 or 2 for %d and %d drivers"):format(k, b[1], b[2], by[1] or 0, by[2] or 0))
		end
	end
	T.clean(w)
end)
