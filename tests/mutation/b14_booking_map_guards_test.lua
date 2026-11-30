-- Guard tests for Wuber/UI/Rider/Booking.lua, Wuber/UI/Rider/SeaRoute.lua, Wuber/UI/Map/Route.lua, and Wuber/UI/Map/Base.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Booking.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/Booking.lua:61 (local value -> nil: Score uses info.rate, else W.db.timeValue, else 100000)
-- guards Wuber/UI/Rider/Booking.lua:64 (cmp <->>=: Score clamps p to 0..1)
test("mutation b14 booking Booking Score uses saved timeValue and clamps knob position", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Booking = W.Mod("UI.Rider.Booking")

	W.db.timeValue = 360000 -- 100g/h = 100c/s
	local _, benSaved = Booking.Score({ timeSaved = 100, fare = 0, flightCost = 0 })
	eq(benSaved, 10000, "Score uses W.db.timeValue when info.rate is nil")

	local pHi = Booking.Score({ timeSaved = 100000, fare = 0, flightCost = 0, rate = 1000000 })
	eq(pHi, 1, "huge positive benefit clamps p to 1")
	local pLo = Booking.Score({ timeSaved = 0, fare = 10000000, flightCost = 0, rate = 100000 })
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

---------------------------------------------------------------------------
-- Wuber/UI/Rider/SeaRoute.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/SeaRoute.lua:30 (local value -> nil: Split ignores same-continent boat/zeppelin and flight legs)
-- guards Wuber/UI/Rider/SeaRoute.lua:34 (drop statement: Split sets word to zeppelin vs boat)
test("mutation b14 booking SeaRoute Split requires cross-continent sea leg and sets crossing word", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local SR = r.W.Mod("UI.Rider.SeaRoute")

	local sameCont = SR.Split({
		{ kind = "boat", cont = 0, to = 0, pts = { 0, 0, 10, 10 } },
		{ kind = "flight", cont = 0, to = 1, pts = { 10, 10, 20, 20 } },
	}, 0)
	eq(sameCont.cross, nil, "same-continent boat and flight legs do not count as crossing")
	eq(#sameCont.mine, 2, "both legs remain in mine")

	local zepp = SR.Split({
		{ kind = "flight", cont = 0, to = 0, pts = { 10, 20, 50, 40 } },
		{ kind = "zeppelin", cont = 0, to = 1, pts = { 50, 40, 100, 40 } },
		{ kind = "flight", cont = 1, to = 1, pts = { 200, 40, 250, 60 } },
	}, 0)
	eq(zepp.word, "zeppelin", "zeppelin crossing sets word='zeppelin'")
	eq(#zepp.other, 1, "post-crossing leg goes to other")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/SeaRoute.lua:66 (local value -> nil: Arrow uses cut edge ex when >= GAP away)
test("mutation b14 booking SeaRoute Arrow starts from last mine point and ends at cut edge", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local SR = r.W.Mod("UI.Rider.SeaRoute")

	local split = SR.Split({
		{ kind = "flight", cont = 0, to = 0, pts = { 10, 20, 80, 55 } },
		{ kind = "boat", cont = 0, to = 1, pts = { 30, 30, 120, 30 } },
	}, 0)
	local spec = SR.Arrow(split, 140)
	eq(spec.x1, 80, "Arrow starts at lastPoint x of mine")
	eq(spec.y1, 55, "Arrow starts at lastPoint y of mine")
	eq(spec.x2, 140, "Arrow ends at cut edge ex")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/SeaRoute.lua:124 (if cond negated: Draw uses spec.labelY when provided)
test("mutation b14 booking SeaRoute Draw honors spec.labelY when set", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local SR = r.W.Mod("UI.Rider.SeaRoute")

	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(300, 200)
	local spec = { x1 = 40, y1 = 50, x2 = 100, y2 = 50, dir = 1, kind = "boat", label = "continues by boat",
		labelY = 92, head = { 94, 47, 100, 50, 94, 53 } }
	local drawn = SR.Draw(parent, spec)
	local _, _, _, _, oy = drawn.label:GetPoint(1)
	eq(oy, -92, "label uses -spec.labelY")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Map/Route.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Map/Route.lua:113 (swap or->and: RouteDraw hides route shorter than gapPx)
test("mutation b14 booking Map Route hides route when too short or outside clip", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local M = r.W.Map

	local panel = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	panel:SetSize(200, 200)
	-- Too short: 2px < GAP (16px)
	local h1 = M.RouteOnPanel(panel, { 0.5, 0.5 }, { 0.51, 0.5 })
	ok(h1 and not h1.frame:IsShown(), "route shorter than gap is hidden")

	-- Horizontal line outside rect (y = 1.5 > 1)
	local h2 = M.RouteOnPanel(panel, { 0.1, 1.5 }, { 0.9, 1.5 })
	ok(h2 and not h2.frame:IsShown(), "horizontal line outside panel rect is hidden")
	T.clean(w)
end)

-- guards Wuber/UI/Map/Route.lua:138 (cmp ==->~=: RouteDraw fades first two dots)
-- guards Wuber/UI/Map/Route.lua:170 (swap and->or: RouteDraw skips anim:Play when ReduceMotion is on)
test("mutation b14 booking Map Route caps dots at MAX_DOTS, fades first dots, and obeys ReduceMotion", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local M = W.Map

	local panel = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	panel:SetSize(2000, 2000) -- 2000px / 16px > 40 MAX_DOTS
	local origRM = W.Theme.ReduceMotion
	W.Theme.ReduceMotion = function() return true end

	local h = M.RouteOnPanel(panel, { 0.05, 0.5 }, { 0.95, 0.5 }, { alpha = 1 })
	ok(h and h.frame:IsShown(), "long route is shown")
	local flow = h.frame:GetChildren()
	local regs = { flow:GetRegions() }
	local shown = 0
	for _, reg in ipairs(regs) do
		if reg:IsShown() then shown = shown + 1 end
	end
	eq(shown, 40, "dots capped at MAX_DOTS (40)")
	local _, _, _, a1 = regs[1]:GetVertexColor()
	ok(math.abs(a1 - 0.3) < 0.05, "first dot fades in at alpha * 0.3")
	local ag = flow:GetAnimationGroups()
	ok(not ag:IsPlaying(), "ReduceMotion keeps animation stopped")

	W.Theme.ReduceMotion = function() return false end
	local panel2 = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	panel2:SetSize(200, 200)
	local h2 = M.RouteOnPanel(panel2, { 0.1, 0.5 }, { 0.9, 0.5 }, { alpha = 1 })
	local flow2 = h2.frame:GetChildren()
	local ag2 = flow2:GetAnimationGroups()
	ok(ag2:IsPlaying(), "animation plays when ReduceMotion is false")

	W.Theme.ReduceMotion = origRM
	T.clean(w)
end)

-- guards Wuber/UI/Map/Route.lua:148 (if cond negated: UpdateRoute hides destination ring when off-screen)
test("mutation b14 booking Map Route hides destination ring when destination is outside ViewRect", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Undercity" })
	T.settle(w)
	local W = r.W
	local RouteMod = W.Mod("UI.Map.Route")

	W.ride = { id = "r1", state = "accepted", dest = "UnknownOutpost", driverKey = "d1" }
	W.drivers = { d1 = { key = "d1", name = "D1", mapID = 1411, x = 2.0, y = 2.0 } }
	r.env.WorldMapFrame:SetMapID(1411)
	r.env.WorldMapFrame:Show()
	local origMP = W.MyPosition
	W.MyPosition = function() return 1411, 0.5, 0.5 end
	local origW = W.WorldPos
	W.WorldPos = function() return 1, 0, 0 end

	RouteMod.UpdateRoute()
	local child = r.env.WorldMapFrame.ScrollContainer.Child
	local holder = child:GetChildren()
	local glow, ring = holder:GetRegions()
	ok(holder:IsShown(), "route holder is shown")
	ok(not ring:IsShown(), "destination ring hidden when bx,by outside ViewRect")

	W.MyPosition, W.WorldPos = origMP, origW
	T.clean(w)
end)

-- guards Wuber/UI/Map/Route.lua:205 (if cond negated: RouteEnds uses driver spot only on place map)
test("mutation b14 booking Map Route UpdateRoute hides cross-continent route and uses driver spot on same map", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Undercity" })
	T.settle(w)
	local W = r.W
	local RouteMod = W.Mod("UI.Map.Route")

	-- Tarren Mill is on 1424; driver d1 is on 1420 -> RouteEnds must use place (1424) not driver (1420)
	W.ride = { id = "r2", state = "accepted", dest = "Tarren Mill", driverKey = "d1" }
	W.drivers = { d1 = { key = "d1", name = "D1", mapID = 1420, x = 0.6, y = 0.4 } }
	r.env.WorldMapFrame:SetMapID(1424)
	r.env.WorldMapFrame:Show()
	local origMP = W.MyPosition
	W.MyPosition = function() return 1424, 0.1, 0.1 end
	local origW = W.WorldPos
	W.WorldPos = function(m)
		if m == 1420 or m == 1424 then return 0, 100, 100 end
		return 1, 200, 200
	end
	RouteMod.UpdateRoute()
	local child = r.env.WorldMapFrame.ScrollContainer.Child
	local holder = child:GetChildren()
	ok(holder and holder:IsShown(), "same-continent route shows")
	local _, ring = holder:GetRegions()
	ok(ring:IsShown(), "destination ring shown at Tarren Mill on 1424 (not off-map driver 1420)")

	-- Move rider to Kalimdor (cont 1) -> cross-continent hides route
	W.MyPosition = function() return 1411, 0.5, 0.5 end
	RouteMod.UpdateRoute()
	ok(not holder:IsShown(), "cross-continent route is hidden")

	W.MyPosition, W.WorldPos = origMP, origW
	T.clean(w)
end)

-- guards Wuber/UI/Map/Route.lua:310 (if cond negated: RouteOnPanel hides existing route on invalid XY)
-- guards Wuber/UI/Map/Route.lua:322 (local value -> nil: RouteOnPanel caps frame level at 9000)
test("mutation b14 booking Map Route RouteOnPanel hides on invalid XY and caps frame level at 9000", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local M = r.W.Map

	local panel = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	panel:SetSize(200, 200)
	panel:SetFrameLevel(8995)
	local h = M.RouteOnPanel(panel, { 0.1, 0.5 }, { 0.9, 0.5 }, { level = 50 })
	ok(h and h.frame:IsShown(), "valid RouteOnPanel shows")
	eq(h.frame:GetFrameLevel(), 9000, "frame level capped at 9000")

	M.RouteOnPanel(panel, nil, { 0.9, 0.5 })
	ok(not h.frame:IsShown(), "nil fromXY hides existing route")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Map/Base.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Map/Base.lua:212 (return -> nil: PinsOn returns true by default and false when mapPins==false)
-- guards Wuber/UI/Map/Base.lua:221 (swap and->or: OM requires api.major == 1)
-- guards Wuber/UI/Map/Base.lua:228 (swap and->or: OMHas checks api.version >= version)
test("mutation b14 booking Map Base PinsOn and OpenMap version checks", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local BaseMod = W.Mod("UI.Map.Base")

	eq(BaseMod.PinsOn(), true, "PinsOn true by default")
	W.db.mapPins = false
	eq(BaseMod.PinsOn(), false, "PinsOn false when mapPins is false")

	local origOM = r.env.OpenMapAPI
	r.env.OpenMapAPI = { major = 2, version = 5, IsStitched = function() return true end }
	eq(BaseMod.OM(), nil, "OM rejects major ~= 1")
	r.env.OpenMapAPI = { major = 1, version = 1, ArtTopLevel = function() end }
	eq(BaseMod.OMHas("ArtTopLevel", 2), nil, "OMHas rejects version < required")
	r.env.OpenMapAPI.version = 2
	ok(BaseMod.OMHas("ArtTopLevel", 2) ~= nil, "OMHas accepts version >= required")
	r.env.OpenMapAPI = origOM
	T.clean(w)
end)

-- guards Wuber/UI/Map/Base.lua:309 (swap or->and: MapXY returns nil across continents)
-- guards Wuber/UI/Map/Base.lua:322 (swap or->and: BlizzardPos returns nil outside 0..1)
test("mutation b14 booking Map Base MapXY rejects cross-continent and BlizzardPos rejects out-of-bounds", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local BaseMod = W.Mod("UI.Map.Base")

	local origW = W.WorldPos
	W.WorldPos = function(m)
		if m == 1411 or m == 1412 then return 1, 100, 100 end
		return 0, 200, 200
	end
	eq(BaseMod.MapXY(1411, 0.5, 0.5, 1420), nil, "MapXY returns nil across continents")
	ok(BaseMod.MapXY(1411, 0.5, 0.5, 1412) ~= nil, "MapXY returns coords on same continent")
	eq(BaseMod.BlizzardPos(1411, 0.5, 0.5, 1420), nil, "BlizzardPos returns nil when MapXY is nil")
	eq(BaseMod.BlizzardPos(1411, 1.2, 0.5, 1411), nil, "BlizzardPos returns nil when x > 1")
	eq(BaseMod.BlizzardPos(1411, 0.5, -0.1, 1411), nil, "BlizzardPos returns nil when y < 0")
	W.WorldPos = origW
	T.clean(w)
end)

-- guards Wuber/UI/Map/Base.lua:354 (swap and->or: Drivers filters out hidden drivers)
test("mutation b14 booking Map Base Drivers filters out hidden drivers", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local BaseMod = W.Mod("UI.Map.Base")

	local origDS = W.DriversSorted
	W.DriversSorted = nil
	W.drivers = {
		d1 = { key = "d1", name = "D1", state = "open", price = 5000 },
		d2 = { key = "d2", name = "D2", state = "open", price = 5000 },
	}
	W.db.hidden = { d2 = true }
	local list = BaseMod.Drivers()
	eq(#list, 1, "hidden driver filtered out")
	eq(list[1].key, "d1", "visible driver kept")
	W.DriversSorted = origDS
	T.clean(w)
end)

-- guards Wuber/UI/Map/Base.lua:391 (drop statement: PriceRanks sorts prices ascending)
-- guards Wuber/UI/Map/Base.lua:409 (swap or->and: Prominence returns 0.7 for single open driver)
-- guards Wuber/UI/Map/Base.lua:410 (return -> nil: Prominence ranks cheaper open drivers higher)
test("mutation b14 booking Map Base PriceRanks and Prominence rank cheaper open drivers higher", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local BaseMod = W.Mod("UI.Map.Base")

	local origProm = W.Prominence
	W.Prominence = nil
	local dCheap = { key = "c", name = "Cheap", state = "open", price = 2000 }
	local dPricy = { key = "p", name = "Pricy", state = "open", price = 9000 }
	local rank1, n1 = BaseMod.PriceRanks({ dCheap })
	eq(BaseMod.Prominence(dCheap, rank1, n1), 0.7, "single open driver gets 0.7")

	local rank2, n2 = BaseMod.PriceRanks({ dPricy, dCheap })
	local gCheap = BaseMod.Prominence(dCheap, rank2, n2)
	local gPricy = BaseMod.Prominence(dPricy, rank2, n2)
	ok(gCheap > gPricy, "cheaper driver has higher prominence than pricier driver")
	W.Prominence = origProm
	T.clean(w)
end)

-- guards Wuber/UI/Map/Base.lua:435 (swap and->or: BadgeInfo prefixes bare texture names with Media path)
test("mutation b14 booking Map Base BadgeInfo prefixes bare texture names", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local BaseMod = W.Mod("UI.Map.Base")

	local origB = W.BADGES
	W.BADGES = {
		bare = { name = "Bare", tex = "badge_skull" },
		full = { name = "Full", tex = "Interface\\Icons\\INV_Misc_Coin_01" },
	}
	local b1 = BaseMod.BadgeInfo("bare")
	eq(b1.tex, "Interface\\AddOns\\Wuber\\Media\\badge_skull", "bare texture gets Media prefix")
	local b2 = BaseMod.BadgeInfo("full")
	eq(b2.tex, "Interface\\Icons\\INV_Misc_Coin_01", "full path kept as-is")
	W.BADGES = origB
	T.clean(w)
end)

-- guards Wuber/UI/Map/Base.lua:144 (swap or->and: TopClickable picks highest strata/level)
-- guards Wuber/UI/Map/Base.lua:168 (local value -> nil: ClickOver fires up only when pressed and released on same frame)
test("mutation b14 booking Map Base ClickOver picks topmost frame and requires matching press/release", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local BaseMod = W.Mod("UI.Map.Base")

	local fLo = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	fLo:SetFrameStrata("MEDIUM"); fLo:SetFrameLevel(5); fLo:Show()
	fLo.IsMouseOver = function() return true end
	local fHi = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	fHi:SetFrameStrata("HIGH"); fHi:SetFrameLevel(5); fHi:Show()
	fHi.IsMouseOver = function() return true end

	local gotLo, gotHi = 0, 0
	BaseMod.ClickOver(fLo, function() gotLo = gotLo + 1 end)
	BaseMod.ClickOver(fHi, function() gotHi = gotHi + 1 end)

	r:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	r:fire("GLOBAL_MOUSE_UP", "LeftButton")
	eq(gotHi, 1, "topmost frame receives click")
	eq(gotLo, 0, "lower frame does not receive click")

	-- Press on fHi, then hide fHi before release -> fLo must not get the up event
	r:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	fHi:Hide()
	r:fire("GLOBAL_MOUSE_UP", "LeftButton")
	eq(gotHi, 1, "hidden fHi did not get up")
	eq(gotLo, 0, "mismatched release on fLo ignored")
	T.clean(w)
end)
