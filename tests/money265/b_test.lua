-- Money tests, group B (2.6.5 review): a driver /reload and what the rider was promised.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, TESTCHAR = "Ana Smith", "Wuber TestCharacter"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- A solo driver in Undercity and a Wuber rider with money. The driver's price is set before it opens.
local function scene(price)
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10 })
	local r = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	local s = { w = w, a = a, r = r }
	s.DR = a.W.Drive
	s.DR.SetPrice(price)
	s.DR.SetOpen(true)
	w:advance(8)
	return s
end

local function book_ride(s)
	ok(s.r.W.RequestRide(key(ANA)), "requested")
	s.w:advance(9)
	local c = s.DR.customers[key(TESTCHAR)]
	ok(c and c.wuberRide, "the driver took the Wuber ride")
	return c
end

-- A paid ride that failed before arrival, a raincheck given and taken by the rider: ready to be used on the next
-- booking. The driver's side is the engine's own (the same facts as tests/drive/raincheck_test.lua); the rider's
-- note of the failed ride (what a failed paid ride leaves in her saved data) is set by hand, because a real trade
-- needs both in one place, which the engine counts as arrived.
local function active_raincheck(s, fare)
	local w, DR = s.w, s.DR
	local c = book_ride(s)
	local ride = c.wuberRide
	DR.Do("PAID", TESTCHAR, fare)
	w:advance(1)
	DR.Do("CAST", TESTCHAR)
	w:advance(1)
	DR.Do("END", TESTCHAR, 0)
	w:advance(1)
	DR.SetOpen(false)
	w:advance(2)
	s.r.W.db.rcFailed = { rideId = ride, driverKey = key(ANA), driver = ANA, addr = ANA, service = "", at = s.r.env.time() }
	local okG, id = DR.GiveRaincheck(ride)
	ok(okG, "raincheck given: " .. tostring(id))
	w:advance(2)
	ok(s.r.W.Raincheck.Accept(id), "the rider took it")
	w:advance(2)
	eq(s.r.W.Raincheck.ForDriver(key(ANA)), id, "the rider can use it")
	s.r.W.ride = nil
	w:leave(TESTCHAR) -- the rider left the group when the ride failed
	w:advance(1)
	DR.Remove(DR.customers[key(TESTCHAR)], "drop")
	w:advance(1)
	return id
end

-- The rider holds a raincheck (10000 cover), the ride now costs 13000, so 3000 is due. The driver's acceptance (A) is
-- held back on the way; the driver reloads while the rider waits in the queue behind another rider.
local function reloaded_queue(s)
	local w, DR = s.w, s.DR
	local id = active_raincheck(s, 10000)
	DR.SetPrice(13000)
	DR.SetOpen(true)
	w:advance(8)
	-- another rider is in the car and the driver takes one at a time: the Wuber rider waits in the queue
	w:addBot("Dan Miller", { spot = "Ratchet", acceptsInvites = true })
	w:botWhisper("Dan Miller", s.a, "WTB summon to Undercity")
	w:advance(20)
	eq(DR.customers[key("Dan Miller")] and DR.customers[key("Dan Miller")].state, "joined", "Dan is in the group")
	DR.opts().oneAtATime = true
	eq(s.r.W.InGroup(), false, "the rider is not in a group before asking")
	local held
	local sendTo = s.a.W.SendTo
	s.a.W.SendTo = function(to, kind, ...)
		if kind == "A" and not held then held = s.a.W.Encode("A", ...) return true end
		return sendTo(to, kind, ...)
	end
	ok(s.r.W.RequestRide(key(ANA)), "requested with the raincheck")
	w:advance(1)
	local c = DR.customers[key(TESTCHAR)]
	ok(c and c.wuberRide, "the driver took the ride")
	eq(c.state, "queued", "waiting in the queue")
	eq(c.voucher, id, "the raincheck was taken")
	eq(c.price, 3000, "3000 due")
	ok(held, "the first acceptance is held back")
	eq(s.r.W.ride.state, "requesting", "the rider has heard nothing yet")
	local a2 = w:reload(s.a)
	w:advance(1)
	local c2 = a2.W.Drive.customers[key(TESTCHAR)]
	ok(c2 and c2.state == "queued", "the queue came back")
	eq(c2.price, 3000, "still 3000 due")
	return a2, held
end

test("money 265: a driver reload keeps the raincheck on a retried request: the retried acceptance says it was taken", function()
	local s = scene(10000)
	local a2, held = reloaded_queue(s)
	-- the rider's own retry (8 s) is answered by the reloaded driver
	s.w:advance(10)
	-- on the wire the retry is the very message the first acceptance was (so a 2.6.4 rider reads it as before)
	local sent = T.msgs(s.w, "A", ANA)
	eq(sent[#sent] and sent[#sent].text, held, "the retried A is the first A, field for field")
	local ride = s.r.W.ride
	eq(ride.state, "accepted", "the retry was answered")
	eq(ride.voucherTaken, true, "the retried acceptance says the raincheck was taken")
	eq(ride.price, 3000, "the rider owes 3000")
	eq(a2.W.Drive.customers[key(TESTCHAR)].price, 3000, "the driver expects 3000")
	T.clean(s.w)
end)

test("money 265: a driver reload and a late first acceptance never take the raincheck cover off twice", function()
	local s = scene(10000)
	local a2, held = reloaded_queue(s)
	s.w:advance(10) -- the retry is answered
	-- now the held first acceptance finally arrives
	s.w:inject(ANA, held, "WHISPER", s.r)
	s.w:advance(1)
	eq(s.r.W.ride.price, 3000, "the rider still owes 3000, the same as the driver expects")
	eq(a2.W.Drive.customers[key(TESTCHAR)].price, 3000, "the driver expects 3000")
	T.clean(s.w)
end)

-- A rider asks at 10000; the driver invites her, then raises the public price to 20000 and reloads before she joins.
-- She does not auto-join (her own setting), so the invite waits for her click.
local function invited_then_reloaded()
	local s = scene(10000)
	local w, DR = s.w, s.DR
	s.r.W.db.autoAccept = false
	ok(s.r.W.RequestRide(key(ANA)), "requested")
	w:advance(8)
	local c = DR.customers[key(TESTCHAR)]
	ok(c and c.wuberRide, "the driver took the ride")
	eq(c.state, "invited", "invited, not joined yet")
	eq(c.price, 10000, "the fare agreed is 10000")
	s.ride = c.wuberRide
	DR.SetPrice(20000)
	w:advance(1)
	s.a2 = w:reload(s.a)
	w:advance(1)
	return s
end

test("money 265: a driver reload while a rider is invited keeps her booking and her agreed fare when she then joins", function()
	local s = invited_then_reloaded()
	local w = s.w
	s.r.env.AcceptGroup()
	w:advance(3)
	local c = s.a2.W.Drive.customers[key(TESTCHAR)]
	ok(c, "the driver has a card for her")
	eq(c and c.wuberRide, s.ride, "it is her booking (same ride id)")
	eq(c and c.price, 10000, "the fare agreed when she asked, not today's price")
	T.clean(w)
end)

test("money 265: a driver reload while a rider is invited leaves the driver a card to follow up when she does not join", function()
	local s = invited_then_reloaded()
	local w = s.w
	w:advance(5)
	local c = s.a2.W.Drive.customers[key(TESTCHAR)]
	ok(c, "the driver has a card for her")
	eq(c and c.wuberRide, s.ride, "it is her booking (same ride id)")
	eq(c and c.price, 10000, "the fare agreed when she asked")
	T.clean(w)
end)
