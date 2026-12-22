-- Module: UI.Coach
-- Purpose: First-open coach marks (UI.COACH, UI.CoachStep, UI.ReplayCoach, UI.EndCoach).
-- API: UI.COACH, UI.EndCoach, UI.ReplayCoach, UI.CoachStep, UI.MaybeCoach, Mod.Why, UI.MaybeSize, UI.SizeCard, UI.EndSize
--   (2.9.0) the size card (WuberSizeCard): "How big should Wuber be?" once per account, beside the window
--   Why(): nil, or the line /wuber why prints while the guide is held back ("First-open guide: ..."); read-only.
-- Internals: maybeCoach, stopCoachForNow
-- Uses: UI.Kit, UI.Window
-- Later: UI.Fold (Apply, when the tips start or stop); the guide waits while UI.Tips' card shows (the frame WuberTipCard, read by its name).
--   The common rules for opening by itself (combat, a cinematic, the first seconds after login, another self-opening
--   thing up) are UI.MayOpen("coach") (UI.Kit); its own rules are Home in the Ride tab and no ride.
-- Events: listens (none); fires SETTINGS; (2.9.0, the size card) listens Listen PAGE, Listen MAYOPEN_CLOSED, Listen WINDOW_DRAG, login
-- Standalone: no
-- Test: tests/v24/f3_l_coach_test.lua
-- From: UI.lua 4354-4522 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Coach", { "UI.Kit", "UI.Window" })
local KitMod = W.Mod("UI.Kit")
local WindowMod = W.Mod("UI.Window")
local N = KitMod.N
local WIN_W = KitMod.WIN_W
local call = KitMod.call
local rideActive = KitMod.rideActive
local safeScript = KitMod.safeScript
local ui = KitMod.ui
local screens = WindowMod.screens
local T = W.Theme
local function wrapH(n, size) return n * T.DrawnSize(size) + (n - 1) * T.Spacing(size) end -- n wrapped lines, spacing between them
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- First-open coach marks: five short tips inside the window (finding, paying, driving),
-- skippable; done only on "Got it" or "Skip tips" (review #22), Settings > Replay tips again
---------------------------------------------------------------------------

local COACH = W.LWords(function() return {
	{ icon = "search", title = W.L["Where to?"], text = W.L["Type a place, like Undercity. Only drivers who match are listed."],
		target = function() return screens.home and screens.home.search end },
	{ icon = "wheel", title = W.L["Pick a driver"], text = W.L["Click a card to see the fare, then Request summon."],
		target = function() return screens.home and screens.home.header end },
	{ icon = "coin", title = W.L["Pay when you land"], text = W.L["Nothing up front. After the summon your driver opens a trade. Type the fare in the gold box and click Trade."],
		target = function() return screens.home and screens.home.clip end },
	{ icon = "summon", title = W.L["Sell summons too"], text = W.L["Warlocks and their friends can sell summons from the Drive tab."],
		target = function()
			for _, tab in ipairs(ui.tabs) do if tab.name == "Drive" then return tab.button end end
			return nil
		end },
	{ icon = "gear", title = W.L["Your trips and settings"], text = W.L["Trips keeps your rides. The cog has every option; hover for tips."],
		target = function() return ui.gear end },
} end)
UI.COACH = COACH

-- What each card shows by (Mod.Data). Settings and the ride are asked for each time, not kept.
--   guide  step (which of UI.COACH), place and of ("Tip 2 of 5": only the steps whose thing is on the screen count)
--   door   lock (true: the words for a Warlock)
--   size   picked (true once a size was clicked: closing the window then counts as Done)
Mod.Kept = { guide = { view = "guide", step = 1, place = 1, of = 1 }, door = { view = "door" }, size = { view = "size" } }

-- set by the drawing below. away(view) puts a card off the screen, sizeMoved() is told that a click has changed the window's size.
local away, sizeMoved

-- [data]

local ENDS = { ".", "?", "!", "\227\128\130", "\239\188\159", "\239\188\129" } -- (the last three: the wide ones of the Chinese files)

-- Mod.Divide(text) -> its first sentence, the rest: the large line of a card and the quiet one under it. A full stop at the end of the
-- large one goes. A text of one sentence comes back whole.
function Mod.Divide(text)
	local first, last
	for _, mark in ipairs(ENDS) do
		local from, to = text:find(mark, 1, true)
		-- (a mark of our own letters ends a sentence only before a space, and "..." never does)
		while from and #mark == 1 and (text:sub(to + 1, to + 1) ~= " " or text:sub(from - 1, from - 1) == ".") do
			from, to = text:find(mark, to + 1, true)
		end
		if from and (not first or from < first) then first, last = from, to end
	end
	local rest = first and text:sub(last + 1):match("^%s*(.+)$")
	if not rest then return text end
	local stop = text:sub(first, last)
	return text:sub(1, (stop == "." or stop == ENDS[4]) and first - 1 or last), rest
end

-- does this player drive, or summon for a driver?
local function drivesToo()
	if type(W.IsWarlock) == "function" and call(W.IsWarlock) == true then return true end
	local DR = W.Drive
	local role = type(DR) == "table" and type(DR.Role) == "function" and call(DR.Role) or nil
	return role == "driver" or role == "helper"
end

local view = {}

-- Mod.Data(arg, out) -> out: icon, step (the small line above), title (the large one), line (the quiet one) and the buttons main and
-- quiet. The size card also has sizes and size (the choices and the one it is), and for a driver driveLine, driveSizes and driveSize.
-- arg: one of Mod.Kept.
local FIELDS = { "icon", "step", "title", "line", "main", "quiet", "sizes", "size", "driveLine", "driveSizes", "driveSize" }
function Mod.Data(arg, out)
	out = out or {}
	for _, name in ipairs(FIELDS) do out[name] = nil end
	out.view = arg.view
	view[arg.view](arg, out)
	return out
end

function view.guide(arg, out)
	local tip = UI.COACH[arg.step]
	out.icon, out.title, out.line = tip.icon, tip.title, tip.text
	out.step = W.Lf("Tip %s of %s", arg.place, arg.of)
	local nextTip, skipTip = W.L["Show the next tip."], W.L["Hide these tips. Settings > Riding > Tips > Replay shows them again."]
	if arg.place >= arg.of then
		out.main = { label = W.L["Got it"], act = "next", arg = arg.step, style = "primary" }
	else
		out.main = { label = W.L["Next"], act = "next", arg = arg.step, style = "primary", tipTitle = W.L["Next tip"], tip = nextTip }
		out.quiet = { label = W.L["Skip tips"], act = "skip", style = "dark", tip = skipTip }
	end
end

function view.door(arg, out)
	if arg.lock then
		out.title, out.line = Mod.Divide(W.L["Riders pay for summons. Wuber finds them for you: in the app, in whispers and in public chat. You press one big button."])
		out.main = { label = W.L["See what it takes"], act = "door", arg = "lock", style = "primary" }
		out.quiet = { label = W.L["Later"], act = "doorLater", style = "dark" }
	else
		out.title, out.line = Mod.Divide(W.L["Have a Warlock friend? You can run the service together"])
		out.main = { label = W.L["Show me"], act = "door", arg = "friend", style = "primary" }
		out.quiet = { label = W.L["No thanks"], act = "doorLater", style = "dark" }
	end
end

function view.size(_, out)
	local fitTip, buttonTip = W.L["A size made for your screen by itself."], W.L["The big button's own size."]
	local doneTip = W.L["Keeps this size. You can change it any time in Settings, This window."]
	out.title = W.L["How big should Wuber be?"]
	out.line = W.L["Click a size: the window changes at once. You can change it any time in Settings, This window."]
	out.sizes = {
		{ value = "small", label = W.L["Small"] },
		{ value = "medium", label = W.L["Medium"] },
		{ value = "large", label = W.L["Large"] },
		{ value = "fit", label = W.L["Fit my screen"], tip = fitTip },
	}
	out.size = UI.SizeChoice and UI.SizeChoice() or "fit"
	if drivesToo() then
		out.driveLine = W.L["Driving window: the console under your big button."]
		out.driveSizes = {
			{ value = "small", label = W.L["Small"] },
			{ value = "medium", label = W.L["Medium"], tip = buttonTip },
			{ value = "large", label = W.L["Large"] },
		}
		out.driveSize = UI.DriveSizeChoice and UI.DriveSizeChoice() or "medium"
	end
	out.main = { label = W.L["Done"], act = "sizeDone", style = "primary", tip = doneTip }
end

-- [acts]

-- Nothing here asks for a ride, pays or posts.
Mod.Acts = {}

-- Next (or Got it) under the step that was shown. The second half of a double click does not turn the page that has just come.
Mod.TWICE = 0.25
function Mod.Acts.next(step)
	local kept, at = Mod.Kept.guide, GetTime()
	if step ~= kept.step or (kept.turned and at - kept.turned < Mod.TWICE) then return true end
	kept.turned = at
	if step >= #UI.COACH then UI.EndCoach() else UI.CoachStep(step + 1) end
	return true
end

function Mod.Acts.skip()
	UI.EndCoach()
	return true
end

-- the front door: See what it takes (a Warlock) or Show me (a Warlock's friend, who gets the Drive tab with it)
function Mod.Acts.door(who)
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if c then c.frontDoor = true end
	if who ~= "lock" then
		if c then c.driveTab = true end
		if type(WindowMod.syncTabs) == "function" then call(WindowMod.syncTabs) end
	end
	away("door")
	UI.Show("drive")
	return true
end

function Mod.Acts.doorLater()
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if c then c.frontDoor = true end
	away("door")
	UI.Refresh(true)
	return true
end

function Mod.Acts.size(value)
	Mod.Kept.size.picked = true
	if UI.SetSize then UI.SetSize(value) end
	sizeMoved()
	return true
end

function Mod.Acts.driveSize(value)
	Mod.Kept.size.picked = true
	if UI.SetDriveSize then UI.SetDriveSize(value) end
	return true
end

function Mod.Acts.sizeDone()
	UI.EndSize()
	return true
end

-- [end]

local COACH_W, COACH_H = WIN_W - 24, 126
-- (v2.4 fix 3, stage B) the mark's height follows its words: 126 holds a one-line title and two lines of text;
-- each line more (a longer title wrapping, a third line of text) makes the card taller, never cuts or shrinks
local COACH_TITLE_LINE = 18 -- a 14 px title line (COACH_H holds two lines of the text: wrapH(2, "sub"); a third adds one more line)

-- a card of the coach takes the mouse: a click between its buttons never falls through to the world behind it
local function takesMouse(fr) fr:EnableMouse(true) end

local function buildCoach()
	-- inside the window (never off the screen's edge), over everything in it
	local b = CreateFrame("Frame", nil, ui.win)
	b:SetSize(COACH_W, COACH_H)
	b:SetFrameStrata(ui.strata or "HIGH") -- (run 1, item 2) the window's strata, never over another page
	b:SetFrameLevel(ui.win:GetFrameLevel() + 90)
	b:SetClampedToScreen(true)
	takesMouse(b)
	b.card = T.Card(b, COACH_W, COACH_H, { colour = { 0.09, 0.08, 0.17, 1 }, radius = 16, border = "accent", solid = true })
	b.card:SetAllPoints(b)
	local host = b.card
	b.step = T.Text(host, "caption", "glow", "LEFT", "bold")
	b.step:SetPoint("TOPLEFT", b, "TOPLEFT", 16, -14)
	b.title = T.Text(host, "body", "white", "LEFT", "bold")
	b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 16, -30)
	b.title:SetWidth(COACH_W - 32)
	Try(b.title, "SetWordWrap", true)
	b.text = T.Text(host, "sub", "muted", "LEFT", "regular")
	b.text:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -5)
	b.text:SetWidth(COACH_W - 32)
	Try(b.text, "SetWordWrap", true)
	Try(b.text, "SetMaxLines", 0)
	-- (text fit) as wide as the longer of its two words needs (the game's measure, the client's font too), 84 at least
	local nextW = 84
	for _, word in ipairs({ W.L["Next"], W.L["Got it"] }) do
		nextW = math.max(nextW, math.min(120, math.ceil(N((T.FitWidth(nil, word, "sub", "medium"))) or 0) + 28))
	end
	b.next = T.Pill(host, W.L["Next"], "primary", nextW, 28)
	b.next:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -12, 10)
	b.skip = T.Pill(host, W.L["Skip tips"], "ghost", 90, 28)
	b.skip:SetPoint("RIGHT", b.next, "LEFT", -4, 0)
	b.skip.label:SetTextColor(T.RGB("muted"))
	-- (text fit) Next grows to hold the longest words it shows (Spanish "Siguiente", German "Verstanden"), 84 px at least: its box
	-- keeps it whole whenever the label changes (Next / Got it), and the Skip tips pill beside it follows its edge
	T.Box(b.next.label, b.next, { min = 84, max = 120, pad = 28, flow = true })
	T.Reserve(b.next, { W.L["Next"], W.L["Got it"] })
	-- (text fit) Skip tips ("Tipps überspringen" was cut to "Tipps üb..."): its box grows it to the left, at most to what
	-- Next leaves on the card's bottom row (12 in from each edge, 4 between them); 90 px at least
	T.Box(b.skip.label, b.skip, { min = 90, pad = 28, max = COACH_W - 24 - 4 - (N(b.next:GetWidth()) or 84) })
	safeScript(b.next, "OnClick", function()
		UI.Act(Mod, "next", Mod.Kept.guide.step)
	end)
	safeScript(b.skip, "OnClick", function() UI.Act(Mod, "skip") end)
	T.Tip(b.next, W.L["Next tip"], W.L["Show the next tip."])
	T.Tip(b.skip, W.L["Skip tips"], W.L["Hide these tips. Settings > Riding > Tips > Replay shows them again."])
	-- the thin violet outline round the thing a tip is about (never takes the mouse; design 1: flat, no glow)
	b.ring = CreateFrame("Frame", nil, ui.win)
	b.ring:SetFrameStrata(ui.strata or "HIGH")
	b.ring:SetFrameLevel(ui.win:GetFrameLevel() + 89)
	b.ring:EnableMouse(false)
	b.ring.edge = T.Outline(b.ring, "glow", 2)
	b.ring.ag = b.ring:CreateAnimationGroup()
	b.ring.ag:SetLooping("BOUNCE")
	local a = b.ring.ag:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.35)
	a:SetDuration(0.8)
	b.ring:Hide()
	b:Hide()
	return b
end

-- hides the tips; done = they were read or skipped (W.db.coach), else they come back
local function refold()
	-- the window folds while the tips run and may open out again after (UI.Fold loads later)
	if UI.Fold and type(UI.Fold.Apply) == "function" then W.Safe("fold", UI.Fold.Apply) end
end

local function hideCoach(done)
	ui.coaching = false
	refold()
	if done and W.db then
		W.db.coach = true
		ui.coachStep = nil
		W.Fire("SETTINGS", "coach")
	end
	local b = ui.coach
	if b then
		b.ring.ag:Stop()
		b.ring:Hide()
		if done then A.FadeOut(b, 0.2) else b:Hide() end
	end
end

function UI.EndCoach() hideCoach(true) end

-- Settings > Replay tips: the tips again from the first, on Home
function UI.ReplayCoach()
	if W.db then W.db.coach = false end
	ui.coachTried, ui.coachStep = false, nil
	ui.homeList = true
	hideCoach(false)
	if type(UI.CloseSettings) == "function" and ui.settingsOpen then call(UI.CloseSettings, true) end
	if ui.tab ~= "Ride" then call(UI.SelectTab, "Ride") end
	UI.Show("home")
	UI.Refresh(true)
end

function UI.CoachStep(i)
	local b = ui.coach
	local tip = COACH[i]
	local win = ui.win
	if not (b and tip and win and win:IsShown()) then
		hideCoach(false)
		return
	end
	if ui.screen == "home" and not ui.homeList then
		ui.homeList = true
		if type(UI.RefreshNow) == "function" then UI.RefreshNow() else UI.Refresh(true) end
	end
	if not ui.coachBarHooked then
		ui.coachBarHooked = true
		UI.OnBarSync(function()
			if ui.coaching and ui.coach and ui.coach:IsShown() then UI.CoachStep(ui.coachStep or 1) end
		end)
	end
	local target = tip.target()
	if not (target and target:IsVisible()) then
		-- nothing to point at (e.g. no Drive tab): the next tip, or the end
		if i < #COACH then return UI.CoachStep(i + 1) end
		UI.EndCoach()
		return
	end
	local pos, total = 0, 0
	for k = 1, #COACH do
		local t = COACH[k].target()
		if t and t:IsVisible() then
			total = total + 1
			if k <= i then pos = total end
		end
	end
	ui.coachStep = i
	local kept = Mod.Kept.guide
	kept.step, kept.place, kept.of = i, pos, total
	local d = Mod.Data(kept)
	b.step:SetText(d.step)
	b.title:SetText(d.title)
	b.text:SetText(d.line)
	b.next:SetLabel(d.main.label)
	local tl = T.ParaLines(tip.title, "body", "bold", COACH_W - 32)
	local xl = T.ParaLines(tip.text, T.SIZE.sub, "regular", COACH_W - 32)
	local texth = wrapH(xl, "sub") -- (design 3) n lines of the text's own size and spacing
	local h = COACH_H + (tl - 1) * math.max(COACH_TITLE_LINE, wrapH(2, "body") - T.DrawnSize("body")) + math.max(0, texth - wrapH(2, "sub"))
	b:SetHeight(h)
	-- inside the window: at the bottom when the target is in the top half, else at the top. (design 2) The tabs are
	-- a bar at the bottom and the window's buttons (fold, cog, x) lie over the top: the bubble rests 8 above the tab
	-- bar (the tabs stay free, and tip 4 points at one) or 8 under the buttons (tip 5 points at the cog)
	local wt, wb = N(win:GetTop()) or KitMod.WinH(), N(win:GetBottom()) or 0
	local _, ty = target:GetCenter()
	ty = N(ty) or wt
	b:ClearAllPoints()
	if ty > (wt + wb) / 2 then
		b:SetPoint("BOTTOM", win, "BOTTOMLEFT", WIN_W / 2, UI.TabBottom() + 8) -- the primary pane's centre
	else
		b:SetPoint("TOP", win, "TOPLEFT", WIN_W / 2, -((N(UI.HEAD_ROW) or 44) + 8))
	end
	-- the window may have been raised (over the world map) since the marks were built
	b:SetFrameStrata(ui.strata or "HIGH")
	b.ring:SetFrameStrata(ui.strata or "HIGH")
	b.ring:ClearAllPoints()
	b.ring:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
	b.ring:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
	b.ring:Show()
	if not T.ReduceMotion() then b.ring.ag:Play() end -- Reduce motion: the outline stands still, lit
	if not b:IsShown() then A.Pop(b, 0.3) end
	b:Show()
end

-- the login tip card is up (Help > Show a tip before the guide has run): the guide waits for a later look
local function tipUp()
	-- (the frame by its name: asking UI.Tips for its card would build it on every first look)
	local c = rawget(_G, "WuberTipCard")
	return type(c) == "table" and type(c.IsShown) == "function" and c:IsShown() and true or false
end

local maybeCoachAgain -- (maybeCoach, for its own timer)

-- Starts the tips on the first open (and after an interruption: where they were): Home, no
-- ride, nothing else on top (not the login tip card either).
local function maybeCoach()
	if ui.coaching or ui.coachTried or not W.db or W.db.coach == true then return end
	local win = ui.win
	if not (win and win:IsShown()) or ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" then return end
	if rideActive() then return end
	if not UI.MayOpen("coach") then
		-- held by a common rule (combat, a cinematic, just logged in, the tip card): one look again shortly
		if not ui.coachRetry then
			ui.coachRetry = true
			W.After(1, function() ui.coachRetry = false maybeCoachAgain() end)
		end
		return
	end
	ui.coachTried = true
	ui.coaching = true
	if not ui.homeList then
		ui.homeList = true
		UI.Refresh(true)
	end
	refold()
	-- a token: a timer from an earlier queueing (left Home, came back) must not start the tips
	ui.coachToken = (ui.coachToken or 0) + 1
	local token = ui.coachToken
	W.After(0.6, function()
		if not ui.coaching or ui.coachToken ~= token then return end
		if ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" or rideActive() or not UI.MayOpen("coach") then
			ui.coaching, ui.coachTried = false, false
			refold()
			return
		end
		ui.coach = ui.coach or buildCoach()
		UI.CoachStep(ui.coachStep or 1)
	end)
end
UI.MaybeCoach = maybeCoach
maybeCoachAgain = function() UI.MaybeCoach() end

local function stopCoachForNow()
	if not ui.coaching then return end
	-- a ride, another tab or screen, or closing the window: hidden for now, never "done"
	-- (only Got it / Skip tips are); they come back on Home where they were
	hideCoach(false)
	ui.coachTried = false
end

-- a cinematic closes the guide too (UI.GameClosed): stopped for now, never "done", and it starts again where it was when the rules allow
W.Listen("MAYOPEN_CLOSED", function(reason)
	if reason ~= "cinematic" or not ui.coaching then return end
	stopCoachForNow()
	UI.WhenMayOpen("coach", function() UI.MaybeCoach() end, { key = "coach", every = 1, max = 600 })
end)

-- the common rules' lines (UI.MayOpen's reasons)
local GATE_WHY = W.LWords(function() return {
	combat = W.L["First-open guide: not in combat."],
	cinematic = W.L["First-open guide: not during a cinematic."],
	login = W.L["First-open guide: shows a few seconds after login."],
	other = W.L["First-open guide: waits for the card on screen to close."],
} end)

-- /wuber why: nil while the guide shows, once it is done (Got it or Skip tips), or when no rule
-- holds it back; else one line naming the first of maybeCoach's rules that does. Read-only.
function Mod.Why()
	if ui.coaching or not W.db or W.db.coach == true then return nil end
	if ui.coachTried then return W.L["First-open guide: stopped for this session. The Replay button on the Login tips row of Settings, Riding, starts it again."] end
	local win = ui.win
	if not (win and win:IsShown()) then return W.L["First-open guide: it shows when you open Wuber."] end
	if ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" then
		return W.L["First-open guide: it shows on the Ride tab's first screen."]
	end
	if rideActive() then return W.L["First-open guide: not during a ride."] end
	if tipUp() then return W.L["First-open guide: waiting for the tip card to close."] end
	local okGate, gate = UI.MayOpen("coach")
	if not okGate then return GATE_WHY[gate] end
	return nil
end

---------------------------------------------------------------------------
-- First-open front-door cards (once per character): Warlocks see why riders pay;
-- other classes are offered the Drive tab to run a service with a Warlock friend.
---------------------------------------------------------------------------

local function placeFrontDoor(c)
	local win = ui.win
	if not (c and win) then return end
	c:ClearAllPoints()
	c:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
	c:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 0, UI.TabBottom())
	c:SetWidth(WIN_W)
	c:SetFrameStrata(ui.strata or "HIGH")
	c:SetFrameLevel(win:GetFrameLevel() + 20)
end

local function buildFrontDoor()
	local b = CreateFrame("Frame", "WuberFrontDoorCard", ui.win)
	b:SetFrameStrata(ui.strata or "HIGH")
	b:SetSize(WIN_W, KitMod.WinH())
	local sh = T.Sheet(b, 210, "")
	b.sheet = sh
	sh.card.topPad = 24
	sh.card.layFoot()
	b.text = T.Para(sh.body, "sub", "white", WIN_W - 64, "regular")
	b.text:SetPoint("TOPLEFT", sh.body, "TOPLEFT", 4, 0)
	b.go = sh:MainButton(W.L["See what it takes"], function() UI.Act(Mod, "door", b.isLock and "lock" or "friend") end)
	b.skip = sh:Link(W.L["Later"], function() UI.Act(Mod, "doorLater") end)
	sh:HookScript("OnHide", function() b:Hide() end)
	b:Hide()
	return b
end

local function stopFrontDoorForNow()
	local b = ui.frontDoor
	if not b then return end
	if b.sheet and b.sheet.open then b.sheet:Close(true) end
	if b:IsShown() then b:Hide() end
	ui.frontDoorTried = false
end

local function maybeFrontDoor()
	if ui.frontDoorTried or not W.db or W.db.coach ~= true then return end
	local win = ui.win
	if not (win and win:IsShown()) or ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" then return end
	if rideActive() or ui.coaching then return end
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if type(c) ~= "table" or c.frontDoor == true then return end
	local isLock = call(W.IsWarlock) == true
	if isLock then
		if c.welcomed == true or c.wizard == true then return end
		if type(W.Drive) == "table" and type(W.Drive.IsOpen) == "function" and call(W.Drive.IsOpen) == true then return end
	else
		if c.driveTab == true then return end
		if type(W.Drive) == "table" and type(W.Drive.Role) == "function" and call(W.Drive.Role) ~= nil then return end
	end
	if not UI.MayOpen("frontDoor") then
		if not ui.frontDoorRetry then
			ui.frontDoorRetry = true
			UI.WhenMayOpen("frontDoor", function()
				ui.frontDoorRetry = false
				maybeFrontDoor()
			end, { key = "frontDoor", every = 1, max = 120 })
		end
		return
	end
	ui.frontDoorTried = true
	ui.frontDoor = ui.frontDoor or buildFrontDoor()
	local b = ui.frontDoor
	b.isLock = isLock
	Mod.Kept.door.lock = isLock
	local d = Mod.Data(Mod.Kept.door)
	local texth = b.text:SetPara(d.title .. (isLock and ". " or " ") .. (d.line or ""))
	b.go:SetLabel(d.main.label)
	b.skip:SetLabel(d.quiet.label)
	texth = texth or wrapH(1, "sub")
	b.sheet.card:SetHeight(24 + texth + 20 + (b.sheet.card.footH or 96))
	placeFrontDoor(b)
	b.sheet:Open()
	b:Show()
end

W.Listen("MAYOPEN_CLOSED", function()
	local b = ui.frontDoor
	if not (b and b:IsShown()) then return end
	stopFrontDoorForNow()
	if not ui.frontDoorRetry then
		ui.frontDoorRetry = true
		W.After(1, function()
			UI.WhenMayOpen("frontDoor", function()
				ui.frontDoorRetry = false
				maybeFrontDoor()
			end, { key = "frontDoor", every = 1, max = 600 })
		end)
	end
end)

-- (2.8.2) a Wuber Eats offer or order went live while a first-session card is up: it goes away for now (never "done")
-- and comes back once nothing is live (UI.MayOpen holds both while UI.EatsLive())
W.Listen("EATS", function(what)
	if what ~= "offer" and what ~= "order" and what ~= "accepted" then return end
	if not (type(UI.EatsLive) == "function" and UI.EatsLive()) then return end
	if ui.coaching then
		stopCoachForNow()
		UI.WhenMayOpen("coach", function() UI.MaybeCoach() end, { key = "coach", every = 1, max = 3600 })
	end
	local b = ui.frontDoor
	if b and b:IsShown() then
		stopFrontDoorForNow()
		if not ui.frontDoorRetry then
			ui.frontDoorRetry = true
			UI.WhenMayOpen("frontDoor", function()
				ui.frontDoorRetry = false
				maybeFrontDoor()
			end, { key = "frontDoor", every = 1, max = 3600 })
		end
	end
end)

---------------------------------------------------------------------------
-- (2.9.0) The size card: "How big should Wuber be?", once per account (W.db.sizeAsked), on the first open and, once,
-- for players set up before 2.9.0. It stands beside the window, never over it: the window itself is the preview.
-- Small / Medium / Large / Fit my screen apply at once (UI.SetSize); a Warlock (or a crew member) picks the driving
-- window's size too (UI.SetDriveSize). Done or the x end it for good, and so does closing the window after a pick; a
-- fight, a cinematic, a ride or closing the window put it away for now (the next open brings it back). It never holds
-- a ride up and is last in line (UI.MayOpen("size"), rank 13): it waits for every other card and for the first-open
-- guide, and steps aside (comes back later) when one of them comes while it shows. It keeps off the big button.
---------------------------------------------------------------------------

local SIZE = { w = 320, pad = 14, gap = 16, look = 1 }

-- the Settings rows' segmented control (labels sized by their words), else the plain one
local function sizeSeg(parent, choices, value, onChange, width)
	local R = W.Mod("UI.Settings.Rows")
	if type(R) == "table" and type(R.segmented) == "function" then
		return R.segmented(parent, choices, value, onChange, width, 30, { byLabel = true, pad = 6, stackIfTight = true })
	end
	return T.Segmented(parent, choices, value, onChange, width, 30, { byLabel = true, pad = 6, stackIfTight = true })
end

-- the big button, its console, the minimap, the action bars and party frames where they show: { left, right, bottom, top }
-- in UIParent units
local function buttonBoxes(ue)
	local out = {}
	for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "Minimap" }) do
		local g = rawget(_G, name)
		if type(g) == "table" and W.Plain(Try(g, "IsVisible")) == true then
			local l, r, b, t, e = N(Try(g, "GetLeft")), N(Try(g, "GetRight")), N(Try(g, "GetBottom")), N(Try(g, "GetTop")), N(Try(g, "GetEffectiveScale"))
			if l and r and b and t and e then out[#out + 1] = { l * e / ue, r * e / ue, b * e / ue, t * e / ue } end
		end
	end
	-- and the game's bars and party frames, Daylight UI's too (UI.HudBoxes, the toasts' list)
	if type(UI.HudBoxes) == "function" then
		local okh, hud = pcall(UI.HudBoxes)
		if okh and type(hud) == "table" then for _, bx in ipairs(hud) do out[#out + 1] = bx end end
	end
	return out
end

-- beside the window: right of the handset, else left of it (at its top, else at its bottom), else at the top or the
-- bottom of the screen: the spot that covers least, the window first of all, then all of buttonBoxes; in UIParent units
local function placeSize(f)
	local win = ui.win
	local ue, we = N(Try(UIParent, "GetEffectiveScale")), win and N(Try(win, "GetEffectiveScale"))
	local sw, sh = T.ScreenSize()
	sw, sh = sw or 0, sh or 0
	local l, r, t, b = win and N(Try(win, "GetLeft")), win and N(Try(win, "GetRight")), win and N(Try(win, "GetTop")), win and N(Try(win, "GetBottom"))
	local h = N(f.cardH) or 200
	local spots, winBox = {}, nil
	if l and r and t and b and ue and we and ue > 0 then
		local k = we / ue
		local edge = ((N((UI.PHONE or {}).bezel) or 0) * k) + SIZE.gap
		local top = math.min(sh - 8, (t + (N((UI.PHONE or {}).status) or 0)) * k)
		local low = math.max(h + 8, b * k + h)
		winBox = { l * k - edge + SIZE.gap, r * k + edge - SIZE.gap, b * k, top }
		for _, x in ipairs({ r * k + edge, l * k - edge - SIZE.w }) do
			if x >= 8 and x + SIZE.w <= sw - 8 then
				spots[#spots + 1] = { x, top }
				spots[#spots + 1] = { x, low }
			end
		end
	end
	spots[#spots + 1] = { (sw - SIZE.w) / 2, sh - 80 }
	spots[#spots + 1] = { (sw - SIZE.w) / 2, h + 120 }
	spots[#spots + 1] = { 8, sh - 80 }
	spots[#spots + 1] = { sw - SIZE.w - 8, sh - 80 }
	local boxes = (ue and ue > 0) and buttonBoxes(ue) or {}
	local function over(s, bx)
		local w = math.min(s[1] + SIZE.w, bx[2]) - math.max(s[1], bx[1])
		local hh = math.min(s[2], bx[4]) - math.max(s[2] - h, bx[3])
		return (w > 0 and hh > 0) and w * hh or 0
	end
	local pick, best = spots[1], math.huge
	for _, s in ipairs(spots) do
		local cost = winBox and over(s, winBox) * 100 or 0
		for _, bx in ipairs(boxes) do cost = cost + over(s, bx) end
		if cost < best then pick, best = s, cost end
		if cost == 0 then break end
	end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pick[1], pick[2])
end

-- a row of sizes is 30 high, more where it stacks its choices (a narrow card in a long language)
local function segH(s)
	local ok, _, h = pcall(s.GetSize, s)
	return (ok and N(h)) or 30
end

local function layoutSize(f)
	local w, pad = SIZE.w, SIZE.pad
	local d = Mod.Data(Mod.Kept.size)
	local y = 14
	local th = N(f.title:SetPara(d.title)) or 18
	f.title:ClearAllPoints()
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
	y = y + th + 4
	local lh = N(f.line:SetPara(d.line)) or 28
	f.line:ClearAllPoints()
	f.line:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
	y = y + lh + 10
	f.seg:ClearAllPoints()
	f.seg:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
	y = y + segH(f.seg) + 12
	f.driveOn = d.driveSizes ~= nil
	f.driveLine:SetShown(f.driveOn)
	f.driveSeg:SetShown(f.driveOn)
	if f.driveOn then
		local dh = N(f.driveLine:SetPara(d.driveLine)) or 18
		f.driveLine:ClearAllPoints()
		f.driveLine:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
		y = y + dh + 6
		f.driveSeg:ClearAllPoints()
		f.driveSeg:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
		y = y + segH(f.driveSeg) + 12
	end
	T.GrowPill(f.done)
	f.done:ClearAllPoints()
	f.done:SetPoint("TOPRIGHT", f, "TOPRIGHT", -pad, -y)
	y = y + 28 + 14
	f:SetSize(w, y)
	f.card:SetSize(w, y)
	f.cardH = y
	return y
end

local function hideSize(done)
	local f = ui.sizeCard
	if done and type(W.db) == "table" then W.db.sizeAsked = true end
	if not f then return end
	f.token = nil
	if f:IsShown() then f:Hide() end
	ui.sizeUp = false
end

local function buildSize()
	local w, pad = SIZE.w, SIZE.pad
	local d = Mod.Data(Mod.Kept.size)
	local f = CreateFrame("Frame", "WuberSizeCard", UIParent)
	f:SetSize(w, 200)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	takesMouse(f)
	f.card = T.Card(f, w, 200, { colour = "card", radius = 14, border = "accent", solid = true })
	f.card:SetAllPoints(f)
	f.title = T.Para(f.card, "body", "white", w - pad * 2 - 34, "bold") -- drawn by a T.Para line (wraps; the card grows)
	f.line = T.Para(f.card, "sub", "muted", w - pad * 2) -- drawn by a T.Para line (wraps; the card grows)
	f.driveLine = T.Para(f.card, "sub", "white", w - pad * 2, "medium") -- drawn by a T.Para line (wraps; the card grows)
	for _, fs in ipairs({ f.title, f.line, f.driveLine }) do Try(fs, "SetJustifyH", "LEFT") end -- (one edge for all the words)
	f.x = T.RoundButton(f.card, "close", 24, "card")
	f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -8)
	safeScript(f.x, "OnClick", function() hideSize(true) end)
	T.Tip(f.x, W.L["Close"], W.L["Keeps the size you have now. You can change it any time in Settings, This window."])
	f.seg = sizeSeg(f.card, d.sizes, d.size, function(v) UI.Act(Mod, "size", v) end, w - pad * 2)
	f.driveSeg = sizeSeg(f.card, { { value = "small", label = W.L["Small"] }, { value = "medium", label = W.L["Medium"], tip = W.L["The big button's own size."] }, { value = "large", label = W.L["Large"] } }, UI.DriveSizeChoice and UI.DriveSizeChoice() or "medium", function(v) UI.Act(Mod, "driveSize", v) end, w - pad * 2)
	f.done = T.Pill(f.card, d.main.label, "primary", 96, 28)
	safeScript(f.done, "OnClick", function() UI.Act(Mod, "sizeDone") end)
	T.Tip(f.done, W.L["Done"], W.L["Keeps this size. You can change it any time in Settings, This window."])
	f:Hide()
	return f
end

local maybeSizeAgain
local function sizeLater()
	if ui.sizeRetry then return end
	ui.sizeRetry = true
	W.After(SIZE.look, function()
		ui.sizeRetry = false
		maybeSizeAgain()
	end)
end

-- the card when it is due and the window is open; held back (a look again each second while the window is open) by the
-- first-open guide, the splash, a ride and the common rules
local function maybeSize()
	if ui.sizeUp or type(W.db) ~= "table" or W.db.sizeAsked == true then return end
	local win = ui.win
	if not (win and win:IsShown()) then return end
	-- (and never beside another card that came by itself: the What's new card, a tip, an offer; one card at a time)
	local other = type(UI.OtherCardUp) == "function" and UI.OtherCardUp("WuberSizeCard") or nil
	if ui.splashing or ui.coaching or other or rideActive() or ui.screen == "thanks" or not UI.MayOpen("size") then return sizeLater() end
	local f = ui.sizeCard or buildSize()
	ui.sizeCard = f
	Mod.Kept.size.picked = false
	if f.seg.SetValue and UI.SizeChoice then f.seg:SetValue(UI.SizeChoice()) end
	if f.driveSeg.SetValue and UI.DriveSizeChoice then f.driveSeg:SetValue(UI.DriveSizeChoice()) end
	layoutSize(f)
	placeSize(f)
	f:Show()
	ui.sizeUp = true
	local token = {}
	f.token = token
	-- once a second: the window closed (a pick made: done for good), a ride started or a fight: away for now; else kept beside
	-- the window (it moves, unfolds, changes size)
	local function watch()
		if f.token ~= token or not f:IsShown() then return end
		if not (ui.win and ui.win:IsShown()) then
			hideSize(Mod.Kept.size.picked)
			return
		end
		-- (a ride, a fight, the first-open guide or another card that came by itself: it steps aside and comes back later)
		local other = type(UI.OtherCardUp) == "function" and UI.OtherCardUp("WuberSizeCard") or nil
		if rideActive() or ui.screen == "thanks" or KitMod.inCombat() or ui.coaching or other then
			hideSize(false)
			return sizeLater()
		end
		if not W.Plain(Try(f, "IsMouseOver")) then placeSize(f) end
		W.After(SIZE.look, watch)
	end
	W.After(SIZE.look, watch)
	return true
end
UI.MaybeSize = maybeSize

function away(which)
	if which ~= "door" or not ui.frontDoor then return end
	ui.frontDoor.sheet:Close(true)
	ui.frontDoor:Hide()
end
function sizeMoved() placeSize(ui.sizeCard) end
maybeSizeAgain = function() UI.MaybeSize() end

-- UI.SizeCard() -> the card (nil until it was first shown); UI.EndSize() ends it for good, as Done does
function UI.SizeCard() return ui.sizeCard end
function UI.EndSize() hideSize(true) end

W.Listen("PAGE", function()
	if ui.win and ui.win:IsShown() then UI.MaybeSize() end
end)
W.Listen("MAYOPEN_CLOSED", function()
	if not ui.sizeUp then return end
	hideSize(false)
	sizeLater()
end)
-- the card beside the window again, now (not while the mouse is on it: a click must land)
local function sizeBeside()
	local f = ui.sizeCard
	if ui.sizeUp and f and not W.Plain(Try(f, "IsMouseOver")) then W.Safe("size card", function() placeSize(f) end) end
end
-- the window opening (the PAGE event fires only when the page changes): a look a moment later
local function hookWindow()
	local win = ui.win
	if ui.sizeHooked or not (win and type(win.HookScript) == "function") then return end
	ui.sizeHooked = true
	pcall(win.HookScript, win, "OnShow", function() W.After(0.5, function() W.Safe("size card", UI.MaybeSize) end) end)
	-- the window widening or folding (a wide page slides in beside the handset): the card steps beside it at once, not at
	-- the next look a second later (until then it lay over the new pane's header, which took no click or drag under it)
	pcall(win.HookScript, win, "OnSizeChanged", sizeBeside)
end
-- and the window dropped after a drag: beside its new place at once (dragged towards the card, it lay under it)
W.Listen("WINDOW_DRAG", function(on)
	if not on then sizeBeside() end
end)
W.OnLogin(function()
	W.After(0, hookWindow)
	W.After(3, function()
		hookWindow()
		W.Safe("size card", UI.MaybeSize)
	end)
end)

-- internals other modules use (bound at load by later modules, or called late)
-- (2.9.0) the size card's own show and hide: the layout scenes call them (UI.MaybeSize is the way in for everything else)
Mod.maybeSize, Mod.hideSize = maybeSize, hideSize
Mod.maybeCoach = maybeCoach
Mod.stopCoachForNow = stopCoachForNow
Mod.maybeFrontDoor = maybeFrontDoor
Mod.stopFrontDoorForNow = stopFrontDoorForNow
