-- Cases taken out of tests/leave/leave_after_paying_test.lua when version 3 was split up: they look at the screens of the part "done" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

test("leave: sorry screen does not build an unused Leave group button", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local DoneMod = r.W.Mod("UI.Rider.Done")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	local sorry = DoneMod.buildSorry(parent)
	eq(sorry.leave, nil, "buildSorry does not build an unused Leave group pill")
	T.clean(w)
end)
