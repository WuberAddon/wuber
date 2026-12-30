-- May-I-open, phase B, group i: a cinematic that closes the guide (3.0.0: it comes only from Replay in Help) does not count it as seen;
-- it comes back (UI.GameClosed's MAYOPEN_CLOSED). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

test("mayopen i: P19 a cinematic stops the guide for now, never done, and it comes back", function()
	local w, c = L.settled({ Wuber = {} })
	local UI = c.W.UI
	UI.Toggle(true)
	w:advance(8)
	local ui = UI.state
	ok(not ui.coaching, "it does not come by itself")
	UI.ReplayCoach()
	w:advance(8)
	ok(ui.coaching and ui.coach and L.up(ui.coach), "the guide is up")
	L.cinematic(c, true)
	w:advance(2)
	ok(not ui.coaching, "the guide stopped for now")
	ok(c.W.db.coach ~= true, "not done")
	L.cinematic(c, false)
	w:advance(8)
	ok(ui.coaching and L.up(ui.coach), "the guide is back after the cinematic")
	T.clean(w)
end)

