-- Cases taken out of tests/v24/rem_simple_rider_test.lua when version 3 was split up: they look at the screens of the part "drivers" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- find the driver row Button frame from a visible text inside it
local function driverRow(r, text)
	local list = r:findText(text, false, true)
	local f = list[1] and list[1]:GetParent() or nil
	while f and not f.key do
		f = f.GetParent and f:GetParent() or nil
	end
	return f
end

test("v24 simple rider: 1 right-click menu and its tooltip in Simple as in Advanced, heart works", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(1)
	r:clickText("See all drivers")
	w:advance(0.5)
	local row = driverRow(r, "Anita")
	ok(row ~= nil, "driver row found")
	local bodySimple = row.wuberTip.text(row)
	ok(bodySimple:find("Click to book.", 1, true) ~= nil, "Simple tooltip ends with Click to book.")
	ok(bodySimple:find("Right-click to favourite or block.", 1, true) ~= nil, "and has the right-click hint (3.0.0: Block driver is for everybody)")
	row:Click("RightButton")
	w:advance(0.5)
	ok(#r:findText("Block driver", false, true) > 0, "right-click menu opens in Simple")
	row.heart:Click("LeftButton")
	w:advance(0.5)
	ok(r.W.UI.IsFav(row.key), "heart favourite still works in Simple")
	r.W.SetAdvanced(true)
	w:advance(0.5)
	local bodyAdv = row.wuberTip.text(row)
	ok(bodyAdv:find("Right-click to favourite or block.", 1, true) ~= nil, "Advanced tooltip includes right-click hint")
	row:Click("RightButton")
	w:advance(0.5)
	ok(#r:findText("Block driver", false, true) > 0, "right-click menu opens in Advanced")
	T.clean(w)
end)
