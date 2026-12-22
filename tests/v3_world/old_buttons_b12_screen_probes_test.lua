-- Cases taken out of tests/buttons/b12_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "world" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 6. Wuber/UI/Rider/WorldMap.lua
---------------------------------------------------------------------------

local function showWorldMap(ctx)
	local W, c = ctx.W, ctx.c
	local Mod = W.Mod("UI.Rider.WorldMap")
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.Show("home")
	W.UI.Fold.IsUnfolded = function() return true end
	local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	holder:SetSize(360, 544)
	holder:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 20, -20)
	holder:SetFrameStrata("DIALOG")
	Mod.Build(holder)
	ok(Mod.Show("world"), "Mod.Show(world) succeeded")
	ctx.w:advance(0.5)
	return Mod
end

test("buttons b12 WorldMap: clicking driver pin opens confirm screen", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local Mod = showWorldMap(ctx)
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		dest = "Orgrimmar",
		price = 5000,
		state = "open",
		team = 3,
		heard = c.env.GetTime(),
	}
	ok(Mod.Show("world"), "WorldMap world view refreshed")
	w:advance(0.5)
	local pin
	for _, wm in pairs(Mod.cache.maps) do
		for _, p in ipairs(wm.pins or {}) do
			if p:IsShown() and p.key == "mia runner" then pin = p break end
		end
		if pin then break end
	end
	ok(pin ~= nil and isVisible(pin), "driver pin is visible on Rider WorldMap")
	c:clickOn(pin)
	w:advance(0.5)
	eq(W.UI.state.screen, "confirm", "clicking Rider WorldMap driver pin opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 WorldMap: clicking own driver pin switches to Drive tab", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local Mod = showWorldMap(ctx)
	W.Drive.SetOpen(true)
	w:advance(0.3)
	ok(Mod.Show("world"), "WorldMap world view refreshed with own driver pin")
	w:advance(0.5)
	local ownPin
	for _, wm in pairs(Mod.cache.maps) do
		if wm.ownPin and wm.ownPin:IsShown() then ownPin = wm.ownPin break end
	end
	ok(ownPin ~= nil and isVisible(ownPin), "own driver pin is visible on Rider WorldMap")
	c:clickOn(ownPin)
	w:advance(0.5)
	eq(W.UI.state.tab, "Drive", "clicking own driver pin switched to Drive tab")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
