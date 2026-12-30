-- Module: UI.Tips
-- Purpose: Tips: one short tip on a card beside the window, only when the player asks for it (/wuber tips): the next
--   unseen tip in order, with Show me (the main button) and Next tip. Texts and "Show me" targets live in UI.TipTexts.
-- API: Mod.ShowNow, Mod.ShowAgain, Mod.NoTip, Mod.Hide, Mod.Card, Mod.Next, Mod.Eligible, Mod.Longest, Mod.Layout, Mod.Spot,
--   Mod.Data, Mod.Acts, Mod.Kept (version 3: what the card shows, what its buttons do, what it shows it by), Mod.Texts, Mod.Gone
--   Card(): the frame WuberTipCard (a UI.Float card; made when it is first asked for). It holds .step ("Tip 4 of 14"), .text (the first
--   sentence), .line (the rest), .show, .next and .x.
--   ShowAgain(): this session's last tip again (else the next one), on Home; the Help row and /wuber tips call it.
--   NoTip(why): the words for a tip that could not show (ShowNow's second answer).
--   Spot(frame, secs): a gold ring round a frame for about 3 s (Show me rings the tip's target).
-- Internals: tipList, usedDrive, pickNext, paint, present, showTip, showLine, gameHid, shownLater, goHome, hookWindow
-- Uses: UI.Kit, UI.Coach (the face of the card, when it may show and where it may stand)
-- Later: UI.TipTexts (list, Show), UI.Window (UI.Toggle, UI.SelectTab, UI.Show, UI.CloseSettings), Drive (DR.Role)
-- Events: listens On PLAYER_REGEN_DISABLED, Listen MAYOPEN_CLOSED, Listen PAGE, Listen RIDE, login; fires (none)
-- Standalone: no
-- Test: tests/r25_a_tips.lua, tests/v3_cards/draw_test.lua
-- From: new in Wuber 2.3.3
--
-- When: only on the player's own ask. No tip comes at a login or with the window (3.0). Never in combat, never during a ride or a
-- summon, never while the guide shows, only on Home in the Ride tab. It stands beside the window; where there is no room it may lie over it,
-- never over a button that asks, pays or summons.
-- The tip that points at the World view is skipped while the window cannot show it (Always narrow, or
-- no room for the wide phone). Show me opens the tip's screen and rings its target.
-- A tip counts as seen when it shows, unless the game then closes it (combat, a ride): then it is the next one again (gameHid).
-- Rider tips are for everyone; driver tips (tip.driver) only for Warlocks and players who have used Drive. Saved per account:
-- W.db.tipsSeen ({ [id] = true }).

local _, W = ...
local Mod = W.Module("UI.Tips", { "UI.Kit", "UI.Coach" })
local CoachMod = W.Mod("UI.Coach")
Mod.Divide = CoachMod.Divide
local KitMod = W.Mod("UI.Kit")
local S = KitMod.S
local call = KitMod.call
local inCombat = KitMod.inCombat
local rideActive = KitMod.rideActive
local ui = KitMod.ui
local T = W.Theme
local A = T.Animate
local UI = W.UI

local STAY = 4 -- (seconds) how long the line without buttons stays
local DONE_LINE = "That was the last tip. Type /wuber tips to see them again."
Mod.DONE_LINE = DONE_LINE

local st = { up = false, hooked = false, current = nil, last = nil, closeAt = 0, spot = 0 }

local function db() return W.db end

-- UI.TipTexts loads after this file (group C's module): reached at run time only. The name is held in
-- a local so a branch without it still passes tools/check.lua; the table may be empty until it loads.
local function texts() return W.Mod("UI.TipTexts") end

local function seenSet()
	local d = db()
	if type(d) ~= "table" then return {} end
	if type(d.tipsSeen) ~= "table" then d.tipsSeen = {} end
	return d.tipsSeen
end

-- the tip texts (UI.TipTexts, loaded later): a list of { id, text, driver, screen }
local function tipList()
	local t = texts()
	local list = type(t) == "table" and t.list
	if type(list) ~= "table" then return {} end
	return list
end

-- Warlocks, and players who have used Drive (on any character of this account)
local function usedDrive()
	if call(W.IsWarlock) == true then return true end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Role) == "function" then
		local role = call(DR.Role)
		if role == "driver" or role == "helper" then return true end
	end
	local d = db()
	if type(d) == "table" and type(d.chars) == "table" then
		for _, c in pairs(d.chars) do
			if type(c) == "table" and (c.wizard == true or c.runner == true or c.drive == true or c.raidRun == true
				or (type(c.crew) == "table" and #c.crew > 0) or (type(c.summoners) == "table" and #c.summoners > 0)
				or (type(c.captain) == "string" and c.captain ~= "")) then
				return true
			end
		end
	end
	return false
end
Mod.UsedDrive = usedDrive

-- false when this window cannot show the World view (Always narrow, or no room for the wide phone):
-- its tip waits. A fight is only for now, so it does not count.
local function worldFits()
	local UIm = W.UI
	if type(UIm) ~= "table" then return true end
	if type(UIm.WindowWide) == "function" and call(UIm.WindowWide) == false then return false end
	local Fold = UIm.Fold
	if type(Fold) == "table" and type(Fold.Fits) == "function" then
		local ok_, fits, why = pcall(Fold.Fits)
		if ok_ and fits == false and why ~= "combat" then return false end
	end
	return true
end

-- the tips this player gets, in order
function Mod.Eligible()
	local out, driver = {}, nil
	for _, tip in ipairs(tipList()) do
		if type(tip) == "table" and S(tip.id) and S(tip.text) then
			if tip.advanced and call(W.Advanced) == false then
				-- hidden in Simple mode
			elseif tip.screen == "world" and not worldFits() then
				-- skipped for now (a narrow window): it shows once the window can open the World view
			elseif tip.driver then
				if driver == nil then driver = usedDrive() end
				if driver then out[#out + 1] = tip end
			else
				out[#out + 1] = tip
			end
		end
	end
	return out
end

-- the next unseen tip (and its place in the list), or nil
local function pickNext()
	local seen = seenSet()
	local list = Mod.Eligible()
	for i, tip in ipairs(list) do
		if not seen[tip.id] then return tip, i, #list end
	end
	return nil, nil, #list
end
Mod.Next = pickNext

-- the eligible tip with the longest text (the layout sweep shows it)
function Mod.Longest()
	local best
	for _, tip in ipairs(Mod.Eligible()) do
		if not best or #tip.text > #best.text then best = tip end
	end
	return best
end

-- What the card shows by (Mod.Data): tip (an entry of UI.TipTexts), place and of ("Tip 4 of 14"), or say: "done" (that was the last
-- tip), a line without buttons that goes by itself.
Mod.Kept = {}

-- [data]

local FIELDS = { "icon", "step", "title", "line", "main", "quiet" }

-- Mod.Data(kept, out) -> out: icon, step (the small line above), title (the large one), line (the quiet one under it, when the tip has
-- more than one sentence) and the buttons main and quiet.
function Mod.Data(kept, out)
	out = out or {}
	for _, name in ipairs(FIELDS) do out[name] = nil end
	if kept.say then
		out.icon = "check"
		out.title, out.line = Mod.Divide(W.L["That was the last tip. Type /wuber tips to see them again."])
		return out
	end
	local tip = kept.tip
	if not tip then return out end
	local showTip, nextTip = W.L["Open the screen this tip is about."], W.L["Show the next tip now."]
	out.icon = tip.icon or "star"
	out.step = kept.place and kept.of and W.Lf("Tip %s of %s", kept.place, kept.of) or W.LC("hint", "Tip")
	out.title, out.line = Mod.Divide(tip.text)
	out.main = { label = W.L["Show me"], act = "show", arg = tip.id, style = "primary", tip = showTip }
	out.quiet = { label = W.L["Next tip"], act = "next", arg = tip.id, style = "dark", tip = nextTip }
	return out
end

-- [acts]

-- Nothing here asks for a ride, pays or posts: Show me opens a screen, no more. A button counts for the tip it was shown under.
Mod.Acts = {}

function Mod.Acts.show(id)
	if not Mod.Kept.tip or Mod.Kept.tip.id ~= id then return true end
	Mod.ShowMe()
	return true
end

-- (the second half of a double click does not use up the tip that has just come)
local turned
function Mod.Acts.next(id)
	local at = GetTime()
	if not Mod.Kept.tip or Mod.Kept.tip.id ~= id or (turned and at - turned < CoachMod.TWICE) then return true end
	turned = at
	Mod.NextTip()
	return true
end

-- [draw]

-- The face of these cards is UI.Coach's (Mod.Face): the tip's picture, "Tip 4 of 14", its first sentence large and the rest quiet; the
-- gold Show me and Next tip beside it.
local card, out

local function make()
	local c = UI.Float("WuberTipCard", { what = "tip", near = "window", width = CoachMod.CARD_W,
		closeTip = W.L["Hide this tip. You won't see it again."],
		onClose = function() Mod.Gone() end })
	CoachMod.Face(c, { step = true, tallest = Mod.Texts })
	CoachMod.Buttons(c, true)
	c.show, c.next, c.close = c.main, c.quiet, c.x
	return c
end

-- draws the card as it is to be now (made at its first time) -> the card
local function paint()
	card = card or make()
	out = Mod.Data(Mod.Kept, out)
	if not card.open then card.wide = CoachMod.Width() end
	CoachMod.PaintFace(card, out, Mod)
	card.column:Layout()
	return card
end

-- [end]

---------------------------------------------------------------------------
-- The card: beside the window; it may lie over the window where there is no other place, but never over a button that asks, pays or
-- summons (UI.Coach's Mod.Bring)
---------------------------------------------------------------------------

-- the words of every tip this player gets, divided as the card shows them
function Mod.Texts()
	local list = {}
	for i, tip in ipairs(Mod.Eligible()) do list[i] = { Mod.Divide(tip.text) } end
	return list
end

-- draws and lays out the card; returns its width and height
function Mod.Layout()
	local c = paint()
	return c.wide, c.tall
end

local function reserve(on)
	st.up = on and true or false
end
-- true while a tip (or its last line) is up
function Mod.Up() return st.up == true end

Mod.Reserve = reserve

-- the card has gone, however that came (UI.Float says so once)
function Mod.Gone()
	if card.trying then return end -- (it had no place: it was never seen)
	st.current, st.closeAt = nil, 0
	Mod.Kept.tip, Mod.Kept.say = nil, nil
	reserve(false)
	CoachMod.Escape(card, false)
end

local function hideCard(fade)
	st.current, st.closeAt = nil, 0
	if not (card and card.open) then return end
	if fade then card:Close() else card:Hide() end
end
function Mod.Hide() hideCard(false) end
function Mod.Card() return card or (ui.win and paint()) or nil end

local RULES = {
	over = true, -- (the player asked for it)
	why = function()
		if not (ui.win and ui.win:IsShown()) then return "shut" end
		return nil
	end,
	aside = function(why)
		if why == "shut" then return hideCard(false) end
		Mod.gameHid()
	end,
	-- the last-tip line closes by itself
	look = function() if st.closeAt > 0 and (tonumber(call(GetTime)) or 0) >= st.closeAt then hideCard(true) end end,
}

local function present()
	if not CoachMod.Bring(paint(), RULES) then
		Mod.Kept.tip, Mod.Kept.say = nil, nil
		return false
	end
	reserve(true)
	CoachMod.Escape(card, true)
	return true
end

-- shows this tip on the card and marks it seen; false: there is no place for it now
local function showTip(tip, i, n)
	if not (ui.win and tip) then return false end
	local kept = Mod.Kept
	kept.tip, kept.place, kept.of, kept.say = tip, i, n, nil
	if not present() then return false end
	seenSet()[tip.id] = true
	st.current, st.last, st.closeAt = tip, tip, 0
	return true
end

-- a line on the card with no buttons (that was the last tip), closing by itself
local function showLine(say, stay)
	if not ui.win then return false end
	Mod.Kept.tip, Mod.Kept.say = nil, say
	st.current = nil
	if not present() then return false end
	st.closeAt = (tonumber(call(GetTime)) or 0) + stay
	return true
end

---------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------

-- a gold ring round a frame for about secs (3) seconds; alpha only, never takes the mouse
function Mod.Spot(target, secs)
	local win = ui.win
	if not (win and type(target) == "table" and type(target.IsVisible) == "function" and target:IsVisible()) then return false end
	st.ring = CoachMod.Ring(st.ring, target)
	local r = st.ring
	st.ringTarget = target
	st.spot = st.spot + 1
	local token = st.spot
	W.After(secs or 3, function()
		if st.spot ~= token then return end
		r.ag:Stop()
		A.FadeOut(r, 0.3)
	end)
	return true
end

local function unspot()
	st.spot = st.spot + 1
	if st.ring then st.ring.ag:Stop() st.ring:Hide() end
end

-- opens the tip's screen, then rings the thing it is about (once that screen has drawn)
function Mod.ShowMe()
	local tip = st.current
	hideCard(false)
	if not tip then return false end
	st.last = tip
	local t = texts()
	if type(t) ~= "table" or type(t.Show) ~= "function" then return false end
	local opened = call(t.Show, tip) == true
	if type(t.Target) == "function" then
		W.After(0.3, function() Mod.Spot(call(t.Target, tip)) end)
	end
	return opened
end

function Mod.NextTip()
	local tip, i, n = pickNext()
	if tip then return showTip(tip, i, n) end
	st.last = nil
	return showLine("done", STAY)
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- the window open with nothing on top (no splash, coach marks or Settings)
local function windowReady()
	local win = ui.win
	if not (win and win:IsShown()) then return false end
	return not (ui.splashing or ui.coaching or ui.settingsOpen)
end

-- where the card can show: the window open on Home in the Ride tab, nothing on top
local function homeReady()
	return windowReady() and ui.tab == "Ride" and ui.screen == "home"
end

-- the Ride tab's Home (ShowNow)
local function goHome()
	if ui.settingsOpen and type(UI.CloseSettings) == "function" then call(UI.CloseSettings, true) end
	if ui.tab ~= "Ride" then call(UI.SelectTab, "Ride") end
	if ui.screen ~= "home" then call(UI.Show, "home") end
end

-- /wuber tips (and the layout sweep): the next unseen tip now, opening the phone on Home.
-- id: a given tip instead (the sweep shows Mod.Longest()). Returns true when the card shows,
-- else false and why ("ride", "combat", "coach", "none", "room").
function Mod.ShowNow(id)
	if inCombat() then return false, "combat" end
	if CoachMod.Busy() then return false, "ride" end
	if ui.coaching then return false, "coach" end
	local tip, i, n
	if id then
		for k, t in ipairs(Mod.Eligible()) do
			if t.id == id or t == id then tip, i, n = t, k, #Mod.Eligible() end
		end
	else
		tip, i, n = pickNext()
		if not tip and #Mod.Eligible() > 0 then
			db().tipsSeen = {} -- asked for by hand: from the first again
			tip, i, n = pickNext()
		end
	end
	if not tip then return false, "none" end
	if not (ui.win and ui.win:IsShown()) then call(UI.Toggle, true) end
	goHome()
	-- the first open's splash: the tip waits for it (PAGE)
	if ui.splashing or (ui.splash and not ui.splashed) then
		st.waiting = { tip = tip, i = i, n = n }
		return true
	end
	if not showTip(tip, i, n) then return false, "room" end
	return true
end

-- the Help row and /wuber tips: this session's last tip again (Show me hid it), else the next one;
-- same guards and returns as ShowNow
function Mod.ShowAgain()
	local last = st.last
	if last then
		for _, t in ipairs(Mod.Eligible()) do
			if t.id == last.id then return Mod.ShowNow(t.id) end
		end
	end
	return Mod.ShowNow()
end

-- why no tip shows now (ShowNow's second answer), in words
function Mod.NoTip(why)
	local say = {
		combat = W.L["No tip now: try again out of combat."],
		ride = W.L["No tip now: try again after your ride."],
		none = W.L["You have seen every tip."],
	}
	return say[why] or W.L["There is no room for a tip now."]
end

---------------------------------------------------------------------------
-- What else moves it
---------------------------------------------------------------------------

-- the tip that waited for the first open's splash (ShowNow); and one whose page has gone goes with it
local function shownLater()
	if st.waiting and homeReady() then
		local w = st.waiting
		st.waiting = nil
		if not CoachMod.Busy() then showTip(w.tip, w.i, w.n) end -- (a fight or a ride may have begun since)
		return
	end
	if card and card:IsShown() and not homeReady() then hideCard(false) end
end

local function hookWindow()
	local win = ui.win
	if st.hooked or not win or type(win.HookScript) ~= "function" then return end
	st.hooked = true
	win:HookScript("OnHide", function()
		st.waiting = nil
		unspot()
		if card and card:IsShown() then hideCard(false) end
	end)
end

W.OnLogin(hookWindow)

-- the game closes it (combat starts, a ride begins): hidden, and NOT seen: it is the next tip again when the player asks for one. It does
-- not come back by itself. Only the player's own click (Show me, Next tip, the x, closing the phone or leaving Home) leaves it seen.
local function gameHid()
	if not (card and card.open) then return end
	local tip = st.current
	hideCard(false)
	if tip then seenSet()[tip.id] = nil end
end
Mod.gameHid = gameHid
W.On("PLAYER_REGEN_DISABLED", function() gameHid() end)
-- a cinematic closes it too (UI.GameClosed)
W.Listen("MAYOPEN_CLOSED", function(reason) if reason == "cinematic" then gameHid() end end)
W.Listen("RIDE", function() if card and card:IsShown() and rideActive() then gameHid() end end)
-- the ring goes with its target: leaving the screen must not leave it floating over the next one
local function ringGone()
	local rt = st.ringTarget
	if st.ring and st.ring:IsShown() and not (rt and call(rt.IsVisible, rt)) then unspot() end
end
W.Listen("PAGE", function()
	ringGone()
	-- (run 1, item 2) Settings (or any page) up: the card goes at once, no fade and no 0.3 s over its back chevron
	if card and card:IsShown() and ui.settingsOpen then hideCard(false) end
	-- (again once the old screen has gone: a screen that is still shown at the moment of the switch)
	W.After(0.3, function() ringGone() shownLater() end)
end)

Mod.state = st -- tests read it (current)
