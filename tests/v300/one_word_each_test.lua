-- What one ride says on the two screens (3.0.0): each piece of news once. The driver's chat has no "paid" line for a fare that a toast tells;
-- "Joining Anita's group" is for a rider whose Wuber is shut; "You've arrived" gives way to "Trade Anita 1g"; after a tip that lifts the
-- driver a tier one toast says all of it. And what asks somebody to do something always comes: with Wuber shut, in a fight, on a stream.
-- lua5.1 tests/run.lua --files=v300/one_word_each_test
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local P, Rides = S.P, S.Rides
local FARE = 10000

-- the toasts that really came on this screen, and the lines in its chat, from now on
local function listen(c)
	local said = { toasts = {}, lines = {} }
	local toast, print0 = c.W.UI.Toast, c.W.Print
	c.W.UI.Toast = function(text, ...)
		local f = toast(text, ...)
		if f then said.toasts[#said.toasts + 1] = tostring(text) end
		return f
	end
	c.W.Print = function(text, ...) said.lines[#said.lines + 1] = tostring(text) return print0(text, ...) end
	function said.has(list, words)
		local n = 0
		for _, t in ipairs(said[list]) do if t:find(words, 1, true) then n = n + 1 end end
		return n
	end
	return said
end

-- a driver and a rider with Wuber; the rider asks and is in the group. shut: the rider closes the window with the click on "Summon me"
local function booked(o)
	o = o or {}
	local w = T.newWorld({ tradeOrder = "real" })
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	d.W.Drive.SetOpt("autoTrade", o.autoTrade == true)
	r.W.db.tipPct = o.tip or 0
	Rides.tradeWindow(r) -- (the game's own window comes and goes with the trade)
	if o.before then o.before(w, d, r) end
	local s = { w = w, d = d, r = r }
	s.rider, s.driver = listen(r), listen(d)
	if o.shut then
		r.W.UI.Show("confirm", P.key(P.DRIVER))
		w:advance(3)
		P.clickWords(r, P.REQUEST, "WuberRequestButton")
		r.W.UI.Toggle(false)
	else P.request(w, r, P.DRIVER) end
	P.reach(w, r, "ingroup")
	return s
end
local function land(s)
	P.cast(s.w, s.d, P.RIDER)
	P.portal(s.w, P.CLICK1, P.CLICK2)
	P.takeSummon(s.w, s.r)
	P.reach(s.w, s.r, "arrived")
end
local function over(s)
	eq(#s.w.errors, 0, "no Lua errors: " .. table.concat(s.w.errors, "; "))
	T.clean(s.w)
end

test("v300 one word each: a rider with Wuber open: accept the summon, trade the fare, nothing else", function()
	local s = booked()
	land(s)
	P.pay(s.w, s.d, s.r, FARE)
	s.w:advance(15)
	eq(table.concat(s.rider.toasts, " | "), "Accept the summon to Ratchet! | Trade Anita 1g")
	eq(s.driver.has("toasts", "+1g from"), 1, "the driver's toast tells the fare")
	eq(s.driver.has("lines", " paid "), 0, "so the chat does not: " .. table.concat(s.driver.lines, " | "))
	over(s)
end)

test("v300 one word each: with Wuber shut the rider also hears whose group it is, and the window opens on the pay page", function()
	local s = booked({ shut = true })
	s.w:advance(1)
	eq(s.r.W.UI.IsShown(), false, "control: Wuber is shut")
	land(s)
	ok(s.r.W.UI.IsShown(), "landed with the fare due: the window opened by itself")
	eq(#s.r.W.UI.ToastFrames(), 0, "and 'Accept the summon' is gone")
	P.pay(s.w, s.d, s.r, FARE)
	eq(table.concat(s.rider.toasts, " | "), "Joining Anita's group | Accept the summon to Ratchet! | Trade Anita 1g")
	over(s)
end)

test("v300 one word each: landed in a fight with Wuber shut: the trade still says the sum, and the window comes after the fight", function()
	local s = booked({ shut = true })
	P.cast(s.w, s.d, P.RIDER)
	P.portal(s.w, P.CLICK1, P.CLICK2)
	P.wait(s.w, 20, "the summon box", function() return s.r.player.pendingSummon end)
	s.w:advance(1)
	eq(s.rider.has("toasts", "Accept the summon to Ratchet!"), 1, "asked to accept")
	s.w:enterCombat(s.r) -- (the fight that goes on where they land: here it begins with the click, as the landing takes no time)
	s.r.env.C_SummonInfo.ConfirmSummon()
	P.wait(s.w, 20, "the landing", function() return s.r.player.zone ~= "Orgrimmar" end)
	P.reach(s.w, s.r, "arrived")
	eq(s.r.W.UI.IsShown(), false, "no window in a fight")
	ok(s.w:openTrade(s.d, s.r), "control: the driver opens the trade")
	s.w:advance(1)
	eq(s.rider.has("toasts", "Trade Anita 1g"), 1, "the toast asks for the fare in the fight too")
	s.w:tradeCancel(s.d)
	s.w:leaveCombat(s.r)
	s.w:advance(2)
	ok(s.r.W.UI.IsShown(), "after the fight the window opens on the pay page")
	over(s)
end)

test("v300 one word each: on a stream the same two notes come, without a name", function()
	local s = booked({ before = function(_, d, r) r.W.db.streamHide, d.W.db.streamHide = true, true end })
	land(s)
	P.pay(s.w, s.d, s.r, FARE)
	eq(s.rider.has("toasts", "Accept the summon to Ratchet!"), 1)
	eq(s.rider.has("toasts", "Trade Driver 1 1g"), 1, "the trade: " .. table.concat(s.rider.toasts, " | "))
	eq(s.driver.has("toasts", "+1g from Rider 1"), 1, "the fare: " .. table.concat(s.driver.toasts, " | "))
	eq(s.driver.has("lines", " paid "), 0)
	over(s)
end)

test("v300 one word each: the driver opens no trade: the rider's open page asks for the fare all the same", function()
	local s = booked({ shut = true })
	land(s)
	s.w:advance(20)
	ok(s.r.W.UI.IsShown(), "the window is there")
	ok(#s.r:findText("1g") > 0, "with the sum: " .. T.list(s.r:visibleTexts()))
	eq(s.rider.has("toasts", "You've arrived"), 0)
	over(s)
end)

test("v300 one word each: 'You've arrived' stays where nothing is left to pay, and where the trade was open before", function()
	local w = T.newWorld()
	local r = P.rider(w)
	T.settle(w)
	w:advance(15)
	local said = listen(r)
	local function lands(id, o)
		local n = said.has("toasts", "You've arrived in Ratchet")
		local ride = { id = id, driver = T.ANITA, driverKey = P.key(T.ANITA), dest = "Ratchet", price = FARE, state = "arrived", arrivedAt = 1, at = w.time }
		for k, v in pairs(o) do ride[k] = v end
		r.W.ride = ride
		r.W.Fire("RIDE", ride)
		w:advance(6)
		return said.has("toasts", "You've arrived in Ratchet") - n
	end
	eq(lands("a1", {}), 0, "control: the fare is due")
	eq(lands("a2", { paid = true, paidSoFar = FARE }), 1, "paid before the summon")
	eq(lands("a3", { price = 0, gifted = true }), 1, "a gift")
	eq(lands("a4", { price = 0, guildRide = true }), 1, "a free guild ride")
	eq(lands("a5", { price = 0, crewRide = true }), 1, "a ride among the crew")
	local d = w:addBot(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	Rides.tradeWindow(r)
	w:group({ d.name, r.player.name })
	w:advance(1)
	ok(w:openTrade(d, r), "control: a trade is open")
	eq(lands("a6", {}), 1, "that trade says nothing any more: so the landing does")
	r.W.ride = nil
	T.clean(w)
end)

test("v300 one word each: the chat has the fare when no toast could come, and always what is still due", function()
	local s = booked()
	land(s)
	-- "CLICK THE PORTAL" stays up and gives way to no other toast
	ok(s.w:openTrade(s.d, s.r), "control: the trade opens")
	s.w:advance(1)
	s.w:typeTradeMoney(s.r.player, 0, 40, 0)
	s.w:advance(0.5)
	s.w:tradeAccept(s.r)
	s.w:tradeAccept(s.d)
	s.w:advance(3)
	eq(s.driver.has("lines", "paid 40s: 60s still due."), 1, "too little: said in the chat too: " .. table.concat(s.driver.lines, " | "))
	ok(s.w:openTrade(s.d, s.r), "control: the second trade opens")
	s.w:advance(1)
	s.w:typeTradeMoney(s.r.player, 0, 60, 0)
	s.w:advance(0.5)
	s.w:tradeAccept(s.r)
	ok(s.d.W.UI.Toast(s.d.W.L["CLICK THE PORTAL"], "portal"), "control: the portal's toast is up")
	s.w:tradeAccept(s.d)
	s.w:advance(3)
	eq(s.driver.has("toasts", "+60s from"), 0, "control: the fare's toast had no room")
	eq(s.driver.has("lines", "paid 60s."), 1, "so the chat says it: " .. table.concat(s.driver.lines, " | "))
	over(s)
end)

test("v300 one word each: a tip that lifts the driver a tier: one toast with the sum in it, no card, no line", function()
	local s = booked()
	land(s)
	P.pay(s.w, s.d, s.r, 12000)
	local M = s.d.W.Mod("FX.Moments")
	eq(s.driver.has("toasts", "GLOW UP: you're LIT\n+1g 20s from"), 1, table.concat(s.driver.toasts, " | "))
	eq(s.driver.has("toasts", "Tonight"), 0, "no second toast for the same gold")
	eq(s.driver.has("lines", " paid "), 0, "nor a line")
	for _ = 1, 10 do
		eq(M.GlowRun(), nil, "no card")
		s.w:advance(0.5)
	end
	-- the next tip keeps the tier or lifts it: with "Show my GLOW UP" off the fare has its own toast again
	s.d.W.db.glowMine = false
	local before = #s.driver.toasts
	s.d.W.Fire("DRIVE_PAID", "Dan Miller", 12000, 2000, s.d.W.myKey, true, "t", FARE)
	eq(#s.driver.toasts - before, 1)
	ok(s.driver.toasts[#s.driver.toasts]:find("+1g 20s from Dan. Tonight", 1, true), "the fare's own: " .. s.driver.toasts[#s.driver.toasts])
	over(s)
end)

test("v300 one word each: the gold went to another window of the crew: the driver's GLOW UP still says how much", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	w:advance(20)
	local said = listen(d)
	d.W.Fire("DRIVE_PAID", "Dan Miller", 12000, 2000, "bea jones", false, "t", FARE)
	eq(#said.toasts, 1, "one toast")
	eq(said.toasts[1], "GLOW UP: you're LIT\n+1g 20s from Dan\n2 more tipped rides to GLOWING", said.toasts[1])
	T.clean(w)
end)

test("v300 one word each: gold from somebody who is no rider: the toast, no second line", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	w:addBot("Dan Miller", { spot = P.SPOT, class = "WARRIOR", money = 500000 })
	w:advance(20)
	local said = listen(d)
	local function give(copper)
		ok(w:openTrade(w:player("Dan Miller"), d), "control: the trade opens")
		w:advance(1)
		w:typeTradeMoney(w:player("Dan Miller"), 0, copper / 100, 0)
		w:advance(0.5)
		w:tradeAccept(w:player("Dan Miller"))
		w:tradeAccept(d)
		w:advance(3)
	end
	give(5000)
	eq(said.has("toasts", "+50s from Dan"), 1, table.concat(said.toasts, " | "))
	eq(said.has("lines", "gave you"), 0, table.concat(said.lines, " | "))
	T.clean(w)
end)
