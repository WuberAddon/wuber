-- 2.9.6: whom Wuber asks first. A driver who does not answer or refuses goes behind the others for a while; "best" goes by
-- the price; at one price every rider has their own steady order; an invite counts for the driver who was booked.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local V = dofile(T.dir .. "/lib/vig.lua")
local ME, SPOT = T.TESTCHAR, "Ratchet"

-- a driver's beacon; o.f: single fields by number
local function D(ver, o)
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = o.dest or SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(o.price or 5000), o.state or "open", tostring(o.team or 1), "4", o.ver or ver
	f[13], f[14], f[16] = tostring(o.queue or 0), "1", "1"
	if o.avg then f[21] = tostring(o.avg) end
	if o.count then f[22] = tostring(o.count) end
	for i, v in pairs(o.f or {}) do f[i] = tostring(v) end
	return "D~1~" .. table.concat(f, "~")
end
local function say(w, r, name, o)
	if not w:player(name) then V.online(w, name) end
	w:inject(name, D(r.W.VERSION, o or {}), "WHISPER", r)
end
local function rider(seed, name, opts)
	local w = T.newWorld({ seed = seed or 1 })
	opts = opts or {}
	opts.rewrite, opts.packed, opts.turn = R.onLists, true, true
	local r = R.rider(w, name or ME, opts)
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	return w, r
end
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
local function plan(r, cap)
	local out = {}
	for i, d in ipairs(r.W.Booking.Plan(SPOT, cap or 100000).drivers) do out[i] = d.name end
	return table.concat(out, ",")
end
local function rideTo(w) local e = T.msgs(w, "R", ME) return T.fields(e[#e])[3], e[#e].target end
local function answer(w, r, kind, ...) -- from the driver asked last
	local id, name = rideTo(w)
	w:inject(name, r.W.Encode(kind, id, ...), "WHISPER", r)
	return name, id
end
local QUIET = { "Quiet Aa", "Quiet Bb", "Quiet Cc" }

---------------------------------------------------------------------------
-- No answer, refusals
---------------------------------------------------------------------------

test("fair order: three who never answer: the others open at that price are asked too, a dearer one is not", function()
	local w, r = rider(1)
	local function all()
		for _, n in ipairs(QUIET) do say(w, r, n, { price = 5000 }) end
		say(w, r, "Open Dd", { price = 6000 })
		say(w, r, "Dear Ee", { price = 9000 })
	end
	all()
	ok(r.W.Booking.Start(SPOT, 7000), "setup: started")
	for _ = 1, 7 do w:advance(9) all() end
	eq(#asked(w):gsub("[^,]", "") + 1, 4, "asked: " .. asked(w))
	eq(select(2, rideTo(w)), "Open Dd", "the fourth is the one still open under the limit")
	answer(w, r, "A", "6000", "Open Dd", "Open Dd")
	w:advance(1)
	eq(r.W.ride and r.W.ride.state, "accepted", "and the ride goes on with them")
	eq(r.W.ride.price, 6000, "at their price")
	T.clean(w)
end)

test("fair order: at most three more are asked", function()
	local w, r = rider(2)
	local function all() for i = 1, 9 do say(w, r, "Quiet " .. string.char(64 + i) .. "x", { price = 5000 }) end end
	all()
	ok(r.W.Booking.Start(SPOT, 100000), "setup: started")
	for _ = 1, 16 do w:advance(9) all() end
	eq(select(2, asked(w):gsub(",", "")) + 1, 6, "three and three more: " .. asked(w))
	eq(r.W.Booking.State().status, "nobody", "then it ends")
	T.clean(w)
end)

test("fair order: with nobody else open the booking ends when it did before, with no more requests", function()
	local w, r = rider(3)
	local function all() for _, n in ipairs(QUIET) do say(w, r, n, { price = 5000 }) end say(w, r, "Dear Ee", { price = 9000 }) end
	all()
	ok(r.W.Booking.Start(SPOT, 7000), "setup: started")
	for _ = 1, 6 do w:advance(9.5) all() end
	eq(r.W.Booking.State().active, true, "57 s: the third is still being asked")
	w:advance(4)
	eq(r.W.Booking.State().status, "nobody", "61 s: over")
	eq(#T.msgs(w, "R", ME), 6, "three requests, each repeated once")
	T.clean(w)
end)

test("fair order: who did not answer goes behind the others for 15 minutes, stays listed and can be picked", function()
	local w, r = rider(4)
	local function all() say(w, r, QUIET[1], { price = 5000 }) say(w, r, "Open Dd", { price = 9000 }) end
	all()
	eq(plan(r), "Quiet Aa,Open Dd", "setup: the cheaper one first")
	r.W.RequestRide(r.W.Key(QUIET[1]))
	for _ = 1, 5 do w:advance(9) all() end
	eq(r.W.ride.state, "timeout", "setup: no answer")
	eq(plan(r), "Open Dd,Quiet Aa", "behind, not gone")
	eq(r.W.UI.Drivers()[1].name, "Open Dd", "in the list too")
	eq(#r.W.UI.Drivers(), 2, "both are listed")
	eq(r.W.DriverList.Sorted("ready")[1].name, "Open Dd", "in Ready now too")
	for _ = 1, 12 do w:advance(60) all() end
	eq(plan(r), "Open Dd,Quiet Aa", "12 minutes later still, whatever their beacon says")
	ok(r.W.RequestRide(r.W.Key(QUIET[1])), "picked by hand they are asked")
	r.W.CancelRide()
	for _ = 1, 4 do w:advance(60) all() end
	eq(plan(r), "Quiet Aa,Open Dd", "after 15 minutes as before")
	T.clean(w)
end)

test("fair order: one refusal lasts until they say open again a minute later; the second time it is 15 minutes", function()
	for _, why in ipairs({ "busy", "full", "closed", "price", "hold", "blocked" }) do
		local w, r = rider(5)
		local function all() say(w, r, "Full Aa", { price = 5000 }) say(w, r, "Open Dd", { price = 9000 }) end
		all()
		r.W.RequestRide(r.W.Key("Full Aa"))
		w:advance(1)
		answer(w, r, "N", why)
		w:advance(1)
		all()
		eq(plan(r), "Open Dd,Full Aa", why .. ": behind at once, also with a beacon that says open right after")
		w:advance(50)
		eq(plan(r), "Open Dd,Full Aa", why .. ": until they are heard again")
		w:advance(12)
		all()
		eq(plan(r), "Full Aa,Open Dd", why .. ": open again a minute later: as before")
		r.W.RequestRide(r.W.Key("Full Aa"))
		w:advance(1)
		answer(w, r, "N", why)
		for _ = 1, 10 do w:advance(60) all() end
		eq(plan(r), "Open Dd,Full Aa", why .. ": the second time it stays")
		T.clean(w)
	end
end)

test("fair order: a busy driver many riders ask at once is no worse off for any of them once open again", function()
	local w = T.newWorld({ seed = 6 })
	local riders = {}
	for i = 1, 6 do riders[i] = R.rider(w, "Rider " .. string.char(64 + i) .. "x", { rewrite = R.onLists, packed = true, turn = true }) end
	T.settle(w)
	for _, r in ipairs(riders) do
		say(w, r, "Full Aa", { price = 5000 })
		say(w, r, "Open Dd", { price = 9000 })
		r.W.RequestRide(r.W.Key("Full Aa"))
	end
	w:advance(1)
	for _, r in ipairs(riders) do w:inject("Full Aa", r.W.Encode("N", r.W.ride.id, "busy"), "WHISPER", r) end
	w:advance(65)
	for i, r in ipairs(riders) do
		eq(r.W.ride.state, "declined", "setup: rider " .. i)
		say(w, r, "Full Aa", { price = 5000 })
		say(w, r, "Open Dd", { price = 9000 })
		eq(plan(r), "Full Aa,Open Dd", "rider " .. i .. ": first again")
	end
	T.clean(w)
end)

test("fair order: a late answer is slow, not silent", function()
	local w, r = rider(7)
	local function all() say(w, r, QUIET[1], { price = 5000 }) say(w, r, "Open Dd", { price = 9000 }) end
	all()
	r.W.RequestRide(r.W.Key(QUIET[1]))
	w:advance(1)
	local id = rideTo(w)
	for _ = 1, 5 do w:advance(9) all() end
	eq(plan(r), "Open Dd,Quiet Aa", "setup: no answer in time")
	w:inject(QUIET[1], r.W.Encode("A", id, "5000", QUIET[1], QUIET[1]), "WHISPER", r)
	w:advance(61)
	all()
	eq(plan(r), "Quiet Aa,Open Dd", "as after a refusal: back with the next open beacon")
	T.clean(w)
end)

test("fair order: the rider's own trouble is nobody's fault", function()
	-- nothing at all heard since the request: the rider's own connection
	local w, r = rider(8)
	for _, n in ipairs(QUIET) do say(w, r, n, { price = 5000 }) end
	say(w, r, "Open Dd", { price = 5500 })
	local before = plan(r)
	ok(r.W.Booking.Start(SPOT, 100000), "setup: started")
	w:advance(62)
	eq(r.W.Booking.State().status, "nobody", "over after the three, as before: nobody more is asked into the void")
	eq(select(2, asked(w):gsub(",", "")) + 1, 3, "asked: " .. asked(w))
	eq(plan(r), before, "and nobody goes behind")
	T.clean(w)
	-- the request never left (the game's throttle, an account that cannot send)
	w, r = rider(9)
	local function all() say(w, r, QUIET[1], { price = 5000 }) say(w, r, "Open Dd", { price = 9000 }) end
	all()
	local CI = r.env.C_ChatInfo
	local real = CI.SendAddonMessage
	CI.SendAddonMessage = function(p, text, chan, to) if chan == "WHISPER" then return 3 end return real(p, text, chan, to) end
	r.W.RequestRide(r.W.Key(QUIET[1]))
	for _ = 1, 5 do w:advance(9) all() end
	CI.SendAddonMessage = real
	eq(r.W.ride.state, "timeout", "setup: no answer")
	eq(plan(r), "Quiet Aa,Open Dd", "a request that never left does not count")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Accepted, and then no invite
---------------------------------------------------------------------------

local function waiting(seed, minutes, o)
	o = o or {}
	local w, r = rider(seed)
	local function all() say(w, r, "Slow Aa", { price = 5000, state = o.state }) say(w, r, "Open Dd", { price = 9000 }) end
	say(w, r, "Slow Aa", { price = 5000 })
	say(w, r, "Open Dd", { price = 9000 })
	r.W.RequestRide(r.W.Key("Slow Aa"))
	w:advance(1)
	answer(w, r, "A", "5000", "Slow Aa", "Slow Aa")
	w:advance(1)
	if o.place then answer(w, r, "P", tostring(o.place), "60") end
	for i = 1, minutes do
		if o.fight then r.env.InCombatLockdown = function() return i <= o.fight end r.env.UnitAffectingCombat = function() return i <= o.fight end end
		w:advance(59)
		answer(w, r, "P", tostring(o.place or 1), "60")
		all()
		w:advance(1)
	end
	eq(r.W.ride.state, "accepted", "setup: still waiting after " .. minutes .. " minutes")
	return w, r, all
end

test("fair order: accepted and no invite for 3 minutes, then the rider gives up: behind the others", function()
	local w, r, all = waiting(10, 4)
	eq(r.W.CancelRide(), true, "cancelled")
	w:advance(61)
	all()
	eq(plan(r), "Open Dd,Slow Aa", "behind, whatever the next beacon says")
	T.clean(w)
end)

test("fair order: giving up after 2 minutes, or after a wait in a fight of the rider's own, is nobody's fault", function()
	local w, r = waiting(11, 2)
	eq(r.W.CancelRide(), true, "cancelled")
	eq(plan(r), "Slow Aa,Open Dd", "2 minutes: as before")
	T.clean(w)
	w, r = waiting(12, 4, { fight = 2 })
	eq(r.W.CancelRide(), true, "cancelled")
	eq(plan(r), "Slow Aa,Open Dd", "2 of the 4 minutes in a fight of their own: as before")
	T.clean(w)
end)

test("fair order: a place in line, or a driver who says busy: back with the next open beacon", function()
	for i, o in ipairs({ { place = 3 }, { state = "busy" } }) do
		local w, r = waiting(12 + i, 4, o)
		eq(r.W.CancelRide(), true, "cancelled")
		w:advance(61)
		say(w, r, "Slow Aa", { price = 5000 })
		say(w, r, "Open Dd", { price = 9000 })
		eq(plan(r), "Slow Aa,Open Dd", "case " .. i)
		T.clean(w)
	end
end)

test("fair order: a ride they invite for clears it", function()
	local w, r = rider(15)
	local function all() say(w, r, QUIET[1], { price = 5000 }) say(w, r, "Open Dd", { price = 9000 }) end
	all()
	r.W.RequestRide(r.W.Key(QUIET[1]))
	for _ = 1, 5 do w:advance(9) all() end
	eq(plan(r), "Open Dd,Quiet Aa", "setup: behind")
	r.W.RequestRide(r.W.Key(QUIET[1]))
	w:advance(1)
	answer(w, r, "A", "5000", QUIET[1], QUIET[1])
	r:fire("PARTY_INVITE_REQUEST", QUIET[1])
	eq(r.W.ride.state, "invited", "setup: invited")
	r.W.CancelRide()
	eq(plan(r), "Quiet Aa,Open Dd", "as before")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The order
---------------------------------------------------------------------------

test("fair order: best goes by the price; what a driver says in their own favour does not count, who waits does", function()
	local w, r = rider(16)
	say(w, r, "Dear Aa", { price = 90000, team = 3, avg = 10, count = 9000 })
	for i = 1, 4 do say(w, r, "Fair " .. string.char(64 + i) .. "x", { price = 4000 + i * 1000, team = 2, avg = 40 + 40 * i }) end
	local names = {}
	for i, d in ipairs(r.W.DriverList.OpenFor(SPOT)) do names[i] = d.name end
	eq(table.concat(names, ","), "Fair Ax,Fair Bx,Fair Cx,Fair Dx,Dear Aa", "the cheapest first")
	say(w, r, "Dear Aa", { price = 5100, team = 3, avg = 10, count = 9000 })
	eq(plan(r), "Fair Ax,Dear Aa,Fair Bx", "a silver dearer with every claim there is: still after the cheaper one")
	say(w, r, "Fair Ax", { price = 5000, f = { [28] = "2" } })
	eq(plan(r), "Dear Aa,Fair Bx,Fair Ax", "two riders ahead count like 30 % on the price")
	T.clean(w)
end)

test("fair order: at one price nothing a driver says of themselves decides, only the rider's own steady number", function()
	local firstBold, order = 0, {}
	for seed = 1, 8 do
		local w = T.newWorld({ seed = seed })
		local r = R.rider(w, "Rider " .. string.char(64 + seed) .. "x", { rewrite = R.onLists, packed = true, turn = true })
		T.settle(w)
		for _, n in ipairs({ "Bodil Karr", "Mirka Tann", "Sven Orm", "Tove Lind" }) do say(w, r, n, { price = 5000, queue = 0 }) end
		say(w, r, "Aaaa Aaaa", { price = 5000, team = 3, avg = 10, count = 9000 })
		local best = r.W.DriverList.OpenFor(SPOT)
		if best[1].name == "Aaaa Aaaa" then firstBold = firstBold + 1 end
		order[best[1].name] = true
		for i, list in ipairs({ r.W.DriversSorted(), r.W.DriverList.Sorted("ready"), r.W.UI.Drivers() }) do
			for n, d in ipairs(list) do eq(d.name, best[n].name, "rider " .. seed .. ", list " .. i .. ", place " .. n) end
		end
		say(w, r, "Aaaa Aaaa", { price = 5000 })
		eq(r.W.DriverList.OpenFor(SPOT)[1].name, best[1].name, "the claims gone: the same order")
		T.clean(w)
	end
	ok(firstBold < 6, "first for " .. firstBold .. " of 8 riders")
	local n = 0
	for _ in pairs(order) do n = n + 1 end
	ok(n >= 3, n .. " different drivers are first for somebody")
end)

test("fair order: known only from others' tables stays last, before the VIG rule and before who let us down in the lists", function()
	local w, r = rider(17)
	say(w, r, "Own Aa", { price = 9000 })
	say(w, r, "Told Bb", { price = 5000 })
	say(w, r, "Told Cc", { price = 5000 })
	V.mark(r.W, "Told Cc")
	r.W.drivers[r.W.Key("Told Bb")].told = true
	r.W.drivers[r.W.Key("Told Cc")].told = true
	for i, list in ipairs({ r.W.DriversSorted(), r.W.DriverList.Sorted("ready"), r.W.DriverList.Sorted("best"), r.W.UI.Drivers() }) do
		eq(list[1].name, "Own Aa", "list " .. i)
	end
	T.clean(w)
end)

test("fair order: the row's title is never the name of another driver on the list", function()
	local w, r = rider(18)
	say(w, r, "First Aa", { price = 6000 })
	say(w, r, "Other Bb", { price = 5000, f = { [6] = "First Aa" } })
	eq(r.W.drivers[r.W.Key("Other Bb")].service, "Other Bb", "their own name instead")
	say(w, r, "Other Bb", { price = 5000, f = { [6] = "Bone Taxi" } })
	eq(r.W.drivers[r.W.Key("Other Bb")].service, "Bone Taxi", "any other title stands")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Whose invite it is
---------------------------------------------------------------------------

local function accepted(seed, o)
	local w, r = rider(seed)
	say(w, r, "Booked Aa", o or { price = 6000 })
	say(w, r, "Warlock Bb", { price = 5000 })
	local d = r.W.drivers[r.W.Key("Booked Aa")]
	if o and o.summoner then d.summoner = o.summoner end -- (field 17 as W.SaidName passes it)
	r.W.RequestRide(r.W.Key("Booked Aa"))
	w:advance(1)
	answer(w, r, "A", "6000", "Booked Aa", "Booked Aa")
	eq(r.W.ride.state, "accepted", "setup: accepted")
	return w, r
end

test("fair order: another listed driver's invite is not the booked driver's", function()
	local w, r = accepted(19)
	r:fire("PARTY_INVITE_REQUEST", "Warlock Bb")
	eq(r.W.ride.state, "accepted", "the ride still waits for the booked driver")
	eq(r.W.ride.inviter, nil, "nobody invited for it")
	answer(w, r, "S", "invited")
	eq(r.W.ride.state, "invited", "setup: the booked driver says the invite is out")
	eq(r.W.Mod("UI.Rider.Ride").invitePending({ raw = r.W.ride }), false, "no Accept button for the box that is up")
	r:fire("PARTY_INVITE_REQUEST", "Booked Aa")
	eq(r.W.ride.inviter, r.W.Key("Booked Aa"), "the driver's own invite counts")
	eq(r.W.ride.otherInvite, nil, "and the other one is forgotten")
	T.clean(w)
end)

test("fair order: a runner's Warlock and a crew mate with a beacon of their own still invite for the ride", function()
	-- named in the runner's beacon
	local w, r = accepted(20, { price = 6000, summoner = "Warlock Bb" })
	r:fire("PARTY_INVITE_REQUEST", "Warlock Bb")
	eq(r.W.ride.state, "invited", "the runner's Warlock, named before")
	eq(r.W.ride.inviter, r.W.Key("Warlock Bb"), "is the inviter")
	T.clean(w)
	-- named only by the step that follows the invite: as the payee, or in the crew
	for i, names in ipairs({ { "Warlock Bb" }, { "", "Someone Cc", "Warlock Bb" } }) do
		w, r = accepted(20 + i)
		r:fire("PARTY_INVITE_REQUEST", "Warlock Bb")
		eq(r.W.ride.state, "accepted", "case " .. i .. ": not named yet")
		answer(w, r, "S", "invited", names[1], names[2], names[3])
		eq(r.W.ride.state, "invited", "case " .. i .. ": named: invited")
		eq(r.W.ride.inviter, r.W.Key("Warlock Bb"), "case " .. i .. ": by the crew mate")
		eq(r.W.Mod("UI.Rider.Ride").invitePending({ raw = r.W.ride }), r.W.Mod("UI.Rider.Ride").invitePending({ raw = {} }), "case " .. i .. ": the Accept button is there again")
		T.clean(w)
	end
	-- no beacon of their own: as before
	w, r = accepted(23)
	r:fire("PARTY_INVITE_REQUEST", "Clicker Dd")
	eq(r.W.ride.state, "invited", "a mate who is no driver")
	T.clean(w)
end)

test("fair order: a crew mate never named: the game's box is the way in, and the ride goes on in the group", function()
	local w, r = accepted(24)
	r:fire("PARTY_INVITE_REQUEST", "Warlock Bb")
	eq(r.W.ride.state, "accepted", "setup: not taken as the ride's")
	r.env.IsInGroup = function() return true end
	local real = r.W.InGroupWith
	r.W.InGroupWith = function(k) return k == r.W.Key("Booked Aa") or k == r.W.Key("Warlock Bb") or real(k) end
	r:fire("GROUP_ROSTER_UPDATE")
	w:advance(1)
	eq(r.W.ride.state, "ingroup", "joined by hand: the booked driver is in the group")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The words
---------------------------------------------------------------------------

test("fair order: 'from' and 'up to' name what the button would really ask", function()
	local w, r = rider(25, nil, { screenW = 1365, screenH = 768 })
	local function all()
		say(w, r, QUIET[1], { price = 5000 })
		for i = 1, 3 do say(w, r, "Open " .. string.char(64 + i) .. "x", { price = 6000 + i * 1000 }) end
	end
	all()
	r.W.RequestRide(r.W.Key(QUIET[1]))
	for _ = 1, 5 do w:advance(9) all() end
	local W = r.W
	local open = W.LowerFare
	local d, best = W.drivers, nil
	for _, o in pairs(d) do if open(o, best) then best = o end end
	eq(best.name, "Open Ax", "the fare to name is not that of the driver who did not answer")
	local shown = W.Booking.Plan(SPOT, 100000).drivers
	eq(shown[1].price, 7000, "the button asks this one first")
	eq(shown[3].price, 9000, "and up to this price")
	local where = W.Mod("UI.Rider.Home").pickWhereTiles
	ok(type(where) == "function", "setup: the tiles")
	for _, pk in ipairs((where(W.UI.Drivers()))) do
		if W.SamePlace(pk.place, SPOT) then eq(pk.minPrice, 7000, "the tile says from 70 silver") end
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Whose turn it is to answer a public ask
---------------------------------------------------------------------------

test("fair order: a name next door takes no more than its share of a driver's turns to answer", function()
	local w = T.newWorld({ seed = 26 })
	local d = T.driver(w, T.ANITA)
	T.goOnline(d, { price = 6000 })
	T.settle(w)
	local DR, W = d.W.Drive, d.W
	local place = DR.ServedPlaces()[1]
	local function turns(rival, ver)
		W.drivers = { [rival] = { key = rival, name = rival, state = "open", dest = place, ver = ver, price = 5000 } }
		local n = 0
		for i = 1, 200 do if DR.ReplyTurn("asker" .. i .. " somebody", place) then n = n + 1 end end
		return n
	end
	local me = W.myKey
	for at = 1, 3 do -- the last, second and third letter from the end
		local c = me:byte(-at)
		local near = me:sub(1, -at - 1) .. string.char(c - 1) .. (at > 1 and me:sub(-at + 1) or "")
		for _, ver in ipairs({ W.VERSION:match("^%d+%.%d+%.%d+"), "2.9.5" }) do
			local n = turns(near, ver)
			ok(n > 60, near .. " on " .. ver .. ": " .. n .. " of 200 turns are left")
		end
	end
	local n = turns("quite other", "2.9.5")
	ok(n > 60 and n < 140, "an older window with another name: " .. n .. " of 200")
	W.drivers = {}
end)

test("fair order: 2.9.5 and 2.9.6 windows together: exactly one answers", function()
	local w = T.newWorld({ seed = 27 })
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local DR = d.W.Drive
	local function old(ask, keys) -- 2.9.5's choice
		local best, low
		for _, k in ipairs(keys) do
			local h, s = 7, ask .. "|" .. k
			for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483647 end
			if not low or h < low or (h == low and k < best) then best, low = k, h end
		end
		return best
	end
	local older, newer, all = {}, {}, {}
	for i = 1, 20 do
		local k = ("%s%s driver"):format(string.char(96 + i), string.char(122 - i):rep(3))
		all[i] = k
		local to = i % 2 == 0 and older or newer
		to[#to + 1] = k
	end
	local two, none = 0, 0
	for a = 1, 500 do
		local ask = "asker" .. a .. " somebody"
		local n, pick = 0, old(ask, all)
		for _, k in ipairs(older) do if pick == k then n = n + 1 end end
		for _, k in ipairs(newer) do
			local others = {}
			for _, o in ipairs(newer) do if o ~= k then others[#others + 1] = o end end
			if DR.ReplyTurnAmong(ask, k, older, others) then n = n + 1 end
		end
		if n == 0 then none = none + 1 elseif n > 1 then two = two + 1 end
	end
	eq(none, 0, "asks nobody answers, of 500")
	eq(two, 0, "asks two answer, of 500")
end)
