-- May-I-open, group b: the new-title card waits for the login delay, a cinematic that closes it is not seen, and the tip card waits for it (P4, P5).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


test("mayopen b: P4 the title card waits after login and a cinematic that closes it does not save it as seen", function()
	local w, c = L.fresh()
	local r = L.rankDue(c, 2)
	eq(c.W.UI.RankCard(), nil, "not in the first moments after login")
	eq(r.cardSeen, nil, "and not marked seen")
	w:advance(5)
	local f = c.W.UI.state.rankCard
	ok(f and L.up(f), "the card is up after the login delay")
	eq(r.cardSeen, 2, "setup: seen once it shows")
	L.cinematic(c, true)
	w:advance(1)
	ok(not L.up(f), "a cinematic puts it away")
	ok((r.cardSeen or 0) < 2, "a card the game closed is not seen")
	w:advance(5)
	ok(not L.up(f), "and it stays away during the cinematic")
	L.cinematic(c, false)
	w:advance(5)
	ok(L.up(f), "it comes back after the cinematic")
	eq(r.cardSeen, 2, "seen again once it is back")
	T.clean(w)
end)

test("mayopen b: P5 the login tip waits for the title card", function()
	local w, c = L.settled()
	L.rankDue(c, 2)
	ok(c.W.UI.RankCard(), "setup: the title card is up")
	local okTip, why, who = c.W.UI.MayOpen("tip")
	eq(okTip, false, "the tip waits")
	eq(why, "other", "reason other")
	eq(who, "rank", "it names the title card")
	T.clean(w)
end)

test("mayopen b: P5b the login tip card a cinematic closes is not seen and comes back", function()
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
	local card = Tips.Card()
	ok(card and L.up(card), "setup: the tip shows")
	L.cinematic(c, true)
	w:advance(1)
	ok(not L.up(card), "a cinematic puts it away")
	eq(W.db.tipsSeen and W.db.tipsSeen.fly_or_summon, nil, "not seen")
	L.cinematic(c, false)
	w:advance(4)
	ok(Tips.Card() and L.up(Tips.Card()), "the same tip comes back")
	T.clean(w)
end)
