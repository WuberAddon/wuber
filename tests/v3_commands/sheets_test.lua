-- Version 3, UI.Bug: the sheets of Bug report (/wuber bug, improve, netreport) and Send feedback. Mod.Data for every state (the
-- window is never built), Mod.Acts, and what the one drawing makes of them. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function has(text, part, what) ok(type(text) == "string" and text:find(part, 1, true), (what or part) .. ": " .. tostring(text)) end

local function start(driver, opts)
	local w = T.newWorld()
	local c = driver and T.driver(w, T.ANITA) or T.rider(w, nil, opts)
	T.settle(w)
	return w, c, c.W, c.W.UI, c.W.Mod("UI.Bug")
end
local function sent(w) return #w.addonLog + #w.whispers + #(w.chatPosts or {}) end

-- a value as text, tables by sorted key
local function dump(v)
	if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

---------------------------------------------------------------------------
-- The data
---------------------------------------------------------------------------

test("v3 sheets data: the bug report: two steps, the text; a tick once it was copied; the Mac has its own key", function()
	local w, c, _, UI, Mod = start()
	local d = Mod.Data({ mode = "bug", report = "the text" })
	eq(d.title, "Bug report") eq(d.step1, "1. Press Ctrl+C") eq(d.step2, "2. Paste it at wuber.io/bug")
	eq(d.report, "the text") eq(d.copied, false)
	for _, k in ipairs({ "other", "ask", "askTitle", "askTip", "under", "sent", "main" }) do eq(d[k], nil, "nothing else is said: " .. k) end
	d = Mod.Data({ mode = "bug", report = "the text", copied = true }, d)
	eq(d.copied, true)
	c.env.IsMacClient = function() return true end
	eq(Mod.Data({ mode = "bug", report = "" }).step1, "1. Press Cmd+C")
	c.env.IsMacClient = function() return false end
	eq(Mod.Data({ mode = "bug", report = "" }).step1, "1. Press Ctrl+C")
	ok(not UI.IsShown(), "control: the window was never opened")
	T.clean(w)
end)

test("v3 sheets data: unsure requests and the network report have no sheet of their own: the same one, whose text has the figures, full and empty", function()
	local w, _, W, UI = start()
	for _, k in ipairs({ "Open", "Shown", "Close" }) do
		ok(UI.Bug[k .. "Improve"] == nil or UI.Bug[k .. "Improve"] == UI.Bug[k], k)
		ok(UI.Bug[k .. "NetReport"] == nil or UI.Bug[k .. "NetReport"] == UI.Bug[k], k)
	end
	ok(UI.Bug.OpenImprove == UI.Bug.Open and UI.Bug.OpenNetReport == UI.Bug.Open, "both open the one report")
	W.Drive.UnsureLog = function() return {}, true end
	ok(not UI.Bug.Report():find("unsure requests", 1, true), "none kept: no word of it")
	W.Drive.UnsureLog = function() return { "lf summon tanaris" }, true end
	has(UI.Bug.Report(), "Kept on this PC, not in here (words of the chat): 1 unsure requests")
	ok(not UI.Bug.Report():find("tanaris", 1, true), "its words stay here")
	local real = W.net
	W.net = nil
	has(UI.Bug.Report(), "\nNetwork figures:\nnone yet")
	W.net = real
	W.NetCount("s", "D")
	has(UI.Bug.Report(), "\nNetwork figures:\nWNR1 v=" .. W.VERSION)
	T.clean(w)
end)

test("v3 sheets data: Send feedback: off with a reason until something is typed, and the line after it was kept", function()
	local w, _, _, _, Mod = start()
	local d = Mod.Data({ mode = "feedback", note = "" })
	eq(d.title, "Send feedback") eq(d.ask, "What would make Wuber better?") eq(d.step1, nil) eq(d.step2, nil) eq(d.other, nil) eq(d.report, nil) eq(d.sent, nil)
	has(d.under, "The Wuber Helper sends it after you log out or /reload.")
	eq(d.main.label, "Send") eq(d.main.off, "Type something first.")
	d = Mod.Data({ mode = "feedback", note = " \n\t " }, d)
	ok(d.main.off, "spaces are nothing typed")
	d = Mod.Data({ mode = "feedback", note = "More maps" }, d)
	eq(d.main.off, nil) eq(d.main.act, "send") eq(d.main.arg, "More maps")
	d = Mod.Data({ mode = "feedback", note = "", sent = true }, d)
	eq(d.sent, "Sent next time the Wuber Helper runs.") ok(d.main.off, "and off again")
	d = Mod.Data({ mode = "bug", note = "" }, d)
	eq(d.ask, nil, "nothing of the other sheet is left") eq(d.sent, nil) eq(d.under, nil)
	T.clean(w)
end)

test("v3 sheets data: the same answer twice, nothing changed and nothing sent", function()
	local w, c, W, UI, Mod = start(true)
	W.NetCount("s", "D")
	local before, db, net = sent(w), dump(c.env.WuberDB), dump(W.net)
	for _, mode in ipairs({ "bug", "feedback" }) do
		local one = dump(Mod.Data({ mode = mode, note = "x", report = "y" }))
		eq(dump(Mod.Data({ mode = mode, note = "x", report = "y" })), one, mode .. ": the same again")
	end
	eq(UI.Bug.Report(), UI.Bug.Report(), "the text: the same again")
	eq(sent(w), before, "nothing sent") eq(dump(c.env.WuberDB), db, "nothing saved") eq(dump(W.net), net, "the figures are as they were")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The acts
---------------------------------------------------------------------------

test("v3 sheets acts: send keeps the words, says no to none; the network report counts the drivers heard until now", function()
	local w, c, W, UI, Mod = start()
	local yes, why = UI.Act(Mod, "send", "  ")
	eq(yes, false) eq(why, "empty") eq(#(c.env.WuberDB.feedback or {}), 0)
	eq(UI.Act(Mod, "send", " More maps "), true)
	eq(c.env.WuberDB.feedback[1].text, "More maps")
	local n, real = 0, W.NetSample
	W.NetSample = function() n = n + 1 return real() end
	UI.Bug.OpenFeedback() eq(n, 0)
	UI.Bug.Open() eq(n, 1)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The drawing
---------------------------------------------------------------------------

-- each field of the data, another value: the sheet has to show it
test("v3 sheets: every field of the data is drawn, and drawn again when it changes", function()
	local w, _, _, UI, Mod = start()
	local real, over = Mod.Data, {}
	Mod.Data = function(arg, out)
		out = real(arg, out)
		for k, v in pairs(over) do if k == "copied" then out.copied = true elseif k == "label" then out.main.label = v else out[k] = v end end
		return out
	end
	local function read(f)
		if f.copy then
			return { title = f.title:GetText(), step1 = f.step1:GetText(), step2 = f.step2:GetText(), report = f.copy:Text(),
				copied = f.tick:IsShown() and "Another copied" or "none", reportTitle = f.copy.edit.wuberTip.title(), reportTip = f.copy.edit.wuberTip.text() }
		end
		return {
			title = f.title:GetText(), ask = f.noteLbl:GetText(), askTitle = f.note.edit.wuberTip.title(), under = f.info:GetText(),
			sent = f.status:GetText(), label = f.main.label:GetText(), askTip = f.note.edit.wuberTip.text(),
		}
	end
	local function check(open, frame, fields)
		over = {}
		open() w:advance(1)
		local f = frame()
		for _, k in ipairs(fields) do
			ok(read(f)[k] ~= "Another " .. k, "control: " .. k)
			over = { [k] = "Another " .. k }
			open()
			eq(read(f)[k], "Another " .. k, k)
		end
	end
	check(UI.Bug.Open, function() return UI.Bug.frame end, { "title", "step1", "step2", "report", "copied" })
	-- (the box's tooltip says the title and the first step)
	over = { title = "Another title", step1 = "Another step1" }
	UI.Bug.Open()
	eq(read(UI.Bug.frame).reportTitle, "Another title") eq(read(UI.Bug.frame).reportTip, "Another step1")
	check(UI.Bug.OpenFeedback, function() return UI.Bug.feedbackFrame end, { "title", "ask", "askTitle", "askTip", "under", "sent", "label" })
	T.clean(w)
end)

local function inside(outer, inner, what)
	local o, i = H.rect(outer), H.rect(inner)
	ok(i.l >= o.l - 0.6 and i.b >= o.b - 0.6 and i.l + i.w <= o.l + o.w + 0.6 and i.b + i.h <= o.b + o.h + 0.6, what)
end

test("v3 sheets: the steps stand over the box with the report, which takes what is left over, folded and wide; the feedback's box grows with its words", function()
	local w, c, W, UI = start(false, { screenW = 1920, screenH = 1080, wide = true }) -- (room to unfold)
	W.db.coach = true -- (the first-open guide keeps it folded)
	UI.Toggle(true) w:advance(8) -- (past the splash)
	UI.SelectTab("Ride")
	local f
	local function check(what)
		w:advance(1)
		f = UI.Bug.frame
		eq(f.column.scroll.max, 0, what .. ": all of it is in sight, the box scrolls by itself")
		local body = H.rect(f.body)
		local k = body.h / f.body:GetHeight()
		local last
		for _, name in ipairs({ "step1", "step2", "copy" }) do
			local r = H.rect(f[name])
			ok(H.visible(f[name]), what .. ": " .. name .. " shows")
			inside(f.body, f[name], what .. ": " .. name .. " stands inside the sheet")
			if last then ok(r.b + r.h <= last.b + 0.6, what .. ": " .. name .. " stands under the one before") end
			last = r
		end
		for _, name in ipairs({ "step1", "step2" }) do ok(H.truncation(f[name], true) == nil, what .. ": " .. name .. " is whole") end
		ok(last.h / k >= 120, what .. ": the report has room: " .. last.h / k)
		ok(math.abs(last.b - body.b - 16 * k) < 1.5, what .. ": it ends at the sheet's room: " .. (last.b - body.b) / k)
	end
	for _, wide in ipairs({ false, true, false }) do
		UI.WindowWide(wide)
		w:advance(2)
		local on = wide and "wide" or "folded"
		eq(UI.Fold.IsUnfolded(), wide, "control: " .. on .. " " .. tostring(select(2, UI.Fold.Fits())))
		UI.Bug.Open() check(on)
	end
	-- the window opened wide under the open sheet: it follows
	local before = f.copy:GetWidth()
	UI.WindowWide(true)
	w:advance(2)
	check("opened wide under it")
	ok(f.copy:GetWidth() > before + 50, "control: it is wider now")
	-- the words of the player: the box grows with them, a word without an end too
	UI.Bug.OpenFeedback() w:advance(1)
	f = UI.Bug.feedbackFrame
	local low = f.note:GetHeight()
	c:type(f.note.edit, ("a line\n"):rep(11) .. "the last", false)
	ok(f.note:GetHeight() >= 12 * W.Theme.DrawnSize("sub") and f.note:GetHeight() > low, "twelve lines: " .. f.note:GetHeight())
	c:type(f.note.edit, ("W"):rep(500), false)
	ok(f.note:GetHeight() >= 500 * W.Theme.MeasureText("W", "sub", "medium") / f.note:GetWidth() * W.Theme.DrawnSize("sub"), "one endless word: " .. f.note:GetHeight())
	c:type(f.note.edit, "", false)
	eq(f.note:GetHeight(), low, "and it shrinks again")
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end)

test("v3 sheets: in the wide window the card stands in the middle, no wider than reads well; the dim covers the page and closes it", function()
	local w, c, W, UI = start(false, { screenW = 1920, screenH = 1080, wide = true })
	W.db.coach = true
	UI.Toggle(true) w:advance(8)
	UI.SelectTab("Ride")
	for _, s in ipairs({ { UI.Bug.Open, "frame" }, { UI.Bug.OpenFeedback, "feedbackFrame" } }) do
		for _, wide in ipairs({ false, true, false }) do
			UI.WindowWide(wide) w:advance(2)
			eq(UI.Fold.IsUnfolded(), wide, "control: " .. tostring(select(2, UI.Fold.Fits())))
			s[1]()
			local f = UI.Bug[s[2]]
			for _, at in ipairs({ 0.1, 2 }) do -- (while it rises, and at rest)
				w:advance(at)
				local win, card, dim = H.rect(UI.state.win), H.rect(f.card), H.rect(f.dim)
				local k = win.w / UI.state.win:GetWidth()
				local what = s[2] .. (wide and " wide " or " folded ") .. at
				ok(math.abs((card.l + card.w / 2) - (win.l + win.w / 2)) < 1, what .. ": in the middle")
				ok(math.abs(card.w / k - math.min(520, UI.state.win:GetWidth())) < 1.1, what .. ": the card is " .. card.w / k)
				ok(math.abs(dim.w - win.w) < 1 and math.abs(H.rect(f).w - win.w) < 1, what .. ": the dim, and what tells the slots that they are covered, is the whole page")
			end
			if wide then
				local win, card = H.rect(UI.state.win), H.rect(f.card)
				local x, y = (win.l + card.l) / 2, card.b + 30
				ok(H.rect(f.catch).l < x and H.rect(f.catch).b < y, "control: beside the card")
				f.catch:GetScript("OnMouseDown")(f.catch, "LeftButton")
			else f:Close() end
			w:advance(1)
			ok(not f.holder:IsShown(), "closed")
		end
	end
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end)

test("v3 sheets: a key typed does not read the whole window, and opening does", function()
	local w, c, _, UI = start()
	UI.Toggle(true) w:advance(2)
	local win, n = UI.state.win, 0
	local real = win.GetChildren
	win.GetChildren = function(self) n = n + 1 return real(self) end
	UI.Bug.Open() w:advance(2)
	ok(n > 0, "control: it is read for the place of the sheet")
	n = 0
	local made, report = 0, UI.Bug.Report
	UI.Bug.Report = function() made = made + 1 return report() end
	for i = 1, 20 do c:type(UI.Bug.frame.copy.edit, ("x"):rep(i), false) end
	UI.Bug.OpenFeedback() w:advance(2)
	n = 0
	for i = 1, 20 do c:type(UI.Bug.feedbackFrame.note.edit, ("x"):rep(i), false) end
	eq(n, 0, "twenty keys")
	eq(made, 0, "and the report is not made again for a key")
	UI.Bug.Report = report
	win.GetChildren = nil
	T.clean(w)
end)

test("v3 sheets: title, label and words are three sizes, the boxes are no black holes, and all of it reads in every theme", function()
	local w, _, W, UI = start()
	local Th = W.Theme
	UI.Bug.OpenFeedback() w:advance(1)
	UI.Bug.Open() w:advance(1)
	local function size(fs) return (select(2, fs:GetFont())) end
	local f = UI.Bug.feedbackFrame
	ok(size(f.title) > size(f.noteLbl) and size(f.noteLbl) > size(f.info), "three steps: " .. size(f.title) .. " " .. size(f.noteLbl) .. " " .. size(f.info))
	eq(f.note.well, "raised")
	f = UI.Bug.frame
	eq(size(f.step1), size(f.step2), "the two steps are the same size")
	ok(size(f.step1) >= size(f.title) and size(f.step1) > size(f.copy.edit), "the steps are large, the report is small: " .. size(f.title) .. " " .. size(f.step1) .. " " .. size(f.copy.edit))
	eq(f.copy.well, "raised")
	for id in pairs(Th.THEMES) do
		Th.SetTheme(id) w:advance(0.1)
		for _, words in ipairs({ "white", "quiet" }) do
			local on = Th.Contrast(words, "raised")
			ok(on >= 4.5, id .. ": " .. words .. " in a box reads at " .. on)
		end
	end
	T.clean(w)
end)

test("v3 sheets: a tooltip never says its own title again", function()
	local w, _, _, _, Mod = start()
	for _, mode in ipairs({ "bug", "feedback" }) do
		local d = Mod.Data({ mode = mode, note = "", report = "" })
		if d.ask then ok(d.askTitle and d.askTip and d.askTitle ~= d.askTip, mode .. ": " .. tostring(d.askTip)) end
		if d.report then ok(d.title and d.title ~= d.step1, mode .. ": report") end -- (the box's tooltip: title, step1)
		ok(d.main == nil or d.main.off == nil or d.main.off ~= d.ask, mode .. ": the reason is no question")
	end
	T.clean(w)
end)

test("v3 sheets: feedback: Send is off and says why, on once typed, and after it the box is empty, with the line and no other message", function()
	local w, c, W, UI = start()
	UI.Bug.OpenFeedback() w:advance(2)
	local f = UI.Bug.feedbackFrame
	local toasts, real = {}, UI.Toast
	UI.Toast = function(text, ...) toasts[#toasts + 1] = text return real(text, ...) end
	ok(f.send.inactive, "nothing typed: off")
	c:clickOn(f.send)
	eq(toasts[1], "Type something first.", "the click says why")
	toasts = {}
	local low = H.rect(f.card)
	c:type(f.note.edit, "More maps", false)
	ok(not f.send.inactive, "typed: on")
	w:advance(1)
	c:clickOn(f.send)
	eq(#c.env.WuberDB.feedback, 1, "kept once") eq(f.note:Text(), "") ok(H.visible(f.status), "the line shows")
	eq(#toasts, 0, "and no toast: " .. tostring(toasts[1]))
	ok(f.send.inactive, "off again")
	ok(H.rect(f.card).h > low.h, "the sheet made room for the line")
	ok(H.visible(f.tick) and H.rect(f.tick).l < H.rect(f.status).l, "a tick stands before it")
	inside(f.body, f.tick, "inside the sheet too")
	inside(f.body, f.status, "the line stands inside the sheet")
	c:type(f.note.edit, "M", false)
	ok(not f.status:IsShown() and not f.tick:IsShown(), "the next key takes the line away")
	-- closed and opened: a fresh one
	UI.Bug.CloseFeedback() w:advance(1)
	UI.Bug.OpenFeedback()
	eq(f.note:Text(), "") ok(f.send.inactive, "off") ok(not f.status:IsShown() and not f.tick:IsShown(), "no line")
	T.clean(w)
end)

test("v3 sheets: a click on Send carries what is typed to one act", function()
	local w, c, _, UI, Mod = start()
	UI.Bug.OpenFeedback() w:advance(2)
	local f = UI.Bug.feedbackFrame
	local got, real = {}, UI.Act
	UI.Act = function(mod, name, arg) got[#got + 1] = { mod, name, arg } return false, "test" end
	c:type(f.note.edit, "More maps", false)
	c:clickOn(f.send)
	UI.Act = real
	eq(#got, 1) eq(got[1][1], Mod) eq(got[1][2], "send") eq(got[1][3], "More maps")
	eq(f.note:Text(), "More maps", "refused: the words stay") ok(not f.status:IsShown(), "and no line says it was sent")
	T.clean(w)
end)

test("v3 sheets: closed while it drops and opened again, it is up; closed, nothing of it runs", function()
	local w, c, _, UI = start()
	UI.Bug.Open() w:advance(2)
	UI.Bug.Close() w:advance(0.05)
	UI.Bug.Open() w:advance(2)
	local f = UI.Bug.frame
	ok(UI.Bug.Shown() and H.visible(f.copy), "up again")
	UI.Bug.OpenImprove() w:advance(1)
	ok(UI.Bug.ImproveShown() and H.visible(f.copy), "the next one in the same sheet")
	UI.Bug.OpenFeedback() w:advance(1)
	ok(UI.Bug.FeedbackShown() and not f.holder:IsShown(), "one at a time")
	c:pressEscape() w:advance(1)
	ok(not UI.Bug.FeedbackShown() and UI.IsShown(), "Escape closes the sheet, not the window")
	for _, s in ipairs({ f, UI.Bug.feedbackFrame }) do
		ok(not s.holder:IsShown() and not s:IsShown(), "hidden")
		ok(not (s.note or s.copy).edit:HasFocus(), "the keyboard is free")
	end
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end)

test("v3 sheets: the layer follows the window's: over it however high a map or a click put it, never above what the game allows", function()
	local w, c, _, UI = start()
	UI.Bug.Open() w:advance(1)
	local f, win = UI.Bug.frame, UI.state.win
	eq(f.holder:GetFrameStrata(), "DIALOG") eq(f.holder:GetFrameLevel(), 400)
	for _, at in ipairs({ { 5, "FULLSCREEN_DIALOG", 400 }, { 500, "FULLSCREEN_DIALOG", 590 }, { 9700, "FULLSCREEN_DIALOG", 9790 }, { 9950, "TOOLTIP", 400 },
		{ 5, "FULLSCREEN_DIALOG", 400 } }) do
		win:SetFrameStrata("FULLSCREEN_DIALOG")
		win:SetFrameLevel(at[1])
		w:advance(0.2)
		local what = "the window at " .. at[1]
		eq(f.holder:GetFrameStrata(), at[2], what) eq(f.holder:GetFrameLevel(), at[3], what) eq(f:GetFrameLevel(), at[3] + 50, what)
		ok(f.close:GetFrameLevel() > f.catch:GetFrameLevel() and f.copy.edit:GetFrameLevel() > f.catch:GetFrameLevel(), what .. ": its parts keep their order")
		pcall(f.copy.edit.ClearFocus, f.copy.edit)
		c:clickOn(f.copy.edit)
		ok(f.copy.edit:HasFocus(), what .. ": the box is under the mouse")
	end
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end)

test("v3 sheets: the report's box shows whole lines only, and the tick stands right behind the step that is done", function()
	local w, c, W, UI = start()
	W.db.coach = true
	UI.Bug.Open() w:advance(2)
	local f, Th = UI.Bug.frame, W.Theme
	local one, gap = Th.DrawnSize("caption"), Th.Spacing("caption")
	local n = f.lines:GetHeight() / (one + gap)
	ok(n >= 3 and math.abs(n - math.floor(n + 0.5)) < 0.01, "whole lines: " .. n)
	ok(f.lines:GetBottom() >= f.copy:GetBottom() + 7 - gap and f.lines:GetBottom() < f.copy:GetBottom() + 8 + one + gap, "as many as the box holds")
	eq(f.copy.edit:GetParent(), f.lines, "and the words are cut by it")
	c.mods.ctrl = true
	f.copy.edit:GetScript("OnKeyDown")(f.copy.edit, "C")
	c.mods.ctrl = nil
	w:advance(0.5)
	local air = f.tick:GetLeft() - f.step1:GetLeft() - f.step1:GetStringWidth()
	ok(f.tick:IsShown() and air >= 4 and air <= 12, "the tick is " .. air .. " from the words")
	c.W.Theme.SetTheme("daylight") w:advance(1)
	eq(f.tick:GetLeft() - f.step1:GetLeft() - f.step1:GetStringWidth(), air, "and stays there when the column lays itself out again (another theme)")
	T.clean(w)
end)
