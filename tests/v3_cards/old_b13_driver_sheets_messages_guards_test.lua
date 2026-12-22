-- Cases taken out of tests/mutation/b13_driver_sheets_messages_guards_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- UI.TipTexts
---------------------------------------------------------------------------

-- guards Wuber/UI/TipTexts.lua:52 (swap and->or: try returns false when UI.Show returns false)
-- guards Wuber/UI/TipTexts.lua:92 (return -> nil: Show returns false when opener returns false)
test("mutation b13 driver tiptexts: Show returns false when UI.Show returns false", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local M = d.W.Mod("UI.TipTexts")
	local origShow = d.W.UI.Show
	d.W.UI.Show = function() return false end
	eq(M.Show("fly_or_summon"), false, "Show returns false when UI.Show returns false")
	d.W.UI.Show = origShow
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:101 (cmp ==->~=: tabButton matches the named tab, not the first other tab)
test("mutation b13 driver tiptexts: Target for drive_setup returns the Drive tab button", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(1)
	local M = d.W.Mod("UI.TipTexts")
	ok(M.Show("drive_setup"), "drive_setup opens")
	w:advance(1)
	local target = M.Target("drive_setup")
	local kit = d.W.Mod("UI.Kit").ui
	local driveBtn
	for _, tab in ipairs(kit.tabs or {}) do
		if tab.name == "Drive" then driveBtn = tab.button end
	end
	ok(driveBtn ~= nil, "Drive tab button exists")
	eq(target, driveBtn, "Target returns the Drive tab button specifically")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:108 (return -> nil: Target for fly_or_summon returns home.search when shown)
test("mutation b13 driver tiptexts: Target for fly_or_summon returns the home search box", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.db.coach = true
	local M = r.W.Mod("UI.TipTexts")
	ok(M.Show("fly_or_summon"), "fly_or_summon opens home")
	w:advance(1)
	local target = M.Target("fly_or_summon")
	local scr = r.W.Mod("UI.Window").screens
	eq(target, scr.home.search, "Target returns home.search")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:134 (swap and->or: Target returns nil when a target finder errors)
test("mutation b13 driver tiptexts: Target returns nil when finder errors", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local M = r.W.Mod("UI.TipTexts")
	local wm = r.W.Mod("UI.Window")
	local origScreens = wm.screens
	wm.screens = setmetatable({}, { __index = function() error("boom") end })
	eq(M.Target("fly_or_summon"), nil, "Target returns nil on finder error")
	wm.screens = origScreens
	T.clean(w)
end)
