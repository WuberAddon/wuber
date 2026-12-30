-- Cases taken out of tests/buttons/b12_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 4. Wuber/UI/FlightPins.lua
---------------------------------------------------------------------------

test("buttons b12 FlightPins: clicking flight price tag opens confirm screen for driver", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.birdTip = false
	W.drivers["mia runner"] = {
		key = "mia runner",
		name = "Mia Runner",
		short = "Mia",
		dest = "Tarren Mill",
		price = 5000,
		state = "open",
		team = 3,
		heard = c.env.GetTime(),
	}
	local nodes = {
		{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
		{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	}
	w:openTaxiMap(c, nodes)
	w:advance(0.5)
	local Mod = W.Mod("UI.FlightPins")
	local pins = Mod.Pins()
	ok(#pins >= 1, "at least one flight price tag is drawn")
	local tag = pins[1].tag
	ok(isVisible(tag), "flight price tag is visible")
	c:clickOn(tag)
	w:advance(0.5)
	eq(W.UI.state.screen, "confirm", "clicking flight price tag opened confirm screen")
	eq(W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
