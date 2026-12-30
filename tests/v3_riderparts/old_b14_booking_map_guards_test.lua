-- Cases taken out of tests/mutation/b14_booking_map_guards_test.lua when version 3 was split up: they look at the screens of the part "riderparts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Booking.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/Booking.lua: Score weighs the time with RATE, 100000 copper an hour
-- guards Wuber/UI/Rider/Booking.lua:64 (cmp <->>=: Score clamps p to 0..1)
test("mutation b14 booking Booking Score weighs with 10g an hour whatever is saved, and clamps knob position", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")

	-- (3.0.0) "My time is worth" is gone: 10g an hour for everybody, never what an older Wuber saved
	local _, benSaved = Booking.Score({ timeSaved = 3600, fare = 0, flightCost = 0 })
	eq(benSaved, 100000, "an hour is 10g")
	W.db.timeValue, W.db.timeValueSet = 360000, true
	_, benSaved = Booking.Score({ timeSaved = 3600, fare = 0, flightCost = 0 })
	eq(benSaved, 100000, "the saved number is not read")

	local pHi = Booking.Score({ timeSaved = 100000, fare = 0, flightCost = 0 })
	eq(pHi, 1, "huge positive benefit clamps p to 1")
	local pLo = Booking.Score({ timeSaved = 0, fare = 10000000, flightCost = 0 })
	eq(pLo, 0, "huge negative benefit clamps p to 0")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Booking.lua:72 (swap or->and: Verdict returns About the same when |benefit| < 1000)
-- guards Wuber/UI/Rider/Booking.lua:74 (cmp >=-><: Verdict includes duration when saved >= 60)
-- guards Wuber/UI/Rider/Booking.lua:80 (if cond negated: Verdict names free crossing when cost <= 0 and fare > 0)
-- guards Wuber/UI/Rider/Booking.lua:83 (if cond negated: Verdict says cheaper when fare > cost > 0)
test("mutation b14 booking Booking Verdict formats same, summon win, free crossing, and cheaper flight", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local Booking = r.W.Mod("UI.Rider.Booking")

	eq(Booking.Verdict({ timeSaved = 120 }, 500), "About the same", "|benefit| < 1000 is About the same")
	eq(Booking.Verdict({ timeSaved = 45 }, 5000), "Summon wins", "saved < 60 omits duration")
	ok(Booking.Verdict({ timeSaved = 120 }, 5000):find("Summon wins by ", 1, true) ~= nil, "saved >= 60 includes duration")
	ok(Booking.Verdict({ timeSaved = 120, flightCost = 0, fare = 5000, crossing = "zeppelin" }, -5000):find("The zeppelin costs nothing", 1, true) ~= nil, "free crossing wording")
	ok(Booking.Verdict({ timeSaved = 120, flightCost = 1000, fare = 5000 }, -5000):find("cheaper", 1, true) ~= nil, "priced flight cheaper wording")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Booking.lua:124 (if cond negated: CrossWord detects crossing or same-continent zeppelin towers)
-- guards Wuber/UI/Rider/Booking.lua:152 (swap and->or: Via falls back to zeppelin for Horde start node)
test("mutation b14 booking Booking CrossWord and Via identify zeppelin and boat crossings", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Undercity" })
	T.settle(w)
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")

	local origRoute = W.FlightRoute
	-- Same continent: Undercity (11) -> Tarren Mill (13) has no crossing
	W.FlightRoute = function() return { 11, 13 } end
	eq(Booking.CrossWord("Tarren Mill", "Undercity"), nil, "same-continent flight has no CrossWord")
	-- Two zeppelin towers on same continent: Undercity (11) -> Grom'gol (20)
	W.FlightRoute = function() return { 11, 20 } end
	eq(Booking.CrossWord("Grom'gol", "Undercity"), "zeppelin", "two zeppelin towers return zeppelin")

	-- Via fallback to Horde start node when CrossWord and TravelSaved give no word
	local origCost = W.FlightCost
	local origPair = W.FLY.Pair
	local origTravel = W.TravelSaved
	W.FlightRoute = function() return nil end
	W.FlightCost = function() return nil end
	W.TravelSaved = function() return nil end
	local hId, aId, kId
	for id, n in pairs(W.TAXI.nodes) do
		if n[2] == 0 and n[5] == "H" and not hId then hId = id end
		if n[2] == 0 and n[5] == "A" and not aId then aId = id end
		if n[2] == 1 and not kId then kId = id end
	end
	W.FLY.Pair = function() return kId, hId end
	eq(Booking.Via("Orgrimmar"), "zeppelin", "Horde start node falls back to zeppelin")
	W.FLY.Pair = function() return kId, aId end
	eq(Booking.Via("Orgrimmar"), "boat", "Alliance start node falls back to boat")

	W.FlightRoute = origRoute
	W.FlightCost = origCost
	W.FLY.Pair = origPair
	W.TravelSaved = origTravel
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Booking.lua:168 (local value -> nil: DialInfo sets flyAbout=false only for measured non-est time)
-- guards Wuber/UI/Rider/Booking.lua:181 (cmp ~=->==: DialInfo zeroes flightCost on crossing unless via == boat)
test("mutation b14 booking Booking DialInfo computes flyAbout and zeroes non-boat crossing cost", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Undercity" })
	T.settle(w)
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")

	local origTravel = W.TravelSaved
	local origFT = W.FlightTime
	local origFC = W.FlightCost
	local origUI_FC = W.UI.FlightCostTo

	W.TravelSaved = function() return 180, "direct", true end
	W.FlightTime = function() return 180, "own" end
	W.UI.FlightCostTo = function() return 500 end
	local info1 = Booking.DialInfo({ dest = "Tarren Mill", price = 5000, queue = 0 }, 5000)
	eq(info1.flyAbout, false, "measured own time has flyAbout = false")

	W.TravelSaved = function() return 240, "by zeppelin", false end
	W.FlightTime = function() return 240, "est" end
	W.FlightCost = function() return 500, "est", nil, "zeppelin" end
	local info2 = Booking.DialInfo({ dest = "Orgrimmar", price = 5000, queue = 0 }, 5000)
	eq(info2.flyAbout, true, "estimated time has flyAbout = true")
	eq(info2.flightCost, 0, "zeppelin crossing zeroes flightCost")

	W.TravelSaved = origTravel
	W.FlightTime = origFT
	W.FlightCost = origFC
	W.UI.FlightCostTo = origUI_FC
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Booking.lua:359 (cmp >-><=: Dial Set shows net difference when fare > flightCost)
test("mutation b14 booking Booking Dial Set shows net cost when fare exceeds flightCost", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")

	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(400, 300)
	local dial = Booking.Dial(host, 360, 96)
	dial:Set({
		dest = "Tarren Mill", flySecs = 180, flyAbout = false,
		flightCost = 1000, fare = 5000, waitKnown = false, timeSaved = 150,
	})
	local txt = dial.summonText:GetText() or ""
	ok(txt:find("net", 1, true) ~= nil, "summonText shows net when fare > flightCost")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Booking.lua:413 (swap and->or: RouteFrom skips zone-kind DestHere and Unknown ZoneHere)
-- guards Wuber/UI/Rider/Booking.lua:481 (local value -> nil: RouteHeader drops via tag below on narrow width)
test("mutation b14 booking Booking RouteFrom and RouteHeader handle zone fallback and narrow via drop", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Undercity" })
	T.settle(w)
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")

	local origDH, origZH = W.DestHere, W.ZoneHere
	W.DestHere = function() return nil, { name = "Tirisfal Glades", kind = "zone" } end
	W.ZoneHere = function() return "Tirisfal" end
	eq(Booking.RouteFrom(), "Tirisfal", "zone-kind DestHere falls back to ZoneHere")
	W.ZoneHere = function() return "Unknown" end
	eq(Booking.RouteFrom(), "Here", "Unknown ZoneHere falls back to Here")
	W.DestHere, W.ZoneHere = origDH, origZH

	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(320, 400)
	local hdr = Booking.RouteHeader(parent, 300)
	hdr:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -8) -- inside HEAD_ROW (< 44)
	hdr:SetMaxWidth(300)
	hdr:Set("Stranglethorn Vale", "Eastern Plaguelands", "zeppelin")
	ok(hdr:GetWidth() <= 320 - 16 - 150 + 2, "header in HEAD_ROW clamps maxW away from right-side buttons")

	local narrow = Booking.RouteHeader(parent, 180)
	narrow:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -80)
	narrow:Set("Undercity", "Orgrimmar", "zeppelin")
	eq(narrow.viaBelow, true, "narrow header drops via tag to its own row")
	T.clean(w)
end)
