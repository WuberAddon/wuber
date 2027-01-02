-- ChatGPT's 2.6.5 review, the booking items (1, 2, 3, 10, 11): each test is the player's case, run on 2.6.5 and on 2.6.4.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local Old = dofile(T.dir .. "/lib/old_ways.lua")
local turns = dofile(T.dir .. "/lib/turns.lua")(T)
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA = T.ANA, T.BEA
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function makeDriver(w, name, dest, price)
	local d = T.driver(w, name, { spot = dest, netOnly = true })
	T.goOnline(d, { price = price })
	return d
end

local function rTo(w, from, to)
	local n = 0
	for _, e in ipairs(T.msgs(w, "R", from)) do
		if e.target == to then n = n + 1 end
	end
	return n
end

-- Two drivers for Ratchet; the rider books Ratchet at up to 1g. While the first one says nothing, the second one's
-- listing changes (as the rider hears it): the booking must not ask the second one for a ride it no longer offers.
local function fallbackCase(change)
	local w = T.newWorld()
	local r = T.rider(w)
	makeDriver(w, ANA, "Ratchet", 5000)
	makeDriver(w, BEA, "Ratchet", 6000)
	T.settle(w)
	turns(r, ANA, BEA) -- (4.2.1: close fares, and whom this rider asks first among them is the rider's own order)
	local plan = r.W.Booking.Plan("Ratchet", 10000)
	eq(#plan.drivers, 2, "setup: both drivers are in the plan")
	ok(r.W.Booking.Start("Ratchet", 10000), "setup: the booking starts")
	w:advance(1)
	eq(r.W.Booking.State().asking.key, r.W.Key(ANA), "setup: the first driver is asked")
	change(r.W.drivers[r.W.Key(BEA)])
	w:advance(21) -- the first driver's 20 s run out
	return w, r
end

test("chatgpt 265 item 1: a fallback booking for Ratchet never asks a driver who moved to Undercity", function()
	local w, r = fallbackCase(function(d) d.dest, d.destWire = "Undercity", "Undercity" end)
	eq(rTo(w, T.TESTCHAR, BEA), 0, "no request went to the driver who now serves Undercity")
	ok(not (r.W.ride and r.W.RideActive() and r.W.ride.dest == "Undercity"), "the rider has no ride to Undercity: "
		.. tostring(r.W.ride and r.W.ride.dest))
	T.clean(w)
end)

test("chatgpt 265 item 1: a fallback booking capped at 1g never asks a driver whose price went up to 1g 50s", function()
	local w, r = fallbackCase(function(d) d.price = 15000 end)
	eq(rTo(w, T.TESTCHAR, BEA), 0, "no request went to the driver who now asks more than the rider's cap")
	ok(not (r.W.ride and r.W.RideActive() and (r.W.ride.price or 0) > 10000), "the rider holds no ride over the cap: "
		.. tostring(r.W.ride and r.W.ride.price))
	T.clean(w)
end)

test("2.6.5 sweep M7: a booking for Ratchet still asks the other driver who only turned busy with a rider of her own", function()
	local w = fallbackCase(function(d) d.state = "busy" end)
	eq(rTo(w, T.TESTCHAR, BEA), 1, "the busy driver is still the fallback: she takes new riders into her line")
	T.clean(w)
end)

test("2.6.5 sweep M7: a booking for Ratchet does not ask the other driver who paused in the meantime", function()
	local w = fallbackCase(function(d) d.state = "paused" end)
	eq(rTo(w, T.TESTCHAR, BEA), 0, "no request went to the paused driver")
	T.clean(w)
end)

-- Anita's group is full with one rider; Bob waits in her queue (tests/dec/dec_a_queue_wait_test.lua's set-up).
local function queued()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local testchar = T.rider(w, T.TESTCHAR)
	local bob = T.rider(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	Old.oneRide(d)
	w:advance(2)
	T.requestVia(testchar, "anita lift")
	w:advance(8)
	T.requestVia(bob, "anita lift")
	w:advance(6)
	eq(T.rideState(bob), "accepted", "setup: Bob's request was accepted (he waits in the queue)")
	local cb = d.W.Drive.customers[key(T.BOB)]
	eq(cb and cb.state, "queued", "setup: Anita's list has Bob queued")
	ok(bob.W.ride.position, "setup: Bob was told his place in line")
	return w, d, bob
end

test("chatgpt 265 item 2: a driver who closes for the evening does not keep a queued rider waiting", function()
	local w, d, bob = queued()
	d.W.Drive.SetOpen(false)
	for _ = 1, 60 do w:advance(5) end -- five minutes, the driver still logged in and closed
	ok(not bob.W.RideActive(), "five minutes after the driver closed Bob is no longer waiting in her line (state "
		.. tostring(T.rideState(bob)) .. ")")
	local cb = d.W.Drive.customers[key(T.BOB)]
	ok(not (cb and cb.state == "queued"), "the closed driver's list no longer holds Bob in the queue")
	T.clean(w)
end)

test("chatgpt 265 item 2: the queued rider hears closed at once, by the N a 2.6.4 rider already reads", function()
	local w, d, bob = queued()
	d.W.Drive.SetOpen(false)
	w:advance(3)
	eq(T.rideState(bob), "declined", "Bob's ride ends within seconds of the close")
	eq(bob.W.ride and bob.W.ride.reason, "closed", "the reason is the driver closed")
	local n = 0
	for _, e in ipairs(T.msgs(w, "N", T.ANITA)) do
		if e.target == T.BOB or key(tostring(e.target)) == key(T.BOB) then n = n + 1 end
	end
	eq(n, 1, "one N went to Bob (N rideId closed: the same message a 2.6.4 driver sends a rider who asks a closed driver)")
	T.clean(w)
end)

test("chatgpt 265 item 2: pausing is not closing, the queued rider keeps his place", function()
	local w, d, bob = queued()
	if type(d.W.Drive.SetPaused) == "function" then d.W.Drive.SetPaused(true) end
	w:advance(10)
	eq(T.rideState(bob), "accepted", "Bob still waits in line while the driver is paused")
	T.clean(w)
end)

test("chatgpt 265 item 2: a driver who closes keeps the rider she is already serving", function()
	local w, d = queued()
	local ct = d.W.Drive.customers[key(T.TESTCHAR)]
	ok(ct and ct.state ~= "queued", "setup: the first rider is past the queue: " .. tostring(ct and ct.state))
	d.W.Drive.SetOpen(false)
	w:advance(10)
	eq(d.W.Drive.customers[key(T.TESTCHAR)], ct, "the rider already invited stays on the closed driver's list")
	T.clean(w)
end)

test("chatgpt 265 item 3: a retry over a slow link, a cancel and a new booking with the same driver leave the new booking", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local bob = T.rider(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	w.latency = 9 -- every message takes 9 s: the rider's own Wuber sends its retry at 8 s, before any answer
	T.requestVia(bob, "anita lift")
	local idA = bob.W.ride and bob.W.ride.id
	ok(idA, "setup: ride A asked for")
	w:advance(8.5)
	ok(bob.W.ride.resent, "setup: the retry of ride A went out")
	ok(bob.W.CancelRide(), "Bob cancels ride A")
	w:advance(0.5)
	T.requestVia(bob, "anita lift")
	local idB = bob.W.ride and bob.W.ride.id
	ok(idB and idB ~= idA, "setup: ride B asked for")
	w:advance(30)
	w.latency = 0.1
	w:advance(20)
	eq(bob.W.ride and bob.W.ride.id, idB, "Bob's ride is still B")
	ok(bob.W.RideActive(), "ride B is still on: " .. tostring(T.rideState(bob)) .. " " .. tostring(bob.W.ride and bob.W.ride.reason))
	local cb = d.W.Drive.customers[key(T.BOB)]
	eq(cb and cb.wuberRide, idB, "the driver's card for Bob is ride B")
	T.clean(w)
end)

test("chatgpt 265 item 10: a friend's group invite does not move a queued rider to invited", function()
	local w, d, bob = queued()
	w:addBot("Cal Friend", { spot = "Orgrimmar" })
	bob.W.db.autoAccept = false
	bob:fire("PARTY_INVITE_REQUEST", "Cal Friend", false, false, false, true, false, "Player-1-x", false, false)
	w:advance(1)
	eq(T.rideState(bob), "accepted", "Bob still waits in line")
	ok(bob.W.ride.inviter ~= bob.W.Key("Cal Friend"), "the friend is not the ride's inviter")
	T.clean(w)
end)

test("chatgpt 265 item 10: an invite from the crew member the driver named still moves the rider to invited", function()
	local w, d, bob = queued()
	w:addBot("Cal Friend", { spot = "Orgrimmar" })
	bob.W.db.autoAccept = false
	bob.W.ride.crew = { bob.W.Key("Cal Friend") }
	bob:fire("PARTY_INVITE_REQUEST", "Cal Friend", false, false, false, true, false, "Player-1-x", false, false)
	w:advance(1)
	eq(T.rideState(bob), "invited", "the crew member's invite is the ride's")
	T.clean(w)
end)

-- (2.9.6) only an invite from the driver or from somebody the driver named is the ride's, also after the S invited
test("chatgpt 265 item 10: after the driver says the invite is out, a team member's invite still counts", function()
	local w, d, bob = queued()
	w:addBot("Cal Friend", { spot = "Orgrimmar" })
	w:addBot("Dee Other", { spot = "Orgrimmar" })
	bob.W.db.autoAccept = false
	bob.W.ride.stage = "invited"
	bob:fire("PARTY_INVITE_REQUEST", "Dee Other", false, false, false, true, false, "Player-1-x", false, false)
	w:advance(1)
	eq(T.rideState(bob), "accepted", "an invite from somebody the driver did not name is not the ride's")
	bob.W.ride.crew = { bob.W.Key("Cal Friend") }
	bob:fire("PARTY_INVITE_REQUEST", "Cal Friend", false, false, false, true, false, "Player-1-x", false, false)
	w:advance(1)
	eq(T.rideState(bob), "invited", "the named team member's is")
	T.clean(w)
end)

test("chatgpt 265 item 11: a failed auto-accept's late popup hides do not hide the next invite", function()
	local w, d, bob = queued()
	w:addBot("Cal Friend", { spot = "Orgrimmar" })
	bob.W.db.autoAccept = true
	bob.env.AcceptGroup = function() end -- the game takes the accept but no group comes of it (the invite had gone)
	bob.popups.PARTY_INVITE = { which = "PARTY_INVITE" }
	bob:fire("PARTY_INVITE_REQUEST", "Anita Lift", false, false, false, true, false, "Player-1-x", false, false)
	ok(bob.W.ride.autoAccepted, "setup: the driver's invite was accepted for Bob")
	w:advance(0.1)
	local fresh = { which = "PARTY_INVITE" }
	bob.popups.PARTY_INVITE = fresh
	bob:fire("PARTY_INVITE_REQUEST", "Cal Friend", false, false, false, true, false, "Player-1-x", false, false)
	w:advance(2)
	eq(bob.popups.PARTY_INVITE, fresh, "the friend's invite box is still up")
	ok(not fresh.inviteAccepted, "the friend's invite box is not marked accepted")
	T.clean(w)
end)
