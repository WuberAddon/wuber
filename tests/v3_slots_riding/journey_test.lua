-- Version 3, the riding screen: whole rides: two Warlocks, a crew, a guild ride, a fight on the way and at the landing, a /reload at each
-- step of paying. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local P = S.P

local FARE, FULL = S.FARE, 500000

---------------------------------------------------------------------------
-- Two Warlocks
---------------------------------------------------------------------------

local function twoWarlocks(w)
	local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-", price = FARE } }) -- (whoever clicks casts)
	for _, c in ipairs(crew) do c.W.Drive.SetOpt("autoTrade", false) end
	local r = P.rider(w)
	T.settle(w)
	r.W.db.tipPct = 0
	S.Rides.tradeWindow(r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, crew[2], P.RIDER)
	w:advance(2)
	P.window(w, r)
	return crew, r
end

test("v3 riding journey: while the second Warlock casts, the page names them and not the captain", function()
	local w = T.newWorld()
	local _, r = twoWarlocks(w)
	eq(r.W.ride.payto, "Bob", "control: the ride knows who casts")
	eq(#r:findText("Anita is getting ready"), 0, "the captain is not the one who casts")
	ok(#r:findText("Bob") > 0, "the page says who summons: " .. T.list(r:visibleTexts()))
end)

test("v3 riding journey: the second Warlock summons: after the landing the page names them, their trade pays, once", function()
	local w = T.newWorld()
	local crew, r = twoWarlocks(w)
	P.portal(w, crew[3], crew[4])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	if r.player.trade then w:tradeCancel(r) end
	P.window(w, r)
	local page = S.look(r)
	eq(page.total, FARE)
	ok(tostring(page.to):find("Bob", 1, true), "the page says whom to pay: " .. tostring(page.to))
	local x = r.W.ride
	ok(r.W.RideTrader(x, P.SECOND), "the Warlock who summoned may be paid")
	S.give(w, crew[2], r, FARE)
	eq(S.books(r).state, "done")
	eq(S.books(r).counted, FARE)
	eq(FULL - r.player.money, FARE, "once")
	w:advance(5)
	-- the other Warlock's trade afterwards is no second fare
	ok(w:openTrade(crew[1], r), "the captain trades too")
	w:advance(1)
	eq(S.strip(r), nil, "nothing more is asked for")
	T.clean(w)
end)

test("v3 riding journey: the captain's trade pays as well, and a rider who waits beside is a stranger", function()
	local w = T.newWorld()
	local crew, r = twoWarlocks(w)
	P.portal(w, crew[3], crew[4])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	if r.player.trade then w:tradeCancel(r) end
	P.window(w, r)
	w:addBot("Sly Fox", { spot = P.SPOT })
	ok(w:openTrade(w:player("Sly Fox"), r), "another player trades")
	w:advance(1)
	eq(S.look(r).note, true, "the page warns")
	eq(S.strip(r), nil)
	w:tradeCancel(r)
	w:advance(1)
	S.give(w, crew[1], r, FARE)
	eq(S.books(r).state, "done", "the captain's trade pays")
	eq(FULL - r.player.money, FARE)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Nothing to pay
---------------------------------------------------------------------------

test("v3 riding journey: a guild ride on the house asks for nothing; five gold by BALLER MODE are the driver's tip", function()
	local w = T.newWorld()
	local d, r = S.landed(w, { tip = 20, before = function(d)
		w:setGuild(P.DRIVER, "Portal Works")
		w:setGuild(P.RIDER, "Portal Works")
		T.settle(w)
		d.W.Drive.SetOpt("guildHouse", true)
	end })
	eq(r.W.ride.guildRide, true, "control: a guild ride")
	ok(P.state(r) == "arrived" or P.state(r) == "paying", "control: the page waits a moment for a tip: " .. tostring(P.state(r)))
	local page = S.look(r)
	eq(page.total, 0, "nothing to type, whatever tip was chosen before")
	eq(page.tips, false, "no choice of tips on nothing")
	ok(w:openTrade(d, r), "the driver trades")
	w:advance(1)
	eq(S.strip(r), nil, "nothing is asked for under the trade")
	w:tradeCancel(r)
	w:advance(1)
	eq(FULL - r.player.money, 0, "nothing went")
	S.baller(w, r)
	w:advance(1)
	eq(S.look(r).total, 50000, "five gold are asked for")
	S.give(w, d, r, 50000)
	eq(P.state(r), "done")
	eq(FULL - r.player.money, 50000, "the tip and no more")
	eq(r.W.ride.unpaid, nil, "a guild ride is never unpaid")
	T.clean(w)
end)

test("v3 riding journey: End ride on a guild ride that asks for nothing: it is over, and not unpaid", function()
	local w = T.newWorld()
	local d, r = S.landed(w, { before = function(d)
		w:setGuild(P.DRIVER, "Portal Works")
		w:setGuild(P.RIDER, "Portal Works")
		T.settle(w)
		d.W.Drive.SetOpt("guildHouse", true)
	end })
	eq(r.W.ride.guildRide, true, "control: a guild ride")
	ok(P.state(r) == "arrived" or P.state(r) == "paying", "control: the page waits a moment for a tip")
	P.clickWords(r, S.words.finish)
	w:advance(2)
	eq(P.state(r), "done")
	eq(r.W.ride.unpaid, nil, "a guild ride is never unpaid")
	eq(r.W.db.rides[1].unpaid, nil, "nor its trip: never unpaid")
	T.clean(w)
end)

test("v3 riding journey: a gift before the summon: after the landing nothing is asked for", function()
	local w = T.newWorld()
	local d, r = S.landed(w, { shut = true, asked = function(d, r)
		P.reach(w, r, "ingroup")
		ok(d.W.Drive.GiftRide(P.row(d, P.RIDER)), "the driver gives the ride")
		w:advance(2)
		eq(r.W.ride.gifted, true, "control: the rider heard it")
	end })
	eq(r.W.ride.price, 0, "nothing is asked for")
	eq(S.strip(r), nil, "nor under a trade")
	w:advance(3)
	eq(P.state(r), "done", "the ride is over by itself")
	eq(r.W.ride.unpaid, nil, "and not unpaid")
	eq(r.player.money, FULL, "no gold went")
	T.clean(w)
end)

-- The driver gives the ride while the rider's gold already lies in the open trade.
for _, fight in ipairs({ false, true }) do
	test("v3 riding journey: a gift comes while the trade with the gold is open" .. (fight and ", in a fight" or "") .. ": nothing is asked for any more, and the ride is not unpaid", function()
		local w = T.newWorld()
		local d, r = S.landed(w)
		ok(w:openTrade(d, r), "the trade")
		w:advance(1)
		w:typeTradeMoney(r.player, 1, 0, 0)
		w:advance(0.5)
		ok(S.strip(r), "control: the strip asks for the fare")
		if fight then w:enterCombat(r) w:advance(0.5) end
		ok(d.W.Drive.GiftRide(P.row(d, P.RIDER)), "the driver gives the ride")
		w:advance(2)
		eq(S.strip(r), nil, "nothing is asked for under the trade")
		ok(S.look(r).total == nil or S.look(r).total == 0, "nor on the page: " .. tostring(S.look(r).total))
		if not fight then eq(r.player.trade, nil, "the trade is shut, the gold stays in the purse") end
		if r.player.trade then w:tradeCancel(r) end
		w:advance(3)
		eq(r.player.money, FULL, "no gold went")
		eq(P.state(r), "done")
		eq(r.W.ride.unpaid, nil, "a gift is not an unpaid ride")
		T.clean(w)
	end)
end

---------------------------------------------------------------------------
-- A fight
---------------------------------------------------------------------------

test("v3 riding journey: a fight at the summon: the click on Accept summon says why, and works when the fight is over", function()
	local w = T.newWorld()
	local d, r = P.driver(w, nil, { price = FARE }), P.rider(w)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.reach(w, r, "portal")
	P.window(w, r)
	w:enterCombat(r)
	w:advance(0.5)
	P.clickWords(r, S.words.summon)
	w:advance(0.5)
	eq(P.state(r), "portal", "nothing is accepted in a fight")
	ok(P.sees(r, "Leave combat first"), "the player is told: " .. T.list(r:visibleTexts()))
	w:leaveCombat(r)
	w:advance(1)
	P.clickWords(r, S.words.summon)
	P.reach(w, r, "arrived")
	T.clean(w)
end)

test("v3 riding journey: landed in a fight: the page has the sum, its buttons work, and nothing on it moves", function()
	local w, c = S.scene("pay_fight")
	local x, y = S.spot(c, S.words.finish)
	eq(S.look(c).total, 5000)
	S.P.clickWords(c, "20%")
	w:advance(1)
	eq(S.look(c).total, 6000, "a tip can be chosen in a fight")
	S.baller(w, c)
	w:advance(1)
	eq(S.look(c).total, 56000, "and BALLER MODE")
	local x2, y2 = S.spot(c, S.words.finish)
	ok(math.abs(x - x2) < 1 and math.abs(y - y2) < 1, "End ride has not moved")
	T.clean(w)
end)

test("v3 riding journey: landed in a fight with Wuber shut: it opens after the fight, on the page that asks for the fare", function()
	local w = T.newWorld()
	local d, r = S.landed(w, { shut = true, asked = function(_, r) r.W.UI.Toggle(false) end })
	if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
	w:enterCombat(r)
	ok(w:openTrade(d, r), "the driver trades in the fight")
	w:advance(1)
	eq(r.W.UI.IsShown(), false, "no window comes up in a fight")
	eq((S.strip(r) or {}).copper, FARE, "the strip says it all the same")
	w:leaveCombat(r)
	w:advance(2)
	S.give(w, d, r, FARE)
	eq(S.books(r).counted, FARE)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- /reload
---------------------------------------------------------------------------

for _, case in ipairs({
	{ "before the trade", 0, 10000 },
	{ "after a part of the fare", 6000, 4000 },
	{ "with BALLER MODE on", 0, 60000, baller = true },
	{ "with a tip chosen", 0, 11000, tip = true },
}) do
	test("v3 riding journey: a /reload " .. case[1] .. ": the page asks for the same sum, and it is paid once", function()
		local w = T.newWorld()
		local d, r = S.landed(w)
		if case.baller then S.baller(w, r) w:advance(1) end
		if case.tip then P.clickWords(r, "10%") w:advance(1) end
		if case[2] > 0 then S.give(w, d, r, case[2]) end
		eq(S.look(r).total, case[3], "before the /reload")
		r = S.reload(w, r)
		P.window(w, r)
		eq(S.look(r).page, "pay", "the page is back: " .. tostring(P.state(r)))
		eq(S.look(r).total, case[3], "after the /reload")
		S.give(w, d, r, case[3])
		eq(S.books(r).state, "done")
		eq(S.books(r).counted, case[2] + case[3])
		eq(FULL - r.player.money, case[2] + case[3])
		eq((d.W.Drive.Stats()).copper, case[2] + case[3], "the driver's books")
		T.clean(w)
	end)
end

test("v3 riding journey: a /reload with the trade open: the trade is gone, the fare is asked for again, nothing is counted twice", function()
	local w = T.newWorld()
	local d, r = S.landed(w)
	ok(w:openTrade(d, r), "the trade")
	w:advance(1)
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.3)
	if r.player.trade then w:tradeCancel(r) end -- (the game shuts it with the window)
	r = S.reload(w, r)
	P.window(w, r)
	eq(S.look(r).total, FARE)
	eq(S.books(r).counted, 0)
	S.give(w, d, r, FARE)
	eq(S.books(r).counted, FARE)
	eq(FULL - r.player.money, FARE)
	T.clean(w)
end)

test("v3 riding journey: a /reload right after paying: the ride stays paid", function()
	local w = T.newWorld()
	local d, r = S.landed(w)
	S.give(w, d, r, FARE)
	eq(S.books(r).state, "done")
	r = S.reload(w, r)
	eq(#r.W.db.rides, 1)
	eq(r.W.db.rides[1].unpaid, nil)
	eq((r.W.Stats()).rides, 1)
	ok(not r.W.RideActive(), "nothing is asked for again")
	T.clean(w)
end)
