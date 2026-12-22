-- Cases taken out of tests/buttons/b12_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "bird" and nothing else,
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
-- 2. Wuber/UI/Bird.lua
---------------------------------------------------------------------------

local function setupBirdCard(ctx)
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.birdTip = true
	W.UI.MayOpen = function() return true end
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
	W.db.flights = W.db.flights or {}
	W.db.flights["H|undercity|tarren mill"] = { t = 240, tat = c.env.time(), tsrc = "own" }
	local nodes = {
		{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
		{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	}
	w:openTaxiMap(c, nodes)
	w:advance(0.5)
	local Bird = W.Mod("UI.Bird")
	local card = Bird.Card()
	ok(card ~= nil and isShown(card), "Bird card is shown")
	return Bird, card
end

test("buttons b12 Bird: Book pill opens confirm screen and hides Bird card", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	ok(isVisible(card.open), "Book pill is visible")
	ctx.c:clickOn(card.open)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Book hid Bird card")
	eq(ctx.W.UI.state.screen, "confirm", "clicking Book opened confirm screen")
	eq(ctx.W.UI.state.confirmKey, "mia runner", "confirm screen targets Mia Runner")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Bird: Close button hides Bird card", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	ok(isVisible(card.x), "Close button is visible")
	ctx.c:clickOn(card.x)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Close hid Bird card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Bird: the card has no Don't show again button, and Close leaves birdTip on", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	eq(card.never, nil, "no Don't show again button on the card")
	ctx.c:clickOn(card.x)
	ctx.w:advance(0.5)
	ok(ctx.W.db.birdTip ~= false, "birdTip stays on")
	ok(not isShown(card), "Close hid Bird card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Bird: clicking Bird card itself opens confirm screen and hides card", function()
	local ctx = Lib.newWorld()
	local _, card = setupBirdCard(ctx)
	ctx.c:clickOn(card)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking Bird card hid Bird card")
	eq(ctx.W.UI.state.screen, "confirm", "clicking Bird card opened confirm screen")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
