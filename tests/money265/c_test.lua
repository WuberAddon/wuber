-- Money 265, group C: crew sync and payee order. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, captain)
	local other = (me == ANA) and BEA or ANA
	local crew = (me == ANA) and { { name = other, role = "lock", app = true } } or { { name = ANA, role = "lock", app = true } }
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- Two Warlock windows in one crew (Ana captain), a rider in the group.
local function crewWorld()
	local w = H.NewWorld({})
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = crewSaved(ANA, ANA) } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = crewSaved(BEA, ANA) } })
	w:addBot(DAN, { spot = SPOT, class = "MAGE" })
	w:group({ ANA, BEA, DAN })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(3)
	ana.W.Drive.Do("ADD", DAN)
	w:advance(2)
	return w, ana, bea
end

test("money 265: a crew sync queued behind a payment does not make the other window count it twice", function()
	local w, ana, bea = crewWorld()
	local A, B = ana.W.Drive, bea.W.Drive
	local c = A.customers[key(DAN)]
	ok(c, "setup: Ana lists the rider")
	ok(B.customers[key(DAN)], "setup: Bea lists the rider")
	c.price = 20000
	A.SendState(c)
	w:advance(4)
	eq(B.customers[key(DAN)].paid or 0, 0, "setup: Bea sees nothing paid")
	-- the game's chat is locked: everything Ana says waits in her outbox
	ana.chatLock = true
	A.SendState(c) -- an older state (nothing paid) waits
	A.Do("PAID", DAN, 10000) -- the 1g payment queues behind it
	A.SendState(c) -- another sync: a snapshot that already shows the 1g
	eq(c.paid, 10000, "Ana has 1g paid")
	w:advance(3)
	ana.chatLock = false
	w:advance(8)
	eq(B.customers[key(DAN)].paid, 10000, "Bea counts the 1g once")
	T.clean(w)
end)

test("money 265: two equal instalments through crew syncs are both kept", function()
	local w, ana, bea = crewWorld()
	local A, B = ana.W.Drive, bea.W.Drive
	local c = A.customers[key(DAN)]
	c.price = 20000
	A.SendState(c)
	w:advance(4)
	ana.chatLock = true
	A.SendState(c)
	A.Do("PAID", DAN, 10000)
	A.SendState(c)
	A.Do("PAID", DAN, 10000)
	A.SendState(c)
	eq(c.paid, 20000, "Ana has 2g paid")
	w:advance(3)
	ana.chatLock = false
	w:advance(8)
	eq(B.customers[key(DAN)].paid, 20000, "Bea counts both 1g instalments, no more, no less")
	T.clean(w)
end)

-- Item 8: the rider hears the arrival step naming the new cashier, then a delayed earlier step naming the old one.
test("money 265: a delayed earlier stage does not put the old cashier back as the one to pay", function()
	local w = T.newWorld({ seed = 4 })
	local R = dofile(T.dir .. "/lib/rings.lua")(T)
	local r = R.rider(w, T.TESTCHAR, { version = "2.6.5" })
	w:addBot(T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	w:inject(T.ANITA, "D~1~Ratchet~1413~500~500~6000~~open~1~0~~2.6.5~~~~Stormrage", "WHISPER", r)
	local ride = r.W.RequestRide(T.ANITA)
	w:advance(1)
	ok(ride, "asked")
	if not ride then return end
	w:inject(T.ANITA, "A~1~" .. ride.id .. "~6000~5", "WHISPER", r)
	w:advance(1)
	-- (4.2.1: the driver summons first)
	w:group({ T.ANITA, T.TESTCHAR })
	w:advance(1)
	w:summon(T.ANITA, T.TESTCHAR)
	w:advance(1)
	w:inject(T.ANITA, "S~1~" .. ride.id .. "~arrived~Bea Jones~Cal Brown", "WHISPER", r)
	w:advance(1)
	eq(r.W.ride.state, "arrived", "setup: arrived")
	eq(r.W.ride.payee, "Bea Jones", "setup: Bea is the cashier")
	-- the earlier invitation step, held up on the way, names the old cashier and crew
	w:inject(T.ANITA, "S~1~" .. ride.id .. "~invited~Dee Marsh~Eli Stone", "WHISPER", r)
	w:advance(1)
	eq(r.W.ride.state, "arrived", "the ride stays arrived")
	eq(r.W.ride.payee, "Bea Jones", "the cashier is still Bea")
	ok(not r.W.RideTrader(r.W.ride, "Dee Marsh"), "the old cashier is not a partner to pay")
	ok(r.W.RideTrader(r.W.ride, "Bea Jones"), "the new cashier is")
	ok(r.W.RideTrader(r.W.ride, "Cal Brown"), "the new crew is")
	T.clean(w)
end)
