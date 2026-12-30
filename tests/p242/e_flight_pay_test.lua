-- Group E (prep-242): the trade strip after a late arrival (AU24-08).
local T = ...
local test = T.test
local ok, H = T.ok, T.H
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the strip must show whenever a trade is open and the ride has arrived, however late the arrival is noticed
local function stripAfterLateArrival(step)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local MIA = "Mia Runner"
	r.W.ride = { id = "r6", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = "summoning",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA, service = "Mia's Rides" }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	w:addBot(MIA, { spot = "Orgrimmar" })
	H.state[r.env.TradeFrame].shown = true
	ok(w:openTrade(w:player(MIA), r.player), "the driver opens trade")
	for _ = 1, math.floor(1.5 / step + 0.5) do w:advance(step) end
	r.W.ride.state = "arrived"
	r.W.Fire("RIDE")
	w:advance(3)
	local n = #r:findText("Wuber: ")
	T.clean(w)
	return n
end
test("AU24-08 fix: the strip shows when the arrival is noticed after the trade opened (1 s steps)", function()
	ok(stripAfterLateArrival(1) > 0, "strip shown")
end)
-- guard: at 5 s steps the 0.15 s look runs after the arrival, so the base already shows the strip
test("AU24-08 fix: the strip shows when the arrival is noticed after the trade opened (5 s steps)", function()
	ok(stripAfterLateArrival(5) > 0, "strip shown")
end)

-- guard: a RIDE event with no trade open shows no strip (the strip has no job without a trade)
test("AU24-08 guard: no trade open, no strip after a RIDE event", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local MIA = "Mia Runner"
	r.W.ride = { id = "r7", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA, service = "Mia's Rides" }
	r.W.Fire("RIDE")
	w:advance(3)
	ok(#r:findText("Wuber: ") == 0, "no strip without a trade")
	T.clean(w)
end)
