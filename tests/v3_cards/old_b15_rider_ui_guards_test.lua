-- Cases taken out of tests/mutation/b15_rider_ui_guards_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Wuber/UI/Tips.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Tips.lua:77 (cmp ~=->==: IsOn is true by default and false when tipsOn is false)
-- guards Wuber/UI/Tips.lua:122 (cmp ==->~=: Eligible hides world tip when WindowWide is false)
-- guards Wuber/UI/Tips.lua:136 (cmp ==->~=: Eligible hides advanced tips when W.Advanced is false)
test("mutation b15 tips IsOn and Eligible filter by tipsOn, WindowWide, and Advanced", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local TipsMod = W.Mod("UI.Tips")
	local TextsMod = W.Mod("UI.TipTexts")

	W.db.tipsOn = nil
	eq(TipsMod.IsOn(), true, "IsOn is true when tipsOn is nil")
	W.db.tipsOn = false
	eq(TipsMod.IsOn(), false, "IsOn is false when tipsOn is false")
	W.db.tipsOn = true

	local origList = TextsMod.list
	local origWide = UI.WindowWide
	local origFits = UI.Fold and UI.Fold.Fits
	local origAdv = W.Advanced
	TextsMod.list = {
		{ id = "t-basic", text = "Basic tip" },
		{ id = "t-adv", text = "Advanced tip", advanced = true },
		{ id = "t-world", text = "World tip", screen = "world" },
	}

	if UI.Fold then UI.Fold.Fits = function() return true end end
	UI.WindowWide = function() return false end
	W.Advanced = function() return false end
	local list1 = TipsMod.Eligible()
	eq(#list1, 1, "only basic tip eligible when narrow and simple")
	eq(list1[1].id, "t-basic", "basic tip kept")

	UI.WindowWide = function() return true end
	W.Advanced = function() return true end
	local list2 = TipsMod.Eligible()
	eq(#list2, 3, "all three tips eligible when wide and advanced")

	TextsMod.list = origList
	UI.WindowWide = origWide
	if UI.Fold then UI.Fold.Fits = origFits end
	W.Advanced = origAdv
	T.clean(w)
end)

-- guards Wuber/UI/Tips.lua:156 (negate if: Next skips seen tips and returns first unseen)
-- guards Wuber/UI/Tips.lua:432 (drop/negate if: SetOn(true) resets tipsSeen when all tips were seen)
-- guards Wuber/UI/Tips.lua:560 (negate if: Why reports tips off in Settings)
-- guards Wuber/UI/Tips.lua:569 (swap and->or: Why reports all tips seen)
test("mutation b15 tips Next, SetOn reset, and Why report seen and off states", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local TipsMod = W.Mod("UI.Tips")
	local TextsMod = W.Mod("UI.TipTexts")

	local origList = TextsMod.list
	TextsMod.list = {
		{ id = "t1", text = "First tip" },
		{ id = "t2", text = "Second tip" },
	}
	W.db.coach = true
	W.db.tipsOn = true
	W.db.tipsSeen = { t1 = true }

	local nxt, idx, total = TipsMod.Next()
	eq(nxt and nxt.id, "t2", "Next skips seen tip t1 and returns t2")
	eq(idx, 2, "index is 2")
	eq(total, 2, "total is 2")

	W.db.tipsSeen = { t1 = true, t2 = true }
	eq(TipsMod.Next(), nil, "Next returns nil when all tips seen")
	ok(has(TipsMod.Why(), "seen every tip"), "Why reports all tips seen")

	TipsMod.SetOn(false)
	ok(has(TipsMod.Why(), "off in Settings"), "Why reports tips off in Settings")

	TipsMod.SetOn(true)
	local afterReset = TipsMod.Next()
	eq(afterReset and afterReset.id, "t1", "SetOn(true) resets tipsSeen when all were seen")

	TextsMod.list = origList
	T.clean(w)
end)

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
