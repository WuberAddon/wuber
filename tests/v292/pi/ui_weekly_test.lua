local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle weekly pop-up still appears after closing Show my week opened before it fired", function()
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
	ok(M.Show("this"), "Show my week opens before the pop-up timer fires")
	eq(M.Card().which, "this", "card is showing this week")
	w:advance(20)
	local got = M.Card().got
	got:GetScript("OnClick")(got)
	w:advance(1)
	ok(not M.Shown(), "this-week card closed")
	w:advance(60)
	ok(M.Shown(), "pending weekly recap pop-up appears after this-week card is closed")
	eq(M.Card().which, "last", "pop-up shows last week")
	T.clean(w)
end)
