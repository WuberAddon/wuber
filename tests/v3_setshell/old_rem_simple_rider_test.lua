-- Cases taken out of tests/v24/rem_simple_rider_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v24 simple rider: 6 empty Ride screen has its More link and no OpenMap line, in both modes, with OpenMap and without", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(1)
	r:clickText("See all drivers")
	w:advance(0.5)
	for _, advanced in ipairs({ false, true }) do
		r.W.SetAdvanced(advanced)
		for _, has in ipairs({ false, true }) do
			r.W.UI.HasOpenMap = function() return has end
			r.W.UI.Refresh(true)
			w:advance(0.5)
			ok(#r:findText("More", false, true) > 0, "More link shown on empty screen")
			eq(#r:findText("Get OpenMap to see drivers on your world map", false, true), 0, "(3.0.0) no line about another addon")
		end
	end
	T.clean(w)
end)
