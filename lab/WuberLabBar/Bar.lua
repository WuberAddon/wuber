-- Wuber Lab Bar (developer only, never ship): one row of buttons so a testing session needs no typing.
-- It only runs Wuber Lab's own slash commands (/lab auto, /lab trail, /lab huh, /lab snap), /reload, and the flight
-- recorder's /rec on and /rec off (Start test, End test, and a few seconds after every login: job 200).
-- Drag the bar by its left edge; its place is saved per character. /labbar toggles it.

local function lab(cmd)
	local f = SlashCmdList and SlashCmdList.WUBERLAB
	if f then f(cmd) else print("|cffcd7df5Wuber Lab Bar|r: Wuber Lab isn't loaded") end
end

local function trailOn()
	local d = rawget(_G, "WuberLabDB")
	return type(d) == "table" and type(d.trail) == "table" and d.trail.on == true
end

local function say(msg) print("|cffcd7df5Wuber Lab Bar|r: " .. msg) end

-- (job 200) The flight recorder, WuberRec (developer only): Potato start switches it on, Potato end switches it off, and
-- every login switches it on by itself (unless WuberLabDB.recAuto == false), so nothing has to be typed. The Lab only
-- PRESSES its on and off, from code, through the recorder's own slash handler (SlashCmdList.WUBERREC, "/rec"); the
-- recorder stays read-only and keeps its own 60-minute limit. /rec mark stays typed and optional. Every call is
-- pcall'd; a missing recorder is one line in the Lab report ("recorder not available"), never an error in chat.
local REC_QUIET = 600 -- seconds after Potato end during which the login switch leaves the recorder off (the Reload that follows)
local function labNote(text)
	local L = rawget(_G, "WuberLab")
	if type(L) == "table" and type(L.Log) == "function" then pcall(L.Log, "tool", text) end
end
local function recHandler()
	local f = SlashCmdList and SlashCmdList.WUBERREC
	return type(f) == "function" and f or nil
end
local function recIsOn()
	local d = rawget(_G, "WuberRecDB")
	return type(d) == "table" and d.on == true
end
local function epochNow()
	return type(time) == "function" and time() or nil
end
-- presses "/rec <word>"; true when the recorder took it
local function recPress(word, why)
	local f = recHandler()
	if not f then labNote("recorder not available (/rec " .. word .. ", " .. why .. ")"); return false end
	local okCall, err = pcall(f, word)
	if not okCall then labNote("recorder not available: /rec " .. word .. " failed (" .. why .. "): " .. tostring(err)); return false end
	-- the recorder says "not started" itself when it cannot start: believe its own switch when we can read it
	local d = rawget(_G, "WuberRecDB")
	if word == "on" and type(d) == "table" and d.on ~= true then
		labNote("recorder did not start (" .. why .. "): see /rec status")
		return false
	end
	return true
end
-- Potato start: a fresh 60 minutes (a recorder already on is stopped and started again)
local function recStart()
	if recIsOn() then recPress("off", "potato start, restarting the 60 minutes") end
	if recPress("on", "potato start") then
		say("Recorder on.")
		labNote("recorder on (potato start)")
	end
end
-- Potato end: before anything that reloads or logs out
local function recStop()
	WuberLabBarDB = WuberLabBarDB or {}
	WuberLabBarDB.recEndedAt = epochNow()
	if recPress("off", "potato end") then
		say("Recorder off.")
		labNote("recorder off (potato end)")
	end
end
-- every login: on by itself, in every window (windows cannot hear each other, so each one switches its own)
local function recAuto(late)
	local lab = rawget(_G, "WuberLabDB")
	if type(lab) == "table" and lab.recAuto == false then return end
	if not recHandler() then
		if not late then
			C_Timer.After(15, function() recAuto(true) end) -- the recorder may load later: one more try
		else
			labNote("recorder not available (auto start at login)")
		end
		return
	end
	if recIsOn() then labNote("recorder already on at login (carried over a Reload): left as it is"); return end
	local ended, now = WuberLabBarDB and WuberLabBarDB.recEndedAt, epochNow()
	if ended and now and now - ended >= 0 and now - ended < REC_QUIET then
		labNote("recorder left off at login: Potato end switched it off a moment ago")
		return
	end
	if recPress("on", "auto start at login") then
		say("Recorder on (auto).")
		labNote("recorder on (auto, at login)")
	end
end

-- a short sound so you know a sync mark landed without looking
local function ding()
	local kit = rawget(_G, "SOUNDKIT")
	pcall(PlaySound, (type(kit) == "table" and kit.READY_CHECK) or 8960)
end

-- (job 2609b) The bar, cleaned up (the maintainer, 23 Nov 2026: "make the lab a lot cleaner, lots of buttons atm ... a bit bigger so i can read it easier").
-- Seven things on the bar instead of fifteen, about 1.3 times bigger, in Wuber's colours:
--   Start test   taint log on, trail on, Game facts on, the "potato start" mark and screenshot, the recorder on, then a Reload (2 s later)
--   End test     the "potato end" mark, trail off, recorder off, then a Reload (2 s later) so the logs save
--   Auto check   one click          Steps   one click (shows or hides the note)
--   Huh + words  left click: mark and screenshot (the words box is added to the mark); right click: just a screenshot (was Snap);
--                Shift + left click: the sync mark for the voice recording (was Potato sync)
--   More         a small menu: Game facts, Slide check, Portal turn, Send matrix, Trail, Taint log, Chat log, Reload
-- Every old function is still reachable, and every log it wrote is still written (labreport.js reads the same marks).

local PAL = {
	bg = { 0.043, 0.043, 0.086 }, accent = { 0.533, 0.247, 0.855 }, lilac = { 0.804, 0.49, 0.961 },
	primary = { 0.36, 0.17, 0.62 }, second = { 0.13, 0.10, 0.25 }, hover = { 0.28, 0.16, 0.50 },
}
local BTN_H, FS, GAP = 29, 15, 6 -- about 1.3 times the old 22 / 12 / 4
local FONT, FONT_FLAGS
do
	local o = rawget(_G, "GameFontNormal")
	if type(o) == "table" and type(o.GetFont) == "function" then
		local okF, f, _, fl = pcall(o.GetFont, o)
		if okF and type(f) == "string" then FONT, FONT_FLAGS = f, fl or "" end
	end
end
-- a font string a little bigger than the game's own (when the game's font file can be read)
local function bigger(fs, size)
	if FONT and fs and fs.SetFont then pcall(fs.SetFont, fs, FONT, size, FONT_FLAGS) end
end

local bar = CreateFrame("Frame", "WuberLabBarFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
bar:SetSize(10, 44)
bar:SetFrameStrata("HIGH")
bar:SetClampedToScreen(true)
bar:SetMovable(true)
if bar.SetBackdrop then
	bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	bar:SetBackdropColor(PAL.bg[1], PAL.bg[2], PAL.bg[3], 0.94)
	bar:SetBackdropBorderColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 0.9)
end

local grip = CreateFrame("Frame", nil, bar)
grip:SetPoint("TOPLEFT"); grip:SetPoint("BOTTOMLEFT"); grip:SetWidth(16)
grip:EnableMouse(true)
grip:RegisterForDrag("LeftButton")
local gt = grip:CreateTexture(nil, "ARTWORK"); gt:SetAllPoints(); gt:SetColorTexture(PAL.accent[1], PAL.accent[2], PAL.accent[3], 0.6)
grip:SetScript("OnDragStart", function() bar:StartMoving() end)
grip:SetScript("OnDragStop", function()
	bar:StopMovingOrSizing()
	local p, _, rp, x, y = bar:GetPoint()
	WuberLabBarDB = WuberLabBarDB or {}
	WuberLabBarDB.pos = { p, rp, x, y }
end)
grip:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Drag to move the bar. /labbar hides or shows it.", 1, 1, 1, 1, true); GameTooltip:Show()
end)
grip:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- one flat button in Wuber's colours: a fill, a lighter fill under the mouse, white words. A real Button (so tests and
-- the game both find OnClick and SetText on it).
local function skin(b, label, primary)
	local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
	local f = primary and PAL.primary or PAL.second
	bg:SetColorTexture(f[1], f[2], f[3], 1)
	local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints()
	hl:SetColorTexture(PAL.hover[1] + 0.2, PAL.hover[2] + 0.2, PAL.hover[3] + 0.2, 0.35)
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("CENTER"); bigger(fs, FS); fs:SetTextColor(1, 1, 1)
	if b.SetFontString then b:SetFontString(fs) end
	b:SetText(label)
end
local function tipOn(b, tip, anchor)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP"); GameTooltip:SetText(tip, 1, 1, 1, 1, true); GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local x = 22
local menu -- the More menu (made below)
local function button(label, w, tip, onClick, primary)
	local b = CreateFrame("Button", nil, bar)
	b:SetSize(w, BTN_H); b:SetPoint("LEFT", bar, "LEFT", x, 0)
	skin(b, label, primary)
	-- the tooltip is hidden on a click, so it is never in the screenshot a button takes
	b:SetScript("OnClick", function(...) GameTooltip:Hide(); onClick(...) end)
	tipOn(b, tip)
	x = x + w + GAP
	return b
end

local box -- the Huh words box
local taintLine -- the Steps note's first line: where the taint log is (set where the note is built)
local trailBtn
local taintBtn
local taintOn -- defined below; refresh() uses it
local chatBtn
local chatLogOn -- defined below; refresh() uses it
local langBtn, langShownBtn -- (job 4536) the language test items
local langTestOn, langShown -- defined below; refresh() uses them
local toggleNote -- the Steps button's action (set where the note is built)

local function versionMatches(have, want)
	if have == want then return true end
	if have:sub(1, #want) ~= want then return false end
	local nextChar = have:sub(#want + 1, #want + 1)
	if want:match("^%d+%.%d+%.%d+$") then return nextChar == "-" end
	return nextChar == "." or nextChar == "-"
end

local function refresh()
	if trailBtn then trailBtn:SetText(trailOn() and "Trail: ON" or "Trail: off") end
	if taintBtn then taintBtn:SetText(taintOn() and "Taint log: ON" or "Taint log: off") end
	if chatBtn then chatBtn:SetText(chatLogOn() and "Chat log: ON" or "Chat log: off") end
	if langBtn then langBtn:SetText(langTestOn() and "Language test: ON" or "Language test: off") end
	if langShownBtn then langShownBtn:SetText("Wuber shows: " .. (langShown())) end
	-- (job 144) the note says where Taint is, so no step has to ask for it
	if taintLine then
		local line = taintOn() and "|cff66ff66Taint log: ON.|r Good, leave it." or "|cffff6666Taint log is OFF.|r Click Start test on the bar (it switches it on and reloads)."
		-- the steps are written for one Wuber version (StepsData.lua: wuber = "2.4"): say so when the game has another
		local want = rawget(_G, "WuberLabBarSteps") and WuberLabBarSteps.wuber
		local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
		local okV, have = pcall(function() return meta and meta("Wuber", "Version") end)
		have = okV and type(have) == "string" and have or nil
		if type(want) == "string" and have and not versionMatches(have, want) then
			line = line .. "\n|cffff6666These steps are for Wuber " .. want .. ". This game has " .. have .. ".|r Tell Claude to install " .. want .. " first."
		end
		taintLine:SetText(line)
	end
end

-- Taint log: the game writes every blocked action to Logs\taint.log while the cvar is 1 (same as /console taintLog 1)
taintOn = function() local v = (C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("taintLog")) or (GetCVar and GetCVar("taintLog")); return v ~= nil and v ~= "0" end
-- (job 144) switches the taint log; true when the game took it
local function setTaint(want)
	local set = (C_CVar and C_CVar.SetCVar) or SetCVar
	local ok = set and pcall(set, "taintLog", want)
	return ok and (taintOn() == (want == "1")) or false
end
-- Auto check and Start test switch it on themselves (21 Nov: Auto check ran with it off, because "Taint" was a step after it)
-- (lab side-effects audit) taintLog is a game setting the game keeps after logout (Config.wtf). The bar remembers that IT
-- switched the log on (taintByLab = when), and End test puts it back to off; a mark older than TAINT_STALE (an Auto round has no
-- end click) is put back at the next login. A press on the Taint log item is the player's own choice: the mark is dropped.
local TAINT_STALE = 12 * 3600
local function taintForRun()
	if taintOn() then return end
	if setTaint("1") then
		WuberLabBarDB = WuberLabBarDB or {}
		WuberLabBarDB.taintByLab = epochNow() or 0
		say("taint log turned ON for this test (End test puts it back to off)")
	end
	C_Timer.After(0.2, refresh)
end
-- puts the taint log back to off when the bar switched it on; true when it did
local function taintBack(why)
	local d = WuberLabBarDB
	if type(d) ~= "table" or d.taintByLab == nil then return false end
	d.taintByLab = nil
	if taintOn() and setTaint("0") then
		say("taint log put back to off (" .. why .. ")")
		return true
	end
	return false
end
-- (job 129) Game facts: its passive checks are switched on for good by one press of its button. Auto check and Start
-- test do that press themselves the first time (it prints what is known so far), so no step has to ask for it.
local function factsForGood()
	local d = rawget(_G, "WuberLabDB")
	if type(d) == "table" and d.factsOn == true then return end
	lab("facts answers")
end
-- Chat log: the game saves every chat line to Logs\WoWChatLog.txt while it is on (the same as /chatlog), for the chat gauntlet
chatLogOn = function()
	if type(LoggingChat) ~= "function" then return false end
	local ok, v = pcall(LoggingChat)
	return ok and v and true or false
end
-- the Reload that ends and starts a test: two seconds after the click, so the mark's screenshot is taken first
-- (2.4.4 run 1) the game blocks ReloadUI() from addon code (ADDON_ACTION_BLOCKED), so no timer reloads any more: the
-- Reload button in More is a secure macro button (/reload, made at login, never changed in combat) and the bar asks for the click.
local reloadBtn
local syncWatch
local function inCombat() return InCombatLockdown and InCombatLockdown() end
local function hideMenu()
	if menu and not inCombat() then menu:Hide() end
end
local function reloadSoon(why)
	say(why .. " - now click More, then Reload, so the logs save")
	C_Timer.After(2, function()
		if menu and reloadBtn and not inCombat() then menu:Show() end
	end)
end

local function huh()
	local words = box and box:GetText() or ""
	lab("huh" .. (words ~= "" and (" " .. words) or ""))
	if box then box:SetText(""); box:ClearFocus() end
end
local function shiftDown() return type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and true or false end

---------------------------------------------------------------------------
-- the bar: Start test, End test, Auto check, Steps, Huh + words, More
---------------------------------------------------------------------------

-- (r54 D) Auto check runs only from its own button or a typed /lab auto. Nothing in Start test, End test, a reload or a login
-- calls it (24 Nov 14:53: it started twice by itself on the second account, 6 s after the reloads that Start test makes; no
-- code path leads there, so a click that is not the maintainer's own, e.g. one the multibox software repeats on the same spot after
-- the reload, is the only way in). So the Auto check button asks twice when a Start test or End test click is under 90 s old.
local TEST_QUIET, AUTO_CONFIRM = 90, 30
local function markTestClick()
	WuberLabBarDB = WuberLabBarDB or {}
	WuberLabBarDB.testClickAt = epochNow()
	WuberLabBarDB.autoAskedAt = nil
end
local function autoAllowed()
	local d, now = WuberLabBarDB, epochNow()
	if type(d) ~= "table" or not now or not d.testClickAt then return true end
	if now - d.testClickAt < 0 or now - d.testClickAt >= TEST_QUIET then return true end
	if d.autoAskedAt and now - d.autoAskedAt >= 0 and now - d.autoAskedAt < AUTO_CONFIRM then return true end
	d.autoAskedAt = now
	say("Auto round was NOT started: you clicked Start test or End test a moment ago. If you do want it, click Auto round again within " .. AUTO_CONFIRM .. " seconds.")
	labNote("auto check click refused: Start/End test clicked " .. math.floor(now - d.testClickAt) .. " s ago")
	return false
end

button("Start test", 112, "Start test: switches the taint log on, the usage trail on and the Game facts checks on (once, for good), marks \"potato start\" with a screenshot, switches the flight recorder on for a fresh 60 minutes, then asks you to click More, then Reload, so the taint log is live (the game blocks a reload from an addon). No typing. Say \"potato\" out loud as you click it.", function()
	markTestClick()
	if not trailOn() then lab("trail on") end
	taintForRun()
	factsForGood()
	lab("huh potato start")
	ding()
	recStart()
	say("session started - say \"potato\" now if you didn't")
	C_Timer.After(0.3, refresh)
	reloadSoon("test started")
end, true)

button("End test", 104, "End test: marks \"potato end\" with a screenshot, switches the trail and the flight recorder off, then asks you to click More, then Reload, so every log and the recording are saved (the game blocks a reload from an addon). Then log out normally (not Alt-F4) and tell Claude. Say \"potato\" out loud as you click it.", function()
	markTestClick()
	local net = rawget(_G, "WuberLabNetTest")
	if net and net.endCrewWaiver then net.endCrewWaiver() end
	lab("huh potato end")
	ding()
	if trailOn() then lab("trail off") end
	recStop()
	taintBack("the test ended")
	say("test ended - say \"potato\"; after the reload (More, then Reload) log out normally (not Alt-F4) so the logs save")
	C_Timer.After(0.3, refresh)
	reloadSoon("test ended")
end, true)

-- (job 105c) Auto check: Wuber Lab looks over every Wuber screen itself (/lab auto: AutoCheck.lua). Hands off while it
-- runs; clicks and keys are ignored (job 4578). The bar and the steps note are out of its screenshots like any other (below).
-- (job 4575) ONE button: the Auto round runs every Auto check and the whole photo tour in one walk (one report, one set of
-- screenshots), then on a client in another language the English switch and back (two clicks on a big Reload button: the game
-- blocks a reload from an addon). /lab auto and /lab tour still work underneath.
button("Auto round", 112, "Auto round: the game looks over the Wuber screens by itself (cut text, overlaps, scroll bars, tooltips, the language questions) and takes the photo tour's screenshots in the same walk. On a game in another language it is the short language run: only the screens with translated words, about 4 minutes, then two clicks on a big Reload button (English and back). On an English game it is the whole round, about 10-15 minutes (More, then Full Auto round, runs the whole round on any language). Mouse and keys are safe to touch: clicks, keys and the mouse are ignored (it stops for a fight, a loading screen, a trade or a real player's whisper, invite or summon, or /lab round stop). Not in a fight, not during a ride, not while open as a driver. Nothing is sent to anyone. Chat says \"Language run finished\" or \"Auto round finished\" at the end.", function()
	if not autoAllowed() then return end
	taintForRun()
	factsForGood()
	lab("round")
end, true)

-- Quick Auto check: one click for daily releases (under 3 minutes). Runs login clean, main window open/close, and
-- WuberLabBarSteps.quick (falling back to WuberLabBarSteps.auto or core screens home + console_open). Full tour:
-- More > Full Auto check or /lab auto all.
button("Auto check", 104, "Auto check (quick, under 3 minutes): checks login Lua errors, opens and closes Wuber's main window, and checks the touched screens from StepsData.lua (quick list, else auto list, else home and console_open). Prints one PASS or FAIL line in chat. Full Auto check is in More > Full Auto check or /lab auto all.", function()
	if not autoAllowed() then return end
	taintForRun()
	factsForGood()
	lab("auto quick")
end, true)

-- (2.9.1) Auto test: when the Steps note names Auto check rows (WuberLabBarSteps.auto, e.g. the 2.9.1 rows of Auto291.lua),
-- ONE click runs exactly those rows by themselves on this one account (/lab auto: each row a pass or look line and its
-- screenshot). A Steps note with no rows of its own: the whole two-account 2.6.5 test (NetFull.lua), as before.
local function stepsRows()
	local s = rawget(_G, "WuberLabBarSteps")
	return type(s) == "table" and type(s.auto) == "table" and #s.auto > 0
end
button("Auto test", 100, "Auto test: when the Steps note lists Auto check rows (2.9.1: WUBER HOUR, Glass, GLOW UP), runs them all by themselves on this one account: hands off, a few minutes, each row a PASS or LOOK line and a screenshot; close the Drive tab first (not open as a driver). Otherwise the whole 2.6.5 two-account test: press it on your Warlock and on your second account, standing together and not grouped (Shift-click on the second one if it is a Warlock too), leave both alone (about 25 minutes) and type /reload each time the screen says TYPE /reload NOW.", function()
	if stepsRows() then
		if not autoAllowed() then return end
		taintForRun()
		lab("auto")
		return
	end
	local T = rawget(_G, "WuberLabNetTest")
	if not (T and T.actions["Auto test"]) then say("NetFull.lua isn't loaded: close the game fully and start it again") return end
	taintForRun()
	T.actions["Auto test"]()
end, true)

-- Channels check (ChanCheck.lua): one read-only look at the joined channels; the answer shows in a Lab box, never in chat
button("Channels check", 130, "Channels check: reads the channel numbers the game already holds and tells you in a small box if General, Trade and Services (or Local Defense) have the lowest numbers, Wuber's own channel is joined after them, Wuber is not on WuberNet and no test channel is left joined. Reads only: it never joins, leaves, swaps or sends anything, and writes nothing to chat (safe with Streaming on). Click again, or click the box, to close it.", function()
	local C = rawget(_G, "WuberLabChanCheck")
	if not C then say("ChanCheck.lua isn't loaded: close the game fully and start it again") return end
	C.run()
end)

button("Steps", 72, "Shows or hides the testing session steps (what is left for you to do by hand, with tick boxes).", function() toggleNote() end)

local huhBtn = button("Huh", 66, "Huh: marks this moment in the log and takes a screenshot. Type a few words in the box first if you like (Enter also presses Huh).\nRight click: only a screenshot, no mark.\nShift + click: a sync mark for the voice recording (say \"potato\").", function(_, btn)
	if btn == "RightButton" then
		lab("snap")
	elseif shiftDown() then
		lab("huh potato sync")
		ding()
		say("sync marked - say \"potato\"")
	else
		huh()
	end
end)
huhBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

box = CreateFrame("EditBox", nil, bar, "InputBoxTemplate")
box:SetSize(190, 24); box:SetPoint("LEFT", bar, "LEFT", x + 6, 0); box:SetAutoFocus(false); box:SetMaxLetters(80)
bigger(box, FS - 1)
box:SetScript("OnEnterPressed", huh)
box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
box:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("A few words for the Huh mark (what you just saw). Enter presses Huh.", 1, 1, 1, 1, true); GameTooltip:Show()
end)
box:SetScript("OnLeave", function() GameTooltip:Hide() end)
x = x + 200 + GAP

local moreBtn = button("More", 84, "More: the tools you rarely need (Game facts, Slide check, Portal turn, Send matrix, Trail, Taint log, Chat log, Reload). Click again to close.", function()
	if menu and not inCombat() then menu:SetShown(not menu:IsShown()) end
end)
-- the bar's right edge is set once everything is made (below)

---------------------------------------------------------------------------
-- the More menu: one column of small buttons under the More button
---------------------------------------------------------------------------
menu = CreateFrame("Frame", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
menu:SetFrameStrata("HIGH")
menu:SetFrameLevel((bar:GetFrameLevel() or 1) + 10)
menu:SetPoint("TOPRIGHT", moreBtn, "BOTTOMRIGHT", -44, -6) -- (clear of the Steps note at the screen's right edge)
if menu.SetBackdrop then
	menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	menu:SetBackdropColor(PAL.bg[1], PAL.bg[2], PAL.bg[3], 0.97)
	menu:SetBackdropBorderColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 0.9)
end
local MENU_W, ITEM_H = 236, 28
local menuY = 8
local function item(label, tip, onClick)
	local b = CreateFrame("Button", nil, menu)
	b:SetSize(MENU_W - 16, ITEM_H); b:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -menuY)
	skin(b, label, false)
	b:SetScript("OnClick", function(...) GameTooltip:Hide(); hideMenu(); onClick(...) end)
	tipOn(b, tip, "ANCHOR_LEFT")
	menuY = menuY + ITEM_H + 4
	return b
end
item("Game facts", "Game facts: the game answers the open \"does it do X?\" questions of the 2.4 work. One press prints what is known so far (most checks ran by themselves at login) and opens a small panel of the checks that need a moment of yours (right after loading, a dungeon, mounted, the map, Can I remove?, the flight map). Click again to close the panel.", function()
	lab("facts")
end)
item("Layer probe", "Layer probe (60 s, hands off): reads nearby creature GUIDs from target, mouseover and nameplates plus group phase and zone APIs every 3 s, then prints SAME, DIFFERENT or NO DATA. Never targets, clicks or sends anything.", function()
	lab("layerprobe")
end)
item("Slide check", "Slide check: builds a small stage in the middle of the screen and runs three moves by itself (about 20 seconds, hands off): a page slides in by a Translation animation, the same by SetPoint, and out to the left, each held half-way with a screenshot. Then it asks one question: was the bright page cut off at the dark box's edge? Not in a fight.", function()
	lab("slide")
end)
item("Portal turn", "Portal turn: Wuber opens on the Ride page's portal and leaves it up for 12 seconds, then puts everything back. Watch the portal: does it turn smoothly, anticlockwise? Nothing is sent to anyone. Not in a fight.", function()
	lab("portal")
end)
-- (job 2609b, research B4) Send matrix: the game's chat rules, answered by the game. Two accounts only.
item("Send matrix", "Send matrix (two accounts only): with your second account in your party, out of combat, in a quiet place, target it and click. Sends one harmless test line in Whisper, Party and Raid (your second account only) and one invisible test addon message in those and in Say, Yell, Emote and WuberNet, from this click and again from a timer, then a size test, a burst of 12 addon messages and a whisper to a name nobody has, and records what the game allowed. About 45 seconds. No chat line in Say, Yell, Emote or a channel: other players and the stream see none.", function()
	factsForGood()
	local L = rawget(_G, "WuberLab")
	local G = type(L) == "table" and L.GameFacts
	if type(G) == "table" and type(G.SendMatrixPress) == "function" then
		local okP, err = pcall(G.SendMatrixPress)
		if not okP then say("Send matrix failed: " .. tostring(err)) end
	else
		say("Send matrix isn't loaded (GameFacts5.lua is new: restart the game fully once)")
	end
end)
trailBtn = item("Trail: off", "Turns the usage trail on or off (saved for this account). Start test and every login turn it on by themselves.", function()
	lab(trailOn() and "trail off" or "trail on")
	C_Timer.After(0.3, refresh)
end)
taintBtn = item("Taint log: off", "Taint log on or off (the same as typing /console taintLog 1). While it is on, the game notes every blocked action for Claude. Start test and Auto check turn it on by themselves. Reload after switching it on.", function()
	local want = taintOn() and "0" or "1"
	if type(WuberLabBarDB) == "table" then WuberLabBarDB.taintByLab = nil end -- the player's own choice from now
	if setTaint(want) then
		say(want == "1" and "taint log ON - now More, then Reload" or "taint log off")
	else
		say("couldn't switch the taint log here: type /console taintLog " .. want)
	end
	C_Timer.After(0.2, refresh)
end)
chatBtn = item("Chat log: off", "Saves all chat to Logs\\WoWChatLog.txt on this PC, for the chat gauntlet. On or off.", function()
	local want = not chatLogOn()
	local ok = type(LoggingChat) == "function" and pcall(LoggingChat, want)
	if ok and chatLogOn() == want then
		say(want and "chat log ON - every chat line is saved to Logs\\WoWChatLog.txt" or "chat log off")
	else
		say("couldn't switch the chat log here")
	end
	C_Timer.After(0.2, refresh)
end)
-- (job 4536, real-client round) Wuber's language test switch (WuberDB.languageTest, the same as typing
-- /wuber language on or off) as two menu items, so the tester types nothing. The language Wuber shows is the game
-- client's own (set in the game's launcher); English clients always show English.
local function wuberW()
	local LL = rawget(_G, "WuberLab")
	if type(LL) ~= "table" or type(LL.W) ~= "function" then return nil end
	local ok, W = pcall(LL.W)
	if ok and type(W) == "table" then return W end
	return nil
end
langTestOn = function()
	local db = rawget(_G, "WuberDB")
	return type(db) == "table" and db.languageTest == true
end
langShown = function()
	local W = wuberW()
	local Lc = W and W.Locale
	if type(Lc) ~= "table" or type(Lc.Code) ~= "function" then return "?", "?" end
	return Lc.Code(), (type(Lc.Client) == "function" and Lc.Client() or "?")
end
langBtn = item("Language test: off", "Language test on or off (the same as typing /wuber language on). On: Wuber shows the game client's own language (German, Russian, Chinese, Spanish ...) even before that language is switched on for players. Click More, then Reload, after switching it, so every Wuber screen is drawn again.", function()
	local W = wuberW()
	if not (W and type(W.Locale) == "table" and type(W.Locale.Command) == "function") then
		say("this Wuber build has no language switch")
		return
	end
	local want = langTestOn() and "off" or "on"
	pcall(W.Locale.Command, want)
	if want == "on" then
		say("language test ON - now click More, then Reload, so every Wuber screen is drawn in the game's language")
	else
		say("language test off - now click More, then Reload, so Wuber is English again")
	end
	C_Timer.After(0.2, refresh)
end)
-- (job 4575) the Photo tour is part of the Auto round now (its button is gone; /lab tour still works)
-- (job 4579) Full Auto round: the whole round (every Auto check and the whole photo tour) on any language, for release rounds;
-- the Auto round button runs only the short language run on a client in another language. Same guards as that button.
item("Full Auto check", "Full Auto check: runs every Auto check screen (/lab auto all), not just the quick list.", function()
	if not autoAllowed() then return end
	taintForRun()
	factsForGood()
	lab("auto all")
end)
item("Full Auto round", "Full Auto round: the whole round on any language (every Auto check and the whole photo tour, about 10-15 minutes), the same as the Auto round button on an English game. On a game in another language it then asks for two clicks on a big Reload button (English and back). Mouse and keys are safe to touch. Not in a fight, not during a ride, not while open as a driver. Nothing is sent to anyone. Chat says \"Auto round finished\" at the end.", function()
	if not autoAllowed() then return end
	taintForRun()
	factsForGood()
	lab("round full")
end)
item("Network test", "Network test (2.6.5): buttons for the channel checks: your Wuber channels, the net report, filling and freeing channel slots, and the two account password, mute, kick and ban checks. What happens is printed with CK in front and saved for Claude.", function()
	local T = rawget(_G, "WuberLabNetTest")
	if T then T.Toggle() else say("Network test isn't loaded (a new file: restart the game fully once)") end
end)
item("Channel check", "Channel check (reads only, sends nothing): lists the chat channels this game client has joined, by their names in its language, which one Wuber's advert would post in, and the advert line itself. For the language round.", function()
	local W = wuberW()
	if not W then say("Wuber isn't loaded") return end
	local loc = type(GetLocale) == "function" and GetLocale() or "?"
	local parts = {}
	if type(GetChannelList) == "function" then
		local res = { pcall(GetChannelList) }
		if res[1] then
			for i = 2, #res, 3 do
				local base = type(W.ChannelBase) == "function" and W.ChannelBase(res[i + 1]) or "?"
				parts[#parts + 1] = tostring(res[i]) .. ". " .. tostring(res[i + 1]) .. " = " .. tostring(base)
			end
		end
	end
	say("client " .. loc .. ", channels: " .. (#parts > 0 and table.concat(parts, "; ") or "none"))
	local okc, idx, name, base = false, nil, nil, nil
	if type(W.AdvertChannel) == "function" then okc, idx, name, base = pcall(W.AdvertChannel) end
	if okc and idx then
		say("Wuber's advert would go to " .. tostring(idx) .. ". " .. tostring(name) .. " (" .. tostring(base) .. ")")
	else
		say("Wuber found NO channel for its advert (it would say: Join Trade or General first)")
	end
	if type(W.AdvertText) == "function" then
		local zone = type(GetRealZoneText) == "function" and GetRealZoneText() or nil
		local okt, line = pcall(W.AdvertText, zone, nil)
		say("the advert line: " .. (okt and tostring(line) or "(could not be made)"))
	end
end)
langShownBtn = item("Wuber shows: enUS", "Which language Wuber shows now, and the game client's language. Click: Wuber prints both in chat (Language test must be ON and the client in another language to see a translation).", function()
	local shown, client = langShown()
	say(("Wuber shows %s; the game client is %s; language test %s"):format(shown, client, langTestOn() and "ON" or "off"))
end)
-- (2.6.3 17h) Lab-only VIG test buttons. (2.9.6) They change what this screen shows and nothing else: a mark needs a proof
-- made for the character, and a false claim on the wire would leave the tester out of other riders' lists.
local vigReal
item("VIG test look", "Shows your own character with the VIG look on this screen only (second press: off). Nothing is saved and nothing is sent.", function()
	local W = wuberW()
	if not (W and type(W.IsVig) == "function") then say("Wuber VIG look isn't loaded") return end
	if vigReal then
		W.IsVig, vigReal = vigReal, nil
	else
		local real = W.IsVig
		vigReal = real
		W.IsVig = function(who) return real(who) or (who ~= nil and W.Key(who) == W.myKey) end
	end
	if W.Plates and type(W.Plates.EnsureSelf) == "function" then pcall(W.Plates.EnsureSelf) end
	if vigReal and type(W.FX) == "table" and type(W.FX.OnVig) == "function" then pcall(W.FX.OnVig, true) end
	say(vigReal and "VIG look on, on this screen only." or "VIG look off.")
end)
item("VIG party", "Replays the VIG celebration once without changing any saved data.", function()
	local W = wuberW()
	if not (W and type(W.FX) == "table" and type(W.FX.OnVig) == "function") then say("Wuber VIG celebration isn't loaded") return end
	pcall(W.FX.OnVig, true)
end)
local goldWas
item("VIG pop", "Opens Wuber and shows one milestone's line in the VIG gold look.", function()
	local W = wuberW()
	if not (W and type(W.UI) == "table" and type(W.UI.Celebrate) == "function") then
		say("Wuber milestone pop isn't loaded")
		return
	end
	if not goldWas then
		goldWas = W.VigGold
		W.VigGold = function() return true end
		C_Timer.After(4, function() W.VigGold, goldWas = goldWas, nil end) -- (the line comes a moment after the window)
	end
	if type(W.UI.Toggle) == "function" then pcall(W.UI.Toggle, true) end
	pcall(W.UI.Celebrate, "first_ride")
end)
-- Reload: a secure button (type "macro", macrotext "/reload"), created at PLAYER_LOGIN only (below); this is its place in the menu
local reloadY = menuY
menuY = menuY + ITEM_H + 4
local function makeReloadButton()
	if reloadBtn then return end
	local b = CreateFrame("Button", "WuberLabBarReload", menu, "SecureActionButtonTemplate")
	b:SetSize(MENU_W - 16, ITEM_H); b:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -reloadY)
	b:RegisterForClicks("LeftButtonUp")
	b:SetAttribute("useOnKeyDown", false) -- (without it the click does nothing when "cast on key down" is on)
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "/reload")
	skin(b, "Reload", false)
	b:HookScript("OnClick", function() GameTooltip:Hide(); hideMenu() end)
	tipOn(b, "/reload now (saves the logs so Claude can read them). Start test and End test ask you to click this.", "ANCHOR_LEFT")
	reloadBtn = b
end
menu:SetSize(MENU_W, menuY + 4)
menu:Hide()
-- the session steps as an in-game note (the "Steps" button toggles it). The text comes from StepsData.lua
-- (made by tools/steps2lua.py, which refuses a steps file that is long-winded, has two checks in a step, a bug code in
-- its words or more than 8 steps without a reason); the note is a fixed box with a scroll frame, wrapped text and saved
-- tick boxes. A step's hidden ids (row.ids) are for the tools and are never drawn.
local data = rawget(_G, "WuberLabBarSteps") or { name = "none", rows = { { k = "t", t = "No steps file loaded." } } }
local NOTE_W, TEXT_W = 580, 580 - 24 - 32
local note = CreateFrame("Frame", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
-- at the screen's right edge, clear of Wuber's phone and of the photo tour's shots; a child of the bar,
-- so it hides with it for every screenshot
note:SetPoint("RIGHT", UIParent, "RIGHT", -16, 0)
note:SetFrameStrata("HIGH")
if note.SetBackdrop then
	note:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	note:SetBackdropColor(0.043, 0.043, 0.086, 0.95)
	note:SetBackdropBorderColor(0.533, 0.247, 0.855, 0.9)
end
local title = note:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 12, -10); title:SetText("Testing session steps")
taintLine = note:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
taintLine:SetPoint("TOPLEFT", 12, -32); taintLine:SetJustifyH("LEFT"); taintLine:SetJustifyV("TOP")
taintLine:SetWidth(NOTE_W - 24)
local scroll = CreateFrame("ScrollFrame", nil, note)
scroll:SetPoint("TOPLEFT", 12, -64); scroll:SetPoint("BOTTOMRIGHT", -12, 30)
scroll:EnableMouseWheel(true)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(NOTE_W - 24, 10)
scroll:SetScrollChild(content)
scroll:SetScript("OnMouseWheel", function(self, delta)
	local max = math.max(0, content:GetHeight() - self:GetHeight())
	self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * 48)))
end)
local function ticks()
	WuberLabBarDB = WuberLabBarDB or {}
	WuberLabBarDB.ticks = WuberLabBarDB.ticks or {}
	WuberLabBarDB.ticks[data.name] = WuberLabBarDB.ticks[data.name] or {}
	return WuberLabBarDB.ticks[data.name]
end
local boxes, texts = {}, {}
-- (job 144) The ticks are read AFTER the game has loaded the saved variables: at PLAYER_LOGIN and every time the note
-- shows. This file runs before they exist, so a box set while it loads read an empty table: the ticks were saved all
-- along, but after a Reload every box came back empty (21 Nov: "I've lost all my ticks").
local function syncTicks()
	local t = ticks()
	local done, all = 0, 0
	for i, row in ipairs(data.rows) do
		if boxes[i] then
			all = all + 1
			local on = t[row.n] and true or false
			if on then done = done + 1 end
			boxes[i]:SetChecked(on)
		end
	end
	title:SetText(("Testing session steps (%d of %d ticked)"):format(done, all))
end
local function layout()
	local y = 0
	for i, row in ipairs(data.rows) do
		local fs = texts[i]
		local h = math.max(14, fs:GetStringHeight() or 14)
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", content, "TOPLEFT", row.k == "s" and 24 or 0, -y - (row.k == "h" and 6 or 0))
		if boxes[i] then boxes[i]:ClearAllPoints(); boxes[i]:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y + 2) end
		y = y + h + (row.k == "h" and 12 or 6)
	end
	content:SetHeight(y + 8)
end
for i, row in ipairs(data.rows) do
	local fs = content:CreateFontString(nil, "OVERLAY", row.k == "h" and "GameFontNormal" or "GameFontHighlight")
	fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP"); fs:SetWordWrap(true)
	fs:SetWidth(row.k == "s" and TEXT_W or TEXT_W + 24)
	local txt = row.t
	if row.k == "s" then txt = row.n .. ". " .. txt end
	fs:SetText(txt)
	texts[i] = fs
	if row.k == "s" then
		local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
		cb:SetSize(22, 22)
		cb:SetChecked(false) -- (the saved tick arrives with syncTicks, once the saved variables are loaded)
		cb:SetScript("OnClick", function(self)
			ticks()[row.n] = self:GetChecked() and true or nil
			syncTicks()
		end)
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Tick when this step is done (saved).", 1, 1, 1, 1, true); GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
		boxes[i] = cb
	end
end
local clear = CreateFrame("Button", nil, note)
clear:SetSize(90, 18); clear:SetPoint("BOTTOMLEFT", 12, 8)
local clearText = clear:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
clearText:SetAllPoints(); clearText:SetJustifyH("LEFT"); clearText:SetText("Clear ticks")
clear:SetScript("OnClick", function()
	if WuberLabBarDB and WuberLabBarDB.ticks then WuberLabBarDB.ticks[data.name] = nil end
	syncTicks()
end)
clear:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Unticks every step in this list.", 1, 1, 1, 1, true); GameTooltip:Show()
end)
clear:SetScript("OnLeave", function() GameTooltip:Hide() end)
local function size()
	local h = math.floor((UIParent:GetHeight() or 800) * 0.7)
	note:SetSize(NOTE_W, h)
end
note:SetScript("OnShow", function() size(); layout(); syncTicks(); refresh(); if syncWatch then syncWatch() end end)
note:SetScript("OnHide", function() if syncWatch then syncWatch() end end)
size()
note:Hide()
-- (r53 item 4) The note hides itself while the Photo tour or the Auto check runs (the Auto check runs on the tour's
-- machinery, so WuberLab.photo is true for both) and comes back when it ends, stops early or fails: it covered screens.
-- The saved "steps" choice is never changed by this; a click on Steps during a run only changes what comes back.
local noteAway = false
toggleNote = function()
	WuberLabBarDB = WuberLabBarDB or {}
	if noteAway then
		WuberLabBarDB.steps = (not WuberLabBarDB.steps) or nil
		return
	end
	note:SetShown(not note:IsShown())
	WuberLabBarDB.steps = note:IsShown() or nil
end
local watch, watchAcc = CreateFrame("Frame"), 0
local function watchActive()
	local L = rawget(_G, "WuberLab")
	return note:IsShown() or noteAway or (type(L) == "table" and L.photo and true or false)
end
local function noteWatch()
	local L = rawget(_G, "WuberLab")
	local busy = type(L) == "table" and L.photo and true or false
	if busy and not noteAway then
		noteAway = true
		note:Hide()
	elseif not busy and noteAway then
		noteAway = false
		if WuberLabBarDB and WuberLabBarDB.steps then note:Show() end
	end
	syncWatch()
end
local function watchTick(_, dt)
	watchAcc = watchAcc + (dt or 0)
	if watchAcc < 0.25 then return end
	watchAcc = 0
	pcall(noteWatch)
end
syncWatch = function()
	if watchActive() then
		if not watch:GetScript("OnUpdate") then
			watchAcc = 0
			watch:SetScript("OnUpdate", watchTick)
		end
	else
		watch:SetScript("OnUpdate", nil)
	end
end
bar:SetWidth(x + 2)

local backAfterShot -- set below
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
	if event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then
		C_Timer.After(0.2, backAfterShot)
		return
	end
	WuberLabBarDB = WuberLabBarDB or {}
	makeReloadButton()
	local p = WuberLabBarDB.pos
	bar:ClearAllPoints()
	if type(p) == "table" and p[1] then bar:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
	else bar:SetPoint("TOP", UIParent, "TOP", 0, -6) end
	if WuberLabBarDB.hidden then bar:Hide() end
	syncTicks() -- the saved variables are here now
	if WuberLabBarDB.steps then note:Show() end
	-- a taint log the bar switched on for a test that never ended (an Auto round, a crash) goes back to off after TAINT_STALE
	local tb, now = WuberLabBarDB.taintByLab, epochNow()
	if type(tb) == "number" and now and (now - tb >= TAINT_STALE or now < tb) then taintBack("left on by an earlier test") end
	-- the usage trail comes on by itself at every login (and /reload), unless "/labbar auto off"
	-- (job 200) the flight recorder comes on by itself too, a few seconds after the login
	C_Timer.After(5, recAuto)
	if WuberLabBarDB.autoTrail ~= false then
		C_Timer.After(3, function()
			if not trailOn() then lab("trail on"); say("usage trail turned on (it comes on at every login; /labbar auto off to stop that)") end
			refresh()
		end)
	end
	refresh()
	C_Timer.NewTicker(5, refresh)
end)

-- Keep the bar and its note out of every screenshot (the photo tour, Huh, Snap, Print Screen):
-- hide them the moment a screenshot is asked for, show them again once it's taken.
local hiddenForShot = false
backAfterShot = function()
	if not hiddenForShot then return end
	hiddenForShot = false
	if not (WuberLabBarDB and WuberLabBarDB.hidden) then bar:SetAlpha(1) end
end
if type(hooksecurefunc) == "function" and type(rawget(_G, "Screenshot")) == "function" then
	hooksecurefunc("Screenshot", function()
		hiddenForShot = true
		bar:SetAlpha(0)
		GameTooltip:Hide() -- a bar button's tooltip would be in every shot
		C_Timer.After(1.5, backAfterShot)
	end)
end
ev:RegisterEvent("SCREENSHOT_SUCCEEDED")
ev:RegisterEvent("SCREENSHOT_FAILED")

SLASH_WUBERLABBAR1 = "/labbar"
SlashCmdList.WUBERLABBAR = function(msg)
	WuberLabBarDB = WuberLabBarDB or {}
	msg = (msg or ""):lower()
	if msg == "auto off" then WuberLabBarDB.autoTrail = false; say("the trail no longer comes on by itself at login"); return end
	if msg == "auto on" or msg == "auto" then WuberLabBarDB.autoTrail = nil; say("the trail comes on by itself at every login"); return end
	if bar:IsShown() then bar:Hide(); WuberLabBarDB.hidden = true else bar:Show(); bar:SetAlpha(1); WuberLabBarDB.hidden = nil end
end
