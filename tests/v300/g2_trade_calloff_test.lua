-- 3.0.0: a rider calls the ride off while a summon is on its way to them, and takes that summon all the same: the fare is on the list
-- again, also when they asked anew in between, or left before anybody saw them land. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local ONE, TWO = "Hayley Clicks", "Farra Clicks"
local FARE = 20000

-- the summon is up on the rider's screen
local function setup()
	local w = T.newWorld({ incomingSummon = true })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet", money = 500000 })
	w:addBot(ONE, { spot = "Orgrimmar" }) w:addBot(TWO, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d, { price = FARE })
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	-- (the fake writes a cast into the driver's list when a summon lands on somebody who is not on it; the game does not)
	local real = w.summon
	w.summon = function(self, caster, ...)
		d.W.Drive = nil
		local good, err = pcall(real, self, caster, ...)
		d.W.Drive = DR
		if not good then error(err, 0) end
	end
	w:group({ ANITA, ONE, TWO })
	w:advance(2)
	ok(r.W.RequestRide("anita lift"), "asked")
	w:advance(8)
	eq((DR.Find(RIDER) or {}).state, "joined", "control: on the list")
	return w, d, r, DR
end
local function summon(w, d)
	d:setTarget(w:player(RIDER))
	w:cast(d, w.ritualName)
	w:advance(3)
	ok(w:clickPortal(ONE) and w:clickPortal(TWO), "control: both click")
	w:advance(4)
	ok(w:player(RIDER).pendingSummon, "control: the summon is up")
end
local function no(w, r, DR)
	r.W.SendTo(r.W.ride.addr, "C", r.W.ride.id, "n")
	w:advance(1.5)
	eq((DR.customers[KEY] or {}).refused, true, "control: a no")
end
local function trade(w, from, to, copper)
	ok(w:openTrade(from, to), "control: the trade opens")
	w:typeTradeMoney(from, copper / 10000, 0, 0)
	w:tradeAccept(from)
	w:tradeAccept(to)
	w:advance(4)
end

test("v300 called off: asked again and called off once more: the summon that is up still has its fare", function()
	local w, d, r, DR = setup()
	summon(w, d)
	no(w, r, DR)
	d.W.engine.onRequest({ id = "abcdef", buyer = RIDER, dest = "Orgrimmar", price = FARE, riderVer = r.W.VERSION })
	w:advance(0.3)
	eq((DR.customers[KEY] or {}).state, "joined", "control: a new ride")
	d.W.engine.onCancel("abcdef", RIDER)
	w:advance(2)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(6)
	local c = DR.customers[KEY]
	eq(c and c.state, "arrived")
	eq(DR.Due(c), FARE)
	T.clean(w)
end)

-- the game says "taken", and they leave the group before they are seen here
local function gone(w, r, DR)
	no(w, r, DR)
	local real = DR.ArrivedAt
	DR.ArrivedAt = function() return false end
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(1.2)
	eq((DR.SaidNoSave(KEY, function(c) return c end) or {}).yes, true, "control: the game says that they took it")
	w:leave(RIDER)
	w:advance(2)
	w:move(RIDER, "Orgrimmar") -- (the fake stops a summon as its rider leaves the group)
	w:advance(1)
	DR.ArrivedAt = real
end

test("v300 called off: taken, and gone before they were seen: one row for the driver, no block; paid later, nothing is left", function()
	local w, d, r, DR = setup()
	summon(w, d)
	gone(w, r, DR)
	w:advance(20)
	eq(#DR.LeftUnpaidList(), 1, "a row for the driver")
	eq(DR.LeftUnpaidList()[1].due, FARE)
	eq(DR.BlockEntry(KEY), nil, "not blocked by itself")
	trade(w, r.player, d.player, FARE)
	eq(DR.session.copper, FARE)
	eq(#DR.LeftUnpaidList(), 0)
	T.clean(w)
end)

test("v300 called off: taken, gone, and paid at once: on no list, not blocked", function()
	local w, d, r, DR = setup()
	summon(w, d)
	gone(w, r, DR)
	trade(w, r.player, d.player, FARE)
	w:advance(20)
	eq(DR.session.copper, FARE)
	eq(#DR.LeftUnpaidList(), 0)
	eq(DR.BlockEntry(KEY), nil)
	eq(DR.MailRecord(RIDER), nil)
	T.clean(w)
end)

test("v300 called off: a refused summon, and gone: nothing is owed", function()
	local w, d, r, DR = setup()
	summon(w, d)
	no(w, r, DR)
	r.env.C_SummonInfo.CancelSummon()
	w:advance(2)
	w:leave(RIDER)
	w:advance(20)
	eq(#DR.LeftUnpaidList(), 0)
	eq(DR.BlockEntry(KEY), nil)
	T.clean(w)
end)

for _, refund in ipairs({ false, true }) do
	test("v300 called off: paid before the summon" .. (refund and ", handed back" or "") .. ", then summoned by hand: " .. (refund and "the fare is open" or "it is paid"), function()
		local w, d, r, DR = setup()
		d.player.money = 100000
		w:move(ANITA, "Ratchet") -- (beside the rider, to take and hand back the gold)
		w:advance(2)
		DR.ArrivedAt = (function(real) return function(c, u) return w:player(RIDER).zone == "Orgrimmar" and real(c, u) end end)(DR.ArrivedAt)
		trade(w, r.player, d.player, FARE)
		local c = DR.customers[KEY]
		eq(c.prepaid, true, "control: paid early")
		-- (as Drive.Net does for a cancel; the rider's own window says nothing more in this scene)
		DR.KeepEarly(c, true)
		DR.CallOff(c)
		DR.Do("DROP", RIDER)
		eq(DR.customers[KEY], nil, "control: called off")
		eq(DR.EarlyPaid(KEY), FARE, "control: noted")
		if refund then
			trade(w, d.player, r.player, FARE)
			eq(DR.EarlyPaid(KEY), 0, "control: handed back")
		end
		r.W.SendTo = function() end
		w:move(ANITA, "Orgrimmar")
		w:advance(2)
		summon(w, d)
		r.env.C_SummonInfo.ConfirmSummon()
		for _ = 1, 40 do if DR.customers[KEY] and DR.customers[KEY].state ~= "lead" then break end w:advance(0.25) end
		w:advance(0.5)
		c = DR.customers[KEY]
		eq(c and c.state, refund and "arrived" or "paid")
		eq(DR.Due(c), refund and FARE or 0)
		eq(DR.EarlyPaid(KEY), 0, "and nothing is left for another ride")
		T.clean(w)
	end)
end
