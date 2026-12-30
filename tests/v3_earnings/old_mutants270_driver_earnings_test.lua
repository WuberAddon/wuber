-- Cases taken out of tests/mutants270/driver_earnings_test.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, d
end

test("m270 driver.earnings: the big figure is whole at any length, earned 0g vs money, gph >= 10000", function()
	local w, d = driverWorld()
	-- L71 & L76: open Earnings screen with 0 earned and then with 2g earned (20000c)
	T.openDrive(d)
	d.W.UI.ShowDrive("earnings")
	local s = d.W.UI.drive.screens.earnings
	ok(s ~= nil, "Earnings screen opened")
	-- With 0 rides, total earned shows "0g" (not "free")
	local gold = s.numbers.cells.gold.words
	eq(gold:GetText(), "0g", "zero earnings shows 0g")
	eq(s.per:GetText(), "0g", "and so does the rate")

	-- Record a 2g ride and 1 hour open so earned() and gph() both run on >= 10000c
	local DR = d.W.Drive
	DR.LogRide(20000, T.BOB, "t", 20000)
	DR.Log().open[d.env.date("%Y%m%d%H", d.env.time())] = 60
	d.W.Fire("DRIVE_LOG")
	w:advance(0.5)
	eq(gold:GetText(), "2g", "20000c earned shows 2g")
	eq(s.per:GetText(), "2g", "20000c in an open hour shows 2g")

	-- a short figure is the big one of the page; one too long for it is smaller, never cut
	local big = select(2, s.per:GetFont())
	eq(big, d.W.Theme.SIZE.hero, "a short figure is drawn at the size of the hero")
	DR.LogTotals = function() return { copper = 123456789012, rides = 1, open = 60, asks = 0, tips = 0 } end
	s.update()
	ok(#s.per:GetText() > 8 and not T.H.truncation(s.per), "a very long one is whole: " .. s.per:GetText())
	ok(s.per:GetLeft() >= s.hero:GetLeft() - 0.5 and s.per:GetLeft() + s.per:GetWidth() <= s.hero:GetRight() + 0.5, "and inside the page")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
