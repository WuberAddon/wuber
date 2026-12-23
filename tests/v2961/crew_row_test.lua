-- 2.9.9, a rider's row as a crew window tells it (ST): how far the ride is, who summoned, who holds the gold, the fare and which
-- ride it is count from the driver's own windows, the captain and the crew's Warlocks (DR.GoldKey). A window that only clicks the
-- portal still tells who is in the group, and a trade it took (PAID) counts as before; what else it says of a ride that is still
-- owed is left to the driver.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 crew row"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"
local SPOT, PRICE = "Undercity", 50000
local CLICKS, OWN, WARLOCK = { class = "ROGUE" }, { class = "ROGUE", own = true }, { class = "WARLOCK" }

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana is the captain and drives, Bea is in her crew, Dan rides with them. o.own: Bea's window is marked as Ana's own.
local function crew(o)
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BEA, role = o.class == "WARLOCK" and "lock" or "helper", app = true } }, captain = "", wizard = true,
		bookOwn = o.own and { [key(BEA)] = true } or nil } } } } })
	local b = w:addClient(BEA, { spot = SPOT, class = o.class, shards = 10, saved = { Wuber = { chars = { [key(BEA)] = {
		crew = { { name = ANA, role = "lock", app = true } }, captain = ANA, wizard = true } } } } })
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false })
	w:group(o.lead or { ANA, BEA, DAN })
	w:advance(15)
	local A, B = a.W.Drive, b.W.Drive
	A.SetPrice(PRICE)
	ok(A.SetOpen(true), "setup: Ana opens")
	w:advance(5)
	A.Do("ADD", DAN)
	w:advance(2)
	return w, a, b, A, B, A.customers[key(DAN)], o.class .. (o.own and ", my own window: " or ": ")
end

local function summoned(w, A)
	A.Do("CAST", DAN)
	w:advance(1)
	A.Do("END", DAN, 1)
	w:advance(1)
end

test("297 crew row: how far a ride is, who summoned and who is paid count from my own windows and the crew's Warlocks", function()
	for _, o in ipairs({ CLICKS, OWN, WARLOCK }) do
		for _, state in ipairs({ "summoning", "waiting", "arrived", "paid", "done" }) do
			local w, _, _, A, B, c, tag = crew(o)
			local counts = o ~= CLICKS
			tag = tag .. state .. ": "
			B.Send("ST", DAN, state, key(BEA), PRICE, key(BEA), "s", "", PRICE)
			w:advance(0.5)
			ok(A.customers[key(DAN)] == c, tag .. "the same row")
			eq(c.state, counts and state or "joined", tag .. "the ride's step")
			eq((c.tries or 0) > 0, counts, tag .. "summoned")
			eq(c.caster, counts and key(BEA) or nil, tag .. "who summoned them")
			eq(c.cashier, counts and key(BEA) or nil, tag .. "who holds the gold")
			eq(c.paid, counts and PRICE or 0, tag .. "the gold")
			eq(c.crewSays == true, not counts and (state == "paid" or state == "done"), tag .. "left to the driver")
			T.clean(w)
		end
	end
end)

test("297 crew row: the driver's own words name who is paid, whatever a clicker's row says before the summon", function()
	local w, _, _, A, B, c = crew(CLICKS)
	A.TakesFare = function() return true end -- (whoever is named as the summoner, a rider would be told to pay them)
	local greet = A.Text("greet", c)
	B.Send("ST", DAN, "joined", key(BEA), 0, key(BEA), "", "", PRICE)
	w:advance(1)
	ok(A.PayeeKey(c) ~= key(BEA), "not the clicker")
	eq(A.Text("greet", c), greet, "the same words to the rider")
	summoned(w, A)
	eq(A.PayeeKey(c), key(ANA), "who summoned them is paid")
	T.clean(w)
end)

test("297 crew row: another ride id takes a row away only from my own windows and the crew's Warlocks", function()
	for _, o in ipairs({ CLICKS, OWN, WARLOCK }) do
		local w, _, _, A, B, c, tag = crew(o)
		c.wuberRide, c.wuberVer = "abcdef", "2.9.6"
		summoned(w, A)
		c.paid = 20000
		B.Send("ST", DAN, "joined", "", 0, "", "", "", PRICE, "bbbbbb")
		w:advance(1)
		local now = A.customers[key(DAN)]
		eq(now == c, o == CLICKS, tag .. "the row stays")
		eq(now.paid, o == CLICKS and 20000 or 0, tag .. "with the gold paid so far")
		T.clean(w)
	end
end)

test("297 crew row: the fare on a list of the group's leader counts as in a row", function()
	for _, o in ipairs({ CLICKS, OWN, WARLOCK }) do
		local w, _, _, A, B, _, tag = crew({ class = o.class, own = o.own, lead = { BEA, ANA } })
		B.Send("ASK", DAN, "queued", "", 9000)
		w:advance(2)
		local c = A.customers[key(DAN)]
		ok(c, tag .. "listed")
		eq(c.price, o == CLICKS and PRICE or 9000, tag .. "the fare")
		T.clean(w)
	end
end)

test("297 crew row: a clicker's trade still settles the ride, and their row after it changes nothing", function()
	local w, _, _, A, B, c = crew(CLICKS)
	summoned(w, A)
	A.SetState(c, "arrived")
	-- the row overtakes the trade's own message, then comes once more
	B.Send("ST", DAN, "paid", key(ANA), PRICE, key(BEA), "s", "", PRICE)
	w:advance(1)
	eq(c.state, "arrived", "not by the row")
	B.Send("PAID", DAN, PRICE)
	w:advance(1)
	eq(c.state, "paid", "by the trade")
	eq(c.cashier, key(BEA), "who took it")
	eq(c.paid, PRICE, "once")
	B.Send("ST", DAN, "paid", key(ANA), PRICE, key(BEA), "s", "", PRICE)
	w:advance(1)
	eq(c.paid, PRICE, "still once")
	eq(c.state, "paid", "still paid")
	T.clean(w)
end)

test("297 crew row: a /reload in the middle of a ride keeps the whole row, with only a clicker about", function()
	for _, state in ipairs({ "waiting", "arrived" }) do
		local w, a, _, A, B, c = crew(CLICKS)
		B.SyncStates()
		summoned(w, A)
		if state == "arrived" then A.SetState(c, "arrived") end
		c.price, c.agreed = 40000, 40000
		w:advance(1)
		a = w:reload(a)
		w:advance(6)
		c = a.W.Drive.customers[key(DAN)]
		ok(c, state .. ": listed")
		eq(c.state, state, state .. ": the step")
		eq(c.caster, key(ANA), state .. ": who summoned them")
		eq(c.tries, 1, state .. ": summoned once")
		eq(c.price, 40000, state .. ": at the agreed fare")
		eq(a.W.Drive.Due(c), 40000, state .. ": owes it")
		T.clean(w)
	end
end)
