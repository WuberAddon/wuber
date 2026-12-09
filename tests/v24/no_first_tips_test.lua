-- 2.6.3 step 11a: no coach tips on a fresh install; saved coach=false keeps them; Replay and Help still reach tips.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function openAndWait(w, r)
	T.settle(w)
	r.W.UI.Toggle(true)
	for _ = 1, 80 do
		w:advance(0.05)
	end
end

test("11a: fresh install first open shows no coach tip", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	openAndWait(w, r)
	eq(r.W.db.coach, true, "fresh install sets db.coach = true")
	ok(not r.W.UI.state.coaching, "no coach guide on first open")
	ok(not (r.W.UI.state.coach and H.visible(r.W.UI.state.coach)), "coach card not visible")
	local tipsCard = r.W.Mod("UI.Tips").Card()
	ok(not (tipsCard and H.visible(tipsCard)), "login tip card stays hidden on fresh install")
	local news = r.W.Mod("UI.WhatsNew")
	local newsCard = news.Card()
	ok(not (newsCard and H.visible(newsCard)), "What's new card stays hidden on fresh install")
	eq(news.Pending(), nil, "What's new is not pending on fresh install")
	ok(r.W.db.newsSeen ~= nil, "fresh install records newsSeen quietly")
	T.clean(w)
end)

test("11a: fresh install then second login still shows no coach tip", function()
	local w1 = T.newWorld()
	local r1 = T.rider(w1, T.TESTCHAR, { simple = true })
	openAndWait(w1, r1)
	local saved = { Wuber = r1.env.WuberDB, WuberChar = r1.env.WuberCharDB }
	T.clean(w1)

	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { saved = saved })
	openAndWait(w2, r2)
	eq(r2.W.db.coach, true, "second login keeps db.coach = true")
	ok(not r2.W.UI.state.coaching, "no coach guide on second login")
	ok(not (r2.W.UI.state.coach and H.visible(r2.W.UI.state.coach)), "coach card not visible on second login")
	T.clean(w2)
end)

test("11a: saved coach = false opens tip 1, saved coach = true opens nothing", function()
	local w1 = T.newWorld()
	local r1 = T.rider(w1, T.TESTCHAR, { saved = { Wuber = { coach = false } } })
	openAndWait(w1, r1)
	eq(r1.W.db.coach, false, "saved coach = false is kept")
	eq(r1.W.UI.state.coaching, true, "coach guide starts when saved coach = false")
	ok(r1.W.UI.state.coach and H.visible(r1.W.UI.state.coach), "coach card is visible")
	ok(tostring(r1.W.UI.state.coach.step:GetText()):find("^Tip 1 of "), "starts at Tip 1")
	T.clean(w1)

	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	openAndWait(w2, r2)
	eq(r2.W.db.coach, true, "saved coach = true is kept")
	ok(not r2.W.UI.state.coaching, "no coach guide when saved coach = true")
	T.clean(w2)
end)

test("11a: Settings Replay plays tip 1 and Help Show a tip reaches tips", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	openAndWait(w, r)

	-- Settings > Riding > Replay
	r.W.UI.OpenSettings("riding")
	w:advance(0.5)
	local replay = r:button("Replay")
	ok(replay and H.visible(replay), "Replay button visible in Settings > Riding")
	r:clickOn(replay)
	for _ = 1, 40 do w:advance(0.05) end
	eq(r.W.UI.state.coaching, true, "Replay starts coach guide")
	ok(r.W.UI.state.coach and H.visible(r.W.UI.state.coach), "coach card visible after Replay")
	ok(tostring(r.W.UI.state.coach.step:GetText()):find("^Tip 1 of "), "Replay starts at Tip 1")
	r.W.UI.EndCoach()
	w:advance(0.5)

	-- Help > Show a tip
	r.W.UI.OpenHelp()
	w:advance(0.5)
	local h = r.W.UI.settings and r.W.UI.settings.help
	if h and h.clip then
		local mw = h.clip:GetScript("OnMouseWheel")
		if mw then for _ = 1, 20 do mw(h.clip, -1) end end
	end
	w:advance(1)
	local tipBtn = r:button("Show a tip")
	ok(tipBtn and H.visible(tipBtn), "Show a tip button visible in Help")
	r:clickOn(tipBtn)
	w:advance(0.5)
	local card = r.W.Mod("UI.Tips").Card()
	ok(card and H.visible(card), "Help Show a tip opens tip card")
	T.clean(w)
end)
