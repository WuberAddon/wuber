-- (3.0.0) A fare that was paid before the summon and handed back in a trade: the rider's Wuber counts it off again, as the crew's windows do.
-- Only what a completed trade with the crew showed as given to the rider, whatever else comes into the purse meanwhile.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/v3_pay/lib.lua")(T)
local KEY = L.P.key(L.RAE)

local function ride(s) return s.rae.W.ride end
local function purse(s, copper) -- (loot, a vendor, the mail, a quest)
	s.rae.player.money = s.rae.player.money + copper
	s.rae:fire("PLAYER_MONEY")
end
local function prepaid(o, copper)
	local s = L.scene(o)
	if o and o.order then s.w.tradeOrder = o.order end
	L.ask(s)
	L.pays(s, copper or 10000)
	eq(ride(s).paid, copper or 10000, "control: paid")
	return s
end
local function stillPaid(s, what)
	eq(ride(s).paid, 10000, what .. ": paid")
	eq(ride(s).paidSoFar, 10000, what .. ": in full")
end
local function put(s, from, copper) s.w:typeTradeMoney(from.player or from, math.floor(copper / 10000), math.floor(copper % 10000 / 100), 0) end
local function nobodyBlocked(s)
	for _, c in ipairs(s.crew) do
		eq(c.W.Drive.BlockEntry(KEY), nil, c.player.name .. ": not blocked")
		eq(c.W.Drive.leftUnpaid[KEY], nil, c.player.name .. ": not listed")
		eq(c.W.Drive.owing[KEY], nil, c.player.name)
	end
end

for _, o in ipairs({ { what = "clickers about" }, { what = "own windows only", own = true }, { what = "the window shuts first", order = "real" },
	{ what = "the line comes last", order = "closeMoneyLine" } }) do
	test("v3 pay: handed back before the summon, summoned after all: the rider is asked to pay, and is done when they have (" .. o.what .. ")", function()
		local s = prepaid(o)
		L.handsBack(s, 10000)
		eq(ride(s).paid, nil, "not paid any more")
		eq(ride(s).paidSoFar, 0)
		for _, c in ipairs(s.crew) do eq(L.due(c), 10000, "control: " .. c.player.name .. " knows it is due") end
		local seen = L.lands(s)
		ok(seen.arrived or seen.paying, "the pay page")
		eq(seen.done, nil)
		s.w:advance(30)
		ok(s.rae.player.group, "still in the group")
		L.trade(s, s.rae, s.bea, 10000)
		eq(ride(s).state, "done")
		eq(ride(s).paid, 10000)
		s.w:advance(20)
		nobodyBlocked(s)
		T.clean(s.w)
	end)
end

test("v3 pay: a part handed back leaves that part open; only what was too much leaves the ride paid", function()
	local s = prepaid()
	L.handsBack(s, 5000)
	eq(ride(s).paidSoFar, 5000)
	eq(ride(s).paid, nil)
	L.pays(s, 5000)
	eq(ride(s).paid, 10000, "paid again")
	s = prepaid(nil, 850000)
	L.handsBack(s, 840000)
	ok(ride(s).paid, "85g for 1g, 84g back: paid")
	eq(ride(s).paidSoFar, 10000)
	local seen = L.lands(s)
	eq(seen.done, true, "done on landing")
	s.w:advance(20)
	eq(s.rae.player.group, nil, "and out of the group")
	nobodyBlocked(s)
	T.clean(s.w)
end)

test("v3 pay: a trade that is opened and cancelled hands nothing back, whatever comes into the purse", function()
	for _, late in ipairs({ 0, 1, 4 }) do
		local s = prepaid()
		s.w:openTrade(s.ana, s.rae)
		s.w:advance(1)
		put(s, s.ana, 10000)
		s.w:advance(0.5)
		s.w:tradeAccept(s.ana.player)
		purse(s, 10000)
		s.w:tradeCancel(s.ana)
		s.w:advance(late)
		purse(s, 20000)
		s.w:advance(8)
		stillPaid(s, "cancelled, " .. late .. " s")
		T.clean(s.w)
	end
end)

test("v3 pay: a trade without gold, and gold from elsewhere in the seconds after it", function()
	for _, order in ipairs({ false, "real", "closeMoneyLine" }) do
		local s = prepaid({ order = order or nil })
		L.trade(s, s.ana, s.rae, 0)
		s = prepaid({ order = order or nil })
		s.w:openTrade(s.ana, s.rae)
		s.w:advance(1)
		put(s, s.ana, 10000)
		s.w:advance(0.5)
		put(s, s.ana, 0) -- (taken out again)
		s.w:advance(0.5)
		s.w:tradeAccept(s.ana.player)
		s.w:tradeAccept(s.rae.player)
		purse(s, 10000)
		s.w:advance(1)
		purse(s, 10000)
		s.w:advance(5)
		stillPaid(s, tostring(order))
		T.clean(s.w)
	end
end)

test("v3 pay: handed back, and loot in the same moment: only what the trade showed counts", function()
	local s = prepaid()
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	put(s, s.ana, 5000)
	s.w:tradeAccept(s.ana.player)
	s.w:tradeAccept(s.rae.player)
	purse(s, 300) -- (before the trade's own gold is there)
	eq(ride(s).paidSoFar, 10000, "not yet")
	s.w:advance(1)
	eq(ride(s).paidSoFar, 5000)
	purse(s, 90000)
	s.w:advance(5)
	eq(ride(s).paidSoFar, 5000, "once")
	T.clean(s.w)
end)

test("v3 pay: gold from a player who is not of the crew hands nothing back", function()
	local s = prepaid()
	local other = s.w:addBot("Fay Friend", { spot = L.TOWN, class = "MAGE", money = 500000 })
	L.trade(s, s.w:player("Fay Friend"), s.rae, 10000)
	stillPaid(s, "a third player")
	-- and one of theirs right after a trade of the crew without gold
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	s.w:tradeAccept(s.ana.player)
	s.w:tradeAccept(s.rae.player)
	L.trade(s, s.w:player("Fay Friend"), s.rae, 10000)
	stillPaid(s, "a third player right after")
	T.clean(s.w)
end)

test("v3 pay: gold of both sides in one trade: the difference went back", function()
	local s = prepaid()
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	put(s, s.ana, 5000)
	put(s, s.rae, 2000)
	s.w:tradeAccept(s.ana.player)
	s.w:tradeAccept(s.rae.player)
	s.w:advance(5)
	eq(ride(s).paidSoFar, 7000)
	T.clean(s.w)
end)

test("v3 pay: what is taken out again last does not count, nor what a trade held that then failed", function()
	-- typed, the rider accepts, and it is taken out again: the last word counts
	local s = prepaid()
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	put(s, s.ana, 10000)
	s.w:tradeAccept(s.rae.player)
	put(s, s.ana, 0)
	s.w:tradeAccept(s.ana.player)
	if s.rae.player.trade then s.w:tradeAccept(s.rae.player) end
	purse(s, 10000)
	s.w:advance(5)
	stillPaid(s, "taken out")
	-- both accept, and the game says it did not go through
	for _, again in ipairs({ false, true }) do
		s = prepaid()
		s.rae.env.ERR_TRADE_CANCELLED = "Trade cancelled."
		s.w:openTrade(s.ana, s.rae)
		s.w:advance(1)
		put(s, s.ana, 10000)
		s.rae:fire("TRADE_ACCEPT_UPDATE", 1, 1)
		s.rae:fire("UI_ERROR_MESSAGE", 0, "Trade cancelled.")
		if again then
			put(s, s.ana, 0)
			s.w:tradeAccept(s.ana.player)
			s.w:tradeAccept(s.rae.player)
		else
			s.w:tradeCancel(s.ana)
		end
		purse(s, 10000)
		s.w:advance(6)
		stillPaid(s, "failed, " .. tostring(again))
	end
	T.clean(s.w)
end)

test("v3 pay: the game empties the trade before it says that it went through: what was in it counts", function()
	local s = prepaid()
	local env, over = s.rae.env, false
	local real, fire = env.GetTargetTradeMoney, s.rae.fire
	env.GetTargetTradeMoney = function() return over and 0 or real() end
	s.rae.fire = function(self, event, a, b, ...)
		if event == "TRADE_ACCEPT_UPDATE" and a == 1 and b == 1 then over = true end
		return fire(self, event, a, b, ...)
	end
	L.handsBack(s, 10000)
	ok(over, "control: emptied")
	eq(ride(s).paidSoFar, 0)
	T.clean(s.w)
end)

test("v3 pay: the game does not say who the trade is with: nothing is counted off", function()
	local s = prepaid()
	local env = s.rae.env
	for _, name in ipairs({ "UnitName", "GetUnitName", "UnitFullName", "UnitNameUnmodified" }) do
		local real = env[name]
		if real then
			env[name] = function(u, ...)
				if tostring(u):lower() == "npc" then return nil end
				return real(u, ...)
			end
		end
	end
	L.handsBack(s, 10000)
	stillPaid(s, "nobody named")
	T.clean(s.w)
end)

test("v3 pay: gold handed back that the purse never showed is not looked for in a later trade", function()
	local s = prepaid()
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	put(s, s.ana, 10000)
	s.w:tradeAccept(s.ana.player)
	s.w:tradeAccept(s.rae.player)
	s.rae.player.money = s.rae.player.money - 6000 -- (a flight, a repair)
	s.w:advance(6)
	stillPaid(s, "hidden by what was bought")
	L.trade(s, s.ana, s.rae, 0)
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	s.w:tradeAccept(s.ana.player)
	s.w:tradeAccept(s.rae.player)
	purse(s, 20000)
	s.w:advance(5)
	stillPaid(s, "a later trade without gold")
	T.clean(s.w)
end)

test("v3 pay: a second trade is open as the first one's gold comes", function()
	-- handed back in the first, the same gold typed in the second and taken away: once
	local s = prepaid()
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	put(s, s.ana, 5000)
	s.w:tradeAccept(s.ana.player)
	s.w:tradeAccept(s.rae.player)
	s.w:openTrade(s.ana, s.rae)
	put(s, s.ana, 5000)
	s.w:advance(2)
	eq(ride(s).paidSoFar, 5000, "the first trade's")
	s.w:tradeCancel(s.ana)
	purse(s, 5000)
	s.w:advance(6)
	eq(ride(s).paidSoFar, 5000, "and no more")
	-- nothing handed back in the first, gold only typed in the second
	s = prepaid()
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	s.w:tradeAccept(s.ana.player)
	s.w:tradeAccept(s.rae.player)
	s.w:openTrade(s.ana, s.rae)
	put(s, s.ana, 10000)
	purse(s, 10000)
	s.w:advance(2)
	stillPaid(s, "typed only")
	s.w:tradeCancel(s.ana)
	s.w:advance(6)
	stillPaid(s, "and taken away")
	-- both went through
	s = prepaid()
	for _ = 1, 2 do
		s.w:openTrade(s.ana, s.rae)
		put(s, s.ana, 5000)
		s.w:tradeAccept(s.ana.player)
		s.w:tradeAccept(s.rae.player)
	end
	s.w:advance(6)
	eq(ride(s).paidSoFar, 0, "both")
	T.clean(s.w)
end)

test("v3 pay: a /reload between the trade and its gold", function()
	-- (the fake drops the trade's gold with the closed window: the test gives the 1g itself, before the new window is up or after)
	for i = 1, 4 do
		local back, early = i <= 2 and 10000 or 0, i % 2 == 0
		local s = prepaid()
		s.w:openTrade(s.ana, s.rae)
		s.w:advance(1)
		put(s, s.ana, back)
		s.w:tradeAccept(s.ana.player)
		s.w:tradeAccept(s.rae.player)
		if early then s.rae.player.money = s.rae.player.money + 10000 end
		s.rae = s.w:reload(s.rae)
		if not early then purse(s, 10000) end
		s.w:advance(3)
		eq(ride(s).paidSoFar, 10000 - back)
		purse(s, 20000)
		s.w:advance(6)
		eq(ride(s).paidSoFar, 10000 - back, "nothing after it")
		eq(ride(s).paid, back == 0 and 10000 or nil)
		s.rae = s.w:reload(s.rae)
		s.w:advance(3)
		purse(s, 20000)
		s.w:advance(3)
		eq(ride(s).paidSoFar, 10000 - back, "nor after another one")
		T.clean(s.w)
	end
	-- with the trade still open: it is gone, and nothing came of it
	local s = prepaid()
	s.w:openTrade(s.ana, s.rae)
	s.w:advance(1)
	put(s, s.ana, 10000)
	s.rae = s.w:reload(s.rae)
	if s.rae.player.trade then s.w:tradeCancel(s.ana) end
	purse(s, 10000)
	s.w:advance(8)
	stillPaid(s, "a /reload with the trade open")
	T.clean(s.w)
end)

test("v3 pay: after landing nothing is counted off", function()
	local s = L.scene()
	L.ask(s)
	L.pays(s, 5000)
	eq(ride(s).paidSoFar, 5000, "control: a part")
	L.lands(s)
	if s.rae.player.trade then s.w:tradeCancel(s.rae) s.w:advance(1) end
	L.trade(s, s.bea, s.rae, 5000)
	eq(ride(s).paidSoFar, 5000)
	T.clean(s.w)
end)

test("v3 pay: handed back, then cancelled: out of the group, as who never paid", function()
	local s = prepaid()
	L.handsBack(s, 10000)
	ok(s.rae.W.CancelRide())
	s.w:advance(8)
	eq(s.rae.player.group, nil)
	nobodyBlocked(s)
	T.clean(s.w)
end)
