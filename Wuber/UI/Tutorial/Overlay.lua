-- Module: UI.Tutorial.Overlay
-- Purpose: Highlight ring, bobbing pointer, dynamic step card, and celebration overlay for the First Ride Tutorial.
-- API: Mod.ShowStep, Mod.ShowCelebrate, Mod.HideAll, Mod.ResolveTarget, Mod.Frames
-- Internals: buildRing, buildPointer, buildCard, buildCelebrate, stopGroup, wrapH, findEatsFrame, driverConsole, isProtected
-- Uses: UI.Kit, UI.Window, UI.Tutorial.Data
-- Later: UI.Driver.Console (W.Driver.ui.console), UI.Eats.Card / UI.Eats.Console (Home content holder when built)
-- Events: (none)
-- Standalone: no
-- Test: tests/tutorial/tutorial_test.lua
-- From: new in Wuber 2.9.0
--
local _, W = ...
local Mod = W.Module("UI.Tutorial.Overlay", { "UI.Kit", "UI.Window", "UI.Tutorial.Data" })
local KitMod = W.Mod("UI.Kit")
local WindowMod = W.Mod("UI.Window")
local DataMod = W.Mod("UI.Tutorial.Data")
local ui = KitMod.ui
local screens = WindowMod.screens
local N = KitMod.N
local WIN_W = KitMod.WIN_W
local safeScript = KitMod.safeScript
local T = W.Theme
local Try = T.Try
local UI = W.UI

local CARD_W, CARD_BASE_H = WIN_W - 24, 128
local TITLE_LINE = 18
local SECONDARY_W, SECONDARY_GAP = 200, 6 -- the secondary pill's own row above Skip and Next
-- the celebration's sparkle row: a strip at the card's top with no words in it (text always sits on the solid card,
-- nothing moves behind it); the dots only fade, they never travel
local CELEBRATE_H, SPARKLE_ROW = 150, 16
local SPARKLE_OFFSETS = {
	{ x = -100, color = "glow" },
	{ x = -60, color = "accent" },
	{ x = -20, color = "white" },
	{ x = 20, color = "white" },
	{ x = 60, color = "accent" },
	{ x = 100, color = "glow" },
}

local frames = {
	ring = nil,
	pointer = nil,
	card = nil,
	celebrate = nil,
	sparkles = {},
}

local function wrapH(n, size)
	return n * T.DrawnSize(size) + (n - 1) * T.Spacing(size)
end

local function stopGroup(ag)
	if ag and type(ag.Stop) == "function" then
		pcall(ag.Stop, ag)
	end
end

local function playGroup(ag)
	if ag and not T.ReduceMotion() and type(ag.Play) == "function" then
		pcall(ag.Play, ag)
	end
end

local function tabButton(name)
	if type(ui.tabs) ~= "table" then return nil end
	for _, tab in ipairs(ui.tabs) do
		if tab and tab.name == name and tab.button then
			return tab.button
		end
	end
	return nil
end

local function isShownFrame(f)
	if not f then return false end
	if type(f.IsVisible) == "function" then
		local ok, vis = pcall(f.IsVisible, f)
		if ok then return vis == true end
	end
	if type(f.IsShown) == "function" then
		local ok, sh = pcall(f.IsShown, f)
		if ok then return sh == true end
	end
	return false
end

-- the Wuber Eats card and console on Ride home (Eats.HomeSlot puts the card on Home's scrolled content)
local function findEatsFrame(kind)
	local home = screens.home
	local holder = home and home.content
	local card = holder and holder.wuberEatsCard
	local con = card and card.conHolder and card.conHolder.wuberEatsConsole
	if con and isShownFrame(con) then
		if kind == "eats_deliver" and con.deliver then return con.deliver end
		if kind == "eats_menu" and (con.waterReady or con.foodReady) then return con.waterReady or con.foodReady end
		return con
	end
	return card
end

-- the driver console view (UI.Driver.Console keeps it in W.Driver.ui.console)
local function driverConsole()
	local D = W.Driver
	local dui = type(D) == "table" and D.ui or nil
	return type(dui) == "table" and dui.console or nil
end

-- a protected (secure) frame, or one anchored to one: the marks never take an anchor on it
local function isProtected(f)
	if type(f) ~= "table" or type(f.IsProtected) ~= "function" then return false end
	local ok, p = pcall(f.IsProtected, f)
	return ok and p and true or false
end

-- Safely resolves a tutorial target key to a real, plain (never secure) Wuber frame on screen, else ui.win.
function Mod.ResolveTarget(targetKey)
	local win = ui.win
	local candidate = nil
	if targetKey == "home_search" then
		candidate = screens.home and screens.home.search
	elseif targetKey == "confirm_req" then
		-- the visible main button (the secure WuberRequestButton lies over it and is never a target)
		candidate = screens.confirm and screens.confirm.request
	elseif targetKey == "ride_portal" then
		candidate = (screens.found and screens.found.hero) or (screens.found and screens.found.action)
	elseif targetKey == "ride_pay" then
		candidate = (screens.found and screens.found.pay) or (screens.found and screens.found.action)
	elseif targetKey == "drive_open" then
		local con = driverConsole()
		candidate = (con and isShownFrame(con.open) and con.open) or tabButton("Drive")
	elseif targetKey == "drive_price" then
		local con = driverConsole()
		candidate = con and con.fare
	elseif targetKey == "drive_queue" then
		local con = driverConsole()
		candidate = con and con.qcards and con.qcards[1]
	elseif targetKey == "drive_cast" then
		-- the summon button (WuberDriveButton) is secure: the card points with words only
		candidate = nil
	elseif targetKey == "eats_card" or targetKey == "eats_menu" or targetKey == "eats_deliver" then
		candidate = findEatsFrame(targetKey)
	end
	if candidate and not isProtected(candidate) and isShownFrame(candidate) then
		return candidate
	end
	return win
end

local function buildRing()
	local win = ui.win
	if not win then return nil end
	local r = CreateFrame("Frame", "WuberTutorialRing", win)
	r:SetFrameStrata(ui.strata or "HIGH")
	r:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 90)
	r:EnableMouse(false)
	r.edge = T.Outline(r, "glow", 2)
	r.ag = r:CreateAnimationGroup()
	r.ag:SetLooping("BOUNCE")
	local a = r.ag:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.35)
	a:SetDuration(0.8)
	r:Hide()
	return r
end

local function buildPointer()
	local win = ui.win
	if not win then return nil end
	local p = CreateFrame("Frame", "WuberTutorialPointer", win)
	p:SetSize(24, 24)
	p:SetFrameStrata(ui.strata or "HIGH")
	p:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 91)
	p:EnableMouse(false)
	local tex = p:CreateTexture(nil, "OVERLAY")
	tex:SetAllPoints(p)
	local r, g, b = T.RGB("glow")
	tex:SetColorTexture(r, g, b, 0.9)
	p.dot = tex
	p.ag = p:CreateAnimationGroup()
	p.ag:SetLooping("BOUNCE")
	local move = p.ag:CreateAnimation("Translation")
	move:SetOffset(0, 6)
	move:SetDuration(0.6)
	p:Hide()
	return p
end

local function buildCard()
	local win = ui.win
	if not win then return nil end
	local c = CreateFrame("Frame", "WuberTutorialCard", win)
	c:SetSize(CARD_W, CARD_BASE_H)
	c:SetFrameStrata(ui.strata or "HIGH")
	c:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 92)
	c:SetClampedToScreen(true)
	c:EnableMouse(true)

	c.card = T.Card(c, CARD_W, CARD_BASE_H, { colour = { 0.09, 0.08, 0.17, 1 }, radius = 16, border = "accent" })
	c.card:SetAllPoints(c)
	local host = c.card

	c.step = T.Text(host, "caption", "glow", "LEFT", "bold")
	c.step:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -12)

	c.title = T.Text(host, "body", "white", "LEFT", "bold")
	c.title:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -28)
	c.title:SetWidth(CARD_W - 32)
	Try(c.title, "SetWordWrap", true)

	c.text = T.Text(host, "sub", "muted", "LEFT", "regular")
	c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -5)
	c.text:SetWidth(CARD_W - 32)
	Try(c.text, "SetWordWrap", true)
	Try(c.text, "SetMaxLines", 0)

	-- Skip and Next/Done on the bottom row; the secondary pill (Practice, Drive, Eats) on its own row above them, so a long
	-- translation ("Entraînement") never shares the row's width.
	local nextW = 76
	for _, word in ipairs({ W.L["Next"], W.L["Done"] }) do
		nextW = math.max(nextW, math.min(96, math.ceil(N(T.FitWidth(nil, word, "sub", "medium")) or 0) + 22))
	end
	c.next = T.Pill(host, W.L["Next"], "primary", nextW, 28)
	c.next:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -12, 10)
	T.Box(c.next.label, c.next, { min = 76, max = 96, pad = 22, flow = true })
	T.Reserve(c.next, { W.L["Next"], W.L["Done"] })

	c.skip = T.Pill(host, W.L["Skip"], "ghost", 68, 28)
	c.skip:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 12, 10)
	c.skip.label:SetTextColor(T.RGB("muted"))
	T.Box(c.skip.label, c.skip, { min = 64, max = 112, pad = 20 })

	c.secondary = T.Pill(host, W.L["Practice"], "dark", SECONDARY_W, 28)
	c.secondary:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 12, 10 + 28 + SECONDARY_GAP)
	T.Box(c.secondary.label, c.secondary, { min = 68, max = SECONDARY_W, pad = 18, flow = true })
	T.Reserve(c.secondary, { W.L["Practice"], W.L["Drive"], W.L["Eats"] })
	c.secondary:Hide()

	-- Slide-in entrance using Translation + Alpha (never Scale on a frame holding text).
	c.enterAg = c:CreateAnimationGroup()
	local tr = c.enterAg:CreateAnimation("Translation")
	tr:SetOffset(0, -10)
	tr:SetDuration(0.22)
	local al = c.enterAg:CreateAnimation("Alpha")
	al:SetFromAlpha(0)
	al:SetToAlpha(1)
	al:SetDuration(0.22)

	c:Hide()
	return c
end

local function buildCelebrate()
	local win = ui.win
	if not win then return nil end
	local f = CreateFrame("Frame", "WuberTutorialCelebrate", win)
	f:SetSize(CARD_W, CELEBRATE_H)
	f:SetFrameStrata(ui.strata or "HIGH")
	f:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 93)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetPoint("CENTER", win, "CENTER", 0, 0)

	f.card = T.Card(f, CARD_W, CELEBRATE_H, { colour = { 0.10, 0.08, 0.20, 1 }, radius = 16, border = "glow" })
	f.card:SetAllPoints(f)

	local copy = DataMod.Celebrate()
	f.title = T.Text(f.card, "body", "white", "CENTER", "bold")
	f.title:SetPoint("TOP", f, "TOP", 0, -(SPARKLE_ROW + 20))
	f.title:SetWidth(CARD_W - 32)
	Try(f.title, "SetWordWrap", true)
	f.title:SetText(copy.title)

	f.text = T.Text(f.card, "sub", "muted", "CENTER", "regular")
	f.text:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
	f.text:SetWidth(CARD_W - 32)
	Try(f.text, "SetWordWrap", true)
	Try(f.text, "SetMaxLines", 0)
	f.text:SetText(copy.text)

	f.done = T.Pill(f.card, W.L["Done"], "primary", 92, 28)
	f.done:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
	T.Box(f.done.label, f.done, { min = 84, max = 128, pad = 28 })
	T.Tip(f.done, W.L["Done"], W.L["Close the celebration card."])

	-- 6 small sparkle dots in their own row above the title: alpha only, no words under or over them
	frames.sparkles = {}
	for i, sp in ipairs(SPARKLE_OFFSETS) do
		local dot = CreateFrame("Frame", nil, f)
		dot:SetSize(8, 8)
		dot:SetPoint("CENTER", f, "TOP", sp.x, -SPARKLE_ROW)
		dot:EnableMouse(false)
		local tex = dot:CreateTexture(nil, "OVERLAY")
		tex:SetAllPoints(dot)
		local r, g, b = T.RGB(sp.color)
		tex:SetColorTexture(r, g, b, 0.95)
		local ag = dot:CreateAnimationGroup()
		ag:SetLooping("BOUNCE")
		local al = ag:CreateAnimation("Alpha")
		al:SetFromAlpha(0.25)
		al:SetToAlpha(1)
		al:SetDuration(0.75 + i * 0.08)
		dot.ag = ag
		frames.sparkles[i] = dot
	end

	f.enterAg = f:CreateAnimationGroup()
	local tr = f.enterAg:CreateAnimation("Translation")
	tr:SetOffset(0, -10)
	tr:SetDuration(0.25)
	local al = f.enterAg:CreateAnimation("Alpha")
	al:SetFromAlpha(0)
	al:SetToAlpha(1)
	al:SetDuration(0.25)

	f:Hide()
	return f
end

local function ensureFrames()
	if not ui.win then return false end
	if not frames.ring then frames.ring = buildRing() end
	if not frames.pointer then frames.pointer = buildPointer() end
	if not frames.card then frames.card = buildCard() end
	if not frames.celebrate then frames.celebrate = buildCelebrate() end
	return frames.card ~= nil
end

-- Stops all animations and hides every tutorial overlay frame.
function Mod.HideAll()
	if frames.ring then
		stopGroup(frames.ring.ag)
		frames.ring:Hide()
	end
	if frames.pointer then
		stopGroup(frames.pointer.ag)
		frames.pointer:Hide()
	end
	if frames.card then
		stopGroup(frames.card.enterAg)
		frames.card:Hide()
	end
	if frames.celebrate then
		stopGroup(frames.celebrate.enterAg)
		frames.celebrate:Hide()
	end
	for _, dot in ipairs(frames.sparkles) do
		stopGroup(dot.ag)
		dot:Hide()
	end
end

-- the docked summon button pieces drawn above every window (read only: their place is asked, never changed)
local DOCKED = { "WuberDriveButton", "WuberDriveMini" }
local function rect(f)
	local l, r, t, b = Try(f, "GetLeft"), Try(f, "GetRight"), Try(f, "GetTop"), Try(f, "GetBottom")
	l, r, t, b = N(l), N(r), N(t), N(b)
	if not (l and r and t and b) then return nil end
	local s = N(Try(f, "GetEffectiveScale")) or 1
	return l * s, r * s, t * s, b * s
end
local function underDocked(c)
	local cl, cr, ct, cb = rect(c)
	if not cl then return false end
	for _, name in ipairs(DOCKED) do
		local d = rawget(_G, name)
		if d and isShownFrame(d) then
			local dl, dr, dt, db = rect(d)
			if dl and dl < cr and dr > cl and db < ct and dt > cb then return true end
		end
	end
	return false
end

-- Shows one tutorial step card and anchors the highlight ring and pointer to its target.
function Mod.ShowStep(opts)
	if type(opts) ~= "table" or not ensureFrames() then return false end
	local win = ui.win
	local step = opts.step
	if not step then return false end

	if frames.celebrate then
		stopGroup(frames.celebrate.enterAg)
		frames.celebrate:Hide()
	end
	for _, dot in ipairs(frames.sparkles) do
		stopGroup(dot.ag)
		dot:Hide()
	end

	local c = frames.card
	local index = tonumber(opts.index) or 1
	local total = tonumber(opts.total) or 1
	local isLast = index >= total
	c.step:SetText(index .. " / " .. total)
	c.title:SetText(step.title)
	c.text:SetText(step.text)
	c.next:SetLabel(isLast and W.L["Done"] or W.L["Next"])

	local tl = T.ParaLines(step.title, "body", "bold", CARD_W - 32)
	local xl = T.ParaLines(step.text, T.SIZE.sub, "regular", CARD_W - 32)
	local texth = wrapH(xl, "sub")
	local h = CARD_BASE_H + (tl - 1) * math.max(TITLE_LINE, wrapH(2, "body") - T.DrawnSize("body")) + math.max(0, texth - wrapH(2, "sub"))
	local hasSecondary = opts.secondaryLabel and type(opts.onSecondary) == "function"
	if hasSecondary then h = h + 28 + SECONDARY_GAP end
	c:SetHeight(h)

	safeScript(c.next, "OnClick", function()
		if type(opts.onNext) == "function" then opts.onNext() end
	end)
	safeScript(c.skip, "OnClick", function()
		if type(opts.onSkip) == "function" then opts.onSkip() end
	end)
	T.Tip(c.next, isLast and W.L["Done"] or W.L["Next"], isLast and W.L["Finish the tutorial."] or W.L["Go to the next step."])
	T.Tip(c.skip, W.L["Skip"], W.L["Hide this tutorial. Type /wuber tutorial to replay it."])

	if hasSecondary then
		c.secondary:SetLabel(opts.secondaryLabel)
		safeScript(c.secondary, "OnClick", function() opts.onSecondary() end)
		T.Tip(c.secondary, opts.secondaryLabel, opts.secondaryTip or opts.secondaryLabel)
		c.secondary:Show()
	else
		c.secondary:Hide()
	end

	-- (the practice card is up: no marks, and the card at the bottom, under the practice card at the top)
	local target = opts.practicing and win or Mod.ResolveTarget(step.target)
	local wt = N(win:GetTop()) or KitMod.WinH()
	local wb = N(win:GetBottom()) or 0
	local ty = wt
	if target and type(target.GetCenter) == "function" then
		local ok, _, cy = pcall(target.GetCenter, target)
		if ok then ty = N(cy) or wt end
	end

	c:SetFrameStrata(ui.strata or "HIGH")
	c:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 92)
	-- inside the window: at the bottom when the target is in the top half, else at the top; a step with no plain target (the
	-- secure summon button, a frame not on screen) at the top. The docked summon button (WuberDriveButton, WuberDriveMini) sits
	-- above every window (FULLSCREEN_DIALOG): the card takes the other place when its first place would lie under one of them.
	local function placeAt(bottom)
		c:ClearAllPoints()
		if bottom then
			c:SetPoint("BOTTOM", win, "BOTTOMLEFT", WIN_W / 2, (type(UI.TabBottom) == "function" and UI.TabBottom() or 40) + 8)
		else
			c:SetPoint("TOP", win, "TOPLEFT", WIN_W / 2, -((N(W.UI.HEAD_ROW) or 44) + 8))
		end
	end
	local bottom = opts.practicing or (target ~= win and ty > (wt + wb) / 2)
	placeAt(bottom)
	if underDocked(c) then
		placeAt(not bottom)
		if underDocked(c) then placeAt(bottom) end
	end
	local ring = frames.ring
	local pointer = frames.pointer
	if target and target ~= win then
		ring:SetFrameStrata(ui.strata or "HIGH")
		ring:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 90)
		ring:ClearAllPoints()
		ring:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
		ring:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
		ring:Show()
		stopGroup(ring.ag)
		playGroup(ring.ag)

		pointer:SetFrameStrata(ui.strata or "HIGH")
		pointer:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 91)
		pointer:ClearAllPoints()
		-- Anchor above target when target is in the lower half of the window so the pointer never clips offscreen.
		if ty < (wt + wb) / 2 then
			pointer:SetPoint("BOTTOM", target, "TOP", 0, 6)
		else
			pointer:SetPoint("TOP", target, "BOTTOM", 0, -6)
		end
		pointer:Show()
		stopGroup(pointer.ag)
		playGroup(pointer.ag)
	else
		stopGroup(ring.ag)
		ring:Hide()
		stopGroup(pointer.ag)
		pointer:Hide()
	end

	local wasShown = c:IsShown()
	c:Show()
	stopGroup(c.enterAg)
	if not wasShown then
		playGroup(c.enterAg)
	end
	return true
end

-- Shows the celebration card with non-text sparkle animations.
function Mod.ShowCelebrate(onDone)
	if not ensureFrames() then return false end
	if frames.ring then
		stopGroup(frames.ring.ag)
		frames.ring:Hide()
	end
	if frames.pointer then
		stopGroup(frames.pointer.ag)
		frames.pointer:Hide()
	end
	if frames.card then
		stopGroup(frames.card.enterAg)
		frames.card:Hide()
	end

	local f = frames.celebrate
	local copy = DataMod.Celebrate()
	f.title:SetText(copy.title)
	f.text:SetText(copy.text)
	f:SetFrameStrata(ui.strata or "HIGH")
	f:SetFrameLevel((N(ui.win:GetFrameLevel()) or 0) + 93)
	safeScript(f.done, "OnClick", function()
		if type(onDone) == "function" then onDone() end
	end)
	f:Show()
	stopGroup(f.enterAg)
	playGroup(f.enterAg)
	for _, dot in ipairs(frames.sparkles) do
		dot:Show()
		stopGroup(dot.ag)
		playGroup(dot.ag)
	end
	return true
end

-- Returns the overlay frames table for inspection in tests.
function Mod.Frames()
	return frames
end
