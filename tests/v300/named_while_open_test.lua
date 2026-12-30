-- 3.0.0: who may take the fare can become known while their trade is open already: the driver's message names another of the crew, or the
-- game says a moment late whose window it is. From then on that trade counts. Gold given to anybody else never does, whoever is named
-- once the trade is over, whichever trade follows, and after a /reload.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local BOB, BEA, CAL, REX, ME = T.BOB, T.BEA, T.CAL, "Rex Moss", T.TESTCHAR
local NAMES_CAL = "S~1~abcdef~arrived~Bea Jones~Cal Brown"

-- the rider has landed with Bob; Bea is the one to pay; Cal clicks for him and Rex is just another rider, and neither was named so far
local function landed(order, over)
	local w = H.NewWorld({ tradeOrder = order })
	for _, n in ipairs({ BOB, BEA }) do w:addBot(n, { spot = "Orgrimmar", class = "WARLOCK" }) end
	for _, n in ipairs({ CAL, REX }) do w:addBot(n, { spot = "Orgrimmar", class = "PRIEST" }) end
	local r = T.rider(w, ME, { money = 500000 })
	T.settle(w)
	w:group({ BOB, ME, REX, BEA, CAL })
	w:advance(1)
	local t = r.env.GetTime()
	r.W.db.autoLeave, r.W.db.tipPct = false, 0
	r.W.ride = { id = "abcdef", state = "arrived", driverKey = "bob stone", driver = BOB, addr = BOB, price = 5000, at = t, changed = t,
		startedAt = r.env.time(), arrivedAt = r.env.time(), dest = "Orgrimmar", wasGrouped = true, payee = BEA, payto = "Bea" }
	for k, v in pairs(over or {}) do r.W.ride[k] = v end
	r.W.Fire("RIDE", r.W.ride)
	w:advance(0.5)
	return w, r
end

local function opens(w, r, who)
	ok(w:openTrade(w:player(who), r.player), "control: " .. who .. " opens a trade")
	w:advance(0.4)
end
local function names(w, r, text)
	w:inject(BOB, text or NAMES_CAL, "WHISPER", r)
	w:advance(0.1)
end
-- typed, and accepted by both (last: the rider is the last to accept)
local function pays(w, r, who, copper, last)
	if copper > 0 then w:tradeMoney(r.player, copper) end
	w:tradeAccept(last and w:player(who) or r.player)
	w:tradeAccept(last and r.player or w:player(who))
	ok(not r.player.trade, "control: the trade went through")
end
-- the rider's own game knows of gold that went only when the function that comes back is called
local function slowPurse(w, r)
	local before, purse, late = r.env.GetMoney(), r.env.GetMoney, true
	r.env.GetMoney = function() return late and before or purse() end
	return function()
		late = false
		r:fire("PLAYER_MONEY")
		w:advance(0.2)
	end
end
local function counted(r) return r.W.ride and r.W.ride.paidSoFar or 0 end

for _, order in ipairs({ "recorded", "real", "closeMoneyLine", "old" }) do
	for _, last in ipairs({ false, true }) do
		local way = order ~= "recorded" and order or nil
		local how = "named while open, " .. order .. " order, the rider accepts " .. (last and "last" or "first") .. ": "

		test(how .. "the fare to a crew member counts", function()
			local w, r = landed(way)
			opens(w, r, CAL)
			eq(r.W.TradePartnerOK(), false, "control: nobody named Cal so far")
			names(w, r)
			eq(r.W.ride.state, "paying", "the ride goes on as with any trade of the crew")
			pays(w, r, CAL, 5000, last)
			w:advance(4)
			eq(r.W.ride.paid, 5000, "the fare is paid")
			eq(r.W.ride.state, "done")
			T.clean(w)
		end)

		test(how .. "named when the trade is over, it stays no fare", function()
			local w, r = landed(way)
			opens(w, r, CAL)
			pays(w, r, CAL, 5000, last)
			w:inject(BOB, NAMES_CAL, "WHISPER", r) -- (at once: the gold may still be on its way)
			w:advance(5)
			eq(r.W.RideTrader(r.W.ride, CAL), true, "control: named now")
			eq(counted(r), 0, "nothing counts")
			eq(r.W.ride.paid, nil)
			-- and a second trade, now that Cal is named, counts for itself alone
			opens(w, r, CAL)
			pays(w, r, CAL, 2000, last)
			w:advance(4)
			eq(counted(r), 2000, "only what the second one took")
			T.clean(w)
		end)

		test(how .. "the gold of a trade with somebody else goes while the payee's is open already", function()
			local w, r = landed(way)
			opens(w, r, REX)
			local comes = slowPurse(w, r)
			pays(w, r, REX, 5000, last)
			w:advance(0.05)
			opens(w, r, BEA)
			comes()
			eq(counted(r), 0, "that gold is no fare")
			pays(w, r, BEA, 2000, last)
			w:advance(4)
			eq(counted(r), 2000, "Bea's alone")
			eq(r.W.ride.paid, nil, "and the rest is still due")
			opens(w, r, BEA)
			pays(w, r, BEA, 3000, last)
			w:advance(4)
			eq(r.W.ride.paid, 5000, "the whole fare")
			T.clean(w)
		end)
	end
end

test("named while open: never named, it counts nothing; shut without gold and named after, a repair is no fare", function()
	local w, r = landed()
	opens(w, r, CAL)
	w:tradeCancel(r.player)
	names(w, r)
	r.player.money = r.player.money - 5000
	r:fire("PLAYER_MONEY")
	w:advance(4)
	eq(counted(r), 0, "a repair")
	opens(w, r, REX)
	names(w, r)
	pays(w, r, REX, 5000)
	w:advance(4)
	eq(counted(r), 0, "Rex was not the one named")
	T.clean(w)
end)

test("named while open: what was bought under the open trade before that is no part of the fare", function()
	local w, r = landed()
	opens(w, r, CAL)
	r.player.money = r.player.money - 3000
	r:fire("PLAYER_MONEY")
	w:advance(0.2)
	names(w, r)
	pays(w, r, CAL, 2000)
	w:advance(4)
	eq(counted(r), 2000)
	T.clean(w)
end)

test("named while open: a part to Cal, the rest to Bea", function()
	local w, r = landed()
	opens(w, r, CAL)
	names(w, r)
	pays(w, r, CAL, 2000)
	w:advance(4)
	eq(counted(r), 2000, "the part")
	eq(r.W.FareLeft(), 3000, "what is left")
	opens(w, r, BEA)
	pays(w, r, BEA, 3000)
	w:advance(4)
	eq(r.W.ride.paid, 5000)
	T.clean(w)
end)

test("named while open: Cal's trade opens while Bea's gold is on its way: both parts count, once each", function()
	local w, r = landed()
	opens(w, r, BEA)
	local comes = slowPurse(w, r)
	pays(w, r, BEA, 2000)
	w:advance(0.05)
	ok(w:openTrade(w:player(CAL), r.player), "control: Cal's trade opens")
	w:advance(0.1)
	names(w, r)
	comes()
	eq(counted(r), 2000, "Bea's part")
	w:advance(4)
	pays(w, r, CAL, 3000)
	w:advance(4)
	eq(r.W.ride.paid, 5000, "and Cal's")
	T.clean(w)
end)

test("named while open: Cal named after Bea's gold has gone: it is not counted twice", function()
	local w, r = landed()
	opens(w, r, BEA)
	local comes = slowPurse(w, r)
	pays(w, r, BEA, 2000)
	w:advance(0.05)
	opens(w, r, CAL)
	comes()
	eq(counted(r), 2000, "Bea's part")
	names(w, r)
	pays(w, r, CAL, 1000)
	w:advance(4)
	eq(counted(r), 3000)
	T.clean(w)
end)

test("named while open: a trade of the crew without gold, then gold to somebody else two seconds later: no fare", function()
	local w, r = landed()
	opens(w, r, BEA)
	pays(w, r, BEA, 0)
	w:advance(0.3)
	ok(w:openTrade(w:player(REX), r.player), "control: Rex's trade opens")
	w:advance(2)
	pays(w, r, REX, 5000)
	w:advance(4)
	eq(counted(r), 0)
	eq(r.W.ride.paid, nil)
	T.clean(w)
end)

test("named while open: BALLER MODE's tip in the same trade, and in a trade of its own after the fare", function()
	for _, own in ipairs({ false, true }) do
		local w, r = landed(nil, { baller = true })
		opens(w, r, CAL)
		names(w, r)
		pays(w, r, CAL, own and 5000 or 55000)
		w:advance(4)
		eq(r.W.ride.paid, own and 5000 or 55000, "control: the fare")
		eq(r.W.ride.ballerPaid == true, not own, "the tip in the fare's trade")
		if own then
			-- the ride is over: the game says only after a moment whose window it is
			local real, named = r.env.UnitName, false
			r.env.UnitName = function(u, ...)
				if not named and tostring(u):lower() == "npc" then return nil end
				return real(u, ...)
			end
			opens(w, r, REX)
			named = true
			pays(w, r, REX, 50000)
			w:advance(4)
			ok(not r.W.ride.ballerPaid, "gold to somebody else is no tip")
			named = false
			opens(w, r, CAL)
			named = true
			pays(w, r, CAL, 50000)
			w:advance(4)
			eq(r.W.ride.ballerPaid, true, "Cal's is")
		end
		T.clean(w)
	end
end)

test("named while open: the game says a moment late whose window it is: somebody else's gold is no fare, the payee's is", function()
	local w, r = landed()
	local real, named = r.env.UnitName, false
	r.env.UnitName = function(u, ...)
		if not named and tostring(u):lower() == "npc" then return nil end
		return real(u, ...)
	end
	opens(w, r, REX)
	named = true
	pays(w, r, REX, 5000)
	w:advance(4)
	eq(counted(r), 0, "Rex's")
	named = false
	opens(w, r, BEA)
	named = true
	pays(w, r, BEA, 5000)
	w:advance(4)
	eq(r.W.ride.paid, 5000, "Bea's")
	T.clean(w)
end)

test("named while open: a /reload straight after paying: the fare counts", function()
	local w, r = landed()
	opens(w, r, CAL)
	names(w, r)
	slowPurse(w, r)
	pays(w, r, CAL, 5000)
	w:advance(0.5)
	eq(r.W.ride.paid, nil, "control: Wuber has not seen it go")
	r = w:reload(r)
	w:advance(4)
	eq(r.W.ride and r.W.ride.paid, 5000, "the fare is paid")
	T.clean(w)
end)

test("named while open: a /reload after gold to somebody nobody had named: no fare of it", function()
	local w, r = landed()
	opens(w, r, CAL)
	slowPurse(w, r)
	pays(w, r, CAL, 5000)
	w:advance(0.05)
	r = w:reload(r)
	w:advance(2)
	ok(r.W.ride, "control: the ride is still there")
	names(w, r)
	w:advance(4)
	eq(counted(r), 0, "the gold given before")
	opens(w, r, CAL)
	pays(w, r, CAL, 5000)
	w:advance(4)
	eq(r.W.ride.paid, 5000, "control: Cal's next trade counts")
	T.clean(w)
end)

-- (nobody knows yet whether the game keeps a trade over a /reload: both ways)
test("named while open: a /reload in the middle of the trade", function()
	for _, case in ipairs({ { "kept, Cal named before", true, true, 5000 }, { "kept, Cal named after", true, false, 0 },
		{ "shut, Cal named before", false, true, 0 } }) do
		local w, r = landed()
		opens(w, r, CAL)
		if case[3] then names(w, r) end
		r = w:reload(r)
		w:advance(2)
		ok(r.W.ride, "control: the ride is still there")
		if not case[3] then names(w, r) end
		if case[2] then
			pays(w, r, CAL, 5000)
		else
			w:tradeCancel(r.player)
			w:advance(6)
			r.player.money = r.player.money - 5000
			r:fire("PLAYER_MONEY")
		end
		w:advance(4)
		eq(counted(r), case[4], case[1])
		T.clean(w)
	end
end)
