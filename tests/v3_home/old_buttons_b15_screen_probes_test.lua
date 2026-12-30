-- Cases taken out of tests/buttons/b15_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 3. Wuber/UI/Rider/HomeMap.lua
---------------------------------------------------------------------------

local function openHome(ctx, wide) -- (3.0.0: the map of here stands beside the list, in the wide window only)
	local W = ctx.W
	ctx.c.wide = wide
	if wide then -- (Simple mode and the first tour are always narrow)
		W.SetAdvanced(true)
		W.db.coach, W.db.tipsOn = true, false
	end
	W.db.fold = { v = 1, pages = {}, narrow = not wide }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply() end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	ctx.w:advance(0.5)
	if wide then
		ctx.w:advance(2)
		W.Mod("UI.Rider.WorldMap").Show("here")
		ctx.w:advance(1)
	end
end

test("buttons b15 HomeMap: driver pin opens confirm screen for that driver", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local mapID = c.env.C_Map.GetBestMapForUnit("player")
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		short = "Mia",
		dest = "Undercity",
		price = 5000,
		state = "open",
		team = 3,
		mapID = mapID,
		x = 0.55,
		y = 0.45,
		heard = c.env.GetTime(),
	}
	openHome(ctx, true)
	local m = W.UI.state and W.UI.state.screens and W.UI.state.screens.home and W.UI.state.screens.home.map
	local pin = m and m.pins and m.pins[1]
	ok(isVisible(pin), "driver pin is visible on Home map")
	c:clickOn(pin)
	ctx.w:advance(0.5)
	eq(W.UI.state.screen, "confirm", "clicking driver pin opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 HomeMap: own driver pin switches to Drive tab", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local mapID = c.env.C_Map.GetBestMapForUnit("player")
	W.DriverBeacon = function()
		return { mapID = mapID, x = 0.52, y = 0.65 }
	end
	openHome(ctx, true)
	local m = W.UI.state and W.UI.state.screens and W.UI.state.screens.home and W.UI.state.screens.home.map
	local pin = m and m.ownPin
	ok(isVisible(pin), "own You pin is visible on Home map while driving")
	local taker = c:clickOn(pin)
	ctx.w:advance(0.5)
	eq(W.UI.state.tab, "Drive", "clicking own pin switched to Drive tab (taker: " .. Lib.describe(taker) .. ")")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 HomeMap: Your ride pill returns from Home peek to ride screen", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	W.ride = {
		id = "r1",
		driver = "Mia Runner",
		key = "mia runner",
		dest = "Undercity",
		price = 5000,
		state = "accepted",
		at = c.env.GetTime(),
	}
	openHome(ctx)
	W.UI.state.peek = true
	W.UI.Show("home")
	ctx.w:advance(0.5)
	local way = W.UI.state.screens.home.parts.way -- (3.0.0: over the list)
	ok(isVisible(way), "Your ride pill is visible on Home while peeking")
	c:clickOn(way)
	ctx.w:advance(0.5)
	eq(W.UI.state.peek, nil, "clicking Your ride cleared peek")
	eq(W.UI.state.screen, "found", "clicking Your ride returned to found screen")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
