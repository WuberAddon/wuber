-- Module: UI.Wrapped.Story
-- Purpose: Full-screen Wuber Wrapped 2026 story overlay (swipe-through cards, count-ups, Share Card).
-- API: Mod.Open, Mod.Close, Mod.Shown, Mod.Next, Mod.Prev, Mod.Jump, Mod.SetRoleFilter, Mod.SetShowName, Mod.GetShowName, Mod.Frame, Mod.State, W.UI.Wrapped.{Open,Close,Shown,Next,Prev}
-- Internals: reduceMotion, L, Lf, formatGold, formatCountValue, buildFilteredCards, clampCardSize, buildFrame, updateTabs, updatePips, updateShareCard, stopAnim, applyAnim, onUpdate, renderCard, buildData
-- Uses: UI.Kit, UI.Wrapped.Data
-- Later: (none)
-- Events: listens On PLAYER_REGEN_DISABLED; fires (none)
-- Standalone: yes
-- Test: tests/ui/wrapped_ui_test.lua
-- From: new in Wuber 2.8.2

local _, W = ...
local Mod = W.Module("UI.Wrapped.Story", { "UI.Kit", "UI.Wrapped.Data" })
local KitMod = W.Mod("UI.Kit")
local DataMod = W.Mod("UI.Wrapped.Data")
local T = W.Theme or {}

local TEX_BG = "Interface\\AddOns\\Wuber\\Media\\wrapped\\card_bg.tga"
local TEX_SWIRL = "Interface\\AddOns\\Wuber\\Media\\wrapped\\swirl.tga"
local TEX_GLOW = "Interface\\AddOns\\Wuber\\Media\\wrapped\\glow.tga"
local TEX_SHADES = W.BALLER_SHADES_TEX or "Interface\\AddOns\\Wuber\\Media\\fx\\baller_shades"

local MAX_PIPS = 12
local CARD_W = 440
local CARD_H = 540
local ANIM_DUR = 0.42
local SLIDE_PX = 24

local st = {
	data = nil,
	allCards = {},
	cards = {},
	index = 1,
	role = "all",
	showName = false,
	year = nil,
}

local anim = {
	active = false,
	t = 0,
	dur = ANIM_DUR,
	dir = 1,
	heroKind = "text",
	heroTarget = nil,
	heroFinal = "",
	lastShown = nil,
	lastGold = -1,
}

local frame = nil
local ui = {}

local function safeScript(f, script, fn)
	if not f then return end
	if KitMod and type(KitMod.safeScript) == "function" then
		KitMod.safeScript(f, script, fn)
	elseif type(f.SetScript) == "function" then
		f:SetScript(script, fn)
	end
end

local function reduceMotion()
	if T and type(T.ReduceMotion) == "function" then
		local ok, v = pcall(T.ReduceMotion)
		if ok and v then return true end
	end
	if type(W.db) == "table" and W.db.reduceMotion == true then
		return true
	end
	return false
end

local function setColor(tex, r, g, b, a)
	if tex and tex.SetVertexColor then tex:SetVertexColor(r, g, b, a) end
end

local function setSize(obj, w, h)
	if obj and obj.SetSize then obj:SetSize(w, h) end
end

local function newBtn(parent)
	return CreateFrame("Button", nil, parent)
end

local function makeText(parent, fontSize, r, g, b, justify, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	if T and type(T.SetFont) == "function" then
		local sz = "body"
		if type(fontSize) == "string" then
			sz = fontSize
		elseif type(fontSize) == "number" then
			if fontSize >= 36 then sz = "hero"
			elseif fontSize >= 26 then sz = "display"
			elseif fontSize >= 20 then sz = "title"
			elseif fontSize >= 16 then sz = "heading"
			elseif fontSize >= 13 then sz = "body"
			elseif fontSize >= 12 then sz = "sub"
			else sz = "caption" end
		end
		T.SetFont(fs, sz)
	end
	if fs.SetTextColor then
		pcall(fs.SetTextColor, fs, r or 1, g or 1, b or 1, 1)
	end
	if fs.SetJustifyH then
		pcall(fs.SetJustifyH, fs, justify or "CENTER")
	end
	if fs.SetJustifyV then
		pcall(fs.SetJustifyV, fs, "MIDDLE")
	end
	if fs.SetWordWrap then
		pcall(fs.SetWordWrap, fs, true)
	end
	if fs.SetNonSpaceWrap then
		pcall(fs.SetNonSpaceWrap, fs, true)
	end
	return fs
end

local function setTex(tex, path, r, g, b, a)
	if not tex then return end
	if path and tex.SetTexture then
		pcall(tex.SetTexture, tex, path)
	end
	if tex.SetVertexColor and r then
		pcall(tex.SetVertexColor, tex, r, g or 1, b or 1, a or 1)
	end
end

local function formatGold(copper)
	local c = math.floor((tonumber(copper) or 0) + 0.5)
	if c <= 0 then return "0g" end
	local g = math.floor(c / 10000)
	local s = math.floor((c % 10000) / 100)
	local rem = c % 100
	if g > 0 and s > 0 and rem > 0 then
		return g .. "g " .. s .. "s " .. rem .. "c"
	elseif g > 0 and s > 0 then
		return g .. "g " .. s .. "s"
	elseif g > 0 and rem > 0 then
		return g .. "g " .. rem .. "c"
	elseif g > 0 then
		return g .. "g"
	elseif s > 0 and rem > 0 then
		return s .. "s " .. rem .. "c"
	elseif s > 0 then
		return s .. "s"
	end
	return rem .. "c"
end

local function formatDuration(secs)
	if DataMod and type(DataMod.FormatDuration) == "function" then
		return DataMod.FormatDuration(secs)
	end
	local s = math.max(0, math.floor((tonumber(secs) or 0) + 0.5))
	if s < 60 then return s .. "s" end
	if s < 3600 then return math.floor(s / 60) .. "m" end
	return math.floor(s / 3600) .. "h"
end

local function myCharName()
	if type(W.Me) == "function" then
		local ok, name = pcall(W.Me)
		if ok and type(name) == "string" and name ~= "" then
			return name
		end
	end
	if type(UnitName) == "function" then
		local ok, name = pcall(UnitName, "player")
		if ok and type(name) == "string" and name ~= "" then
			return name
		end
	end
	return ""
end

local function clampCardSize()
	local sw = (UIParent and type(UIParent.GetWidth) == "function" and tonumber(UIParent:GetWidth())) or 1280
	local sh = (UIParent and type(UIParent.GetHeight) == "function" and tonumber(UIParent:GetHeight())) or 720
	if sw <= 0 then sw = 1280 end
	if sh <= 0 then sh = 720 end
	local cw = math.max(280, math.min(CARD_W, sw - 40))
	local ch = math.max(320, math.min(CARD_H, sh - 40))
	return cw, ch
end

local function stopAnim()
	anim.active = false
	if frame then
		frame:SetScript("OnUpdate", nil)
	end
end

local function applyAccent(accent)
	if not ui.glow or not ui.kicker or not ui.hero then return end
	if accent == "baller" then
		if ui.glow.SetVertexColor then setColor(ui.glow, 1.0, 0.82, 0.24, 0.55) end
		if ui.swirl and ui.swirl.SetVertexColor then setColor(ui.swirl, 1.0, 0.78, 0.22, 0.28) end
		if ui.kicker.SetTextColor then ui.kicker:SetTextColor(1.0, 0.85, 0.30, 1) end
		if ui.hero.SetTextColor then ui.hero:SetTextColor(1.0, 0.90, 0.42, 1) end
		if ui.shades then ui.shades:Show() end
	elseif accent == "gold" then
		if ui.glow.SetVertexColor then setColor(ui.glow, 0.95, 0.76, 0.28, 0.42) end
		if ui.swirl and ui.swirl.SetVertexColor then setColor(ui.swirl, 0.86, 0.65, 0.24, 0.22) end
		if ui.kicker.SetTextColor then ui.kicker:SetTextColor(0.96, 0.80, 0.35, 1) end
		if ui.hero.SetTextColor then ui.hero:SetTextColor(1.0, 0.86, 0.38, 1) end
		if ui.shades then ui.shades:Hide() end
	else
		if ui.glow.SetVertexColor then setColor(ui.glow, 0.60, 0.36, 0.98, 0.44) end
		if ui.swirl and ui.swirl.SetVertexColor then setColor(ui.swirl, 0.54, 0.30, 0.92, 0.24) end
		if ui.kicker.SetTextColor then ui.kicker:SetTextColor(0.74, 0.56, 1.0, 1) end
		if ui.hero.SetTextColor then ui.hero:SetTextColor(0.96, 0.95, 1.0, 1) end
		if ui.shades then ui.shades:Hide() end
	end
end

local function updateShareCard(card)
	if not ui.shareBox then return end
	local cw = ui.card and ui.card.GetWidth and tonumber(ui.card:GetWidth()) or 440
	if cw <= 0 then cw = 440 end
	local textW = math.max(220, cw - 48)
	if not card or card.role ~= "share" then
		ui.shareBox:Hide()
		if ui.title then
			setSize(ui.title, textW, 64)
		end
		if ui.hero and ui.content then
			setSize(ui.hero, textW, 92)
			ui.hero:ClearAllPoints()
			ui.hero:SetPoint("CENTER", ui.content, "CENTER", 0, 8)
		end
		if ui.sub and ui.hero then
			setSize(ui.sub, textW, 62)
			ui.sub:ClearAllPoints()
			ui.sub:SetPoint("TOP", ui.hero, "BOTTOM", 0, -8)
		end
		return
	end
	if ui.title then
		setSize(ui.title, textW, 30)
	end
	if ui.hero and ui.title then
		setSize(ui.hero, textW, 96)
		ui.hero:ClearAllPoints()
		ui.hero:SetPoint("TOP", ui.title, "BOTTOM", 0, -2)
	end
	if ui.sub and ui.hero then
		setSize(ui.sub, textW, 30)
		ui.sub:ClearAllPoints()
		ui.sub:SetPoint("TOP", ui.hero, "BOTTOM", 0, -2)
	end
	ui.shareBox:Show()

	local d = st.data or {}
	local r = type(d.rider) == "table" and d.rider or {}
	local dr = type(d.driver) == "table" and d.driver or {}
	local eats = type(d.eats) == "table" and d.eats or {}

	local lines = {}
	if d.hasRider then
		lines[#lines + 1] = W.Lf("Rides taken: %d  (%s saved)", tonumber(r.rides2026) or 0, formatDuration(r.saved2026))
	end
	if d.hasDriver then
		lines[#lines + 1] = W.Lf("Summons done: %d  (%s earned)", tonumber(dr.summons) or 0, formatGold(dr.gold))
	end
	if d.hasEats and (tonumber(eats.eatsDeliveries) or 0) > 0 then
		lines[#lines + 1] = W.Lf("Wuber Eats deliveries: %d", tonumber(eats.eatsDeliveries) or 0)
	end
	if ui.shareStats then
		ui.shareStats:SetText(table.concat(lines, "\n"))
	end

	if ui.showNameCheck and ui.showNameCheck.SetTicked then
		pcall(ui.showNameCheck.SetTicked, ui.showNameCheck, st.showName and true or false)
	end
	if ui.showNameMark then
		if st.showName then
			ui.showNameMark:Show()
		else
			ui.showNameMark:Hide()
		end
	end
	-- the "no names" line is true only while the player's own name is off
	if ui.detail then
		ui.detail:SetText(st.showName and "" or (card.detail or ""))
	end
	if ui.shareName then
		if st.showName then
			local me = myCharName()
			ui.shareName:SetText(me)
			if me ~= "" then
				ui.shareName:Show()
			else
				ui.shareName:Hide()
			end
		else
			ui.shareName:SetText("")
			ui.shareName:Hide()
		end
	end
end

local function updateTabs()
	if not ui.tabBar then return end
	local d = st.data
	local showTabs = d and d.hasRider and d.hasDriver
	if showTabs then
		ui.tabBar:Show()
	else
		ui.tabBar:Hide()
		return
	end
	local roles = ui.tabs
	if not roles then return end
	for i = 1, #roles do
		local b = roles[i]
		local active = (b.roleKey == st.role)
		if b.bg and b.bg.SetVertexColor then
			if active then
				setColor(b.bg, 0.56, 0.30, 0.92, 0.95)
			else
				setColor(b.bg, 0.16, 0.12, 0.24, 0.85)
			end
		end
		if b.label and b.label.SetTextColor then
			if active then
				b.label:SetTextColor(1, 1, 1, 1)
			else
				b.label:SetTextColor(0.76, 0.72, 0.86, 1)
			end
		end
	end
end

local function updatePips()
	if not ui.pips then return end
	local count = #st.cards
	if count > MAX_PIPS then count = MAX_PIPS end
	if count <= 0 then
		for i = 1, MAX_PIPS do
			ui.pips[i]:Hide()
		end
		return
	end
	local cw = ui.card and tonumber(ui.card:GetWidth()) or CARD_W
	local totalW = math.max(120, cw - 72)
	local gap = 6
	local pipW = math.floor((totalW - gap * (count - 1)) / count)
	if pipW < 8 then pipW = 8 end
	if pipW > 36 then pipW = 36 end
	local span = count * pipW + (count - 1) * gap
	local startX = -math.floor(span / 2)

	for i = 1, MAX_PIPS do
		local p = ui.pips[i]
		if i <= count then
			setSize(p, pipW, 5)
			p:ClearAllPoints()
			p:SetPoint("LEFT", ui.pipBar, "CENTER", startX + (i - 1) * (pipW + gap), 0)
			if p.tex and p.tex.SetVertexColor then
				if i == st.index then
					setColor(p.tex, 1.0, 0.84, 0.34, 1.0)
				elseif i < st.index then
					setColor(p.tex, 0.68, 0.44, 0.98, 0.90)
				else
					setColor(p.tex, 1.0, 1.0, 1.0, 0.22)
				end
			end
			p:Show()
		else
			p:Hide()
		end
	end
end

local function updateNavButtons()
	local total = #st.cards
	if ui.prevBtn then
		if st.index <= 1 then
			ui.prevBtn.inactive = true
			if ui.prevBtn.SetAlpha then ui.prevBtn:SetAlpha(0.40) end
			if ui.prevBtn.Disable then pcall(ui.prevBtn.Disable, ui.prevBtn) end
		else
			ui.prevBtn.inactive = false
			if ui.prevBtn.SetAlpha then ui.prevBtn:SetAlpha(1.0) end
			if ui.prevBtn.Enable then pcall(ui.prevBtn.Enable, ui.prevBtn) end
		end
	end
	if ui.nextBtn then
		local isLast = total > 0 and st.index >= total
		local label = isLast and W.L["Done"] or W.L["Next"]
		if ui.nextBtn.SetLabel then
			ui.nextBtn:SetLabel(label)
		elseif ui.nextBtn.label then
			ui.nextBtn.label:SetText(label)
		end
		T.Tip(ui.nextBtn, label, isLast and W.L["Close Wuber Wrapped."] or W.L["Show the next card."])
	end
end

local function applyAnim(p)
	if p < 0 then p = 0 elseif p > 1 then p = 1 end
	-- easeOutCubic
	local inv = 1 - p
	local e = 1 - inv * inv * inv
	local ox = math.floor((1 - e) * SLIDE_PX * anim.dir + 0.5)

	if ui.content then
		ui.content:SetAlpha(e)
		ui.content:ClearAllPoints()
		ui.content:SetPoint("TOPLEFT", ui.card, "TOPLEFT", ox, 0)
		ui.content:SetPoint("BOTTOMRIGHT", ui.card, "BOTTOMRIGHT", ox, 0)
	end

	if ui.hero and anim.heroTarget and (anim.heroKind == "int" or anim.heroKind == "gold" or anim.heroKind == "duration") then
		if p >= 1 then
			ui.hero:SetText(anim.heroFinal)
		else
			local val = math.floor(anim.heroTarget * e + 0.5)
			if anim.heroKind == "int" then
				if val ~= anim.lastShown then
					anim.lastShown = val
					ui.hero:SetText(tostring(val))
				end
			elseif anim.heroKind == "gold" then
				if val ~= anim.lastGold then
					anim.lastGold = val
					ui.hero:SetText(formatGold(val))
				end
			elseif anim.heroKind == "duration" then
				if val ~= anim.lastShown then
					anim.lastShown = val
					ui.hero:SetText(formatDuration(val))
				end
			end
		end
	end
end

local function onUpdate(_, elapsed)
	if not anim.active or not frame or not frame:IsShown() then
		stopAnim()
		return
	end
	if reduceMotion() then
		applyAnim(1)
		stopAnim()
		return
	end
	local dt = tonumber(elapsed) or 0
	if dt > 0.1 then dt = 0.1 end
	anim.t = anim.t + dt
	local p = anim.t / anim.dur
	if p >= 1 then
		applyAnim(1)
		stopAnim()
	else
		applyAnim(p)
	end
end

local function buildFilteredCards(role)
	local out = {}
	local all = st.allCards or {}
	for i = 1, #all do
		local c = all[i]
		if type(c) == "table" then
			if role == "rider" then
				if c.role == "intro" or c.role == "rider" or c.role == "share" or c.role == "empty" then
					out[#out + 1] = c
				end
			elseif role == "driver" then
				if c.role == "intro" or c.role == "driver" or c.role == "share" or c.role == "empty" then
					out[#out + 1] = c
				end
			else
				out[#out + 1] = c
			end
		end
	end
	if #out == 0 and #all > 0 then
		for i = 1, #all do out[#out + 1] = all[i] end
	end
	return out
end

local function renderCard(dir)
	local card = st.cards[st.index]
	if not card or not ui.content then return end

	applyAccent(card.accent)

	ui.kicker:SetText(card.kicker or "")
	ui.title:SetText(card.title or "")
	ui.sub:SetText(card.sub or "")
	ui.detail:SetText(card.detail or "")
	ui.hero:SetText(card.heroText or "")

	updateShareCard(card)
	updateTabs()
	updatePips()
	updateNavButtons()

	anim.heroKind = card.heroKind or "text"
	anim.heroTarget = tonumber(card.heroNum)
	anim.heroFinal = card.heroText or ""
	anim.lastShown = nil
	anim.lastGold = -1
	anim.dir = dir or 1

	if reduceMotion() then
		applyAnim(1)
		stopAnim()
	else
		anim.t = 0
		anim.active = true
		applyAnim(0)
		frame:SetScript("OnUpdate", onUpdate)
	end
end

local function makePillBtn(parent, label, style, w, h, onClick, tipTitle, tipText)
	local b
	if T and type(T.Pill) == "function" then
		b = T.Pill(parent, label, style or "dark", w or 120, h or 36)
	else
		b = newBtn(parent)
		setSize(b, w or 120, h or 36)
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints(b)
		b.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
		if style == "primary" then
			setColor(b.bg, 0.95, 0.78, 0.28, 1)
		else
			setColor(b.bg, 0.20, 0.15, 0.30, 0.95)
		end
		b.label = makeText(b, 14, style == "primary" and 0.08 or 1, style == "primary" and 0.06 or 1, style == "primary" and 0.12 or 1, "CENTER", "OVERLAY")
		b.label:SetAllPoints(b)
		b.label:SetText(label)
		function b.SetLabel(self, t)
			if self.label then self.label:SetText(t or "") end
		end
	end
	if b.RegisterForClicks then
		pcall(b.RegisterForClicks, b, "LeftButtonUp")
	end
	safeScript(b, "OnClick", onClick)
	T.Tip(b, tipTitle or label, tipText)
	return b
end

local function buildFrame()
	if frame then return frame end

	local f = CreateFrame("Frame", "WuberWrappedFrame", UIParent)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetAllPoints(UIParent)
	f:EnableMouse(true)
	if f.EnableKeyboard then pcall(f.EnableKeyboard, f, true) end
	if type(f.SetPropagateKeyboardInput) == "function" then
		pcall(f.SetPropagateKeyboardInput, f, false)
	end
	f:Hide()

	if type(UISpecialFrames) == "table" then
		local found = false
		for i = 1, #UISpecialFrames do
			if UISpecialFrames[i] == "WuberWrappedFrame" then
				found = true
				break
			end
		end
		if not found then
			UISpecialFrames[#UISpecialFrames + 1] = "WuberWrappedFrame"
		end
	end

	-- Only Esc and the arrow keys (and Space) belong to the story; every other key goes on to the game, so the
	-- player can still move, target and use bars. The story is never open in a fight (closed at PLAYER_REGEN_DISABLED),
	-- so SetPropagateKeyboardInput is never called in combat.
	safeScript(f, "OnKeyDown", function(self, key)
		local mine = key == "ESCAPE" or key == "RIGHT" or key == "SPACE" or key == "LEFT"
		local inFight = type(InCombatLockdown) == "function" and InCombatLockdown()
		if not inFight and type(self.SetPropagateKeyboardInput) == "function" then
			pcall(self.SetPropagateKeyboardInput, self, not mine)
		end
		if key == "ESCAPE" then
			Mod.Close()
		elseif key == "RIGHT" or key == "SPACE" then
			Mod.Next()
		elseif key == "LEFT" then
			Mod.Prev()
		end
	end)

	safeScript(f, "OnHide", function()
		stopAnim()
	end)

	-- Dark full-screen backdrop
	local dim = f:CreateTexture(nil, "BACKGROUND")
	dim:SetAllPoints(f)
	if dim.SetColorTexture then
		pcall(dim.SetColorTexture, dim, 0.04, 0.03, 0.09, 0.94)
	elseif dim.SetTexture then
		pcall(dim.SetTexture, dim, "Interface\\Buttons\\WHITE8X8")
		if dim.SetVertexColor then pcall(dim.SetVertexColor, dim, 0.04, 0.03, 0.09, 0.94) end
	end

	-- Centered card container
	local cw, ch = clampCardSize()
	local card = CreateFrame("Frame", nil, f)
	setSize(card, cw, ch)
	card:SetPoint("CENTER", f, "CENTER", 0, 0)
	card:SetClampedToScreen(true)
	ui.card = card

	local bg = card:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(card)
	setTex(bg, TEX_BG, 1, 1, 1, 1)
	ui.bg = bg

	local swirl = card:CreateTexture(nil, "BORDER")
	swirl:SetAllPoints(card)
	setTex(swirl, TEX_SWIRL, 0.54, 0.30, 0.92, 0.24)
	if swirl.SetBlendMode then pcall(swirl.SetBlendMode, swirl, "ADD") end
	ui.swirl = swirl

	local glow = card:CreateTexture(nil, "ARTWORK")
	setSize(glow, math.floor(cw * 0.85), math.floor(cw * 0.85))
	glow:SetPoint("CENTER", card, "CENTER", 0, 26)
	setTex(glow, TEX_GLOW, 0.60, 0.36, 0.98, 0.44)
	if glow.SetBlendMode then pcall(glow.SetBlendMode, glow, "ADD") end
	ui.glow = glow

	-- Close (X) button
	local closeBtn = newBtn(card)
	setSize(closeBtn, 30, 30)
	closeBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -12)
	if closeBtn.RegisterForClicks then pcall(closeBtn.RegisterForClicks, closeBtn, "LeftButtonUp") end
	closeBtn.label = makeText(closeBtn, 16, 0.90, 0.88, 0.96, "CENTER", "OVERLAY")
	closeBtn.label:SetAllPoints(closeBtn)
	closeBtn.label:SetText("X")
	safeScript(closeBtn, "OnClick", function() Mod.Close() end)
	T.Tip(closeBtn, W.L["Close"], W.L["Close Wuber Wrapped."])
	ui.closeBtn = closeBtn

	-- Progress pips along top
	local pipBar = CreateFrame("Frame", nil, card)
	setSize(pipBar, cw - 72, 12)
	pipBar:SetPoint("TOP", card, "TOP", -10, -20)
	ui.pipBar = pipBar
	ui.pips = {}
	for i = 1, MAX_PIPS do
		local p = newBtn(pipBar)
		setSize(p, 20, 5)
		if p.RegisterForClicks then pcall(p.RegisterForClicks, p, "LeftButtonUp") end
		p.tex = p:CreateTexture(nil, "ARTWORK")
		p.tex:SetAllPoints(p)
		setTex(p.tex, "Interface\\Buttons\\WHITE8X8", 1, 1, 1, 0.22)
		local idx = i
		safeScript(p, "OnClick", function() Mod.Jump(idx) end)
		T.Tip(p, W.Lf("Card %d", i), W.L["Jump to this card."])
		p:Hide()
		ui.pips[i] = p
	end

	-- Role filter tabs (visible only when player has both rider and driver data)
	local tabBar = CreateFrame("Frame", nil, card)
	setSize(tabBar, 264, 28)
	tabBar:SetPoint("TOP", card, "TOP", 0, -40)
	tabBar:Hide()
	ui.tabBar = tabBar
	ui.tabs = {}
	local tabDefs = {
		{ key = "all", label = W.L["All"], Tip = W.L["Show all cards."] },
		{ key = "rider", label = W.L["Rider"], Tip = W.L["Show rider cards."] },
		{ key = "driver", label = W.L["Driver"], Tip = W.L["Show driver cards."] },
	}
	for i = 1, #tabDefs do
		local td = tabDefs[i]
		local b = newBtn(tabBar)
		setSize(b, 80, 24)
		b:SetPoint("LEFT", tabBar, "LEFT", (i - 1) * 92, 0)
		b.roleKey = td.key
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints(b)
		setTex(b.bg, "Interface\\Buttons\\WHITE8X8", 0.16, 0.12, 0.24, 0.85)
		b.label = makeText(b, 12, 0.88, 0.86, 0.94, "CENTER", "OVERLAY")
		b.label:SetAllPoints(b)
		b.label:SetText(td.label)
		if b.RegisterForClicks then pcall(b.RegisterForClicks, b, "LeftButtonUp") end
		local roleKey = td.key
		safeScript(b, "OnClick", function() Mod.SetRoleFilter(roleKey) end)
		T.Tip(b, td.label, td.Tip)
		ui.tabs[i] = b
	end

	-- Animated content layer (alpha + horizontal SetPoint offset only, never Scale)
	local content = CreateFrame("Frame", nil, card)
	content:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
	content:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
	ui.content = content

	local padX = 28
	local textW = cw - padX * 2

	local kicker = makeText(content, 12, 0.74, 0.56, 1.0, "CENTER", "OVERLAY")
	setSize(kicker, textW, 24)
	kicker:SetPoint("TOP", content, "TOP", 0, -82)
	ui.kicker = kicker

	local title = makeText(content, 24, 1, 1, 1, "CENTER", "OVERLAY")
	setSize(title, textW, 64)
	title:SetPoint("TOP", content, "TOP", 0, -108)
	ui.title = title

	-- BALLER shades artwork (shown only on BALLER card)
	local shades = content:CreateTexture(nil, "OVERLAY")
	setSize(shades, 140, 62)
	shades:SetPoint("TOP", content, "TOP", 0, -174)
	setTex(shades, TEX_SHADES, 1, 1, 1, 1)
	shades:Hide()
	ui.shades = shades

	local hero = makeText(content, 44, 0.96, 0.95, 1.0, "CENTER", "OVERLAY")
	setSize(hero, textW, 92)
	hero:SetPoint("CENTER", content, "CENTER", 0, 8)
	ui.hero = hero

	local sub = makeText(content, 14, 0.90, 0.88, 0.96, "CENTER", "OVERLAY")
	setSize(sub, textW, 62)
	sub:SetPoint("TOP", hero, "BOTTOM", 0, -8)
	ui.sub = sub

	local detail = makeText(content, 12, 0.74, 0.70, 0.84, "CENTER", "OVERLAY")
	setSize(detail, textW, 56)
	detail:SetPoint("TOP", sub, "BOTTOM", 0, -4)
	ui.detail = detail

	-- Share Card extra block (highlights + Show my character name checkbox)
	local shareBox = CreateFrame("Frame", nil, content)
	setSize(shareBox, textW, 118)
	shareBox:SetPoint("BOTTOM", content, "BOTTOM", 0, 76)
	shareBox:Hide()
	ui.shareBox = shareBox

	local shareStats = makeText(shareBox, 13, 0.94, 0.92, 0.98, "CENTER", "OVERLAY")
	setSize(shareStats, textW, 50)
	shareStats:SetPoint("TOP", shareBox, "TOP", 0, 0)
	ui.shareStats = shareStats

	local shareName = makeText(shareBox, 13, 1.0, 0.85, 0.36, "CENTER", "OVERLAY")
	setSize(shareName, textW, 22)
	shareName:SetPoint("TOP", shareStats, "BOTTOM", 0, -2)
	shareName:Hide()
	ui.shareName = shareName

	local checkBtn = newBtn(shareBox)
	setSize(checkBtn, math.min(textW, 260), 26)
	checkBtn:SetPoint("BOTTOM", shareBox, "BOTTOM", 0, 6)
	if checkBtn.RegisterForClicks then pcall(checkBtn.RegisterForClicks, checkBtn, "LeftButtonUp") end
	local box = checkBtn:CreateTexture(nil, "ARTWORK")
	setSize(box, 16, 16)
	box:SetPoint("LEFT", checkBtn, "LEFT", 8, 0)
	setTex(box, "Interface\\Buttons\\WHITE8X8", 0.16, 0.12, 0.24, 1)
	local mark = checkBtn:CreateTexture(nil, "OVERLAY")
	setSize(mark, 10, 10)
	mark:SetPoint("CENTER", box, "CENTER", 0, 0)
	setTex(mark, "Interface\\Buttons\\WHITE8X8", 1.0, 0.84, 0.34, 1)
	mark:Hide()
	local checkLabel = T.Para(checkBtn, "sub", "white", math.min(textW, 260) - 34)
	checkLabel:SetPoint("LEFT", box, "RIGHT", 8, 0)
	checkLabel:SetPara(W.L["Show my character name"])
	ui.showNameCheck = checkBtn
	ui.showNameMark = mark
	function checkBtn.SetTicked(self, on)
		self.checked = on and true or false
		if mark then
			if self.checked then mark:Show() else mark:Hide() end
		end
	end
	function checkBtn.GetTicked(self)
		return self.checked == true
	end
	safeScript(checkBtn, "OnClick", function()
		Mod.SetShowName(not st.showName)
	end)
	T.Tip(checkBtn, W.L["Show my character name"], W.L["Off by default. Shows only your own character name on this Share Card."])

	-- Navigation buttons
	local prevBtn = makePillBtn(card, W.L["Prev"], "dark", 112, 36, function() Mod.Prev() end)
	T.Tip(prevBtn, W.L["Prev"], W.L["Show the previous card."])
	prevBtn:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 34)
	ui.prevBtn = prevBtn

	local nextBtn = makePillBtn(card, W.L["Next"], "primary", 112, 36, function() Mod.Next() end)
	T.Tip(nextBtn, W.L["Next"], W.L["Show the next card."])
	nextBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -24, 34)
	ui.nextBtn = nextBtn

	-- Footer disclaimer
	local footer = T.Para(card, "caption", "muted", cw - 32, "CENTER")
	footer:SetPoint("BOTTOM", card, "BOTTOM", 0, 10)
	footer:SetPara(W.L["Reads local saved data only. Nothing is sent."])
	ui.footer = footer

	frame = f
	return f
end

local function buildData(year)
	if DataMod and type(DataMod.Build) == "function" then
		return DataMod.Build(year)
	end
	return {
		year = year or 2026,
		empty = true,
		hasRider = false,
		hasDriver = false,
		hasEats = false,
		rider = {},
		driver = {},
		eats = {},
		cards = {},
	}
end

-- Never opened in a fight: the full-screen cover takes the mouse and keys (closed again when a fight starts).
local function inFight()
	return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

function Mod.Open(year, opts)
	if inFight() then
		local UI = W.UI
		if type(UI) == "table" and type(UI.Toast) == "function" then
			pcall(UI.Toast, W.L["After the fight"], "warn")
		end
		return false
	end
	local f = buildFrame()
	local cw, ch = clampCardSize()
	if ui.card then
		setSize(ui.card, cw, ch)
	end

	st.year = year or (DataMod and DataMod.YEAR) or 2026
	st.data = (type(opts) == "table" and type(opts.data) == "table") and opts.data or buildData(st.year)
	st.allCards = type(st.data.cards) == "table" and st.data.cards or {}
	st.role = "all"
	st.showName = false
	st.cards = buildFilteredCards(st.role)
	st.index = 1

	f:Show()
	renderCard(1)
	return true
end

function Mod.Close()
	stopAnim()
	if frame and frame:IsShown() then
		frame:Hide()
	end
	return true
end

function Mod.Shown()
	return frame ~= nil and frame:IsShown() == true
end

function Mod.Next()
	if #st.cards == 0 then
		return Mod.Close()
	end
	if st.index < #st.cards then
		st.index = st.index + 1
		renderCard(1)
		return true
	end
	return Mod.Close()
end

function Mod.Prev()
	if st.index > 1 then
		st.index = st.index - 1
		renderCard(-1)
		return true
	end
	return false
end

function Mod.Jump(i)
	i = math.floor(tonumber(i) or 0)
	if i < 1 or i > #st.cards then return false end
	local dir = i >= st.index and 1 or -1
	st.index = i
	renderCard(dir)
	return true
end

function Mod.SetRoleFilter(role)
	if role ~= "rider" and role ~= "driver" then
		role = "all"
	end
	st.role = role
	st.cards = buildFilteredCards(role)
	st.index = 1
	renderCard(1)
	return true
end

function Mod.SetShowName(on)
	st.showName = on and true or false
	local card = st.cards[st.index]
	if card and card.role == "share" then
		updateShareCard(card)
	end
	return st.showName
end

function Mod.GetShowName()
	return st.showName == true
end

function Mod.Frame()
	return frame
end

function Mod.State()
	return {
		year = st.year,
		role = st.role,
		index = st.index,
		total = #st.cards,
		showName = st.showName,
		shown = Mod.Shown(),
		animActive = anim.active,
	}
end

-- a fight starts: the cover goes at once (it must never hold the keys or the mouse in combat)
if type(W.On) == "function" then
	W.On("PLAYER_REGEN_DISABLED", function()
		if Mod.Shown() then Mod.Close() end
	end)
end

W.UI = W.UI or {}
W.UI.Wrapped = W.UI.Wrapped or {}
W.UI.Wrapped.Open = Mod.Open
W.UI.Wrapped.Close = Mod.Close
W.UI.Wrapped.Shown = Mod.Shown
W.UI.Wrapped.Next = Mod.Next
W.UI.Wrapped.Prev = Mod.Prev
