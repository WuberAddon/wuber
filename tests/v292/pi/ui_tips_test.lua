local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("v292 pi tips: /wuber tips restarts from tip 1 after the last tip", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	local W = c.W
	local Mod = W.Mod("UI.Tips")
	w:advance(2)
	local list = Mod.Eligible()
	ok(#list >= 2, "at least two eligible tips")
	W.db.tipsSeen = {}
	for i = 1, #list - 1 do
		W.db.tipsSeen[list[i].id] = true
	end
	W.UI.Toggle(true)
	w:advance(5)
	ok(not H.visible(Mod.Card()), "no tip by itself (3.0.0)")
	ok(Mod.ShowNow(), "asked for in Help")
	w:advance(1)
	local card = Mod.Card()
	ok(H.visible(card), "the last tip shows")
	eq(Mod.state.current and Mod.state.current.id, list[#list].id, "showing the last tip")
	c:clickOn(card.next)
	eq(Mod.state.current, nil, "past the last tip: done line is up")
	W.SlashCommand("tips")
	w:advance(1)
	ok(H.visible(card), "/wuber tips shows a tip card")
	eq(Mod.state.current and Mod.state.current.id, list[1].id, "/wuber tips restarts from the first tip")
	T.clean(w)
end)
