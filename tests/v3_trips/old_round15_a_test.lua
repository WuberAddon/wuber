-- Cases taken out of tests/round15_a.lua when version 3 was split up: they look at the screens of the part "trips" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

test("r15 a: unforgeable - a beacon, a saved field or a service name claiming Pioneer gives no badge anywhere", function()
	local saved = { Wuber = { pioneer = true, pioneers = { ["bob stone"] = "driver" },
		PIONEERS = { riders = { ["EU-PvE"] = { TESTCHAR } }, drivers = { ["EU-PvE"] = { "Bob Stone" } } } } }
	local w = T.newWorld()
	local d = T.driver(w, BOB, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { saved = saved })
	T.settle(w)
	T.goOnline(d)
	-- another driver's beacon with every extra field saying pioneer
	w:inject(T.CAL, "D~1~Ratchet~1413~500~500~5000~Pioneer Driver~open~1~0~~2.3.0~pioneer~P~driver~1~~P~1", "CHANNEL")
	w:advance(1)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	for key, c in pairs(r.W.UI.state.cards) do ok(not (c.pioneer and c.pioneer:IsShown()), "no badge on " .. key .. "'s card") end
	eq(r.W.PioneerKind(BOB), nil) eq(r.W.PioneerKind(T.CAL), nil) eq(r.W.PioneerKind(TESTCHAR), nil)
	r.W.UI.Show("trips")
	w:advance(2)
	eq(r.W.UI.trips.level.pioneer, nil, "no badge on Trips")
	r.W.UI.OpenSettings("window")
	w:advance(1)
	eq(r.W.UI.settings.credits, nil, "no credits")
	T.clean(w)
end)
