-- Cases taken out of tests/drive/earnings_try_test.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function earnings(tot)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.LogTotals = function() return tot end
	DR.TryHours = function() return { { wday = 3, hour = 22, asks = 4, open = 0 } } end
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local s = W.UI.drive.screens.earnings
	s.update()
	return w, s
end

test("earnings try chip: no rides and no open time shows no 'Try' chip", function()
	local w, s = earnings({ rides = 0, copper = 0, open = 0 })
	ok(not s.try:IsShown(), "no Try line")
	T.clean(w)
end)

test("earnings try chip: a period with open time shows 'Try Wed 22:00'", function()
	local w, s = earnings({ rides = 0, copper = 0, open = 90 })
	eq(s.try.words:GetText(), "Try Wed 22:00", "the Try text")
	ok(s.try:IsShown(), "the chip is shown")
	T.clean(w)
end)

test("earnings try chip: a period with a ride shows the chip", function()
	local w, s = earnings({ rides = 2, copper = 50000, open = 0 })
	ok(s.try:IsShown(), "the line is shown")
	eq(s.try.words:GetText(), "Try Wed 22:00", "the Try text")
	T.clean(w)
end)
