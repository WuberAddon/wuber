-- Cases taken out of tests/r28/r28_o_why_test.lua when version 3 was split up: they look at the screens of the part "moments" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local clean = T.clean

local MIA = "Mia Runner"

test("r28 REC-01: /wuber why says why a milestone card is held back; nothing when none waits", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local W = r.W
	local Mom = W.Mod("UI.Moments")
	ok(type(Mom.WhyMilestone) == "function", "UI.Moments.WhyMilestone")
	eq(Mom.WhyMilestone(), nil, "nothing waits")
	local fight = true
	W.InCombat = function() return fight end
	W.UI.Celebrate("firstRide", { "firstRide" })
	w:advance(1)
	eq(Mom.popCount(), 1, "the card waits")
	ok(not (W.UI.state.pop and H.visible(W.UI.state.pop)), "no card in combat")
	eq(Mom.WhyMilestone(), "Milestone card: waits until combat ends.", "combat")
	fight = false
	W.ride = { id = "r28", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "accepted",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", service = "Mia's Rides" }
	w:advance(4)
	eq(Mom.popCount(), 1, "still waits during the ride")
	ok(not (W.UI.state.pop and H.visible(W.UI.state.pop)), "no card during the ride")
	eq(Mom.WhyMilestone(), "Milestone card: waits until your ride ends.", "ride")
	W.ride = nil
	w:advance(4)
	eq(Mom.popCount(), 0, "shown once allowed")
	ok(W.UI.state.pop and H.visible(W.UI.state.pop), "the card is up")
	eq(Mom.WhyMilestone(), nil, "shown: nil")
	W.UI.Celebrate("firstRide", { "firstRide" })
	eq(Mom.WhyMilestone(), "Milestone card: waits until the card on screen closes.", "another card up")
	clean(w)
end)
