local T = ...
local test, eq = T.test, T.eq

test("v292 pi FX.Moments: thanks card does not play if combat lasted over a minute", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	local FX = W.FX
	local inCombat = true
	local origCombat = W.InCombat
	W.InCombat = function() return inCombat end
	local played = 0
	local origPlay = FX.PlayThanks
	FX.PlayThanks = function(...)
		played = played + 1
		return origPlay(...)
	end

	-- Ride finishes while rider is in combat: thanks waits for combat to end
	local r1 = { id = "r-long-combat", state = "done", arrivedAt = 1, driver = "Testchar", price = 50000 }
	W.ride = r1
	FX.OnRide(r1)
	eq(played, 0, "does not play during combat")

	-- Combat lasts 90 seconds (> 60 s cap), then ends
	w:advance(90)
	inCombat = false
	c:fire("PLAYER_REGEN_ENABLED")
	w:advance(1)
	eq(played, 0, "dropped after waiting over 60 s in combat")

	-- Control: combat under 60 s still plays thanks once combat ends
	inCombat = true
	local r2 = { id = "r-short-combat", state = "done", arrivedAt = 1, driver = "Testchar", price = 50000 }
	W.ride = r2
	FX.OnRide(r2)
	eq(played, 0, "waits during short combat")
	w:advance(20)
	inCombat = false
	c:fire("PLAYER_REGEN_ENABLED")
	w:advance(1)
	eq(played, 1, "plays after combat under 60 s")

	FX.PlayThanks = origPlay
	W.InCombat = origCombat
	T.clean(w)
end)
