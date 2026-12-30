-- A fight begins while the driver drags the big button: the button is let go at once, so it does not follow the mouse through the fight.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S

test("v300 drag: a fight in the middle of dragging the big button lets it go; it stays where it was dropped and can be dragged again", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	T.goOnline(d, { price = 20000 })
	local B, b = d.W.Drive.Button, d.env.WuberDriveButton
	eq(B.StartDrag(), true, "control: the drag starts")
	eq(S[b].moving, true, "control: the button follows the mouse")
	w:enterCombat(d)
	ok(not S[b].moving, "the fight has begun: the button no longer follows the mouse")
	eq(B.StopDrag(), false, "the mouse let go in the fight: nothing is left to do")
	w:advance(1)
	w:leaveCombat(d)
	w:advance(1)
	ok(not S[b].moving, "nor after the fight")
	eq(B.StartDrag(), true, "it can be dragged again")
	eq(S[b].moving, true)
	eq(B.StopDrag(), true)
	ok(not S[b].moving, "and is let go with the mouse")
	eq(#w.violations, 0, "nothing the game refuses: " .. T.list(w.violations))
	T.clean(w)
end)
