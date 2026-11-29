-- May-I-open, group k: the bell's answer shows at once while the What's new card is open, and a held background note
-- is kept until that card closes (it is not dropped after two minutes).
-- Proof: the first test fails on a tree where the bell's answer is a background note; the second where a held note is dropped.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

-- a rider who just updated: the What's new card is open (login tips off, so nothing else covers the window)
local function withNewsCard()
	local w, c = L.fresh({ Wuber = { coach = true, tipsOn = false, newsSeen = "1.0.0" } })
	w:advance(20)
	local news = rawget(c.env, "WuberNewsCard")
	ok(news and L.up(news), "the What's new card is open")
	return w, c, news
end

test("mayopen k: the bell's answer shows at once with the What's new card open (a real click)", function()
	local w, c, news = withNewsCard()
	local UI = c.W.UI
	UI.Toggle(true)
	w:advance(3)
	UI.state.filter = UI.state.filter or {}
	UI.state.filter.place = "Ironforge"
	UI.Refresh(true)
	w:advance(2)
	local bell = UI.state.screens.home.empty.watch
	ok(bell and L.up(bell), "the Tell me button is on screen")
	c:clickOn(bell)
	w:advance(1)
	eq(UI.ToastShowing(), true, "the answer is on screen at once")
	eq(UI.IsWatching("Ironforge"), true, "the place is watched")
	ok(L.up(news), "the What's new card is still open")
	T.clean(w)
end)

test("mayopen k: a held background note shows when the card closes, even after more than two minutes", function()
	local w, c, news = withNewsCard()
	local UI = c.W.UI
	UI.Toast("Mia is online · 5g to Undercity", "fav")
	w:advance(1)
	eq(UI.ToastShowing(), false, "held behind the card")
	w:advance(130)
	ok(L.up(news), "the card is still open after 130 seconds")
	eq(UI.ToastShowing(), false, "still held")
	news:Hide()
	w:advance(3)
	eq(UI.ToastShowing(), true, "the note shows once the card is closed")
	T.clean(w)
end)
