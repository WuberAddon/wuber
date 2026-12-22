-- Cases taken out of tests/buttons/b16_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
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

test("buttons b16 Settings Find: search match opens section, clear buttons clear query", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local st = openSettingsFolded(ctx)
	local f = st.find
	local Panel = W.Mod("UI.Settings.Panel")

	-- Search for a matching term and click the clear x button
	Panel.search("sound")
	ctx.w:advance(0.3)
	ok(isVisible(f.box.clear), "search box clear button is visible")
	ok(isVisible(f.items[1]), "first search match is visible")
	c:clickOn(f.box.clear)
	ctx.w:advance(0.3)
	eq(st.query or "", "", "clicking search box clear emptied query")
	eq(st.view, "home", "clearing search returned to home view")

	-- Search again and click the first result item
	Panel.search("sound")
	ctx.w:advance(0.3)
	ok(isVisible(f.items[1]), "first search match is visible again")
	local expectedSection = f.items[1].m and f.items[1].m.key
	c:clickOn(f.items[1])
	ctx.w:advance(0.3)
	eq(st.view, "section", "clicking search match opened section view")
	eq(st.sec, expectedSection, "opened the matched setting's section")

	-- Search for a non-matching term and click the "No settings match" Clear pill
	Panel.search("zzzznonexistent")
	ctx.w:advance(0.3)
	ok(isVisible(f.none) and isVisible(f.none.clear), "No settings match Clear pill is visible")
	c:clickOn(f.none.clear)
	ctx.w:advance(0.3)
	eq(st.query or "", "", "clicking No settings match Clear pill emptied query")
	eq(st.view, "home", "clearing empty search returned to home view")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
