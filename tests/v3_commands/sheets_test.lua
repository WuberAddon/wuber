-- Version 3, UI.Bug: the sheets of /wuber bug, /wuber improve, /wuber netreport and Send feedback. Mod.Data for every state (the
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

test("v3 sheets data: the bug report, empty, with a note, and with wrong invites in it", function()
	local w, _, W, UI, Mod = start()
	local d = Mod.Data({ mode = "bug", note = "" })
	eq(d.title, "Report a bug") eq(d.ask, "What happened?") eq(d.reportHead, "Your report")
	has(d.how, "Copy this (Select all, Ctrl+C) and paste it in the comments on Wuber's CurseForge page.")
	ok(not d.how:find("wrong invites", 1, true), "no word about wrong invites")
	has(d.report, "(not filled in)")
	eq(d.main.label, "Select all") eq(d.main.off, nil) eq(d.main.act, nil, "it only touches the sheet")
	eq(d.under, nil) eq(d.sent, nil)
	d = Mod.Data({ mode = "bug", note = "The map froze" }, d)
	has(d.report, "The map froze")
	W.Drive.OopsLog = function() return { "wtb port to Orgrimmar" } end
	d = Mod.Data({ mode = "bug", note = "" }, d)
	has(d.how, "It includes the chat lines you marked as wrong invites, with names removed.")
	has(d.report, "Wrong invites (last 10):")
	ok(not UI.IsShown(), "control: the window was never opened")
	T.clean(w)
end)

test("v3 sheets data: unsure requests and the network report, full and empty", function()
	local w, _, W, _, Mod = start()
	W.Drive.UnsureLog = function() return {}, true end
	local d = Mod.Data({ mode = "improve", note = "" })
	eq(d.title, "Requests Wuber was unsure about") has(d.report, "No unsure requests recorded yet.")
	eq(d.under, "Type /wuber improve clear to empty this list.") eq(d.main.label, "Select all")
	eq(d.ask, nil, "no box to type in") eq(d.reportHead, nil)
	W.Drive.UnsureLog = function() return { "lf summon tanaris" }, true end
	d = Mod.Data({ mode = "improve", note = "" }, d)
	has(d.report, "lf summon tanaris") ok(not d.report:find("No unsure requests", 1, true), "and not the empty line")
	local real = W.net
	W.net = nil
	d = Mod.Data({ mode = "netreport", note = "" }, d)
	eq(d.title, "Network report") eq(d.report, "Nothing to report yet. Play a little longer, then try again.") eq(d.under, "Press Ctrl+C to copy.")
	W.net = real
	W.NetCount("s", "D")
	d = Mod.Data({ mode = "netreport", note = "" }, d)
	has(d.report, "WNR1 v=" .. W.VERSION)
	T.clean(w)
end)

test("v3 sheets data: Send feedback: off with a reason until something is typed, and the line after it was kept", function()
	local w, _, _, _, Mod = start()
	local d = Mod.Data({ mode = "feedback", note = "" })
	eq(d.title, "Send feedback") eq(d.ask, "What would make Wuber better?") eq(d.how, nil) eq(d.report, nil) eq(d.sent, nil)
	has(d.under, "The Wuber Helper sends it after you log out or /reload.")
	eq(d.main.label, "Send") eq(d.main.off, "What would make Wuber better?")
	d = Mod.Data({ mode = "feedback", note = " \n\t " }, d)
	ok(d.main.off, "spaces are nothing typed")
	d = Mod.Data({ mode = "feedback", note = "More maps" }, d)
	eq(d.main.off, nil) eq(d.main.act, "send") eq(d.main.arg, "More maps")
	d = Mod.Data({ mode = "feedback", note = "", sent = true }, d)
	eq(d.sent, "Sent next time the Wuber Helper runs.") ok(d.main.off, "and off again")
	d = Mod.Data({ mode = "bug", note = "" }, d)
	eq(d.main.act, nil, "nothing of the other sheet is left") eq(d.sent, nil) eq(d.under, nil)
	T.clean(w)
end)

test("v3 sheets data: the same answer twice, nothing changed and nothing sent", function()
	local w, c, W, _, Mod = start(true)
	W.NetCount("s", "D")
	local before, db, net = sent(w), dump(c.env.WuberDB), dump(W.net)
	for _, mode in ipairs({ "bug", "improve", "netreport", "feedback" }) do
		local one = dump(Mod.Data({ mode = mode, note = "x" }))
		eq(dump(Mod.Data({ mode = mode, note = "x" })), one, mode .. ": the same again")
	end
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
	UI.Act(Mod, "enter", "bug") eq(n, 0)
	UI.Act(Mod, "enter", "netreport") eq(n, 1)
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
		for k, v in pairs(over) do if k == "label" then out.main.label = v else out[k] = v end end
		return out
	end
	local function read(f)
		return {
			title = f.title:GetText(), how = f.how:GetText(), ask = f.noteLbl:GetText(), under = f.info:GetText(),
			reportHead = f.copyLbl and f.copyLbl:GetText(), report = f.copy and f.copy:Text(), sent = f.status and f.status:GetText(),
			label = f.main.label:GetText(), askTip = f.note.edit.wuberTip.text(), reportTip = f.copy and f.copy.edit.wuberTip.text(),
			reportTitle = f.copy and f.copy.edit.wuberTip.title(),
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
	check(UI.Bug.Open, function() return UI.Bug.frame end,
		{ "title", "how", "ask", "askTip", "reportHead", "report", "reportTitle", "reportTip", "label" })
	check(UI.Bug.OpenNetReport, function() return UI.Bug.frame end, { "title", "how", "under", "report" })
	check(UI.Bug.OpenFeedback, function() return UI.Bug.feedbackFrame end, { "title", "ask", "askTip", "under", "sent", "label" })
	T.clean(w)
end)

local function inside(outer, inner, what)
	local o, i = H.rect(outer), H.rect(inner)
	ok(i.l >= o.l - 0.6 and i.b >= o.b - 0.6 and i.l + i.w <= o.l + o.w + 0.6 and i.b + i.h <= o.b + o.h + 0.6, what)
end

test("v3 sheets: the box with the report takes what the words leave, in each of the three, folded and wide", function()
	local w, c, W, UI = start(false, { screenW = 1920, screenH = 1080, wide = true }) -- (room to unfold)
	W.db.coach = true -- (the first-open guide keeps it folded)
	UI.Toggle(true) w:advance(8) -- (past the splash)
	UI.SelectTab("Ride")
	local f
	local function check(what, parts)
		w:advance(1)
		f = UI.Bug.frame
		local body = H.rect(f.body)
		local k = body.h / f.body:GetHeight()
		local last
		for _, name in ipairs(parts) do
			local r = H.rect(f[name])
			ok(H.visible(f[name]), what .. ": " .. name .. " shows")
			inside(f.body, f[name], what .. ": " .. name .. " stands inside the sheet")
			if last then ok(r.b + r.h <= last.b + 0.6, what .. ": " .. name .. " stands under the one before") end
			last = r
		end
		ok(math.abs(last.b - body.b - 16 * k) < 1.5, what .. ": the last one ends at the sheet's room: " .. (last.b - body.b) / k)
		ok(H.rect(f.copy).h / k >= 120, what .. ": the report has room")
	end
	for _, wide in ipairs({ false, true, false }) do
		UI.WindowWide(wide)
		w:advance(2)
		local on = wide and "wide" or "folded"
		eq(UI.Fold.IsUnfolded(), wide, "control: " .. on .. " " .. tostring(select(2, UI.Fold.Fits())))
		UI.Bug.Open() check(on .. " bug", { "how", "noteLbl", "note", "copyLbl", "copy" })
		UI.Bug.OpenImprove() check(on .. " improve", { "how", "copy", "info" })
		ok(not f.note:IsShown() and not f.copyLbl:IsShown(), "no box to type in")
		UI.Bug.OpenNetReport() check(on .. " network", { "how", "copy", "info" })
	end
	-- the window opened wide under the open sheet: it follows
	local before = f.copy:GetWidth()
	UI.WindowWide(true)
	w:advance(2)
	check("opened wide under it", { "how", "copy", "info" })
	ok(f.copy:GetWidth() > before + 50, "control: it is wider now")
	eq(#w.errors, 0, tostring(w.errors[1]))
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
	eq(toasts[1], "What would make Wuber better?", "the click says why")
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
	inside(f.body, f.status, "the line stands inside the sheet")
	c:type(f.note.edit, "M", false)
	ok(not f.status:IsShown(), "the next key takes the line away")
	-- closed and opened: a fresh one
	UI.Bug.CloseFeedback() w:advance(1)
	UI.Bug.OpenFeedback()
	eq(f.note:Text(), "") ok(f.send.inactive, "off") ok(not f.status:IsShown(), "no line")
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
		ok(not s.note.edit:HasFocus(), "the keyboard is free")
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
		ok(f.main:GetFrameLevel() > f.catch:GetFrameLevel() and f.copy.edit:GetFrameLevel() > f.catch:GetFrameLevel(), what .. ": its parts keep their order")
		c:clickOn(f.main)
		ok(f.copy.edit:HasFocus(), what .. ": the button is under the mouse")
	end
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end)
