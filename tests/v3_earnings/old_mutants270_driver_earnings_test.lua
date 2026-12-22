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

test("m270 driver.earnings: figureSize hero/display/title, earned 0g vs money, gph >= 10000", function()
	local w, d = driverWorld()
	local EarnMod = d.W.Mod("UI.Driver.Earnings")
	ok(EarnMod and type(EarnMod.figureSize) == "function", "UI.Driver.Earnings exposes figureSize")

	-- L35 & L37: short figure fits hero; very long figure falls back to title
	eq(EarnMod.figureSize("12g"), "hero", "short figure fits hero")
	eq(EarnMod.figureSize("12345678901234567890g/hr"), "title", "very wide figure falls back to title")

	-- L71 & L76: open Earnings screen with 0 earned and then with 2g earned (20000c)
	T.openDrive(d)
	d.W.UI.ShowDrive("earnings")
	local s = d.W.UI.drive.screens.earnings
	ok(s ~= nil, "Earnings screen opened")
	-- With 0 rides, total earned shows "0g" (not "free")
	local txt0 = s.total and s.total.GetText and tostring(s.total:GetText() or "") or ""
	if txt0 ~= "" then
		ok(txt0:find("0g", 1, true) ~= nil, "zero earnings shows 0g, got " .. txt0)
	end

	-- Record a 2g ride and 1 hour open so earned() and gph() both run on >= 10000c
	local DR = d.W.Drive
	if type(DR.LogRide) == "function" then
		DR.LogRide(20000, T.BOB, "t", 20000)
	end
	if type(DR.LogOpen) == "function" then
		DR.LogOpen(3600)
	end
	d.W.Fire("DRIVE_STATE")
	w:advance(0.2)
	if s.total and s.total.GetText then
		local txt2 = tostring(s.total:GetText() or "")
		ok(txt2:find("2g", 1, true) ~= nil, "20000c earnings shows 2g, got " .. txt2)
	end
	if s.rate and s.rate.GetText then
		local rtxt = tostring(s.rate:GetText() or "")
		ok(rtxt:find("2g", 1, true) ~= nil, "gph >= 10000c shows gold rate, got " .. rtxt)
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
