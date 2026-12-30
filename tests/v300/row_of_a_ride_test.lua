-- One row for a rider in the driver's list: what an earlier ride left on it is gone when they ask again, and a request with a new ride id
-- never takes the place of a row whose summon is under way. (3.0.0: moved here from the raincheck tests, which are gone with rainchecks.)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, TESTCHAR = "Ana Smith", "Bea Jones", "Cal Brown", "Wuber TestCharacter"
local SPOT, FARE = "Undercity", 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- Three Warlocks of one crew (Ana leads), open; the rider asks with their Wuber and joins.
local function scene()
	local w = H.NewWorld({})
	local names, cs = { ANA, BEA, CAL }, {}
	for i, name in ipairs(names) do
		cs[i] = w:addClient(name, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(name, names, ANA) } })
	end
	local r = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:group(names)
	w:advance(15)
	local DR = cs[1].W.Drive
	DR.SetOpen(true)
	w:advance(8)
	return { w = w, ana = cs[1], r = r, DR = DR }
end
local function book_ride(s)
	ok(s.r.W.RequestRide(key(ANA)), "requested")
	s.w:advance(9)
	local c = s.DR.customers[key(TESTCHAR)]
	ok(c and c.wuberRide, "Ana took the Wuber ride")
	return c
end

test("v300 row: a request with a new ride id never replaces a row whose summon is under way", function()
	local s = scene()
	local w, DR = s.w, s.DR
	local c = book_ride(s)
	local ride = c.wuberRide
	DR.Do("CAST", TESTCHAR)
	w:advance(1)
	DR.Do("END", TESTCHAR, 1)
	w:advance(1)
	eq(c.state, "waiting", "the summon went out")
	local d = s.r.W.drivers[key(ANA)]
	w:inject(TESTCHAR, table.concat({ "R", "1", "Glnzzz", d.dest, tostring(d.price), "0", "0", "2.3.0", "" }, "~"), "WHISPER", s.ana)
	w:advance(2)
	ok(DR.customers[key(TESTCHAR)] == c, "the same row")
	eq(c.wuberRide, ride, "its ride kept")
	local busy = false
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBER" and e.from == ANA and e.text == "N~1~Glnzzz~busy" then busy = true end
	end
	ok(busy, "the new request is answered N busy (the rider's app says try again)")
	T.clean(w)
end)

test("v300 row: a repeat rider's row starts clean; the second paid ride counts too (BRIEF17 C6)", function()
	local s = scene()
	local DR = s.DR
	s.r.W.db.autoLeave = false -- Wuber stays in the group after the ride
	local c = book_ride(s)
	c.tries = 1 -- (d4 g) summoned once: a rider who walks up with no summon now leaves the list
	s.w:move(TESTCHAR, SPOT)
	s.w:advance(3)
	eq(c.state, "arrived")
	local st = s.ana.W.db.drive.stats
	local before = st and st.rides or 0
	DR.Do("PAID", TESTCHAR, FARE)
	s.w:advance(1)
	eq(c.state, "paid")
	st = s.ana.W.db.drive.stats
	eq(st.rides, before + 1, "ride 1 counted")
	DR.Do("THX", TESTCHAR)
	s.w:advance(1)
	eq(c.state, "done")
	-- what ride 1 left on the row (several stations, the tracker, ...)
	local stale = { prepaid = true, rideId = "QWERTY",
		wuberVer = "2.3.0", wuberLabel = "Ride 1", askWhere = true, whereTold = true,
		elsewhere = true, elsewhereTold = true, payeeBlind = true, priceTold = true, dest = "Ironforge",
		doneAt = 1, helps = { x = true }, called = true }
	for k, v in pairs(stale) do c[k] = v end
	local again = DR.Request(TESTCHAR, "whisper", "summon please")
	ok(again == c, "the same row, asked again")
	for k in pairs(stale) do
		if k ~= "payeeBlind" then eq(c[k], nil, "cleared: " .. k) end
	end
	eq(c.wuberRide, nil, "no Wuber ride on a whispered ride")
	eq(c.wuberBuyer, nil, "no Wuber buyer")
	eq(c.wuberPrice, nil, "no Wuber price")
	ok(c.payeeBlind ~= true or DR.PayeeBlind(c), "payeeBlind worked out again for this ride")
	s.w:advance(3)
	eq(c.state, "arrived", "still standing here: arrived")
	DR.Do("PAID", TESTCHAR, c.price)
	s.w:advance(1)
	eq(c.state, "paid")
	eq(s.ana.W.db.drive.stats.rides, before + 2, "ride 2 counted in the lifetime stats too")
	T.clean(s.w)
end)
