local T = ...
local test, eq = T.test, T.eq
local ANITA = T.ANITA

test("pi282 RemoveSummoner fires SETTINGS summoners like SetSummoners", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	T.settle(w)
	local DR = d.W.Drive

	local fired = 0
	d.W.Listen("SETTINGS", function(what)
		if what == "summoners" then fired = fired + 1 end
	end)

	eq(DR.SetSummoners({ ANITA }), true, "set summoner")
	eq(fired, 1, "SetSummoners fires SETTINGS summoners")

	eq(DR.RemoveSummoner(ANITA), true, "removed summoner")
	eq(fired, 2, "RemoveSummoner fires SETTINGS summoners")

	T.clean(w)
end)
