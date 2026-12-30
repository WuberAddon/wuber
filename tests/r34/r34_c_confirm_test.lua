local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
test("r34 c: the rider-level chip on the waiting screen takes the mouse so its tooltip shows", function()
	local w = T.newWorld()
	local d = T.driver(w, "Anita Lift")
	local r = T.rider(w)
	T.settle(w)
	T.goOnline(d)
	r.W.Tier = function() return 2 end -- a Silver rider
	r.W.RequestRide("anita lift")
	w:advance(0.5)
	r.W.ride.state = "requesting"
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.RefreshNow()
	local chip = r.W.UI.state.screens.finding.tier
	ok(chip and H.visible(chip), "control: the Silver rider chip shows on the waiting screen. Visible: " .. T.list(r:visibleTexts()):sub(1, 300))
	ok(chip.wuberTip and chip.wuberTip.title == "Your rider level", "control: the chip carries the 'Your rider level' tooltip")
	ok(chip:IsMouseEnabled(), "the chip has a 'Your rider level' tooltip but its frame takes no mouse (no EnableMouse), so in the game hovering it never shows the tip")
	T.clean(w)
end)
local MIA = "mia runner"
local FARE = 15000
local function open(w, grouped)
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	local W = r.W
	W.db.coach = true
	-- (3.0.0) an hour is weighed at 10g for everybody (UI/Rider/Booking.lua, RATE), so the fare decides: at 50s this short trip is worth
	-- the summon as much as the flight ("About the same"), at 1g 50s flying is the pick, whose verdict ("Flying is ... cheaper, ...
	-- slower") is the long one that wraps
	W.drivers = W.drivers or {}
	W.drivers[MIA] = { name = "Mia Runner", key = MIA, dest = "Ratchet", price = FARE, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), summoner = "Mia Runner" }
	if grouped then
		w:addBot("Bob Lee", { spot = "Orgrimmar" })
		w:invite(r, "Bob Lee") w:advance(3)
		W.Fire("DRIVERS")
	end
	W.UI.Show("confirm", MIA)
	w:advance(3)
	return r, W
end
-- (the words wrap as in the game)
local function inRealWords(fn) return function() dofile(T.dir .. "/v3_riderparts/realwords.lua")(T, fn) end end
test("r34 c: folded booking card, wrapped verdict: the how-you-pay row stays, and a group warning keeps the price and gives the way out", inRealWords(function()
	local w = T.newWorld()
	local r, W = open(w, false)
	ok(#r:findText("Pay 1g 50s when you land") > 0, "control: without a group the card says 'Pay 1g 50s when you land'")
	local said = W.UI.state.screens.confirm.dial.verdict
	ok(said.wuberMeasure.height > said.wuberPx * 2, "control: the dial's verdict wraps onto a second line: " .. said.wuberText)
	local w2 = T.newWorld()
	local r2, W2 = open(w2, true)
	ok(#r2:findText("You're in a group") > 0, "control: the group warning shows")
	-- (3.0.0: nobody can ask from a group, so the way out of it stands where the payment did; the price stays beside the driver)
	ok(r2:button("Leave group"), "with the way out of it")
	ok(#r2:findText("1g 50s") > 0 and H.visible(W2.UI.state.screens.confirm.dial), "the price and the wrapped verdict stay")
	T.clean(w2)
end))
-- (3.0.0) the squeeze asks how tall the short card gets: it needs more beyond 62 than beyond 88, and the row went for ordinary fares
test("r34 c: folded, an ordinary fare whose verdict wraps keeps the how-you-pay row beside About this driver's squeeze", inRealWords(function()
	for _, fare in ipairs({ { 32500, "3g 25s", 100000, 540, 2350 }, { 90050, "9g 50c", 20000, 1500, 4550 }, { 90000, "9g", 100000, 540, 2350 } }) do
		local w = T.newWorld()
		local r, W = open(w, false)
		W.TIMEGOLD_ON = false
		W.SetAdvanced(true)
		W.db.timeValue = fare[3]
		W.TravelSaved = function() return fare[4], "same continent" end
		W.FlightTime = function() return fare[4], "est" end
		W.FlightCost = function() return fare[5], true, 1 end
		local d = W.drivers[MIA]
		d.price, d.queue, d.crew, d.avgSummon = fare[1], 0, 3, 45
		W.Fire("DRIVERS") W.UI.RefreshNow() w:advance(2)
		local dial, words = W.UI.state.screens.confirm.dial, "Pay " .. fare[2] .. " when you land"
		ok(H.visible(dial) and dial.verdict.wuberMeasure.height > dial.verdict.wuberPx * 2, "control: the verdict wraps: " .. tostring(dial.verdict.wuberText))
		ok(#r:findText(words) > 0, "'" .. words .. "' is hidden. Visible: " .. T.list(r:visibleTexts()):sub(1, 700))
		T.clean(w)
	end
end))
