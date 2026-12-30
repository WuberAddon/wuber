-- Cases taken out of tests/buttons/b16_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 5. Wuber/UI/Share.lua
---------------------------------------------------------------------------

test("buttons b16 Share: clicking registered share pill via secure overlay fires onShared and toasts", function()
	local ctx = Lib.newWorld()
	local W, c = ctx.W, ctx.c
	W.InGroup = function() return true end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	ctx.w:advance(0.5)

	local sharedLine
	local pill = W.Theme.Pill(W.UI.state.win, "Share", "primary", 96, 30)
	pill:SetPoint("CENTER", W.UI.state.win, "CENTER", 0, 0)
	pill:SetFrameLevel(W.UI.state.win:GetFrameLevel() + 50)
	W.UI.Share.Register(pill, function()
		return sharedLine and nil or "Summoned to Orgrimmar in 12s"
	end, {
		label = "Share",
		onShared = function(line) sharedLine = line end,
	})
	W.UI.Refresh(true)
	ctx.w:advance(0.3)
	ok(isVisible(pill), "registered share pill is visible")

	c:hoverOn(pill) -- (3.0.0: the page has a share button of its own; the overlay goes to the one the player points at)
	ctx.w:advance(0.1)
	c:clickOn(pill)
	ctx.w:advance(0.3)
	eq(sharedLine, "Summoned to Orgrimmar in 12s", "clicking share pill invoked onShared with the shared line")
	local vis = table.concat(c:visibleTexts(), " | ")
	ok(vis:find("Shared with your party", 1, true) ~= nil, "toast confirms shared with party")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
