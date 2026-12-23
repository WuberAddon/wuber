-- Tests of 2.6.5 step 09b (issue #756): /wuber improve keeps unsure public-chat summon requests
-- locally (anonymised with <name>, capped at 200 unique lines via oopsDB/putCapped, never sent,
-- never whispers, never clear requests or non-requests), opens the copy box, and clears cleanly.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function has(text, part)
	return type(text) == "string" and text:find(part, 1, true) ~= nil
end

local function sent(w)
	return #w.addonLog + #w.whispers + #(w.chatPosts or {})
end

local function serialize(v, out)
	local ty = type(v)
	if ty == "string" then
		out[#out + 1] = string.format("%q", v)
	elseif ty == "number" or ty == "boolean" or ty == "nil" then
		out[#out + 1] = tostring(v)
	elseif ty == "table" then
		for k, val in pairs(v) do
			serialize(k, out)
			out[#out + 1] = "="
			serialize(val, out)
			out[#out + 1] = ";"
		end
	end
end

local function dumpTable(t)
	local out = {}
	serialize(t, out)
	return table.concat(out)
end

local function openOrgDriver()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", shards = 10 })
	T.settle(w)
	local DR = d.W.Drive
	DR.opts().watchPublic = true
	DR.opts().autoInvite = true
	ok(DR.SetOpen(true), "driver open in Orgrimmar")
	w:advance(3)
	return w, d, DR
end

test("improve list: keeps unsure public lines only (never clear requests, non-requests, whispers, blocked, oops-demoted, or dry-run LineTest)", function()
	local w, d, DR = openOrgDriver()
	ok(type(DR.UnsureLog) == "function", "DR.UnsureLog exists")
	eq(#DR.UnsureLog(), 0, "starts empty")

	-- 1. Unsure public lines ("lead" verdict from DR.Careful, both ask-word and question-mark forms) -> recorded
	eq((DR.Careful("wtb summon to orgrimmar, whisper me", "public")), "lead", "control: ask-word unsure public line is a lead")
	eq((DR.Careful("orgrimmar summon?", "public")), "lead", "control: question-mark unsure public line is a lead")
	w:chatFrom("Ria Lane", "wtb summon to orgrimmar, whisper me", "CHANNEL", "Trade")
	w:chatFrom("Sam Brook", "orgrimmar summon?", "CHANNEL", "LookingForGroup")
	w:advance(1)
	local list = DR.UnsureLog()
	eq(#list, 2, "both unsure public lines kept")
	eq(list[1], "wtb summon to orgrimmar, whisper me", "first unsure line kept")
	eq(list[2], "orgrimmar summon?", "second unsure line kept")

	-- 2. Clear public request ("invite") -> NOT recorded
	eq((DR.Careful("wtb summon to orgrimmar", "public")), "invite", "control: clear public request is invite")
	w:chatFrom("Uma Reed", "wtb summon to orgrimmar", "CHANNEL", "Trade")
	w:advance(1)
	eq(#DR.UnsureLog(), 2, "clear public request is not recorded")

	-- 3. Non-requests in public chat ("ignore") -> NOT recorded
	local nonRequests = {
		"WTS summons to Orgrimmar 1g, whisper me inv",
		"Port Orgrimmar",
		"can i train dagggers in org? or UC",
		"[Wuber] Orgrimmar summons 50s",
		"wtb summon to gadgetzan",
		"LF MAGE portal",
	}
	for _, line in ipairs(nonRequests) do
		eq((DR.Careful(line, "public")), "ignore", "control ignore: " .. line)
		w:chatFrom("Vic Moss", line, "CHANNEL", "Trade")
	end
	w:advance(1)
	eq(#DR.UnsureLog(), 2, "non-requests are not recorded")

	-- 4. Whispers (both unsure and clear) -> NEVER recorded
	w:addBot("Wes Cole", { spot = "Ratchet", acceptsInvites = false })
	w:addBot("Yara Pike", { spot = "Ratchet", acceptsInvites = false })
	w:advance(1)
	eq((DR.Careful("LF sleeping bag summons", "whisper")), "lead", "control: unsure whisper is a lead")
	w:botWhisper("Wes Cole", d, "LF sleeping bag summons")
	w:botWhisper("Yara Pike", d, "summ to org pls")
	w:advance(2)
	eq(#DR.UnsureLog(), 2, "whispers are never recorded")

	-- 5. Blocked sender: NOT recorded when blocked; recorded once unblocked (both sides tested)
	local blockLine = "wtb summon to orgrimmar for a quick lift?"
	eq((DR.Careful(blockLine, "public")), "lead", "control: blockLine is a lead")
	DR.Blacklist("Blocked Guy", "spam")
	w:chatFrom("Blocked Guy", blockLine, "CHANNEL", "Trade")
	w:advance(1)
	eq(#DR.UnsureLog(), 2, "blocked player's unsure line is not recorded")
	DR.Unblock("Blocked Guy")
	w:chatFrom("Blocked Guy", blockLine, "CHANNEL", "Trade")
	w:advance(1)
	eq(#DR.UnsureLog(), 3, "unblocked player's unsure line is recorded")

	-- 6. watchPublic off vs on, and closed shift vs open shift (both sides tested)
	DR.opts().watchPublic = false
	w:chatFrom("Nia West", "wtb summon to orgrimmar right away?", "CHANNEL", "Trade")
	w:advance(1)
	eq(#DR.UnsureLog(), 3, "watchPublic off: public chat not recorded")
	DR.opts().watchPublic = true
	DR.SetOpen(false)
	w:chatFrom("Nia West", "wtb summon to orgrimmar right away?", "CHANNEL", "Trade")
	w:advance(1)
	eq(#DR.UnsureLog(), 3, "closed shift: public chat not recorded")
	ok(DR.SetOpen(true), "re-opened shift")
	w:chatFrom("Nia West", "wtb summon to orgrimmar right away?", "CHANNEL", "Trade")
	w:advance(1)
	eq(#DR.UnsureLog(), 4, "open shift + watchPublic on: unsure line recorded")

	-- 7. Oops-demoted line (previously marked wrong invite by the driver) is NOT added to improve list
	local oopsRow = { key = "old wrong", name = "Old Wrong", state = "queued", auto = "public", autoMsg = "need summon to orgrimmar" }
	eq(DR.Oops(oopsRow), true, "marked need summon to orgrimmar as wrong invite")
	local vOops, whyOops = DR.Careful("need summon to orgrimmar", "public", "Fresh Stranger")
	eq(vOops, "lead", "control: oops-learned line becomes lead")
	eq(whyOops, "you marked these words as a wrong invite", "control: oops reason")
	w:chatFrom("Fresh Stranger", "need summon to orgrimmar", "CHANNEL", "Trade")
	w:advance(1)
	eq(#DR.UnsureLog(), 4, "oops-demoted wrong invite words are not recorded as unsure requests")

	-- 8. Settings LineTest dry-run (DR.WouldDo) changes no state and does not record
	if type(DR.WouldDo) == "function" then
		DR.WouldDo("wtb summon to orgrimmar for my main?", "public")
		eq(#DR.UnsureLog(), 4, "DR.WouldDo dry-run does not record into UnsureLog")
	end

	T.clean(w)
end)

test("improve list: strict privacy — no sender, realm, or channel saved; all player and character names scrubbed to <name>", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, {
		spot = "Orgrimmar",
		shards = 10,
		saved = {
			Wuber = {
				chars = {
					["Shadowalt - Forever"] = { price = 5000 },
				},
			},
		},
	})
	local b = T.driver(w, T.BOB, { spot = "Undercity" })
	T.settle(w)
	b.W.Char().drive = true
	w:advance(35)
	local W, DR = d.W, d.W.Drive
	ok(W.drivers and next(W.drivers), "heard another driver (Bob Stone)")
	W.db.hidden["Al"] = true
	DR.customers["cal brown"] = { key = "cal brown", name = T.CAL, state = "done" }
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open in Orgrimmar")
	w:advance(2)

	local function driverChatSent()
		local n = 0
		for _, k in ipairs({ "whispers", "chatPosts" }) do
			for _, e in ipairs(w[k] or {}) do
				if e.from == T.ANITA then n = n + 1 end
			end
		end
		return n
	end
	local l1 = "hey Anita Lift or Bob, can i get a summon to orgrimmar?"
	local l2 = "wtb summon to orgrimmar, ask Pia or Cal-Forever or Zed-Moonrunner?"
	local l3 = "lf summon to orgrimmar with Shadowalt and Al, already waiting?"
	local l4 = "wtb summon to orgrimmar, Sora needs a lift!"
	for _, l in ipairs({ l1, l2, l3, l4 }) do
		eq((DR.Careful(l, "public")), "lead", "control lead: " .. l)
	end
	local beforeDriverChat = driverChatSent()
	w:chatFrom("Pia-Forever", l1, "CHANNEL", "Trade")
	w:chatFrom("Quin-Forever", l2, "CHANNEL", "General")
	w:chatFrom("Rory-Forever", l3, "CHANNEL", "LookingForGroup")
	w:chatFrom("Sora-Forever", l4, "CHANNEL", "Trade")
	w:advance(2)
	eq(driverChatSent(), beforeDriverChat, "recording sends no whispers or chat posts from the driver")
	local beforeReportSent = sent(w)

	local lines = DR.UnsureLog()
	eq(#lines, 4, "four unsure lines recorded")
	eq(lines[1], "hey <name> or <name>, can i get a summon to orgrimmar?", "driver self and heard driver scrubbed to <name>")
	eq(lines[2], "wtb summon to orgrimmar, ask <name> or <name> or <name>?", "earlier sender, customer+realm, and Name-Realm scrubbed to <name>")
	eq(lines[3], "lf summon to orgrimmar with <name> and <name>, already waiting?", "account alt and capitalised 2-letter Al scrubbed while 'already' stays")
	eq(lines[4], "wtb summon to orgrimmar, <name> needs a lift!", "current line's own sender scrubbed to <name>")

	-- Raw SavedVariables table for oops.unsure must contain zero names, realms, or channel names
	local rawUnsure = dumpTable(W.db.drive and W.db.drive.oops and W.db.drive.oops.unsure)
	for _, secret in ipairs({ "Anita", "Lift", "Bob", "Stone", "Cal", "Brown", "Pia", "Quin", "Rory", "Sora", "Zed",
		"Moonrunner", "Shadowalt", "Forever", "Trade", "General", "LookingForGroup", "Services", "player 1", '"Al"' }) do
		ok(not has(rawUnsure, secret), "raw SavedVariables oops.unsure holds no " .. secret .. ": " .. rawUnsure)
	end

	local report = W.UI.Bug.ImproveReport()
	for _, secret in ipairs({ "Anita", "Lift", "Bob", "Stone", "Cal", "Brown", "Pia", "Quin", "Rory", "Sora", "Zed",
		"Moonrunner", "Shadowalt", "Forever", "Trade", "General", "LookingForGroup", "Services", "player 1" }) do
		ok(not has(report, secret), "ImproveReport holds no " .. secret .. ":\n" .. report)
	end
	eq(sent(w), beforeReportSent, "UnsureLog and ImproveReport send nothing")

	T.clean(w)
end)

test("improve list: duplicates kept once, OOPS_MAX 200 drops oldest first, and survives /reload even when GetTime resets", function()
	local w, d, DR = openOrgDriver()

	-- Exact and case/whitespace duplicates kept once
	w:chatFrom("Rider A", "wtb summon to orgrimmar, whisper me", "CHANNEL", "Trade")
	w:chatFrom("Rider B", "  WTB summon to Orgrimmar,   whisper me  ", "CHANNEL", "LookingForGroup")
	w:advance(1)
	eq(#DR.UnsureLog(), 1, "case and spacing duplicates kept once")

	DR.ClearUnsure()
	eq(#DR.UnsureLog(), 0, "cleared before cap check")

	-- Record 205 distinct unsure lines -> capped at 200, oldest 5 dropped
	for i = 1, 205 do
		w:chatFrom("Traveler", "wtb summon to orgrimmar, bag " .. i .. " full?", "CHANNEL", "Trade")
		w:advance(0.01)
	end
	local list = DR.UnsureLog()
	eq(#list, 200, "capped at OOPS_MAX 200")
	eq(list[1], "wtb summon to orgrimmar, bag 6 full?", "oldest 5 evicted (starts at #6)")
	eq(list[200], "wtb summon to orgrimmar, bag 205 full?", "newest (#205) kept at end")

	-- Survives /reload; adding #206 evicts #6 even after reload
	d = w:reload(d)
	w:advance(5)
	local DR2 = d.W.Drive
	DR2.opts().watchPublic = true
	ok(DR2.SetOpen(true), "open after reload")
	local afterReload = DR2.UnsureLog()
	eq(#afterReload, 200, "200 lines survive /reload")
	eq(afterReload[1], "wtb summon to orgrimmar, bag 6 full?", "#6 still oldest after reload")
	eq(afterReload[200], "wtb summon to orgrimmar, bag 205 full?", "#205 still newest after reload")

	w:chatFrom("Traveler", "wtb summon to orgrimmar, bag 206 full?", "CHANNEL", "Trade")
	w:advance(1)
	local afterNew = DR2.UnsureLog()
	eq(#afterNew, 200, "still capped at 200 after reload")
	eq(afterNew[1], "wtb summon to orgrimmar, bag 7 full?", "#6 evicted when #206 arrived after reload")
	eq(afterNew[200], "wtb summon to orgrimmar, bag 206 full?", "#206 is newest")

	T.clean(w)
end)

test("improve list: /wuber improve opens copy box (empty and populated, read-only, tooltips, MayOpen, sheet switching) and /wuber improve clear empties only unsure lines", function()
	local w, d, DR = openOrgDriver()
	local W, UI = d.W, d.W.UI

	-- Also learn one Oops wrong-invite entry to prove /wuber improve clear does not wipe Oops learning
	local wrongRow = { key = "dan miller", name = "Dan Miller", state = "queued", auto = "whisper", autoMsg = "summon me pls" }
	eq(DR.Oops(wrongRow), true, "learned one Oops entry")
	eq(#DR.OopsLog(10), 1, "OopsLog has 1 entry")

	-- 1. Empty state: /wuber improve opens window + copy sheet with empty-state line, sends nothing
	UI.Toggle(false)
	ok(not UI.IsShown(), "window starts closed")
	local beforeSent = sent(w)
	d:slash("/wuber improve")
	w:advance(3)
	ok(UI.IsShown(), "/wuber improve opens the Wuber window when closed")
	ok(UI.Bug.ImproveShown(), "/wuber improve opens the improve sheet")
	eq(UI.Bug.Shown(), false, "Bug.Shown() is false while improve mode is up")
	local f = UI.Bug.frame
	ok(f and H.visible(f), "improve sheet frame is visible")
	ok(f.copy.edit:HasFocus(), "copy box has focus on open")
	local emptyText = f.copy:Text()
	ok(has(emptyText, "Requests Wuber was unsure about"), "copy text has heading")
	ok(has(emptyText, "Nothing is sent by Wuber; player names are replaced by <name>."), "copy text has privacy note")
	ok(has(emptyText, "Type /wuber improve clear to empty this list."), "copy text has clear instruction")
	ok(has(emptyText, "No unsure requests recorded yet."), "copy text shows empty state when no unsure lines exist")
	eq(sent(w), beforeSent, "opening empty /wuber improve sends nothing")

	-- UI.MayOpen blocks background popups while /wuber improve is open
	local mayOk, mayWhy, mayWho = UI.MayOpen("tip")
	eq(mayOk, false, "UI.MayOpen blocked while improve sheet is open")
	eq(mayWhy, "other", "UI.MayOpen reason is other")
	eq(mayWho, "bug", "UI.MayOpen reports bug holder up")

	-- Escape closes it
	d:pressEscape()
	eq(UI.Bug.ImproveShown(), false, "Escape closes improve sheet")

	-- 2. Populated state
	local p1 = "wtb summon to orgrimmar, need a lift"
	local p2 = "hey Anita Lift, can i get a summon to orgrimmar?"
	eq((DR.Careful(p1, "public")), "lead", "control lead p1")
	eq((DR.Careful(p2, "public")), "lead", "control lead p2")
	w:chatFrom("Milo Hart", p1, "CHANNEL", "Trade")
	w:chatFrom("Nora Vale", p2, "CHANNEL", "LookingForGroup")
	w:advance(1)
	beforeSent = sent(w)
	local function questions() -- (3.0) the window's own "any Mages?", once for each opening and never while a sheet is up
		local n = 0
		for _, m in ipairs(w.addonLog or {}) do if tostring(m.text):find("^E~") then n = n + 1 end end
		return n
	end
	local asked = questions()
	d:slash("/wuber improve")
	w:advance(3)
	ok(UI.Bug.ImproveShown(), "/wuber improve reopens with recorded lines")
	local popText = f.copy:Text()
	ok(has(popText, "wtb summon to orgrimmar, need a lift"), "first unsure line in copy box")
	ok(has(popText, "hey <name>, can i get a summon to orgrimmar?"), "second unsure line scrubbed in copy box")
	ok(not has(popText, "Anita"), "no player name in copy box")
	ok(not has(popText, "No unsure requests recorded yet."), "empty state hidden when lines exist")

	-- Read-only: typing into copy box restores report text
	d:type(f.copy.edit, "rubbish", false)
	ok(has(f.copy:Text(), "wtb summon to orgrimmar, need a lift") and not has(f.copy:Text(), "rubbish"), "copy box is read-only")

	-- Select all button (topmost hit-test click) and tooltips on every visible control
	d:clickOn(f.select)
	ok(UI.Bug.ImproveShown() and f.copy.edit:HasFocus(), "Select all keeps sheet open and focuses copy box")
	for _, ctrl in ipairs({ f.copy.edit, f.select, f.close }) do
		ok(ctrl.wuberTip and ctrl.wuberTip.title, "visible control has tooltip")
	end
	eq(sent(w), beforeSent, "still nothing sent")

	-- Switching between /wuber bug, Send feedback, and /wuber improve
	d:slash("/wuber bug")
	w:advance(3)
	eq(UI.Bug.Shown(), true, "/wuber bug switches sheet to bug report")
	eq(UI.Bug.ImproveShown(), false, "ImproveShown is false during /wuber bug")
	ok(not has(f.copy:Text(), "wtb summon to orgrimmar, need a lift"), "/wuber bug report never leaks public chat unsure lines")
	UI.Bug.OpenFeedback()
	w:advance(3)
	eq(UI.Bug.FeedbackShown(), true, "OpenFeedback opens feedback sheet")
	eq(UI.Bug.Shown(), false, "bug report closed")
	d:slash("/wuber improve")
	w:advance(3)
	eq(UI.Bug.ImproveShown(), true, "/wuber improve closes feedback sheet and opens improve sheet")
	eq(UI.Bug.FeedbackShown(), false, "feedback sheet closed")

	-- 3. /wuber improve clear empties unsure list, refreshes open sheet, prints confirmation, keeps Oops log intact
	local printedBefore = #d.chatLines
	d:slash("/wuber improve clear")
	eq(#DR.UnsureLog(), 0, "/wuber improve clear empties UnsureLog")
	eq(#DR.OopsLog(10), 1, "/wuber improve clear leaves OopsLog intact")
	local clearMsgFound = false
	for i = printedBefore + 1, #d.chatLines do
		if has(tostring(d.chatLines[i]), "Cleared the unsure-requests list.") then
			clearMsgFound = true
		end
	end
	ok(clearMsgFound, "/wuber improve clear prints confirmation")
	ok(has(f.copy:Text(), "No unsure requests recorded yet."), "open improve sheet refreshes immediately on clear")

	-- Close button (topmost hit-test click) closes sheet
	d:clickOn(f.close)
	w:advance(2)
	eq(UI.Bug.ImproveShown(), false, "Close button closes improve sheet")
	asked = questions() - asked
	ok(asked <= 1, "the window's own question at most once, not " .. asked .. " times")
	eq(sent(w), beforeSent + asked, "zero network/chat messages sent throughout")

	T.clean(w)
end)

test("improve list: UnsureLog and ImproveReport build the name-scrubber context once per call (no O(N) rebuilds or double-scrubbing)", function()
	local w, d, DR = openOrgDriver()
	local W, Bug = d.W, d.W.UI.Bug

	-- Populate a large driver/customer history (50 drivers + 50 customers with realistic letter-only names)
	local now = d.env.GetTime()
	for i = 1, 50 do
		local tag = string.char(65 + math.floor((i - 1) / 26)) .. string.char(97 + ((i - 1) % 26))
		local drvName = "Warlock" .. tag
		local custName = "Traveler" .. tag
		W.drivers[drvName:lower()] = { key = drvName:lower(), name = drvName, dest = "Orgrimmar", state = "open", price = 5000, heard = now }
		DR.customers[custName:lower()] = { key = custName:lower(), name = custName, state = "queued", at = now, order = i }
	end

	-- First line mentions "zara" before Zara is known in any table; plus 199 other unsure lines (full 200 cap)
	w:chatFrom("Traveler", "wtb summon to orgrimmar, ask zara soon?", "CHANNEL", "Trade")
	w:advance(0.01)
	for i = 2, 200 do
		w:chatFrom("Traveler", "wtb summon to orgrimmar, bag " .. i .. " full?", "CHANNEL", "Trade")
		w:advance(0.01)
	end
	eq(#DR.UnsureLog(), 200, "200 unsure lines stored")
	-- Now Zara Quinn joins DR.customers so retroactive scrubbing on read must mask "zara" -> "<name>"
	DR.customers["zara quinn"] = { key = "zara quinn", name = "Zara Quinn", state = "done" }

	local origMe = W.Me
	local meCalls = 0
	W.Me = function(...)
		meCalls = meCalls + 1
		return origMe(...)
	end

	-- 1. Full 200-line ImproveReport builds the scrubber context once total (not 200 in UnsureLog + 200 in ImproveReport)
	local report = Bug.ImproveReport()
	eq(meCalls, 1, "ImproveReport on 200 lines builds scrubber context once")
	ok(has(report, "wtb summon to orgrimmar, ask <name> soon?"), "retroactive customer name scrubbed in single pass")
	ok(not has(report:lower(), "zara"), "no unscrubbed retroactive customer name in report")
	ok(has(report, "wtb summon to orgrimmar, bag 200 full?"), "all 200 lines included in report")

	-- 2. Direct MakeNameScrubber reuses one context across a batch of lines
	ok(type(Bug.MakeNameScrubber) == "function", "UI.Bug.MakeNameScrubber exists")
	meCalls = 0
	local scrub = Bug.MakeNameScrubber("ExtraPerson-Forever", { ["SeenSender"] = true })
	eq(meCalls, 1, "MakeNameScrubber builds context once")
	eq(scrub("hi ExtraPerson and SeenSender and TravelerAl and Zed-Moonrunner"), "hi <name> and <name> and <name> and <name>",
		"reusable scrubber masks extra, extraSet, customer, and Name-Realm")
	eq(scrub("plain words stay plain"), "plain words stay plain", "non-name words untouched")
	eq(meCalls, 1, "calling reusable scrubber does not rebuild context")

	-- 3. Empty list builds zero scrubber contexts (both sides tested)
	DR.ClearUnsure()
	meCalls = 0
	local emptyReport = Bug.ImproveReport()
	eq(meCalls, 0, "empty ImproveReport builds zero scrubber contexts")
	ok(has(emptyReport, "No unsure requests recorded yet."), "empty state shown")

	-- 4. Fallback: if UnsureLog is stubbed without the already-scrubbed flag, ImproveReport still batch-scrubs once
	local origUnsureLog = DR.UnsureLog
	DR.UnsureLog = function()
		return { "hey Anita Lift summon?", "ask TravelerAl for shards?" }
	end
	meCalls = 0
	local fallbackReport = Bug.ImproveReport()
	eq(meCalls, 1, "unflagged UnsureLog fallback builds one batch scrubber")
	ok(has(fallbackReport, "hey <name> summon?") and has(fallbackReport, "ask <name> for shards?"),
		"unflagged UnsureLog fallback scrubs all names")
	DR.UnsureLog = origUnsureLog

	W.Me = origMe
	T.clean(w)
end)
