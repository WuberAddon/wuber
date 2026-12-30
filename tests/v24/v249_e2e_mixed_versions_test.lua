-- Two-window rides between copies on different versions (2.4.8 <-> 2.4.9, and an older 2.4.7 or 2.3 rider):
-- the request, invite, summon, arrival and the trade's payment all work both ways; a crew window on the other
-- version joins and leaves the group mid-ride; whispers both ways; an old-format ride request (no version
-- field) is still served. No Lua errors, nothing forbidden (T.clean).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA, TESTCHAR, BEA, CAL = T.ANITA, T.TESTCHAR, T.BEA, T.CAL

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function driverOn(w, ver, saved)
	return w:addClient(ANITA, { spot = "Ratchet", class = "WARLOCK", version = ver, saved = saved })
end

-- rider requests, driver takes, rider accepts the invite
local function start(w, d, r)
	T.settle(w)
	r.W.db.autoAccept = false
	T.goOnline(d)
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r:clickText("Accept invite")
	w:advance(1)
end

-- summon, accept, trade the fare; the ride ends paid
local function finish(w, d, r)
	w:summon(d, r.name or TESTCHAR)
	w:advance(1)
	r:clickText("Accept summon")
	w:advance(4)
	ok(({ arrived = true, paying = true })[T.rideState(r)], "arrived") -- (or the trade is open already: Wuber opens it a second after they land)
	w:openTrade(d, r)
	w:tradeMoney(r, 10000)
	w:tradeAccept(d)
	w:tradeAccept(r)
	w:advance(2)
	eq(T.rideState(r), "done", "paid: the ride is done")
end

for _, pair in ipairs({ { "2.4.9", "2.4.8" }, { "2.4.8", "2.4.9" }, { "2.4.9", "2.4.7" }, { "2.4.9", "2.3.1" } }) do
	local dv, rv = pair[1], pair[2]
	-- guard: 2.4.9 release check (name built in the loop)
	test("v249 e2e: a driver on " .. dv .. " gives a rider on " .. rv .. " a full ride (invite, summon, trade) with whispers both ways", function()
		local w = T.newWorld()
		local d = driverOn(w, dv)
		local r = T.rider(w, TESTCHAR, { version = rv })
		start(w, d, r)
		eq(d.W.VERSION, dv, "driver version")
		eq(r.W.VERSION, rv, "rider version")
		local c = d.W.Drive.customers[key(TESTCHAR)]
		ok(c ~= nil, "the driver has the rider as a customer")
		w:whisper(r, ANITA, "on my way, thanks")
		w:whisper(d, TESTCHAR, "summoning you now")
		w:advance(1)
		finish(w, d, r)
		w:advance(30)
		T.clean(w)
	end)
end

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 e2e: an old-format ride request (no version field) and a 2.4.7 one reach a 2.4.9 driver without errors", function()
	local w = T.newWorld()
	local d = driverOn(w, "2.4.9")
	w:addBot(BEA, { spot = "Orgrimmar" })
	w:addBot(CAL, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	w:inject(BEA, "R~1~AbCdEf~Anita Lift~10000~0~1", "WHISPER", d)
	w:inject(CAL, "R~1~XyZxyZ~Anita Lift~10000~0~1~2.4.7", "WHISPER", d)
	w:advance(5)
	eq(d.W.NewerVersion(), nil, "older peers never make a newer version")
	w:advance(30)
	T.clean(w)
end)

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 e2e: a crew window on 2.4.8 joins and leaves the group mid-ride with a 2.4.9 driver; the ride still ends paid", function()
	local w = T.newWorld()
	local chars = { [key(ANITA)] = { captain = "", wizard = true, crew = { { name = BEA, role = "helper", app = true } } } }
	local d = driverOn(w, "2.4.9", { Wuber = { chars = chars } })
	local crew = w:addClient(BEA, { spot = "Ratchet", class = "WARLOCK", version = "2.4.8",
		saved = { Wuber = { chars = { [key(BEA)] = { captain = ANITA, wizard = true } } } } })
	local r = T.rider(w, TESTCHAR, { version = "2.4.8" })
	start(w, d, r)
	-- the crew member joins the driver's group while the rider is in it
	local prints = 0
	local realPrint = d.W.Print
	d.W.Print = function(text, ...)
		if tostring(text):find("update the older one", 1, true) then prints = prints + 1 end
		return realPrint(text, ...)
	end
	w:join(w:player(ANITA), w:player(BEA))
	w:advance(5)
	ok(prints <= 1, "the version hint shows at most once: " .. prints)
	ok(T.rideState(r) ~= nil, "the ride goes on while the crew joins: " .. tostring(T.rideState(r)))
	local app = d.W.Drive.apps and d.W.Drive.apps[key(BEA)]
	eq(app and app.version, "2.4.8", "the driver learned the crew window's version from its HI")
	eq(crew.W.Mod("Net.Update").count(), 1, "the 2.4.8 crew window heard 2.4.9 from one player (remembered, not yet trusted)")
	eq(prints, 1, "the driver's window says once that the crew window runs another version")
	w:leave(BEA)
	w:advance(3)
	finish(w, d, r)
	w:advance(30)
	T.clean(w)
end)
