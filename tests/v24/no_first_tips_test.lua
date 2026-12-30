-- 2.6.3 step 11a: no coach tips on a fresh install; 3.0.0: nor for anybody else by themselves; Help reaches the guide and the tips.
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

test("11a: the guide an older Wuber had not finished (coach = false) does not come by itself either; the saved value stays", function()
	for _, coach in ipairs({ "false", "true" }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = coach == "true" } } })
		openAndWait(w, r)
		w:advance(20)
		eq(tostring(r.W.db.coach), coach, "the saved value is kept")
		ok(not r.W.UI.state.coaching, "no guide")
		ok(not (r.W.UI.state.coach and H.visible(r.W.UI.state.coach)), "no card")
		T.clean(w)
	end
end)

test("11a: Help's Replay plays tip 1 and /wuber tips reaches tips", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	openAndWait(w, r)

	-- Help > Replay
	r.W.UI.OpenHelp()
	w:advance(1)
	local replay = r:button("Replay")
	ok(replay and H.visible(replay), "Replay button visible in Help")
	r:scrollIntoView(replay)
	w:advance(0.3)
	r:clickOn(replay)
	for _ = 1, 40 do w:advance(0.05) end
	eq(r.W.UI.state.coaching, true, "Replay starts coach guide")
	ok(r.W.UI.state.coach and H.visible(r.W.UI.state.coach), "coach card visible after Replay")
	ok(tostring(r.W.UI.state.coach.step:GetText()):find("^Tip 1 of "), "Replay starts at Tip 1")
	r.W.UI.EndCoach()
	w:advance(0.5)

	-- /wuber tips (3.0.0: Help has no row for it any more)
	r.env.SlashCmdList.WUBER("tips")
	w:advance(0.5)
	local card = r.W.Mod("UI.Tips").Card()
	ok(card and H.visible(card), "/wuber tips opens the tip card")
	T.clean(w)
end)
