-- Module: UI.QuickSetup
-- Purpose: First-login one-screen Quick Setup to choose a visual skin, motion level, and colourblind-safe palette.
-- API: UI.QuickSetup (Open, Close, IsShown, ShouldShow, ApplyMotion)
-- Internals: buildFrame, paintSkins, paintMotion, applyMotionPreset, stopAll, getSkinList, getSkinInfo
-- Uses: UI.Kit
-- Later: Theme.Skins.Registry (via W.Theme.Skins), FX.Living.Particles (via W.FX.Living)
-- Events: listens login, On PLAYER_REGEN_DISABLED; fires SETTINGS, THEME
-- Standalone: yes
-- Test: tests/theme/living_themes_test.lua
-- From: living-themes
--
local _, W = ...
local Mod = W.Module("UI.QuickSetup", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local T = W.Theme or {}
local Try = T.Try or function(o, m, ...)
	if o and type(o[m]) == "function" then
		local ok, a, b, c = pcall(o[m], o, ...)
		if ok then return a, b, c end
	end
end
local UI = W.UI or {}
W.UI = UI

local N = KitMod.N or function(v) return tonumber(v) end
local safeScript = KitMod.safeScript or function(frame, script, fn)
	if not frame then return end
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok and W.Error then W.Error(script, err) end
	end)
end

local QS = {}
UI.QuickSetup = QS

local FRAME_W, FRAME_H = 408, 496
local PAD = 16
local INNER = FRAME_W - PAD * 2

local MOTION_PRESETS = {
	{ value = "full", label = "Full", tip = "Smooth living motion and medium particles.", intensity = "medium", reduce = false },
	{ value = "calm", label = "Calm", tip = "Gentle motion and light particles.", intensity = "low", reduce = false },
	{ value = "still", label = "Still", tip = "No sliding, pulsing, or particles.", intensity = "off", reduce = true },
}

local qsFrame

-- a skin's name for a caption: a hyphenated name wider than the caption's room breaks after its hyphen onto the second
-- line (the game wraps at spaces only; a caption has no smaller size to take). The same as the Settings previews' captions.
local function captionName(text, room)
	text = tostring(text or "")
	if not text:find("-", 1, true) then return text end
	-- (a long name always breaks, whatever font the theme has: the name is then the same on every screen)
	local okM, wide = false, nil
	if type(T.MeasureText) == "function" then okM, wide = pcall(T.MeasureText, text, "caption", "medium") end
	if #text < 14 and not (okM and tonumber(wide) and tonumber(wide) * 1.07 > room) then return text end
	return (text:gsub("%-%s*", "- ", 1)) -- (a space, not a newline: the caption wraps there, and a control's name stays one line)
end

local function db()
	if type(W.db) == "table" then return W.db end
	if type(W.InitDB) == "function" then
		local ok, d = pcall(W.InitDB)
		if ok and type(d) == "table" then return d end
	end
	return {}
end

local function inCombat()
	if type(W.InCombat) == "function" then
		local ok, v = pcall(W.InCombat)
		if ok and v == true then return true end
	end
	return type(InCombatLockdown) == "function" and InCombatLockdown() == true
end

local function getSkinList()
	local sk = T.Skins
	if type(sk) == "table" and type(sk.Order) == "function" then
		local ok, list = pcall(sk.Order)
		if ok and type(list) == "table" and #list > 0 then return list end
	end
	if type(T.THEME_ORDER) == "table" and #T.THEME_ORDER > 0 then return T.THEME_ORDER end
	return { "classic" }
end

local function getSkinInfo(id)
	local sk = T.Skins
	if type(sk) == "table" and type(sk.Get) == "function" then
		local ok, info = pcall(sk.Get, id)
		if ok and type(info) == "table" then return info end
	end
	if type(T.THEMES) == "table" and type(T.THEMES[id]) == "table" then return T.THEMES[id] end
	return nil
end

local function skinColors(info)
	if type(info) ~= "table" then return nil end
	if type(info.c) == "table" then return info.c end
	if type(info.colors) == "table" then return info.colors end
	if type(info.tokens) == "table" then return info.tokens end
	return nil
end

local function colorRGB(c, fallback)
	if type(c) == "table" then
		return c[1] or 0.5, c[2] or 0.5, c[3] or 0.5
	end
	if type(fallback) == "table" then
		return fallback[1] or 0.5, fallback[2] or 0.5, fallback[3] or 0.5
	end
	return 0.5, 0.5, 0.5
end

local function currentMotionPreset()
	local d = db()
	if d.reduceMotion == true then return "still" end
	local p = d.particleIntensity
	if p == "off" then return "still" end
	if p == "low" then return "calm" end
	return "full"
end

function QS.ApplyMotion(preset)
	local d = db()
	local chosen = MOTION_PRESETS[1]
	for i = 1, #MOTION_PRESETS do
		if MOTION_PRESETS[i].value == preset then
			chosen = MOTION_PRESETS[i]
			break
		end
	end
	d.particleIntensity = chosen.intensity
	d.reduceMotion = chosen.reduce
	if W.Fire then
		W.Fire("SETTINGS", "particleIntensity")
		W.Fire("SETTINGS", "reduceMotion")
	end
	local fx = W.FX
	local parts = (type(fx) == "table" and type(fx.Particles) == "table" and fx.Particles)
		or (type(fx) == "table" and type(fx.Living) == "table" and type(fx.Living.Particles) == "table" and fx.Living.Particles)
		or nil
	if parts and type(parts.SetIntensity) == "function" then
		pcall(parts.SetIntensity, chosen.intensity)
	end
	return chosen.value
end

local function paintSkins(f)
	if not (f and f.skinButtons) then return end
	local cur = type(T.ThemeId) == "function" and T.ThemeId() or "classic"
	for i = 1, #f.skinButtons do
		local b = f.skinButtons[i]
		local on = b.skinId == cur
		b.selected = on
		if b.ring then b.ring:SetShown(on) end
		if b.bg and b.bg.SetColor then b.bg:SetColor((on or b.hover) and "hover" or "raised") end
	end
end

local function paintMotion(f)
	if not (f and f.motionButtons) then return end
	local cur = currentMotionPreset()
	for i = 1, #f.motionButtons do
		local b = f.motionButtons[i]
		local on = b.preset == cur
		b.selected = on
		if b.ring then b.ring:SetShown(on) end
		if b.bg and b.bg.SetColor then b.bg:SetColor((on or b.hover) and "hover" or "raised") end
	end
	if f.cbBtn then
		local on = db().colorblind == true
		if f.cbBtn.SetOn then f.cbBtn:SetOn(on, true) end
	end
end

local function finishSetup(skip)
	local d = db()
	d.quickSetupDone = true
	if qsFrame then qsFrame:Hide() end
	if not skip and type(UI.Toast) == "function" then
		UI.Toast(W.L["Look saved. Change it anytime in Settings."], "info")
	end
	if W.Fire then W.Fire("SETTINGS", "quickSetupDone") end
end

local function buildFrame()
	if qsFrame then return qsFrame end
	local f = CreateFrame("Frame", "WuberQuickSetupFrame", UIParent)
	f:SetSize(FRAME_W, FRAME_H)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 24)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(120)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:Hide()

	local card = T.Card and T.Card(f, FRAME_W, FRAME_H, { colour = "panel", radius = 16, border = "line", shadow = true, solid = true }) or f
	if card ~= f then card:SetAllPoints(f) end
	f.card = card

	-- Real Wuber crest logo untouched (never tinted or recoloured)
	local logo = type(T.Tex) == "function" and T.Tex(card, "crest", "ARTWORK", 1) or card:CreateTexture(nil, "ARTWORK", nil, 1)
	if logo then
		if type(T.Tex) ~= "function" and logo.SetTexture then
			pcall(logo.SetTexture, logo, (T.MEDIA or "Interface\\AddOns\\Wuber\\Media\\") .. "crest")
		end
		logo:SetWidth(28)
		logo:SetHeight(28)
		logo:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -16)
	end
	f.logo = logo

	local title = T.Text(card, "heading", "white", "LEFT", "bold")
	title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + 36, -16)
	title:SetWidth(INNER - 72)
	title:SetText(W.L["Choose your look"])
	f.title = title

	local sub = T.Text(card, "sub", "muted", "LEFT", "regular")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	sub:SetWidth(INNER - 36)
	Try(sub, "SetWordWrap", true)
	sub:SetText(W.L["Pick a style and how much motion you like."])
	f.sub = sub

	local closeBtn = T.Pill(card, "X", "ghost", 28, 28)
	closeBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -12)
	safeScript(closeBtn, "OnClick", function() finishSetup(true) end)
	T.Tip(closeBtn, W.L["Close"], W.L["Close setup and keep your current look."])
	f.closeBtn = closeBtn

	local list = getSkinList()
	local maxShow = math.min(#list, 12)
	local cols = maxShow <= 4 and math.max(1, maxShow) or 3
	local rows = math.ceil(maxShow / cols)
	local gap, btnH = 6, 56
	local btnW = math.floor((INNER - gap * math.max(0, cols - 1)) / cols)
	local gridTop = 68

	f.skinButtons = {}
	for i = 1, maxShow do
		local sid = list[i]
		local info = getSkinInfo(sid)
		local col = skinColors(info)
		local cIdx = (i - 1) % cols
		local rIdx = math.floor((i - 1) / cols)
		local b = CreateFrame("Button", nil, card)
		b:SetSize(btnW, btnH)
		b:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + cIdx * (btnW + gap), -(gridTop + rIdx * (btnH + gap)))
		b:RegisterForClicks("LeftButtonUp")
		b.skinId = sid
		b.bg = T.Rounded(b, "raised", 10, "BACKGROUND", 0)
		b.ring = T.Outline(b, "accent", 2)
		b.ring:SetShown(false)

		local sw = CreateFrame("Frame", nil, b)
		sw:SetSize(btnW - 14, 16)
		sw:SetPoint("TOP", b, "TOP", 0, -6)
		local bgR, bgG, bgB = colorRGB(col and (col.black or col.bg), { 0.06, 0.06, 0.12 })
		local cdR, cdG, cdB = colorRGB(col and col.card, { 0.14, 0.13, 0.24 })
		local acR, acG, acB = colorRGB(col and col.accent, { 0.66, 0.45, 0.96 })
		local goR, goG, goB = colorRGB(col and col.gold, { 0.98, 0.77, 0.24 })

		sw.bg = T.Line(sw, { bgR, bgG, bgB, 1 }, 1, "ARTWORK")
		sw.bg:SetAllPoints(sw)
		if type(info) == "table" and type(info.materialTex) == "string" then
			local mat = sw:CreateTexture(nil, "ARTWORK", nil, 1)
			mat:SetAllPoints(sw)
			if mat.SetTexture then
				pcall(mat.SetTexture, mat, "Interface\\AddOns\\Wuber\\Media\\skins\\" .. info.materialTex, "REPEAT", "REPEAT")
			end
			mat:SetAlpha(0.65)
			sw.mat = mat
		end
		sw.card = T.Line(sw, { cdR, cdG, cdB, 1 }, 1, "OVERLAY")
		sw.card:SetSize(math.floor((btnW - 14) * 0.46), 9)
		sw.card:SetPoint("LEFT", sw, "LEFT", 4, 0)
		sw.accent = T.Circle(sw, 8, { acR, acG, acB, 1 }, "OVERLAY")
		sw.accent:SetPoint("RIGHT", sw, "RIGHT", -13, 0)
		sw.gold = T.Circle(sw, 8, { goR, goG, goB, 1 }, "OVERLAY")
		sw.gold:SetPoint("RIGHT", sw, "RIGHT", -3, 0)

		b.label = T.Text(b, "caption", "white", "CENTER", "medium")
		b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 5)
		b.label:SetWidth(btnW - 8)
		Try(b.label, "SetWordWrap", true)
		Try(b.label, "SetMaxLines", 2)
		b.label:SetText(captionName(W.L[(info and (info.name or info.label)) or sid], btnW - 8))

		safeScript(b, "OnEnter", function(self)
			self.hover = true
			if self.bg and self.bg.SetColor then self.bg:SetColor("hover") end
		end)
		safeScript(b, "OnLeave", function(self)
			self.hover = nil
			if self.bg and self.bg.SetColor then self.bg:SetColor(self.selected and "hover" or "raised") end
		end)
		safeScript(b, "OnClick", function(self)
			if type(T.SetTheme) == "function" then pcall(T.SetTheme, self.skinId) end
			paintSkins(f)
		end)
		T.Tip(b, W.L[(info and (info.name or info.label)) or sid], W.L["Click to preview this look right away."])
		f.skinButtons[#f.skinButtons + 1] = b
	end

	local motionTop = gridTop + rows * (btnH + gap) + 12
	local motionLabel = T.Text(card, "sub", "white", "LEFT", "bold")
	motionLabel:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -motionTop)
	motionLabel:SetText(W.L["Motion level"])

	local mGap = 6
	local mW = math.floor((INNER - mGap * 2) / 3)
	f.motionButtons = {}
	for i = 1, #MOTION_PRESETS do
		local mp = MOTION_PRESETS[i]
		local b = T.Pill(card, W.L[mp.label], "dark", mW, 30)
		b:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + (i - 1) * (mW + mGap), -(motionTop + 20))
		b.preset = mp.value
		b.bg = b.fill
		b.ring = T.Outline(b, "accent", 2)
		b.ring:SetShown(false)
		safeScript(b, "OnClick", function(self)
			QS.ApplyMotion(self.preset)
			paintMotion(f)
		end)
		T.Tip(b, W.L[mp.label], W.L[mp.tip])
		f.motionButtons[#f.motionButtons + 1] = b
	end

	local cbTop = motionTop + 62
	local cbText = T.Text(card, "sub", "white", "LEFT", "medium")
	cbText:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -cbTop)
	cbText:SetWidth(INNER - 60)
	cbText:SetText(W.L["Colourblind-safe palette"])

	local cbSub = T.Text(card, "caption", "muted", "LEFT", "regular")
	cbSub:SetPoint("TOPLEFT", cbText, "BOTTOMLEFT", 0, -2)
	cbSub:SetWidth(INNER - 60)
	cbSub:SetText(W.L["Stronger contrast and clear colour pairs."])

	if type(T.Switch) == "function" then
		local sw = T.Switch(card, db().colorblind == true, function(on)
			db().colorblind = on and true or false
			if W.Fire then W.Fire("SETTINGS", "colorblind") end
			if type(T.ApplyTheme) == "function" and type(T.ThemeId) == "function" then
				pcall(T.ApplyTheme, T.ThemeId(), true)
			end
			paintSkins(f)
		end)
		sw:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -cbTop)
		T.Tip(sw, W.L["Colourblind-safe palette"], W.L["Switches to clearer high-contrast colours."])
		f.cbBtn = sw
	end

	local needH = math.max(300, cbTop + 90)
	f:SetHeight(needH)
	if card ~= f then card:SetHeight(needH) end

	local doneW = 156
	if type(T.MeasureText) == "function" then
		doneW = math.max(doneW, math.ceil((N(T.MeasureText(W.L["Looks good"], "sub", "medium")) or 0) * 1.15) + 34)
	end
	local skipW = 128
	if type(T.MeasureText) == "function" then
		skipW = math.max(skipW, math.ceil((N(T.MeasureText(W.L["Skip"], "sub", "medium")) or 0) * 1.15) + 34)
	end
	local maxPair = INNER - 8
	if doneW + skipW > maxPair then
		doneW = math.floor(maxPair * 0.56)
		skipW = maxPair - doneW
	end

	local doneBtn = T.Pill(card, W.L["Looks good"], "primary", doneW, 34)
	doneBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -PAD, 14)
	safeScript(doneBtn, "OnClick", function() finishSetup(false) end)
	T.Tip(doneBtn, W.L["Looks good"], W.L["Save these choices and start using Wuber."])
	f.doneBtn = doneBtn

	local skipBtn = T.Pill(card, W.L["Skip"], "ghost", skipW, 34)
	skipBtn:SetPoint("RIGHT", doneBtn, "LEFT", -8, 0)
	safeScript(skipBtn, "OnClick", function() finishSetup(true) end)
	T.Tip(skipBtn, W.L["Skip"], W.L["Keep the current look. Change it anytime in Settings."])
	f.skipBtn = skipBtn

	if type(UISpecialFrames) == "table" then
		local found = false
		for i = 1, #UISpecialFrames do
			if UISpecialFrames[i] == "WuberQuickSetupFrame" then found = true break end
		end
		if not found then UISpecialFrames[#UISpecialFrames + 1] = "WuberQuickSetupFrame" end
	end

	qsFrame = f
	return f
end

function QS.ShouldShow()
	local d = db()
	if d.quickSetupDone == true then return false end
	if inCombat() then return false end
	if type(UI.InCinematic) == "function" then
		local ok, cin = pcall(UI.InCinematic)
		if ok and cin == true then return false end
	end
	return true
end

function QS.Open()
	if inCombat() then return false end
	local f = buildFrame()
	if not f then return false end
	paintSkins(f)
	paintMotion(f)
	f:Show()
	return true
end

function QS.Close(markDone)
	if markDone then db().quickSetupDone = true end
	if qsFrame then qsFrame:Hide() end
end

function QS.IsShown()
	return qsFrame ~= nil and qsFrame:IsShown() == true
end

W.On("PLAYER_REGEN_DISABLED", function()
	if qsFrame and qsFrame:IsShown() then qsFrame:Hide() end
end)

-- Skins are opt-in: nothing opens this card by itself. It opens from "/wuber theme setup" (QS.Open).

Mod.MOTION_PRESETS = MOTION_PRESETS
Mod.getSkinList = getSkinList
Mod.getSkinInfo = getSkinInfo
