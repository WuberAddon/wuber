-- Independent review (round 8): adversarial scenarios over the real wire and F's real book.
-- Scratch file in a throwaway worktree; never committed. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, TESTCHAR, BOB = T.ANA, T.BEA, T.CAL, T.TESTCHAR, T.BOB
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewScene()
	local w = T.H.NewWorld({})
	local names = { ANA, BEA, CAL }
	local cs = {}
	for i, name in ipairs(names) do
		local crew = {}
		for _, n in ipairs(names) do
			if n ~= name then crew[#crew + 1] = { name = n, role = "lock", app = true } end
		end
		local saved = { chars = { [key(name)] = { crew = crew, captain = (name == ANA) and "" or ANA, wizard = true } } }
		cs[i] = w:addClient(name, { spot = SPOT, class = "WARLOCK", saved = { Wuber = saved } })
	end
	local r = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	r.W.VERSION = "2.3.0"
	w:group(names)
	w:advance(15)
	cs[1].W.Drive.SetOpen(true)
	w:advance(8)
	return w, cs[1], cs[2], cs[3], r
end

local function payByTrade(w, amount)
	local gp, ap = w:player(TESTCHAR), w:player(ANA)
	local zone = gp.zone
	gp.zone = ap.zone
	ok(w:openTrade(ap, gp), "a trade opens")
	gp.zone = zone
	w:tradeMoney(gp, amount)
	w:tradeAccept(ap)
	w:tradeAccept(gp)
	w:advance(1)
end

local function book(opts)
	opts = opts or {}
	local w, ana, bea, cal, r = crewScene()
	local s = { w = w, ana = ana, bea = bea, cal = cal, r = r, DR = ana.W.Drive }
	s.ride = r.W.RequestRide(key(ANA))
	ok(s.ride, "Wuber books Ana")
	w:advance(9)
	s.c = s.DR.customers[key(TESTCHAR)]
	ok(s.c and s.c.wuberRide == s.ride.id, "Ana's engine took the ride")
	if opts.pay ~= false then
		payByTrade(w, s.ride.price)
		ok(r.W.ride.paid, "the rider's record: paid")
	end
	return s
end

local function fail(s)
	local cr = s.r.W.CancelRide()
	if not cr then print("   (CancelRide false; state " .. tostring(s.r.W.ride and s.r.W.ride.state) .. ")") end
	s.w:leave(TESTCHAR)
	s.w:advance(3)
end

local function failedPaid()
	local s = book()
	fail(s)
	return s
end

-- the last A sent for a ride id (fields)
local function lastA(w, rid)
	local found
	for _, e in ipairs(w.addonLog) do
		if e.text:sub(1, 4 + #rid) == "A~1~" .. rid then found = e end
	end
	return found and T.fields(found)
end

local function rebook(s)
	s.r.W.ClearRide()
	s.w:advance(65)
	local ride2, why = s.r.W.RequestRide(key(ANA))
	ok(ride2, "booked again: " .. tostring(why))
	s.w:advance(9)
	return ride2
end


-- ===== re-review of the fixes (8cfb301, 610ac62, 0c35665) =====

local function answered(s, rid)
	local a = lastA(s.w, rid)
	return a ~= nil, a
end

test("r8 rereview R2: a 2.3.0 rider cancels while the summon box is up, then books again", function()
	local s = book({ pay = false })
	s.DR.Do("CAST", TESTCHAR) s.w:advance(1)
	s.DR.Do("END", TESTCHAR, 1) s.w:advance(1)
	ok(s.r.W.CancelRide(), "cancels")
	s.w:advance(5)
	local ride2 = rebook(s)
	local got = answered(s, ride2.id)
	print("   answered " .. tostring(got) .. ", rider state " .. tostring(s.r.W.ride.state))
	ok(got, "the new request is answered")
	T.clean(s.w, { violations = true })
end)

test("r8 rereview R7: a failed paid ride restored after a /reload: no second trip, no new toast, a new booking works", function()
	local s = failedPaid()
	local trips = #(s.r.W.db.rides and s.r.W.db.rides.trips or {})
	local r2 = s.w:reload(s.r)
	r2.W.VERSION = "2.3.0"
	s.w:advance(3)
	print("   restored: " .. tostring(r2.W.ride and r2.W.ride.state) .. ", trips " .. trips .. " -> " .. #(r2.W.db.rides and r2.W.db.rides.trips or {}))
	eq(#(r2.W.db.rides and r2.W.db.rides.trips or {}), trips, "no trip added by the restore")
	s.r = r2
	s.w:advance(65)
	local ride2, why = r2.W.RequestRide(key(ANA))
	ok(ride2, "a new booking after the restore: " .. tostring(why))
	T.clean(s.w)
end)

