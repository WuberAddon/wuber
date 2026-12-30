-- Cases taken out of tests/buttons/b16_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "setrows" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 1. Wuber/UI/Settings/Find.lua
---------------------------------------------------------------------------

local function openSettingsFolded(ctx)
	local W = ctx.W
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.OpenSettings()
	ctx.w:advance(0.5)
	return W.Mod("UI.Settings.Rows").st
end

test("buttons b16 Settings Find: quick switch toggles setting and syncs", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local st = openSettingsFolded(ctx)
	local f = st.find
	local advQuick = f.advQuick
	f.home:ScrollTo(math.huge, true) -- (3.0.0: it is the last thing there)
	ok(advQuick and isVisible(advQuick.switch), "Advanced mode quick switch is visible")
	local before = W.db.advanced == true
	c:clickOn(advQuick.switch)
	ctx.w:advance(0.3)
	local after = W.db.advanced == true
	ok(after ~= before, "clicking Advanced mode quick switch toggled W.db.advanced")
	eq(advQuick.switch.on, after, "quick switch state matches W.db.advanced")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
