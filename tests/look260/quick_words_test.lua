-- 2.6.1 step 10 (C5, C7, C8, D12): clearer words for network offline, wizard Skip tip, first-ride Pay when you land tip, and weekly driver line.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function hasVisible(c, text)
	for _, s in ipairs(c:visibleTexts()) do
		if s:find(text, 1, true) then return true end
	end
	return false
end

test("quick words 1 (C5): network offline message tells player what to do", function()
	local w = T.newWorld({ joinFails = true })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	-- (2.6.5: a failed join alone is no longer offline, whispers carry the network; the line is for a client that truly
	-- can't reach it, out of the channel and unable to send addon messages)
	r.W.net.cantSend = true
	r:slash("/wuber")
	w:advance(30)
	r.W.UI.Refresh(true)
	ok(hasVisible(r, "Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show."), "offline line tells player what to do")
	T.clean(w)
end)

test("quick words 2 (C7): the setup's big button and its way back say what they do", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	for _, n in ipairs({ "Mia Mage", "Wim Mage" }) do w:addBot(n, { spot = "Ratchet", class = "MAGE" }) end
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard")
	w:advance(1)
	local wz = d.W.Driver.ui.subs.wizard
	local function hover(b)
		local onEnter = b:GetScript("OnEnter")
		ok(type(onEnter) == "function", "it has an OnEnter tip hook")
		onEnter(b)
	end
	hover(wz.main)
	ok(hasVisible(d, "Fills in /invite: type their name and press Enter."), "Invite a friend: what it does")
	w:group({ T.ANITA, "Mia Mage", "Wim Mage" })
	w:advance(1)
	hover(wz.main)
	ok(hasVisible(d, "Everybody listed here is your clicker: they click the portal and never pay. Then you're open for riders."), "Start: who helps, and what comes then")
	hover(wz.back)
	ok(hasVisible(d, "Back to your driver console."), "the way back")
	T.clean(w)
end)

test("quick words 3 (C8): first-ride Pay when you land tip says driver opens trade and the gold goes in", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local UI = r.W.UI
	UI.Toggle(true)
	w:advance(3)
	UI.ReplayCoach() -- (Help > Replay: since 3.0.0 the guide comes only when it is asked for)
	for _ = 1, 400 do
		if UI.state.coach and UI.state.coaching then break end
		w:advance(0.05)
	end
	w:advance(1)
	UI.CoachStep(3)
	w:advance(0.5)
	local b = UI.state.coach
	ok(b and b:IsShown(), "coach step 3 is shown")
	eq(b.text:GetText(), "Pay when you land", "step 3 title")
	eq(b.line:GetText(), "Your driver opens a trade. Put the gold in. Click Trade.", "step 3 body")
	T.clean(w)
end)

test("quick words 4 (D12): weekly card driver line reads Verified summons: %s on both cards", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "9.9.9", weeklyRecap = false } } })
	T.settle(w)
	local W = r.W
	local M = W.Mod("UI.Weekly")
	local ch = W.Char()
	ch.rank = { n = 23, seen = {} }
	ch.weeks = { ["2026-11-09"] = 18 }
	M.Note()
	W.db.drive = { log = { rides = { os.time({ year = 2026, month = 11, day = 10, hour = 20 }) .. ",5000,Kim Lee,Ratchet,t,5000" } } }
	ok(M.Show("last"), "last week card shows")
	local lastLines = {}
	for _, l in ipairs(M.Card().lines or {}) do lastLines[#lastLines + 1] = l.text end
	local foundLast = false
	for _, s in ipairs(lastLines) do if s == "Verified summons: 5" then foundLast = true end end
	ok(foundLast, "last week card shows Verified summons: 5")
	M.Hide()
	ch.rank.n = 30
	ok(M.Show("this"), "this week card shows")
	local thisLines = {}
	for _, l in ipairs(M.Card().lines or {}) do thisLines[#thisLines + 1] = l.text end
	local foundThis = false
	for _, s in ipairs(thisLines) do if s == "Verified summons: 7" then foundThis = true end end
	ok(foundThis, "this week card shows Verified summons: 7")
	T.clean(w)
end)
