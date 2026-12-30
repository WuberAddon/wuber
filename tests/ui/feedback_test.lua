-- Tests of 2.6.4 step 09a: Send feedback from inside the game (UI.Bug feedback sheet + Help row + login pruning).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function sent(w)
	return #w.addonLog + #w.whispers + #(w.chatPosts or {})
end

local function keyCount(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

test("ui.feedback: Help has Got an idea? row in Simple and Advanced modes; clicking Send feedback opens the sheet", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.env.WuberHelperData = {} -- (3.0.0: the row is there only where the Wuber Helper runs)
	local W, UI = r.W, r.W.UI
	-- Simple mode: Help row is visible
	W.db.advanced = false
	eq(W.Advanced(), false, "Simple mode")
	UI.Toggle(true)
	w:advance(3)
	UI.OpenHelp("settings")
	w:advance(1)
	local fb = UI.settings.help and UI.settings.help.feedback
	ok(fb and H.visible(fb), "Send feedback button is visible in Simple mode")
	ok(fb.wuberTip and fb.wuberTip.title, "Send feedback button has a tooltip")
	ok(UI.settings.help.feedbackRow and UI.settings.help.feedbackRow.title:GetText() == W.L["Got an idea?"], "Got an idea? heading")
	ok(UI.settings.help.feedbackRow.sub:GetText() == W.L["Tell us what would make Wuber better."], "row body")
	ok(r:scrollIntoView(fb), "player scrolls to the Send feedback row")
	r:clickOn(fb)
	ok(UI.Bug.FeedbackShown(), "clicking Send feedback opens the feedback sheet")
	w:advance(3)
	local f = UI.Bug.feedbackFrame
	ok(f and H.visible(f), "feedback sheet is visible")
	r:pressEscape()
	ok(not UI.Bug.FeedbackShown(), "Escape closes the feedback sheet")
	-- Advanced mode: Help row is also visible
	W.db.advanced = true
	eq(W.Advanced(), true, "switched to Advanced mode")
	UI.OpenHelp("settings")
	w:advance(1)
	ok(H.visible(UI.settings.help.feedback), "Send feedback button is visible in Advanced mode")
	ok(r:scrollIntoView(UI.settings.help.feedback), "player scrolls to Send feedback in Advanced mode")
	r:clickOn(UI.settings.help.feedback)
	ok(UI.Bug.FeedbackShown(), "clicking Send feedback opens the sheet in Advanced mode")
	w:advance(3)
	-- UI.MayOpen popups are suppressed while the feedback sheet is open
	local mayOk, mayWhy, mayWho = UI.MayOpen("tip")
	eq(mayOk, false, "UI.MayOpen is blocked while feedback sheet is open")
	eq(mayWhy, "other", "UI.MayOpen reason is other")
	eq(mayWho, "bug", "UI.MayOpen reports bug sheet open")
	-- Opening Bug report closes Feedback sheet, and vice versa
	ok(UI.Bug.Open(), "Bug.Open opens bug report")
	ok(UI.Bug.Shown(), "Bug report is shown")
	ok(not UI.Bug.FeedbackShown(), "Feedback sheet closed when Bug report opened")
	ok(UI.Bug.OpenFeedback(), "Bug.OpenFeedback opens feedback sheet")
	ok(UI.Bug.FeedbackShown(), "Feedback sheet is shown")
	ok(not UI.Bug.Shown(), "Bug report closed when Feedback sheet opened")
	w:advance(3)
	r:clickOn(UI.Bug.feedbackFrame.close)
	ok(not UI.Bug.FeedbackShown(), "Close button closes the feedback sheet")
	T.clean(w)
end)

test("ui.feedback: typing and pressing Send saves {id, at, ver, text}, shows status, sends nothing, and is excluded from bug report", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.env.WuberHelperData = {} -- (3.0.0: the row is there only where the Wuber Helper runs)
	local W, UI = r.W, r.W.UI
	local before = sent(w)
	UI.OpenHelp("settings")
	w:advance(1)
	r:scrollIntoView(UI.settings.help.feedback)
	ok(r:scrollIntoView(UI.settings.help.feedback), "player scrolls to Send feedback in Advanced mode")
	r:clickOn(UI.settings.help.feedback)
	w:advance(3)
	local f = UI.Bug.feedbackFrame
	r:type(f.note.edit, "  Add a sound when a driver is near.  ", false)
	r:clickOn(f.send)
	eq(sent(w), before, "nothing sent to chat, whispers or addon messages")
	eq(f.note:Text(), "", "field clears after Send")
	ok(f.status:IsShown() and f.status:GetText() == W.L["Sent next time the Wuber Helper runs."], "status line shown after Send")
	local list = r.env.WuberDB and r.env.WuberDB.feedback
	eq(type(list), "table", "WuberDB.feedback is a table")
	eq(#list, 1, "one feedback entry saved")
	local e = list[1]
	eq(keyCount(e), 4, "entry has only 4 fields (id, at, ver, text)")
	ok(type(e.id) == "string" and e.id:match("^%d+%-%d%d%d%d%d%d$") ~= nil, "id is time()-sixdigits: " .. tostring(e.id))
	eq(type(e.at), "number", "at is a number")
	eq(e.ver, W.VERSION, "ver is W.VERSION")
	eq(e.text, "Add a sound when a driver is near.", "text is trimmed")
	-- Bug report must not pick up saved feedback messages
	local report = UI.Bug.Report("")
	ok(not report:find("Add a sound when a driver is near.", 1, true), "bug report does not include saved feedback")
	T.clean(w)
end)

test("ui.feedback: empty/all-space saves nothing; over 500 chars is cut to 500; 6th drops oldest", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI
	UI.Bug.OpenFeedback()
	w:advance(3)
	local f = UI.Bug.feedbackFrame
	-- Empty
	r:type(f.note.edit, "", false)
	r:clickOn(f.send)
	eq(#(r.env.WuberDB.feedback or {}), 0, "empty message saves nothing")
	ok(not f.status:IsShown(), "status stays hidden on empty send")
	-- All-space
	r:type(f.note.edit, "   \t\n  ", false)
	r:clickOn(f.send)
	eq(#(r.env.WuberDB.feedback or {}), 0, "all-space message saves nothing")
	ok(not f.status:IsShown(), "status stays hidden on all-space send")
	-- Over 500 chars
	local long = string.rep("a", 550)
	r:type(f.note.edit, long, false)
	r:clickOn(f.send)
	eq(#r.env.WuberDB.feedback, 1, "long message saved")
	eq(#r.env.WuberDB.feedback[1].text, 500, "message over 500 chars is cut to 500")
	-- 6th message drops oldest
	for i = 2, 6 do
		r:type(f.note.edit, "msg " .. i, false)
		r:clickOn(f.send)
	end
	local list = r.env.WuberDB.feedback
	eq(#list, 5, "at most 5 waiting")
	eq(list[1].text, "msg 2", "oldest (500-char msg 1) was dropped")
	eq(list[5].text, "msg 6", "newest kept at end")
	T.clean(w)
end)

test("ui.feedback: login clears ids in WuberHelperData.feedbackSent and entries older than 30 days", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, {
		saved = {
			Wuber = {
				feedback = {
					{ id = "100-111111", at = H.EPOCH - 31 * 86400, ver = "2.6.4", text = "too old" },
					{ id = "200-222222", at = H.EPOCH - 29 * 86400, ver = "2.6.4", text = "29 days stays" },
					{ id = "300-333333", at = H.EPOCH - 100, ver = "2.6.4", text = "sent one" },
					{ id = "400-444444", at = H.EPOCH - 50, ver = "2.6.4", text = "unsent stays" },
				},
			},
		},
	})
	r.env.WuberHelperData = {
		helper = "1.0.8",
		feedbackSent = "300-333333,999-999999",
	}
	T.settle(w)
	local list = r.env.WuberDB.feedback
	eq(#list, 2, "two entries remain (31-day and sent removed)")
	eq(list[1].id, "200-222222", "29-day entry stays")
	eq(list[2].id, "400-444444", "unsent entry stays")
	T.clean(w)
end)

test("ui.feedback: missing, older (no feedbackSent), or non-string WuberHelperData.feedbackSent changes nothing and raises no error", function()
	local cases = {
		{ name = "nil WuberHelperData", helperData = nil },
		{ name = "Helper 1.0.7 without feedbackSent", helperData = { helper = "1.0.7" } },
		{ name = "non-string feedbackSent", helperData = { helper = "1.0.8", feedbackSent = 12345 } },
		{ name = "malformed WuberHelperData string", helperData = "not a table" },
	}
	for _, c in ipairs(cases) do
		local w = T.newWorld()
		local r = T.rider(w, nil, {
			saved = {
				Wuber = {
					feedback = {
						{ id = "500-555555", at = H.EPOCH - 60, ver = "2.6.4", text = "keep me" },
					},
				},
			},
		})
		r.env.WuberHelperData = c.helperData
		T.settle(w)
		eq(r.W.lastError, nil, c.name .. ": no error")
		eq(#r.env.WuberDB.feedback, 1, c.name .. ": entry kept")
		eq(r.env.WuberDB.feedback[1].id, "500-555555", c.name .. ": same entry")
		T.clean(w)
	end
end)

test("ui.feedback: multi-byte UTF-8 text is cut by codepoints (max 500 chars), never splitting a sequence", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI
	UI.Bug.OpenFeedback()
	w:advance(3)
	local f = UI.Bug.feedbackFrame
	local ch = "\195\164" -- 2-byte UTF-8 'ä'
	r:type(f.note.edit, string.rep(ch, 505), false)
	r:clickOn(f.send)
	local list = r.env.WuberDB and r.env.WuberDB.feedback
	eq(#list, 1, "UTF-8 message saved")
	eq(list[1].text, string.rep(ch, 500), "505 2-byte chars truncated to 500 UTF-8 characters (1000 bytes), not 500 bytes")
	T.clean(w)
end)
