-- 3.0.4: one group, one turn. Of the Wuber windows in one group only one is open to riders, so a group is one driver on the
-- riders' lists. The rider's side holds the same: open drivers at one place whom this rider saw in one group, each saying "open"
-- there, take ONE turn among equal and close fares (W.DriverList "offer", whom a booking asks first), not one each. Nobody is
-- hidden, no list changes, and the cheapest outright is first as ever.
--   the share   one driver beside a group of four at a close fare: 1 turn in 5 before, 1 in 2 after a ride with the group
--   seen        only in the rider's own group, only on the drivers' own "open" there; kept for a week
--   kept        drivers on their own keep their place: what rows say of their seats puts nobody together, the lists are as before
-- What a rider gets is looked at from outside: W.DriverList.OpenFor and the booking (W.Booking).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "one group"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ME, SPOT = T.TESTCHAR, "Ratchet"
local G = 10000 -- one gold in copper
local RIDERS = 200

-- a driver's beacon, heard by whisper; o: price, seats, state, dest
local function hear(w, r, name, o, via)
	if not w:player(name) then w:addBot(name, { class = "WARLOCK" }) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = o.dest or SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(o.price), o.state or "open", "3", tostring(o.seats or 2), r.W.VERSION
	f[13], f[14], f[16] = "0", "1", "1"
	if o.tag then f[32] = o.tag end
	w:inject(name, "D~1~" .. table.concat(f, "~"), via or "WHISPER", r)
end

local function world()
	local w = T.newWorld()
	local r = T.rider(w, ME, { money = 5000000 })
	T.settle(w)
	r.W.Mod("Net.DriverList").groupReset()
	return w, r
end

-- the same client as another rider: the steady number is made from the rider's name
local function as(r, i) r.W.myKey = i and r.W.Key("Rider Number" .. i) or r.W.Key(ME) end

local function offered(r)
	local out = {}
	for i, d in ipairs(r.W.DriverList.OpenFor(SPOT)) do out[i] = d.name end
	return out
end

-- of RIDERS riders: how many are offered `name` first, and how many would have their booking ask `name` first
local function firsts(r, name)
	local n, booked = 0, 0
	for i = 1, RIDERS do
		as(r, i)
		if offered(r)[1] == name then n = n + 1 end
		local plan = r.W.Booking.Plan(SPOT).drivers
		if plan[1] and plan[1].name == name then booked = booked + 1 end
	end
	as(r)
	return n, booked
end

local function with(r, on, fn)
	local GROUP = r.W.DriverList.GROUP
	local was = GROUP.ON
	GROUP.ON = on
	local a, b = fn()
	GROUP.ON = was
	return a, b
end

-- the rider in a group with these players (the first leads), for long enough that their words count
local function grouped(w, r, names)
	local all = {}
	for i, n in ipairs(names) do
		if not w:player(n) then w:addBot(n, { class = "WARLOCK" }) end
		all[i] = n
	end
	all[#all + 1] = ME
	w:group(all)
	w:advance(r.W.DriverList.GROUP.MATE_FOR + 1)
	for _, n in ipairs(names) do ok(r.W.GroupKeys()[r.W.Key(n)], "setup: in a group with " .. n) end
end

-- out of the group, and a new session
local function alone(w, r)
	local p = w:player(ME)
	local g = p.group
	for i, n in ipairs(g.members) do
		if n == p.name then table.remove(g.members, i) break end
	end
	p.group = nil
	w:rosterChanged(g)
	r:fire("GROUP_ROSTER_UPDATE")
	w:advance(2)
	ok(not r.W.InGroup(), "setup: out of the group")
	r.W.Mod("Net.DriverList").groupReset()
end

local FOUR = { "Crew Ax", "Crew Bx", "Crew Cx", "Crew Dx" }

-- a ride with a group in which four drivers say they are open, all the time
local function rideWithFour(w, r, price)
	grouped(w, r, FOUR)
	for _, seats in ipairs({ 33, 32 }) do
		for _, n in ipairs(FOUR) do hear(w, r, n, { price = price, seats = seats }) end
		w:advance(5)
	end
	alone(w, r)
	for _, n in ipairs(FOUR) do hear(w, r, n, { price = price, seats = 34 }) end
end

---------------------------------------------------------------------------
-- The share
---------------------------------------------------------------------------

test("one group: beside a group of four at a close fare, a driver on their own has every second rider, not every fifth", function()
	local w, r = world()
	hear(w, r, "Solo Ex", { price = 2 * G })
	-- before any ride with them: four rows, four turns, whatever the rows say of their seats
	for _, seats in ipairs({ 33, 32, 31 }) do
		for _, n in ipairs(FOUR) do hear(w, r, n, { price = 2.2 * G, seats = seats }) end
		w:advance(5)
	end
	eq(#offered(r), 5, "all five are offered")
	local before = firsts(r, "Solo Ex")
	ok(before >= RIDERS * 0.12 and before <= RIDERS * 0.28, "every row its own turn: about a fifth, got " .. before .. " of " .. RIDERS)
	-- after one ride in their group
	rideWithFour(w, r, 2.2 * G)
	hear(w, r, "Solo Ex", { price = 2 * G })
	w:advance(1)
	eq(#offered(r), 5, "all five are still offered")
	ok(r.W.DriverList.OneGroup("Crew Ax", "Crew Dx"), "the four take one turn")
	ok(not r.W.DriverList.OneGroup("Crew Ax", "Solo Ex"), "the driver on their own takes their own")
	local now, booked = firsts(r, "Solo Ex")
	ok(now >= RIDERS * 0.40 and now <= RIDERS * 0.60, "one turn for the group: about half, got " .. now .. " of " .. RIDERS)
	eq(booked, now, "and the booking asks the same one first")
	eq(with(r, false, function() return firsts(r, "Solo Ex") end), before, "switched off: as before")
	T.clean(w)
end)

test("one group: the group stays whole and together in the offer; two drivers on their own and the group have a third each", function()
	local w, r = world()
	rideWithFour(w, r, 2.2 * G)
	hear(w, r, "Solo Ex", { price = 2 * G })
	hear(w, r, "Solo Fx", { price = 2.5 * G })
	w:advance(1)
	local one, other, group, lead = 0, 0, 0, {}
	for i = 1, RIDERS do
		as(r, i)
		local list = offered(r)
		eq(#list, 6, "six offered, rider " .. i)
		local at = {}
		for k, n in ipairs(list) do at[n] = k end
		local first, last = math.min(at["Crew Ax"], at["Crew Bx"], at["Crew Cx"], at["Crew Dx"]), math.max(at["Crew Ax"], at["Crew Bx"], at["Crew Cx"], at["Crew Dx"])
		eq(last - first, 3, "the four stand together, rider " .. i)
		lead[list[first]] = (lead[list[first]] or 0) + 1
		if list[1] == "Solo Ex" then one = one + 1 elseif list[1] == "Solo Fx" then other = other + 1 else group = group + 1 end
	end
	as(r)
	for _, n in ipairs(FOUR) do ok((lead[n] or 0) >= RIDERS * 0.12, n .. " stands first of the four for some riders, got " .. (lead[n] or 0)) end
	for what, n in pairs({ ["the first driver"] = one, ["the second driver"] = other, ["the group"] = group }) do
		ok(n >= RIDERS * 0.23 and n <= RIDERS * 0.44, what .. " is first for about a third, got " .. n .. " of " .. RIDERS)
	end
	T.clean(w)
end)

test("one group: the cheapest outright is first as ever, a group or a driver on their own", function()
	local w, r = world()
	rideWithFour(w, r, 1.5 * G)
	hear(w, r, "Solo Ex", { price = 3 * G }) -- (3g is not close to 1g50s)
	w:advance(1)
	for _, on in ipairs({ true, false }) do
		eq(with(r, on, function() return firsts(r, "Solo Ex") end), 0, "the group asks far less: first for every rider")
		eq(with(r, on, function() return offered(r)[5] end), "Solo Ex", "the dearer driver after all four")
	end
	T.clean(w)
	w, r = world()
	rideWithFour(w, r, 2.2 * G)
	hear(w, r, "Solo Ex", { price = 1 * G }) -- (2g20s is not close to 1g)
	w:advance(1)
	ok(r.W.DriverList.OneGroup("Crew Ax", "Crew Bx"), "setup: one turn")
	for _, on in ipairs({ true, false }) do
		eq(with(r, on, function() return firsts(r, "Solo Ex") end), RIDERS, "the driver on their own asks far less: first for every rider")
	end
	T.clean(w)
end)

test("one group: who joins another driver's group is not first of the two for every rider, whatever their name", function()
	local w, r = world()
	local three = { "Zed Host", "Aaa Guest", "Solo Ex" }
	for _, n in ipairs(three) do hear(w, r, n, { price = 2 * G }) end
	w:advance(1)
	local before = firsts(r, "Zed Host")
	grouped(w, r, { "Zed Host", "Aaa Guest" })
	for _, n in ipairs({ "Zed Host", "Aaa Guest" }) do hear(w, r, n, { price = 2 * G }) end
	alone(w, r)
	for _, n in ipairs(three) do hear(w, r, n, { price = 2 * G }) end
	w:advance(1)
	ok(r.W.DriverList.OneGroup("Zed Host", "Aaa Guest"), "setup: one turn")
	local host, guest = firsts(r, "Zed Host"), firsts(r, "Aaa Guest")
	ok(host >= RIDERS * 0.15 and host <= RIDERS * 0.35, "the host has about a quarter, got " .. host .. " (before " .. before .. ")")
	ok(guest >= RIDERS * 0.15 and guest <= RIDERS * 0.35, "and the guest as many, got " .. guest)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Seen: only in the rider's own group
---------------------------------------------------------------------------

test("one group: two drivers in the rider's own group who both say open there take one turn, for a week", function()
	local w, r = world()
	local DL = r.W.DriverList
	hear(w, r, "Solo Ex", { price = 2 * G })
	grouped(w, r, { "Lead Ax", "Mate Bx", "Mate Cx" })
	for _, n in ipairs({ "Lead Ax", "Mate Bx" }) do hear(w, r, n, { price = 2 * G }) end
	hear(w, r, "Mate Cx", { price = 2 * G, state = "paused" }) -- (as a second window of a group says)
	ok(DL.OneGroup("Lead Ax", "Mate Bx"), "both said open in my group: one turn")
	ok(not DL.OneGroup("Lead Ax", "Mate Cx"), "who says paused there is no second driver of it")
	ok(not DL.OneGroup("Lead Ax", "Solo Ex"), "nor is a driver outside my group")
	local n = 0
	for _ in pairs(r.W.db.oneGroup) do n = n + 1 end
	eq(n, 1, "one pair kept")
	alone(w, r)
	for _, name in ipairs({ "Lead Ax", "Mate Bx", "Mate Cx", "Solo Ex" }) do hear(w, r, name, { price = 2 * G }) end
	w:advance(1)
	ok(DL.OneGroup("Lead Ax", "Mate Bx"), "kept for the next ride")
	local solo = firsts(r, "Solo Ex")
	ok(solo >= RIDERS * 0.23 and solo <= RIDERS * 0.44, "three turns for four rows: about a third, got " .. solo .. " of " .. RIDERS)
	-- it counts only while both are open at the one place
	hear(w, r, "Mate Bx", { price = 2 * G, state = "busy" })
	ok(not DL.OneGroup("Lead Ax", "Mate Bx"), "one is busy: no turn to share")
	hear(w, r, "Mate Bx", { price = 2 * G, dest = "Orgrimmar" })
	ok(not DL.OneGroup("Lead Ax", "Mate Bx"), "one drives elsewhere: a turn of their own")
	hear(w, r, "Mate Bx", { price = 2 * G })
	ok(DL.OneGroup("Lead Ax", "Mate Bx"), "back at the place: one turn")
	-- ... and for a week
	local e = r.W.db.oneGroup[next(r.W.db.oneGroup)]
	e.at = e.at - DL.GROUP.SEEN_KEEP - 1
	ok(not DL.OneGroup("Lead Ax", "Mate Bx"), "not for longer than a week")
	eq(next(r.W.db.oneGroup), nil, "and then it is forgotten")
	T.clean(w)
end)

test("one group: who rides along, joined a moment ago, stands elsewhere or is on another server's list is no second driver", function()
	local w, r = world()
	local DL = r.W.DriverList
	grouped(w, r, { "Lead Ax", "Guest Bx", "Guest Cx" })
	hear(w, r, "Lead Ax", { price = 2 * G })
	-- a driver of another place rides along
	hear(w, r, "Guest Bx", { price = 2 * G, dest = "Orgrimmar" })
	-- a driver who was open here until a moment ago joins as a clicker: that word was on its way
	w:addBot("Guest Dx", { class = "WARLOCK" })
	w:join(w:player("Lead Ax"), w:player("Guest Dx"))
	w:advance(1)
	ok(r.W.GroupKeys()[r.W.Key("Guest Dx")], "setup: joined")
	hear(w, r, "Guest Dx", { price = 2 * G })
	w:advance(10)
	hear(w, r, "Guest Dx", { price = 2 * G, state = "paused" })
	-- one whose own window is paused or busy in the group
	hear(w, r, "Guest Cx", { price = 2 * G, state = "paused" })
	hear(w, r, "Guest Cx", { price = 2 * G, state = "busy" })
	hear(w, r, "Lead Ax", { price = 2 * G })
	-- a driver who is in no group of mine
	hear(w, r, "Solo Ex", { price = 2 * G })
	for _, n in ipairs({ "Guest Bx", "Guest Cx", "Guest Dx", "Solo Ex" }) do ok(not DL.OneGroup("Lead Ax", n), n .. " takes their own turn") end
	eq(r.W.db.oneGroup, nil, "nothing kept")
	-- a pair kept on another server is not this server's
	r.W.db.oneGroup = { [r.W.Key("Guest Cx") .. "|" .. r.W.Key("Lead Ax")] = { at = r.env.time(), server = "another" } }
	alone(w, r)
	for _, n in ipairs({ "Lead Ax", "Guest Cx" }) do hear(w, r, n, { price = 2 * G }) end
	ok(not DL.OneGroup("Lead Ax", "Guest Cx"), "another server's pair")
	r.W.db.oneGroup[next(r.W.db.oneGroup)].server = r.W.ServerId()
	ok(DL.OneGroup("Lead Ax", "Guest Cx"), "this server's pair")
	T.clean(w)
end)

test("one group: a driver of the same name on another server is not the one in my group", function()
	local w, r = world()
	local DL, id = r.W.DriverList, r.W.ServerId
	r.W.ServerId = function() return 4242 end
	grouped(w, r, { "Lead Ax", "Click Bx" })
	hear(w, r, "Lead Ax", { price = 2 * G, tag = "N4242" })
	hear(w, r, "Click Bx", { price = 2 * G, tag = "N777" }, "CHANNEL")
	ok(not DL.OneGroup("Lead Ax", "Click Bx"), "theirs says another server")
	eq(r.W.db.oneGroup, nil, "nothing kept")
	hear(w, r, "Click Bx", { price = 2 * G, tag = "N4242" }, "CHANNEL")
	ok(DL.OneGroup("Lead Ax", "Click Bx"), "control: from my own server they count")
	r.W.ServerId = id
	T.clean(w)
end)

test("one group: the group is not read again at every driver heard, and a change of it is seen at once", function()
	local w, r = world()
	local M = r.W.Mod("Net.DriverList")
	grouped(w, r, { "Lead Ax", "Mate Bx" })
	hear(w, r, "Solo Ex", { price = 2 * G })
	w:advance(6)
	local n, keys, d = 0, r.W.GroupKeys, r.W.drivers[r.W.Key("Solo Ex")]
	r.W.GroupKeys = function() n = n + 1 return keys() end
	for _ = 1, 50 do M.groupHeard(d) end
	eq(n, 1, "fifty drivers heard in one moment: read once")
	r:fire("GROUP_ROSTER_UPDATE")
	n = 0
	M.groupHeard(d)
	eq(n, 1, "my group changed: read again")
	r.W.GroupKeys = keys
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Kept: drivers on their own
---------------------------------------------------------------------------

local function orders(r)
	local out = {}
	for i = 1, 40 do
		as(r, i)
		local best = {}
		for k, d in ipairs(r.W.DriverList.Sorted("best")) do best[k] = d.name end
		out[i] = table.concat(offered(r), ",") .. "|" .. table.concat(best, ",")
	end
	as(r)
	return table.concat(out, ";")
end

test("one group: what rows say of their seats puts nobody together, in parties or raids", function()
	local w, r = world()
	local list = { "Party Ax", "Party Bx", "Raid Cx", "Raid Dx", "Raid Ex" }
	-- every group fills and empties at the same seconds, again and again
	for _, seats in ipairs({ 2, 1, 2, 1, 0, 1, 2, 4, 3, 4 }) do
		for i, n in ipairs(list) do hear(w, r, n, { price = 2 * G, seats = seats + (i > 2 and 28 or 0), state = seats == 0 and i <= 2 and "busy" or "open" }) end
		w:advance(5)
	end
	for i, a in ipairs(list) do
		for j = i + 1, #list do ok(not r.W.DriverList.OneGroup(a, list[j]), a .. " and " .. list[j] .. " each take their own turn") end
	end
	eq(r.W.db.oneGroup, nil, "nothing kept")
	eq(orders(r), with(r, false, function() return orders(r) end), "every order is as with the rule off")
	T.clean(w)
end)

test("one group: the lists a rider reads are as before", function()
	local w, r = world()
	rideWithFour(w, r, 2 * G)
	hear(w, r, "Solo Ex", { price = 2 * G })
	w:advance(1)
	ok(r.W.DriverList.OneGroup("Crew Ax", "Crew Bx"), "setup: one turn")
	local function price()
		local l = {}
		for k, d in ipairs(r.W.DriverList.Sorted("price")) do l[k] = d.name end
		return table.concat(l, ",")
	end
	for i = 1, 20 do
		as(r, i)
		eq(price(), with(r, false, price), "cheapest first, rider " .. i)
		eq(#r.W.DriversSorted(), 5, "five drivers listed, rider " .. i)
	end
	as(r)
	T.clean(w)
end)
