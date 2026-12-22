-- Cases taken out of tests/buttons/b15_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "inflight" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 2. Wuber/UI/InFlight.lua
---------------------------------------------------------------------------

local function setupInFlightCard(ctx)
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.flightOffers = true
	W.db.midFlight = true
	W.UI.MayOpen = function() return true end
	W.OnTaxi = function() return true end
	W.FlightLeft = function() return 240, "Tarren Mill" end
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
	local InFlight = W.Mod("UI.InFlight")
	ok(InFlight.Check() == true, "InFlight.Check showed offer card")
	w:advance(0.3)
	local card = InFlight.Card()
	ok(isShown(card), "InFlight card is shown")
	return InFlight, card
end

test("buttons b15 InFlight: Book button opens confirm screen and hides card", function()
	local ctx = Lib.newWorld()
	local _, card = setupInFlightCard(ctx)
	ok(isVisible(card.book), "Book button is visible")
	ctx.c:clickOn(card.book)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Book hid InFlight card")
	eq(ctx.W.UI.state.screen, "confirm", "clicking Book opened confirm screen")
	eq(ctx.W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 InFlight: Close button hides card", function()
	local ctx = Lib.newWorld()
	local _, card = setupInFlightCard(ctx)
	ok(isVisible(card.x), "Close button is visible")
	ctx.c:clickOn(card.x)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Close hid InFlight card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b15 InFlight: Don't show link disables midFlight, hides card and toasts", function()
	local ctx = Lib.newWorld()
	local _, card = setupInFlightCard(ctx)
	ok(isVisible(card.never), "Don't show link is visible")
	ctx.c:clickOn(card.never)
	ctx.w:advance(0.5)
	eq(ctx.W.db.midFlight, false, "midFlight disabled")
	ok(not isShown(card), "clicking Don't show hid InFlight card")
	local vis = table.concat(ctx.c:visibleTexts(), " | ")
	ok(vis:find("No more offers while you fly", 1, true) ~= nil, "toast confirms mid-flight offers disabled")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
