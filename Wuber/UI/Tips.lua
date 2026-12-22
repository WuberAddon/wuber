-- Module: UI.Tips
-- Purpose: Login tips: one short tip on a card beside the window, the first time Wuber opens after a login
--   (not after a /reload), the next unseen tip in order, each tip once, with Show me (the main button),
--   Next tip and Don't show again (a link). Texts and "Show me" targets live in UI.TipTexts.
-- API: Mod.SetOn, Mod.ShowNow, Mod.ShowAgain, Mod.IsOn, Mod.Hide, Mod.Card, Mod.Next, Mod.Eligible, Mod.Longest,
--   Mod.Layout, Mod.Spot, Mod.OFF_LINE, Mod.Why, Mod.NoteTabAsked, Mod.NoteDriveAsked,
--   Mod.Data, Mod.Acts, Mod.Kept (version 3: what the card shows, what its buttons do, what it shows it by), Mod.Texts, Mod.Gone
--   Card(): the frame WuberTipCard (a UI.Float card; made when it is first asked for). It holds .step ("Tip 4 of 14"), .text (the first
--   sentence), .line (the rest), .show, .next, .never and .x.
--   Why(): nil, or the line /wuber why prints for a hidden card ("Login tip: ..."); read-only.
--   ShowAgain(): this session's last tip again (else the next one), on Home; the Help row and /wuber tips call it.
--   Spot(frame, secs): a gold ring round a frame for about 3 s (Show me rings the tip's target).
-- Internals: tipList, usedDrive, pickNext, paint, present, showTip, showLine, gameHid, maybeShow, goHome, hookWindow
-- Uses: UI.Kit, UI.Coach (the face of the card, when it may come and where it may stand)
-- Later: UI.TipTexts (list, Show), UI.Window (UI.Toggle, UI.SelectTab, UI.Show, UI.CloseSettings), Drive (DR.Role)
-- Events: listens On PLAYER_ENTERING_WORLD, On PLAYER_REGEN_DISABLED, Listen PAGE, Listen RIDE, login; fires SETTINGS (tipsOn)
-- Standalone: no
-- Test: tests/r25_a_tips.lua, tests/v3_cards/draw_test.lua
-- From: new in Wuber 2.3.3
--
-- When: the first open after a real login (PLAYER_ENTERING_WORLD's isReloadingUi; a client that
-- does not say is treated as a login, so at most once per session), and only when the first-open
-- coach marks were done before this login (W.db.coach). A login saves W.db.tipsPending until a tip
-- shows, so a /reload before the first open still gets it. Never in combat, never during a ride or a summon,
-- never while the coach marks show, only on Home in the Ride tab. It stands beside the window; where there is no room, the same tip
-- waits for the next open.
-- The first open moves to Home for the tip when the phone opens on another tab (the Drive tab); a first
-- open on a Ride tab screen (a driver's booking screen from a map pin, a toast or Skip the bird) stays
-- there, and the tip waits for the next time Home shows.
-- The tip that points at the World view is skipped while the window cannot show it (Always narrow, or
-- no room for the wide phone). Turning tips back on arms the next open. Show me opens the tip's screen and rings its target.
-- A tip counts as seen when it shows, unless the game then closes it (combat, a ride): that tip comes back (gameHid).
-- The common rules for opening by itself are UI.MayOpen("tip") (UI.Kit). Rider tips are for everyone; driver tips (tip.driver) only
-- for Warlocks and players who have used Drive. Saved per account: W.db.tipsOn, W.db.tipsSeen
-- ({ [id] = true }).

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

local STAY = { off = 8, done = 4 } -- (seconds) how long the two lines without buttons stay
local OFF_LINE = "Tips are off. Turn Login tips back on in Settings > Riding, or type /wuber tips."
local DONE_LINE = "That was the last tip. Type /wuber tips to see them again."
Mod.OFF_LINE = OFF_LINE
Mod.DONE_LINE = DONE_LINE

local st = { up = false, armed = false, seenWorld = false, hooked = false, current = nil, last = nil, closeAt = 0,
	fresh = false, hold = false, spot = 0 }

local function db() return W.db end

-- UI.TipTexts loads after this file (group C's module): reached at run time only. The name is held in
-- a local so a branch without it still passes tools/check.lua; the table may be empty until it loads.
local function texts() return W.Mod("UI.TipTexts") end

function Mod.IsOn()
	local d = db()
	return type(d) == "table" and d.tipsOn ~= false
end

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

local function allSeen()
	local tip = pickNext()
	return tip == nil
end

-- the eligible tip with the longest text (the layout sweep shows it)
function Mod.Longest()
	local best
	for _, tip in ipairs(Mod.Eligible()) do
		if not best or #tip.text > #best.text then best = tip end
	end
	return best
end

-- What the card shows by (Mod.Data): tip (an entry of UI.TipTexts), place and of ("Tip 4 of 14"), or say: "off" (Don't show again was
-- clicked) or "done" (that was the last tip), a line without buttons that goes by itself.
Mod.Kept = {}

-- [data]

local FIELDS = { "icon", "step", "title", "line", "main", "quiet", "never" }

-- Mod.Data(kept, out) -> out: icon, step (the small line above), title (the large one), line (the quiet one under it, when the tip has
-- more than one sentence) and the buttons main, quiet and never.
function Mod.Data(kept, out)
	out = out or {}
	for _, name in ipairs(FIELDS) do out[name] = nil end
	if kept.say then
		local off = kept.say == "off"
		out.icon = off and "bell" or "check"
		out.title, out.line = Mod.Divide(off and W.L["Tips are off. Turn Login tips back on in Settings > Riding, or type /wuber tips."]
			or W.L["That was the last tip. Type /wuber tips to see them again."])
		return out
	end
	local tip = kept.tip
	if not tip then return out end
	local showTip, nextTip, neverTip = W.L["Open the screen this tip is about."], W.L["Show the next tip now."],
		W.L["Turn login tips off. Settings > Riding > Tips turns them back on."]
	out.icon = tip.icon or "star"
	out.step = kept.place and kept.of and W.Lf("Tip %s of %s", kept.place, kept.of) or W.LC("hint", "Tip")
	out.title, out.line = Mod.Divide(tip.text)
	out.main = { label = W.L["Show me"], act = "show", arg = tip.id, style = "primary", tip = showTip }
	out.quiet = { label = W.L["Next tip"], act = "next", arg = tip.id, style = "dark", tip = nextTip }
	out.never = { label = W.L["Don't show again"], act = "never", style = "ghost", tip = neverTip }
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

function Mod.Acts.never()
	Mod.Never()
	return true
end

-- [draw]

-- The face of these cards is UI.Coach's (Mod.Face): the tip's picture, "Tip 4 of 14", its first sentence large and the rest quiet; the
-- gold Show me, Next tip beside it and the link under both.
local card, out

local function make()
	local c = UI.Float("WuberTipCard", { what = "tip", near = "window", width = CoachMod.CARD_W,
		closeTip = W.L["Hide this tip. You won't see it again."],
		onClose = function() Mod.Gone() end })
	CoachMod.Face(c, { step = true, tallest = Mod.Texts })
	CoachMod.Buttons(c, true)
	c.never = c.column:Foot(T.Pill(c.column.foot, "", "ghost", 200, 24), { gap = "gap.small" })
	c.show, c.next, c.close = c.main, c.quiet, c.x
	return c
end

-- draws the card as it is to be now (made at its first time) -> the card
local function paint()
	card = card or make()
	out = Mod.Data(Mod.Kept, out)
	if not card.open then card.wide = CoachMod.Width() end
	CoachMod.PaintFace(card, out, Mod)
	card.never:Offer(out.never, Mod)
	card.column:Layout()
	return card
end

-- [end]

---------------------------------------------------------------------------
-- The card: beside the window, never over it when it comes by itself; one the player asked for (/wuber tips, Help) may lie over the
-- window where there is no other place, but never over a button that asks, pays or summons (UI.Coach's Mod.Bring)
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
-- true while a tip (or its off line) is up
function Mod.Up() return st.up == true end

-- UI.Show("drive") calls this just before it opens a shut window on the Drive tab (HR-1)
function Mod.NoteDriveAsked()
	st.driveAsked = not (ui.win and ui.win:IsShown())
end

-- the player picked a tab by a click on something else (the celebration card's tap to Trips): the first-open move
-- to Home is dropped; the tip comes at the next open
function Mod.NoteTabAsked()
	st.fresh = false
end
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
	why = function()
		if not (ui.win and ui.win:IsShown()) then return "shut" end
		return nil
	end,
	aside = function(why)
		if why == "shut" then return hideCard(false) end
		Mod.gameHid(why)
	end,
	-- the off line and the last-tip line close by themselves
	look = function() if st.closeAt > 0 and (tonumber(call(GetTime)) or 0) >= st.closeAt then hideCard(true) end end,
}

local function present(asked)
	RULES.over = asked == true
	if not CoachMod.Bring(paint(), RULES) then
		Mod.Kept.tip, Mod.Kept.say = nil, nil
		return false
	end
	reserve(true)
	CoachMod.Escape(card, true)
	return true
end

-- shows this tip on the card and marks it seen; false: there is no place for it now
local function showTip(tip, i, n, asked)
	if not (ui.win and tip) then return false end
	local kept = Mod.Kept
	kept.tip, kept.place, kept.of, kept.say = tip, i, n, nil
	if not present(asked) then return false end
	seenSet()[tip.id] = true
	local d = db()
	if type(d) == "table" then d.tipsPending = nil end
	st.current, st.last, st.closeAt = tip, tip, 0
	st.shown = true
	return true
end

-- a line on the card with no buttons (tips off, last tip), closing by itself
local function showLine(say, stay)
	if not ui.win then return false end
	Mod.Kept.tip, Mod.Kept.say = nil, say
	st.current = nil
	if not present(true) then return false end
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
	if tip then return showTip(tip, i, n, true) end
	st.last = nil
	return showLine("done", STAY.done)
end

function Mod.Never()
	Mod.SetOn(false)
	return showLine("off", STAY.off)
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- Turns login tips on or off. On, with every tip already seen: they start again from the first.
-- Off hides the card.
function Mod.SetOn(on)
	local d = db()
	if type(d) ~= "table" then return end
	on = on and true or false
	d.tipsOn = on
	if on then
		if allSeen() then d.tipsSeen = {} end
		-- the next open shows one (not this one, if the phone is open: Settings is in it)
		st.armed, d.tipsPending = true, true
		st.hold = ui.win and ui.win:IsShown() and true or false
	else
		d.tipsPending = nil
		st.armed = false
		hideCard(false)
	end
	W.Fire("SETTINGS", "tipsOn")
end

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

-- the Ride tab's Home (ShowNow, and a first open on another tab)
local function goHome(passive)
	if ui.settingsOpen and type(UI.CloseSettings) == "function" then call(UI.CloseSettings, true) end
	if ui.tab ~= "Ride" then call(UI.SelectTab, "Ride") end
	if ui.screen ~= "home" then call(UI.Show, "home", nil, passive) end
end

-- /wuber tips (and the layout sweep): the next unseen tip now, opening the phone on Home.
-- id: a given tip instead (the sweep shows Mod.Longest()). Returns true when the card shows,
-- else false and why ("ride", "combat", "coach", "none").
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
	st.armed = false
	st.hold = false
	if not (ui.win and ui.win:IsShown()) then call(UI.Toggle, true) end
	goHome()
	-- the first open's splash: the tip waits for it (PAGE)
	if ui.splashing or (ui.splash and not ui.splashed) then
		st.waiting = { tip = tip, i = i, n = n }
		return true
	end
	if not showTip(tip, i, n, true) then return false, "room" end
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

---------------------------------------------------------------------------
-- When
---------------------------------------------------------------------------

local function frontDoorUp()
	local f = rawget(_G, "WuberFrontDoorCard")
	return type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() and true or false
end

local function maybeShow()
	if st.waiting and homeReady() then
		local w = st.waiting
		st.waiting = nil
		showTip(w.tip, w.i, w.n, true)
		return
	end
	if card and card:IsShown() and not homeReady() then hideCard(false) end
	-- the first look after an open (the splash and coach marks done): the only time it moves screens
	-- (only the first open's own look: Settings up, or any later look, cancels the move)
	local first = st.fresh and windowReady()
	if first then st.fresh = false end
	if st.fresh and ui.settingsOpen then st.fresh = false end
	-- the splash on another tab may end without a PAGE: look again shortly
	if st.fresh and ui.splashing and ui.win and ui.win:IsShown() then W.After(0.5, maybeShow) end
	if not st.armed or st.hold or not Mod.IsOn() then return end
	local d = db()
	if not (type(d) == "table" and d.coach == true) then return end
	if rideActive() then return end
	-- the common rules for opening by itself (UI.MayOpen: combat, a cinematic, just logged in, another card or the
	-- guide up): the tip stays armed and looks again each second while the phone is open.
	-- Also wait for the first-open front-door card (rank 5 < tip's rank 4 in UI.MayOpen) so the two never overlap.
	if not UI.MayOpen("tip") or frontDoorUp() or CoachMod.Busy() then
		-- (the first open's move to Home is kept for the retry: a gate that is only shut for now, like the seconds
		-- after login, must not use it up, or a first open on another tab never gets its tip)
		if first then st.fresh = true end
		if not st.retry and ui.win and ui.win:IsShown() then
			st.retry = true
			W.After(1, function() st.retry = false Mod.MaybeShow() end)
		end
		return
	end
	-- (from another tab only: a booking screen the player was sent to stays; the tip waits for Home)
	-- (HR-1) unless the player asked for Drive itself (/wuber drive, the minimap's Drive click): it stays on Drive
	-- and the tip comes at the next open
	local asked = st.driveAsked
	if first then st.driveAsked = false end
	if first and not homeReady() and ui.tab ~= "Ride" and not asked then goHome(true) end
	if not homeReady() then return end
	st.armed = false
	local tip, i, n = pickNext()
	if not tip then d.tipsPending = nil return end
	-- (no place beside the window, a wide one on a small screen: the same tip at the next open)
	if not showTip(tip, i, n) then st.armed, st.hold = true, true end
end
Mod.MaybeShow = maybeShow

-- /wuber why: nil while the card shows or nothing hides it, else one line naming the first rule that
-- keeps it hidden (maybeShow's rules, with OnLogin's two reasons for not being armed first). Read-only.
function Mod.Why()
	if card and card:IsShown() then return nil end
	if st.waiting then return nil end -- it shows once the splash has gone
	if not Mod.IsOn() then return W.L["Login tip: off in Settings (Riding, Tips)."] end
	local d = db()
	if not (type(d) == "table" and d.coach == true) then return W.L["Login tip: waits until the first-open guide has run."] end
	local list = Mod.Eligible()
	local seen = type(d.tipsSeen) == "table" and d.tipsSeen or {}
	local left = false
	for _, tip in ipairs(list) do
		if not seen[tip.id] then left = true break end
	end
	if #list > 0 and not left then return W.L["Login tip: you have seen every tip."] end
	if not st.armed and st.reloaded and not st.shown then
		return W.L["Login tip: one shows when you log in, not again after a /reload. /wuber tips shows one now."]
	end
	if not st.armed then return W.L["Login tip: already shown this login. /wuber tips shows it again."] end
	if st.hold then return W.L["Login tip: shows the next time you open Wuber."] end
	local okGate, gate = UI.MayOpen("tip")
	if gate == "combat" then return W.L["Login tip: not in combat."] end
	if gate == "cinematic" then return W.L["Login tip: not during a cinematic."] end
	if CoachMod.Busy() then return W.L["Login tip: not during a ride."] end
	if not homeReady() then return W.L["Login tip: it shows on the Ride tab's first screen."] end
	if gate == "login" then return W.L["Login tip: shows a few seconds after login."] end
	if not okGate then return W.L["Login tip: waits for the card or guide on screen to close."] end
	return nil
end

local function hookTabButtons()
	-- a tab button click cancels the first-open move to Home: the player just chose a tab
	for _, tab in ipairs(type(ui.tabs) == "table" and ui.tabs or {}) do
		local b = tab.button
		if b and not b.wuberLoginTipHooked and type(b.HookScript) == "function" then
			b.wuberLoginTipHooked = true
			b:HookScript("OnClick", function() st.fresh = false end)
		end
	end
end

local function hookWindow()
	local win = ui.win
	if st.hooked or not win or type(win.HookScript) ~= "function" then return end
	st.hooked = true
	win:HookScript("OnShow", function()
		hookTabButtons()
		st.fresh, st.hold = true, false
		W.After(0.8, maybeShow)
	end)
	win:HookScript("OnHide", function()
		st.waiting, st.fresh, st.driveAsked = nil, false, false
		unspot()
		if card and card:IsShown() then hideCard(false) end
	end)
	hookTabButtons()
end

W.OnLogin(function()
	-- the coach marks were done before this login (tips start from the next one)
	st.armed = not W.freshInstall and type(W.db) == "table" and W.db.coach == true and W.db.tipsOn ~= false
	hookWindow()
end)

-- isReloadingUi true: a /reload, no tip (the first loading screen only; later ones are zone changes)
W.On("PLAYER_ENTERING_WORLD", function(_, isReloadingUi)
	if st.seenWorld then return end
	st.seenWorld = true
	local d = db()
	if type(d) ~= "table" then return end
	-- a /reload keeps a login's tip that never showed (tipsPending); a login saves it until one shows
	if W.Plain(isReloadingUi) == true then
		st.armed = st.armed and d.tipsPending == true
		st.reloaded = true -- (why: not armed because of the /reload)
	else
		d.tipsPending = st.armed or nil
	end
end)

-- the game closes it (combat starts, a ride begins): hidden, and NOT seen: the tip is unmarked and armed again, so
-- the same tip comes back when the rules allow. Only the player's own click (Show me, Next tip, the x, Don't show
-- again, closing the phone or leaving Home) leaves it seen.
local function gameHid(why)
	if not (card and card.open) then return end
	local tip = st.current
	hideCard(false)
	if not tip then return end
	seenSet()[tip.id] = nil
	st.armed = Mod.IsOn()
	st.hold = why == "window" -- (there is no room beside the window now: at the next open)
	local d = db()
	if type(d) == "table" and st.armed then d.tipsPending = true end
	W.After(1, function() Mod.MaybeShow() end)
end
Mod.gameHid = gameHid
W.On("PLAYER_REGEN_DISABLED", function() gameHid("combat") end)
-- a cinematic closes it too (UI.GameClosed): not seen, and it comes back when UI.MayOpen says so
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
	W.After(0.3, function() ringGone() maybeShow() end)
end)

Mod.state = st -- tests read it (armed, current)
