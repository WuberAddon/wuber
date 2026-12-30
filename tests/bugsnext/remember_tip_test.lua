-- Multi-ride and /reload proof for remembering the rider's last tip preset (Wuber/UI/Rider/Pay.lua, Ride.lua).
-- Proves: quick preset (20%), Custom preset (15%, even in Simple mode), No tip (0%), and invalid saved value
-- fallback all pre-select the right button and total on the next ride and across /reload, and nothing is ever
-- paid automatically.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local MIA = "Mia Runner"

local function startRide(w, r, id, fare)
	r.W.ride = {
		id = id, driver = MIA, driverKey = "mia runner",
		dest = "Undercity", price = fare, fare = fare,
		state = "arrived", payee = MIA, payto = "Mia", summoner = MIA,
		at = r.env.GetTime(),
	}
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	r.W.UI.Show("found")
	w:advance(3)
	return r.W.UI.state.screens.found
end

local function endRide(w, r)
	r.W.ride = nil
	r.W.Fire("RIDE")
	r.W.UI.Show("home")
	w:advance(2)
end

test("ui.rider.pay: remembered tip preset stays active across rides, Simple mode, and /reload without auto-paying", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	r.W.SetAdvanced(true)
	r.W.UI.SetTipPct(0)

	-- Track that nothing ever tries to place money in trade automatically
	local setMoneyCalls = 0
	if r.env.C_TradeInfo then
		local orig = r.env.C_TradeInfo.SetTradeMoney
		r.env.C_TradeInfo.SetTradeMoney = function(...)
			setMoneyCalls = setMoneyCalls + 1
			if orig then return orig(...) end
		end
	end

	-- Ride 1: pick 20% quick preset on a 50s fare -> 60s
	local s = startRide(w, r, "tip-r1", 5000)
	ok(s.tipKeys[1].on, "starts at No tip")
	r:clickOn(s.tipKeys[3]) -- 20%
	w:advance(1)
	eq(r.W.db.tipPct, 20, "20% saved in WuberDB")
	eq(r.W.UI.PayTotal(r.W.UI.Ride()), 6000, "ride 1 total 50s + 20% = 60s")
	eq(s.card.big:GetText(), r.W.Money(6000), "ride 1 the page shows 60s")
	ok(not r.W.ride.paid, "ride 1 not paid automatically")
	eq(setMoneyCalls, 0, "no automatic SetTradeMoney call on ride 1")

	-- Ride 2: new ride (80s fare) pre-selects 20% -> 96s
	endRide(w, r)
	s = startRide(w, r, "tip-r2", 8000)
	eq(r.W.UI.TipPct(), 20, "20% remembered on ride 2")
	ok(s.tipKeys[3].on and not s.tipKeys[1].on, "20% button pre-selected on ride 2")
	eq(r.W.UI.PayTotal(r.W.UI.Ride()), 9600, "ride 2 total 80s + 20% = 96s")
	eq(s.card.big:GetText(), r.W.Money(9600), "ride 2 the page shows 96s")

	-- Pick Custom 15% on ride 2, then /reload and switch to Simple mode
	r:clickOn(s.tipKeys[4]) -- Custom
	w:advance(1)
	local stop15
	for _, b in ipairs(s.tipStops) do if b.pct == 15 then stop15 = b end end
	ok(stop15, "15% stop button exists")
	r:clickOn(stop15)
	w:advance(1)
	eq(r.W.db.tipPct, 15, "15% custom saved in WuberDB")

	endRide(w, r)
	r = w:reload(r)
	w:advance(10)
	if r.env.C_TradeInfo then
		local orig = r.env.C_TradeInfo.SetTradeMoney
		r.env.C_TradeInfo.SetTradeMoney = function(...)
			setMoneyCalls = setMoneyCalls + 1
			if orig then return orig(...) end
		end
	end
	r.W.SetAdvanced(false) -- Simple mode: custom tip must still stay visible & active

	-- Ride 3 after /reload in Simple mode (50s fare -> 50s + 8s = 58s)
	s = startRide(w, r, "tip-r3", 5000)
	eq(r.W.UI.TipPct(), 15, "15% persisted across /reload")
	ok(s.tipKeys[4]:IsShown() and s.tipKeys[4].on, "Custom 15% button shown and pre-selected in Simple mode")
	eq(s.tipKeys[4].top:GetText(), "15%", "Custom button shows 15%")
	eq(r.W.UI.PayTotal(r.W.UI.Ride()), 5800, "ride 3 total 50s + 15% rounded up = 58s")
	eq(s.card.big:GetText(), r.W.Money(5800), "ride 3 the page shows 58s")
	ok(not r.W.ride.paid, "ride 3 not paid automatically")

	-- Both sides: switch back to No tip (0%), verify next ride pre-selects 0%
	r:clickOn(s.tipKeys[1])
	w:advance(1)
	eq(r.W.db.tipPct, 0, "0% saved in WuberDB")
	endRide(w, r)
	s = startRide(w, r, "tip-r4", 5000)
	eq(r.W.UI.TipPct(), 0, "0% remembered on ride 4")
	ok(s.tipKeys[1].on and not s.tipKeys[3].on, "No tip pre-selected on ride 4")
	eq(r.W.UI.PayTotal(r.W.UI.Ride()), 5000, "ride 4 total is fare alone (50s)")
	eq(s.card.big:GetText(), r.W.Money(5000), "ride 4 the page shows 50s")

	-- Corrupt/unknown saved tipPct falls back safely to 0% (No tip)
	r.W.db.tipPct = 33
	endRide(w, r)
	s = startRide(w, r, "tip-r5", 5000)
	eq(r.W.UI.TipPct(), 0, "invalid saved tipPct falls back to 0%")
	ok(s.tipKeys[1].on, "No tip active on invalid saved value")
	eq(r.W.UI.PayTotal(r.W.UI.Ride()), 5000, "fare alone on invalid saved value")
	eq(setMoneyCalls, 0, "never placed gold in trade automatically")

	T.clean(w)
end)
