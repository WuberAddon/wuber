-- Cases taken out of tests/buttons/b16_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "world" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 4. Wuber/UI/Rider/WorldMap.lua
---------------------------------------------------------------------------

local function openUnfoldedHome(ctx)
	local W = ctx.W
	W.db.coach = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	W.db.fold = { v = 1, pages = { home = true, ride = true }, narrow = false }
	W.db.mapView = "world"
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	if W.UI.Fold and not W.UI.Fold.IsUnfolded() and W.UI.Fold.Toggle then W.UI.Fold.Toggle() end
	W.UI.Refresh(true)
	ctx.w:advance(0.5)
	return W.Mod("UI.Rider.WorldMap").cache.last
end

test("buttons b16 WorldMap: Here/World segmented control switches map mode", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local wm = openUnfoldedHome(ctx)
	ok(wm and isVisible(wm.seg), "WorldMap Here/World control is visible")
	eq(wm.mode, "world", "starts in world mode")

	local hereBtn = wm.seg.buttons and wm.seg.buttons[1]
	local worldBtn = wm.seg.buttons and wm.seg.buttons[2]
	ok(isVisible(hereBtn) and isVisible(worldBtn), "Here and World buttons are visible")

	c:clickOn(hereBtn)
	ctx.w:advance(0.3)
	eq(wm.mode, "here", "clicking Here switched to here mode")
	eq(W.db.mapView, "here", "saved mapView = here")

	c:clickOn(worldBtn)
	ctx.w:advance(0.3)
	eq(wm.mode, "world", "clicking World switched back to world mode")
	eq(W.db.mapView, "world", "saved mapView = world")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
