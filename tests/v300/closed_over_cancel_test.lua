-- Cancel, when the page has changed under the mouse and the invisible button has not moved along yet: the Cancel drawn there now cancels,
-- but by the same rules as any other Cancel. Not when it is greyed, and not in the moment after a card over it was closed.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots/setup.lua")(T)

-- a ride, the invisible button over a Cancel that has just gone, and another Cancel in its place
local function changed(cover)
	local S = X.scene()
	ok(S.W.RequestRide(S.akey), "control: a ride")
	S.w:advance(1)
	local a = X.button(S)
	S.UI.Slot("cancel", a, {})
	X.settle(S)
	S.w:advance(1)
	local card
	if cover then
		card = X.cover(S, 280, 290)
		card:SetSize(400, 100)
		S.UI.Cover(card, true)
		ok(not H.visible(S.env.WuberCancelButton), "control: covered")
		S.w:advance(1)
		card:Hide()
	end
	ok(H.visible(S.env.WuberCancelButton), "control: the invisible one is up")
	a:Hide()
	local b = X.button(S)
	S.UI.Slot("cancel", b, {})
	return S, b
end

test("v300 closed over cancel: the second half of a double click on a card's cross leaves the ride alone, a click after it cancels", function()
	local S, b = changed(true)
	S.r:clickOn(b)
	eq(S.W.RideActive() and true or false, true, "the ride goes on")
	S.w:advance(1)
	S.r:clickOn(b)
	ok(not S.W.RideActive(), "a click of its own cancels")
	T.clean(S.w)
end)

test("v300 closed over cancel: a greyed Cancel cancels nothing", function()
	local S, b = changed()
	b.inactive = true
	S.r:clickOn(b)
	eq(S.W.RideActive() and true or false, true, "the ride goes on")
	T.clean(S.w)
end)

test("v300 closed over cancel: with nothing closed and nothing greyed the click cancels at once", function()
	local S, b = changed()
	S.r:clickOn(b)
	ok(not S.W.RideActive(), "cancelled")
	T.clean(S.w)
end)
