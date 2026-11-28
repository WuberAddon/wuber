-- May-I-open, phase B, group i: a cinematic that closes the What's new card or the first-open guide does not count them as seen;
-- both come back (UI.GameClosed's MAYOPEN_CLOSED). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

test("mayopen i: P18 a cinematic puts the What's new card away unseen, and it comes back", function()
	local w, c = L.fresh({ Wuber = { coach = true, newsSeen = "1.0.0" } })
	w:advance(20)
	local news = rawget(c.env, "WuberNewsCard")
	ok(news and L.up(news), "the What's new card shows")
	L.cinematic(c, true)
	w:advance(2)
	ok(not L.up(news), "not on screen in the cinematic")
	L.cinematic(c, false)
	w:advance(40)
	ok(L.up(news), "back after the cinematic")
	ok(c.W.db.newsSeen == "1.0.0", "not counted as seen")
	T.clean(w)
end)

test("mayopen i: P19 a cinematic stops the first-open guide for now, never done, and it comes back", function()
	local w, c = L.settled({ Wuber = {} })
	local UI = c.W.UI
	UI.Toggle(true)
	w:advance(8)
	local ui = UI.state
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

-- guard: a fight already stops the guide and puts the card away (passes before the change)
test("mayopen i: P18 guard: a fight puts the What's new card away", function()
	local w, c = L.fresh({ Wuber = { coach = true, newsSeen = "1.0.0" } })
	w:advance(20)
	local news = rawget(c.env, "WuberNewsCard")
	ok(news and L.up(news), "the What's new card shows")
	w:enterCombat(c)
	w:advance(1)
	ok(not L.up(news), "not on screen in the fight")
	T.clean(w)
end)
