-- The driver's window reloads in the middle of a summon. When the summon is gone the rider reads it once, as after any summon that
-- failed; when it still runs, has brought them or is at their window, or another Warlock takes them, nothing is said.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local X = dofile(T.dir .. "/lib/twin.lua")(T)

-- how often this rider was told that a summon failed
local function failed(w, rider)
	local n = 0
	for _, e in ipairs(X.sent(w, nil, "WUBER", "S")) do
		if P.key(e.target) == P.key(rider or P.RIDER) and e.text:find("~failed", 1, true) then n = n + 1 end
	end
	return n
end

local function booked(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	return d, r
end

-- the summon ends while the window is shut: no event reaches it
local function gone(w, name)
	if w.ritual == w.rituals[name] then w.ritual = nil end
	w.rituals[name] = nil
end

local function reload(w, c, gap)
	local clickers = c.clickers
	c = w:reload(c, gap and { gap = gap } or nil)
	c.clickers = clickers
	return c
end

for _, gap in ipairs({ 0, 9, 40 }) do
	test("v300 reload in a summon: it is gone, the rider reads that once and the next summon runs as usual, " .. gap .. " s without a window", function()
		local w = T.newWorld()
		local d, r = booked(w)
		P.cast(w, d, P.RIDER)
		P.reach(w, r, "summoning")
		gone(w, P.DRIVER)
		d = reload(w, d, gap > 0 and gap or nil)
		w:advance(1)
		eq(failed(w), 0, "not before the game was asked")
		w:advance(40)
		eq(P.rowState(d, P.RIDER), "joined", "the driver's list")
		eq(failed(w), 1, "told once")
		eq(P.state(r), "ingroup", "the rider's page")
		eq(r.W.ride.summonFailed, true, "the rider reads that it did not go through")
		d = reload(w, d)
		w:advance(10)
		eq(failed(w), 1, "another reload says nothing more")
		P.cast(w, d, P.RIDER)
		P.reach(w, r, "summoning")
		P.portal(w, d.clickers[1], d.clickers[2])
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		P.pay(w, d, r, 10000)
		eq(P.state(r), "done", "paid")
		eq(failed(w), 1, "and nothing more")
		T.clean(w)
	end)
end

for _, at in ipairs({ "the cast bar", "the portal" }) do
	test("v300 reload in a summon: " .. at .. " still runs, nothing is said and the ride goes on", function()
		local w = T.newWorld()
		local d, r = booked(w)
		P.cast(w, d, P.RIDER)
		if at == "the portal" then P.wait(w, 12, "the portal", function() return w.rituals[P.DRIVER].t1 end) end
		d = reload(w, d)
		w:advance(12)
		ok(w.rituals[P.DRIVER], "the summon runs")
		eq(failed(w), 0, "called failed")
		eq(P.state(r), "summoning", "the rider's page")
		P.portal(w, d.clickers[1], d.clickers[2])
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		P.pay(w, d, r, 10000)
		eq(P.state(r), "done", "paid")
		eq(failed(w), 0, "called failed later")
		T.clean(w)
	end)
end

test("v300 reload in a summon: the rider landed, or is asked by the game, while there was no window", function()
	for _, how in ipairs({ "landed", "asked" }) do
		local w = T.newWorld()
		local d, r = booked(w)
		P.cast(w, d, P.RIDER)
		w:after(1, function() P.portal(w, d.clickers[1], d.clickers[2]) end)
		if how == "landed" then w:after(6, function() if r.player.pendingSummon then r.env.C_SummonInfo.ConfirmSummon() end end) end
		d = reload(w, d, how == "landed" and 25 or 9)
		w:advance(12)
		eq(failed(w), 0, how .. ": called failed")
		if how == "asked" then P.takeSummon(w, r) end
		P.reach(w, r, "arrived")
		w:advance(5)
		eq(P.rowState(d, P.RIDER), "arrived", how .. ": the driver's list")
		eq(failed(w), 0, how .. ": called failed later")
		T.clean(w)
	end
end)

-- two Warlocks, each at a rider of their own
local function two(w)
	local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1 }, { extra = { caster = "-" } })
	local cap, second = crew[1], crew[2]
	local r1, r2 = P.rider(w, P.RIDER), P.rider(w, P.RIDER2)
	T.settle(w)
	for _, r in ipairs({ r1, r2 }) do
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
	end
	return cap, second, r1, r2
end

test("v300 reload in a summon: with two Warlocks only the summon that is gone is called failed", function()
	local w = T.newWorld()
	local cap, _, r1, r2 = two(w)
	P.cast(w, cap, P.RIDER)
	w:advance(5) -- (not in the same moment: with one clicker the second would give way, tests/v300/gave_way_test.lua)
	w:botCast(P.SECOND, P.RIDER2)
	P.reach(w, r1, "summoning")
	P.reach(w, r2, "summoning")
	gone(w, P.DRIVER)
	cap = reload(w, cap)
	w:advance(10)
	eq(failed(w, P.RIDER), 1, "the captain's own rider")
	eq(failed(w, P.RIDER2), 0, "the other Warlock's rider")
	eq(P.state(r2), "summoning", "the other rider's page")
	eq(P.rowState(cap, P.RIDER2), "summoning", "the other rider on the captain's list")
	T.clean(w)
end)

test("v300 reload in a summon: a crew's window reloads and its own summon still runs: nothing is said", function()
	local w = T.newWorld()
	local cap, _, r1 = two(w)
	P.cast(w, cap, P.RIDER)
	P.reach(w, r1, "summoning")
	cap = reload(w, cap)
	w:advance(15)
	ok(w.rituals[P.DRIVER], "the summon runs")
	eq(failed(w, P.RIDER), 0, "called failed")
	eq(P.state(r1), "summoning", "the rider's page")
	P.portal(w, P.SECOND, P.CLICK1)
	w:advance(12)
	ok(r1.player.pendingSummon, "the game asks the rider")
	P.takeSummon(w, r1)
	P.reach(w, r1, "arrived")
	w:advance(5)
	eq(failed(w, P.RIDER), 0, "called failed later")
	eq(P.rowState(cap, P.RIDER), "arrived", "the captain's list")
	T.clean(w)
end)

test("v300 reload in a summon: a crew's window reloads, its summon runs on and ends with nothing: told once, then", function()
	local w = T.newWorld()
	local cap, _, r1 = two(w)
	P.cast(w, cap, P.RIDER)
	P.reach(w, r1, "summoning")
	cap = reload(w, cap)
	w:advance(10)
	eq(failed(w, P.RIDER), 0, "while it runs")
	w:cancelRitual(P.DRIVER)
	w:advance(10)
	eq(failed(w, P.RIDER), 1, "once it is over")
	eq(P.rowState(cap, P.RIDER), "joined", "the captain's list")
	T.clean(w)
end)

test("v300 reload in a summon: the other Warlock's rider, and a rider the other Warlock took meanwhile, are told nothing", function()
	for _, how in ipairs({ "their own", "taken over" }) do
		local w = T.newWorld()
		local cap, second, r1 = two(w)
		if how == "taken over" then
			P.cast(w, cap, P.RIDER)
			gone(w, P.DRIVER)
			w:after(0.5, function() w:botCast(P.SECOND, P.RIDER) end)
		else
			P.cast(w, second, P.RIDER)
		end
		cap = reload(w, cap)
		w:advance(12)
		ok(w.rituals[P.SECOND], how .. ": the other Warlock's summon runs")
		eq(failed(w, P.RIDER), 0, how .. ": called failed")
		eq(P.state(r1), "summoning", how .. ": the rider's page")
		T.clean(w)
	end
end)

test("v300 reload in a summon: a rider with the version before reads it too", function()
	X.withOld(function()
		local w = X.world({ [P.DRIVER] = "new", [P.RIDER] = "old" })
		local d, r = booked(w)
		P.cast(w, d, P.RIDER)
		P.reach(w, r, "summoning")
		gone(w, P.DRIVER)
		d = reload(w, d)
		w:advance(12)
		eq(P.state(r), "ingroup", "the rider's page")
		eq(r.W.ride.summonFailed, true, "the rider reads that it did not go through")
		P.cast(w, d, P.RIDER)
		P.portal(w, d.clickers[1], d.clickers[2])
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		T.clean(w)
	end)
end)

X.same("a reload in a summon that still runs", function(w)
	local d, r = booked(w)
	P.cast(w, d, P.RIDER)
	d = reload(w, d)
	w:advance(8)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.pay(w, d, r, 10000)
	P.idle(w, 20)
end, "R, A, S:invited, S:summoning, S:arrived, S:paid")

-- the reloaded window's questions about its own cast and channel go without an answer for that long
local function lateAnswers(w, seconds)
	local add = w.addClient
	w.addClient = function(self, name, o)
		local c, till = add(self, name, o), self.time + seconds
		for _, k in ipairs({ "UnitChannelInfo", "UnitCastingInfo" }) do
			local real = c.env[k]
			c.env[k] = function(...) if w.time < till then return nil end return real(...) end
		end
		w.addClient = add
		return c
	end
end

test("v300 reload in a summon: the game's answer comes 5 s after the window, the summon still runs: nothing is said", function()
	local w = T.newWorld()
	local d, r = booked(w)
	P.cast(w, d, P.RIDER)
	P.reach(w, r, "summoning")
	lateAnswers(w, 5)
	d = reload(w, d)
	w:advance(12)
	ok(w.rituals[P.DRIVER], "the summon runs")
	eq(failed(w), 0, "called failed")
	eq(P.state(r), "summoning", "the rider's page")
	P.portal(w, d.clickers[1], d.clickers[2])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.pay(w, d, r, 10000)
	eq(P.state(r), "done", "paid")
	eq(failed(w), 0, "called failed later")
	T.clean(w)
end)

test("v300 reload in a summon: a crew's rider without Wuber is next again though the game keeps an old answer about their summon", function()
	local w = T.newWorld()
	local d = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } })[1]
	local DAN = "Dan Miller"
	w:addBot(DAN, { spot = "Orgrimmar", acceptsInvites = true })
	T.settle(w)
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 40, "Dan is in the group", function() return P.rowState(d, DAN) == "joined" end)
	P.cast(w, d, DAN)
	w:advance(3)
	gone(w, P.DRIVER)
	w:setIncomingSummon(true)
	local real = w.summonStatus
	w.summonStatus = function(self, p) if p.name == DAN then return 1 end return real(self, p) end
	d = reload(w, d)
	w:setIncomingSummon(true)
	w:advance(20)
	eq(P.rowState(d, DAN), "summoning", "believed at first")
	w:advance(d.W.Drive.WAIT_TTL)
	eq(P.rowState(d, DAN), "joined", "next again")
	P.cast(w, d, DAN)
	T.clean(w)
end)

test("v300 reload in a summon: a crew whose captain (an older Wuber) takes one rider at a time: the summon is gone, they are next again", function()
	local w = T.newWorld()
	local cap, second = two(w)
	dofile(T.dir .. "/lib/old_ways.lua").switch(cap, false)
	w:advance(5)
	eq(second.W.Drive.TakesNext(), false, "control: the switch is off in the crew")
	P.cast(w, second, P.RIDER)
	eq(P.rowState(cap, P.RIDER), "summoning", "control")
	gone(w, P.SECOND)
	second = reload(w, second, 9)
	w:advance(15)
	eq(P.rowState(second, P.RIDER), "joined", "the Warlock's list")
	eq(P.rowState(cap, P.RIDER), "joined", "the captain's list")
	T.clean(w)
end)
