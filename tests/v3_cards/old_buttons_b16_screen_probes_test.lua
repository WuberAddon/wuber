-- Cases taken out of tests/buttons/b16_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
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
-- 6. Wuber/UI/Coach.lua
---------------------------------------------------------------------------

local function startCoach(ctx)
	local W = ctx.W
	W.db.coach = false
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.MayOpen = function() return true end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	W.UI.ReplayCoach()
	ctx.w:advance(1.0)
	return W.UI.state.coach
end

test("buttons b16 Coach: Next pill advances through steps and Got it finishes coaching", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local b = startCoach(ctx)
	ok(isVisible(b) and isVisible(b.next), "Coach card and Next pill are visible")
	local startStep = W.UI.state.coachStep
	eq(startStep, 1, "starts on step 1")

	c:clickOn(b.next)
	ctx.w:advance(0.3)
	ok((W.UI.state.coachStep or 0) > startStep, "clicking Next advanced coachStep")

	-- Advance to the final step and click "Got it"
	local guard = 0
	while W.UI.state.coaching and guard < 10 do
		guard = guard + 1
		c:clickOn(b.next)
		ctx.w:advance(0.3)
	end
	eq(W.db.coach, true, "clicking through to Got it marked coach done")
	ok(not W.UI.state.coaching, "coaching ended")
	ok(not isShown(b), "Coach card hid after Got it")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b16 Coach: Skip tips pill ends coaching immediately", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local b = startCoach(ctx)
	ok(isVisible(b) and isVisible(b.skip), "Coach card and Skip tips pill are visible")

	c:clickOn(b.skip)
	ctx.w:advance(0.3)
	eq(W.db.coach, true, "clicking Skip tips marked coach done")
	ok(not W.UI.state.coaching, "coaching ended")
	ok(not isShown(b), "Coach card hid after Skip tips")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
