-- Cases taken out of tests/v24/rem_simple_rider_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v24 simple rider: 6 empty Ride screen shows quiet OpenMap line under Why link in both modes, gone with OpenMap", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(1)
	r:clickText("See all drivers")
	w:advance(0.5)
	local hints = r:findText("Get OpenMap to see drivers on your world map", false, true)
	local mores = r:findText("More", false, true)
	ok(#hints > 0, "quiet OpenMap line shown on empty screen in Simple")
	ok(#mores > 0, "More link shown on empty screen")
	ok(hints[1]:GetTop() < mores[1]:GetTop(), "OpenMap line sits under More link in Simple")
	local host = hints[1]:GetParent()
	ok(host and host.wuberTip and host.wuberTip.title == "OpenMap", "quiet line has OpenMap tooltip")
	r.W.SetAdvanced(true)
	w:advance(0.5)
	local hintsAdv = r:findText("Get OpenMap to see drivers on your world map", false, true)
	local moresAdv = r:findText("More", false, true)
	ok(#hintsAdv > 0, "quiet OpenMap line shown on empty screen in Advanced")
	ok(hintsAdv[1]:GetTop() < moresAdv[1]:GetTop(), "OpenMap line sits under More link in Advanced")
	r.W.UI.HasOpenMap = function() return true end
	r.W.UI.Refresh(true)
	w:advance(0.5)
	eq(#r:findText("Get OpenMap to see drivers on your world map", false, true), 0, "quiet OpenMap line gone when OpenMap is installed")
	T.clean(w)
end)
