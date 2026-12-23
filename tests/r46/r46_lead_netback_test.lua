local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- (3.0.0) a side's time and its price are two labels now: read together, "9 min · costing 23s"
local function said(time, cost) return cost:IsShown() and time.wuberText .. " · " .. cost.wuberText or time.wuberText end

-- Round 46 lead (found in the transcript review of HUNT-39): once the summon side of the Fly or summon dial
-- may wrap, a side that wrapped for one driver was measured at its full size for the next, so "(net 27s)"
-- stepped aside for a busy driver although it fits there once shrunk. The side goes back to one line
-- before its new words.
test("r46 lead: the unfolded dial keeps (net 27s) for a busy driver after a ready driver's summon side wrapped", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local Mod = W.Mod("UI.Rider.Booking")
	W.TravelSaved = function() return 540 end
	W.FlightCost = function() return 2300, 1 end
	local dial = Mod.Dial(r.env.UIParent, 324, 88)
	dial:SetPoint("CENTER", r.env.UIParent, "CENTER")
	dial:SetSize(324, 120)
	local busy, ready = { dest = "Undercity", price = 5000, queue = 3 }, { dest = "Undercity", price = 5000, queue = 0 }
	dial:Set(Mod.DialInfo(busy, 5000))
	eq(said(dial.summonText, dial.sumCost), "50s (net 27s)", "a busy driver on a fresh dial: the net shows")
	dial:Set(Mod.DialInfo(ready, 5000))
	eq(said(dial.summonText, dial.sumCost), "30 sec · costing 50s (net 27s)", "a ready driver: the wait, and the net under it")
	ok(not H.truncation(dial.sumCost), "ready: the price is not cut")
	ok(not H.truncation(dial.summonText), "ready: not cut")
	dial:Set(Mod.DialInfo(busy, 5000))
	eq(said(dial.summonText, dial.sumCost), "50s (net 27s)", "the busy driver again: the net is back")
	ok(not H.truncation(dial.summonText) and not H.truncation(dial.sumCost), "busy again: not cut")
	-- (3.0.0) and on a card so narrow that the ready driver's price has no room for its net
	dial:Fit(245)
	dial:Set(Mod.DialInfo(ready, 5000))
	eq(dial.sumCost.wuberText, "costing 50s", "narrow, a ready driver: the net steps aside")
	dial:Fit(324)
	eq(dial.sumCost.wuberText, "costing 50s (net 27s)", "wide again: the net is back for the same driver")
	dial:Fit(245)
	dial:Set(Mod.DialInfo(busy, 5000))
	eq(said(dial.summonText, dial.sumCost), "50s (net 27s)", "narrow, the busy driver after him: the net fits and shows")
	T.clean(w)
end)
