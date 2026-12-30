-- Wuber Eats beside a ride. Gold that a rider gives to a window of the driver's crew counts for the ride, food or not: neither side can tell
-- the food's from the fare's, and a rider who reads that the ride is paid is never blamed. The Mage who said yes to the rider's own order is
-- no stranger to warn about: the ride says what the food costs. Everybody else still is.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local P, Rides = S.P, S.Rides
local MAGE, WATER = P.CLICK2, 5350

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

local function delivers(w, m, fee)
	m:setBag(WATER, 60)
	m.W.Eats.SetFee(fee)
	m.W.Eats.SignUp()
	eq(m.W.Eats.SetDelivering(true), true, "control: the Mage delivers")
	w:advance(3)
end

-- the buyer orders one stack of water, and the Mage says yes (answer false: nothing yet)
local function order(w, b, m, answer)
	local id, why
	for _ = 1, 40 do
		id, why = b.W.Eats.PlaceOrder(P.key(m.player.name), { { item = "w", stacks = 1 } })
		if id then break end
		w:advance(3)
	end
	ok(id, "control: ordered: " .. tostring(why))
	w:advance(1)
	if answer == false then return id end
	eq(m.W.Eats.AcceptOrder(id), true, "control: the Mage said yes")
	w:advance(1)
	return id
end

-- one trade of the Mage with b: the water (food), and copper from b
local function trade(w, m, b, copper, food)
	local bp, had = b.player or b, m.player.money
	ok(w:openTrade(m, b), "control: the trade opens")
	w:advance(0.5)
	if food then w:tradeItem(m, 1, WATER, 20) w:advance(0.3) end
	w:typeTradeMoney(bp, math.floor(copper / 10000), math.floor(copper % 10000 / 100), 0)
	w:advance(0.3)
	w:tradeAccept(bp)
	w:advance(0.3)
	w:tradeAccept(m)
	w:advance(3)
	eq(m.player.money - had, copper, "control: the Mage has the gold")
end

-- a crew of a Warlock and two Mages who click, one of whom brings food; a rider has landed and ordered water. o.fare, o.fee; o.marks: that
-- Mage is a window of the driver's own, marked so by the "driver" or by "both" of them
local function crew(o)
	local w = T.newWorld({ tradeOrder = o.tradeOrder or "real" })
	local all = P.crew(w, { P.DRIVER }, { P.CLICK1, MAGE }, { extra = { price = o.fare } })
	local s = { w = w, all = all, d = all[1], r = P.rider(w) }
	T.settle(w)
	s.m = w:clientOf(MAGE)
	if o.marks then ok(s.d.W.Drive.SetBookOwn(P.key(MAGE), true), "control: the driver marks an own window") end
	if o.marks == "both" then ok(s.m.W.Drive.SetBookOwn(P.key(P.DRIVER), true), "control: and that window marks the driver's") end
	s.r.W.db.tipPct = 0
	s.d.W.Drive.SetOpt("autoTrade", false)
	Rides.tradeWindow(s.r)
	delivers(w, s.m, o.fee)
	P.knows(w, s.r, P.DRIVER)
	P.request(w, s.r, P.DRIVER)
	P.reach(w, s.r, "ingroup")
	P.cast(w, s.d, P.RIDER)
	P.portal(w, w:clientOf(P.CLICK1), s.m)
	P.takeSummon(w, s.r)
	P.reach(w, s.r, "arrived")
	w:advance(1)
	s.id = order(w, s.r, s.m)
	function s.fareTo(c, copper) P.pay(w, c, s.r, copper) end
	-- the ride is paid on both sides, and stays so when the rider leaves
	function s.over(takings)
		eq(P.state(s.r), "done", "the rider's ride")
		if s.r.player.group then w:leave(P.RIDER) end
		w:advance(20)
		eq(s.d.W.Drive.session.rides, 1, "one ride counts")
		eq(s.d.W.Drive.session.copper, takings, "the driver's takings")
		for _, c in ipairs(all) do
			eq(c.W.Drive.BlockEntry(P.key(P.RIDER)), nil, c.player.name .. " blocks a rider whose Wuber says that they paid")
			eq(c.W.Drive.leftUnpaid[P.key(P.RIDER)], nil, c.player.name .. " is shown them as one who left without paying")
		end
	end
	return s
end

-- who marked the Mage as an own window: nobody (a friend who clicks), the driver, both
for _, marks in ipairs({ false, "driver", "both" }) do
	local who = marks and "an own window, marked by " .. (marks == "driver" and "the driver" or "both") or "a friend who clicks"
	for _, order_ in ipairs(marks and { "real" } or { "real", "closeMoneyLine", "recorded" }) do
		test("v300 food: the Mage is " .. who .. ", the water costs as much as the ride (" .. order_ .. "): the rider reads that it is paid, and nobody blames them", function()
			local s = crew({ fare = 10000, fee = 10000, marks = marks, tradeOrder = order_ ~= "recorded" and order_ or nil })
			trade(s.w, s.m, s.r, 10000, true)
			eq(s.r.W.Eats.Order(s.id).state, "delivered", "control: the food is there")
			s.over(10000)
			T.clean(s.w)
		end)
	end

	test("v300 food: the Mage is " .. who .. ", food and fare in one trade: paid on both sides", function()
		local s = crew({ fare = 10000, fee = 5000, marks = marks })
		trade(s.w, s.m, s.r, 15000, true)
		s.over(15000)
		T.clean(s.w)
	end)

	test("v300 food: the Mage is " .. who .. ": what stands under their trade is what it counts for on the rider's side", function()
		local s = crew({ fare = 10000, fee = 5000, marks = marks })
		ok(s.w:openTrade(s.m, s.r), "control: the trade opens")
		s.w:advance(0.5)
		s.w:tradeItem(s.m, 1, WATER, 20)
		s.w:advance(0.5)
		if marks then eq(S.strip(s.r).copper, 10000, "the fare") else eq(S.strip(s.r).text, "Wuber: Type 50s", "the food") end
		eq(S.look(s.r).trade, marks and true or false, "the page speaks of the fare's trade")
		eq(S.look(s.r).note, false, "no warning")
		T.clean(s.w)
	end)

	-- (what the rider's page asks for, or what the driver's window still waits for: a friend's window tells the rider nothing of a part)
	for _, pays in ipairs({ "the page says", "the driver waits for" }) do
		test("v300 food: the Mage is " .. who .. ", the water costs half the fare: the rider then pays what " .. pays .. ", and both sides are done", function()
			local s = crew({ fare = 10000, fee = 5000, marks = marks })
			trade(s.w, s.m, s.r, 5000, true)
			local due, left = s.d.W.Drive.Due(P.row(s.d, P.RIDER)), (s.r.W.FareLeft())
			eq(due, 5000, "the driver's window")
			eq(left, marks and 5000 or 10000, "the rider's page")
			eq(S.look(s.r).total, left, "the page's sum")
			local sum = pays == "the page says" and left or due
			s.fareTo(s.d, sum)
			s.over(5000 + sum)
			T.clean(s.w)
		end)
	end

	test("v300 food: the Mage is " .. who .. ", the rider leaves the group first and then gives them fee and fare in one trade: nobody blames them", function()
		local s = crew({ fare = 10000, fee = 10000, marks = marks })
		s.w:leave(P.RIDER)
		s.w:advance(1)
		trade(s.w, s.m, s.r, 20000, true)
		s.w:advance(15)
		for _, c in ipairs(s.all) do
			eq(c.W.Drive.BlockEntry(P.key(P.RIDER)), nil, c.player.name .. " blocks them")
			eq(c.W.Drive.leftUnpaid[P.key(P.RIDER)], nil, c.player.name .. " is shown them as one who left without paying")
		end
		eq(s.d.W.Drive.session.rides, 1, "one ride counts")
		T.clean(s.w)
	end)
end

for _, marks in ipairs({ "driver", "both" }) do
	test("v300 food: the rider leaves the group first and buys water for the price of the ride from an own window (marked by " .. marks .. "): both sides call the ride paid", function()
		local s = crew({ fare = 10000, fee = 10000, marks = marks })
		s.w:leave(P.RIDER)
		s.w:advance(1)
		trade(s.w, s.m, s.r, 10000, true)
		s.over(10000)
		T.clean(s.w)
	end)
end

test("v300 food: the fare given to the clicker in a trade without food is the fare, with an order open", function()
	local s = crew({ fare = 20000, fee = 5000 })
	s.m:probeFail("C_Container.PickupContainerItem", "missing") -- (no food in this trade: Wuber would put the ordered food in)
	trade(s.w, s.m, s.r, 20000, false)
	eq(s.r.W.Eats.Order(s.id).state, "accepted", "control: the food is still to come")
	s.over(20000)
	T.clean(s.w)
end)

test("v300 food: the Mage's food for somebody who is no rider counts nothing for the driver", function()
	local s = crew({ fare = 20000, fee = 5000 })
	local b = P.rider(s.w, P.RIDER2, { spot = "Ratchet" })
	T.settle(s.w)
	local n = 0
	for _, c in ipairs(s.all) do c.W.Listen("DRIVE_PAID", function() n = n + 1 end) end
	s.w:advance(30)
	local id = order(s.w, b, s.m)
	trade(s.w, s.m, b, 5000, true)
	eq(b.W.Eats.Order(id).state, "delivered", "control: the food is there")
	eq(n, 0, "payments of a ride")
	eq(P.row(s.d, P.RIDER2), nil, "no row for the buyer")
	eq(s.d.W.Drive.Due(P.row(s.d, P.RIDER)), 20000, "the rider's fare is still due")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The rider's own Mage opens the trade
---------------------------------------------------------------------------

-- a ride of a driver with two friends; a Mage of nobody's crew delivers. when: "waiting" (in the group, before the summon) or "landed"
local function beside(when, o)
	o = o or {}
	local w = T.newWorld({ tradeOrder = "real" })
	local s = { w = w, d = P.driver(w), r = P.rider(w), m = E.mage(w, "Ana Smith") }
	T.settle(w)
	Rides.tradeWindow(s.r)
	P.open(w, s.d)
	s.d.W.Drive.SetOpt("autoTrade", false)
	delivers(w, s.m, 5000)
	P.knows(w, s.r, P.DRIVER)
	P.request(w, s.r, P.DRIVER)
	P.reach(w, s.r, "ingroup")
	w:advance(1)
	if o.order ~= false then s.id = order(w, s.r, s.m, o.answer) end
	if when == "landed" then
		P.cast(w, s.d, P.RIDER)
		P.portal(w, P.CLICK1, P.CLICK2)
		P.takeSummon(w, s.r)
		P.reach(w, s.r, "arrived")
		w:placePlayer(s.m.player, "Ratchet")
		w:advance(3)
	end
	if not s.r.W.UI.IsShown() then s.r.W.UI.Toggle(true) end
	s.r.W.UI.Show("found")
	w:advance(1)
	-- what the rider reads about the open trade
	function s.words()
		local out = {}
		for _, t in ipairs(s.r:visibleTexts()) do out[#out + 1] = plain(t) end
		return table.concat(out, " / ")
	end
	return s
end
local WARNS = { "isn't your driver", "Don't pay this trade" }

for _, when in ipairs({ "waiting", "landed" }) do
	test("v300 food beside a ride: the Mage of the rider's own order opens the trade, the rider is " .. when .. ": no warning, and the ride says what the food costs", function()
		local s = beside(when)
		local before = S.look(s.r)
		ok(s.w:openTrade(s.m, s.r), "control: the trade opens")
		s.w:advance(0.5)
		s.w:tradeItem(s.m, 1, WATER, 20)
		s.w:advance(0.5)
		eq(s.r.W.Eats.ByHandText(s.r.W.Eats.MyOrder()), "Type 50s", "control: the order says what to type")
		local words = s.words()
		for _, bad in ipairs(WARNS) do eq(words:find(bad, 1, true), nil, "warned against their own Mage: " .. words) end
		eq(S.strip(s.r).text, "Wuber: Type 50s", "what stands under the trade")
		local now = S.look(s.r)
		eq(now.note, before.note, "no note on the ride's page")
		ok(not now.trade, "the page does not take it for the fare's trade")
		eq(now.total, before.total, "and says the same fare as before")
		eq(before.row, when == "landed" and "1g | to pay now" or "1g | Pay when you land", "control: beside the driver before the trade")
		eq(now.row, when == "landed" and "1g | " or before.row, "and not that it is to pay now")
		T.clean(s.w)
	end)

	test("v300 food beside a ride: a stranger opens the trade, the rider is " .. when .. ": the warning stands, with a food order open too", function()
		local s = beside(when)
		local spot = when == "landed" and "Ratchet" or "Orgrimmar"
		local p = s.w:addBot("Eve Moss", { spot = spot, class = "MAGE" })
		s.w:placePlayer(p, spot)
		s.w:advance(1)
		ok(s.w:openTrade(p, s.r), "control: the trade opens")
		s.w:advance(1)
		ok(s.words():find("Eve isn't your driver or crew. Don't pay this trade", 1, true), "the warning: " .. s.words())
		if when == "landed" then eq(S.look(s.r).note, true, "and the note on the page") end
		T.clean(s.w)
	end)
end

for _, when in ipairs({ "waiting", "landed" }) do
	test("v300 food beside a ride: the Mage has not said yes to the order yet, the rider is " .. when .. ": a stranger still", function()
		local s = beside(when, { answer = false })
		-- (the Mage has a minute and a half to answer)
		if s.r.W.Eats.Order(s.id).state ~= "waiting" then s.w:advance(60) s.id = order(s.w, s.r, s.m, false) end
		eq(s.r.W.Eats.Order(s.id).state, "waiting", "control: no answer yet")
		ok(s.w:openTrade(s.m, s.r), "control: the trade opens")
		s.w:advance(1)
		ok(s.words():find("Ana isn't your driver or crew. Don't pay this trade", 1, true), "the warning: " .. s.words())
		eq(S.strip(s.r), nil, "nothing to type")
		if when == "landed" then eq(S.look(s.r).note, true, "and the note on the page") end
		T.clean(s.w)
	end)
end

for _, who in ipairs({ "the rider calls the order off", "the Mage hands it back" }) do
	test("v300 food beside a ride: " .. who .. " with the food's trade open: what stands under the trade goes, and the red words stand there", function()
		local s = beside("landed")
		ok(s.w:openTrade(s.m, s.r), "control: the trade opens")
		s.w:advance(1)
		eq(S.strip(s.r).text, "Wuber: Type 50s", "control: the food's price under the trade")
		eq(S.wrong(s.r), nil, "control: no warning yet")
		local c = who:find("rider", 1, true) and s.r or s.m
		c.W.Eats.CancelOrder(s.id)
		s.w:advance(1.5)
		eq(s.r.W.Eats.MyOrder() and s.r.W.Eats.MyOrder().state == "accepted" or false, false, "control: the order is over")
		ok(s.r.player.trade, "control: the trade is open still")
		eq(S.look(s.r).note, true, "the page warns")
		eq(S.strip(s.r), nil, "nothing to type under a stranger's trade")
		for _ = 1, 3 do
			ok((S.wrong(s.r) or ""):find("Don't pay this trade", 1, true), "the warning")
			s.r.W.Fire("EATS", "couriers")
			s.w:advance(1)
		end
		T.clean(s.w)
	end)
end

test("v300 food beside a ride: the Mage says yes with their trade open already: the food's price comes under it", function()
	local s = beside("landed", { answer = false })
	if s.r.W.Eats.Order(s.id).state ~= "waiting" then s.w:advance(60) s.id = order(s.w, s.r, s.m, false) end
	ok(s.w:openTrade(s.m, s.r), "control: the trade opens")
	s.w:advance(1)
	eq(S.strip(s.r), nil, "control: a stranger's trade")
	eq(s.m.W.Eats.AcceptOrder(s.id), true, "control: the Mage said yes")
	s.w:advance(1.5)
	eq(S.look(s.r).note, false, "the page warns no more")
	eq((S.strip(s.r) or {}).text, "Wuber: Type 50s", "and the strip says what the food costs")
	T.clean(s.w)
end)

test("v300 food beside a ride: no ride: Wuber Eats alone says what to type", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m, r = E.mage(w, "Ana Smith"), P.rider(w)
	T.settle(w)
	Rides.tradeWindow(r)
	delivers(w, m, 5000)
	order(w, r, m)
	w:placePlayer(m.player, "Orgrimmar")
	w:advance(1)
	ok(w:openTrade(m, r), "control: the trade opens")
	w:advance(1)
	eq(S.strip(r), nil, "the ride's words under a trade without a ride")
	T.clean(w)
end)

test("v300 food beside a ride: a Mage the rider ordered nothing from is a stranger", function()
	local s = beside("landed", { order = false })
	ok(s.w:openTrade(s.m, s.r), "control: the trade opens")
	s.w:advance(1)
	ok(s.words():find("Ana isn't your driver or crew. Don't pay this trade", 1, true), "the warning: " .. s.words())
	T.clean(s.w)
end)

test("v300 food beside a ride: the food is delivered and the Mage opens another trade: a stranger again", function()
	local s = beside("landed")
	trade(s.w, s.m, s.r, 5000, true)
	eq(s.r.W.Eats.Order(s.id).state, "delivered", "control: the food is there")
	eq(s.r.W.FareLeft(), 10000, "the ride is not paid by it")
	eq(s.d.W.Drive.Due(P.row(s.d, P.RIDER)), 10000, "for the driver neither")
	eq(S.look(s.r).row, "1g | to pay now", "the page asks for the fare again")
	ok(s.w:openTrade(s.m, s.r), "control: another trade")
	s.w:advance(1)
	ok(s.words():find("Ana isn't your driver or crew. Don't pay this trade", 1, true), "the warning: " .. s.words())
	T.clean(s.w)
end)

test("v300 food beside a ride: without Wuber Eats every stranger is warned about", function()
	local s = beside("landed", { order = false })
	s.r.W.Eats = nil
	ok(s.w:openTrade(s.m, s.r), "control: the trade opens")
	s.w:advance(1)
	ok(s.words():find("Don't pay this trade", 1, true), "the warning: " .. s.words())
	T.clean(s.w)
end)
