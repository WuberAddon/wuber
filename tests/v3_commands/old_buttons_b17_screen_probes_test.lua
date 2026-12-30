-- Cases taken out of tests/buttons/b17_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "commands" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 3. Wuber/UI/Bug.lua
---------------------------------------------------------------------------

test("buttons b17 Bug: a click in the box highlights the report and Close button closes sheet", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.UI.Toggle(true)
	W.UI.EndSplash()
	w:advance(0.4)
	ok(W.UI.Bug.Open(), "Bug report sheet opened")
	w:advance(0.4)
	local f = W.UI.Bug.frame
	ok(f and W.UI.Bug.Shown(), "Bug sheet is shown")
	ok(isVisible(f.copy), "the box with the report is visible")
	ok(isVisible(f.close), "Close button is visible")

	-- Clear focus first, then click in the box (3.0.0: there is no Select all button, the text is selected from the start)
	pcall(f.copy.edit.ClearFocus, f.copy.edit)
	local highlighted = 0
	local origHi = f.copy.edit.HighlightText
	f.copy.edit.HighlightText = function(self, ...)
		highlighted = highlighted + 1
		if origHi then return origHi(self, ...) end
	end
	c:clickOn(f.copy.edit)
	w:advance(0.2)
	ok(highlighted >= 1, "a click in the box highlighted report text")
	f.copy.edit.HighlightText = origHi

	-- Click Close (x) button
	c:clickOn(f.close)
	w:advance(0.5)
	eq(W.UI.Bug.Shown(), false, "clicking Close closed Bug sheet")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
