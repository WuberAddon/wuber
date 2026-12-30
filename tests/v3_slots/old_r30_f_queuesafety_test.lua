-- Cases taken out of tests/r30/r30_f_queuesafety_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("r30 F HUNT-05: the queue line and the PvP warning card are one under the other, not on top of each other", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local ANA = "Ana Smith"
	r.W.ride = { id = "r30f", driver = ANA, driverKey = key(ANA), dest = "Ratchet", price = 5000, state = "accepted",
		at = r.env.GetTime(), position = 2, eta = 50, ritual = { danger = 3 } }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	local s = r.W.UI.state.screens.found
	ok(H.visible(s.queue) and #r:findText("in line") > 0, "control: the queue line shows")
	ok(H.visible(s.alert) and #r:findText("enemy players") > 0, "control: the PvP warning card shows")
	local q, al, act = H.rect(s.queue), H.rect(s.alert), H.rect(s.action)
	ok(q.b + q.h <= al.b + 0.5 or al.b + al.h <= q.b + 0.5, "one is under the other: they do not overlap")
	ok(math.min(q.b, al.b) >= act.b + act.h - 0.5, "and both end over the big button")
	T.clean(w)
end)
