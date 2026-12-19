-- Module: UI.Tutorial.Practice
-- Purpose: Self-contained local practice ride card inside WuberFrame (no network, no chat, no saved rides).
-- API: Mod.Start, Mod.Stop, Mod.Advance, Mod.State, Mod.Card
-- Internals: buildCard, renderStage, factionDest
-- Uses: UI.Kit, UI.Window, UI.Tutorial.Data
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/tutorial/tutorial_test.lua
-- From: new in Wuber 2.9.0
--
local _, W = ...
local Mod = W.Module("UI.Tutorial.Practice", { "UI.Kit", "UI.Window", "UI.Tutorial.Data" })
local KitMod = W.Mod("UI.Kit")
local DataMod = W.Mod("UI.Tutorial.Data")
local ui = KitMod.ui
local N = KitMod.N
local WIN_W = KitMod.WIN_W
local safeScript = KitMod.safeScript
local T = W.Theme
local Try = T.Try

local CARD_W, CARD_H = WIN_W - 36, 134

local STAGES = {
	ready = 1,
	portal = 2,
	trade = 3,
	complete = 4,
}

local state = {
	active = false,
	stage = "ready",
	card = nil,
	onStage = nil,
	onComplete = nil,
}

local function factionDest()
	local fn = rawget(_G, "UnitFactionGroup")
	if type(fn) == "function" then
		local ok, group = pcall(fn, "player")
		if ok and type(group) == "string" then
			local plain = type(W.Plain) == "function" and W.Plain(group) or group
			if plain == "Horde" then return "Orgrimmar" end
		end
	end
	return "Stormwind"
end

local function stageWords(stage)
	local dest = factionDest()
	if stage == "ready" then
		return {
			status = ("%s - %s - %s"):format(W.L["Practice driver"], dest, "1g"), -- (no words of its own: not a locale key)
			detail = W.L["No messages are sent in practice mode."],
			button = W.L["Summon me (practice)"],
			buttonTipTitle = W.L["Summon me (practice)"],
			buttonTip = W.L["Try the ride steps locally without sending anything."],
		}
	elseif stage == "portal" then
		return {
			status = W.L["Practice portal ready"],
			detail = ("%s -> %s"):format(W.L["Practice driver"], dest),
			button = W.L["Click practice portal"],
			buttonTipTitle = W.L["Click practice portal"],
			buttonTip = W.L["Step through the practice portal to arrive."],
		}
	elseif stage == "trade" then
		return {
			status = W.L["Practice arrival"],
			detail = ("%s (%s)"):format(W.L["Practice driver"], "1g"),
			button = W.L["Trade practice driver"],
			buttonTipTitle = W.L["Trade practice driver"],
			buttonTip = W.L["Practice finishing the ride with a local trade step."],
		}
	end
	return {
		status = W.L["Practice complete!"],
		detail = W.L["You know the whole trip now. Enjoy the ride!"],
		button = W.L["Done"],
		buttonTipTitle = W.L["Done"],
		buttonTip = W.L["Close the practice card."],
	}
end

local function renderStage(card)
	if not card then return end
	local w = stageWords(state.stage)
	card.status:SetText(w.status)
	card.detail:SetText(w.detail)
	if card.action then
		card.action:SetLabel(w.button)
		card.action:Show()
		card.actionTipTitle = w.buttonTipTitle
		card.actionTipText = w.buttonTip
	end
	local win = ui.win
	if win then
		card:SetFrameStrata(ui.strata or "HIGH")
		card:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 85)
	end
end

local function buildCard()
	local win = ui.win
	if not win then return nil end
	local f = CreateFrame("Frame", "WuberTutorialPracticeCard", win)
	f:SetSize(CARD_W, CARD_H)
	f:SetFrameStrata(ui.strata or "HIGH")
	f:SetFrameLevel((N(win:GetFrameLevel()) or 0) + 85)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetPoint("TOP", win, "TOPLEFT", WIN_W / 2, -56)

	f.card = T.Card(f, CARD_W, CARD_H, { colour = { 0.10, 0.09, 0.20, 1 }, radius = 14, border = "glow" })
	f.card:SetAllPoints(f)

	f.badge = T.Text(f.card, "caption", "glow", "LEFT", "bold")
	f.badge:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
	f.badge:SetWidth(CARD_W - 28 - 104) -- (clear of the Close pill: at most 96 wide, 8 apart)
	Try(f.badge, "SetWordWrap", false)
	f.badge:SetText(W.L["Practice driver"])

	f.close = T.Pill(f.card, W.L["Close"], "ghost", 62, 24)
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)
	T.Box(f.close.label, f.close, { min = 56, max = 96, pad = 20 })
	safeScript(f.close, "OnClick", function() Mod.Stop() end)
	T.Tip(f.close, W.L["Close"], W.L["Close the practice card."])

	f.status = T.Text(f.card, "body", "white", "LEFT", "bold")
	f.status:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -32)
	f.status:SetWidth(CARD_W - 28)
	Try(f.status, "SetWordWrap", true)

	f.detail = T.Text(f.card, "sub", "muted", "LEFT", "regular")
	f.detail:SetPoint("TOPLEFT", f.status, "BOTTOMLEFT", 0, -4)
	f.detail:SetWidth(CARD_W - 28)
	Try(f.detail, "SetWordWrap", true)

	f.action = T.Pill(f.card, W.L["Summon me (practice)"], "primary", CARD_W - 28, 30)
	f.action:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
	T.Box(f.action.label, f.action, { min = 140, max = CARD_W - 28, pad = 24, flow = true })
	T.Reserve(f.action, {
		W.L["Summon me (practice)"],
		W.L["Click practice portal"],
		W.L["Trade practice driver"],
		W.L["Done"],
	})
	safeScript(f.action, "OnClick", function() Mod.Advance() end)
	T.Tip(f.action,
		function() return f.actionTipTitle or W.L["Summon me (practice)"] end,
		function() return f.actionTipText or W.L["Try the ride steps locally without sending anything."] end)

	f:Hide()
	return f
end

-- Starts the local practice card (never touches W.drivers, W.db.rides, or network).
function Mod.Start(onStage, onComplete)
	state.active = true
	state.stage = "ready"
	state.onStage = type(onStage) == "function" and onStage or nil
	state.onComplete = type(onComplete) == "function" and onComplete or nil
	local db = DataMod.DB()
	db.practice = true
	if not state.card then
		state.card = buildCard()
	end
	if state.card then
		renderStage(state.card)
		state.card:Show()
	end
	if state.onStage then
		W.Safe("tutorial practice stage", state.onStage, state.stage)
	end
	return state.stage
end

-- Hides the practice card and resets active practice state.
function Mod.Stop()
	state.active = false
	state.stage = "ready"
	state.onStage = nil
	state.onComplete = nil
	if state.card then
		state.card:Hide()
	end
end

-- Advances ready -> portal -> trade -> complete; advancing from complete closes the card.
function Mod.Advance()
	if not state.active then return nil end
	local cur = state.stage
	if cur == "ready" then
		state.stage = "portal"
	elseif cur == "portal" then
		state.stage = "trade"
	elseif cur == "trade" then
		state.stage = "complete"
	else
		Mod.Stop()
		return "closed"
	end
	if state.card then
		renderStage(state.card)
		state.card:Show()
	end
	if state.onStage then
		W.Safe("tutorial practice stage", state.onStage, state.stage)
	end
	if state.stage == "complete" and state.onComplete then
		W.Safe("tutorial practice complete", state.onComplete)
	end
	return state.stage
end

-- Returns a shallow snapshot of the practice state.
function Mod.State()
	return {
		active = state.active,
		stage = state.stage,
		index = STAGES[state.stage] or 0,
	}
end

-- Returns the practice card frame (or nil before Start is called).
function Mod.Card()
	return state.card
end
