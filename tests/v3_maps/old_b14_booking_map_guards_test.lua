-- Cases taken out of tests/mutation/b14_booking_map_guards_test.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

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
	local regs = {}
	for _, reg in ipairs({ flow:GetRegions() }) do if select(2, reg:GetDrawLayer()) == 1 then regs[#regs + 1] = reg end end -- (each dot has a dark one under it)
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
