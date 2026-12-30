-- Version 3, UI.Rider.Done: a fare traded after the ride ended unpaid. The engine counts it (Net.Rides, lateFare), the page only shows
-- what the ride says: it stops asking for money the driver has, and counts nothing a second time. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BEA, TESTCHAR = T.ANITA, T.BEA, T.TESTCHAR

-- a rider who landed, paid nothing and pressed "End ride": the page after it is open. order: how the game ends a trade
local function ended(order)
	local w = T.newWorld()
	w.tradeOrder = order
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	d.W.Drive.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r:clickText("Accept invite")
	w:advance(1)
	d.W.Drive.Do("CAST", TESTCHAR)
	w:advance(1)
	w:summon(d, TESTCHAR)
	w:advance(1)
	r:clickText("Accept summon")
	w:advance(3)
	r.W.EndRide("rider")
	w:advance(3)
	local s = r.W.UI.state.screens.done
	eq(r.W.UI.state.screen, "done")
	ok(s.unpaidText:IsVisible() and s.unpaidText:GetText():find("by mail", 1, true), "it asks for the fare")
	return w, d, r, s
end
local function trade(w, a, r, copper, cancel)
	ok(w:openTrade(a, r), "a trade")
	w:tradeMoney(r, copper)
	if cancel then
		w:tradeCancel(r)
	else
		w:tradeAccept(a)
		w:tradeAccept(r)
	end
	w:advance(3)
end

test("v3 done late fare: traded in full after the end - the page is the one of a paid ride, and it was counted once", function()
	for _, order in ipairs({ "recorded", "real", "closeMoneyLine", "old" }) do
		local w, d, r, s = ended(order ~= "recorded" and order or nil)
		local fare = r.W.ride.price
		trade(w, d, r, fare)
		eq(s.unpaidCard:IsVisible(), false, order .. ": nothing is asked for")
		eq(s.mailLine, nil)
		eq(s.paid:IsVisible(), true)
		eq(s.paid.wuberText, r.W.Lf("Paid %s to %s", r.W.Mod("UI.Kit").money(fare), r.W.ShowName(ANITA, "driver")))
		eq(s.title.wuberText, "Ratchet", "it is a trip now, as if it had been paid on landing")
		eq(s.thanks:IsVisible(), true, "with its thanks")
		eq(s.hero.look, "won")
		eq(r.W.ride.unpaid, nil)
		eq(r.W.ride.paidSoFar, fare, "the fare, once")
		T.clean(w)
	end
end)

test("v3 done late fare: a part of it - only the rest is asked for", function()
	local w, d, r, s = ended()
	local money, fare = r.W.Money, r.W.ride.price
	ok(s.mailLine:find(money(fare), 1, true), s.mailLine)
	trade(w, d, r, 1000)
	ok(s.unpaidCard:IsVisible())
	ok(s.mailLine:find(money(fare - 1000), 1, true), "the rest: " .. s.mailLine)
	trade(w, d, r, fare - 1000)
	eq(s.unpaidCard:IsVisible(), false, "and the rest came too")
	T.clean(w)
end)

test("v3 done late fare: a trade called off, gold spent elsewhere or given to somebody else is not the fare", function()
	local w, d, r, s = ended()
	local fare = r.W.ride.price
	trade(w, d, r, fare, true)
	r.player.money = r.player.money - fare
	r:fire("PLAYER_MONEY")
	w:advance(1)
	ok(s.unpaidCard:IsVisible() and s.mailLine, "called off, then a repair")
	local bea = T.driver(w, BEA, { spot = "Ratchet" })
	w:advance(1)
	trade(w, bea, r, fare)
	ok(s.unpaidCard:IsVisible() and s.mailLine, "somebody else got it")
	T.clean(w)
end)
