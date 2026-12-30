-- Cases taken out of tests/mutation/b6_maps_crew_screens_state_guards_test.lua when version 3 was split up: they look at the screens of the part "world" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	return w, c
end

---------------------------------------------------------------------------
-- Wuber/UI/Rider/SeaRoute.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/SeaRoute.lua:31 (if cond negated: Split fails to separate legs at sea crossing on cont)
test("mutation b6 maps: SeaRoute.Split splits mine cross and other at sea leg on cont", function()
	local w, c = setupClient()
	local SR = c.W.Mod("UI.Rider.SeaRoute")
	local legs = {
		{ cont = 1, to = 1, kind = "flight", pts = { 10, 10, 20, 20 } },
		{ cont = 1, to = 0, kind = "zeppelin", pts = { 20, 20, 100, 20 } },
		{ cont = 0, to = 0, kind = "flight", pts = { 100, 20, 150, 40 } },
	}
	local sp = SR.Split(legs, 1)
	eq(#sp.mine, 1, "one leg before crossing")
	eq(sp.cross, legs[2], "zeppelin leg is the crossing")
	eq(sp.word, "zeppelin", "word is zeppelin")
	eq(#sp.other, 1, "one leg after crossing")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/SeaRoute.lua:57 (cmp ~=->==: Arrow returns table when split.cross is nil)
test("mutation b6 maps: SeaRoute.Arrow returns nil when there is no crossing", function()
	local w, c = setupClient()
	local SR = c.W.Mod("UI.Rider.SeaRoute")
	eq(SR.Arrow({ mine = {}, other = {}, cross = nil }, 100), nil, "nil when cross is nil")
	eq(SR.Arrow(nil, 100), nil, "nil when split is nil")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/SeaRoute.lua:67 (cmp <->>=: Arrow skips minimum GAP when edge is close to start)
test("mutation b6 maps: SeaRoute.Arrow enforces minimum GAP length", function()
	local w, c = setupClient()
	local SR = c.W.Mod("UI.Rider.SeaRoute")
	local sp = {
		mine = { { pts = { 10, 10, 50, 20 } } },
		cross = { pts = { 50, 20, 100, 20 } },
		word = "boat",
	}
	local arr = SR.Arrow(sp, 52)
	ok(arr ~= nil, "arrow created")
	ok(math.abs(arr.x2 - arr.x1) >= SR.GAP, "arrow length is at least SeaRoute.GAP")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Rider/WorldMap.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/WorldMap.lua:1486 (swap and->or: WorldMap.Wanted ignores saved mapView)
test("mutation b6 maps: WorldMap.Wanted defaults to world and honours saved db.mapView", function()
	local w, c = setupClient()
	local WM = c.W.Mod("UI.Rider.WorldMap")
	c.W.db.mapView = nil
	eq(WM.Wanted(), "world", "defaults to world")
	c.W.db.mapView = "here"
	eq(WM.Wanted(), "here", "returns saved here")
	c.W.db.mapView = "bogus"
	eq(WM.Wanted(), "world", "invalid value falls back to world")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/WorldMap.lua:1538 (cmp ==->~=: WorldMap.Show ignores mode argument)
test("mutation b6 maps: WorldMap.Show draws both continents and CutEdge gives opposing dirs", function()
	local w, c = setupClient()
	c.wide = true
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	local WM = c.W.Mod("UI.Rider.WorldMap")
	local holder = c.W.UI.Fold.Pane()
	ok(holder ~= nil, "fold pane exists")
	local hereFrame = c.env.CreateFrame("Frame", nil, holder)
	local view = WM.Build(holder, { mode = "world", here = hereFrame })
	WM.Show("world", { holder = holder })
	local x1, _, _, dir1 = WM.CutEdge(1)
	local x0, _, _, dir0 = WM.CutEdge(0)
	ok(x1 ~= nil and x0 ~= nil, "both continent cut edges exist")
	eq(dir1, 1, "Kalimdor cut edge points right (+1)")
	eq(dir0, -1, "Eastern Kingdoms cut edge points left (-1)")
	WM.Show("here", { holder = holder })
	eq(view:IsShown(), false, "Show('here') hides world view")
	T.clean(w)
end)
