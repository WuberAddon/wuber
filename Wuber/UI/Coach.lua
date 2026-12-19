-- Module: UI.Coach
-- Purpose: First-open coach marks (UI.COACH, UI.CoachStep, UI.ReplayCoach, UI.EndCoach).
-- API: UI.COACH, UI.EndCoach, UI.ReplayCoach, UI.CoachStep, UI.MaybeCoach, Mod.Why
--   Why(): nil, or the line /wuber why prints while the guide is held back ("First-open guide: ..."); read-only.
-- Internals: maybeCoach, stopCoachForNow
-- Uses: UI.Kit, UI.Window
-- Later: UI.Fold (Apply, when the tips start or stop); the guide waits while UI.Tips' card shows (the frame WuberTipCard, read by its name).
--   The common rules for opening by itself (combat, a cinematic, the first seconds after login, another self-opening
--   thing up) are UI.MayOpen("coach") (UI.Kit); its own rules are Home in the Ride tab and no ride.
-- Events: listens (none); fires SETTINGS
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
	{ title = W.L["Where to?"], text = W.L["Type a place, like Undercity. Only drivers who match are listed."],
		target = function() return screens.home and screens.home.search end },
	{ title = W.L["Pick a driver"], text = W.L["Click a card to see the fare, then Request summon."],
		target = function() return screens.home and screens.home.header end },
	{ title = W.L["Pay when you land"], text = W.L["Nothing up front. After the summon your driver opens a trade. Type the fare in the gold box and click Trade."],
		target = function() return screens.home and screens.home.clip end },
	{ title = W.L["Sell summons too"], text = W.L["Warlocks and their friends can sell summons from the Drive tab."],
		target = function()
			for _, tab in ipairs(ui.tabs) do if tab.name == "Drive" then return tab.button end end
			return nil
		end },
	{ title = W.L["Your trips and settings"], text = W.L["Trips keeps your rides. The cog has every option; hover for tips."],
		target = function() return ui.gear end },
} end)
UI.COACH = COACH

local COACH_W, COACH_H = WIN_W - 24, 126
-- (v2.4 fix 3, stage B) the mark's height follows its words: 126 holds a one-line title and two lines of text;
-- each line more (a longer title wrapping, a third line of text) makes the card taller, never cuts or shrinks
local COACH_TITLE_LINE = 18 -- a 14 px title line (COACH_H holds two lines of the text: wrapH(2, "sub"); a third adds one more line)

local function buildCoach()
	-- inside the window (never off the screen's edge), over everything in it
	local b = CreateFrame("Frame", nil, ui.win)
	b:SetSize(COACH_W, COACH_H)
	b:SetFrameStrata(ui.strata or "HIGH") -- (run 1, item 2) the window's strata, never over another page
	b:SetFrameLevel(ui.win:GetFrameLevel() + 90)
	b:SetClampedToScreen(true)
	b:EnableMouse(true)
	b.card = T.Card(b, COACH_W, COACH_H, { colour = { 0.09, 0.08, 0.17, 1 }, radius = 16, border = "accent" })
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
		local i = (ui.coachStep or 1) + 1
		if i > #COACH then UI.EndCoach() else UI.CoachStep(i) end
	end)
	safeScript(b.skip, "OnClick", function() UI.EndCoach() end)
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
	b.step:SetText(W.Lf("Tip %s of %s", pos, total))
	b.title:SetText(tip.title)
	b.text:SetText(tip.text)
	b.next:SetLabel(pos == total and W.L["Got it"] or W.L["Next"])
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
	b.go = sh:MainButton(W.L["See what it takes"], function()
		local c = type(W.Char) == "function" and call(W.Char) or nil
		if c then c.frontDoor = true end
		if not b.isLock then
			if c then c.driveTab = true end
			if type(WindowMod.syncTabs) == "function" then call(WindowMod.syncTabs) end
		end
		sh:Close(true)
		b:Hide()
		UI.Show("drive")
	end)
	b.skip = sh:Link(W.L["Later"], function()
		local c = type(W.Char) == "function" and call(W.Char) or nil
		if c then c.frontDoor = true end
		sh:Close(true)
		b:Hide()
		UI.Refresh(true)
	end)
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
	local texth
	if isLock then
		texth = b.text:SetPara(W.L["Riders pay for summons. Wuber finds them for you: in the app, in whispers and in public chat. You press one big button."])
	else
		texth = b.text:SetPara(W.L["Have a Warlock friend? You can run the service together"])
	end
	b.go:SetLabel(isLock and W.L["See what it takes"] or W.L["Show me"])
	b.skip:SetLabel(isLock and W.L["Later"] or W.L["No thanks"])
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

-- internals other modules use (bound at load by later modules, or called late)
Mod.maybeCoach = maybeCoach
Mod.stopCoachForNow = stopCoachForNow
Mod.maybeFrontDoor = maybeFrontDoor
Mod.stopFrontDoorForNow = stopFrontDoorForNow
