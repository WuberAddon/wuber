-- 3.0.0: the rider pays one Warlock of the crew, and another's window opens its own trade before the game has taken the gold. The fare
-- counts, and nothing under the second trade asks for it again.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local Rides = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T).Rides
local BEA, CAL = "Bea Jones", "Cal Brown"

local function strip(r) return r.W.Mod("UI.Rider.Pay").Strip({}).text end

-- the rider has landed, Cal's trade is open and the fare is typed
local function landed(order)
	local w = T.newWorld()
	w.tradeOrder = order
	local cs = P.crew(w, { P.DRIVER, BEA, CAL }, {})
	cs[1].W.Drive.SetSummoners({ P.DRIVER, BEA, CAL })
	cs[1].W.Drive.SetCaster("-")
	for _, c in ipairs(cs) do c.W.Drive.opts().autoTrade = false end -- (the second trade is opened by hand, at the worst moment)
	w:advance(3)
	local r = P.rider(w, P.RIDER)
	Rides.tradeWindow(r)
	r.W.db.tipPct, r.W.db.autoLeave = 0, false
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(2)
	P.cast(w, cs[1], P.RIDER)
	P.portal(w, cs[2], cs[3])
	P.wait(w, 20, "the box", function() return r.player.pendingSummon end)
	r.env.C_SummonInfo.ConfirmSummon()
	P.reach(w, r, "arrived")
	w:advance(1)
	ok(w:openTrade(r, cs[3]), "a trade with Cal")
	w:advance(0.6)
	ok(strip(r), "under it stands what to type")
	return w, cs, r
end

for _, order in ipairs({ "recorded", "real" }) do
	test("second trade just after paying, " .. order .. " order: the fare counts and is not asked for again", function()
		local w, cs, r = landed(order ~= "recorded" and order or nil)
		-- the rider's game knows of the gold only half a second after the trade
		local before, purse, late = r.env.GetMoney(), r.env.GetMoney, true
		r.env.GetMoney = function() return late and before or purse() end
		w:typeTradeMoney(r.player, 1, 0, 0)
		w:advance(0.2)
		w:tradeAccept(r)
		w:tradeAccept(cs[3])
		ok(not r.player.trade, "Cal's trade went through")
		w:advance(0.05)
		ok(w:openTrade(cs[1], r), "Anita's trade opens")
		for _ = 1, 9 do
			w:advance(0.05)
			eq(strip(r), nil, "nothing to type under it")
		end
		ok(not r.W.ride.paid, "the gold is still on its way")
		late = false
		r:fire("PLAYER_MONEY")
		w:advance(1)
		eq(r.W.ride and r.W.ride.paid, 10000, "the fare is paid")
		eq(r.W.ride.state, "done")
		eq(strip(r), nil, "and nothing is asked for")
		T.clean(w)
	end)
end

test("second trade after one with no gold in it: what to type stands there after three seconds, and that gold counts", function()
	local w, cs, r = landed()
	w:tradeAccept(r)
	w:tradeAccept(cs[3])
	P.wait(w, 3, "the first trade closes", function() return not r.player.trade end)
	ok(w:openTrade(cs[1], r), "Anita's trade opens")
	w:advance(4)
	ok(strip(r), "what to type")
	ok(#r:findText("Type 1 in gold", nil, true) > 0, "and it is on the screen by itself")
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.5)
	w:tradeAccept(r)
	w:tradeAccept(cs[1])
	w:advance(3)
	eq(r.W.ride and r.W.ride.paid, 10000, "the fare is paid")
	T.clean(w)
end)
