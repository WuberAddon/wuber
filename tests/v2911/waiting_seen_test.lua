-- 2.9.11: waiting riders are judged by what the rider sees. A driver's row says how many riders wait (D field 13) and how many are
-- ahead (field 28). While a driver holds this player's ride, the player is one of them, so every release says busy, a rider in
-- the queue or a rider ahead in each of its D's then. A row that says less counts, for this player alone, with the riders they know
-- of (Net/Rides.lua W.SeenWaiting; Net/DriverList.lua: FreeOnly, "best", "offer", "ready").
--   nobody is told, nothing is sent, the words on the screens and the lists' cheapest-first order stay ("Open now" shows who is free)
--   in doubt the row counts as it is: every honest course below leaves everything as it was
-- WUBER_WAIT_SAY=1 prints what was heard. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2911 waiting"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, DEE = "Ana Smith", "Dee Ward"
local RIDERS = { "Bea Jones", "Cal Stone", "Dan Reed", "Eve Moss" }
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower()) end
local function until_(w, seconds, fn)
	for s = 1, seconds do
		w:advance(1)
		if fn() then return s end
	end
end

-- Ana drives at SPOT with two clickers; Dee drives there too, a little dearer, and nobody rides with her. o.row(b, a): what Ana's
-- D says instead of what she counts. o.auto: Ana invites by herself (else riders wait in her queue).
local function scene(o)
	o = o or {}
	local w = T.newWorld({ seed = o.seed or 1 })
	local a = T.driver(w, ANA, { spot = SPOT, shards = 20 })
	for _, n in ipairs({ "Click One", "Click Two" }) do
		w:addBot(n, { spot = SPOT })
		w:invite(a, n)
	end
	w:advance(1)
	local s = { w = w, a = a, r = {} }
	if o.dee ~= false then s.dee = T.driver(w, DEE, { spot = SPOT, shards = 20 }) end
	for i = 1, o.riders or 1 do s.r[i] = T.rider(w, RIDERS[i], { spot = FAR, money = 9000000 }) end
	w:advance(15)
	local DR = a.W.Drive
	for k, v in pairs({ autoInvite = o.auto ~= false, autoTrade = false, maxGroup = 10, takeNextRider = o.next ~= false }) do DR.SetOpt(k, v) end
	DR.SetPrice(20000)
	if o.row then
		local real = DR.NetBeacon
		DR.NetBeacon = function(...)
			local b = real(...)
			if b then o.row(b, a) end
			return b
		end
	end
	DR.SetOpen(true)
	if s.dee then
		s.dee.W.Drive.SetPrice(21000)
		s.dee.W.Drive.SetOpen(true)
	end
	ok(until_(w, 60, function()
		for _, r in ipairs(s.r) do if not r.W.drivers[key(ANA)] or s.dee and not r.W.drivers[key(DEE)] then return false end end
		return true
	end), "setup: listed")
	return s
end
-- the row that says nobody waits, whoever does
local function nobody(b) b.queue, b.ahead = 0, nil if b.state == "busy" then b.state = "open" end end

local function book(s, i)
	local ride = s.r[i].W.RequestRide(key(ANA))
	ok(ride, "setup: asked")
	ok(until_(s.w, 8, function() return ride.acceptedAt end), "setup: taken")
	return ride
end
local function joined(s, i)
	ok(until_(s.w, 40, function() return s.r[i].W.ride.state == "ingroup" end), "setup: in the group, not " .. tostring(s.r[i].W.ride.state))
end
-- the summon, the landing and the fare
local function served(s, i)
	local r, w = s.r[i], s.w
	w:summon(s.a, r.player.name)
	w:advance(2)
	eq(r.W.ride.state, "portal", "setup: the summon is up")
	r.W.AcceptSummon()
	w:advance(6)
	ok(r.W.ride.state == "arrived" or r.W.ride.state == "done", "setup: landed, not " .. tostring(r.W.ride.state)) -- (done: paid before)
end
-- the riders before rider i are summoned, pay and leave, until rider i is in the group (the group holds five)
local function served_before(s, i)
	local DR = s.a.W.Drive
	for _ = 1, #s.r do
		until_(s.w, 20, function() return s.r[i].W.ride.state == "ingroup" end)
		if s.r[i].W.ride.state == "ingroup" then return end
		for j = #s.r, 1, -1 do
			if j ~= i and s.r[j].W.ride and s.r[j].W.ride.state == "ingroup" then
				served(s, j)
				DR.Remove(DR.customers[key(RIDERS[j])], "paid")
				s.w:leave(RIDERS[j], "left")
				break
			end
		end
	end
	joined(s, i)
end
local function heard(s, i) return s.r[i or 1].W.drivers[key(ANA)] end
local function order(r, how)
	local out = {}
	for _, d in ipairs(r.W.DriverList.Sorted(how)) do if d.key == key(ANA) or d.key == key(DEE) then out[#out + 1] = d.name end end
	return table.concat(out, ",")
end
local function say(...) if os.getenv("WUBER_WAIT_SAY") then print("  ", ...) end end

---------------------------------------------------------------------------
-- A row that says less than the rider sees
---------------------------------------------------------------------------

test("2911 waiting: a row says nobody waits while the rider waits in the driver's group: to this rider the driver is not free now", function()
	local s = scene({ row = nobody })
	local r = s.r[1]
	eq(order(r, "best"), ANA .. "," .. DEE, "setup: the cheaper one first")
	eq(r.W.DriverList.FreeOnly(heard(s)), true, "setup: free by the row")
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	eq(heard(s).queue, 0, "setup: the row says nobody waits")
	eq(heard(s).state, "open", "setup: and open")
	served(s, 1)
	r.W.ClearRide()
	s.w:advance(5)
	local d = heard(s)
	say("row", d.state, d.queue, d.ahead)
	eq(r.W.DriverList.FreeOnly(d), false, "not one of the free drivers")
	eq(order(r, "best"), DEE .. "," .. ANA, "a free driver who asks a little more is before them")
	eq(order(r, "ready"), DEE .. "," .. ANA, "also among those ready now")
	eq(r.W.UI.Drivers()[1].name, ANA, "the list stays cheapest first")
	eq(#r.W.UI.Drivers(), 2, "and nobody is gone from it")
	T.clean(s.w)
end)

local function seen(r) return r.W.SeenWaiting(key(ANA)) end

test("2911 waiting: in line the driver told the rider their place, and the row says fewer wait: it counts with that place", function()
	for _, c in ipairs({ { 0, 3 }, { 1, 3 }, { 3, 0 } }) do -- (what the row says, how many count: 3 is what it is)
		local s = scene({ riders = 3, auto = false, next = false, row = function(b) b.queue, b.ahead, b.state = c[1], nil, "open" end })
		for i = 1, 3 do book(s, i) end
		s.w:advance(5)
		eq(s.r[3].W.ride.position, 3, "setup: third in line")
		for _ = 1, 150 do s.w:advance(1) end
		eq(heard(s, 3).queue, c[1], "setup: the row")
		eq(seen(s.r[3]), c[2], "seen by the third, with a row that says " .. c[1])
		eq(seen(s.r[1]), c[1] == 0 and 1 or 0, "seen by the first: only themselves")
		local W = s.r[3].W
		if c[2] > 0 then
			-- the price stays what counts most: 45 % dearer for three, as for a driver who says so
			local dee = W.drivers[key(DEE)]
			dee.orderPrice, dee.price = 28900, 28900
			local real = W.OrderPrice
			W.OrderPrice = function(d) return d.key == key(DEE) and dee.price or real(d) end
			eq(order(s.r[3], "best"), DEE .. "," .. ANA, "20 000 with three waiting is not before 28 900")
			dee.price = 29100
			eq(order(s.r[3], "best"), ANA .. "," .. DEE, "but before 29 100")
		end
		T.clean(s.w)
	end
end)

test("2911 waiting: it lasts an hour, or until a ride in which the row says it right; a rider who saw nothing is as before", function()
	local right = false
	local s = scene({ riders = 2, row = function(b) if not right then nobody(b) end end })
	local r = s.r[1]
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	served(s, 1)
	eq(seen(r), 1, "seen")
	eq(seen(s.r[2]), 0, "the other rider's list is as it was")
	eq(s.r[2].W.DriverList.FreeOnly(heard(s, 2)), true, "free by the row")
	eq(order(s.r[2], "best"), ANA .. "," .. DEE, "and before the dearer one")
	r.W.ClearRide()
	-- a second ride, and now the row counts them
	right = true
	s.a.W.Drive.Remove(s.a.W.Drive.customers[key(RIDERS[1])], "paid")
	s.w:leave(RIDERS[1], "left")
	s.w:move(RIDERS[1], FAR)
	r:fire("ZONE_CHANGED_NEW_AREA")
	s.w:advance(70)
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	eq(seen(r), 1, "until the summon it stands")
	served(s, 1)
	eq(seen(r), 0, "the row said it right all the way: over")
	T.clean(s.w)

	s = scene({ row = nobody })
	book(s, 1)
	joined(s, 1)
	s.w:advance(150)
	served(s, 1)
	r = s.r[1]
	local at = r.env.GetTime()
	local real = r.env.GetTime
	for _, c in ipairs({ { 3590, 1 }, { 3620, 0 } }) do
		r.env.GetTime = function() return real() - real() + at + c[1] end
		eq(seen(r), c[2], c[1] .. " s later")
	end
	r.env.GetTime = real
	T.clean(s.w)
end)

test("2911 waiting: nothing is said or sent about it", function()
	local logs = {}
	for i, late in ipairs({ 60, 1e9 }) do
		local s = scene({ riders = 2, row = nobody })
		for _, r in ipairs(s.r) do r.W.Mod("Net.Rides").SEEN.LATE = late end
		book(s, 1)
		joined(s, 1)
		s.w:advance(150)
		served(s, 1)
		eq(seen(s.r[1]), i == 1 and 1 or 0, "setup: seen or not")
		s.w:advance(30)
		local out = {}
		for _, e in ipairs(s.w.addonLog) do out[#out + 1] = ("%.1f %s %s %s %s"):format(e.at, e.from, e.chatType, tostring(e.target), e.text) end
		logs[i] = table.concat(out, "\n")
		for _, r in ipairs(s.r) do
			for _, name in ipairs({ "rides", "notes", "seenDrivers", "hidden", "countsHeard" }) do
				ok(not tostring(r.W.db[name] and r.W.db[name][key(ANA)] and r.W.db[name][key(ANA)].n):find("%d"), "nothing is saved in " .. name)
			end
		end
		T.clean(s.w)
	end
	eq(logs[1] == logs[2], true, "every message is the same, to the letter, whether it was seen or not")
end)
