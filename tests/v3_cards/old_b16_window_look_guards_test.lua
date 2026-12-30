-- Cases taken out of tests/mutation/b16_window_look_guards_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeRider()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.rider(w, "Dan Miller", { zone = "Orgrimmar" })
	T.settle(w)
	return w, c, c.W, c.W.UI
end

---------------------------------------------------------------------------
-- Wuber/UI/TipTexts.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/TipTexts.lua:80 (cmp ==-> ~=: tipOf matches exact tip id)
test("mutation b16 tiptexts Show opens exact tip by id and rejects unknown id", function()
	local w, c, W, UI = makeRider()
	local TipTexts = W.Mod("UI.TipTexts")
	eq(TipTexts.Show("nonexistent_tip_id"), false, "unknown tip id returns false")
	eq(TipTexts.Show("trips_wrapped"), true, "known tip id opens its screen")
	eq(UI.state.tab, "Trips", "trips_wrapped opened Trips tab")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:90 (negate if: Show returns false for tip with unknown screen)
test("mutation b16 tiptexts Show returns false when tip screen is unknown", function()
	local w, c, W, UI = makeRider()
	local TipTexts = W.Mod("UI.TipTexts")
	eq(TipTexts.Show({ id = "custom", screen = "no_such_screen" }), false, "unknown screen returns false")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:132 (negate if: Target returns nil for unknown target)
test("mutation b16 tiptexts Target returns nil for unknown target and frame for known target", function()
	local w, c, W, UI = makeRider()
	local TipTexts = W.Mod("UI.TipTexts")
	UI.Show("home")
	eq(TipTexts.Target({ id = "custom", target = "no_such_target" }), nil, "unknown target returns nil")
	ok(TipTexts.Target("fly_or_summon") ~= nil, "fly_or_summon resolves visible search frame")
	T.clean(w)
end)
