-- Cases taken out of tests/mutation/google_b3_settings_rows_guards_test.lua when version 3 was split up: they look at the screens of the part "look" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- guards Wuber/UI/Settings/Rows.lua:1097 (Wide pages Reset Undo skips applying Fold layout)
test("mutation b3 settings rows: Wide pages Reset Undo re-applies Fold layout", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("window")
	w:advance(1)
	local st = d.W.UI.settings
	local btn = st.controls.foldReset
	ok(btn, "foldReset button")
	d.W.db.fold = { v = 1, pages = { driving = false }, narrow = true }
	local applied = 0
	local origApply = d.W.UI.Fold.Apply
	d.W.UI.Fold.Apply = function(...)
		applied = applied + 1
		return origApply(...)
	end
	btn:GetScript("OnClick")(btn)
	w:advance(0.2)
	applied = 0
	ok(d:clickText("Undo"), "clicked Undo on toast")
	d.W.UI.Fold.Apply = origApply
	eq(applied, 2, "Undo calls Fold.Apply")
	T.clean(w)
end)
