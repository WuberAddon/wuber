-- Cases taken out of tests/mutation/b15_rider_ui_guards_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/Tips.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Tips.lua:467 (negate if: ShowNow refuses in combat)
-- guards Wuber/UI/Tips.lua:468 (negate if: ShowNow refuses during active ride)
test("mutation b15 tips ShowNow refuses in combat and during an active ride", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local TipsMod = W.Mod("UI.Tips")

	local origCombat = r.env.InCombatLockdown
	r.env.InCombatLockdown = function() return true end
	local ok1, why1 = TipsMod.ShowNow()
	eq(ok1, false, "ShowNow returns false in combat")
	eq(why1, "combat", "ShowNow reason is combat")
	r.env.InCombatLockdown = origCombat

	W.ride = { id = "tr-1", state = "accepted", driver = "Mia", dest = "Stormwind", price = 50000 }
	local ok2, why2 = TipsMod.ShowNow()
	eq(ok2, false, "ShowNow returns false during active ride")
	eq(why2, "ride", "ShowNow reason is ride")
	W.ride = nil
	T.clean(w)
end)
