-- Red-team a (second pass), see below.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local AKEY = "anita lift"

local function setup()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	return w, r, d
end

local function fightLocked(r)
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
end

-- Red-team a (second pass): the window is dragged in a fight (a plain frame, allowed) while a secure overlay the fight left up
-- stays where it was. The overlay is then over nothing, not over its pill: a click on it must not act.
local function movedWindow(r, w)
	local win = r.W.UI.state.win
	win:ClearAllPoints()
	win:SetPoint("CENTER", UIParent, "CENTER", 500, 0)
	w:advance(1)
end

test("red-team a: the Cancel overlay left behind by a window dragged in a fight does not cancel the ride", function()
	local w, r = setup()
	T.requestVia(r, AKEY)
	w:advance(1)
	r.W.UI.SyncSecure()
	local b = r.env.WuberCancelButton
	ok(b and H.visible(b), "control: the Cancel overlay is over its pill")
	local state0 = T.rideState(r)
	fightLocked(r)
	w:advance(1)
	movedWindow(r, w)
	local pill = r.W.UI.state.screens.found and r.W.UI.state.screens.found.cancel
	ok(pill and pill:IsVisible(), "control: the Cancel pill is still on the screen")
	ok(math.abs((pill:GetLeft() or 0) - (b:GetLeft() or 0)) > 50, "control: the pill moved away from the overlay")
	r:clickOn(b)
	w:advance(1)
	eq(T.rideState(r), state0, "a click on the overlay that no longer covers the pill did not cancel the ride")
	T.clean(w)
end)

test("red-team a: the Request overlay left behind by a window dragged in a fight does not book the ride", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	T.openConfirm(r, AKEY)
	local b = r.env.WuberRequestButton
	ok(b and H.visible(b), "control: the Request overlay is over its pill")
	fightLocked(r)
	w:advance(1)
	movedWindow(r, w)
	local pill = r.W.UI.state.screens.confirm.request
	ok(math.abs((pill:GetLeft() or 0) - (b:GetLeft() or 0)) > 50, "control: the pill moved away from the overlay")
	r:clickOn(b)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "no request from an overlay that no longer covers the pill")
	T.clean(w)
end)
