-- Module: UI.Wrapped.Prompt
-- Purpose: One-time "Your Wuber Wrapped is ready" pop-up card during 20 Dec - 15 Jan.
-- API: Mod.PromptDue, Mod.ShowPrompt, Mod.HidePrompt, Mod.PromptShown, Mod.PromptCard, Mod.Block, W.UI.Wrapped.{PromptDue,ShowPrompt,HidePrompt,PromptShown}
-- Internals: markSeen, hideNow, dismiss, openStory, layout, place, buildCard, fitTitle, gameHid, gameHidRetry, loginCheck, schedule
-- Uses: UI.Kit, UI.Wrapped.Data, UI.Wrapped.Story
-- Later: UI.WhatsNew (PlaceBeside if available)
-- Events: listens On PLAYER_REGEN_DISABLED, Listen RIDE, Listen MAYOPEN_CLOSED, login; fires (none)
-- Standalone: yes
-- Test: tests/ui/wrapped_ui_test.lua
-- From: new in Wuber 2.8.2
--
-- Saved: W.db.wrapped2026Seen = true when the player opens, dismisses, or closes the card.
-- Nothing is sent. No OnUpdate is attached to the prompt card.

local _, W = ...
local Mod = W.Module("UI.Wrapped.Prompt", { "UI.Kit", "UI.Wrapped.Data", "UI.Wrapped.Story" })
local KitMod = W.Mod("UI.Kit")
local DataMod = W.Mod("UI.Wrapped.Data")
local StoryMod = W.Mod("UI.Wrapped.Story")
local safeScript = KitMod.safeScript
local T = W.Theme
local N = W.Num

local K = { W = 300, PAD = 16, TOP = 56, FOOT = 100, MINH = 176, LOGIN_DELAY = 6, RETRY = 10, SLOW = 30, TRIES = 60 }

-- the login try: blocked (a fight, a dungeon, a ride, another card up) means try again later this session
local st = { pending = false, tries = 0, waiting = false }

local card

---------------------------------------------------------------------------
-- Guards
---------------------------------------------------------------------------

-- Returns nil when clear to show the pop-up, or a reason string when blocked.
function Mod.Block()
	if type(InCombatLockdown) == "function" and InCombatLockdown() then return "combat" end
	if type(IsInInstance) == "function" and IsInInstance() then return "instance" end
	if KitMod and type(KitMod.rideActive) == "function" and KitMod.rideActive() then return "ride" end
	if type(UnitOnTaxi) == "function" and UnitOnTaxi("player") then return "flight" end
	local UI = W.UI
	if type(UI) == "table" and type(UI.MayOpen) == "function" then
		local okGate, gate = UI.MayOpen("yearWrapped")
		if not okGate then return gate or "other" end
	end
	return nil
end

-- Returns true when the one-time 2026 Wrapped pop-up should be shown.
function Mod.PromptDue(nowTs)
	if type(W.db) ~= "table" or W.db.wrapped2026Seen == true then return false end
	if not (DataMod and type(DataMod.IsWindow) == "function" and DataMod.IsWindow(nowTs)) then
		return false
	end
	if type(DataMod.Build) ~= "function" then return false end
	local data = DataMod.Build(DataMod.YEAR, nowTs)
	if not data or data.empty then return false end
	return true
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

local function markSeen()
	st.pending = false
	if type(W.db) == "table" then
		W.db.wrapped2026Seen = true
	end
end

local function hideNow()
	if not card then return end
	if card.sheet and type(card.sheet.Close) == "function" then
		card.sheet:Close(true)
	end
	card:Hide()
end

local function dismiss()
	markSeen()
	if card and card:IsShown() and card.sheet and type(card.sheet.Close) == "function" then
		card.sheet:Close()
	else
		hideNow()
	end
end

local function openStory()
	markSeen()
	hideNow()
	local story = StoryMod or W.Mod("UI.Wrapped.Story")
	if type(story) == "table" and type(story.Open) == "function" then
		story.Open()
	end
end

---------------------------------------------------------------------------
-- Card layout & construction (compact dark + gold, zero OnUpdate)
---------------------------------------------------------------------------

local function layout(c)
	local subH = c.sub and (tonumber(c.sub.paraH) or N(c.sub:GetHeight()) or 0) or 0
	local h = math.max(K.MINH, K.TOP + (c.titleExtra or 0) + subH + 12 + K.FOOT)
	c:SetSize(K.W, h)
	if c.sheet then
		c.sheet:SetSize(K.W, h)
		c.sheet:ClearAllPoints()
		c.sheet:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		if c.sub and c.sheet.body then
			c.sub:ClearAllPoints()
			c.sub:SetPoint("TOPLEFT", c.sheet.body, "TOPLEFT", K.PAD, 0)
		end
	end
	return K.W, h
end

local function place(c)
	local w, h = layout(c)
	local WN = W.Mod("UI.WhatsNew")
	if type(WN) == "table" and type(WN.PlaceBeside) == "function" and WN.PlaceBeside(c, w, h) then
		return true
	end
	c:ClearAllPoints()
	c:SetPoint("TOP", UIParent, "TOP", 0, -120)
	return true
end

local function fitTitle(c, t)
	if not (c.sheet and c.title) then return end
	c.sheet:SetTitle(t)
	local room = K.W - 16 - 56
	local wide = (N(T.TextWidth and T.TextWidth(c.title, t)) or 0) > room - 1
	pcall(c.title.SetWordWrap, c.title, wide)
	pcall(c.title.SetMaxLines, c.title, wide and 2 or 1)
	if wide and not c.titleLine then
		c.titleLine = math.ceil(N(c.title:GetStringHeight()) or 0)
	end
	c.titleExtra = wide and ((c.titleLine and c.titleLine > 0 and c.titleLine or 20) + 2) or 0
	if c.sheet.card then
		c.sheet.card.topPad = K.TOP + c.titleExtra
		if c.sheet.card.layFoot then c.sheet.card.layFoot() end
	end
end

local function buildCard()
	if card then return card end
	local c = CreateFrame("Frame", "WuberWrappedPromptCard", UIParent)
	c:SetFrameStrata("FULLSCREEN_DIALOG")
	c:SetSize(K.W, K.MINH)
	c:SetClampedToScreen(true)

	local sc = T.SheetCard(c, K.W, K.MINH, W.L["Your Wuber Wrapped is ready"])
	sc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.sheet = sc
	c.title, c.close = sc.title, sc.close

	c.sub = T.Para(sc.body, "sub", "white", K.W - 2 * K.PAD)
	c.sub:SetPara(W.L["See your 2026 rides, gold, and highlights."])

	-- Primary gold button: Open Wrapped.
	c.openBtn = sc:MainButton(W.L["Open Wrapped"], openStory)
	if c.openBtn then
		if c.openBtn.bg and c.openBtn.bg.SetVertexColor then
			pcall(c.openBtn.bg.SetVertexColor, c.openBtn.bg, 0.92, 0.72, 0.20, 1)
		end
		if c.openBtn.text and c.openBtn.text.SetTextColor then
			pcall(c.openBtn.text.SetTextColor, c.openBtn.text, 0.08, 0.06, 0.02, 1)
		end
		T.Tip(c.openBtn, W.L["Open Wrapped"], W.L["Open your 2026 Wuber Wrapped highlights."])
	end

	-- Secondary button: Not now.
	c.notNow = sc:Link(W.L["Not now"], dismiss)
	if c.notNow then
		T.Tip(c.notNow, W.L["Not now"], W.L["Dismiss this Wrapped invitation."])
	end

	-- Close (X) button.
	if c.close then
		T.Press(c.close)
		safeScript(c.close, "OnClick", dismiss)
		T.Tip(c.close, W.L["Close"], W.L["Dismiss this Wrapped invitation."])
	end

	sc:HookScript("OnHide", function() c:Hide() end)
	c:Hide()
	card = c
	return c
end

function Mod.PromptCard()
	return card or buildCard()
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------

function Mod.PromptShown()
	return card ~= nil and card:IsShown() == true
end

function Mod.HidePrompt()
	hideNow()
end

function Mod.ShowPrompt(force)
	if not force and (not Mod.PromptDue() or Mod.Block()) then
		return false
	end
	local c = buildCard()
	fitTitle(c, W.L["Your Wuber Wrapped is ready"])
	c.sub:SetPara(W.L["See your 2026 rides, gold, and highlights."])
	place(c)
	if not c:IsShown() then
		if c.sheet and type(c.sheet.Open) == "function" then
			c.sheet:Open()
		end
		c:Show()
	end
	return true
end

---------------------------------------------------------------------------
-- Events & login check
---------------------------------------------------------------------------

local function gameHid()
	if card and card:IsShown() then
		hideNow()
	end
end

local schedule
local function loginCheck()
	st.waiting = false
	if not st.pending then return end
	if card and card:IsShown() then return end
	if not Mod.PromptDue() then
		st.pending = false
		return
	end
	if Mod.Block() or not Mod.ShowPrompt() then
		st.tries = st.tries + 1
		schedule(st.tries < K.TRIES and K.RETRY or K.SLOW)
	end
end

schedule = function(secs)
	if st.waiting or type(W.After) ~= "function" then return end
	st.waiting = true
	W.After(secs, loginCheck)
end

W.OnLogin(function()
	st.pending = true
	st.tries = 0
	schedule(K.LOGIN_DELAY)
end)

-- the game hid the pop-up before the player answered: not seen, it comes back when the rules allow
local function gameHidRetry()
	local was = card and card:IsShown()
	gameHid()
	if was and st.pending and not (type(W.db) == "table" and W.db.wrapped2026Seen == true) then
		st.tries = 0
		schedule(K.RETRY)
	end
end

W.On("PLAYER_REGEN_DISABLED", gameHidRetry)
W.Listen("MAYOPEN_CLOSED", function(reason)
	if reason == "cinematic" then gameHidRetry() end
end)
W.Listen("RIDE", function()
	if card and card:IsShown() and KitMod and type(KitMod.rideActive) == "function" and KitMod.rideActive() then
		gameHidRetry()
	end
end)

---------------------------------------------------------------------------
-- Shared namespace
---------------------------------------------------------------------------

W.UI = W.UI or {}
W.UI.Wrapped = W.UI.Wrapped or {}
W.UI.Wrapped.PromptDue = Mod.PromptDue
W.UI.Wrapped.ShowPrompt = Mod.ShowPrompt
W.UI.Wrapped.HidePrompt = Mod.HidePrompt
W.UI.Wrapped.PromptShown = Mod.PromptShown
