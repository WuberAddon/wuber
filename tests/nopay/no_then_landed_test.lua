-- (3.0.0) A no to the summon is the rider's word only; the game's own answer wins. Who lands by that same summon all the same (messages that
-- crossed, a second box, a message that is not true) has their fare on the list again, once, as after calling off. An honest no owes
-- nothing, wherever they walk later. Each with and without the game's own word on a summon (C_IncomingSummon). Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local ONE, TWO = "Hayley Clicks", "Farra Clicks"
local FARE = 20000

local function setup(word, o)
	o = o or {}
	local w = T.newWorld({ incomingSummon = word })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet", money = 500000 })
	w:addBot(ONE, { spot = "Orgrimmar", class = o.lock and "WARLOCK" or nil }) w:addBot(TWO, { spot = "Orgrimmar" })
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
	eq((DR.Find(RIDER) or {}).state, "joined", "control: in the group, on the list")
	return w, d, r, DR
end
local function cast(w, d)
	local n = w.casts
	d:setTarget(w:player(RIDER))
	w:cast(d, w.ritualName)
	eq(w.casts, n + 1, "control: a real cast")
	w:advance(3)
end
local function clickers(w)
	ok(w:clickPortal(ONE) and w:clickPortal(TWO), "control: both click")
	w:advance(1.5)
	ok(w:player(RIDER).pendingSummon, "control: the summon is up")
end
local function summon(w, d) cast(w, d) clickers(w) w:advance(5) end
local function decline(w, r) r.env.C_SummonInfo.CancelSummon() w:advance(2) end
local function accept(w, r)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(6)
	eq(w:player(RIDER).zone, "Orgrimmar", "control: landed")
end
-- only the message: the box is still up
local function word_no(w, r, DR)
	r.W.SendTo(r.W.ride.addr, "C", r.W.ride.id, "n")
	w:advance(1.5)
	eq((DR.customers[KEY] or {}).refused, true, "control: the driver heard a no")
	eq(DR.Due(DR.customers[KEY]), 0, "control: nothing asked for it")
end
local function nothing(DR, what)
	local c = DR.customers[KEY]
	ok(not c or c.refused or c.state == "lead", what .. ": no row with a ride: " .. tostring(c and c.state))
	eq(c and DR.Due(c) or 0, 0, what .. ": nothing due")
	eq(#DR.LeftUnpaidList(), 0, what .. ": on no unpaid list")
	eq(DR.BlockEntry(KEY), nil, what .. ": not blocked")
end
local function back(DR, what)
	local c = DR.customers[KEY]
	eq(c and c.state, "arrived", what .. ": back on the list")
	eq(c.refused, nil, what .. ": no longer the line of a no")
	eq(DR.Due(c), FARE, what .. ": with the fare it had")
	return c
end

for _, word in ipairs({ true, false }) do
	local tag = word and " (the game tells)" or " (the game does not tell)"

	test("no, then landed: an honest no stays free, also for who walks there later" .. tag, function()
		local w, d, r, DR = setup(word)
		summon(w, d)
		decline(w, r)
		eq((DR.customers[KEY] or {}).refused, true, "control: a no")
		-- (a game that says nothing about the box: a landing within the time of that summon looks like the summon)
		if not word then w:advance(DR.TAKEN_WITHIN) end
		w:move(RIDER, "Orgrimmar")
		w:advance(20)
		nothing(DR, "walked here")
		w:leave(RIDER)
		w:advance(20)
		nothing(DR, "left")
		T.clean(w)
	end)

	test("no, then landed: the summon is taken all the same: the fare is back, and is paid once" .. tag, function()
		local w, d, r, DR = setup(word)
		summon(w, d)
		word_no(w, r, DR)
		DR.SetPrice(50000) -- (the fare they were told counts)
		accept(w, r)
		local c = back(DR, "taken")
		local rides, gold = DR.session.rides, d.player.money
		w:openTrade(d.player, r.player)
		w:typeTradeMoney(r.player, FARE / 10000, 0, 0)
		w:tradeAccept(r.player)
		w:tradeAccept(d.player)
		w:advance(3)
		eq(d.player.money, gold + FARE, "control: the gold came")
		eq(DR.session.rides, rides + 1, "one ride")
		eq(DR.Due(c), 0, "nothing open")
		w:advance(20)
		w:leave(RIDER)
		w:advance(20)
		eq(#DR.LeftUnpaidList(), 0, "paid and left: on no unpaid list")
		T.clean(w)
	end)

	test("no, then landed: taken late in the time of that summon, and gone without paying: a row for the driver, no block" .. tag, function()
		local w, d, r, DR = setup(word)
		summon(w, d)
		word_no(w, r, DR)
		w:advance(80)
		accept(w, r)
		back(DR, "taken late")
		w:leave(RIDER)
		w:advance(20)
		eq(DR.BlockEntry(KEY), nil, "not blocked")
		eq(#DR.LeftUnpaidList(), 1, "one row")
		T.clean(w)
	end)

	test("no, then landed: a no while the driver casts at them again, and the second summon is taken" .. tag, function()
		local w, d, r, DR = setup(word)
		summon(w, d)
		cast(w, d)
		word_no(w, r, DR)
		clickers(w)
		w:advance(3)
		accept(w, r)
		back(DR, "the second one")
		T.clean(w)
	end)

	test("no, then a new summon by hand: free when refused again, the fare when taken" .. tag, function()
		local w, d, r, DR = setup(word)
		summon(w, d)
		decline(w, r)
		summon(w, d)
		nothing(DR, "not before they take it")
		accept(w, r)
		back(DR, "taken")
		T.clean(w)
		w, d, r, DR = setup(word)
		summon(w, d)
		decline(w, r)
		summon(w, d)
		decline(w, r)
		w:leave(RIDER)
		w:advance(20)
		nothing(DR, "refused again and left")
		T.clean(w)
	end)

	test("no, then asked again: the driver may summon them at once, and one fare is owed" .. tag, function()
		local w, d, r, DR = setup(word)
		summon(w, d)
		decline(w, r)
		r.W.ClearRide()
		ok(r.W.RequestRide("anita lift"), "asked again")
		w:advance(8)
		eq((DR.customers[KEY] or {}).state, "joined", "no summon is on its way to them")
		eq((DR.NextSummon() or {}).key, KEY, "next to be summoned")
		summon(w, d)
		accept(w, r)
		back(DR, "landed")
		w:advance(20)
		back(DR, "still one row")
		T.clean(w)
	end)

	test("no, then asked again and landed by the first summon: the new ride has its fare, and is no walker" .. tag, function()
		local w, d, r, DR = setup(word)
		summon(w, d)
		word_no(w, r, DR)
		d.W.engine.onRequest({ id = "abcdef", buyer = RIDER, dest = "Orgrimmar", price = FARE, riderVer = r.W.VERSION })
		w:advance(3)
		eq((DR.customers[KEY] or {}).state, "joined", "control: a new ride")
		accept(w, r)
		w:advance(10)
		eq(back(DR, "landed").walked, nil, "summoned, not walked")
		T.clean(w)
	end)
end

test("no, then landed: refused, and here by another way while the driver still has the line: free", function()
	local w, d, r, DR = setup(true)
	summon(w, d)
	word_no(w, r, DR)
	w:move(RIDER, "Orgrimmar") -- (the box is still open: the game says that they did not take it)
	w:advance(20)
	nothing(DR, "came another way")
	T.clean(w)
end)

test("no, then landed: the box of another Warlock, taken after an honest no, has the fare", function()
	local w, d, r, DR = setup(true, { lock = true })
	summon(w, d)
	decline(w, r)
	w:player(ONE).shards = 5
	d:setTarget(nil)
	w:botCast(ONE, RIDER)
	w:advance(3)
	ok(w:clickPortal(TWO) and w:clickPortal(d), "control: both click")
	w:advance(1.5)
	accept(w, r)
	eq(back(DR, "taken").caster, "hayley clicks", "cast by them")
	T.clean(w)
end)

test("no, then landed: a no, declined in the game too, and then a second box nobody saw being cast is taken", function()
	local w, d, r, DR = setup(true)
	summon(w, d)
	decline(w, r)
	w:advance(5)
	nothing(DR, "an honest no")
	w:summon(w:player(ONE), RIDER)
	w:advance(3)
	accept(w, r)
	back(DR, "the game says that they took it")
	T.clean(w)
end)

test("no, then landed: hours of the same evening later a walk here or a summon of somebody else owes nothing", function()
	local w, d, r, DR = setup(true)
	summon(w, d)
	decline(w, r)
	w:advance(DR.TAKEN_WITHIN + 60)
	w:summon(w:player(ONE), RIDER)
	w:advance(3)
	accept(w, r)
	nothing(DR, "long after")
	T.clean(w)
end)

test("no, then landed: the game showed the box as refused, then a plain cancel and a walk here: free", function()
	local w, d, r, DR = setup(true)
	-- (a short box: at its end the game puts it away as its own Decline does, and the ride goes on)
	r.env.C_SummonInfo.GetSummonConfirmTimeLeft = function() return w:player(RIDER).pendingSummon and 1 or 0 end
	summon(w, d)
	w:advance(60)
	decline(w, r)
	for _ = 1, 200 do if DR.customers[KEY].state ~= "joined" then w:advance(1) end end
	eq(DR.customers[KEY].state, "joined", "control: that summon's time is over")
	DR.CallOff(DR.customers[KEY]) -- (as Drive.Net does for a cancel; the rider's own app has given the ride up by now)
	DR.Do("DROP", RIDER)
	eq(DR.customers[KEY], nil, "control: called off")
	w:move(RIDER, "Orgrimmar")
	w:advance(20)
	nothing(DR, "walked here")
	T.clean(w)
end)
