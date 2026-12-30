-- Real-click probes (via Client:clickOn) for Settings Find, Driver Crew and Screens,
-- Rider WorldMap, Share, and Coach.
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

test("buttons b16 Settings Find: section card, Help card, and Report a bug card open their destinations", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	local st = openSettingsFolded(ctx)
	local f = st.find
	ok(f and isVisible(f.home), "Settings home is visible")

	local ridingCard
	for _, b in ipairs(f.cards) do
		if b.key == "riding" then ridingCard = b break end
	end
	ok(isVisible(ridingCard), "Riding section card is visible")
	c:clickOn(ridingCard)
	ctx.w:advance(0.3)
	eq(st.view, "section", "clicking Riding card opened section view")
	eq(st.sec, "riding", "active section is riding")

	-- Return to Settings home, scroll to bottom, and click Help card
	W.Mod("UI.Settings.Panel").back()
	ctx.w:advance(0.3)
	f.home:ScrollTo(999, true)
	ctx.w:advance(0.2)
	ok(isVisible(f.help), "Help card is visible on Settings home")
	c:clickOn(f.help)
	ctx.w:advance(0.3)
	ok(W.UI.state.helpOpen == true or (W.UI.state.help and isVisible(W.UI.state.help)), "clicking Help card opened Help")

	-- Close Help, return to Settings home, and click Report a bug card
	if W.UI.CloseHelp then W.UI.CloseHelp(true) end
	ctx.w:advance(0.3)
	f.home:ScrollTo(0, true) -- (3.0.0: the first row of all)
	ctx.w:advance(0.2)
	ok(isVisible(f.bug), "Report a bug card is visible on Settings home")
	c:clickOn(f.bug)
	ctx.w:advance(0.3)
	local bug = W.UI.Bug
	ok(bug and ((bug.IsOpen and bug.IsOpen()) or isVisible(bug.frame) or isVisible(bug.win)), "clicking Report a bug card opened Bug report")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
