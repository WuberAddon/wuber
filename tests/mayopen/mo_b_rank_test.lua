-- May-I-open, group b: the new-title card (since 3.0.0 from a click on its line in the open window) does not come at a login, one that a
-- cinematic closes is not seen, and the tip card waits for it (P4, P5).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


test("mayopen b: P4 the new title waits as a line for the open window; its card, closed by a cinematic, is not saved as seen", function()
	local w, c = L.fresh()
	local UI = c.W.UI
	local r = L.rankDue(c, 2)
	w:advance(20)
	ok(not L.pop(c) and not L.up(UI.state.rankCard), "(3.0.0) nothing comes with the window shut")
	eq(r.cardSeen, nil, "and nothing is marked seen")
	UI.Toggle(true)
	w:advance(3)
	ok(L.pop(c), "the open window says it")
	eq(r.cardSeen, nil, "the line alone does not use it up")
	c:clickOn(UI.state.pop)
	w:advance(1)
	local f = UI.state.rankCard
	ok(f and L.up(f), "a click brings the card")
	eq(r.cardSeen, 2, "setup: seen once it shows")
	L.cinematic(c, true)
	w:advance(1)
	ok(not L.up(f), "a cinematic puts it away")
	ok((r.cardSeen or 0) < 2, "a card the game closed is not seen")
	w:advance(5)
	ok(not L.up(f) and not L.pop(c), "and it stays away during the cinematic")
	L.cinematic(c, false)
	w:advance(5)
	if not UI.IsShown() then UI.Toggle(true) w:advance(3) end
	ok(L.pop(c), "the line says it again after the cinematic")
	c:clickOn(UI.state.pop)
	w:advance(1)
	ok(L.up(UI.state.rankCard), "and brings the card")
	eq(r.cardSeen, 2, "seen again once it is back")
	T.clean(w)
end)

test("mayopen b: P5 the tip waits for the title card", function()
	local w, c = L.settled()
	L.rankDue(c, 2)
	ok(c.W.UI.RankCard(), "setup: the title card is up")
	local okTip, why, who = c.W.UI.MayOpen("tip")
	eq(okTip, false, "the tip waits")
	eq(why, "other", "reason other")
	eq(who, "rank", "it names the title card")
	T.clean(w)
end)

test("mayopen b: P5b a tip a cinematic closes is not seen, and is the next one when the player asks again", function()
	local w, c = L.settled()
	local W = c.W
	local m = W.Mod("UI.TipTexts")
	m.list = { { id = "fly_or_summon", text = "Fly or summon? Wuber shows what flying costs and how long, before you book.", driver = false, screen = "home" },
		{ id = "passphrase", text = "Drivers can show a two-word passphrase, so you know you've got the right Warlock.", driver = false, screen = "ride" } }
	m.Show = function() return true end
	if W.UI.Fold then W.UI.Fold.Fits = function() return true end end
	local Tips = W.Mod("UI.Tips")
	W.UI.Toggle(true)
	w:advance(5)
	ok(Tips.ShowNow(), "asked for")
	w:advance(1)
	local card = Tips.Card()
	ok(card and L.up(card), "setup: the tip shows")
	L.cinematic(c, true)
	w:advance(1)
	ok(not L.up(card), "a cinematic puts it away")
	eq(W.db.tipsSeen and W.db.tipsSeen.fly_or_summon, nil, "not seen")
	L.cinematic(c, false)
	w:advance(4)
	ok(not L.up(Tips.Card()), "(3.0.0) it does not come back by itself")
	ok(Tips.ShowNow(), "asked for again")
	w:advance(1)
	ok(L.up(Tips.Card()), "it comes")
	eq(Tips.state.current.id, "fly_or_summon", "the same tip")
	T.clean(w)
end)
