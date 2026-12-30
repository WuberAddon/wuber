local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- E3b-04: a line that sends the player to a Settings row names it: "Flight offers" (Riding page). (3.0.0: the row "Tips" is gone.)

test("e3b-04: Bird.Why names Flight offers when birdTip is off", function()
	local w = T.newWorld()
	local c = T.rider(w, T.BOB)
	local W = c.W
	w:advance(5)
	W.db.birdTip = false
	local Bird = W.Mod("UI.Bird")
	eq(Bird.Why(), "Skip the bird: off. Turn Flight offers on in Settings, Riding.", "Bird.Why off line")
	T.clean(w)
end)
