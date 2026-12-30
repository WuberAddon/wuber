-- Tests of 2.6.3 step 17f: Shift-click a name on the driver's list to copy it (UI.Driver.Rows).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n = 0
	for _, i in ipairs(w.invites or {}) do
		if key(i.to) == key(name) then n = n + 1 end
	end
	return n
end

local function setupDriver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local DR, D = W.Drive, W.Driver
	DR.Shards = function() return 10 end
	ok(DR.SetOpen(true), "driver open")
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	D.RefreshNow()
	return w, a, W, DR, D
end

local function consoleRows(D)
	return D.ui and D.ui.console and D.ui.console.rows
end

local function findRow(rows, name)
	for _, r in ipairs(rows or {}) do
		if r:IsShown() and r.c and r.c.name == name then return r end
	end
	return nil
end

local function inUISpecialFrames(a, name)
	for _, v in ipairs(a.env.UISpecialFrames or {}) do
		if v == name then return true end
	end
	return false
end

test("17f copy name: Shift-click on a real lead row opens WuberCopyName with full name selected, focused, and no invite", function()
	local w, a, W, DR, D = setupDriver()
	local LEAD = "Dan Miller"
	w:addBot(LEAD, { spot = "Ratchet" })
	local c = DR.Lead(LEAD, "summon uc pls", "public")
	ok(c ~= nil, "lead added")
	D.RefreshNow()

	eq(a.env.WuberCopyName, nil, "WuberCopyName is never created at load")

	local row = findRow(consoleRows(D), LEAD)
	ok(row ~= nil, "real row found for lead")

	a.mods.shift = true
	a:clickOn(row, "LeftButton")
	a.mods.shift = false

	local box = a.env.WuberCopyName
	ok(box ~= nil and box:IsShown(), "WuberCopyName opens on Shift-left-click")
	ok(not H.state[box].secure, "WuberCopyName is a plain frame, not secure")
	ok(not inUISpecialFrames(a, "WuberCopyName"), "WuberCopyName is never added to UISpecialFrames")
	ok(box.edit ~= nil, "copy box has an edit box")
	eq(box.edit:GetText(), LEAD, "edit box holds the lead's exact full name")
	ok(box.edit:HasFocus(), "edit box has keyboard focus")
	local hl = H.state[box.edit].highlight
	ok(hl ~= nil and hl[1] == 0 and hl[2] == -1, "whole text is selected")
	eq(invitesTo(w, LEAD), 0, "lead was NOT invited by Shift-click")
	eq(c.state, "lead", "lead state unchanged")
	eq(#w.violations, 0, "no forbidden calls")
	T.clean(w)
end)

test("17f copy name: accented letters and realm part arrive byte for byte", function()
	local w, a, W, DR, D = setupDriver()
	local FULL = "Élodïe-Azshára"
	local c = DR.Lead(FULL, "summon pls", "public")
	ok(c ~= nil, "accented lead added")
	D.RefreshNow()

	local row = findRow(consoleRows(D), FULL)
	ok(row ~= nil, "real row found for accented name")

	a.mods.shift = true
	a:clickOn(row, "LeftButton")
	a.mods.shift = false

	local box = a.env.WuberCopyName
	ok(box and box:IsShown(), "WuberCopyName shown")
	eq(box.edit:GetText(), FULL, "accented name + realm arrives byte for byte")
	ok(box.edit:HasFocus(), "edit box focused")
	local hl = H.state[box.edit].highlight
	ok(hl ~= nil and hl[1] == 0 and hl[2] == -1, "accented name fully selected")
	T.clean(w)
end)

test("17f copy name: Esc, Enter, focus loss, close button hide box; Wuber stays open; typing changes nothing; second Shift-click switches name", function()
	local w, a, W, DR, D = setupDriver()
	local NAME1, NAME2 = "Dan Miller", "Eve Stone"
	DR.Lead(NAME1, "summon uc", "public")
	DR.Lead(NAME2, "summon uc", "public")
	D.RefreshNow()

	local row1 = findRow(consoleRows(D), NAME1)
	local row2 = findRow(consoleRows(D), NAME2)
	ok(row1 and row2, "both lead rows shown")
	local win = W.UI.state and W.UI.state.win
	ok(win and win:IsShown(), "Wuber window is open")

	-- Open on row 1
	a.mods.shift = true
	a:clickOn(row1, "LeftButton")
	a.mods.shift = false
	local box = a.env.WuberCopyName
	ok(box and box:IsShown(), "box opened for row 1")
	eq(box.edit:GetText(), NAME1, "box shows row 1 name")

	-- Typing in it changes nothing in Wuber and does not mutate c.name
	a:type(box.edit, "something else", false)
	eq(row1.c.name, NAME1, "typing in copy box does not mutate rider name")
	eq(box.edit:GetText(), NAME1, "typing resets to the copied name")

	-- Esc hides the box and Wuber window stays open
	local onEsc = box.edit:GetScript("OnEscapePressed")
	ok(type(onEsc) == "function", "edit box has OnEscapePressed handler")
	onEsc(box.edit)
	ok(not box:IsShown(), "Esc hides WuberCopyName")
	ok(win:IsShown(), "Wuber window stays open after Esc")

	-- Reopen, Enter hides it
	a.mods.shift = true
	a:clickOn(row1, "LeftButton")
	a.mods.shift = false
	ok(box:IsShown(), "box reopened")
	local onEnter = box.edit:GetScript("OnEnterPressed")
	ok(type(onEnter) == "function", "edit box has OnEnterPressed handler")
	onEnter(box.edit)
	ok(not box:IsShown(), "Enter hides WuberCopyName")

	-- Reopen, losing focus hides it
	a.mods.shift = true
	a:clickOn(row1, "LeftButton")
	a.mods.shift = false
	ok(box:IsShown(), "box reopened before focus loss")
	box.edit:ClearFocus()
	ok(not box:IsShown(), "losing focus hides WuberCopyName")

	-- Reopen, close button hides it
	a.mods.shift = true
	a:clickOn(row1, "LeftButton")
	a.mods.shift = false
	ok(box:IsShown(), "box reopened before close button")
	ok(box.close ~= nil and box.close:IsShown(), "box has a visible close button")
	a:clickOn(box.close, "LeftButton")
	ok(not box:IsShown(), "close button hides WuberCopyName")

	-- Second Shift-click on another row shows the other name
	a.mods.shift = true
	a:clickOn(row1, "LeftButton")
	a:clickOn(row2, "LeftButton")
	a.mods.shift = false
	ok(box:IsShown(), "box shown after second Shift-click")
	eq(box.edit:GetText(), NAME2, "second Shift-click shows the other row's name")
	ok(box.edit:HasFocus(), "second Shift-click keeps focus")
	local hl = H.state[box.edit].highlight
	ok(hl ~= nil and hl[1] == 0 and hl[2] == -1, "second Shift-click selects all text")
	T.clean(w)
end)

test("17f copy name: other clicks unchanged (plain invite, right drop, shift-right block, ctrl paid, ctrl+shift paid)", function()
	local w, a, W, DR, D = setupDriver()

	-- 1) Plain click on a lead invites
	local P1 = "Alf Rider"
	w:addBot(P1, { spot = "Ratchet" })
	DR.Lead(P1, "summon uc", "public")
	D.RefreshNow()
	local r1 = findRow(consoleRows(D), P1)
	ok(r1 ~= nil, "row for plain click")
	a:clickOn(r1, "LeftButton")
	eq(invitesTo(w, P1), 1, "plain click on a lead invites")
	ok(not (a.env.WuberCopyName and a.env.WuberCopyName:IsShown()), "plain click does not open copy box")

	-- 2) Right-click drops
	local P2 = "Bea Drop"
	DR.Lead(P2, "summon uc", "public")
	D.RefreshNow()
	local r2 = findRow(consoleRows(D), P2)
	ok(r2 ~= nil, "row for right-click drop")
	a:clickOn(r2, "RightButton")
	eq(DR.customers[key(P2)], nil, "right-click drops the lead")

	-- 3) Shift-right-click blocks
	local P3 = "Cal Block"
	DR.Lead(P3, "summon uc", "public")
	D.RefreshNow()
	local r3 = findRow(consoleRows(D), P3)
	ok(r3 ~= nil, "row for shift-right-click block")
	w:advance(1) -- (3.0.0: a row that has just come to its place takes no click for half a second)
	a.mods.shift = true
	a:clickOn(r3, "RightButton")
	a.mods.shift = false
	ok(DR.BlockEntry(key(P3)) ~= nil, "Shift-right-click blocks the rider")
	ok(not (a.env.WuberCopyName and a.env.WuberCopyName:IsShown()), "Shift-right-click does not open copy box")

	-- 4) Ctrl-click marks paid
	-- (3.0.0) both ride along in the driver's group: a rider in no group is let go within the second, before a new row takes a click
	local P4, P5 = "Dee Paid", "Eli Both"
	w:addBot(P4, { spot = "Undercity" })
	w:addBot(P5, { spot = "Undercity" })
	w:group({ T.ANITA, P4, P5 })
	w:advance(1)
	local c4 = DR.Request(P4, "manual")
	DR.SetState(c4, "arrived")
	D.RefreshNow()
	local r4 = findRow(consoleRows(D), P4)
	ok(r4 ~= nil, "row for ctrl-click paid")
	w:advance(1)
	r4 = findRow(consoleRows(D), P4)
	a.mods.ctrl = true
	a:clickOn(r4, "LeftButton")
	a.mods.ctrl = false
	eq(c4.state, "paid", "Ctrl-click marks paid")
	ok(not (a.env.WuberCopyName and a.env.WuberCopyName:IsShown()), "Ctrl-click does not open copy box")

	-- 5) Ctrl+Shift-click marks paid (no box)
	local c5 = DR.Request(P5, "manual")
	DR.SetState(c5, "arrived")
	D.RefreshNow()
	local r5 = findRow(consoleRows(D), P5)
	ok(r5 ~= nil, "row for ctrl+shift-click paid")
	w:advance(1)
	r5 = findRow(consoleRows(D), P5)
	a:scrollIntoView(r5) -- (3.0.0: with the invite under the words the rows are higher, and this one is below the list's edge)
	w:advance(1)
	a.mods.ctrl = true
	a.mods.shift = true
	a:clickOn(r5, "LeftButton")
	a.mods.ctrl = false
	a.mods.shift = false
	eq(c5.state, "paid", "Ctrl+Shift-click marks paid")
	ok(not (a.env.WuberCopyName and a.env.WuberCopyName:IsShown()), "Ctrl+Shift-click does not open copy box")
	T.clean(w)
end)

test("17f copy name: Shift-click works from the small window's row", function()
	local w, a, W, DR, D = setupDriver()
	local LEAD = "Fay Mini"
	w:addBot(LEAD, { spot = "Ratchet" })
	DR.Lead(LEAD, "summon uc", "public")

	-- Show floating mini console
	if W.UI.state and W.UI.state.win then W.UI.state.win:Hide() end
	DR.Button = DR.Button or {}
	DR.Button.Floating = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	H.state[DR.button].shown = true
	D.UpdateMini()
	local m = W.UI.drive and W.UI.drive.mini
	ok(m and m:IsShown(), "mini console is shown")
	local row = findRow(m.rows, LEAD)
	ok(row ~= nil, "real row found in mini console")

	a.mods.shift = true
	a:clickOn(row, "LeftButton")
	a.mods.shift = false

	local box = a.env.WuberCopyName
	ok(box and box:IsShown(), "WuberCopyName opens from mini console row")
	eq(box.edit:GetText(), LEAD, "mini row copies exact full name")
	ok(box.edit:HasFocus(), "mini row focuses edit box")
	eq(invitesTo(w, LEAD), 0, "mini row Shift-click does not invite")
	T.clean(w)
end)

test("17f copy name: works in combat with zero violations, and tooltips show strings 7 and 8", function()
	local w, a, W, DR, D = setupDriver()
	local LEAD = "Gus Combat"
	local c = DR.Lead(LEAD, "summon uc", "public")
	D.RefreshNow()

	-- Row tooltip has string 7 after Ctrl-click line
	local tip = D.RowTip(c)
	local pCtrl = tip:find("Ctrl-click: mark as paid.", 1, true)
	local pShift = tip:find("Shift-click: copy the name.", 1, true)
	ok(pCtrl ~= nil, "RowTip has Ctrl-click line")
	ok(pShift ~= nil, "RowTip has Shift-click: copy the name.")
	ok(pShift > pCtrl, "Shift-click line sits after Ctrl-click line")

	-- Enter combat and Shift-click
	w:enterCombat(a)
	ok(a.env.InCombatLockdown() == true, "driver is in combat")
	local row = findRow(consoleRows(D), LEAD)
	ok(row ~= nil, "real row found in combat")

	a.mods.shift = true
	a:clickOn(row, "LeftButton")
	a.mods.shift = false

	local box = a.env.WuberCopyName
	ok(box and box:IsShown(), "WuberCopyName opens in combat")
	eq(box.edit:GetText(), LEAD, "box holds exact name in combat")
	eq(#w.violations, 0, "no forbidden call in combat")

	-- Box tooltip: title = name, body = Press Ctrl+C to copy.
	local bt = box.edit.wuberTip or box.wuberTip
	ok(bt ~= nil, "copy box has a T.Tip tooltip")
	local title = type(bt.title) == "function" and bt.title(box.edit) or bt.title
	local body = type(bt.text) == "function" and bt.text(box.edit) or bt.text
	eq(title, LEAD, "tooltip title is the copied name")
	eq(body, "Press Ctrl+C to copy.", "tooltip body is Press Ctrl+C to copy.")
	T.clean(w)
end)
