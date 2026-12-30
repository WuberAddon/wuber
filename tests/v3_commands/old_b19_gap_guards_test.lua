-- Cases taken out of tests/mutation/b19_gap_guards_test.lua when version 3 was split up: they look at the screens of the part "commands" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- guards Wuber/UI/Notes.lua:15 (nil local: UI.Notes registers module with Net.Notes dependency)
test("mutation b19 gap uinotes: UI.Notes registers in W.modules depending on Net.Notes", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(2)
	local m = r.W.modules and r.W.modules["UI.Notes"]
	ok(m ~= nil, "UI.Notes is registered")
	eq(m.deps[1], "Net.Notes", "UI.Notes depends on Net.Notes")
	T.clean(w)
end)
