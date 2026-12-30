-- (3.0.0) A rider says no to the summon box (the game's own Decline). The ride ends on both sides at once, nothing is owed, the driver is
-- offered no second cast, and the rider has one button to ask again. A box that ran out, or was taken over by a newer summon, is no such
-- answer. Real casts of the fake game. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local ONE, TWO = "Hayley Clicks", "Farra Clicks"
local FARE = 20000

local function setup(o)
	o = o or {}
	local w = T.newWorld()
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
	r.W.UI.Toggle(true)
	ok(r.W.RequestRide("anita lift"), "asked")
	w:advance(8)
	eq((DR.Find(RIDER) or {}).state, "joined", "control: in the group, on the list")
	return w, d, r, DR
end
local function summon(w, d)
	d:setTarget(w:player(RIDER))
	w:cast(d, w.ritualName)
	w:advance(3)
	ok(w:clickPortal(ONE) and w:clickPortal(TWO), "control: both click")
	w:advance(1.5)
	ok(w:player(RIDER).pendingSummon, "control: the summon is up")
end
-- the box's own Decline: the game calls CancelSummon; event: and says CANCEL_SUMMON as well
local function decline(w, r, event)
	r.env.C_SummonInfo.CancelSummon()
	if event then r:fire("CANCEL_SUMMON") end
	w:advance(1.5)
end
local function sees(c, words) return c:findText("^" .. words:gsub("%p", "%%%0") .. "$")[1] ~= nil end
local function owesNothing(DR, what)
	eq(#DR.LeftUnpaidList(), 0, what .. ": on no unpaid list")
	eq(DR.leftEarly[KEY], nil, what .. ": no hold")
	eq(DR.BlockEntry(KEY), nil, what .. ": not blocked")
	local c = DR.customers[KEY]
	eq(c and DR.Due(c) or 0, 0, what .. ": nothing due")
end
local function button(d) return tostring(d.env.WuberDriveButton.title:GetText()) end

for _, event in ipairs({ false, true }) do
	local tag = event and " (the game says CANCEL_SUMMON too)" or ""
	test("said no to the summon: over on both sides at once, nothing owed, no second cast" .. tag, function()
		local w, d, r, DR = setup()
		summon(w, d)
		w:advance(5)
		ok(sees(r, "Accept summon"), "control: the button that accepts")
		decline(w, r, event)
		eq(r.W.ride.state, "cancelled", "the rider's ride is over")
		ok(not sees(r, "Accept summon"), "no button for a summon that is gone")
		ok(sees(r, "You said no to the summon"), "the page says what happened: " .. T.list(r:visibleTexts()))
		ok(sees(r, "Ask again"), "and has the button")
		ok(not sees(r, "Next best to the same place"), "nothing else to choose")
		local c = DR.customers[KEY]
		eq(c and d.W.Driver.Describe(c), "said no to the summon", "the driver's row says so")
		eq(DR.NextSummon(), nil, "nobody to summon")
		ok(not button(d):find("Dana", 1, true) and not button(d):find("Wuber", 1, true), "the big button is done with them: " .. button(d))
		owesNothing(DR, "at once")
		w:advance(20)
		ok(w:player(RIDER).group, "not thrown out for it")
		w:advance(200)
		eq(DR.customers[KEY], nil, "the row goes by itself")
		eq(DR.NextSummon(), nil, "still nobody to summon")
		w:leave(RIDER)
		w:advance(20)
		owesNothing(DR, "left")
		T.clean(w)
	end)
end

test("said no to the summon: Ask again rides with the same driver at the same fare, owed once", function()
	local w, d, r, DR = setup()
	summon(w, d)
	w:advance(5)
	decline(w, r)
	local old = r.W.ride.id
	r:clickText("Ask again")
	w:advance(6)
	ok(r.W.ride.id ~= old, "a new ride")
	eq(r.W.ride.driverKey, "anita lift", "the same driver")
	eq(r.W.ride.price, FARE, "the same fare")
	eq(r.W.ride.state, "ingroup", "in the group already")
	eq((DR.customers[KEY] or {}).state, "joined", "ready to summon")
	summon(w, d)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(6)
	eq((DR.customers[KEY] or {}).state, "arrived", "landed")
	eq(DR.Due(DR.customers[KEY]), FARE, "one fare")
	local rides, gold = DR.session.rides, d.player.money
	w:openTrade(d.player, r.player)
	w:typeTradeMoney(r.player, FARE / 10000, 0, 0)
	w:tradeAccept(r.player)
	w:tradeAccept(d.player)
	w:advance(20)
	eq(d.player.money, gold + FARE, "control: the gold came")
	eq(DR.session.rides, rides + 1, "one ride")
	eq(DR.customers[KEY] and DR.Due(DR.customers[KEY]) or 0, 0, "nothing open")
	T.clean(w)
end)

test("said no to the summon: Ask again asks at once only at the fare it had or less", function()
	local w, d, r, DR = setup()
	summon(w, d)
	w:advance(5)
	decline(w, r)
	DR.SetPrice(FARE + 10000)
	w:advance(40)
	local old = r.W.ride.id
	r.W.UI.Act(r.W.Mod("UI.Rider.Done"), "same", "anita lift")
	w:advance(1)
	ok(not r.W.ride or r.W.ride.id == old, "nothing was asked for at a dearer fare")
	eq(r.W.UI.state.screen, "confirm", "the driver's page says the fare first")
	T.clean(w)
end)

test("said no to the summon: a box that ran out by itself is no answer, and a newer summon's box is not either", function()
	local w, d, r, DR = setup()
	summon(w, d)
	local s = w:player(RIDER).pendingSummon
	w:advance(119.5 - (w.time - s.at))
	eq(r.W.ride.state, "portal", "control: still up")
	r.env.C_SummonInfo.CancelSummon() -- (the game's box does this itself when its time is over)
	r:fire("CANCEL_SUMMON")
	w:advance(1.5)
	eq(r.W.ride.state, "ingroup", "waiting in the group")
	ok(not sees(r, "Accept summon"), "no button for it")
	ok((DR.customers[KEY] or {}).wuberRide == r.W.ride.id, "the driver still has the ride")
	w:advance(40)
	eq((DR.customers[KEY] or {}).state, "joined", "and may summon again")
	summon(w, d)
	w:advance(5)
	-- a second summon arrives: the game puts the first box away as if it had been answered, and shows the new one
	r.env.C_SummonInfo.CancelSummon()
	w:summon(d, RIDER)
	w:advance(1.5)
	eq(r.W.ride.state, "portal", "the new box is up")
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(6)
	eq((DR.customers[KEY] or {}).state, "arrived", "and brings them here")
	T.clean(w)
end)

test("said no to the summon: after a /reload of the rider with the box up", function()
	local w, d, r, DR = setup()
	summon(w, d)
	w:advance(5)
	r = w:reload(r)
	w:advance(5)
	eq(r.W.ride and r.W.ride.state, "portal", "control: the ride is back")
	decline(w, r)
	eq(r.W.ride.state, "cancelled", "over")
	eq((DR.customers[KEY] or {}).refused, true, "and the driver knows")
	T.clean(w)
end)

test("said no to the summon: one cast by hand afterwards, and taken, has the fare again, once", function()
	local w, d, r, DR = setup()
	summon(w, d)
	w:advance(5)
	decline(w, r)
	r.W.ClearRide()
	summon(w, d)
	eq((DR.customers[KEY] or {}).refused, true, "not before they take it")
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(6)
	local c = DR.customers[KEY]
	eq(c and c.state, "arrived", "back on the list")
	eq(DR.Due(c), FARE, "with the fare it had")
	T.clean(w)
end)

test("said no to the summon: who walks there by themselves owes nothing", function()
	local w, d, r, DR = setup()
	summon(w, d)
	w:advance(5)
	decline(w, r)
	w:move(RIDER, "Orgrimmar")
	w:advance(20)
	owesNothing(DR, "came another way")
	T.clean(w)
end)

test("said no to the summon: a ride paid already is not over, and is never asked for again", function()
	local w, d, r, DR = setup()
	-- (the fare went by trade before the summon)
	local R = r.W.ride
	R.paid, R.paidSoFar = FARE, FARE
	local c = DR.Find(RIDER)
	c.paid, c.prepaid = FARE, true
	summon(w, d)
	w:advance(5)
	decline(w, r)
	eq(R.state, "ingroup", "still a ride")
	ok(not sees(r, "Accept summon"), "no button for a summon that is gone")
	w:advance(5)
	eq((DR.customers[KEY] or {}).state, "joined", "the driver may summon them again")
	eq(DR.Due(DR.customers[KEY]), 0, "nothing more to pay")
	T.clean(w)
end)
