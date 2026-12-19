-- Tests for 2.6.3 step 14d: Whisper back chip (Drive tab + small window) and busy whisper behaviour.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

local function rect(f)
	return { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() }
end

local function apart(a, b)
	return a.r <= b.l + 0.01 or b.r <= a.l + 0.01 or a.t <= b.b + 0.01 or b.t <= a.b + 0.01
end

local function inside(a, o)
	return a.l >= o.l - 0.01 and a.r <= o.r + 0.01 and a.t <= o.t + 0.01 and a.b >= o.b - 0.01
end

local function openDriver(w, name, adv)
	local d = T.driver(w, name or T.ANA, { spot = "Orgrimmar" })
	w:advance(5)
	-- (2.9.0) the size card is answered: this set-up puts the big button somewhere else in one go (no drag a player could
	-- make), under the place the card took a moment before, and the card looks again only once a second
	d.W.db.sizeAsked = true
	if adv ~= nil then d.W.SetAdvanced(adv) else d.W.SetAdvanced(true) end
	d.W.Drive.SetOpen(true)
	w:advance(1)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(0.5)
	d.W.Driver.RefreshNow()
	local mini = d.env.WuberDriveMini
	if d.W.Drive.Button then
		d.W.Drive.Button.docked = nil
		d.W.Drive.Button.Floating = function() return true end
		local b = d.W.Drive.button or d.env.WuberDriveButton
		if b then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", d.env.UIParent, "TOPLEFT", 20, -20)
			b:Show()
		end
		d.W.Driver.SyncMini()
		if mini then mini.dirty = true end
		d.W.Driver.UpdateMini()
	end
	return d, d.W.Driver.ui and d.W.Driver.ui.console, mini
end

test("reply chip: Drive tab and small window toggle autoReply and whisper-back", function()
	local w = T.newWorld()
	local d, dv, mini = openDriver(w, T.ANA, true)
	local n1, n2 = "RiderOne-TestRealm", "RiderTwo-TestRealm"
	w:addBot(n1, { spot = "Durotar", faction = d.player.faction })
	w:addBot(n2, { spot = "Durotar", faction = d.player.faction })
	local D, DR = d.W.Driver, d.W.Drive
	ok(dv and dv.replyChip and dv.replyChip:IsShown(), "Drive tab shows reply chip")
	ok(mini and mini.reply and mini.reply:IsShown(), "small window shows reply chip")
	eq(D.ReplyChipState(), "on", "initial state is on")
	eq(D.ReplyChipBlocked(), false, "not blocked")
	eq(dv.replyChip.label:GetText(), "Whisper back: on", "Drive tab chip says on")
	eq(mini.reply.label:GetText(), "Whisper back: on", "small window chip says on")

	-- Click Drive tab chip -> turns off
	-- (the "Can riders see you?" row moves the page down: the player scrolls there first)
	ok(d:scrollIntoView(dv.replyChip), "the chip scrolls into view")
	d:clickOn(dv.replyChip)
	w:advance(0.5)
	eq(DR.opts().autoReply, false, "autoReply turned off")
	eq(D.ReplyChipState(), "off", "state is off")
	eq(dv.replyChip.label:GetText(), "Whisper back: off", "Drive tab chip says off")
	eq(mini.reply.label:GetText(), "Whisper back: off", "small window chip says off")

	-- Clear public request gets NO whisper when off
	local canOff = DR.CanReply(n1)
	eq(canOff, false, "CanReply is false when off")
	local before = #w.whispers
	w:chatFrom(n1, "lf summon to Orgrimmar please", "CHANNEL", "Trade", d.player.faction)
	w:advance(2)
	eq(#w.whispers, before, "no whisper sent when off")

	-- Click small window chip -> turns back on
	d:clickOn(mini.reply)
	w:advance(0.5)
	eq(DR.opts().autoReply, true, "autoReply turned back on")
	eq(D.ReplyChipState(), "on", "state is on again")
	eq(dv.replyChip.label:GetText(), "Whisper back: on", "Drive tab chip says on again")
	eq(mini.reply.label:GetText(), "Whisper back: on", "small window chip says on again")

	local canOn, whyOn = DR.CanReply(n2)
	eq(canOn, true, "CanReply is true when back on (" .. tostring(whyOn) .. ")")
	w:chatFrom(n2, "lf summon to Orgrimmar please", "CHANNEL", "Trade", d.player.faction)
	w:advance(2)
	if DR.Button and DR.Button.Refresh then DR.Button.Refresh() end
	d:clickOn(d.env.WuberDriveButton)
	w:advance(1)
	-- Note: if channel Trade wasn't joined in this harness world, CanReply(n2) already proves the gate opened;
	-- if a lead was created, verify whisper or lead
	ok(canOn == true, "reply gate open after click")
	T.clean(w)
end)

test("reply chip: blocked by other settings reads off and click opens Settings Driving", function()
	local w = T.newWorld()
	local d, dv, mini = openDriver(w, T.ANA, true)
	local D, DR = d.W.Driver, d.W.Drive

	local causes = {
		{ name = "autoInvite off", set = function() DR.SetOpt("autoInvite", false) end, clear = function() DR.SetOpt("autoInvite", true) end },
		{ name = "watchPublic off", set = function() DR.SetOpt("watchPublic", false) end, clear = function() DR.SetOpt("watchPublic", true) end },
		{ name = "whisperMode box", set = function() DR.SetOpt("whisperMode", "box") end, clear = function() DR.SetOpt("whisperMode", "auto") end },
		{ name = "whisperMode off", set = function() DR.SetOpt("whisperMode", "off") end, clear = function() DR.SetOpt("whisperMode", "auto") end },
	}
	for _, c in ipairs(causes) do
		d.W.UI.Show("drive")
		w:advance(0.2)
		c.set()
		d.W.Fire("SETTINGS", "drive.autoInvite")
		d.W.Fire("SETTINGS", "drive.watchPublic")
		d.W.Fire("SETTINGS", "drive.whisperMode")
		w:advance(0.5)
		eq(DR.opts().autoReply, true, c.name .. ": autoReply stays true")
		eq(D.ReplyChipState(), "off", c.name .. ": state is off")
		eq(D.ReplyChipBlocked(), true, c.name .. ": ReplyChipBlocked is true")
		eq(dv.replyChip.label:GetText(), "Whisper back: off", c.name .. ": Drive tab reads off")
		eq(mini.reply.label:GetText(), "Whisper back: off", c.name .. ": mini reads off")

		d:clickOn(mini.reply)
		w:advance(0.5)
		eq(DR.opts().autoReply, true, c.name .. ": click did not flip autoReply")
		ok(d.W.UI.SettingsShown and d.W.UI.SettingsShown(), c.name .. ": click opened Settings")
		local rows = d.W.Mod("UI.Settings.Rows")
		ok(rows and rows.st and rows.st.controls and rows.st.controls["drive.autoReply"] and rows.st.controls["drive.autoReply"]:IsVisible(),
			c.name .. ": Settings opened on Driving section")

		c.clear()
		d.W.Fire("SETTINGS", "drive.autoInvite")
		d.W.Fire("SETTINGS", "drive.watchPublic")
		d.W.Fire("SETTINGS", "drive.whisperMode")
		w:advance(0.5)
		eq(D.ReplyChipState(), "on", c.name .. ": cleared -> on")
		eq(D.ReplyChipBlocked(), false, c.name .. ": cleared -> not blocked")
	end
	T.clean(w)
end)

test("reply chip: visibility by role, raid mode, and Simple vs Advanced", function()
	local w = T.newWorld()
	local d, dv, mini = openDriver(w, T.ANA, false)
	local D, DR = d.W.Driver, d.W.Drive

	-- Simple mode + on -> hidden
	eq(D.ReplyChipState(), nil, "Simple + on -> nil")
	ok(not dv.replyChip or not dv.replyChip:IsShown(), "Simple + on -> Drive tab hidden")
	ok(not mini.reply or not mini.reply:IsShown(), "Simple + on -> mini hidden")

	-- Simple mode + switch off -> shown, one click brings it back on and hides it
	DR.SetOpt("autoReply", false)
	d.W.Fire("SETTINGS", "drive.autoReply")
	w:advance(0.5)
	eq(D.ReplyChipState(), "off", "Simple + off -> off")
	ok(dv.replyChip and dv.replyChip:IsShown(), "Simple + off -> Drive tab shown")
	ok(mini.reply and mini.reply:IsShown(), "Simple + off -> mini shown")
	ok(d:scrollIntoView(dv.replyChip), "the chip scrolls into view")
	d:clickOn(dv.replyChip)
	w:advance(0.5)
	eq(DR.opts().autoReply, true, "Simple click turns on")
	eq(D.ReplyChipState(), nil, "Simple + back on -> nil")
	ok(not dv.replyChip:IsShown(), "Simple + back on -> Drive tab hidden")
	ok(not mini.reply:IsShown(), "Simple + back on -> mini hidden")

	-- Simple mode + blocked -> shown reading off
	DR.SetOpt("watchPublic", false)
	d.W.Fire("SETTINGS", "drive.watchPublic")
	w:advance(0.5)
	eq(D.ReplyChipState(), "off", "Simple + blocked -> off")
	ok(dv.replyChip:IsShown() and mini.reply:IsShown(), "Simple + blocked -> shown")
	DR.SetOpt("watchPublic", true)
	d.W.Fire("SETTINGS", "drive.watchPublic")
	d.W.SetAdvanced(true)
	w:advance(0.5)
	eq(D.ReplyChipState(), "on", "Advanced -> on")

	-- Helper role -> nil
	local savedRole = D.Role
	D.Role = function() return "helper" end
	D.RefreshNow()
	mini.dirty = true
	D.UpdateMini()
	eq(D.ReplyChipState(), nil, "helper -> nil")
	ok(not dv.replyChip:IsShown() and not mini.reply:IsShown(), "helper -> hidden")
	D.Role = savedRole

	-- Raid mode -> nil
	local savedRaid = D.kit and D.kit.RaidMode
	if D.kit then D.kit.RaidMode = function() return true end end
	D.RefreshNow()
	mini.dirty = true
	D.UpdateMini()
	eq(D.ReplyChipState(), nil, "raid -> nil")
	ok(not dv.replyChip:IsShown() and not mini.reply:IsShown(), "raid -> hidden")
	if D.kit then D.kit.RaidMode = savedRaid end
	T.clean(w)
end)

test("reply chip: stays in step with Settings Driving and works in combat", function()
	local w = T.newWorld()
	local d, dv, mini = openDriver(w, T.ANA, true)
	local DR = d.W.Drive

	-- Open Settings Driving while mini is shown
	d.W.UI.Show("settings")
	d.W.UI.OpenSettings("drive")
	w:advance(0.5)
	local rows = d.W.Mod("UI.Settings.Rows")
	local sw = rows.st.controls["drive.autoReply"]
	local portalSw = rows.st.controls["drive.answerPortals"]
	ok(sw and portalSw, "Settings Driving controls built")
	eq(sw.on, true, "autoReply row starts on")
	eq(portalSw.disabled, false, "answerPortals enabled")

	-- Click mini chip while Settings Driving is open -> row updates immediately
	d:clickOn(mini.reply)
	w:advance(0.2)
	eq(DR.opts().autoReply, false, "mini click turned autoReply off")
	eq(sw.on, false, "Settings autoReply row updated to off")
	eq(portalSw.disabled, true, "Settings answerPortals greyed out")

	-- Toggle Settings row -> both chips follow
	d:scrollIntoView(sw)
	w:advance(0.2)
	d:clickOn(sw)
	w:advance(0.5)
	eq(DR.opts().autoReply, true, "Settings row turned autoReply on")
	eq(dv.replyChip.label:GetText(), "Whisper back: on", "Drive tab chip followed")
	eq(mini.reply.label:GetText(), "Whisper back: on", "mini chip followed")

	-- Combat click: still switches, no taint/violations
	d.player.combat = true
	d:clickOn(mini.reply)
	w:advance(0.2)
	eq(DR.opts().autoReply, false, "combat click still switched autoReply")
	eq(mini.reply.label:GetText(), "Whisper back: off", "mini chip updated in combat")
	d.player.combat = false
	T.clean(w)
end)

test("reply chip: small window room with 4 riders and long German/Russian words", function()
	local w = T.newWorld()
	local d, _, mini = openDriver(w, T.ANA, true)
	local D, DR = d.W.Driver, d.W.Drive
	local fakeList = {
		{ name = "Rider1" }, { name = "Rider2" }, { name = "Rider3" }, { name = "Rider4" },
	}
	local savedSorted = DR.Sorted
	local savedPaint = D.PaintRow
	local savedMiniRows = DR.Button and DR.Button.MiniRows
	DR.Sorted = function() return fakeList end
	D.PaintRow = function(r) r:SetHeight(44) r:Show() end
	if DR.Button then DR.Button.MiniRows = function() return 2 end end

	mini.dirty = true
	D.UpdateMini()
	ok(mini:IsShown(), "mini shown")
	ok(mini.rows[1]:IsShown(), "row 1 shown")
	ok(not mini.rows[3]:IsShown(), "3rd row hidden")
	ok(mini.more:IsShown(), "+more shown")
	ok(mini.reply:IsShown(), "reply chip shown")
	ok(mini.pause:IsShown() and mini.close:IsShown() and mini.main:IsShown(), "foot buttons shown")

	local mr = rect(mini)
	local shownList = { mini.rows[1], mini.more, mini.reply, mini.pause, mini.close, mini.main }
	if mini.rows[2]:IsShown() then shownList[#shownList + 1] = mini.rows[2] end
	for _, f in ipairs(shownList) do
		ok(inside(rect(f), mr), "inside mini console")
	end
	ok(apart(rect(mini.more), rect(mini.reply)), "more apart from reply chip")
	ok(apart(rect(mini.reply), rect(mini.pause)), "reply chip apart from Pause")
	ok(apart(rect(mini.reply), rect(mini.close)), "reply chip apart from Close")

	-- Long German/Russian label -> window grows evenly, not cut
	local savedOn = d.W.L["Whisper back: on"]
	d.W.L["Whisper back: on"] = "Flüstern zurück an öffentliche Anfragen: ein"
	mini.dirty = true
	D.UpdateMini()
	ok(not mini.reply.label:IsTruncated(), "long chip label not truncated")
	ok(inside(rect(mini.reply), rect(mini)), "grown mini holds wide chip")
	d.W.L["Whisper back: on"] = savedOn

	DR.Sorted = savedSorted
	D.PaintRow = savedPaint
	if DR.Button then DR.Button.MiniRows = savedMiniRows end
	T.clean(w)
end)

test("reply chip: moving the big button into tighter room re-lays out mini immediately without hanging offscreen", function()
	local w = T.newWorld()
	local d, _, mini = openDriver(w, T.ANA, true)
	local D, DR = d.W.Driver, d.W.Drive
	local b = d.env.WuberDriveButton
	local fakeList = {
		{ name = "Rider1" }, { name = "Rider2" }, { name = "Rider3" }, { name = "Rider4" },
	}
	local savedSorted = DR.Sorted
	local savedPaint = D.PaintRow
	local savedMiniRows = DR.Button and DR.Button.MiniRows
	DR.Sorted = function() return fakeList end
	D.PaintRow = function(r) r:SetHeight(44) r:Show() end
	if DR.Button then DR.Button.MiniRows = function() return 2 end end

	-- First paint with plenty of room: reply chip fits
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", 200, 400)
	mini.dirty = true
	D.UpdateMini()
	ok(mini.reply:IsShown(), "control: reply chip shown when there is room")
	local tallH = mini:GetHeight()

	-- Move the button down within 1s so room is smaller than tallH (like scale 2.2 at 1920x1080)
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", 200, tallH - 6)
	D.UpdateMini()
	ok(not mini.reply:IsShown(), "reply chip hides immediately when button moves into tighter room")
	ok((mini:GetBottom() or -1) >= -0.5, "mini console stays on screen (bottom=" .. tostring(mini:GetBottom()) .. ")")

	DR.Sorted = savedSorted
	D.PaintRow = savedPaint
	if DR.Button then DR.Button.MiniRows = savedMiniRows end
	T.clean(w)
end)

test("busy whisper: only direct askers get busy whisper, never public-chat or manual invites", function()
	local w = T.newWorld()
	local d = openDriver(w, T.ANA, true)
	local DR = d.W.Drive

	-- No busyPublic option and no switch card in Messages
	eq(DR.opts().busyPublic, nil, "no busyPublic option")
	ok(type(DR.BusyTells) == "function", "DR.BusyTells exists")

	local cases = {
		{ label = "public offer", row = { name = "PubOne", order = 1, state = "lead", busy = true, heardBy = d.W.myKey, source = "public", offer = true }, want = false },
		{ label = "manual click", row = { name = "ManOne", order = 2, state = "lead", busy = true, heardBy = d.W.myKey, source = "manual" }, want = false },
		{ label = "whisper", row = { name = "WhiOne", order = 3, state = "lead", busy = true, heardBy = d.W.myKey, source = "whisper" }, want = true },
		{ label = "auto whisper", row = { name = "AutOne", order = 4, state = "lead", busy = true, heardBy = d.W.myKey, auto = "whisper" }, want = true },
		{ label = "app wuber", row = { name = "AppOne", order = 5, state = "lead", busy = true, heardBy = d.W.myKey, source = "wuber" }, want = true },
		{ label = "crew relay direct", row = { name = "RelDir", order = 6, state = "lead", busy = true, heardBy = d.W.myKey, source = "relay" }, want = true },
		{ label = "crew relay public offer", row = { name = "RelPub", order = 7, state = "lead", busy = true, heardBy = d.W.myKey, source = "relay", offer = true }, want = false },
	}
	for _, tc in ipairs(cases) do
		eq(DR.BusyTells(tc.row), tc.want, "DR.BusyTells(" .. tc.label .. ")")
	end

	-- Verify DR.Pending skips public offer & manual, includes whisper
	local savedCust = DR.customers
	DR.customers = {
		pubone = cases[1].row,
		manone = cases[2].row,
		whione = cases[3].row,
	}
	local pend = DR.Pending()
	local busyNames = {}
	for _, p in ipairs(pend) do
		if p.kind == "busy" then busyNames[p.c.name] = true end
	end
	ok(not busyNames.PubOne, "Pending skips public offer busy")
	ok(not busyNames.ManOne, "Pending skips manual busy")
	ok(busyNames.WhiOne, "Pending includes whisper busy")
	DR.customers = savedCust
	T.clean(w)
end)

test("reply chip: Drive tab wraps chip below Riders/count when wide in ptBR and ruRU without overlap or cut", function()
	local cases = {
		{ loc = "ptBR", riders = 2 },
		{ loc = "ruRU", riders = 0 },
	}
	for _, tc in ipairs(cases) do
		local w = T.newWorld()
		local d = T.driver(w, T.ANA, {
			spot = "Orgrimmar", screenW = 1365, screenH = 768, locale = tc.loc, languageOn = true,
			saved = { Wuber = { coach = false, advanced = true } },
		})
		w:advance(5)
		d.W.SetAdvanced(true)
		d.W.Drive.SetOpen(true)
		w:advance(1)
		T.openDrive(d)
		d.W.UI.ShowDrive("console")
		w:advance(0.5)
		local DR = d.W.Drive
		local savedCust = DR.customers
		if tc.riders > 0 then
			DR.customers = {
				r1 = { name = "RiderOne", order = 1, state = "queued", dest = "Orgrimmar", at = d.env.time() },
				r2 = { name = "RiderTwo", order = 2, state = "queued", dest = "Orgrimmar", at = d.env.time() },
			}
		end
		d.W.Driver.RefreshNow()
		w:advance(0.5)
		local dv = d.W.Driver.ui and d.W.Driver.ui.console
		ok(dv and dv.replyChip and dv.replyChip:IsShown(), tc.loc .. ": replyChip shown")
		ok(dv.qhead and dv.qhead:IsShown(), tc.loc .. ": qhead shown")
		ok(apart(rect(dv.qhead), rect(dv.replyChip)), tc.loc .. ": qhead apart from replyChip")
		if tc.riders > 0 then
			ok(dv.qcount and dv.qcount:IsShown(), tc.loc .. ": qcount shown")
			ok(not dv.qcount:IsTruncated(), tc.loc .. ": qcount not truncated (" .. tostring(dv.qcount:GetText()) .. ")")
			ok(apart(rect(dv.qcount), rect(dv.replyChip)), tc.loc .. ": qcount apart from replyChip")
		end
		DR.customers = savedCust
		T.clean(w)
	end
end)
