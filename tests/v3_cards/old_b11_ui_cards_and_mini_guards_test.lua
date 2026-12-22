-- Cases taken out of tests/mutation/b11_ui_cards_and_mini_guards_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- guards Wuber/UI/WhatsNew.lua:435 (cmp ==->~=: MAYOPEN_CLOSED only hides What's new for cinematic)
test("mutation b11 whatsnew: MAYOPEN_CLOSED with non-cinematic reason does not hide What's new card", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "1.0.0" } } })
	w:advance(20)
	local news = rawget(c.env, "WuberNewsCard")
	ok(news and news:IsShown(), "What's new card is shown")

	c.W.Fire("MAYOPEN_CLOSED", "other")
	w:advance(0.5)
	ok(news:IsShown(), "non-cinematic MAYOPEN_CLOSED leaves What's new card shown")
	T.clean(w)
end)
