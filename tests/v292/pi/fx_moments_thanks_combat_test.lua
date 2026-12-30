local T = ...
local test, eq = T.test, T.eq

-- (until 3.0.0 a card of thanks waited for the end of a fight, up to a minute)
test("v292 pi FX.Moments: no thanks card comes after a fight, a short or a long one", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	local origCombat, inCombat = W.InCombat, false
	W.InCombat = function() return inCombat end
	for _, secs in ipairs({ 20, 90 }) do
		inCombat = true
		local r = { id = "r-combat-" .. secs, state = "done", arrivedAt = 1, driver = "Testchar", price = 50000 }
		W.ride = r
		W.FX.OnRide(r)
		w:advance(secs)
		inCombat = false
		c:fire("PLAYER_REGEN_ENABLED")
		w:advance(1)
		eq(#c:findText("Thanks for riding"), 0, "a fight of " .. secs .. " s: nothing")
	end
	W.InCombat = origCombat
	W.ride = nil
	T.clean(w)
end)
