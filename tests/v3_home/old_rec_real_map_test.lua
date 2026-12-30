-- Cases taken out of tests/rec/real_map_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function make(w, blank)
	return w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, mapBlank = blank, allowMissing = not T.HAVE_UI })
end

-- And Home's map (3.0.0: beside the list in the wide window): while blank its place pill says "Azeroth" over no map art (a fallback, not wrong words about the
-- player's place); it comes back by itself, with no zone event, once C_Map answers. In the game the blank sat inside
-- a loading screen, when no window can be seen, so nothing to report as a bug.
test("rec: real: while C_Map is blank Home's map falls back to Azeroth and comes back by itself (selftest.login) (as drawn)", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local r = make(w, 8)
	w:advance(5)
	r.wide = true
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(1.5) -- (the window opens to its wide size first)
	r:clickText("Here")
	w:advance(0.2)
	local m = r.W.Mod("UI.Kit").ui.screens.home.map
	eq(m.zone.label:GetText(), "Azeroth", "the fallback place")
	eq(m.artFor, nil, "no map art")
	w:advance(6)
	eq(m.zone.label:GetText(), "Orgrimmar", "the place once C_Map answers")
	eq(m.artFor, 1454, "Orgrimmar's art")
	-- blank again, and put away behind "World" while it was: it is right the moment the player looks at it
	r:blankMap(2)
	r.W.UI.Refresh(true)
	w:advance(0.5)
	eq(m.zone.label:GetText(), "Azeroth", "blank again")
	r:clickText("World")
	w:advance(5)
	r:clickText("Here")
	w:advance(0.2)
	eq(m.zone.label:GetText(), "Orgrimmar", "the place, looked at again")
	T.clean(w)
end)
