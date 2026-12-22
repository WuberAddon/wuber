-- Module: UI.Settings.Pages
-- Purpose: The Driving rows of Settings (the engine's options, W.Drive): what every driver sees, and Advanced: inviting,
--   whispers and trades, summoning, adverts, the big button, the alert character, riders and notes.
--   (The pages frame, its moves, Help's words and the credits are in UI.Settings.Panel, the rows of This window in
--   UI.Settings.ThemePicker, the parts rows are made of in UI.Settings.Rows.)
-- API: (none)
-- Internals: dopts, btn, optToggle, keyRow, buildDriving, buildDriving2, buildDriving3, Mod.youDecideRow, Mod.resetEarningsRow (these
--   also under their old names on UI.Settings.Rows), buildNoteRows, Mod.buildDrivingPage (UI.Settings.Panel calls it), Mod.syncDriving,
--   Mod.badgeMotion;
--   sets UI.Settings.Rows.markYouDecide (the mark noteUnder puts on a row);
--   the old names of what stood here: Mod.scaleNow, Mod.realmTypeRow, Mod.syncRealmType, Mod.SetRealmTypePickerOpen,
--   Mod.winHeightRow, Mod.syncWinHeight, Mod.sizeRow, Mod.syncSizes, Mod.fxRow (UI.Settings.ThemePicker's), Mod.timeFormat (UI.Settings.Rows'); UI.Settings.Panel puts
--   the old names of its page movement, options page, credits and sections here
-- Uses: UI.Settings.Rows
-- Later: UI.Settings.Panel (UI.UpdateSettings and UI.LayoutSettings are called through UI at run time), Drive.* (W.Drive),
--   UI.Driver.Decide (W.Driver.ShowSetup), UI.Settings.ThemePicker (its rows' old names here; loads before, named here because a file list
--   from before 2.9.0 has no such file until the game restarts)
-- Events: listens Listen SETTINGS (drive.*), DRIVE_CREW, On PLAYER_REGEN_DISABLED (a key capture ends); fires SETTINGS
-- Standalone: no
-- Test: tests/ui/settings/pages_test.lua
-- From: UI.Settings.Panel (Wuber 2.4.2); the Driving rows from UI.Settings.Rows
--
local _, W = ...
local Mod = W.Module("UI.Settings.Pages", { "UI.Settings.Rows" })
local RowsMod = W.Mod("UI.Settings.Rows")
local LookMod = W.modules["UI.Settings.ThemePicker"] and W.Mod("UI.Settings.ThemePicker") or {} -- (none after a /reload with a file list from before 2.9.0)
local INNER = RowsMod.INNER
local PAD = RowsMod.PAD
local S = RowsMod.S
local N = RowsMod.N
local call = RowsMod.call
local db = RowsMod.db
local set = RowsMod.set
local st = RowsMod.st
local inCombat = RowsMod.inCombat
local safeScript = RowsMod.safeScript
local section = RowsMod.section
local row = RowsMod.row
local grow = RowsMod.grow
local toggleRow = RowsMod.toggleRow
local buttonRow = RowsMod.buttonRow
local fieldRow = RowsMod.fieldRow
local sliderRow = RowsMod.sliderRow
local segHeight = RowsMod.segHeight
local attachSwitchButton = RowsMod.attachSwitchButton
local noteUnder = RowsMod.noteUnder
local resetDone = RowsMod.resetDone
local ridersWaitingRow = RowsMod.ridersWaitingRow
local bgAlertsRow = RowsMod.bgAlertsRow
local NOTES = RowsMod.NOTES
local LISTWORDS = RowsMod.LISTWORDS
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- Driving (2.0): the engine's options (W.Drive), one row each
---------------------------------------------------------------------------

local function DR() return W.Drive or {} end
local function dopts()
	local o = call(DR().opts)
	return type(o) == "table" and o or {}
end

-- (round 9) this window is a crew member: its passphrase follows the captain's
local function crewWindow()
	local DRv = W.Drive
	if type(DRv) ~= "table" or type(DRv.IsCaptain) ~= "function" then return false end
	local ok, cap = pcall(DRv.IsCaptain)
	return ok and cap == false
end

-- the passphrase as it is in force here (the captain's on a crew window)
local function passOn()
	if type(W.PassphraseOn) == "function" then
		local ok, v = pcall(W.PassphraseOn)
		if ok then return v == true end
	end
	return dopts().showPass == true
end

local function setOpt(key, v)
	local d = DR()
	if type(d.SetOpt) == "function" then call(d.SetOpt, key, v) else dopts()[key] = v end
	W.Fire("SETTINGS", "drive." .. key)
end
local function btn()
	local db = W.db and W.db.drive
	local b = type(db) == "table" and db.button
	return type(b) == "table" and b or {}
end
local function btnChanged()
	local B = DR().Button
	if type(B) == "table" and type(B.Refresh) == "function" then call(B.Refresh) end
	W.Fire("SETTINGS", "drive.button")
end

-- true only when the game's Sound in Background setting is known to be off ("0"); read each time, never cached
local function soundInBgOff()
	local cc = rawget(_G, "C_CVar")
	local g1 = type(cc) == "table" and type(cc.GetCVar) == "function" and cc.GetCVar or nil
	local g2 = rawget(_G, "GetCVar")
	local raw
	for _, g in ipairs({ g1 or false, g2 or false }) do
		if raw == nil and type(g) == "function" then
			local ok, r = pcall(g, "Sound_EnableSoundWhenGameIsInBG")
			if ok and r ~= nil then raw = r end
		end
	end
	return raw ~= nil and S(raw) == "0"
end

local function optToggle(parent, y, key, label, desc, tip)
	return toggleRow(parent, y, "drive." .. key, label, desc, tip,
		function()
			local d = DR()
			if type(d.Opt) == "function" then return call(d.Opt, key) == true end
			return dopts()[key] == true
		end,
		function(on) setOpt(key, on) end)
end

local function listText(v)
	if type(v) == "table" then return table.concat(v, " ") end
	return S(v) or ""
end

local function driverNoteChar()
	local ch = type(W.Char) == "function" and call(W.Char)
	return type(ch) == "table" and ch or nil
end

local function buildNoteRows(drive, dy)
	local DL = W.DriverList
	if type(DL) ~= "table" or type(DL.CleanNote) ~= "function" then return dy end
	local LW = LISTWORDS
	local y, f, r = fieldRow(drive, dy, "driverNote", LW.noteName, LW.noteDesc, LW.noteTip,
		function()
			local ch = driverNoteChar()
			return ch and S(ch.driverNote) or ""
		end,
		function(text)
			local ch = driverNoteChar()
			if not ch then return end
			local plain = S(W.Plain(text)) or ""
			if plain:gsub("%s", "") == "" then
				ch.driverNote, st.noteWhy = nil, nil -- emptied: no note, nothing new is sent
			else
				local clean, why = DL.CleanNote(text)
				if clean then
					ch.driverNote, st.noteWhy = clean, nil -- kept; the next regular beacon carries it (no send now)
				else
					st.noteWhy = LW.noteWhy[why or "none"] or LW.noteWhy.other -- refused: the saved note stays
				end
			end
			W.Fire("SETTINGS", "driverNote")
		end, { max = DL.NOTE_MAX or 32, placeholder = LW.notePlaceholder })
	-- under the box: what everyone sees (always), and why a note was not saved or not sent (when so)
	local w = INNER - 28
	local pub = T.Para(r, "caption", "muted", w, "regular")
	local stat = T.Para(r, "caption", "red", w, "regular")
	local longest = W.Lf("Not saved: %s", LW.noteWhy.none)
	if #LW.noteFull > #longest then longest = LW.noteFull end
	local pubH = pub:SetPara(LW.noteSeen)
	local statH = stat:SetPara(longest)
	stat:SetText("")
	local extra = pubH + statH + 8
	grow(r, extra)
	f:ClearAllPoints()
	f:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 8, 12 + extra)
	stat:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 16, 10)
	pub:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 16, 10 + statH + 4)
	f.pub, f.stat = pub, stat
	local sync = f.Sync
	function f.Sync(self)
		sync(self)
		local txt = ""
		if st.noteWhy then
			txt = W.Lf("Not saved: %s", st.noteWhy)
		elseif DL.Full() then
			txt = LW.noteFull
		end
		stat:SetText(txt)
	end
	f:Sync()
	-- the block that says plainly what riders see, above the starter list row
	local sr
	sr, y = row(drive, y + extra, LW.seenName, LW.seenText, nil, nil, nil, { subSlack = 1.1 }) -- ~190 words: the wrap estimate runs one line short at 1366x768 and 1024x768
	return y
end

-- "press a key" capture for the big button
local function keyRow(parent, y)
	local r
	local tip = W.L["Press this key to click the big button, also with Wuber closed. Click Set, then press the key. Clear removes it."]
	-- (design 2) its two buttons sit under the words (a row has one control at its right)
	r, y = row(parent, y, W.L["Key for the big button"], W.L["None set"], tip, 82)
	local set = T.Pill(r, W.L["Set"], "dark", RowsMod.pillW(W.L["Set"], 84, 28), 28) -- wide enough for "Press..."
	set:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 16, 12)
	local clear = T.Pill(r, W.L["Clear"], "dark", RowsMod.pillW(W.L["Clear"], 66, 28), 28)
	clear:SetPoint("LEFT", set, "RIGHT", 8, 0)
	local cap = CreateFrame("Frame", nil, r)
	cap:SetAllPoints(r)
	cap:EnableKeyboard(false)
	-- Clear, hiding Settings and the start of a fight all end a capture the player walked away from
	local function cancelCapture()
		if not st.capturing then return end
		st.capturing = nil
		Try(cap, "EnableKeyboard", false)
		set:SetLabel(W.L["Set"])
	end
	st.cancelCapture = cancelCapture
	-- (#203) a press anywhere but on Set ends a capture the player walked away from: the keyboard goes back to the game
	pcall(cap.RegisterEvent, cap, "GLOBAL_MOUSE_DOWN")
	safeScript(cap, "OnEvent", function()
		if not st.capturing then return end
		local foci
		if type(GetMouseFoci) == "function" then
			local okf, list = pcall(GetMouseFoci)
			if okf and type(list) == "table" then foci = list end
		elseif type(GetMouseFocus) == "function" then
			local okf, one = pcall(GetMouseFocus)
			if okf and one then foci = { one } end
		end
		for _, fr in ipairs(foci or {}) do
			if fr == set then return end
		end
		cancelCapture()
	end)
	safeScript(cap, "OnHide", cancelCapture)
	safeScript(set, "OnClick", function()
		if inCombat() then UI.Toast(W.L["After the fight"], "warn") return end
		st.capturing = true
		set:SetLabel(W.L["Press..."])
		Try(cap, "EnableKeyboard", true)
		-- restricted in a battleground or arena match too (W.Restricted); off is a new frame's own value, so nothing is lost
		if not W.Restricted() then Try(cap, "SetPropagateKeyboardInput", false) end
	end)
	safeScript(cap, "OnKeyDown", function(_, key)
		key = S(key)
		if not st.capturing or not key then return end
		if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then return end
		st.capturing = nil
		Try(cap, "EnableKeyboard", false)
		set:SetLabel(W.L["Set"])
		if key == "ESCAPE" then return end
		local mods = ""
		if call(IsAltKeyDown) == true then mods = mods .. "ALT-" end
		if call(IsControlKeyDown) == true then mods = mods .. "CTRL-" end
		if call(IsShiftKeyDown) == true then mods = mods .. "SHIFT-" end
		local d = DR()
		if type(d.SetKey) == "function" then call(d.SetKey, mods .. key) else btn().key = mods .. key end
		UI.Toast(W.Lf("The big button is on %s", mods .. key), "info")
		UI.UpdateSettings()
	end)
	-- the client turns keyboard input ON for a frame once OnKeyDown is set (and propagate is off), so the cover would eat every
	-- key: switch it off AFTER the script is set, and again whenever the row shows (only a capture takes keys)
	Try(cap, "EnableKeyboard", false)
	safeScript(cap, "OnShow", function() if not st.capturing then Try(cap, "EnableKeyboard", false) end end)
	safeScript(clear, "OnClick", function()
		cancelCapture()
		local d = DR()
		if type(d.SetKey) == "function" then call(d.SetKey, nil) else btn().key = nil end
		UI.UpdateSettings()
	end)
	T.Tip(set, W.L["Set a key"], W.L["Click, then press the key you want (Shift, Ctrl or Alt with it is fine). Esc cancels."])
	T.Tip(clear, W.L["Clear"], W.L["No key for the big button."])
	st.keyRow = r
	st.controls["drive.key"] = set
	return bgAlertsRow(parent, ridersWaitingRow(parent, y))
end

local function buildDriving(drive, dy)
	dy = section(drive, dy, W.L["Driving: inviting"])
	-- (2.3.2) off by default; turning it on asks first (DR.SetAutoPublic's warning),
	-- so the switch stays off until Yes, and Cancel leaves it off
	dy = toggleRow(drive, dy, "drive.autoPublic", W.L["Invite public chat riders"], W.L["Public chat channels you read, not whispers."],
		W.L["On: invites riders in the public chat channels you read (see Chat channels) who name your place. Wuber can misread chat, so it asks you once when you switch this on. Off: click a name to invite."],
		function() return dopts().autoPublic == true end,
		function(on, t)
			local d = DR()
			if not on or type(d.SetAutoPublic) ~= "function" then return setOpt("autoPublic", on) end
			-- the click's own slide to "on" is still running: SetOn(false) alone left the
			-- knob ticked and the track grey once the slide ended. Settle on the real value now, when
			-- the answer comes, and when the popup goes away without one (Escape, another popup).
			local function settle()
				local tg = st.controls["drive.autoPublic"] or t
				if not tg then return end
				local real = dopts().autoPublic == true
				T.Tween(tg, 0, 0, function() end) -- from == to ends a running slide
				tg:SetOn(real)
				UI.UpdateSettings()
			end
			local function watch(n)
				W.After(0.25, function()
					local find = rawget(_G, "StaticPopup_FindVisible")
					if n < 400 and type(find) == "function" and find(d.PUBLIC_POPUP) then return watch(n + 1) end
					settle()
				end)
			end
			if dopts().autoPublic ~= true then settle() end
			local res = call(d.SetAutoPublic, true, settle)
			if res == "asked" then watch(0) end
			-- (review #6) no popup to ask with: say so, as /wuber drive market does
			if res == nil then UI.Toast(W.L["Invite public chat riders: off (the warning can't be shown right now)."], "warn") end
		end)
	dy = buildNoteRows(drive, dy)
	dy = toggleRow(drive, dy, "starter", W.L["List me in Wuber's starter list"], W.L["Your name ships in the next Wuber release so new riders can find you."],
		W.L["On: your character's name may be written into the next Wuber release, as a driver new riders can ask. Off: it is left out of the next release; a release already out keeps it until the one after. New Wuber users start with a short list of drivers to ask. On: you can be on it (only your name; riders still see you only when you answer them yourself). Off: you are never put on it. Off also keeps you out of riders' \"Seen in the last 48 hours\" counts."],
		function()
			local ch = type(W.Char) == "function" and call(W.Char)
			return not (type(ch) == "table" and ch.starter == false)
		end, function(on)
			local ch = type(W.Char) == "function" and call(W.Char)
			if type(ch) ~= "table" then return end
			ch.starter = on and true or false
			W.Fire("SETTINGS", "starter")
			if type(W.SendBeacon) == "function" then call(W.SendBeacon) end
		end)
	local beforeStarterH = st.controls["starter"] and st.controls["starter"].row and (N(st.controls["starter"].row:GetHeight()) or 0) or 0
	if type(RowsMod.syncStarterNote) == "function" then RowsMod.syncStarterNote() end
	local afterStarterH = st.controls["starter"] and st.controls["starter"].row and (N(st.controls["starter"].row:GetHeight()) or 0) or 0
	dy = dy + (afterStarterH - beforeStarterH)
	-- (Group Finder, B1) off by default; its words are drafts kept in W.GroupFinder.DRAFT_WORDS
	if type(W.GroupFinder) == "table" and type(W.GroupFinder.DRAFT_WORDS) == "table" then
		local gw = W.GroupFinder.DRAFT_WORDS
		dy = toggleRow(drive, dy, "groupFinder", gw.settingName, gw.settingHint, gw.settingHint,
			function() return db().groupFinder == true end, function(on) set("groupFinder", on and true or false) end)
	end
	dy = sliderRow(drive, dy, "drive.maxGroup", W.L["Group size"], W.L["auto: 5, or 10 with a crew of 3+"],
		W.L["One rider at a time; the next after the last pays. Size includes your crew. Over 5, the game asks once for a raid."],
		{ min = 1, max = 40, step = 1, value = 2, live = false, labelW = 90,
			get = function()
				local o = dopts()
				if o.oneAtATime == true then return 1 end
				local v = N(o.maxGroup) or 0
				if v < 3 then return 2 end
				return math.min(40, math.floor(v))
			end,
			format = function(v)
				v = math.floor((N(v) or 2) + 0.5)
				if v <= 1 then return W.L["One at a time"] end
				if v == 2 then return W.L["Auto"] end
				return W.Lf("%d people", v)
			end,
			onChange = function(v)
				v = math.floor((N(v) or 2) + 0.5)
				if v <= 1 then
					setOpt("oneAtATime", true)
				elseif v == 2 then
					setOpt("oneAtATime", false)
					setOpt("maxGroup", 0)
				else
					setOpt("oneAtATime", false)
					setOpt("maxGroup", v)
				end
			end })
	dy = optToggle(drive, dy, "takeNextRider", W.L["Take the next rider while one is on the way"],
		W.L["Off: one rider at a time. On: up to 2 more riders can book while one is on the way."], "")
	-- (2.9.1) Take turns: the crew's Warlocks summon by Soul Shards (Drive.Service's DR.TakesTurns; shared with the crew)
	dy = optToggle(drive, dy, "takeTurns", W.L["Take turns"],
		W.L["Off: the main Warlock summons until out of Soul Shards. On: the Warlock with the most Soul Shards summons next."], "")
	-- (2.9.1) WUBER HOUR: auto-join every day 16:20-17:19 realm time (off by default; W.Char().wuberHourAuto)
	dy = toggleRow(drive, dy, "drive.wuberHourAuto", W.L["WUBER HOUR"],
		W.L["Join WUBER HOUR automatically (16:20-17:19 realm time, 67s cap)."], -- the row's subtitle
		W.L["On: join WUBER HOUR every day from 16:20 to 17:19 realm time. Your fare caps at 67s during the hour and returns to your normal price at 17:20. Off: stay at your normal price unless you join for today."], -- the row's tip
		function()
			-- (2.9.4) on while in today's hour too (joined from the pop-up), so switching it off leaves the hour
			local ch = type(W.Char) == "function" and call(W.Char)
			if type(ch) == "table" and ch.wuberHourAuto == true then return true end
			local d = DR()
			return type(d.WuberHourOptedIn) == "function" and call(d.WuberHourOptedIn) == true or false
		end,
		function(on)
			local d = DR()
			if type(d.WuberHourSetAuto) == "function" then
				call(d.WuberHourSetAuto, on)
			else
				local ch = type(W.Char) == "function" and call(W.Char)
				if type(ch) == "table" then ch.wuberHourAuto = on and true or false end
				W.Fire("SETTINGS", "wuberHourAuto")
			end
		end)
	dy = optToggle(drive, dy, "autoReply", W.L["Whisper back to public requests"], W.L["Advanced: one whisper, then they whisper you."],
		W.L["Whispers once to a clear public request for your place. Once an hour per person; never in combat, a raid, an instance or a ride."])
	st.notes = st.notes or {}
	dy, st.notes.autoReply = noteUnder(st.controls["drive.autoReply"], dy, NOTES.replyNote) -- (quick wins)
	dy = Mod.markYouDecide(st.controls["drive.autoReply"], dy) -- (2.8.0)
	-- (localisation) only on a translated client: an English client writes English anyway and has no such row
	if W.Locale.Active() then dy = optToggle(drive, dy, "writeEnglish", W.L["Write to other players in English"], W.L["Whispers and group lines Wuber writes for you go out in English, for realms with players of many languages."], "") end
	local function syncPortalRow()
		local sw = st.controls and st.controls["drive.answerPortals"]
		if not sw then return end
		local replyOn = dopts().autoReply ~= false
		local on = dopts().answerPortals ~= false
		if sw.on ~= on then sw:SetOn(on) end
		sw.disabled = not replyOn
		Try(sw, "EnableMouse", replyOn)
		local r = sw.row or sw:GetParent()
		if r then Try(r, "SetAlpha", replyOn and 1 or 0.4) end
	end
	dy = toggleRow(drive, dy, "drive.answerPortals", W.L["Also answer portal requests"], "",
		W.L["Treats someone asking a mage for a portal to your place like any summon request: the same whisper and the same invite. Needs Whisper back to public requests."],
		function() return dopts().answerPortals ~= false end,
		function(on)
			if dopts().autoReply == false then return end
			setOpt("answerPortals", on)
		end)
	dy = Mod.markYouDecide(st.controls["drive.answerPortals"], dy) -- (2.8.0)
	syncPortalRow()
	if not st.portalSyncHooked then
		st.portalSyncHooked = true
		W.Listen("SETTINGS", function(key)
			if key == "drive.autoReply" then
				local ar = st.controls and st.controls["drive.autoReply"]
				if ar and ar.SetOn and ar.on ~= (dopts().autoReply ~= false) then ar:SetOn(dopts().autoReply ~= false, true) end
			end
			if key == "drive.autoReply" or key == "drive.answerPortals" then syncPortalRow() end
		end)
	end
	dy = toggleRow(drive, dy, "drive.skipLowOffers", W.L["Skip requests that offer less than my price"], "",
		W.L["Wuber does not invite or whisper someone in public chat or in a whisper who offers less than your price, like 70s when you ask 1g. A request with no price still counts."],
		function() return dopts().skipLowOffers ~= false end,
		function(on) setOpt("skipLowOffers", on) end)
	dy = Mod.markYouDecide(st.controls["drive.skipLowOffers"], dy) -- (2.8.0)
	-- (accept lower price) the lowest price taken from someone who names their own; only with the skip switch off
	local function lowGet()
		local ch = W.Char and W.Char()
		local v = type(ch) == "table" and tonumber(ch.lowestPrice) or nil
		return (v and v > 0) and W.Money(v) or ""
	end
	dy = fieldRow(drive, dy, "drive.lowestPrice", W.L["Lowest price I accept"], W.L["Empty: off."],
		W.L["Someone in public chat or in a whisper who offers less than your price, but at least this, gets the ride for what they offered, and the whisper back names their price. Less than this is skipped. Needs Skip requests that offer less than my price off. Empty: off."],
		lowGet, function(t)
			t = S(t) or ""
			if t:gsub("%s", "") == "" then
				call(DR().SetLowestPrice, nil)
			else
				local copper = W.ParseMoney(t)
				if copper then call(DR().SetLowestPrice, copper) end
			end
			W.Fire("SETTINGS", "drive.lowestPrice")
		end, { max = 16, placeholder = "70s" })
	local function syncLowRow()
		local f = st.controls and st.controls["drive.lowestPrice"]
		if not f then return end
		local usable = dopts().skipLowOffers == false
		f.disabled = not usable
		if f.edit then
			Try(f.edit, "EnableMouse", usable)
			if not usable then Try(f.edit, "ClearFocus") end
		end
		local r = f:GetParent()
		if r then Try(r, "SetAlpha", usable and 1 or 0.4) end
	end
	syncLowRow()
	if not st.lowSyncHooked then
		st.lowSyncHooked = true
		W.Listen("SETTINGS", function(key)
			if key == "drive.skipLowOffers" or key == "drive.lowestPrice" then syncLowRow() end
		end)
	end
	-- (regulars, step 1) a lower price for a rider who has had enough rides from this driver; off until both numbers are set
	local function regGet(which)
		return function()
			local ch = W.Char and W.Char()
			local r = type(ch) == "table" and ch.regulars or nil
			local v = type(r) == "table" and tonumber(r[which]) or nil
			return v and tostring(v) or ""
		end
	end
	local function regPut(which)
		return function(t)
			t = S(t) or ""
			call(DR().SetRegularsPart, which, tonumber((t:gsub("%s", ""))))
			W.Fire("SETTINGS", "drive.regulars")
			local f = st.controls and st.controls[which == "after" and "drive.regularsAfter" or "drive.regularsOff"]
			if f and f.Sync then f:Sync() end
		end
	end
	local REG_TIP = W.L["Give a lower price to a rider who has already had enough rides from you. Set both numbers: how many rides they need (1 to 99) and how much off your price, in percent (1 to 50). Wuber counts the rides in your own earnings log, never goes under its lowest fare, and a lower price the rider typed and you accepted still wins. The rider gets no new line about it: the lower price simply appears in your normal price message. Empty: off."]
	dy = fieldRow(drive, dy, "drive.regularsAfter", W.L["Regulars: rides needed"], W.L["Empty: off."], REG_TIP,
		regGet("after"), regPut("after"), { max = 2, placeholder = "5" })
	dy = fieldRow(drive, dy, "drive.regularsOff", W.L["Regulars: percent off"], W.L["Empty: off."], REG_TIP,
		regGet("off"), regPut("off"), { max = 2, placeholder = "10" })
	dy = toggleRow(drive, dy, "drive.autoPause", W.L["Pause driving when I am away, in an instance or on a flight"], "",
		W.L["While you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you. It carries on by itself when you are back. Whether you are online as a driver is not changed."],
		function() return dopts().autoPause ~= false end,
		function(on) setOpt("autoPause", on) end)
	dy = optToggle(drive, dy, "awayGuard", W.L["Pausing you when you are away"], "", "")
	-- (2.5.1) power users with several Warlocks: off by default (Drive.Service's DR.CrewParked)
	dy = toggleRow(drive, dy, "drive.clickersOffline", W.L["Keep driving with clickers offline"], "",
		W.L["For power users: stay open and take riders while your clickers are logged out. Log them in when a rider is waiting; nothing is summoned until enough of them can click."],
		function() return dopts().clickersOffline == true end,
		function(on) setOpt("clickersOffline", on) end)
	dy = Mod.markYouDecide(st.controls["drive.clickersOffline"], dy) -- (2.8.0)
	-- (2.6.2) "Open with my crew on call": off by default, needs at least 2 saved Crew members
	local function hasTwoSavedCrew()
		local dr = DR()
		if type(dr) ~= "table" or type(dr.Crew) ~= "function" then return false end
		local n = 0
		for _, m in ipairs(dr.Crew()) do
			if not m.me then n = n + 1 end
		end
		return n >= ((dr.CREW_NEED or 3) - 1)
	end
	local onCallLabel = W.L["Open with my crew on call"]
	local onCallTip = W.L["For when your clickers are friends nearby. Riders see you as busy until two clickers are in your group."]
	local onCallNeedTip = W.L["Save two crew members in Crew first."]
	local onCallRow
	local function syncCrewOnCallRow()
		local sw = st.controls and st.controls["drive.crewOnCall"]
		if not sw then return end
		local okCrew = hasTwoSavedCrew()
		local on = dopts().crewOnCall == true
		if sw.on ~= on then sw:SetOn(on) end
		sw.disabled = not okCrew
		Try(sw, "EnableMouse", okCrew)
		local r = sw.row or sw:GetParent()
		if r then Try(r, "SetAlpha", okCrew and 1 or 0.4) end
	end
	dy, onCallRow = toggleRow(drive, dy, "drive.crewOnCall", onCallLabel, "", onCallTip,
		function() return dopts().crewOnCall == true end,
		function(on)
			if not hasTwoSavedCrew() then return end
			setOpt("crewOnCall", on)
		end)
	local onCallTipFn = function() return hasTwoSavedCrew() and onCallTip or onCallNeedTip end
	T.Tip(onCallRow, onCallLabel, onCallTipFn)
	T.Tip(onCallRow and onCallRow.switch, onCallLabel, onCallTipFn)
	syncCrewOnCallRow()
	if not st.crewOnCallHooked then
		st.crewOnCallHooked = true
		W.Listen("DRIVE_CREW", syncCrewOnCallRow)
		W.Listen("SETTINGS", function(key)
			if key == "drive.crewOnCall" then syncCrewOnCallRow() end
		end)
	end
	dy = optToggle(drive, dy, "autoAccept", W.L["Accepting your crew's invites"], "", "")
	dy = optToggle(drive, dy, "shareNotes", W.L["Sharing notes with your own accounts"], "", "")
	local cr
	local watchTip = W.L["The public channels Wuber reads for riders. Usually: services, trade, lookingforgroup, world, general."]
	local adTip = W.L["Where your adverts go, in turn: the one posted to longest ago first. Usually services, trade, lookingforgroup."]
	cr, dy = row(drive, dy, W.L["Chat channels"], "", watchTip .. " " .. adTip, 164)
	local lbl1 = T.Text(cr, "caption", "muted", "LEFT", "medium")
	lbl1:SetWidth(INNER - 32)
	lbl1:SetText(W.L["Read these"])
	lbl1:SetPoint("BOTTOMLEFT", cr, "BOTTOMLEFT", 16, 102)
	local wfGet = function() return listText(dopts().watchChannels) end
	local wf = T.Field(cr, INNER - 16, 30, {
		max = 120, placeholder = "", size = "caption",
		get = wfGet, onCommit = function(t) setOpt("watchChannels", t) end,
	})
	wf:SetPoint("BOTTOMLEFT", cr, "BOTTOMLEFT", 8, 68)
	wf.edit:ClearAllPoints()
	wf.edit:SetPoint("TOPLEFT", wf, "TOPLEFT", 10, 0)
	wf.edit:SetPoint("BOTTOMRIGHT", wf, "BOTTOMRIGHT", -10, 0)
	T.Tip(wf.edit, W.L["Read these"], watchTip)
	wf.get = wfGet
	st.controls["drive.watchChannels"] = wf
	st.fields[#st.fields + 1] = wf
	local lbl2 = T.Text(cr, "caption", "muted", "LEFT", "medium")
	lbl2:SetWidth(INNER - 32)
	lbl2:SetText(W.L["Advertise in these"])
	lbl2:SetPoint("BOTTOMLEFT", cr, "BOTTOMLEFT", 16, 46)
	local afGet = function() return listText(dopts().adChannels) end
	local af = T.Field(cr, INNER - 16, 30, {
		max = 120, placeholder = "", size = "caption",
		get = afGet, onCommit = function(t) setOpt("adChannels", t) end,
	})
	af:SetPoint("BOTTOMLEFT", cr, "BOTTOMLEFT", 8, 12)
	af.edit:ClearAllPoints()
	af.edit:SetPoint("TOPLEFT", af, "TOPLEFT", 10, 0)
	af.edit:SetPoint("BOTTOMRIGHT", af, "BOTTOMRIGHT", -10, 0)
	T.Tip(af.edit, W.L["Advertise in these"], adTip)
	af.get = afGet
	st.controls["drive.adChannels"] = af
	st.fields[#st.fields + 1] = af
	dy = fieldRow(drive, dy, "drive.keywords", W.L["Request words"], W.L["A whisper with one of these is a request."],
		W.L["Words that make a whisper a request, separated by spaces: summon summons summ sum inv invite ride taxi."],
		function() return listText(dopts().keywords) end, function(t) setOpt("keywords", t) end)
	dy = optToggle(drive, dy, "watchPublic", W.L["Listing people who ask for a summon in public chat"], "", "")
	dy = optToggle(drive, dy, "watchBounty", W.L["Showing what riders want"], "", "")

	dy = section(drive, dy + 4, W.L["Driving: whispers and trades"])
	local wr
	wr, dy = row(drive, dy, W.L["How whispers leave"], W.L["Button: your click sends them."],
		W.L["Button: each whisper goes out when you click the big button (the safe way). Chat box: Wuber types it, you press Enter. Off: riders are told nothing."], 84)
	local seg = RowsMod.segmented(wr, {
		{ value = "auto", label = "Button", tip = W.L["Your big-button click sends each whisper (falls back to the chat box if your whispers do not go through)."] },
		{ value = "box", label = W.L["Chat box"], tip = W.L["Wuber puts each whisper in the chat box; Enter sends it."] },
		{ value = "off", label = W.L["Off"], tip = W.L["No whispers at all."] },
	}, "auto", function(v) setOpt("whisperMode", v) end, INNER - 28, 30)
	seg:SetPoint("BOTTOMLEFT", wr, "BOTTOMLEFT", 16, 12)
	st.controls["drive.whisperMode"] = seg
	dy = optToggle(drive, dy, "acceptUnder", W.L["Count a smaller payment as paid"], W.L["Off: they're asked for the rest."],
		W.L["Off: the big button never accepts less than your price; the rider is asked for the rest. On: any payment counts."])
	dy = optToggle(drive, dy, "autoTrade", W.L["Opening the trade for a rider who landed"], "", "")
	dy = optToggle(drive, dy, "remindPay", W.L["Reminding riders who haven't paid"], "", "")
	-- a crew window follows its captain's setting here, like "Show ride passphrase": a click there changes nothing
	local kr
	local kickNowTip = W.L["Your thank-you click also removes the rider."]
	local kickFullTip = W.L["Only when the group is full and another rider is waiting."]
	local kickOffTip = W.L["Riders stay until they leave."]
	local function kickMode()
		local ko = dopts()
		if ko.kickAfter == false then return "off" end
		return ko.kickNow == true and "now" or "full"
	end
	kr, dy = row(drive, dy, W.L["Remove riders after the thanks"], W.L["Shared with your crew."], kickFullTip .. " " .. W.L["Shared with your crew."], 84)
	local kseg = RowsMod.segmented(kr, {
		{ value = "now", label = W.L["At once"], tip = kickNowTip },
		{ value = "full", label = W.L["When full"], tip = kickFullTip },
		{ value = "off", label = W.L["Off"], tip = kickOffTip },
	}, kickMode(), function(v, self)
		if crewWindow() then
			if self then self:SetValue(kickMode()) end
			return
		end
		dopts().kickNow = (v == "now")
		setOpt("kickAfter", v ~= "off")
	end, INNER - 28, 30)
	kseg:SetPoint("BOTTOMLEFT", kr, "BOTTOMLEFT", 16, 12)
	kseg.row = kr
	st.controls["drive.kickAfter"] = kseg
	local lr
	local blkTip = W.L["A rider who was summoned, landed and left the group owing gold is blocked by themselves (Undo for 10 seconds)."]
	local tellTip = W.L["A blocked player who asks again gets one whisper saying why (at most once every ten minutes)."]
	local lo = dopts()
	local lv0 = lo.autoBlock ~= true and "off" or (lo.tellBlocked == true and "tell" or "quiet")
	lr, dy = row(drive, dy, W.L["Riders who leave without paying"], W.L["You get a toast with Undo."], blkTip .. " " .. tellTip, 84)
	local lseg = RowsMod.segmented(lr, {
		{ value = "tell", label = W.L["Block and tell them"], tip = blkTip .. " " .. tellTip },
		{ value = "quiet", label = W.L["Block quietly"], tip = blkTip },
		{ value = "off", label = W.L["Do nothing"], tip = W.L["Nothing happens: the rider stays unblocked and you only get a toast."] },
	}, lv0, function(v)
		if v == "tell" then
			setOpt("autoBlock", true)
			setOpt("tellBlocked", true)
		elseif v == "quiet" then
			setOpt("autoBlock", true)
			setOpt("tellBlocked", false)
		else
			setOpt("autoBlock", false)
		end
	end, INNER - 12, 30, { byLabel = true, pad = 6 })
	lseg:SetPoint("BOTTOMLEFT", lr, "BOTTOMLEFT", 6, 12)
	dy = Mod.markYouDecide(lr, dy) -- (2.8.0)
	st.controls["drive.leavers"] = lseg

	-- (2.8.2) who gets the "already in a group" whisper and the "you can still pay by mail" whisper: Everyone (as
	-- before), Wuber users only (Drive.Book's DR.HasWuber), Nobody. Only the whisper changes, never the ride or the payment.
	local function whisperChoice(key, ctlKey, label, desc, tip)
		local wr
		wr, dy = row(drive, dy, label, desc, tip, 84)
		local wseg = RowsMod.segmented(wr, {
			{ value = "all", label = W.L["Everyone"], tip = tip },
			{ value = "wuber", label = W.L["Wuber users only"], tip = tip },
			{ value = "none", label = W.L["Nobody"], tip = tip },
		}, DR().WhisperChoice and DR().WhisperChoice(key) or "all", function(v) setOpt(key, v) end, INNER - 12, 30, { byLabel = true, pad = 6, stackIfTight = true })
		-- (a language whose three words do not fit side by side stacks them: the words stay whole)
		local wh = segHeight(wseg)
		if wh > 30 then dy = dy + grow(wr, wh - 30) end
		wseg:SetPoint("BOTTOMLEFT", wr, "BOTTOMLEFT", 6, 12)
		st.controls[ctlKey] = wseg
	end
	local busyTip = W.L["Everyone: any rider who asks while you cannot invite them. Wuber users only: only riders Wuber knows run Wuber. Nobody: that whisper is never offered."]
	local mailTip = W.L["Everyone: any rider who left owing. Wuber users only: only riders Wuber knows run Wuber. Nobody: that whisper is never offered."]
	whisperChoice("busyWhisper", "drive.busyWhisper", W.L["Whisper to riders already in a group"],
		W.L["Who is told to leave their group and whisper you again."], busyTip)
	whisperChoice("mailWhisper", "drive.mailWhisper", W.L["Whisper about paying by mail"],
		W.L["Who is told they can still pay by mail. What riders owe and the mail list stay as they are."], mailTip)

	if W.SCROLL_HOP_ON == true then
		dy = toggleRow(drive, dy, "drive.allowScrollHop", W.L["Allow Scroll of Liminal Passage hops"],
			W.L["Let Mages with Wuber book a resting scroll hop to you."], -- row desc (T.Para)
			W.L["Let Mages with Wuber book a resting scroll hop to you."], -- row tip
			function() return dopts().allowScrollHop == true end,
			function(on) setOpt("allowScrollHop", on) end)
		dy = fieldRow(drive, dy, "drive.scrollHopFee", W.L["Hop fee"],
			W.L["Gold asked by trade for a Scroll Hop or scroll arrival."], -- row desc (T.Para)
			W.L["Gold asked by trade for a Scroll Hop or scroll arrival."], -- row tip
			function()
				local v = (DR() and type(DR().Opt) == "function" and tonumber(DR().Opt("scrollHopFee"))) or tonumber(dopts().scrollHopFee) or 5000
				return W.Money(v)
			end,
			function(t)
				t = S(t) or ""
				if t:gsub("%s", "") == "" then
					setOpt("scrollHopFee", 5000)
				else
					local copper = W.ParseMoney(t)
					if copper then setOpt("scrollHopFee", copper) end
				end
				W.Fire("SETTINGS", "drive.scrollHopFee")
				local f = st.controls and st.controls["drive.scrollHopFee"]
				if f and f.Sync then f:Sync() end
			end, { max = 16, placeholder = "50s" })
	end
	dy = toggleRow(drive, dy, "drive.scrollProtection", W.L["Auto-block summon scroll abusers"],
		W.L["Only when a scroll cast is seen during a summon."], -- row desc (T.Para)
		W.L["Only when a scroll cast is seen during a summon."], -- row tip
		function() return dopts().scrollProtection ~= false end,
		function(on) setOpt("scrollProtection", on) end)

	dy = section(drive, dy + 4, W.L["Driving: summoning"])
	dy = sliderRow(drive, dy, "drive.lowShards", W.L["Warn me at this many shards"], W.L["0: never"],
		W.L["A warning when your Soul Shards drop to this many, and each one lower."],
		{ min = 0, max = 10, step = 1, value = 3, get = function() return N(dopts().lowShards) or 3 end,
			format = function(v) return v == 0 and W.L["never"] or W.Plural(math.floor(v), "%d shard", "%d shards") end,
			onChange = function(v) setOpt("lowShards", v) end })
	dy = fieldRow(drive, dy, "drive.ritual", W.L["Summoning spell name"], W.L["Advanced: only if the button won't cast."],
		W.L["The summoning spell's name as your game shows it, if the button can't find it (another language). Empty: found by itself."],
		function() return S(dopts().ritual) or "" end, function(t) setOpt("ritual", t) end, { placeholder = W.L["Found by itself"] })
	dy = optToggle(drive, dy, "needShards", W.L["Only casting with a Soul Shard"], "", "")
	dy = optToggle(drive, dy, "raidsum", W.L["Whispering raiders when their summon starts"], "", "")
	dy = optToggle(drive, dy, "raidclick", W.L["Asking the raid to click the portal"], "", "")
	dy = optToggle(drive, dy, "summonCallout", W.L["Call out summons in group chat"], -- row
		W.L["Posts a short line in party or raid chat when you start a summon."], -- row desc (T.Para)
		W.L["On: when you click the big button to start a summon, posts one line in raid chat (if in a raid) or party chat (if in a party) asking everyone to click the portal. At most once every 20 seconds per rider; never in dungeons, raids, battlegrounds, arenas or instance groups. Off: no group chat callout."]) -- row tip
	dy = optToggle(drive, dy, "summonMarker", W.L["Mark the player being summoned"], -- row
		W.L["Puts a raid marker on the rider when your summon starts."], -- row desc (T.Para)
		W.L["On: when your summon starts on a rider, puts a free raid marker on them (prefers Star through Square, and only uses Cross or Skull if those are taken). If all 8 markers are used, moves the oldest finished Wuber marker. Keeps the marker after arrival, and clears only Wuber's own marker when the ride ends, the rider leaves the group, or you stop or pause driving. Never replaces or clears markers set by the group, and never runs in combat, dungeons, raids, battlegrounds, arenas, or instance groups. In a raid you need leader or assistant; in a party anyone can mark. Off: never sets raid markers."]) -- row tip

	dy = section(drive, dy + 4, W.L["Driving: adverts"])
	dy = sliderRow(drive, dy, "drive.adEvery", W.L["Advert reminder"], W.L["0: never"],
		W.L["The Advertise button turns violet and rings after this many minutes (15 at least). It never posts by itself."],
		{ min = 0, max = 60, step = 5, value = 15, labelW = 100, get = function() return N(dopts().adEvery) or 15 end,
			format = function(v) return v == 0 and W.L["never"] or W.Lf("every %d min", math.floor(math.max(15, v))) end,
			onChange = function(v) if v > 0 and v < 15 then v = 15 end setOpt("adEvery", v) end })
	-- (line tester) "What would this line do?": a dry run. DR.WouldDo only reads; the line and the source are kept for this
	-- window only (st.lineTest), never saved, and nothing is sent.
	local LT_LABEL = { invite = W.L["Would invite"], lead = W.L["Would hold as a lead"], skip = W.L["Would skip"], ignore = W.L["Would ignore"] }
	local LT_TIP = W.L["Type or paste a chat line and choose where it came from. Wuber says what Auto mode would do with it, and why: invite, hold as a lead, skip or ignore. It follows your own settings, your price, Lowest price I accept and the pause. Nothing is sent, nobody is invited and nothing is saved."]
	st.lineTest = st.lineTest or { text = "", source = "public" }
	local lt = st.lineTest
	local lr
	lr, dy = row(drive, dy, W.L["What would this line do?"], W.L["Nothing is sent or saved."], LT_TIP, 178)
	local ltResult = T.Para(lr, "caption", "muted", INNER - 32, "regular")
	ltResult:SetPoint("BOTTOMLEFT", lr, "BOTTOMLEFT", 16, 12)
	local function ltShow()
		local d = DR()
		local line = S(lt.text) or ""
		local shown = ""
		local r = line:gsub("%s", "") ~= "" and type(d.WouldDo) == "function" and call(d.WouldDo, line, lt.source) or nil
		if type(r) == "table" then
			local what = LT_LABEL[r.action] or W.L["Would ignore"]
			if r.note then
				shown = W.Lf("%s: %s (%s).", what, tostring(r.reason or ""), tostring(r.note))
			else
				shown = W.Lf("%s: %s.", what, tostring(r.reason or ""))
			end
		end
		st.lineTestShown = shown -- (for tests)
		ltResult:SetPara(shown)
	end
	local ltField = T.Field(lr, INNER - 16, 30, {
		max = 200, placeholder = W.L["Paste a chat line"], size = "caption",
		get = function() return lt.text end,
		onCommit = function(text) lt.text = S(text) or "" ltShow() end,
	})
	ltField:SetPoint("BOTTOMLEFT", lr, "BOTTOMLEFT", 8, 48)
	ltField.edit:ClearAllPoints()
	ltField.edit:SetPoint("TOPLEFT", ltField, "TOPLEFT", 10, 0)
	ltField.edit:SetPoint("BOTTOMRIGHT", ltField, "BOTTOMRIGHT", -10, 0)
	T.Tip(ltField.edit, W.L["What would this line do?"], LT_TIP)
	ltField.get = function() return lt.text end
	st.controls["drive.lineTest"] = ltField
	st.fields[#st.fields + 1] = ltField
	local ltSeg = T.Segmented(lr, {
		{ value = "public", label = W.L["Public chat"], tip = W.L["The line was said in a public channel you read."] },
		{ value = "whisper", label = W.L["Whisper"], tip = W.L["The line was whispered to you."] },
	}, lt.source, function(v) lt.source = v == "whisper" and "whisper" or "public" ltShow() end, INNER - 28, 30)
	ltSeg:SetPoint("BOTTOMLEFT", lr, "BOTTOMLEFT", 16, 86)
	st.controls["drive.lineTestSource"] = ltSeg
	return dy
end

-- the big button and the alert character
local function buildDriving2(drive, dy)
	dy = section(drive, dy + 4, W.L["Driving: the big button"])
	dy = sliderRow(drive, dy, "drive.scale", W.L["Big button size"], W.L["Fit: sized for your window"],
		W.L["Makes the floating big button bigger or smaller. Fit window sizes it for small screens."],
		{ min = 0.5, max = 3, step = 0.1, value = 1, live = false,
			get = function() return N(call(DR().Scale)) or 1 end,
			format = function(v) return math.floor(v * 100 + 0.5) .. "%" end,
			onChange = function(v)
				local d = DR()
				if type(d.SetScale) == "function" then call(d.SetScale, v) else btn().scale, btn().sizeSet = v, true end
				btnChanged()
			end },
		{ key = "drive.fit", label = W.L["Fit"], width = 52,
			tip = W.L["Sizes the big button for your game window by itself (good for small screens)."],
			onClick = function()
				local d = DR()
				if type(d.SetScale) == "function" then call(d.SetScale, nil) else btn().sizeSet = false end
				btnChanged()
				UI.UpdateSettings()
			end })
	-- (2.9.0) the driving window (the console under the floating button) has its own size on top of the button's:
	-- Small, Medium (the button's own) or Large (UI.SetDriveSize, as the size card asks it); Reset: Medium
	local msTip = W.L["Makes the driving window (the console under the big button) smaller or bigger. Medium is the big button's own size."]
	local medTip = W.L["The big button's own size."]
	local mr
	mr, dy = row(drive, dy, W.L["Driving window size"], W.L["The console under the big button."], msTip, 84)
	local mResetW = RowsMod.pillW(W.L["Reset"], 64, 26)
	local mseg = RowsMod.segmented(mr, {
		{ value = "small", label = W.L["Small"], tip = msTip },
		{ value = "medium", label = W.L["Medium"], tip = medTip },
		{ value = "large", label = W.L["Large"], tip = msTip },
	}, UI.DriveSizeChoice and UI.DriveSizeChoice() or "medium", function(v)
		if UI.SetDriveSize then UI.SetDriveSize(v) end
	end, INNER - 12 - mResetW - 8 - 24, 30, { byLabel = true, pad = 6 })
	mseg:SetPoint("BOTTOMLEFT", mr, "BOTTOMLEFT", 6, 12)
	-- (the pill stands just right of the sizes, wherever their words end: a long word in some languages widens them)
	st.controls["drive.miniSize"] = mseg
	local mReset = T.Pill(mr, W.L["Reset"], "dark", mResetW, 26)
	mReset:SetPoint("LEFT", mseg, "RIGHT", 8, 0)
	mReset.fill:SetColor("raised")
	mReset:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(mReset, "OnClick", function()
		local was = UI.DriveSizeChoice and UI.DriveSizeChoice() or "medium"
		local saved = db().miniScale
		if UI.SetDriveSize then UI.SetDriveSize("medium") end
		mseg:SetValue("medium")
		resetDone(saved ~= nil and 1 or 0, function()
			db().miniScale = saved
			W.Fire("SETTINGS", "miniScale")
			mseg:SetValue(was)
		end, W.L["The driving window is back to Medium"]) -- (the Undo toast's line)
	end)
	T.Tip(mReset, W.L["Reset"], W.L["Puts the driving window back to Medium: the big button's own size."])
	st.controls["drive.miniSizeReset"] = mReset

	local lockRow
	dy, lockRow = toggleRow(drive, dy, "drive.locked", W.L["Lock the big button"], W.L["No moving it by accident."],
		W.L["Locked: shift-drag doesn't move the floating big button."],
		function() return btn().locked == true end, function(on) btn().locked = on btnChanged() end)
	local _, grew = attachSwitchButton(lockRow, "drive.resetPos", W.L["Reset place"], 90, W.L["Reset place"],
		W.L["Puts the floating big button back where it starts."], function()
			if inCombat() then UI.Toast(W.L["After the fight"], "warn") return end
			local d = DR() -- (decisions N) the place is kept only in the Undo (this character's: Drive.Button)
			local was = type(d.PlacedPosition) == "function" and d.PlacedPosition() or nil
			call(d.ResetPosition)
			resetDone(was ~= nil and 1 or 0, function()
				if type(d.SetPlacedPosition) == "function" then call(d.SetPlacedPosition, was) end
				btnChanged()
			end, W.L["The big button is back in place"])
		end)
	dy = dy + grew -- (k4) the row grew when longer words wrapped beside the pill (else 0)
	dy = Mod.markYouDecide(lockRow, dy) -- (2.8.0) the setup's window page names this row
	local orow
	local showTip = W.L["Shows the floating big button (with the mini list under it) while the Wuber window is closed."]
	local keepTip = W.L["Keeps the big button on screen while you're closed and whether or not anyone is in your list."]
	local b0 = btn()
	local os0 = b0.shown == false and "wuber" or (b0.keepClosed == true and "always" or "waiting")
	orow, dy = row(drive, dy, W.L["Big button on screen"], "", showTip .. " " .. keepTip, 84)
	local oseg = RowsMod.segmented(orow, {
		{ value = "always", label = W.L["Always"], tip = showTip .. " " .. keepTip },
		{ value = "waiting", label = W.L["When riders wait"], tip = showTip },
		{ value = "wuber", label = W.L["Only in Wuber"], tip = W.L["Hidden when Wuber is closed."] },
	}, os0, function(v)
		local b = btn()
		if v == "always" then
			b.shown = true
			b.keepClosed = true
		elseif v == "waiting" then
			b.shown = true
			b.keepClosed = false
		else
			b.shown = false
		end
		btnChanged()
	end, INNER - 16, 30, { byLabel = true, pad = 3, stackIfTight = true })
	local oh = segHeight(oseg)
	if oh > 30 then dy = dy + grow(orow, oh - 30) end
	oseg:SetPoint("BOTTOMLEFT", orow, "BOTTOMLEFT", 8, 12)
	st.controls["drive.onScreen"] = oseg

	dy = section(drive, dy + 4, W.L["Driving: more"])
	local bellY = dy
	local bellField, bellRow
	local BELL_TIP = W.L["A character you have logged in on another account: it flashes, beeps and shows a banner when one of your windows needs a click. Empty: off."]
	dy, bellField, bellRow = fieldRow(drive, dy, "drive.bell", W.L["Alert character"], W.L["A character on another account."],
		BELL_TIP,
		function()
			local db = W.db and W.db.drive
			return type(db) == "table" and type(db.bell) == "table" and S(db.bell.name) or ""
		end, function(t)
			local d = DR()
			if type(d.BellSet) == "function" then
				local ok, why = call(d.BellSet, t)
				if ok == false and why then UI.Toast(tostring(why), "warn") end
			end
			UI.UpdateSettings()
		end, { placeholder = W.L["Name-Realm (empty: off)"], max = 40 })
	st.bellY = bellY
	T.Tip(bellField.edit, W.L["Alert character"], function()
		if soundInBgOff() then
			return BELL_TIP .. "\n" .. W.L["Sound in Background is off in the game's sound settings, so the bell is silent while another window is in front"]
		end
		return BELL_TIP
	end)
	dy = dy + grow(bellRow, 36)
	bellField:ClearAllPoints()
	bellField:SetPoint("BOTTOMLEFT", bellRow, "BOTTOMLEFT", 8, 48)
	local bellTest = T.Pill(bellRow, W.L["Test"], "dark", RowsMod.pillW(W.L["Test"], 64, 28), 28)
	bellTest:SetPoint("BOTTOMLEFT", bellRow, "BOTTOMLEFT", 16, 12)
	bellTest.fill:SetColor("raised")
	bellTest:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(bellTest, "OnClick", function()
		local ok, why = call(DR().BellTest)
		if ok and why == "here" then return end -- this is the alert character: the banner is the answer
		UI.Toast(ok and W.L["Test sent"] or (S(why) or W.L["No alert character set"]), ok and "info" or "warn")
	end)
	T.Tip(bellTest, W.L["Test"], W.L["Sends one test alert to your alert character: it should flash, beep and show a banner."])
	st.controls["drive.bellTest"] = bellTest
	local bellForget = T.Pill(bellRow, W.L["Forget"], "dark", RowsMod.pillW(W.L["Forget"], 74, 28), 28)
	bellForget:SetPoint("LEFT", bellTest, "RIGHT", 8, 0)
	bellForget.fill:SetColor("raised")
	bellForget:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(bellForget, "OnClick", function()
		call(DR().BellForget)
		UI.Toast(W.L["Forgotten"], "info")
	end)
	T.Tip(bellForget, W.L["Forget"], W.L["On your alert character: forget which drivers it listens to (it learns again from the next hello)."])
	st.controls["drive.bellForget"] = bellForget
	dy = toggleRow(drive, dy, "drive.alertWindow", W.L["This is my alert window"], "",
		W.L["On: this window takes the first crew hello only from your own driver, so nobody else can make your alert ring. Turn it on in the window you keep for alerts."],
		function()
			local d = DR()
			if type(d.AlertWindow) == "function" then return call(d.AlertWindow) == true end
			local c = W.Char and W.Char()
			return type(c) == "table" and c.alertWindow == true
		end, function(on)
			local d = DR()
			if type(d.SetAlertWindow) == "function" then
				call(d.SetAlertWindow, on and true or false)
			else
				local c = W.Char and W.Char()
				if type(c) == "table" then c.alertWindow = on and true or false end
				W.Fire("SETTINGS", "alertWindow")
			end
		end)
	return dy
end

local function buildDriving3(drive, dy)
	-- (round 13, I26) riders and notes
	dy = section(drive, dy + 4, W.L["Driving: riders and notes"])
	-- round 9 (the author): the ride passphrase is off unless the driver turns it on
	dy = toggleRow(drive, dy, "drive.showPass", W.L["Show ride passphrase"], W.L["Two words you and the rider both see."],
		W.L["On: you and a Wuber rider see the same two words, so you know it's the right person. Your crew follows the captain."],
		-- a crew window shows (and follows) its captain's setting; a click there changes nothing
		function() return passOn() end, function(on, t)
			if crewWindow() then
				-- back to the captain's value, retargeting the knob's slide the click started
				if t then t:SetOn(passOn(), true) end
				return
			end
			setOpt("showPass", on)
		end)
	local cmd = T.Text(drive, "caption", "muted", "LEFT", "regular")
	cmd:SetPoint("TOPLEFT", drive, "TOPLEFT", PAD + 4, -(dy + 10))
	cmd.topY = dy + 10
	st.driveCmd = cmd
	cmd:SetWidth(INNER - 8)
	cmd:SetText(W.L["Typed commands: /wuber drive help"])
	return dy + 32
end

-- (2.8.0) "You Drive, You Decide" asked again (UI.Driver.Decide), at the top of Driving: returns the y under its row.
-- The rows the setup asks about carry its mark (Mod.markYouDecide).
function Mod.youDecideRow(drive, dy)
	-- (the button under the words, as wide as its words: beside them a long translation squeezed the name into a narrow column)
	local setupRow
	local tip = W.L["Asks again, one question at a time, what Wuber does for you while you drive. Your answers are these settings. Nothing is sent while it is open."] -- (its row's tooltip and the button's)
	setupRow, dy = row(drive, dy, W.L["You Drive, You Decide"], W.L["What Wuber does for you while you drive, one question at a time."], tip, 84)
	local again = T.Pill(setupRow.below, W.L["Run the setup again"], "dark", RowsMod.pillW(W.L["Run the setup again"], 170, 30), 30)
	again:SetPoint("TOPLEFT", setupRow.below, "TOPLEFT", 0, 0)
	again.fill:SetColor("raised")
	again:SetScript("OnClick", function()
		local d = W.Driver
		if type(d) == "table" and type(d.ShowSetup) == "function" then call(d.ShowSetup, "again") end
	end)
	T.Tip(again, W.L["Run the setup again"], tip)
	st.controls["drive.youDecide"] = again
	return dy
end

-- (2.9.2) "Reset my earnings" row with inline two-step confirm ([Reset] / [Cancel]) in Settings > Driving.
-- Zeroes ONLY money totals via DR.ResetEarnings(); keeps settings, badges, titles and trip count; sends nothing.
function Mod.resetEarningsRow(drive, dy)
	local resetTip = W.L["Sets your Wuber earnings totals back to 0. Your settings, badges, titles and trip count stay."]
	local r, b
	local confirm
	local function syncDriveH()
		local need = 0
		for _, g in ipairs(st.groups or {}) do
			if g.topY and g:GetParent() == drive then need = math.max(need, g.topY + (N(g:GetHeight()) or 0)) end
		end
		if need > 0 then
			drive.baseH = need + 6
			if drive == st.drive then st.driveH = drive.baseH end
		end
	end
	local function layoutConfirm()
		local room = INNER - 28
		local textH = confirm.text:SetPara(W.L["Set your Wuber earnings back to 0? Your settings, badges, titles and trip count stay."])
		local yesW = RowsMod.pillW(W.L["Reset"], 76, 28)
		local cancelW = RowsMod.pillW(W.L["Cancel"], 76, 28)
		confirm.yes:SetWidth(yesW)
		confirm.cancel:SetWidth(cancelW)
		confirm.yes:ClearAllPoints()
		confirm.cancel:ClearAllPoints()
		confirm.yes:SetPoint("TOPLEFT", confirm, "TOPLEFT", 0, -(textH + 10))
		local h
		if yesW + 8 + cancelW <= room then
			confirm.cancel:SetPoint("LEFT", confirm.yes, "RIGHT", 8, 0)
			h = textH + 10 + 28 + 4
		else
			confirm.cancel:SetPoint("TOPLEFT", confirm.yes, "BOTTOMLEFT", 0, -6)
			h = textH + 10 + 28 + 6 + 28 + 4
		end
		confirm:SetHeight(h)
	end
	local function closeConfirm(noLayout)
		if not confirm:IsShown() then return end
		confirm:Hide()
		r.below = nil
		b:Show()
		if r.group then r.group:Layout() end
		syncDriveH()
		if not noLayout and type(UI.LayoutSettings) == "function" then UI.LayoutSettings() end
	end
	local function scrollRowIn()
		if not (st.clip and st.clip.GetHeight and st.scrollMax) then return end
		local okt, ct = pcall(st.content.GetTop, st.content)
		local okb, rb = pcall(r.GetBottom, r)
		local room = N(st.clip:GetHeight()) or 0
		ct, rb = okt and N(ct), okb and N(rb)
		if not (ct and rb and room > 0) then return end
		local bottom = ct - rb + 8
		if bottom > (st.scroll or 0) + room then
			st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax, bottom - room))
			st.scroll = st.scrollTarget
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		end
	end
	local function openConfirm()
		if confirm:IsShown() then return end
		layoutConfirm()
		b:Hide()
		r.below = confirm
		confirm:Show()
		if r.group then r.group:Layout() end
		syncDriveH()
		if type(UI.LayoutSettings) == "function" then UI.LayoutSettings() end
		scrollRowIn()
	end
	dy, b, r = buttonRow(drive, dy, "drive.resetEarnings", W.L["Reset my earnings"],
		"", resetTip, W.L["Reset"], openConfirm, RowsMod.pillW(W.L["Reset"], 64, 28))
	confirm = CreateFrame("Frame", nil, r)
	confirm:SetSize(INNER - 28, 60)
	confirm:Hide()
	confirm.text = T.Para(confirm, "sub", "white", INNER - 28, "regular")
	confirm.text:SetPoint("TOPLEFT", confirm, "TOPLEFT", 0, 0)
	confirm.yes = T.Pill(confirm, W.L["Reset"], "danger", RowsMod.pillW(W.L["Reset"], 76, 28), 28)
	confirm.cancel = T.Pill(confirm, W.L["Cancel"], "dark", RowsMod.pillW(W.L["Cancel"], 76, 28), 28)
	confirm.cancel.fill:SetColor("raised")
	confirm.cancel:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	T.Tip(confirm.yes, W.L["Reset"], resetTip)
	T.Tip(confirm.cancel, W.L["Cancel"], W.L["Closes without changing anything."])
	safeScript(confirm.yes, "OnClick", function()
		local d = DR()
		if type(d.ResetEarnings) == "function" then call(d.ResetEarnings) end
		closeConfirm()
		if type(UI.Toast) == "function" then UI.Toast(W.L["Earnings reset to 0."], "info") end
		if type(UI.UpdateSettings) == "function" then UI.UpdateSettings() end
	end)
	safeScript(confirm.cancel, "OnClick", function() closeConfirm() end)
	layoutConfirm()
	local panel = st.making or st.panel
	if panel and type(panel.HookScript) == "function" then
		panel:HookScript("OnHide", function() closeConfirm(true) end)
	end
	if drive and type(drive.HookScript) == "function" then
		drive:HookScript("OnHide", function() closeConfirm(true) end)
	end
	st.resetEarningsRow = r
	st.resetEarningsConfirm = confirm
	st.resetEarningsText = confirm.text
	st.resetEarningsYes = confirm.yes
	st.resetEarningsCancel = confirm.cancel
	st.resetEarningsOpen = openConfirm
	st.resetEarningsClose = function() closeConfirm() end
	return dy
end

-- (2.8.0) the gold "You Drive, You Decide" mark over a row the setup asks about (Theme Row:SetMark); ctl is its switch or the
-- row. Called right after the row is made (it is the last of its card): returns the y under it, grown by the mark.
function Mod.markYouDecide(ctl, y)
	local r = ctl and (ctl.row or ctl)
	if not (r and r.group and type(r.SetMark) == "function") then return y end
	local before = N(r.layH) or 0
	r:SetMark(W.L["You Drive, You Decide"])
	r.group:Layout()
	local extra = (N(r.layH) or before) - before
	r.group.nextY = r.group.nextY + extra
	st.youDecideRows = st.youDecideRows or {}
	st.youDecideRows[#st.youDecideRows + 1] = r
	return y + extra
end

-- (2.8.2) the saved keys of the two whisper choices (sync8; one table, not one per sync)
local WHISPER_KEYS = { "busyWhisper", "mailWhisper" }

-- the Driving rows show their saved values
function Mod.syncDriving()
	local c = st.controls or {}
	for _, key in ipairs({ "drive.showPass",
		"drive.watchPublic", "drive.awayGuard", "drive.autoAccept", "drive.autoTrade", "drive.remindPay",
		"drive.needShards", "drive.raidsum", "drive.raidclick", "drive.summonCallout", "drive.summonMarker", "drive.watchBounty", "drive.shareNotes" }) do
		local t = c[key]
		if t and t.get then
			local on = t.get() and true or false
			if t.on ~= on then t:SetOn(on) end
		end
	end
	-- (round 9) a crew window's "Show ride passphrase" is greyed and says it follows the captain
	local member = crewWindow()
	for key, plain in pairs({ ["drive.showPass"] = W.L["Two words you and the rider both see."], ["drive.kickAfter"] = W.L["Shared with your crew."] }) do
		local sp = c[key]
		if sp then
			sp:SetAlpha(member and 0.4 or 1)
			if sp.row and sp.row.desc then
				sp.row.desc:SetText(member and W.L["Follows your captain's setting."] or plain)
			end
		end
	end
	local kseg = c["drive.kickAfter"]
	if kseg and kseg.SetValue then
		local ko = dopts()
		local kv = ko.kickAfter == false and "off" or (ko.kickNow == true and "now" or "full")
		if kseg.value ~= kv then kseg:SetValue(kv) end
	end
	-- (2.8.2) the two whisper choices (Everyone / Wuber users only / Nobody)
	for _, key in ipairs(WHISPER_KEYS) do
		local ws = c["drive." .. key]
		if ws and ws.SetValue and DR().WhisperChoice then
			local v = DR().WhisperChoice(key)
			if ws.value ~= v then ws:SetValue(v) end
		end
	end
end

W.Listen("SETTINGS", function(key)
	if type(key) == "string" and key:sub(1, 6) == "drive." and st.panel then
		local t = st.controls and st.controls[key]
		if t and t.SetOn and t.get then
			local on = t.get() and true or false
			if t.on ~= on then t:SetOn(on) end
		end
	end
end)

-- a fight starting ends a key capture (the keyboard is not ours to hold in combat)
W.On("PLAYER_REGEN_DISABLED", function() if st.cancelCapture then st.cancelCapture() end end)

-- (round 13, I2) a badge in the picker turns only when chosen or under the mouse; else face-on, still
function Mod.badgeMotion(b)
	local p = b and b.preview
	if p and type(p.SetStill) == "function" then pcall(p.SetStill, p, not (b.chosen or b.hover)) end
end

local badgeMotion = Mod.badgeMotion

-- the two pages of Driving (UI.Settings.Panel calls it with its makePage(page, advanced))
function Mod.buildDrivingPage(makePage)
	-- Driving (Warlocks only): always shown (no heading)
	local drive = makePage("driving", false)
	st.drive = drive
	st.secY.driving = { drive, 0 }
	local dy = Mod.youDecideRow(drive, 6) -- (2.8.0) "You Drive, You Decide" asked again, at the top of Driving
	dy = optToggle(drive, dy, "autoInvite", W.L["Invite riders who whisper me"], W.L["Whispers and Wuber app requests."],
		W.L["Invites whisperers and app requests, 1.5 s apart. A place you don't summon to waits in your list. Off: click a name to invite."])
	st.notes = st.notes or {}
	dy, st.notes.autoInvite = RowsMod.noteUnder(st.controls["drive.autoInvite"], dy, RowsMod.NOTES.inviteNote, true) -- (quick wins; 2.8.0 its mark)
	dy = toggleRow(drive, dy, "advertOnline", W.L["Post an advert when I go online"], W.L["One line in public chat, by the same click."],
		W.L["Opening also posts one advert line in public chat. At most once every 15 minutes. Never in combat, never without your click. Change the words in Messages."],
		function() return db().advertOnline ~= false end, function(on) set("advertOnline", on) end)
	local br
	br, dy = row(drive, dy, W.L["Your badge"], W.L["On your card, pin and over your head."],
		W.L["A badge riders see next to your name. Pick one, or none. A founder has the crown in place of none: it shows on the card when no other badge is picked, and it can't be given to anyone else."], 94)
	st.badges = {}
	local badges = type(W.BADGES) == "table" and W.BADGES or {}
	local choices = { { id = "", name = W.L["None"] } }
	for _, b in ipairs(badges) do
		if type(b) == "table" and S(b.id) then choices[#choices + 1] = b end
	end
	-- (r54 B) a founder's crown is the automatic choice, picked by default: it replaces None (the crown shows
	-- unless a badge is picked, so None would be a lie). Picking it clears the saved badge ("").
	-- It comes from W.IsCreator on the player's own character; nobody else gets the tile.
	local mine = W.myKey or (W.UnitName and W.Key and W.Key(W.UnitName("player")))
	if type(W.IsCreator) == "function" and mine and W.IsCreator(mine) == true then
		choices[1] = { id = "", founder = true, name = W.L["Founder (automatic)"] }
		st.founderPick = true
	else
		st.founderPick = nil
	end
	st.badgeRow = br
	-- every badge whole: the last one's ring ends inside the row (wraps to a second row if needed)
	local size = 36
	local room = INNER - 28 - 4 -- the ring is 4 wider than the badge
	local perRow = math.max(1, math.min(#choices, math.floor((room - size) / (size + 6)) + 1))
	local gap = perRow > 1 and math.min(44, (room - size) / (perRow - 1)) or 0
	local rows = math.ceil(#choices / perRow)
	if rows > 1 then dy = dy + RowsMod.grow(br, (rows - 1) * (size + 8)) end
	-- (decisions H) the chosen badge's name, in words, under the badges (UI.UpdateSettings writes it)
	local nameH = 16
	dy = dy + RowsMod.grow(br, nameH)
	st.badgeName = T.Text(br, "caption", "muted", "LEFT", "regular")
	st.badgeName:SetPoint("BOTTOMLEFT", br, "BOTTOMLEFT", 16, 10)
	st.badgeName:SetWidth(INNER - 32)
	for i, b in ipairs(choices) do
		local bbtn = CreateFrame("Button", nil, br)
		bbtn:SetSize(size, size)
		local col, line = (i - 1) % perRow, math.floor((i - 1) / perRow)
		bbtn:SetPoint("BOTTOMLEFT", br, "BOTTOMLEFT", 16 + col * gap, 12 + nameH + (rows - 1 - line) * (size + 8))
		bbtn.bg = T.Circle(bbtn, size, "panel", "BACKGROUND")
		bbtn.bg:SetPoint("CENTER", bbtn, "CENTER")
		bbtn.ring = T.Tex(bbtn, "ring", "BORDER")
		bbtn.ring:SetSize(size + 4, size + 4)
		bbtn.ring:SetPoint("CENTER", bbtn, "CENTER")
		bbtn.ring:SetVertexColor(T.RGB("glow"))
		bbtn.ring:Hide()
		-- the ring of a badge not chosen: its own texture, shown or hidden
		bbtn.ringOff = T.Tex(bbtn, "ring", "BORDER")
		bbtn.ringOff:SetSize(size + 4, size + 4)
		bbtn.ringOff:SetPoint("CENTER", bbtn, "CENTER")
		-- one colour call: the game drops a second change of a texture's alpha made while the window's opening fade plays
		if b.founder then bbtn.ringOff:SetVertexColor(T.RGB("gold", 0.35)) else bbtn.ringOff:SetVertexColor(T.RGB("line", 0.6)) end
		if b.founder then
			-- the founder tile is always on, in its own dim gold (never the chosen ring)
			bbtn.founder = true
			bbtn.preview = T.Crown(bbtn, size - 6, "settings")
			bbtn.preview:SetPoint("CENTER", bbtn, "CENTER")
		elseif b.id == "" then
			bbtn.icon = T.Icon(bbtn, "close", 16, "muted", "ARTWORK")
			bbtn.icon:SetPoint("CENTER", bbtn, "CENTER")
		else
			bbtn.preview = T.DriverBadge(bbtn, b.id, size - 6)
			if bbtn.preview then
				bbtn.preview:SetPoint("CENTER", bbtn, "CENTER")
				-- (round 13, I2) face-on and still, so each can be told apart (spinning, they were caught
				-- edge-on as thin sticks); the chosen one turns, and one under the mouse (UI.UpdateSettings)
				if type(bbtn.preview.SetStill) == "function" then pcall(bbtn.preview.SetStill, bbtn.preview, true) end
			end
		end
		bbtn.id = b.founder and "\0founder" or b.id
		bbtn.badgeName = S(b.name) or b.id
		bbtn:RegisterForClicks("LeftButtonUp")
		safeScript(bbtn, "OnEnter", function(self) self.hover = true badgeMotion(self) end)
		safeScript(bbtn, "OnLeave", function(self) self.hover = nil badgeMotion(self) end)
		T.Press(bbtn)
		safeScript(bbtn, "OnClick", function(self)
			local ch = type(W.Char) == "function" and call(W.Char)
			if type(ch) ~= "table" then return end
			ch.badge = self.founder and "" or self.id -- the crown tile: no pick, the crown shows by itself
			W.Fire("SETTINGS", "badge")
			if type(W.SendBeacon) == "function" then call(W.SendBeacon) end
			A.Pop(self, 0.3)
			UI.UpdateSettings()
		end)
		if b.founder then
			T.Tip(bbtn, W.L["Founder (automatic)"], W.L["Your founder's crown. It always shows on your pin and over your head. Pick it to show it on your card too, in place of another badge. It can't be given to anyone else."])
		else
			T.Tip(bbtn, S(b.name) or b.id, b.id == "" and W.L["No badge."] or W.Lf("Show the %s badge to riders.", S(b.name) or b.id))
		end
		st.badges[#st.badges + 1] = bbtn
	end
	dy = keyRow(drive, dy)
	-- (2.8.2) Guild rides on the house: off by default; Drive.Net checks the guild roster as each ride is taken
	dy = optToggle(drive, dy, "guildHouse", W.L["Guild rides on the house"], W.L["Riders from your own guild pay nothing. Everyone else pays your normal price."])
	dy = Mod.resetEarningsRow(drive, dy)
	dy = RowsMod.featureRows(drive, dy, "driving")
	st.driveH = dy + 6
	drive.baseH = st.driveH
	pcall(drive.SetHeight, drive, st.driveH)
	-- Driving: Advanced
	local driveAdv = makePage("driving", true)
	st.driveAdv = driveAdv
	dy = 6
	dy = buildDriving(driveAdv, dy)
	dy = buildDriving2(driveAdv, dy)
	dy = buildDriving3(driveAdv, dy)
	driveAdv.baseH = dy + 6
	pcall(driveAdv.SetHeight, driveAdv, driveAdv.baseH)
end

Mod.dopts, Mod.btn, Mod.optToggle, Mod.keyRow = dopts, btn, optToggle, keyRow
Mod.buildDriving, Mod.buildDriving2, Mod.buildDriving3 = buildDriving, buildDriving2, buildDriving3
RowsMod.markYouDecide = Mod.markYouDecide -- (noteUnder calls it)
-- the old names (these stood in UI.Settings.Rows, which loads before this file)
RowsMod.dopts, RowsMod.btn, RowsMod.optToggle, RowsMod.keyRow = dopts, btn, optToggle, keyRow
RowsMod.buildDriving, RowsMod.buildDriving2, RowsMod.buildDriving3 = buildDriving, buildDriving2, buildDriving3
RowsMod.youDecideRow, RowsMod.resetEarningsRow = Mod.youDecideRow, Mod.resetEarningsRow

-- the old names (these stood here; UI.Settings.Rows and UI.Settings.ThemePicker load before this file)
Mod.timeFormat = RowsMod.timeFormat
Mod.realmTypeRow, Mod.syncRealmType = LookMod.realmTypeRow, LookMod.syncRealmType
Mod.winHeightRow, Mod.syncWinHeight = LookMod.winHeightRow, LookMod.syncWinHeight
Mod.sizeRow, Mod.syncSizes, Mod.scaleNow = LookMod.sizeRow, LookMod.syncSizes, LookMod.scaleNow
Mod.fxRow = LookMod.fxRow
function Mod.SetRealmTypePickerOpen(want) if LookMod.SetRealmTypePickerOpen then return LookMod.SetRealmTypePickerOpen(want) end end -- (the row sets it when it is built)
