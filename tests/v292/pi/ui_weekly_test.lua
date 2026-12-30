local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi weekly: Show my week closed, no card of last week comes after it (3.0.0)", function()
	local w = T.newWorld()
	local rideTime = os.time({ year = 2026, month = 11, day = 10, hour = 20 })
	local r = T.rider(w, T.TESTCHAR, {
		saved = {
			Wuber = {
				coach = true,
				newsSeen = "9.9.9",
				drive = { log = { rides = { rideTime .. ",5000,Anita Lift,Ratchet,t,5000" } } },
			},
		},
	})
	local M = r.W.Mod("UI.Weekly")
	w:advance(1)
	ok(M.Show("this"), "Show my week opens")
	eq(M.Card().which, "this", "card is showing this week")
	w:advance(20)
	local got = M.Card().got
	r:clickOn(got)
	w:advance(1)
	ok(not M.Shown(), "this-week card closed")
	w:advance(60)
	ok(not M.Shown(), "nothing comes by itself")
	ok(M.Show("last"), "last week can still be shown")
	eq(M.Card().which, "last", "and it is last week")
	T.clean(w)
end)
