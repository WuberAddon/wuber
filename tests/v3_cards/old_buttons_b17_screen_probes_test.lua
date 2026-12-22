-- Cases taken out of tests/buttons/b17_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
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
-- 1. Wuber/UI/WhatsNew.lua
---------------------------------------------------------------------------

test("buttons b17 WhatsNew: Read more expands card and Got it closes and marks seen", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local WN = W.Mod("UI.WhatsNew")
	local ver = WN.Version() or "2.4.7"
	W.db.newsSeen = nil
	ok(WN.Show(ver, false), "WhatsNew card shown collapsed")
	w:advance(0.4)
	local card = WN.Card()
	ok(isVisible(card) and isVisible(card.got), "Read more button is visible")
	eq(card.expanded, false, "card starts collapsed")

	c:clickOn(card.got)
	w:advance(0.3)
	eq(card.expanded, true, "clicking Read more expanded the card")
	ok(isVisible(card.rows[1]) and isVisible(card.head), "notes text is visible after expanding")
	ok(not isVisible(card.linkSlot), "Not now link is hidden after expanding")

	c:clickOn(card.got)
	w:advance(0.5)
	ok(not isShown(card), "clicking Got it closed the card")
	eq(W.db.newsSeen, ver, "Got it recorded newsSeen")
	eq(WN.Pending(), nil, "Pending cleared after Got it")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("buttons b17 WhatsNew: the small card has no Not now; Close button closes it and marks seen", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local WN = W.Mod("UI.WhatsNew")
	local ver = WN.Version() or "2.4.7"

	-- (2.8.0) the small card: no Not now link; its x closes it
	W.db.newsSeen = nil
	ok(WN.Show(ver, false), "WhatsNew card shown collapsed")
	w:advance(0.4)
	local card = WN.Card()
	ok(not isVisible(card.notNow), "no Not now link on the small card")
	ok(isVisible(card.close), "the x is there")
	c:clickOn(card.close)
	w:advance(0.5)
	ok(not isShown(card), "clicking the x closed the small card")
	eq(W.db.newsSeen, ver, "the x recorded newsSeen")

	-- Close (x) button
	W.db.newsSeen = nil
	ok(WN.Show(ver, true), "WhatsNew card shown expanded")
	w:advance(0.4)
	ok(isVisible(card.close), "Close button is visible")
	c:clickOn(card.close)
	w:advance(0.5)
	ok(not isShown(card), "clicking Close closed the card")
	eq(W.db.newsSeen, ver, "Close recorded newsSeen")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
