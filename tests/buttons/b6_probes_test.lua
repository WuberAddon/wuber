-- Real-click probes (via Client:clickOn) for Settings theme choices and Share card
-- (Bug report window is probed in b17_screen_probes_test.lua; Coach marks in b16_screen_probes_test.lua).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

---------------------------------------------------------------------------
-- 1. Settings theme choices
---------------------------------------------------------------------------

test("probe b6: Settings theme choices switch active theme on clickOn", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.OpenSettings("window")
	ctx.w:advance(0.5)
	local Rows = W.Mod("UI.Settings.Rows")
	local themeCtl = Rows.st and Rows.st.controls and Rows.st.controls.theme
	ok(themeCtl ~= nil and #themeCtl.buttons >= 2, "at least 2 theme choice buttons exist")
	local origTheme = W.Theme.ThemeId()
	for _, tb in ipairs(themeCtl.buttons) do
		if tb.themeId ~= origTheme then
			-- (2.7.2) the Theme row sits below the two Streaming rows: scroll the choice into view first, as a player does
			ctx.c:scrollIntoView(tb)
			ctx.w:advance(0.2)
			ctx.c:clickOn(tb)
			ctx.w:advance(0.2)
			eq(W.Theme.ThemeId(), tb.themeId, "clicking theme button switched to " .. tostring(tb.themeId))
		end
	end
	-- click original theme button back
	local origBtn = themeCtl.byId[origTheme]
	ok(origBtn ~= nil, "original theme button exists")
	ctx.c:scrollIntoView(origBtn)
	ctx.w:advance(0.2)
	ctx.c:clickOn(origBtn)
	ctx.w:advance(0.2)
	eq(W.Theme.ThemeId(), origTheme, "clicking original theme button restored " .. tostring(origTheme))
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 2. Share card (New title rank card + Close button; Share pill is secure-overlaid)
---------------------------------------------------------------------------

test("probe b6: Share card close button dismisses card on clickOn", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	W.UI.MayOpen = function() return true end
	local ch = W.Char()
	ch.rank = { n = 25, seen = {}, cardRung = 2, cardSeen = 0 }
	local card = W.UI.RankCard()
	ok(card ~= nil and isShown(card), "RankCard opened")
	ok(card.close ~= nil, "RankCard has close button")
	ctx.c:clickOn(card.close)
	ctx.w:advance(0.5)
	ok(not isShown(card), "clicking close on Share card dismissed it")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("probe b6: Share card Tell the guild pill state and clickOn", function()
	local ctx = Lib.newWorld()
	local W = ctx.W
	W.UI.MayOpen = function() return true end
	W.InGroup = function() return true end
	local ch = W.Char()
	ch.rank = { n = 25, seen = {}, cardRung = 2, cardSeen = 0 }
	local card = W.UI.RankCard()
	ok(card ~= nil and isShown(card), "RankCard opened")
	ok(card.pill ~= nil, "RankCard has share pill")
	-- The share pill is overlaid by the secure WuberShareButton when in group/guild;
	-- clicking the non-secure pill directly via clickOn is a safe no-op if overlaid or
	-- covered by the secure overlay in the real client.
	if isShown(card.pill) then
		ctx.c:clickOn(card.pill)
		ctx.w:advance(0.3)
	end
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
