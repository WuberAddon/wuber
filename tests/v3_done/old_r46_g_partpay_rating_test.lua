-- Cases taken out of tests/r46/r46_g_partpay_rating_test.lua when version 3 was split up: they look at the screens of the part "done" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local MIA = "Mia Runner"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function ride(state, extra)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local rd = { id = "r46", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = "Bea Jones", payto = "Bea", summoner = "Bea Jones", service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do rd[k] = v end
	r.W.ride = rd
	r.W.db.tipPct = 10
	r.W.Fire("RIDE")
	return w, r
end

test("r46 g: the star tooltip says the driver is told the stars", function()
	local w, r = ride("done", { paid = 6000 })
	r.W.UI.Toggle(true) w:advance(2)
	r.W.UI.Show("done") w:advance(3)
	local st = r.W.UI.state.screens.done.stars[2]
	eq(st.wuberTip.text, "Rate your ride. Your driver is told the stars. You see your ratings in Trips.")
	T.clean(w)
end)
