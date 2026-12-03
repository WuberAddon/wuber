-- Red-team a: a secure overlay left over a closed window in a fight (the lockdown came before the fight's event, so it
-- could not be put away: see tests/r46/r46_k_combatrequest_test.lua) must not act on a click that lands on nothing.
-- The Request overlay is guarded; the Cancel overlay and the GO ONLINE overlay are not: a click in the world where the
-- window used to be cancels the booked ride, or takes the driver online.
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

-- the lockdown is already on when PLAYER_REGEN_DISABLED reaches the addon: overlays cannot be put away
local function fightLocked(r)
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
end

test("red-team a: the Cancel overlay over a closed window in a fight does not cancel the ride", function()
	local w, r = setup()
	T.requestVia(r, AKEY)
	w:advance(1)
	r.W.UI.SyncSecure()
	local b = r.env.WuberCancelButton
	ok(b and H.visible(b), "control: the Cancel overlay is over its pill before the fight")
	local state0 = T.rideState(r)
	ok(state0 ~= nil, "control: a ride is booked")
	fightLocked(r)
	w:advance(1)
	ok(H.visible(b), "control: the overlay is still up in the fight (it cannot be hidden)")
	r.W.UI.Toggle()
	w:advance(1)
	ok(not (r.W.UI.state.win and r.W.UI.state.win:IsShown()), "the window is closed")
	if H.visible(b) then r:clickOn(b) w:advance(1) end
	eq(T.rideState(r), state0, "the ride was not cancelled by a click on an overlay over nothing")
	T.clean(w)
end)

test("red-team a: the GO ONLINE overlay over a closed window in a fight does not take the driver online", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:advance(15)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(2)
	local b = d.env.WuberGoButton
	ok(b and H.visible(b), "control: the GO overlay is over its pill before the fight")
	ok(not d.W.Drive.IsOpen(), "control: the driver is closed")
	fightLocked(d)
	w:advance(1)
	d.W.UI.Toggle()
	w:advance(1)
	ok(not (d.W.UI.state.win and d.W.UI.state.win:IsShown()), "the window is closed")
	if H.visible(b) then d:clickOn(b) w:advance(1) end
	ok(not d.W.Drive.IsOpen(), "a click on an overlay over nothing did not open the driver for business")
	T.clean(w)
end)
