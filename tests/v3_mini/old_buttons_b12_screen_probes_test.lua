-- Cases taken out of tests/buttons/b12_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "mini" and nothing else,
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
-- 3. Wuber/UI/Driver/Mini.lua
---------------------------------------------------------------------------

local function showCrewOffer(ctx, fromName)
	local W = ctx.W
	W.UI.CrewOffer(fromName or "Bob Stone", "Bob's Rides")
	ctx.w:advance(0.5) -- (a card that has just come takes no click for half a second)
	local f = W.Mod("UI.Driver.Mini").st and W.Mod("UI.Driver.Mini").st.offer
	if not f then
		-- offerCard is a module local; find it via visible children of UIParent
		for _, ch in ipairs({ ctx.c.env.UIParent:GetChildren() }) do
			if ch:IsShown() and ch.yes and ch.no and ch.never then f = ch break end
		end
	end
	ok(f ~= nil and isShown(f), "Crew offer card is shown")
	return f
end

test("buttons b12 Mini: Crew offer Yes pill accepts offer and hides card", function()
	local ctx = Lib.newWorld()
	local f = showCrewOffer(ctx, "Bob Stone")
	ok(isVisible(f.yes), "Yes pill is visible")
	ctx.c:clickOn(f.yes)
	ctx.w:advance(0.5)
	ok(not isShown(f), "clicking Yes hid crew offer card")
	local vis = table.concat(ctx.c:visibleTexts(), " | ")
	ok(vis:find("crew", 1, true) ~= nil, "toast confirms crew membership")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Mini: Crew offer No thanks pill declines offer and hides card", function()
	local ctx = Lib.newWorld()
	local f = showCrewOffer(ctx, "Bob Stone")
	ok(isVisible(f.no), "No thanks pill is visible")
	ctx.c:clickOn(f.no)
	ctx.w:advance(0.5)
	ok(not isShown(f), "clicking No thanks hid crew offer card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b12 Mini: Crew offer Hide them button hides sender and hides card", function()
	local ctx = Lib.newWorld()
	local f = showCrewOffer(ctx, "Bob Stone")
	ok(isVisible(f.never), "Hide them button is visible")
	ctx.c:clickOn(f.never)
	ctx.w:advance(0.5)
	eq(ctx.W.db.hidden["bob stone"], true, "sender added to hidden list")
	ok(not isShown(f), "clicking Hide them hid crew offer card")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
