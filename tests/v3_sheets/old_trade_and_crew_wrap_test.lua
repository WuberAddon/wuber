-- Cases taken out of tests/guards2/trade_and_crew_wrap_test.lua when version 3 was split up: they look at the screens of the part "sheets" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, BEA, CAL, BOB = T.ANITA, T.ANA, T.BEA, T.CAL, T.BOB

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

-- guards Wuber/UI/Driver/Sheets.lua:635, Wuber/UI/Driver/Sheets.lua:637, Wuber/UI/Driver/Sheets.lua:638, Wuber/UI/Driver/Sheets.lua:639,
-- Wuber/UI/Driver/Customers.lua:204
-- (3.0.0: the menu lost a row, and in English it fits. Russian words, at the widths they are drawn at, still make it taller than its room)
local function menuIn(locale)
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Orgrimmar", shards = 10, locale = locale })
	T.settle(w)
	local W = a.W
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	if W.SetAdvanced then W.SetAdvanced(true) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	W.Drive.opts().autoInvite = true
	ok(W.Drive.SetOpen(true), "driver open")
	w:advance(2)
	w:addBot(BOB, { spot = "Ratchet" })
	w:advance(1)
	w:botWhisper(BOB, a, "summon pls")
	w:advance(4)

	local bob = W.Drive.customers[key(BOB)]
	ok(bob ~= nil, "customer created")
	ok(W.Driver.OpenMenu(bob), "open row menu")
	w:advance(1)

	local menu = W.UI.drive and (W.UI.drive.menu or (W.UI.drive.screens and W.UI.drive.screens.menu))
	ok(menu and menu.scroll and menu.list, "menu scroll and list exist")
	local custnote = menu.items and menu.items.custnote
	ok(custnote ~= nil, "custnote item exists")
	eq(custnote:GetParent(), menu.list, "custnote is parented inside menu.list (scroll content), not sheet body")

	local bar = W.Driver.ui.console.modeBar
	ok(menu.frame.card:GetTop() <= bar:GetBottom() + 0.01, "menu card stays below Sell / Raid switch")
	if locale == "enUS" then -- (it fits: nothing to scroll)
		eq(menu.scroll.max or 0, 0, "the English menu is shown whole")
		return T.clean(w)
	end
	ok((menu.scroll.max or 0) > 0, "tall menu has positive scroll range")

	-- Scroll to bottom, close, reopen: scroll resets to 0
	menu.scroll:ScrollTo(menu.scroll.max, true)
	ok((menu.scroll.offset or 0) > 0, "scrolled down")
	menu.frame:Close(true)
	ok(W.Driver.OpenMenu(bob), "reopen row menu")
	w:advance(0.5)
	eq(menu.scroll.offset or 0, 0, "reopening row menu resets scroll offset to 0")
	menu.frame:Close(true)
	T.clean(w)
end
test("guards2 b20 wrap 2: row menu caps sheet height under header, parents custnote into scroll content, and resets scroll on reopen", function()
	local was = T.H.textMetrics
	T.H.textMetrics = dofile(T.H.root .. "/tools/preview/textlayout.lua")
	local good, err = pcall(function() for _, locale in ipairs({ "enUS", "ruRU" }) do menuIn(locale) end end)
	T.H.textMetrics = was
	if not good then error(err, 0) end
end)
