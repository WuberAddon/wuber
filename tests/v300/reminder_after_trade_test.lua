-- A rider's trade has just closed and the driver clicks on: nobody is asked to open a trade in the moment before the gold is counted.
-- A rider who has not paid is still reminded.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local P, Rides = S.P, S.Rides

local function landed(order)
	local w = T.newWorld(order ~= "recorded" and { tradeOrder = order } or nil)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	Rides.tradeWindow(r)
	r.W.db.tipPct = 0
	d.W.Drive.SetOpt("autoTrade", false)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	w:advance(26)
	eq(d.env.WuberDriveButton.title:GetText(), "Remind Wuber", "control: a rider who has not paid is due for a reminder")
	return w, d, r
end

-- the driver clicks every tenth of a second for so long: the whispers that ask for a trade
local function clicks(w, d, seconds)
	local asked, thanked = 0, 0
	for _ = 1, seconds * 10 do
		local n = #w.macros
		d:clickOn(d.env.WuberDriveButton)
		for i = n + 1, #w.macros do
			local m = w.macros[i]
			m = tostring(type(m) == "table" and m.text or m)
			if m:find("open a trade", 1, true) then asked = asked + 1 end
			if m:find("Thank you", 1, true) then thanked = thanked + 1 end
		end
		w:advance(0.1)
	end
	return asked, thanked
end

for _, order in ipairs({ "recorded", "real", "closeMoneyLine", "old" }) do
	test("v300 reminder: the driver goes on clicking after the rider's fare went through (" .. order .. "): thanked, never reminded", function()
		local w, d, r = landed(order)
		w:openTrade(r, d)
		w:advance(1)
		w:typeTradeMoney(r.player, 1, 0, 0)
		w:advance(0.5)
		w:tradeAccept(r)
		w:advance(0.5)
		local asked, thanked = clicks(w, d, 3)
		eq(d.player.trade, nil, "control: the clicks accepted the trade")
		eq(asked, 0, "asked for the fare after paying it")
		eq(thanked, 1, "thanked")
		eq(P.rowState(d, P.RIDER), nil, "off the list with the same click (3.0.0)")
		eq(r.player.group, nil, "and out of the group")
		T.clean(w)
	end)
end

test("v300 reminder: a trade closed without the fare: the rider is reminded, a moment later at most", function()
	local w, d, r = landed("real")
	w:openTrade(r, d)
	w:advance(1)
	w:tradeCancel(r)
	local asked = clicks(w, d, 4)
	eq(asked, 1, "reminded once")
	eq(P.rowState(d, P.RIDER), "arrived")
	T.clean(w)
end)

for _, order in ipairs({ "real", "closeMoneyLine" }) do
	test("v300 reminder: half the fare is paid and the driver clicks on (" .. order .. "): asked for the rest once, never for the whole fare", function()
		local w, d, r = landed(order)
		w:openTrade(r, d)
		w:advance(0.5)
		w:typeTradeMoney(r.player, 0, 50, 0)
		w:advance(0.3)
		w:tradeAccept(r)
		w:advance(0.3)
		w:tradeAccept(d)
		local n = #w.macros
		local asked = clicks(w, d, 5)
		local rest = 0
		for i = n + 1, #w.macros do
			local m = w.macros[i]
			if tostring(type(m) == "table" and m.text or m):find("the remaining 50s", 1, true) then rest = rest + 1 end
		end
		eq(rest, 1, "asked for the rest")
		eq(asked, 0, "asked for the whole fare after half of it")
		T.clean(w)
	end)
end

test("v300 reminder: a trade with another rider does not hold the reminder back", function()
	local w, d = landed("real")
	local p = w:addBot(P.RIDER2, { spot = "Ratchet", class = "WARRIOR", money = 500000 })
	w:placePlayer(p, "Ratchet")
	w:advance(1)
	w:openTrade(p, d)
	w:advance(0.5)
	w:typeTradeMoney(p, 1, 0, 0)
	w:advance(0.3)
	w:tradeAccept(p)
	w:advance(0.3)
	w:tradeAccept(d)
	eq(d.env.WuberDriveButton.title:GetText(), "Remind Wuber", "at once")
	T.clean(w)
end)

test("v300 reminder: nobody traded: the reminder goes out", function()
	local w, d = landed("real")
	eq(clicks(w, d, 1), 1, "reminded once")
	T.clean(w)
end)
