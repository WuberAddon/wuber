-- Module: UI.Driver.Mini
-- Purpose: Crew-offer card (UI.CrewOffer), the floating mini console, driver toasts and alerts,
--   UI.ShowDrive / DriveSlot / DriveSummary / DriveWantsClick. the crew offer keeps off the
--   chat frame and the action bars (UI.ClearOfHud, at run time). (round 31) the console shows the
--   rows its place has room for (DR.Button.MiniRows, at run time).
-- API: UI.CrewOffer, D.UpdateMini, UI.DRIVE_SIZES, UI.DriveScale, UI.DriveSizeChoice, UI.SetDriveSize, UI.ShowDrive, UI.DriveSlot, UI.DriveSummary, UI.DriveWantsClick,
--   D.SyncMini, D.MiniTicking, D.ReplyChip, D.ReplyChipState, D.ReplyChipBlocked, D.PlaceReplyChip,
--   (2.9.0 GLOW UP chip) D.GlowChip, D.PaintGlowChip, D.GlowChipInfo, D.GlowChipSig, D.GlowChipText, D.GlowMeter, D.GlowTipLines
-- Internals: (none)
-- Uses: UI.Driver.Screens
-- Later: (none)
-- Events: listens Listen DRIVE_ALERT, Listen DRIVE_BLOCKED, Listen DRIVE_OFFER, Listen DRIVE_REQUEST, Listen DRIVE, Listen
--   DRIVE_PAID, Listen DRIVE_LOG, login, Listen DRIVE, On PLAYER_REGEN_ENABLED, Listen DRIVE_GLOW, Listen WUBER_HOUR_CHANGED, Listen SETTINGS (miniScale, glowMine); fires -
-- Standalone: no
-- Test: tests/ui/driver/mini_test.lua
-- From: UI_Drive.lua 2669-3062 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Mini", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local call, dr, money, now = ScreensMod.call, ScreensMod.dr, ScreensMod.money, ScreensMod.now
local para, safeScript, setShown, short = ScreensMod.para, ScreensMod.safeScript, ScreensMod.setShown, ScreensMod.short
local st, toast = ScreensMod.st, ScreensMod.toast
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

local DR = W.Drive
local D = W.Driver

local K = D.kit or {}

local S, N = W.Str, W.Num

---------------------------------------------------------------------------
-- The crew offer (the invited side): one card, one tap
---------------------------------------------------------------------------

local offerCard
local offerSeq = 0
local OFFER_W, OFFER_H, OFFER_TOP = 330, 168, -120
-- (v2.4 fix 3, stage B) the card takes its height from its text: up to three lines of body use the
-- standard 168 (up to three lines of body, 49 px, as it always was); a fourth line and more make it
-- taller (the buttons hang from the bottom, so they move down), the text then clear of the buttons
local OFFER_TEXT_ROOM = 46 -- the body's height that fits above the buttons in 168 (three lines, 49, touch them by 3)

-- (text fit) the bottom row: No thanks keeps the width its words took; Hide them spans the room from the
-- card's left side to 6 before No thanks, and when its words need more room than that, Yes (whose words are short in every
-- language) gives up width down to what its own words need. The words are then fitted in that room (two lines allowed).
local function offerRow(f)
	local yesW, noW = tonumber((f.yes:GetWidth())) or 124, tonumber((f.no:GetWidth())) or 108
	local fixed = 16 + 6 + 8 + 16 -- the card's two sides, the gap before No thanks and the one before Yes
	local need = math.ceil(T.FitWidth(f.never.text, W.L["Hide them"])) + 4
	local short = need - (OFFER_W - fixed - noW - yesW)
	if short > 0 then
		local least = math.ceil(T.FitWidth(f.yes.label, W.L["Yes"])) + 36
		local w = math.max(least, yesW - short)
		if w < yesW then
			f.yes:SetWidth(w)
			f.yes:SetLabel(W.L["Yes"])
			yesW = w
		end
	end
	f.never:SetWidth(math.max(1, OFFER_W - fixed - noW - yesW))
	T.Fit(f.never.text)
end

local function buildOffer()
	local f = CreateFrame("Frame", "WuberCrewOffer", UIParent)
	f:SetSize(OFFER_W, OFFER_H)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:EnableMouse(true)
	T.Tip(f, W.L["Crew offer"], W.L["A Warlock asks you to help with their summons. Yes or No thanks: nothing changes without your tap."])
	f.under = CreateFrame("Frame", nil, f)
	f.under:SetAllPoints(f)
	f.glow = T.OuterGlow(f.under, "accent", 0.5, 18)
	f.card = T.Card(f, OFFER_W, OFFER_H, { colour = { 0.09, 0.08, 0.17, 0.98 }, radius = 20, border = "accent", solid = true })
	f.card:SetAllPoints(f)
	local host = f.card
	f.disc = T.Circle(host, 44, "accent", "ARTWORK")
	f.disc:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -18)
	f.icon = T.Icon(host, "summon", 24, "ink", "OVERLAY")
	f.icon:SetPoint("CENTER", f.disc, "CENTER")
	f.kicker = T.Text(host, "caption", "glow", "LEFT", "bold")
	f.kicker:SetPoint("TOPLEFT", f, "TOPLEFT", 74, -20)
	f.kicker:SetWidth(OFFER_W - 90) -- (2.8.2) the card's room right of the disc: a longer line shrinks to it (T.Fit), never past the card
	f.kicker:SetText(W.L["Wuber · crew offer"])
	f.title = T.Text(host, "body", "white", "LEFT", "bold")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 74, -36)
	f.title:SetWidth(240)
	T.FitOrWrap(f.title) -- (2.8.2) a long name in a longer language shrinks a notch first, then takes a second line; the words below follow (UI.CrewOffer)
	f.text = para(host, "caption", "muted", 296, 3)
	f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -72)
	f.yes = T.Pill(host, W.L["Yes"], "primary", 124, 36)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
	f.no = T.Pill(host, W.L["No thanks"], "dark", 108, 36)
	f.no:SetPoint("RIGHT", f.yes, "LEFT", -8, 0)
	f.no.fill:SetColor("raised")
	f.no:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	f.never = CreateFrame("Button", nil, host)
	f.never:SetSize(60, 20)
	-- (text fit) the button is as tall as the pills (two lines fit) and as wide as the room from its left to 6 before
	-- No thanks (offerRow), so the click area holds every word
	f.never:SetHeight(36)
	f.never:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 14)
	f.never:SetPoint("BOTTOMRIGHT", f.no, "BOTTOMLEFT", -6, 0) -- it ends 6 before No thanks, wherever that pill ends up
	f.never.text = T.Text(f.never, "caption", "muted", "LEFT", "regular")
	f.never.text:SetPoint("LEFT", f.never, "LEFT", 0, 0)
	f.never.text:SetPoint("RIGHT", f.never, "RIGHT", 0, 0)
	T.Box(f.never.text, f.never, { min = 60, pad = 0, lines = 2, grow = false })
	f.never.text:SetText(W.L["Hide them"])
	-- (sized again once the pills beside it have their size, a moment after they are made, and at each offer)
	W.After(0, function() offerRow(f) end)
	W.After(0.2, function() offerRow(f) end) -- (again once the pills beside it have settled their own words)
	local function answer(yes)
		local who = f.from
		f.from = nil
		A.FadeOut(f, 0.18)
		if not who then return end
		dr("AnswerOffer", who, yes)
		if yes then
			toast(f.raid and W.Lf("You summon for %s's raid", ScreensMod.crewName(who)) or W.Lf("You're in %s's crew", ScreensMod.crewName(who)), "found")
		end
		D.Refresh(true)
	end
	safeScript(f.yes, "OnClick", function() answer(true) end)
	safeScript(f.no, "OnClick", function() answer(false) end)
	T.Press(f.never)
	safeScript(f.never, "OnClick", function()
		local who = f.from
		local k = who and W.Key(who)
		if k and W.db and type(W.db.hidden) == "table" then W.db.hidden[k] = true end
		answer(false)
	end)
	T.Tip(f.yes, W.L["Yes, join"], function()
		if f.raid then return W.L["You summon raiders who ask: your big button casts on the next one. Leave any time from Crew."] end
		return W.L["You'll get a call to click their portal, and their group invites are accepted for you. Leave any time from Crew."]
	end)
	T.Tip(f.no, W.L["No thanks"], W.L["Says no. Nothing changes for you."])
	T.Tip(f.never, W.L["Hide them"], W.L["Says no and hides this player in Wuber: no more offers from them."])
	f:Hide()
	return f
end

-- (issue 102, 108) the big summon button, its console, and any full-screen dialog at the same spot,
-- while they show: boxes { left, right, bottom, top } in UIParent units, for the card to keep off
local function addBox(out, ue, g)
	if type(g) == "table" and W.Plain(Try(g, "IsVisible")) then
		local l, r, b, t = N(Try(g, "GetLeft")), N(Try(g, "GetRight")), N(Try(g, "GetBottom")), N(Try(g, "GetTop"))
		local e = N(Try(g, "GetEffectiveScale"))
		if l and r and b and t and e and r > l and t > b then
			local k = e / ue
			out[#out + 1] = { l * k, r * k, b * k, t * k }
		end
	end
end
local function buttonBoxes()
	local out = {}
	local ue = N(Try(UIParent, "GetEffectiveScale"))
	if not (ue and ue > 0) then return nil end
	for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberNewsCard", "WuberInFlight", "WuberTipCard", "WuberRealmAskCard", "WuberDriveFrame", "WuberFrame" }) do
		addBox(out, ue, rawget(_G, name))
	end
	addBox(out, ue, st.pop)
	return #out > 0 and out or nil
end

-- at the top of the screen, unless the chat frame is there (a UI pack moved it);
-- or an action bar or the party frames; (issue 102) or the big button and its console
local function placeOffer(f)
	local x, y = 0, OFFER_TOP
	local OFFER_H = f:GetHeight() or OFFER_H
	local sw, sh = N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight"))
	local away = UI.ClearOfHud or UI.ClearOfChat
	if sw and sh and type(away) == "function" then
		local l, b, moved = away(sw / 2 - OFFER_W / 2, sh + OFFER_TOP - OFFER_H, OFFER_W, OFFER_H, buttonBoxes(), true)
		if moved then x, y = l + OFFER_W / 2 - sw / 2, b + OFFER_H - sh end
	end
	f:ClearAllPoints()
	f:SetPoint("TOP", UIParent, "TOP", x, y)
end

function UI.CrewOffer(fromName, service, resume)
	fromName = S(fromName)
	if not fromName then return false end
	offerSeq = offerSeq + 1
	offerCard = offerCard or buildOffer()
	local f = offerCard
	local who = ScreensMod.crewName(fromName)
	f.from = fromName
	local svc = S(service)
	f.raid = svc == "raid"
	if f.raid then
		-- raid summons: a Warlock in the raid is asked to summon for it
		f.kicker:SetText(W.L["Wuber · raid summons"])
		f.title:SetText(W.Lf("Summon for %s's raid?", who))
		f.text:SetText(W.L["You'll get a big button that summons the next raider. No charge, for your own raid; stop any time."])
	else
		f.kicker:SetText(W.L["Wuber · crew offer"])
		f.title:SetText(W.Lf("Join %s's summoning crew?", who))
		if svc and svc ~= "" and svc ~= fromName then
			f.text:SetText(W.Lf("%s. You'll get a call to click the portal and %s's invites are accepted for you.", svc, who))
		else
			f.text:SetText(W.Lf("You'll get a call to click the portal and %s's invites are accepted for you.", who))
		end
	end
	-- (2.9.15) somebody on my blocked list (DR.BlockedMayAsk): said here, never left out in silence
	if dr("BlockEntry", W.Key(fromName)) then
		f.text:SetText(W.Lf("%s is on your blocked list. Yes takes them off it.", who) .. " " .. (f.text.wuberParaText or ""))
	end
	offerRow(f)
	-- (2.8.2) a title on more lines moves the words under it down by them, and the card grows by the same; (2.9.15) by every line it
	-- draws: a long name takes three in some languages
	local titleMore = T.LineExtra(f.title)
	f.text:ClearAllPoints()
	f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -72 - titleMore)
	local h = OFFER_H + titleMore + ((f.text.paraH or 0) > 49 and (f.text.paraH - OFFER_TEXT_ROOM) or 0)
	f:SetHeight(h)
	f.card:SetHeight(h)
	placeOffer(f)
	f:SetAlpha(1)
	A.FadeIn(f, 0.2)
	A.Move(f, 0, 30, 0.26)
	if not resume and not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then W.Sound("found") end
	local token = (f.token or 0) + 1
	f.token = token
	f.service = svc
	if not resume then f.seen, f.waited = 0, nil end
	-- (2.9.15) it stands until it is answered, or the offer is over (DR.OfferTick: five minutes after they last asked). Nothing else
	-- on the screen asks this question.
	local function tick()
		W.After(1, function()
			if f.token ~= token or not f.from then return end
			local waits = type(DR.pendingOffers) == "table" and DR.pendingOffers[W.Key(f.from) or "?"]
			if waits then f.seen = 0
			elseif f.waited then f.seen = 60 -- (it waited and does not any more: over, or answered elsewhere)
			elseif W.Plain(Try(f, "IsVisible")) == true then f.seen = (f.seen or 0) + 1 end
			f.waited = waits and true or nil
			if (f.seen or 0) >= 60 then
				f.from = nil
				A.FadeOut(f, 0.3)
				return
			end
			tick()
		end)
	end
	tick()
	-- (issue 102) the big button or its console can show after the card does: look again until it is
	-- answered, so the card never sits on them (a place that has not changed is set again, unseen)
	local function keepClear()
		W.After(0.5, function()
			if f.token ~= token or not f.from then return end
			-- not from under the mouse: a card that jumps as the player clicks is a missed click
			if not W.Plain(Try(f, "IsMouseOver")) then placeOffer(f) end
			keepClear()
		end)
	end
	keepClear()
	st.offer = f
	return true
end

---------------------------------------------------------------------------
-- The floating mini console: the top four riders and Pause / Close under the big button
---------------------------------------------------------------------------

local mini
local PILL_H = 30 -- Pause and Close: a pill keeps half its height clear at each end of its label
local MAIN_H = 24 -- the "Main window" pill under them (its own line)
local MAIN_LINE = PILL_H + 4 + MAIN_H -- the foot's two lines: Pause / Close, then Main window
local FOOT = 8 + MAIN_LINE -- from the foot's top to the console's bottom edge
local GRIP_W = 22 -- (2.8.0) the drag grip left of Main window: the button and its console move by it, no key held
local ICON_W = MAIN_H -- (2.9.2) Skip and Gift icon buttons on the right of Main window
local ICON_GAP = 4
local ICON_ROOM = ICON_GAP + ICON_W + ICON_GAP + ICON_W -- kept even when the queue is empty so the bar never shifts

-- (2.8.0) the grip shows while the button can be moved by the player (not locked; the console only shows floating)
local function gripWanted()
	local B = DR.Button
	if type(B) ~= "table" or type(B.StartDrag) ~= "function" then return false end
	return not (type(B.Locked) == "function" and B.Locked() == true)
end

local function gripTipSeen() return type(W.db) ~= "table" or W.db.dragTipSeen == true end
local function gripTipDone()
	if type(W.db) == "table" then W.db.dragTipSeen = true end
	if mini then mini.dirty = true end
end

-- a drag on the grip: the big button moves (not in a fight: the game would refuse it)
local followTick
local function startFollowing()
	if not mini or mini.follows then return end
	mini.follows = true
	mini:SetScript("OnUpdate", followTick)
end

local function gripDrag()
	if W.InCombat() then toast(W.L["Not in combat."], "warn") return end
	if call(DR.Button.StartDrag) == true then
		gripTipDone()
		startFollowing()
	end
end

-- the grip holds no words: its tooltip says what it does (a tooltip sizes itself)
local function gripTips(g)
	T.Tip(g, W.L["Drag to move"], W.L["Drag here to move the big button and this console anywhere on your screen. It stays where you leave it."])
end

-- the grip: six dots on a raised pill; a drag moves the big button (the console follows it, DR.Button.StopDrag saves the place)
local function buildGrip(f)
	local g = CreateFrame("Button", nil, f)
	g:SetSize(GRIP_W, MAIN_H)
	g.fill = T.Rounded(g, "raised", 8, "BACKGROUND", 0)
	g.dots = {}
	for i = 0, 5 do
		local d = T.Circle(g, 3, "muted", "ARTWORK")
		d:SetPoint("CENTER", g, "CENTER", (i % 2 == 0) and -3 or 3, 6 - math.floor(i / 2) * 6)
		g.dots[#g.dots + 1] = d
	end
	g:EnableMouse(true)
	g:RegisterForDrag("LeftButton")
	safeScript(g, "OnDragStart", gripDrag)
	safeScript(g, "OnDragStop", function() call(DR.Button.StopDrag) end)
	gripTips(g)
	-- the first time: a line in the console, over the foot, until the first drag
	f.gripTip = T.Text(f, "caption", "gold", "LEFT", "bold")
	f.gripTip:SetWidth(284)
	f.gripTip:Hide()
	return g
end

-- the grip's place in the foot (left of Main window)
local function placeGrip(f, on, y)
	if not f.grip then return end
	f.grip:SetShown(on)
	if not on then return end
	f.grip:ClearAllPoints()
	f.grip:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(y + PILL_H + 4))
end

-- the first-time line ("Drag to move", over the grip at the left), where the console has room for it; true when shown
local function placeGripTip(f, on, y, wdt, room, foot)
	local tip = f.gripTip
	if not tip then return false end
	if not on or gripTipSeen() or (room and y + 16 + foot > room) then
		tip:Hide()
		return false
	end
	tip:SetWidth(wdt - 16)
	tip:ClearAllPoints()
	tip:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -y)
	tip:SetText(W.L["Drag to move"])
	tip:Show()
	return true
end

-- (2.9.2) icon button on the driving bar (Skip / Gift): rounded raised fill matching buildGrip,
-- token-coloured so every skin, Daylight and Colorblind recolour it; non-secure (works in combat, matching console)
local function buildMiniIcon(parent, atlasName, iconSize, iconColour, onClick, tipKind)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(ICON_W, ICON_W)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = T.Rounded(b, "raised", 8, "BACKGROUND", 0)
	b.icon = T.Icon(b, atlasName, iconSize, iconColour or "white", "OVERLAY")
	b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
	safeScript(b, "OnEnter", function(self) self.fill:SetColor("line") end)
	safeScript(b, "OnLeave", function(self) self.fill:SetColor("raised") end)
	T.Press(b, { fill = b.fill, rest = "raised", hover = "line", pressed = "card" })
	safeScript(b, "OnClick", onClick)
	T.Tip(b, function() return D.ActionTipTitle(tipKind) end, function() return D.ActionTip(tipKind) end)
	b:Hide()
	return b
end

local function paintMiniBg(f)
	if not (f and f.bg) then return end
	if type(T.IsLight) == "function" and T.IsLight() then
		local r, g, b = T.RGB("panel")
		f.bg:SetColor({ r, g, b, 0.96 }, 0.96)
	elseif T.activeTheme and T.activeTheme ~= T.DEFAULT_THEME then
		local r, g, b = T.RGB("black")
		f.bg:SetColor({ r, g, b, 0.94 }, 0.94)
	else
		f.bg:SetColor({ 0.07, 0.07, 0.13, 0.92 }, 0.92)
	end
end

local function buildMini()
	local f = CreateFrame("Frame", "WuberDriveMini", UIParent)
	f:SetSize(300, 60)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f.bg = T.Rounded(f, { 0.07, 0.07, 0.13, 0.92 }, 14, "BACKGROUND", 0)
	paintMiniBg(f)
	if type(T.OnTheme) == "function" then T.OnTheme(f, paintMiniBg) end
	f.rows = {}
	for i = 1, 4 do
		local r = D.Row(f, 284)
		r:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8 - (i - 1) * 48)
		f.rows[i] = r
	end
	f.pause = T.Pill(f, W.L["Pause"], "dark", 136, PILL_H)
	f.pause.fill:SetColor("raised")
	safeScript(f.pause, "OnClick", function()
		-- a helper's pause would only pause their own screen (review #17): Warlocks pause
		if D.CanPause and not D.CanPause() then return end
		D.SetPaused(not (dr("IsPaused") == true))
	end)
	T.Tip(f.pause, function() return dr("IsPaused") == true and W.L["Resume"] or W.L["Pause"] end,
		function()
			if K.RaidMode and K.RaidMode() then return W.L["Pause: no new summons. Resume: summon raiders again."] end
			return W.L["Pause: no new invites, riders in your group are still summoned. Resume: invite again."]
		end)
	f.close = T.Pill(f, W.L["Close"], "dark", 136, PILL_H)
	f.close.fill:SetColor("raised")
	safeScript(f.close, "OnClick", function()
		local wasOpen = dr("IsOpen") == true
		D.SetOnline(not wasOpen)
		if wasOpen and dr("IsOpen") ~= true then D.DelistOnOffline() end
	end)
	T.Tip(f.close, function()
		if K.RaidMode and K.RaidMode() then return dr("IsOpen") == true and W.L["Close"] or W.L["Start"] end
		return dr("IsOpen") == true and W.L["Close"] or W.LC("button", "Open")
	end, function()
		if K.RaidMode and K.RaidMode() then return W.L["Stop or start raid summons. The full console is in Wuber's Drive tab."] end
		-- (2.4.8) Open is disabled until the crew is in the group: the same line as the Drive screen's Open
		if dr("IsOpen") ~= true and dr("IsCaptain") ~= false and dr("CrewStops") == true and D.OPEN_WHY then return D.OPEN_WHY.crew end
		return W.L["Close: stop taking riders. Open: take riders again. The full console is in Wuber's Drive tab."]
	end)
	-- the main window: a real click only, and only where Wuber may open by itself (not in a fight or a cinematic)
	f.main = T.Pill(f, W.L["Main window"], "dark", 284, MAIN_H)
	f.main.fill:SetColor("raised")
	safeScript(f.main, "OnClick", function()
		local mayOpen, why = UI.MayOpen("mini")
		if not mayOpen then
			toast(why == "cinematic" and W.L["Not during a cinematic."] or W.L["Not in combat."], "warn")
			return
		end
		if not (UI.Show and call(UI.Show, "drive")) then toast(W.L["Driving isn't available here"], "info") end
	end)
	T.Tip(f.main, W.L["Main window"], W.L["Open the full Wuber window on the Drive tab."])
	f.more = T.Text(f, "caption", "muted", "CENTER", "medium")
	f.more:SetWidth(284)
	f.run = T.Text(f, "caption", "gold", "CENTER", "medium")
	f.run:SetWidth(284)
	f.run:Hide()
	-- (2.3) the small fuel gauge between Pause and Close
	if type(D.FuelGauge) == "function" then f.fuel = D.FuelGauge(f, 24, 16, "caption") end
	if type(D.BuildOpenHeader) == "function" then f.openHeader = D.BuildOpenHeader(f, 284) end
	if type(D.BuildGoalBar) == "function" then f.goalBar = D.BuildGoalBar(f, 284) end
	f.reply = D.ReplyChip(f)
	f.reply:Hide()
	-- (2.9.2) Skip and Gift icon buttons for the rider at the front of the queue (DR.SkipTarget),
	-- calling the same Build.lua actions as the Drive console; hidden in Simple mode and when empty
	-- (keeping their room in Advanced mode so Main window never shifts when riders arrive or leave)
	f.skip = buildMiniIcon(f, "close", 12, "white", function()
		if type(W.Advanced) ~= "function" or not W.Advanced() then return end
		if type(dr("SkipTarget")) ~= "table" then return end
		D.SkipClick()
		f.dirty = true
		D.UpdateMini()
	end, "skip")
	f.gift = buildMiniIcon(f, "gift", 14, "gold", function()
		if type(W.Advanced) ~= "function" or not W.Advanced() then return end
		if type(dr("SkipTarget")) ~= "table" then return end
		D.GiftClick(true)
		f.dirty = true
		D.UpdateMini()
	end, "gift")
	f.grip = buildGrip(f)
	f:HookScript("OnShow", function()
		if D._updatingMini then return end
		local uis = UI and UI.state
		if not (W.InCombat and W.InCombat()) and UI and UI.SyncSecure and uis and ((uis.win and uis.win:IsShown()) or uis.armedPlace) then
			W.Safe("secure", UI.SyncSecure)
		end
	end)
	f:Hide()
	st.mini = f
	return f
end

---------------------------------------------------------------------------
-- (2.9.0) GLOW UP on the console: one chip (the tier's badge, its name, the minutes left on the road) and its tooltip,
-- the whole meter (the tier, ten bars with the four tier marks, the progress line, the fade line). Nothing while the
-- glow is off, closed, the setting "Show my GLOW UP" is off, or the console is in raid mode. Painted by the floating console
-- here (updateMini) and by the Drive tab's console (UI.Driver.Console D.DrawGlowChip).
---------------------------------------------------------------------------
do
	local CHIP_H, BADGE = 22, 18
	-- one bar of the meter: a flat inline texture, tall at a tier's mark ({ height, r, g, b } 0..255)
	local BAR = "|TInterface\\Buttons\\WHITE8X8:%d:4:0:0:8:8:0:8:0:8:%d:%d:%d|t"
	local function rgb255(token)
		local r, g, b = T.RGB(token)
		return math.floor((N(r) or 1) * 255 + 0.5), math.floor((N(g) or 1) * 255 + 0.5), math.floor((N(b) or 1) * 255 + 0.5)
	end
	-- the four tier names (English in every language, as BALLER MODE), by their English name
	local TIER_WORDS = W.LWords(function() return { LIT = W.L["LIT"], GLOWING = W.L["GLOWING"], BLAZING = W.L["BLAZING"], SUPERNOVA = W.L["SUPERNOVA"] } end) -- the chip and its Tip title grow to these words
	local function tierName(tier)
		local name = type(DR.GlowName) == "function" and S((call(DR.GlowName, tier))) or nil
		name = name or (W.GLOW and W.GLOW.NAMES and W.GLOW.NAMES[tier])
		return name and (TIER_WORDS[name] or W.L[name]) or nil
	end
	-- D.GlowChipInfo() -> DR.GlowInfo() when the chip shows (tier 1 to 4), else nil
	function D.GlowChipInfo()
		if type(W.db) ~= "table" or W.db.glowMine == false or type(DR.GlowInfo) ~= "function" then return nil end
		if K.RaidMode and K.RaidMode() == true then return nil end
		if type(DR.Selling) == "function" and DR.Selling() ~= true then return nil end
		local info = call(DR.GlowInfo)
		if type(info) ~= "table" or (N(info.tier) or 0) < 1 or not tierName(N(info.tier)) then return nil end
		return info
	end
	local function minutesLeft(info)
		local s = N(info.left)
		return s and math.max(0, math.ceil(s / 60)) or nil
	end
	-- a number that changes when the chip's words would: the console repaints the chip only then
	function D.GlowChipSig(info)
		info = info or D.GlowChipInfo()
		if not info then return nil end
		return (N(info.tier) or 0) * 100000 + (minutesLeft(info) or 99999)
	end
	-- "GLOWING · 41 min" (the tier's name alone when no clock runs)
	function D.GlowChipText(info)
		local name = tierName(N(info.tier) or 0) or ""
		local m = minutesLeft(info)
		if m then return W.Lf("%s · %d min", name, m) end
		return name
	end
	-- the ten bars, filled to bars, each tier's mark taller, a gap after each mark
	function D.GlowMeter(bars)
		local G = W.GLOW
		bars = math.max(0, math.min(G.MAX, N(bars) or 0))
		local mark = {}
		for _, b in ipairs(G.TIERS) do mark[b] = true end
		local gr, gg, gb = rgb255("gold")
		local dr_, dg, db_ = rgb255("line")
		local out = {}
		for i = 1, G.MAX do
			if i <= bars then
				out[#out + 1] = BAR:format(mark[i] and 14 or 9, gr, gg, gb)
			else
				out[#out + 1] = BAR:format(mark[i] and 14 or 9, dr_, dg, db_)
			end
			if mark[i] and i < G.MAX then out[#out + 1] = "  " end
		end
		return table.concat(out)
	end
	-- the tooltip's lines under the tier's name: the meter, the progress line, the keep line (not at SUPERNOVA: its own
	-- line says the minutes left)
	function D.GlowTipLines(info)
		local lines = { { D.GlowMeter(info.bars), "white" } }
		local p = type(DR.GlowProgress) == "function" and S((call(DR.GlowProgress, info))) or nil
		if p and p ~= "" then lines[#lines + 1] = { p, "gold" } end
		if not info.nova then
			lines[#lines + 1] = W.Lf("Your bars never fade. SUPERNOVA burns for %d min on the road, then you're BLAZING again.",
				math.floor((N(W.GLOW.NOVA_SECS) or 3600) / 60))
		end
		return lines
	end
	-- D.GlowChip(parent) -> the chip (hidden); D.PaintGlowChip(chip, info) -> width, height
	function D.GlowChip(parent)
		local b = CreateFrame("Frame", nil, parent)
		b:SetSize(120, CHIP_H)
		b.fill = T.PillFill(b, "raised", CHIP_H, "BACKGROUND", 0) -- a solid panel: the words never sit on a glow
		b.badge = b:CreateTexture(nil, "ARTWORK")
		b.badge:SetSize(BADGE, BADGE)
		b.badge:SetPoint("LEFT", b, "LEFT", 4, 0)
		b.text = T.Text(b, "caption", "gold", "LEFT", "bold")
		b:EnableMouse(true)
		T.Tip(b, function()
			local info = D.GlowChipInfo()
			return info and tierName(N(info.tier) or 0) or nil
		end, function()
			local info = D.GlowChipInfo()
			return info and D.GlowTipLines(info) or nil
		end)
		b:Hide()
		return b
	end
	function D.PaintGlowChip(b, info)
		local fx = W.FX
		local badge = false
		if type(fx) == "table" and type(fx.GlowBadge) == "function" then
			local okB, res = pcall(fx.GlowBadge, b.badge, N(info.tier) or 0)
			badge = okB and res ~= false
		end
		setShown(b.badge, badge)
		local words = D.GlowChipText(info)
		local left = badge and (4 + BADGE + 4) or 10
		local tw = math.ceil(N((T.FitWidth(b.text, words))) or N(T.MeasureText(words, "caption", "bold")) or 60) + 2
		b.text:ClearAllPoints()
		b.text:SetPoint("LEFT", b, "LEFT", left, 0)
		b.text:SetWidth(tw)
		b.text:SetText(words)
		local w = left + tw + 10
		b:SetSize(w, CHIP_H)
		b.sig = D.GlowChipSig(info)
		if b.wuberTipShown then T.RefreshTip(b) end
		return w, CHIP_H
	end
end

---------------------------------------------------------------------------
-- Whisper back one-click chip (2.6.3, step 14d)
---------------------------------------------------------------------------

local function replyBlocked()
	local opts = DR.opts and DR.opts() or {}
	if opts.autoReply == false then return false end
	if opts.autoInvite ~= true or opts.watchPublic ~= true then return true end
	if DR.ChatMode and DR.ChatMode() ~= "macro" then return true end
	return false
end

function D.ReplyChipBlocked()
	if D.Role and D.Role() == "helper" then return false end
	if K.RaidMode and K.RaidMode() == true then return false end
	return replyBlocked()
end

function D.ReplyChipState()
	if D.Role and D.Role() == "helper" then return nil end
	if K.RaidMode and K.RaidMode() == true then return nil end
	local opts = DR.opts and DR.opts() or {}
	local state = (opts.autoReply ~= false and not replyBlocked()) and "on" or "off"
	if state == "on" and type(W.Advanced) == "function" and not W.Advanced() then return nil end
	return state
end

local function chipTextWidth(fs, word)
	local tw = N(T.TextWidth(fs, word)) or 0
	local fw = type(T.FitWidth) == "function" and N(T.FitWidth(fs, word)) or 0
	local w = math.max(tw, fw)
	if w <= 0 then w = #word * 6 end
	return w
end

function D.ReplyChip(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(120, 20)
	T.Press(b)
	b.fill = T.PillFill(b, "glow", 20, "BACKGROUND", 0)
	local parts = {}
	local coords = { { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }
	for i = 1, 3 do
		local t = b:CreateTexture(nil, "BORDER")
		t:SetTexture(T.MEDIA .. "pill_outline")
		t:SetTexCoord(coords[i][1], coords[i][2], 0, 1)
		parts[i] = t
	end
	parts[1]:SetPoint("TOPLEFT", b, "TOPLEFT")
	parts[1]:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT")
	parts[1]:SetWidth(10)
	parts[3]:SetPoint("TOPRIGHT", b, "TOPRIGHT")
	parts[3]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT")
	parts[3]:SetWidth(10)
	parts[2]:SetPoint("TOPLEFT", parts[1], "TOPRIGHT")
	parts[2]:SetPoint("BOTTOMRIGHT", parts[3], "BOTTOMLEFT")
	b.edge = parts
	b.tick = T.Icon(b, "check", 12, "ink", "ARTWORK")
	b.tick:SetPoint("LEFT", b, "LEFT", 6, 0)
	b.label = T.Text(b, "caption", "ink", "LEFT", "medium")
	function b.Paint(self)
		local state = D.ReplyChipState()
		if not state then
			self:Hide()
			return false
		end
		if state == "on" then
			local word = W.L["Whisper back: on"]
			self.fill:SetColor("glow")
			for _, p in ipairs(self.edge) do p:Hide() end
			self.tick:SetShown(true)
			self.label:ClearAllPoints()
			self.label:SetPoint("LEFT", self.tick, "RIGHT", 3, 0)
			self.label:SetText(word)
			self.label:SetTextColor(T.RGB("ink"))
			self:SetWidth(math.ceil(chipTextWidth(self.label, word)) + 26)
		else
			local word = W.L["Whisper back: off"]
			local r, g, bl = T.RGB("muted")
			self.fill:SetColor({ r, g, bl, 0.1 })
			for _, p in ipairs(self.edge) do
				p:SetShown(true)
				p:SetVertexColor(r, g, bl, 0.9)
			end
			self.tick:Hide()
			self.label:ClearAllPoints()
			self.label:SetPoint("LEFT", self, "LEFT", 8, 0)
			self.label:SetText(word)
			self.label:SetTextColor(T.RGB("muted"))
			self:SetWidth(math.ceil(chipTextWidth(self.label, word)) + 16)
		end
		return true
	end
	safeScript(b, "OnClick", function()
		if D.ReplyChipBlocked() then
			if UI.Show then UI.Show("settings") end
			if UI.OpenSettings then UI.OpenSettings("drive") end
			return
		end
		local opts = DR.opts and DR.opts() or {}
		local nextOn = opts.autoReply == false
		if type(DR.SetOpt) == "function" then DR.SetOpt("autoReply", nextOn) else opts.autoReply = nextOn end
		if W.Fire then W.Fire("SETTINGS", "drive.autoReply") end
		if type(D.RefreshNow) == "function" then D.RefreshNow() end
		if mini then
			mini.dirty = true
			if mini:IsShown() then W.Safe("drive mini", D.UpdateMini) end
		end
	end)
	T.Tip(b, W.L["Whisper back to public requests"], W.L["Whispers once to a clear public request for your place. Once an hour per person; never in combat, a raid, an instance or a ride."] .. "\n" .. W.L["Click to switch."])
	b:Paint()
	return b
end

function D.PlaceReplyChip(v, c, y, pad, slotW)
	if not v.replyChip then v.replyChip = D.ReplyChip(c) end
	local availW = (N(c:GetWidth()) or (slotW + 2 * pad)) - 2 * pad
	local headText = Try(v.qhead, "GetText") or ""
	local headW = math.ceil(math.max(N(Try(v.qhead, "GetStringWidth")) or 40, N(T.FitWidth(v.qhead, headText)) or 0))
	local countText = Try(v.qcount, "GetText") or ""
	local countNeed = countText ~= "" and math.ceil(math.max(N(Try(v.qcount, "GetStringWidth")) or 0, N(T.FitWidth(v.qcount, countText)) or 0)) or 0
	local chipW, extraY, sameRow = 0, 0, false
	if v.replyChip then
		local chipOn = v.replyChip:Paint()
		if chipOn then
			local rawW = math.ceil(N(v.replyChip:GetWidth()) or 0)
			local needW = 4 + headW + (countNeed > 0 and (8 + countNeed) or 0) + 8 + rawW
			v.replyChip:ClearAllPoints()
			if needW <= availW then
				v.replyChip:SetPoint("TOPRIGHT", c, "TOPRIGHT", -pad, -y)
				chipW = rawW + 8
				sameRow = true
			else
				v.replyChip:SetPoint("TOPLEFT", c, "TOPLEFT", pad + 4, -(y + 22))
				extraY = math.ceil(N(v.replyChip:GetHeight()) or 20) + 6
			end
		end
		v.replyChip:SetShown(chipOn == true)
	end
	local countRoom = math.max(20, availW - 4 - headW - (sameRow and 6 or 8) - chipW)
	v.qcount:ClearAllPoints()
	v.qcount:SetPoint("LEFT", v.qhead, "RIGHT", sameRow and 6 or 8, 0)
	v.qcount:SetWidth(math.min(200, countRoom))
	v.qcount.wuberRoom = math.min(200, countRoom)
	return countRoom, extraY
end

-- placed under the floating button, at its scale (by coordinates, never anchored to it);
-- the last place is kept as numbers on f (no string built 4 times a second, review #27)
local MINI_GAP = 10 -- clear space between a pill and the shard gauge

-- (design 3, fix wave) the console is as wide as the button (240 at least). Only when its foot's words do not
-- fit that does it take more (f.grow, set by D.UpdateMini), and then evenly on both sides: centred on the button
local function anchorMini(f)
	local grow = N(f.grow) or 0
	local w = (N(f.baseW) or 300) + grow
	f:SetWidth(w)
	-- (2.9.0, any size) wider than its button (Large, or grown for its words) and beside the screen's edge, it steps
	-- back onto the screen itself; the game's clamp would move it too, but then nothing laid out against it knows
	local x = (N(f.ax) or 0) - grow / 2
	local sw, s = N(Try(UIParent, "GetWidth")), N(Try(f, "GetScale"))
	if sw and s and s > 0 then x = math.max(0, math.min(x, sw / s - w)) end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, N(f.ay) or 0)
end

-- (2.9.0) The driving window's own size: Small, Medium (the big button's size, as before) or Large, picked in the size
-- card (UI.Coach) or Settings, Driving. Saved as a factor on the button's scale (W.db.miniScale; none: Medium).
UI.DRIVE_SIZES = { small = 0.8, medium = 1, large = 1.25 }
function UI.DriveScale()
	local m = N((W.db or {}).miniScale)
	if not m or m ~= m then return 1 end
	return math.max(0.5, math.min(2, m))
end
-- UI.DriveSizeChoice() -> "small" | "medium" | "large" | "custom"
function UI.DriveSizeChoice()
	local m = N((W.db or {}).miniScale)
	if not m then return "medium" end
	for _, k in ipairs({ "small", "medium", "large" }) do
		if math.abs(UI.DRIVE_SIZES[k] - m) < 0.001 then return k end
	end
	return "custom"
end
-- UI.SetDriveSize(key): saves it (Medium: none) and the driving window takes it at once; false for a key it does not know
function UI.SetDriveSize(key)
	local db = W.db
	if type(db) ~= "table" or not UI.DRIVE_SIZES[key] then return false end
	db.miniScale = key ~= "medium" and UI.DRIVE_SIZES[key] or nil
	W.Fire("SETTINGS", "miniScale")
	return true
end

local function placeMini(f, b)
	local l, bt = N(Try(b, "GetLeft")), N(Try(b, "GetBottom"))
	local bw, be = N(Try(b, "GetWidth")), N(Try(b, "GetEffectiveScale"))
	-- the button's layer too: above the window when it cannot clear it, never under
	local strata = S(Try(b, "GetFrameStrata")) or "MEDIUM"
	local m = UI.DriveScale()
	if f.placed and l == f.pl and bt == f.pb and bw == f.pw and be == f.pe and strata == f.ps and m == f.pm then return true end
	f.pl, f.pb, f.pw, f.pe, f.pm, f.placed = l, bt, bw, be, m, nil
	if strata ~= f.ps then
		f.ps = strata
		f:SetFrameStrata(strata)
	end
	local ue = N(Try(UIParent, "GetEffectiveScale"))
	if not (l and bt and be and ue and bw) or ue <= 0 then return false end
	f.placed = true
	-- (2.9.0) the button's scale times the driving window's own size (UI.DriveScale: Medium is the button's, 1)
	local s = be / ue * UI.DriveScale()
	local was = N(Try(f, "GetScale"))
	f:SetScale(s)
	-- (2.9.0, any size) another size: its labels are fitted again at it (T.Resized), and its rows laid out again
	if was and math.abs(was - s) > 0.0001 and T.Resized then
		T.Resized(f)
		f.dirty = true
	end
	local oldAy = f.ay
	f.baseW, f.ax, f.ay = math.max(240, bw), l * be / (ue * s), (bt - 4) * be / (ue * s)
	local curH = N(f:GetHeight())
	if oldAy and f.ay ~= oldAy and curH and f.ay and f.ay > 0 and curH > f.ay then f.dirty = true end
	anchorMini(f)
	return true
end

local function mapShown()
	local m = rawget(_G, "WorldMapFrame")
	return type(m) == "table" and type(m.IsShown) == "function" and W.Plain(Try(m, "IsShown")) == true
end

local function miniWanted()
	if dr("Lock") then return nil end
	if mapShown() then return nil end
	local b = DR.button
	if type(b) ~= "table" or type(b.IsShown) ~= "function" or not b:IsShown() then return nil end
	if type(DR.Button) == "table" and type(DR.Button.Floating) == "function" then
		if call(DR.Button.Floating) ~= true then return nil end
	elseif D.Slot and D.Slot() then
		return nil
	end
	if type(DR.Button) == "table" and DR.Button.docked then return nil end
	-- (round 19 review) no room for the console beside the open phone: the button floats alone
	if type(DR.Button) == "table" and type(DR.Button.Solo) == "function" and call(DR.Button.Solo) == true then return nil end
	return b
end

followTick = function(self)
	local btn = DR.button
	if type(btn) == "table" and btn.moving then
		local wb = miniWanted()
		if wb and not placeMini(self, wb) then self:Hide() end
	else
		self.follows = nil
		self:SetScript("OnUpdate", nil)
	end
end

local function updateMini()
	local b = miniWanted()
	if not b then
		if mini and mini:IsShown() then mini:Hide() end
		return
	end
	mini = mini or buildMini()
	local f = mini
	if type(b) == "table" and b.moving then startFollowing() end
	if not placeMini(f, b) then
		f:Hide()
		return
	end
	-- the rows: when something changed, else once a second (their timers)
	local t0 = now()
	if f:IsShown() and not f.dirty and t0 - (f.paintedAt or 0) < 1 then return end
	local wasDirty = f.dirty
	f.dirty, f.paintedAt = nil, t0
	local raid = K.RaidMode and K.RaidMode() == true
	local list = dr(raid and "RaidQueue" or "Sorted")
	list = type(list) == "table" and list or {}
	local open = dr("IsOpen") == true
	local paused = dr("IsPaused") == true
	local canPause = not D.CanPause or D.CanPause()
	local isAdv = type(W.Advanced) == "function" and W.Advanced() == true
	local target = isAdv and dr("SkipTarget") or nil
	local skipOn = type(target) == "table"
	local giftOn = skipOn and type(D.CanGiftTarget) == "function" and D.CanGiftTarget(target) == true
	local targetKey = skipOn and (S(target.key) or S(target.name) or "?") or ""
	local crewOff = not open and not raid and dr("IsCaptain") ~= false and dr("CrewStops") == true
	local listN = #list
	local glowSig = D.GlowChipSig() -- (2.9.0) a new minute or tier on the GLOW UP chip lays the console out again
	if not wasDirty and f:IsShown() and f.fullAt and t0 - f.fullAt < 5 and f.lastGlow == glowSig
		and f.lastOpen == open and f.lastPaused == paused and f.lastCanPause == canPause
		and f.lastRaid == raid and f.lastListN == listN and f.lastAdv == isAdv and f.lastSkipOn == skipOn
		and f.lastGiftOn == giftOn and f.lastTarget == targetKey and f.lastCrewOff == crewOff then
		if listN == 0 then return end
		-- only refresh row timers; fall through to full relayout if any row changed height
		local n = f.lastN or 0
		local t = now()
		local heightChanged = false
		for i = 1, n do
			local r = f.rows[i]
			local prevH = N(r:GetHeight()) or 44
			if raid then D.PaintRaidRow(r, list[i], t) else D.PaintRow(r, list[i], t) end
			if (N(r:GetHeight()) or 44) ~= prevH then heightChanged = true end
		end
		if not heightChanged then return end
	end
	f.fullAt = t0
	f.lastOpen, f.lastPaused, f.lastCanPause, f.lastRaid, f.lastListN, f.lastAdv, f.lastSkipOn, f.lastGiftOn, f.lastTarget, f.lastCrewOff =
		open, paused, canPause, raid, listN, isAdv, skipOn, giftOn, targetKey, crewOff
	local wdt = N(f.baseW) or N(f:GetWidth()) or 300
	local pauseWord = canPause and (paused and W.L["Resume"] or W.L["Pause"]) or W.L["Warlocks pause"]
	local closeWord = raid and (open and W.L["Close"] or W.L["Start"]) or (open and W.L["Close"] or W.LC("button", "Open"))
	-- laid out from measured geometry: 8 | pill | gap | gauge | gap | pill | 8, the gauge between the pills
	if f.fuel and D.PaintFuel then call(D.PaintFuel, f.fuel) end -- (design 1 J) the words first: their width is the gauge's
	-- (2.6.0) the pills and the console are laid out by the gauge's whole width, the number and its picture (the picture is
	-- the count's label: it never gives way)
	local gw = f.fuel and (N(f.fuel.w) or N(f.fuel:GetWidth()) or 24) or 0
	local gap = f.fuel and MINI_GAP or 6
	-- (design 3) the foot holds its words whole in the button's width: two equal pills where both labels fit in
	-- them (as it always was); else each pill is as wide as its own label needs (the label, half the pill's height
	-- clear at each end, 2 spare) and they share what is left. Only when even that is wider than the button does
	-- the console (and its rows) take the wider measure, centred on the button (anchorMini)
	local pauseW = math.floor((wdt - 16 - 2 * gap - gw) / 2)
	local closeW = pauseW
	local needP, needC = 0, 0 -- (2.8.2) what each foot label needs, kept for when the reply chip widens the console
	local grow = 0
	if open then
		local words1 = f.pause.label
		local size, weight = words1.wuberBase or "sub", words1.wuberWeight
		-- (text fit, rows that flow) each word as the game draws it, with the kit's margin (T.FitWidth): in the client's own
		-- font (Russian, Korean, Chinese) the Latin font table said too little and 'Продолжить' was cut
		local function need(word)
			local n = T.poppins == false and type(T.FitWidth) == "function" and N((T.FitWidth(words1, word))) or nil
			return math.ceil(n or N(T.MeasureText(word, size, weight)) or 0) + PILL_H + 2
		end
		local pw, cw = need(pauseWord), need(closeWord)
		needP, needC = pw, cw
		if math.max(pw, cw) > pauseW then
			local need = 16 + 2 * gap + gw + pw + cw
			if need > wdt then
				grow = need - (N(f.baseW) or 300)
				wdt = need
			end
			local spare = math.floor((wdt - need) / 2)
			pauseW, closeW = pw + spare, cw + spare
		end
	end
	-- (2.8.0) the drag grip takes the left end of the Main window line
	local gripOn = gripWanted()
	local gripRoom = gripOn and (GRIP_W + 4) or 0
	-- (2.9.2) Skip and Gift icon buttons always keep their room in Advanced mode (even when hidden),
	-- so the bar keeps its width and height when the queue goes empty or a rider arrives
	local iconRoom = isAdv and ICON_ROOM or 0
	local needMain = math.ceil(N((T.FitWidth(f.main.label, W.L["Main window"]))) or 0) + MAIN_H
	local needLine = 16 + gripRoom + needMain + iconRoom
	if needLine > wdt then
		grow = needLine - (N(f.baseW) or 300)
		wdt = needLine
		if open then
			pauseW = math.floor((wdt - 16 - 2 * gap - gw) / 2)
			closeW = pauseW
			if math.max(needP, needC) > pauseW then
				local spare = math.floor((wdt - (16 + 2 * gap + gw + needP + needC)) / 2)
				pauseW, closeW = needP + spare, needC + spare
			end
		end
	end
	if grow ~= (N(f.grow) or 0) then
		f.grow = grow
		anchorMini(f)
	end
	local foot = FOOT
	local y = 8
	local room = N(f.ay)
	if f.openHeader and type(D.PaintOpenHeader) == "function" then
		local shown, hh = D.PaintOpenHeader(f.openHeader, wdt - 16, true)
		if shown and (not room or y + hh + 4 + foot <= room) then
			f.openHeader:ClearAllPoints()
			f.openHeader:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -y)
			y = y + hh + 4
		elseif shown then
			f.openHeader:Hide()
		end
	end
	if f.goalBar and type(D.PaintGoalBar) == "function" then
		if open and not raid then
			local shown, gh = call(D.PaintGoalBar, f.goalBar, wdt - 16)
			if shown and (not room or y + gh + 4 + foot <= room) then
				f.goalBar:ClearAllPoints()
				f.goalBar:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -y)
				y = y + gh + 4
			elseif shown then
				setShown(f.goalBar, false)
			end
		else
			setShown(f.goalBar, false)
		end
	end
	-- (2.9.0) GLOW UP: the chip, centred, above the rows (nothing while the glow is off)
	local gi = D.GlowChipInfo()
	if gi and (not room or y + 26 + foot <= room) then
		f.glow = f.glow or D.GlowChip(f)
		D.PaintGlowChip(f.glow, gi)
		f.glow:ClearAllPoints()
		f.glow:SetPoint("TOP", f, "TOP", 0, -y)
		f.glow:Show()
		y = y + 26
	elseif f.glow then
		f.glow:Hide()
	end
	f.lastGlow = gi and D.GlowChipSig(gi) or nil
	-- (round 31) as many rows as the button's place has room for (B.MiniRows; nil: four)
	local cap = type(DR.Button) == "table" and type(DR.Button.MiniRows) == "function" and N(call(DR.Button.MiniRows)) or nil
	local n = math.min(cap or 4, 4, #list)
	local t = now()
	-- (design 3) a row whose chips need a third line is taller: each row is placed under the one before, and a
	-- row that would pass the room the button's place has (cap rows of 48, or the screen bottom at f.ay) stays
	-- out ("+N more" says so), keeping the Pause/Close foot on screen
	local budget = cap and (8 + cap * 48) or nil
	for i = 1, 4 do
		local r = f.rows[i]
		r:SetWidth(wdt - 16)
		if i <= n then
			if raid then D.PaintRaidRow(r, list[i], t) else D.PaintRow(r, list[i], t) end
			local rh = N(r:GetHeight()) or 44
			local foot = (#list > i and 16 or 0) + foot
			if (budget and i > 1 and y + rh + 4 > budget) or (room and y + rh + 4 + foot > room) then
				n = i - 1
				r:Hide()
			else
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -y)
				y = y + rh + 4
			end
		else
			r:Hide()
		end
	end
	f.lastN = n
	local run = type(W.FX) == "table" and type(W.FX.FareRun) == "function" and N(W.FX.FareRun()) or 0
	local runExtra = run >= 2 and 16 or 0
	if #list > n and (not room or y + 16 + runExtra + foot <= room) then
		f.more:SetWidth(wdt - 16) -- (2.8.2) the console's own width, as the rows and the run line
		f.more:ClearAllPoints()
		f.more:SetPoint("TOP", f, "TOP", 0, -y)
		f.more:SetText(W.Lf("+%d more in Wuber's Drive tab", #list - n))
		f.more:SetShown(true)
		y = y + 16
	else
		f.more:Hide()
	end
	if run >= 2 and (not room or y + 16 + foot <= room) then
		f.run:SetWidth(wdt - 16)
		f.run:ClearAllPoints()
		f.run:SetPoint("TOP", f, "TOP", 0, -y)
		f.run:SetText(W.Lf("Run of %d", run))
		f.run:SetShown(true)
		y = y + 16
	else
		f.run:Hide()
	end
	if placeGripTip(f, gripOn, y, wdt, room, foot) then y = y + 16 end
	local chipState = open and D.ReplyChipState() or nil
	local chipFits = chipState and (not room or y + 24 + foot <= room)
	if f.reply then
		if chipFits then
			f.reply:Paint()
			local cw = N(f.reply:GetWidth()) or 0
			if cw + 16 > wdt then
				grow = cw + 16 - (N(f.baseW) or 300)
				wdt = (N(f.baseW) or 300) + grow
				pauseW = math.floor((wdt - 16 - 2 * gap - gw) / 2)
				closeW = pauseW
				if math.max(needP, needC) > pauseW then
					-- (2.8.2) the longer word keeps the room it needs; the spare is shared
					local spare = math.floor((wdt - (16 + 2 * gap + gw + needP + needC)) / 2)
					pauseW, closeW = needP + spare, needC + spare
				end
				f.grow = grow
				anchorMini(f)
				for i = 1, 4 do f.rows[i]:SetWidth(wdt - 16) end
			end
			f.reply:ClearAllPoints()
			f.reply:SetPoint("TOP", f, "TOP", 0, -y)
			f.reply:SetShown(true)
			y = y + 24
		else
			f.reply:Hide()
		end
	end
	-- closed or stopped, Pause does nothing: hidden (not dimmed), and
	-- the line is 8 | gauge | gap | Open (or Start) | 8
	f.pause:SetShown(open)
	local gx = math.floor(wdt / 2)
	if open then
		f.close:SetWidth(closeW)
		-- unequal pills: the gauge stands in the middle of the room between them
		if pauseW ~= closeW then gx = math.floor((8 + pauseW + wdt - 8 - closeW) / 2 + 0.5) end
	else
		gx = 8 + math.floor(gw / 2 + 0.5)
		f.close:SetWidth(wdt - 16 - (f.fuel and (gw + gap) or 0))
	end
	f.pause:SetWidth(pauseW)
	-- the words after the widths: a label is fitted to the room its pill has now
	f.pause:SetLabel(pauseWord)
	f.pause:SetActive(open and canPause)
	f.close:SetLabel(closeWord)
	-- (2.4.8 crew-ready rule) closed in sell mode with the crew not in the group: Open shows disabled, as on the Drive
	-- screen (its tip and a click say why); the fill goes back to the console's own colour when it is live again
	if (f.close.inactive == true) ~= crewOff then
		f.close:SetActive(not crewOff)
		if not crewOff then f.close.fill:SetColor("raised") end
	end
	f.pause:ClearAllPoints()
	f.pause:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -y)
	f.close:ClearAllPoints()
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -y)
	if f.fuel then
		f.fuel:ClearAllPoints()
		f.fuel:SetPoint("CENTER", f, "TOPLEFT", gx, -(y + 15))
		-- (20 Nov hotfix) the gauge draws above the pills, so a pill can never cover the shard count
		pcall(f.fuel.SetFrameLevel, f.fuel, (tonumber(f.pause:GetFrameLevel()) or 0) + 3)
	end
	local mainY = -(y + PILL_H + 4)
	local mainW = math.max(40, wdt - 16 - gripRoom - iconRoom)
	placeGrip(f, gripOn, y)
	f.main:SetWidth(mainW)
	f.main:SetLabel(W.L["Main window"])
	f.main:ClearAllPoints()
	f.main:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + gripRoom, mainY)
	f.skip:ClearAllPoints()
	f.skip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(8 + ICON_W + ICON_GAP), mainY)
	f.skip:SetShown(skipOn)
	if skipOn and f.skip.wuberTipShown and type(T.RefreshTip) == "function" then T.RefreshTip(f.skip) end
	f.gift:ClearAllPoints()
	f.gift:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, mainY)
	f.gift:SetShown(giftOn)
	if giftOn and f.gift.wuberTipShown and type(T.RefreshTip) == "function" then T.RefreshTip(f.gift) end
	f:SetHeight(y + foot)
	if not f:IsShown() then f:Show() end
end
-- (a repaint only reads the driver's settings: they are looked up once for it, DR.CharOnce)
function D.UpdateMini()
	D._updatingMini = true
	local once = DR and DR.CharOnce
	local ok, r1, r2
	if type(once) == "function" then
		ok, r1, r2 = pcall(once, updateMini)
	else
		ok, r1, r2 = pcall(updateMini)
	end
	D._updatingMini = nil
	if not ok then error(r1, 0) end
	return r1, r2
end

---------------------------------------------------------------------------
-- Toasts and alerts
---------------------------------------------------------------------------

-- (2.3) a rider asks for a raincheck: DRIVE_ALERT(text, "raincheck", data), data =
-- { rideId, name } (or the ride id, then the name). A click opens "Give raincheck" for that ride.
local function raincheckAlert(text, data, name)
	local ride, who
	if type(data) == "table" then
		ride, who = S(data.rideId) or S(data.ride) or S(data.id), S(data.name) or S(data.rider)
	else
		ride, who = S(data), S(name)
	end
	local t = toast(text, "raincheck", function()
		if UI.ShowDrive then UI.ShowDrive("console") end
		if ride then D.ShowSheet("menu", { name = who or W.L["Rider"], key = who and W.Key(who), wuberRide = ride, iouOnly = true }) end
	end)
	if type(t) == "table" then t.tip = W.L["Click to give a raincheck: one summon later at no charge. It counts only once they accept."] end
	return t
end

-- What an alert is about, for the sound pack, when it does not say so itself (DR.Alert's moment).
local ALERT_MOMENT = { portal = "portal_call", shards = "shards_low", nonpayer = "no_payment", raincheck = "summon_failed", away = "paused", advert = "advert_time" }

W.Listen("DRIVE_ALERT", function(text, kind, data, name, moment)
	text = S(text)
	if not text then return end
	kind = S(kind) or "info"
	local t
	if kind == "raincheck" then
		t = raincheckAlert(text, data, name)
	else
		t = toast(text, kind, function()
			if UI.Show then UI.Show("drive") end
		end)
		if type(t) == "table" then t.tip = W.L["Click to open your driver console."] end
	end
	if not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then W.Sound("alert", UI.ToastIsNews(kind), moment or ALERT_MOMENT[kind]) end
	if kind == "portal" and type(UIErrorsFrame) == "table" and type(UIErrorsFrame.AddMessage) == "function" then
		pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, 1, 0.36, 0.48)
	end
	D.Refresh(true)
end)

W.Listen("DRIVE_BLOCKED", function(name, reason, auto)
	name = S(name)
	if not name then return end
	local text = auto and W.Lf("%s left without paying: blocked. Click to undo.", short(name))
		or W.Lf("%s is blocked (%s). Click to undo.", short(name), S(reason) or W.L["by hand"])
	local t = toast(text, auto and "nonpayer" or "blocked", function()
		dr("Unblacklist", name)
		toast(W.Lf("%s is unblocked", short(name)), "info")
		D.Refresh(true)
	end)
	if type(t) == "table" then t.tip = W.L["Click within 10 seconds to unblock them (your crew too)."] end
	D.Refresh(true)
end)

-- (may it open now?) the offer waits for the rules every self-opening card waits for (UI.MayOpen("crew"): a fight, a cinematic, the
-- first seconds after login, the world map, another card of ours); a later offer replaces a waiting one
W.Listen("DRIVE_OFFER", function(fromName, service)
	offerSeq = offerSeq + 1
	local waits = type(DR.pendingOffers) == "table" and DR.pendingOffers[W.Key(fromName) or "?"] or nil
	UI.WhenMayOpen("crew", function()
		if waits and not DR.pendingOffers[W.Key(fromName)] then return end -- (2.9.15) answered or over while it waited to open
		UI.CrewOffer(fromName, service)
	end, { key = "crew", every = 1 })
end)
-- the game puts it away (a fight, a cinematic): unanswered and not used up; it comes back when UI.MayOpen says so
W.Listen("MAYOPEN_CLOSED", function()
	local f = offerCard
	if not (f and f.from and W.Plain(Try(f, "IsShown")) == true) then return end
	local from, svc = f.from, f.service
	f.token = (f.token or 0) + 1 -- (its timers stop; the seconds it was seen stay in f.seen)
	f:Hide()
	f:SetAlpha(0)
	local seq = offerSeq
	-- (a moment later: the fight's flag is not always set yet when the event arrives)
	W.After(0.3, function()
		if offerSeq ~= seq then return end
		UI.WhenMayOpen("crew", function() UI.CrewOffer(from, svc, true) end, { key = "crew", every = 1 })
	end)
end)

-- the mini console and the minimap's gold flash follow the engine
W.Listen("DRIVE", function()
	if mini then mini.dirty = true end
	if UI.RefreshMinimap then
		local t = now()
		if t - (st.mmAt or 0) >= 0.5 then
			st.mmAt = t
			call(UI.RefreshMinimap)
		end
	end
end)

local function gph(copper)
	copper = N(copper) or 0
	if copper >= 10000 then
		local g = copper / 10000
		return W.Locale.Decimal(g >= 10 and tostring(math.floor(g + 0.5)) or (("%.1f"):format(g):gsub("%.0$", ""))) .. "g"
	end
	return money(copper)
end

local function fareToast(name, copper)
	copper = N(copper) or 0
	if copper <= 0 then return end
	local who = short(S(name) or W.L["Rider"])
	local rides, total = D.Today()
	local sum = dr("ShiftSummary")
	local open = type(sum) == "table" and N(sum.open) or 0
	local shiftTotal = 0
	if type(sum) == "table" then
		local sc = (N(sum.copper) or 0) + (N(sum.crewCopper) or 0)
		local sr = (N(sum.rides) or 0) + (N(sum.crewRides) or 0)
		shiftTotal = sc
		if sc > 0 or sr > 0 then
			total = math.max(total, sc)
			rides = math.max(rides, sr)
		end
	end
	local rideStr = W.Plural(rides, "%d rider", "%d riders")
	local text
	if open >= 1200 and shiftTotal > 0 then
		local rate = gph(shiftTotal / (open / 3600))
		text = W.Lf("+%s from %s. Tonight: %s · %s · %s", money(copper), who, money(total), rideStr, W.Lf("%s an hour", rate))
	else
		text = W.Lf("+%s from %s. Tonight: %s · %s", money(copper), who, money(total), rideStr)
	end
	toast(text, "paid", function()
		if UI.ShowDrive then UI.ShowDrive("console") end
	end)
end

W.Listen("DRIVE_PAID", function(name, copper, tip, cashierKey, mine, how)
	D.Refresh(true)
	if mini then mini.dirty = true end
	if mine and how == "t" and (N(copper) or 0) > 0 then
		fareToast(name, copper)
	end
	local e = st.screens.earnings
	if e and e.frame:IsShown() and e.update then call(e.update) end
end)

-- (2.9.0) the driving window's size changed: placed and painted again at the new size
W.Listen("SETTINGS", function(key)
	if key ~= "miniScale" then return end
	if mini then mini.dirty = true end
	W.Safe("drive mini", D.SyncMini)
end)

W.Listen("DRIVE_LOG", function()
	if mini then mini.dirty = true end
	local e = st.screens.earnings
	if e and e.frame:IsShown() and e.update then call(e.update) end
end)

local lastReqAt

local function requestToast(c)
	if type(c) ~= "table" then return end
	if DR.on == false or (DR.Role and DR.Role() ~= "driver") then return end
	local customers = DR and DR.customers
	if type(customers) == "table" then
		for _, other in pairs(customers) do
			if other ~= c and other.state ~= "lead" and other.state ~= "done" then return end
		end
	end
	local t = now()
	if lastReqAt and t - lastReqAt < 60 then return end
	lastReqAt = t
	local who = short(S(c.name) or W.L["Rider"])
	local place = S(c.forPlace) or S(c.station)
	if not place and DR and type(DR.ServedPlaces) == "function" then
		local sp = DR.ServedPlaces()
		if type(sp) == "table" then place = S(sp[1]) end
	end
	local price = N(c.price) or 0
	local text
	if place and price > 0 then
		text = W.Lf("%s asked for a summon to %s · %s", who, place, money(price))
	elseif place then
		text = W.Lf("%s asked for a summon to %s", who, place)
	elseif price > 0 then
		text = W.Lf("%s asked for a summon · %s", who, money(price))
	else
		text = W.Lf("%s asked for a summon", who)
	end
	if not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then
		W.Sound("found", nil, "ride_request")
		if type(FlashClientIcon) == "function" then pcall(FlashClientIcon) end
	end
	-- (a rider is waiting: never held back)
	toast(text, "ask", function()
		if UI.ShowDrive then UI.ShowDrive("console") end
	end, true)
end

W.Listen("DRIVE_REQUEST", requestToast)

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- Opens the window on the Drive tab and shows a screen there.
function UI.ShowDrive(screen, arg)
	screen = S(screen) or "console"
	if UI.Show and not (UI.IsShown and UI.IsShown() and UI.state and UI.state.tab == "Drive") then
		call(UI.Show, "drive")
	end
	if UI.state and UI.state.settingsOpen and UI.CloseSettings then call(UI.CloseSettings, true) end
	return D.ShowScreen(screen, arg) == true
end

function UI.DriveSlot() return D.Slot and D.Slot() or nil end

-- "Open · 2 riders · 1g 50s today" (nil when not driving at all)
function UI.DriveSummary()
	if dr("Lock") then return nil end
	local role = D.Role and D.Role() or nil
	if not role then return nil end
	-- the automatic pause (crew not complete, away, in an instance, on a flight) is a pause too
	local open, paused = dr("IsOpen") == true, dr("IsPaused") == true or dr("AutoPauseReason") ~= nil or dr("LeadClosed") ~= nil
	if K.RaidMode and K.RaidMode() then
		local q = dr("RaidQueue")
		local nq = type(q) == "table" and #q or 0
		return W.Lf("Raid summons: %s · %d waiting · %s tonight", open and (paused and W.L["paused"] or W.L["running"]) or W.L["stopped"], nq,
			D.RaidTonight and D.RaidTonight() or 0)
	end
	local list = dr("Sorted")
	local n = type(list) == "table" and #list or 0
	local _, copper = 0, 0
	if D.Today then _, copper = D.Today() end
	local state = open and (paused and W.L["Paused"] or W.L["Open"]) or W.L["Closed"]
	if not open and n == 0 and (copper or 0) == 0 then return W.L["Driving: closed"] end
	return W.Lf("Driving: %s · %s · %s today", state, W.Plural(n, "%d rider", "%d riders"), (copper or 0) > 0 and money(copper) or "0g")
end

-- the big button has a click for you (a summon, a trade, a thanks, the portal)
function UI.DriveWantsClick()
	if dr("Lock") then return false end
	local plan = DR.button and DR.button.plan or dr("Plan")
	if type(plan) ~= "table" or plan.paused then return false end
	return plan.type == "macro" or plan.type == "click" or plan.color == "alert"
end

-- The mini console's ticker runs only while the big button floats (review #27): nothing ticks
-- on a rider, or while the button is docked in the Drive tab or hidden. The button's own
-- placing (B.onPlace), its show / hide and the engine's DRIVE event start and stop it.
local miniTicker
function D.SyncMini()
	local want = miniWanted() ~= nil
	if want and not miniTicker then
		miniTicker = W.Every(1, function() W.Safe("drive mini", D.UpdateMini) end)
		if mini then mini.dirty = true end
		W.Safe("drive mini", D.UpdateMini)
	elseif want and miniTicker then
		W.Safe("drive mini", D.UpdateMini)
	elseif not want and miniTicker then
		if type(miniTicker) == "table" and miniTicker.Cancel then pcall(miniTicker.Cancel, miniTicker) end
		miniTicker = nil
		if mini and mini:IsShown() then mini:Hide() end
	end
	return want
end
function D.MiniTicking() return miniTicker ~= nil end

local hooked, hookedMap
local function hookButton()
	local B = DR.Button
	if type(B) == "table" and not B.wuberMiniHook then
		local before = B.onPlace
		B.onPlace = function(...)
			if type(before) == "function" then pcall(before, ...) end
			W.Safe("drive mini", D.SyncMini)
		end
		B.wuberMiniHook = true
	end
	local b = DR.button
	if not hooked and type(b) == "table" and type(b.HookScript) == "function" then
		hooked = true
		pcall(b.HookScript, b, "OnShow", function() W.Safe("drive mini", D.SyncMini) end)
		pcall(b.HookScript, b, "OnHide", function() W.Safe("drive mini", D.SyncMini) end)
		pcall(b.HookScript, b, "OnDragStart", startFollowing)
	end
	local map = rawget(_G, "WorldMapFrame")
	if not hookedMap and type(map) == "table" and type(map.HookScript) == "function" then
		hookedMap = true
		pcall(map.HookScript, map, "OnShow", function() W.Safe("drive mini", D.SyncMini) end)
		pcall(map.HookScript, map, "OnHide", function() W.Safe("drive mini", D.SyncMini) end)
	end
end

W.OnLogin(function()
	W.After(0.5, function()
		hookButton()
		W.Safe("drive mini", D.SyncMini)
	end)
end)
W.Listen("DRIVE", function()
	hookButton()
	if mini then mini.dirty = true end
	W.Safe("drive mini", D.SyncMini)
end)
W.Listen("SETTINGS", function(key)
	if key == nil or key == "advanced" or key == "drive" or key == "drive.autoReply"
		or key == "drive.autoInvite" or key == "drive.watchPublic" or key == "drive.whisperMode" or key == "drive.goal" then
		if mini then
			mini.dirty = true
			if mini:IsShown() then W.Safe("drive mini", D.UpdateMini) end
		end
	end
end)
W.Listen("DRIVE_MODE", function()
	if mini then
		mini.dirty = true
		if mini:IsShown() then W.Safe("drive mini", D.UpdateMini) end
	end
end)
W.On("PLAYER_REGEN_ENABLED", function() W.Safe("drive mini", D.SyncMini) end)

-- (2.9.0) GLOW UP: the chip follows the glow (a tier, a bar, a fade) and the setting "Show my GLOW UP" at once
local function glowRepaint()
	local m = st.mini
	if m then m.dirty = true end
	W.Safe("drive mini", D.UpdateMini)
	if type(D.Refresh) == "function" then D.Refresh(true) end
	if type(D.RefreshNow) == "function" then
		local ui = D.ui
		if ui and ui.root and ui.root:IsVisible() then D.RefreshNow() end
	end
end
W.Listen("DRIVE_GLOW", glowRepaint)
W.Listen("SETTINGS", function(key) if key == "glowMine" then glowRepaint() end end)
W.Listen("WUBER_HOUR_CHANGED", function()
	local m = st.mini
	if m then
		m.dirty = true
		if m:IsShown() then W.Safe("drive mini", D.UpdateMini) end
	end
end)
