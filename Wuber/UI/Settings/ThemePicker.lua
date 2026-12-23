-- Module: UI.Settings.ThemePicker
-- Purpose: Live animated Theme Picker (mini Ride-screen previews for every skin, particle intensity, Glass (2.9.1,
--   living skins only), Reduce Motion, Colourblind-safe toggle) and the 20-second /wuber theme test showcase; the rows of
--   Settings > This window: the window's size and height, the effects, the realm type, the language, streaming, wide pages, the theme.
-- API: UI.ThemePicker (Build, BuildRow, RunTest, StopTest, IsTesting, Sync, SyncGlass, PreviewHost, GlassRow, GlassSlider)
-- Internals: getSkinList, getSkinInfo, skinColors, startDriver, stopDriver, onDriverUpdate,
--   buildMiniRide, paintPicker, startTest, stopTest, onTestUpdate; Mod.sizeRow, Mod.syncSizes, Mod.scaleNow, Mod.winHeightRow,
--   Mod.syncWinHeight, Mod.fxRow, Mod.realmTypeRow, Mod.syncRealmType, Mod.SetRealmTypePickerOpen,
--   Mod.languageRow, Mod.streamRow, Mod.streamMarkRow, Mod.buildWindow8, Mod.themeRow (these five also under their old names on
--   UI.Settings.Rows), Mod.syncWidePages, Mod.buildWindowPage (UI.Settings.Panel calls it)
-- Uses: UI.Settings.Rows, UI.Kit
-- Later: Theme.Skins.Registry (via W.Theme.Skins), FX.Living.Motion & FX.Living.Particles (via W.FX.Living), UI.Fold (Reset, Apply)
-- Events: listens On PLAYER_REGEN_DISABLED, Listen THEME, SETTINGS (scale, miniScale); fires SETTINGS, THEME
-- Standalone: yes
-- Test: tests/theme/living_themes_test.lua
-- From: living-themes
--
local _, W = ...
local Mod = W.Module("UI.Settings.ThemePicker", { "UI.Settings.Rows", "UI.Kit" })
local RowsMod = W.Mod("UI.Settings.Rows")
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

local N = RowsMod.N or KitMod.N or function(v) return tonumber(v) end
local INNER = RowsMod.INNER or 328
local safeScript = RowsMod.safeScript or function(frame, script, fn)
	if not frame then return end
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok and W.Error then W.Error(script, err) end
	end)
end

local TP = {}
UI.ThemePicker = TP

local TEST_DURATION = 20.0
local sin, cos, floor, max, min = math.sin, math.cos, math.floor, math.max, math.min

local INTENSITY_CHOICES = {
	{ value = "off", label = "Off", tip = "No ambient particles." },
	{ value = "low", label = "Low", tip = "A few subtle particles." },
	{ value = "medium", label = "Medium", tip = "Balanced skin particles." },
	{ value = "high", label = "High", tip = "Rich particle trails." },
}

local TEST_STAGES = {
	{ start = 0,  stop = 4,  title = "Liquid button fill" },
	{ start = 4,  stop = 8,  title = "Breathing button & portal swirl" },
	{ start = 8,  stop = 12, title = "Driver accept & rolling counter" },
	{ start = 12, stop = 16, title = "Paid burst & ready flash" },
	{ start = 16, stop = 20, title = "Particle showcase" },
}

-- Shared picker state (zero per-frame allocations)
local pickerHost
local pickerDriver
local pickerActive = false
local pickerTime = 0
local pickerAcc = 0 -- time since the previews last moved
local PICKER_STEP = 1 / 20 -- the mini previews move 20 times a second: small shapes, a third of the work of every frame
local miniCards = {}
local pickerControls = {}

-- Shared 20s showcase state
local testFrame
local testRunning = false
local testTime = 0
local testLastStage = 0
local testLastSec = -1
local testLastNum = -1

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

local function reduceMotion()
	if db().reduceMotion == true then return true end
	if type(T.ReduceMotion) == "function" then
		local ok, v = pcall(T.ReduceMotion)
		if ok and v == true then return true end
	end
	return false
end

local function intensityLevel()
	local v = db().particleIntensity
	if v == "off" or v == "low" or v == "medium" or v == "high" then return v end
	return "medium"
end

-- Reduce motion ON and particle Intensity "Off" each mean fully still: nothing in the picker or the showcase moves.
local function stillMode()
	return reduceMotion() or intensityLevel() == "off"
end

-- one of Wuber's animations (Theme/Anim.lua keeps a frame's groups in frame.wuberAnims) is playing on this frame or
-- one it sits in: the window's opening fade, the fold. While an Alpha animation plays the game drops a change of a
-- texture's alpha, so the previews neither move nor are made then.
local function animatingUp(frame)
	local f, depth = frame, 0
	while f and depth < 12 do
		local list = f.wuberAnims
		if type(list) == "table" then
			for _, ag in pairs(list) do
				local okP, playing = pcall(ag.IsPlaying, ag)
				if okP and playing then return true end
			end
		end
		depth = depth + 1
		f = type(f.GetParent) == "function" and f:GetParent() or nil
	end
	return false
end

local function intensityFactor(level)
	if level == "off" then return 0 end
	if level == "low" then return 0.35 end
	if level == "high" then return 1.0 end
	return 0.65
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

local function colorRGB(c, dr, dg, db2)
	if type(c) == "table" then
		return c[1] or dr, c[2] or dg, c[3] or db2
	end
	return dr, dg, db2
end

local function skinMaterialPath(sid, info)
	local sk = T.Skins
	if type(sk) == "table" and type(sk.MaterialStyle) == "function" then
		local ok, ms = pcall(sk.MaterialStyle, sid)
		if ok and type(ms) == "table" and type(ms.path) == "string" then
			return ms.path, ms.alpha or 0.5, ms.anim or "swirl"
		end
	end
	if type(info) == "table" and type(info.materialTex) == "string" then
		return "Interface\\AddOns\\Wuber\\Media\\skins\\" .. info.materialTex, info.materialAlpha or 0.5, info.materialAnim or "swirl"
	end
	return nil, 0.5, "swirl"
end

local function motionAPI()
	local fx = W.FX
	return (type(fx) == "table" and type(fx.Motion) == "table" and fx.Motion) or nil
end

local function particlesAPI()
	local fx = W.FX
	if type(fx) == "table" and type(fx.Particles) == "table" then return fx.Particles end
	if type(fx) == "table" and type(fx.Living) == "table" and type(fx.Living.Particles) == "table" then
		return fx.Living.Particles
	end
	return nil
end

local function applyStillMini(mc, factor)
	if mc.liquid then mc.liquid:SetHeight(3) end
	if mc.glow then mc.glow:SetAlpha(0.18) end
	if mc.swirl then mc.swirl:SetAlpha(0.45) end
	if mc.shimmer then mc.shimmer:SetAlpha(0) end
	if mc.matTex then
		mc.matTex:SetAlpha(mc.matAlpha or 0.45)
		if mc.matTex.SetTexCoord then mc.matTex:SetTexCoord(0, 1, 0, 1) end
	end
	if mc.borderGlow then mc.borderGlow:SetAlpha(0.28) end
	if mc.runner then mc.runner:SetAlpha(0) end
	local dots = mc.dots
	if dots then
		local show = factor > 0 and not reduceMotion()
		for j = 1, #dots do
			dots[j]:SetAlpha(show and 0.35 or 0)
		end
	end
end

local function stopDriver()
	pickerActive = false
	if pickerDriver then
		pickerDriver:SetScript("OnUpdate", nil)
		pickerDriver:Hide()
	end
end

-- Single shared OnUpdate for all live mini Ride-screen previews: ZERO allocations.
local function onDriverUpdate(_, elapsed)
	if not pickerHost or not pickerHost:IsVisible() then
		stopDriver() -- (hidden: nothing to draw; the next show starts it again)
		return
	end
	if animatingUp(pickerHost) then return end -- (a fade plays: the game would not draw these alpha changes)
	if inCombat() or stillMode() then
		local factor = intensityFactor(intensityLevel())
		for i = 1, #miniCards do
			applyStillMini(miniCards[i], factor)
		end
		stopDriver()
		return
	end
	pickerAcc = pickerAcc + (elapsed or 0)
	if pickerAcc < PICKER_STEP then return end
	pickerTime = pickerTime + pickerAcc
	pickerAcc = 0
	local t = pickerTime
	local factor = intensityFactor(intensityLevel())
	local showDots = factor > 0
	for i = 1, #miniCards do
		local mc = miniCards[i]
		local phase = t + i * 0.7
		-- Liquid bottom-edge strip (<= 4 px, non-text height only)
		local fillFrac = 0.25 + 0.65 * (0.5 + 0.5 * sin(phase * 1.6))
		if mc.liquid then
			mc.liquid:SetHeight(max(1, min(4, floor(fillFrac * 4 + 0.5))))
		end
		-- Breathing button glow (alpha only)
		if mc.glow then
			mc.glow:SetAlpha(0.12 + 0.28 * (0.5 + 0.5 * sin(phase * 2.2)))
		end
		-- Portal swirl behind logo (non-text texture alpha & offset drift)
		if mc.swirl then
			mc.swirl:SetAlpha(0.35 + 0.45 * (0.5 + 0.5 * cos(phase * 2.4)))
			if mc.swirl.SetRotation then
				mc.swirl:SetRotation(phase * 1.4)
			end
		end
		-- Shimmer sweep along mini CTA bottom edge strip (<= 4 px)
		if mc.shimmer then
			local sweep = (phase * 0.55) % 1.0
			local sx = -4 + sweep * (mc.ctaW - 8)
			mc.shimmer:SetPoint("BOTTOMLEFT", mc.cta, "BOTTOMLEFT", sx, 0)
			mc.shimmer:SetAlpha(0.35 * sin(sweep * 3.14159))
		end
		-- Material subtle UV drift (per-skin texture animation, zero GC)
		if mc.matTex and mc.matTex.SetTexCoord then
			local mode = mc.matAnim
			if mode == "slosh" then
				local sx = sin(phase * 1.4) * 0.05
				mc.matTex:SetTexCoord(sx, 1 + sx, 0, 1)
			elseif mode == "flame_lick" or mode == "smoke_drift" then
				local sy = (phase * 0.08) % 1.0
				mc.matTex:SetTexCoord(0, 1, sy, 1 + sy)
			elseif mode == "sun_sweep" then
				local sx = (phase * 0.05) % 1.0
				mc.matTex:SetTexCoord(sx, 1 + sx, 0, 1)
			elseif mode == "neon_flicker" then
				local fl = (sin(phase * 13.7) > 0.7) and 0.35 or 1.0
				mc.matTex:SetAlpha((mc.matAlpha or 0.5) * fl)
			else
				local d = sin(phase * 0.9) * 0.03
				mc.matTex:SetTexCoord(d, 1 + d, -d, 1 - d)
			end
		end
		-- Mini animated border breathing glow + running light comet
		if mc.borderGlow then
			mc.borderGlow:SetAlpha(0.22 + 0.36 * (0.5 + 0.5 * sin(phase * 1.9)))
		end
		if mc.runner then
			local rp = (phase * 0.42) % 1.0
			local mw, mh = mc.w, 44
			local perim = (mw + mh) * 2
			local d = rp * perim
			local rx, ry, rot
			if d < mw then
				rx, ry, rot = d, 0, 0
			elseif d < mw + mh then
				rx, ry, rot = mw, -(d - mw), -1.5708
			elseif d < mw * 2 + mh then
				rx, ry, rot = mw - (d - mw - mh), -mh, 3.14159
			else
				rx, ry, rot = 0, -(mh - (d - mw * 2 - mh)), 1.5708
			end
			mc.runner:SetPoint("CENTER", mc.mini, "TOPLEFT", rx, ry)
			if mc.runner.SetRotation then mc.runner:SetRotation(rot) end
			mc.runner:SetAlpha(0.75)
		end
		-- Pre-allocated mini particles
		local dots = mc.dots
		if dots then
			for j = 1, #dots do
				local d = dots[j]
				if showDots then
					local dp = (phase * (0.45 + j * 0.17) + j * 0.33) % 1.0
					local dx = 8 + ((i * 19 + j * 27) % max(10, mc.w - 20)) + sin(dp * 6.28318) * 3
					local dy = -6 - (1.0 - dp) * 24
					d:SetPoint("TOPLEFT", mc.mini, "TOPLEFT", dx, dy)
					d:SetAlpha(sin(dp * 3.14159) * 0.75 * factor)
				else
					d:SetAlpha(0)
				end
			end
		end
	end
end

local function startDriver()
	if #miniCards == 0 or not pickerHost then return end
	if not pickerHost:IsVisible() then
		stopDriver() -- (hidden: its show starts it)
		return
	end
	if animatingUp(pickerHost) then
		-- a fade plays: look again a tenth of a second later (the fade is short)
		stopDriver()
		if type(W.After) == "function" then W.After(0.1, function() if pickerHost and pickerHost:IsVisible() then startDriver() end end) end
		return
	end
	if inCombat() or stillMode() then
		local factor = intensityFactor(intensityLevel())
		for i = 1, #miniCards do
			applyStillMini(miniCards[i], factor)
		end
		stopDriver()
		return
	end
	if not pickerDriver then
		pickerDriver = CreateFrame("Frame", nil, pickerHost)
	end
	pickerActive = true
	pickerAcc = PICKER_STEP -- the first frame draws
	pickerDriver:SetScript("OnUpdate", onDriverUpdate)
	pickerDriver:Show()
end

local function paintPicker()
	local cur = type(T.ThemeId) == "function" and T.ThemeId() or "classic"
	for i = 1, #miniCards do
		local mc = miniCards[i]
		local on = mc.skinId == cur
		mc.selected = on
		if mc.ring then mc.ring:SetShown(on) end
		if mc.bg and mc.bg.SetColor then mc.bg:SetColor((on or mc.hover) and "hover" or "raised") end
	end
	local seg = pickerControls.intensity
	if seg and seg.SetValue then
		local iv = intensityLevel()
		if seg.value ~= iv then seg:SetValue(iv, true) end
	end
	local cb = pickerControls.colorblind
	if cb and cb.SetOn then
		local on = db().colorblind == true
		if cb.on ~= on then cb:SetOn(on, true) end
	end
	local rm = pickerControls.reduceMotion
	if rm and rm.SetOn then
		local on = reduceMotion()
		if rm.on ~= on then rm:SetOn(on, true) end
	end
	if type(TP.SyncGlass) == "function" and TP.SyncGlass() and type(UI.LayoutSettings) == "function" then
		pcall(UI.LayoutSettings)
	end
	if stillMode() then
		stopDriver()
	else
		startDriver()
	end
end

function TP.Sync()
	paintPicker()
end

-- a skin's name for a preview card's caption: a hyphenated name wider than the caption's room ("Colourblind-Safe") breaks
-- after its hyphen onto the second line (the game wraps at spaces only, so a space goes after the hyphen; a caption has
-- no smaller size to take)
local function captionName(text, room)
	text = tostring(text or "")
	if not text:find("-", 1, true) then return text end
	-- (a long name always breaks, whatever font the theme has: the name is then the same on every screen)
	local okM, wide = false, nil
	if type(T.MeasureText) == "function" then okM, wide = pcall(T.MeasureText, text, "caption", "medium") end
	if #text < 14 and not (okM and tonumber(wide) and tonumber(wide) * 1.07 > room) then return text end
	return (text:gsub("%-%s*", "- ", 1)) -- (a space, not a newline: the caption wraps there, and a control's name stays one line)
end
Mod.captionName = captionName

-- Build one mini animated Ride-screen preview card for a skin
local function buildMiniRide(parent, sid, info, w, h, x, y)
	local col = skinColors(info)
	local bgR, bgG, bgB = colorRGB(col and (col.black or col.bg), 0.05, 0.05, 0.11)
	local cdR, cdG, cdB = colorRGB(col and col.card, 0.13, 0.12, 0.23)
	local lnR, lnG, lnB = colorRGB(col and col.line, 0.20, 0.19, 0.33)
	local acR, acG, acB = colorRGB(col and col.accent, 0.66, 0.45, 0.96)
	local goR, goG, goB = colorRGB(col and col.gold, 0.98, 0.77, 0.24)
	local ptR, ptG, ptB = colorRGB(col and (col.particle or col.glow or col.accent), acR, acG, acB)

	local btn = CreateFrame("Button", nil, parent)
	btn:SetWidth(w)
	btn:SetHeight(h)
	btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	btn:RegisterForClicks("LeftButtonUp")
	btn.skinId = sid
	btn.bg = T.Rounded(btn, "raised", 10, "BACKGROUND", 0)
	btn.ring = T.Outline(btn, "accent", 2)
	btn.ring:SetShown(false)

	-- Mini Ride screen canvas (no text inside animated regions)
	local miniW = w - 12
	local miniH = 44
	local mini = CreateFrame("Frame", nil, btn)
	mini:SetWidth(miniW)
	mini:SetHeight(miniH)
	mini:SetPoint("TOP", btn, "TOP", 0, -6)

	local mbg = mini:CreateTexture(nil, "BACKGROUND")
	mbg:SetAllPoints(mini)
	mbg:SetColorTexture(bgR, bgG, bgB, 1)

	-- Dedicated per-skin panel material texture
	local matPath, matAlpha, matAnim = skinMaterialPath(sid, info)
	local matTex
	if matPath then
		matTex = mini:CreateTexture(nil, "BACKGROUND", nil, 1)
		matTex:SetAllPoints(mini)
		if matTex.SetTexture then
			pcall(matTex.SetTexture, matTex, matPath, "REPEAT", "REPEAT")
		end
		matTex:SetAlpha(min(0.85, matAlpha * 0.85))
	end

	-- Mini animated border glow (behind solid cards)
	local borderGlow = mini:CreateTexture(nil, "BACKGROUND", nil, 0)
	borderGlow:SetPoint("TOPLEFT", mini, "TOPLEFT", -2, 2)
	borderGlow:SetPoint("BOTTOMRIGHT", mini, "BOTTOMRIGHT", 2, -2)
	if borderGlow.SetTexture then
		pcall(borderGlow.SetTexture, borderGlow, "Interface\\AddOns\\Wuber\\Media\\skins\\skin_border_glow")
		if borderGlow.SetBlendMode then pcall(borderGlow.SetBlendMode, borderGlow, "ADD") end
		if borderGlow.SetVertexColor then pcall(borderGlow.SetVertexColor, borderGlow, acR, acG, acB, 1) end
	end
	borderGlow:SetAlpha(0.22)

	-- Mini header portal swirl behind REAL Wuber crest logo (never recoloured)
	local swirl = mini:CreateTexture(nil, "ARTWORK")
	swirl:SetWidth(18)
	swirl:SetHeight(18)
	swirl:SetPoint("TOPLEFT", mini, "TOPLEFT", 3, -2)
	swirl:SetColorTexture(acR, acG, acB, 0.42)
	if swirl.SetTexture then
		pcall(swirl.SetTexture, swirl, "Interface\\AddOns\\Wuber\\Media\\skins\\glow_halo")
		if swirl.SetBlendMode then pcall(swirl.SetBlendMode, swirl, "ADD") end
		if swirl.SetVertexColor then pcall(swirl.SetVertexColor, swirl, acR, acG, acB, 0.85) end
	end

	local logo = type(T.Tex) == "function" and T.Tex(mini, "crest", "ARTWORK", 2) or mini:CreateTexture(nil, "ARTWORK", nil, 2)
	if logo then
		if type(T.Tex) ~= "function" and logo.SetTexture then
			pcall(logo.SetTexture, logo, (T.MEDIA or "Interface\\AddOns\\Wuber\\Media\\") .. "crest")
		end
		logo:SetWidth(14)
		logo:SetHeight(14)
		logo:SetPoint("CENTER", swirl, "CENTER", 0, 0)
	end

	local runner = mini:CreateTexture(nil, "OVERLAY", nil, 2)
	runner:SetWidth(24)
	runner:SetHeight(6)
	runner:SetPoint("CENTER", mini, "TOPLEFT", 12, 0)
	if runner.SetTexture then
		pcall(runner.SetTexture, runner, "Interface\\AddOns\\Wuber\\Media\\skins\\border_runner")
		if runner.SetBlendMode then pcall(runner.SetBlendMode, runner, "ADD") end
		if runner.SetVertexColor then pcall(runner.SetVertexColor, runner, acR, acG, acB, 1) end
	end
	runner:SetAlpha(0)

	local hdrBar = mini:CreateTexture(nil, "ARTWORK")
	hdrBar:SetWidth(max(16, floor(miniW * 0.45)))
	hdrBar:SetHeight(4)
	hdrBar:SetPoint("LEFT", swirl, "RIGHT", 4, 0)
	hdrBar:SetColorTexture(lnR, lnG, lnB, 1)

	-- Mini driver card strip
	local cardBg = mini:CreateTexture(nil, "BORDER")
	cardBg:SetWidth(miniW - 10)
	cardBg:SetHeight(12)
	cardBg:SetPoint("TOP", mini, "TOP", 0, -16)
	cardBg:SetColorTexture(cdR, cdG, cdB, 1)

	local priceDot = mini:CreateTexture(nil, "OVERLAY")
	priceDot:SetWidth(12)
	priceDot:SetHeight(5)
	priceDot:SetPoint("RIGHT", cardBg, "RIGHT", -4, 0)
	priceDot:SetColorTexture(goR, goG, goB, 1)

	local nameBar = mini:CreateTexture(nil, "OVERLAY")
	nameBar:SetWidth(max(12, floor((miniW - 28) * 0.55)))
	nameBar:SetHeight(4)
	nameBar:SetPoint("LEFT", cardBg, "LEFT", 4, 0)
	nameBar:SetColorTexture(acR, acG, acB, 0.85)

	-- Mini CTA button with liquid bottom-up fill & shimmer sweep
	local ctaW = miniW - 12
	local cta = CreateFrame("Frame", nil, mini)
	cta:SetWidth(ctaW)
	cta:SetHeight(12)
	cta:SetPoint("BOTTOM", mini, "BOTTOM", 0, 3)

	local ctaBase = cta:CreateTexture(nil, "BACKGROUND")
	ctaBase:SetAllPoints(cta)
	ctaBase:SetColorTexture(acR * 0.35, acG * 0.35, acB * 0.35, 1)

	local liquid = cta:CreateTexture(nil, "ARTWORK")
	liquid:SetPoint("BOTTOMLEFT", cta, "BOTTOMLEFT", 0, 0)
	liquid:SetPoint("BOTTOMRIGHT", cta, "BOTTOMRIGHT", 0, 0)
	liquid:SetHeight(3)
	liquid:SetColorTexture(acR, acG, acB, 0.95)

	local glow = cta:CreateTexture(nil, "BACKGROUND", nil, 1)
	glow:SetPoint("TOPLEFT", cta, "TOPLEFT", -2, 2)
	glow:SetPoint("BOTTOMRIGHT", cta, "BOTTOMRIGHT", 2, -2)
	glow:SetColorTexture(goR, goG, goB, 0.25)
	glow:SetAlpha(0.18)

	local shimmer = cta:CreateTexture(nil, "OVERLAY")
	shimmer:SetWidth(8)
	shimmer:SetHeight(3)
	shimmer:SetPoint("BOTTOMLEFT", cta, "BOTTOMLEFT", 0, 0)
	shimmer:SetColorTexture(1, 1, 1, 0.55)
	shimmer:SetAlpha(0)

	-- 6 pre-allocated tiny particle dots (BACKGROUND behind solid card/cta strips)
	local dots = {}
	for j = 1, 6 do
		local d = mini:CreateTexture(nil, "BACKGROUND", nil, 2)
		d:SetWidth(2)
		d:SetHeight(2)
		d:SetColorTexture(ptR, ptG, ptB, 0.92)
		d:SetAlpha(0)
		dots[j] = d
	end

	-- Static skin name label (NEVER inside a Scale-animated frame)
	local label = T.Text(btn, "caption", "white", "CENTER", "medium")
	label:SetPoint("BOTTOM", btn, "BOTTOM", 0, 4)
	label:SetWidth(w - 2) -- (a caption cannot shrink: "Colourblind-Safe" is one word and needs the card's whole width)
	Try(label, "SetWordWrap", true)
	Try(label, "SetMaxLines", 2)
	label:SetText(captionName(W.L[(info and (info.name or info.label)) or sid], w - 2))

	safeScript(btn, "OnEnter", function(self)
		self.hover = true
		if self.bg and self.bg.SetColor then self.bg:SetColor("hover") end
	end)
	safeScript(btn, "OnLeave", function(self)
		self.hover = nil
		if self.bg and self.bg.SetColor then self.bg:SetColor(self.selected and "hover" or "raised") end
	end)
	safeScript(btn, "OnClick", function(self)
		if type(T.SetTheme) == "function" then pcall(T.SetTheme, self.skinId) end
		paintPicker()
		if type(UI.UpdateSettings) == "function" then UI.UpdateSettings() end
	end)
	T.Press(btn, { fill = btn.bg, pressed = "line", hover = "hover", rest = function(self) return self.selected and "hover" or "raised" end })
	T.Tip(btn, W.L[(info and (info.name or info.label)) or sid], W.L["Live preview on a mini Ride screen. Click to apply."])

	local mc = {
		btn = btn,
		skinId = sid,
		bg = btn.bg,
		ring = btn.ring,
		mini = mini,
		w = miniW,
		cta = cta,
		ctaW = ctaW,
		liquid = liquid,
		glow = glow,
		shimmer = shimmer,
		swirl = swirl,
		matTex = matTex,
		matAlpha = min(0.85, matAlpha * 0.85),
		matAnim = matAnim,
		borderGlow = borderGlow,
		runner = runner,
		logo = logo,
		dots = dots,
	}
	return mc
end

-- (2.9.1) Glass: how much of a living skin's drifting backdrop shows through the cards and rows (0 to 40 percent, 20
-- by default; T.GlassPercent). Its name and the slider only: no tooltip, no line of explaining text. The row is in the
-- card with the rows round it and shows only while a living skin is on (Row:SetShown lays the card out again).
local function glassValue()
	if type(T.GlassSetting) == "function" then return T.GlassSetting() end
	local g = tonumber(db().glass) or 20
	return max(0, min(40, floor(g + 0.5)))
end

local function livingOn()
	if type(T.IsLiving) == "function" then return T.IsLiving() == true end
	return false
end

-- the Glass row shows only under a living skin; true when that changed (the page is laid out again)
local function syncGlassRow()
	local r = pickerControls.glassRow
	if not (r and type(r.SetShown) == "function") then return false end
	local want = livingOn()
	local sl = pickerControls.glass
	if sl and sl.Set and not sl.pending and sl.value ~= glassValue() then sl:Set(glassValue()) end
	if (r.off ~= true) == want then return false end
	r:SetShown(want)
	return true
end
TP.SyncGlass = syncGlassRow

local function buildGlass(parent, y)
	local rowFn = RowsMod.row
	if type(rowFn) ~= "function" or type(T.Slider) ~= "function" then return y end
	local label = W.L["Glass"]
	local r
	r, y = rowFn(parent, y, label, nil, nil, "slider", nil, { tip = false })
	local sl = T.Slider(r, INNER - 28, {
		min = 0, max = 40, step = 1, value = glassValue(),
		format = function(v) return ("%d%%"):format(tonumber(v) or 0) end,
		onChange = function(v)
			if type(T.SetGlass) == "function" then
				T.SetGlass(v)
			else
				v = max(0, min(40, floor((tonumber(v) or 20) + 0.5)))
				db().glass = v
				if type(T.RefreshGlass) == "function" then T.RefreshGlass() end
				if W.Fire then W.Fire("SETTINGS", "glass") end
			end
		end,
	})
	sl.holder:SetPoint("LEFT", r.below, "LEFT", 0, 0)
	sl.get = glassValue
	sl.row = r
	pickerControls.glass, pickerControls.glassRow = sl, r
	local st = RowsMod.st
	if st and st.controls then st.controls.glass = sl end
	if st and st.sliders then st.sliders[#st.sliders + 1] = sl end
	if not livingOn() then r:SetShown(false) end
	return y
end

if type(W.Listen) == "function" then
	W.Listen("THEME", function()
		if syncGlassRow() and type(UI.LayoutSettings) == "function" then pcall(UI.LayoutSettings) end
	end)
end

-- Build the Settings Theme Picker section inside a Settings page.
-- Returns the new y coordinate.
function TP.Build(parent, y)
	local rowFn = RowsMod.row
	local toggleFn = RowsMod.toggleRow
	local segFn = RowsMod.segmented
	if type(rowFn) ~= "function" then return y end

	local list = getSkinList()
	local cols = #list <= 4 and max(1, #list) or 3
	local nRows = math.ceil(#list / cols)
	-- (card 80 tall) the canvas takes the top 50, the name below it two caption lines ("Colourblind-Safe" wraps), 4 from the edge
	local gap, cardH, rowGap = 6, 80, 6
	local belowH = nRows * cardH + max(0, nRows - 1) * rowGap + 8

	local pr
	pr, y = rowFn(parent, y, W.L["Living skins"], W.L["Live animated previews."],
		W.L["Pick a skin to preview it live on a mini Ride screen. Applies at once."], 54 + belowH)

	pickerHost = pr.below
	miniCards = {}
	local cardW = floor((INNER - 28 - gap * max(0, cols - 1)) / cols)
	-- The nine previews (about 25 widgets each) are made the first time their row shows, not with Settings: Settings is
	-- built a moment after the window's first open (UI/Window.lua) and most players never open this page. Not while a
	-- fade plays either (the game would drop their first alpha): a tenth of a second later.
	local host, built = pr.below, false
	local function makeCards()
		if built or not host:IsVisible() then return end
		if animatingUp(host) then
			if type(W.After) == "function" then W.After(0.1, makeCards) end
			return
		end
		built = true
		for i = 1, #list do
			local sid = list[i]
			local info = getSkinInfo(sid)
			local colIdx = (i - 1) % cols
			local rowIdx = floor((i - 1) / cols)
			local mc = buildMiniRide(host, sid, info, cardW, cardH, colIdx * (cardW + gap), 2 + rowIdx * (cardH + rowGap))
			miniCards[#miniCards + 1] = mc
		end
		paintPicker()
	end

	pr.below:HookScript("OnShow", function()
		makeCards()
		startDriver()
	end)
	pr.below:HookScript("OnHide", function() stopDriver() end)

	-- Particle intensity row (Off / Low / Medium / High)
	local ir
	ir, y = rowFn(parent, y, W.L["Particle intensity"], W.L["Ambient skin particles."],
		W.L["Choose Off, Low, Medium, or High for skin particles."], 84)
	local choices = {}
	for i = 1, #INTENSITY_CHOICES do
		local ch = INTENSITY_CHOICES[i]
		choices[i] = { value = ch.value, label = W.L[ch.label], tip = W.L[ch.tip] }
	end
	-- (script time) its four buttons are made the first time the row shows, as the previews are: the Off / Low / Medium /
	-- High strip is most of this section's cost, and Settings is built in one go a moment after the window's first open
	pickerControls.intensity = nil
	local function makeIntensity()
		if pickerControls.intensity or type(segFn) ~= "function" or not ir:IsVisible() then return end
		local seg = segFn(ir, choices, intensityLevel(), function(v)
			db().particleIntensity = v
			if W.Fire then W.Fire("SETTINGS", "particleIntensity") end
			local fx = W.FX
			local parts = (type(fx) == "table" and type(fx.Particles) == "table" and fx.Particles)
				or (type(fx) == "table" and type(fx.Living) == "table" and type(fx.Living.Particles) == "table" and fx.Living.Particles)
				or nil
			if parts and type(parts.SetIntensity) == "function" then
				pcall(parts.SetIntensity, v)
			end
			paintPicker()
		end, INNER - 28, 30)
		seg:SetPoint("BOTTOMLEFT", ir, "BOTTOMLEFT", 16, 12)
		pickerControls.intensity = seg
		if RowsMod.st and RowsMod.st.controls then
			RowsMod.st.controls.particleIntensity = seg
		end
	end
	ir:HookScript("OnShow", makeIntensity)
	makeIntensity()

	-- (2.9.1) Glass: shown only while a living skin is on
	y = buildGlass(parent, y)

	-- Colourblind-safe toggle
	if type(toggleFn) == "function" then
		y = toggleFn(parent, y, "colorblind", W.L["Colourblind-safe palette"],
			W.L["Stronger contrast and clear colour pairs."],
			W.L["Switches the current skin to clearer high-contrast colours."],
			function() return db().colorblind == true end,
			function(on)
				db().colorblind = on and true or false
				if W.Fire then W.Fire("SETTINGS", "colorblind") end
				if type(T.ApplyTheme) == "function" and type(T.ThemeId) == "function" then
					pcall(T.ApplyTheme, T.ThemeId(), true)
				end
				paintPicker()
			end)
		if RowsMod.st and RowsMod.st.controls then
			pickerControls.colorblind = RowsMod.st.controls.colorblind
		end
	end

	-- Preview effects button (/wuber theme test)
	if type(RowsMod.buttonRow) == "function" then
		local btnCtl
		y, btnCtl = RowsMod.buttonRow(parent, y, "themeTestBtn",
			W.L["Test living effects"],
			W.L["Play a 20-second showcase."],
			W.L["Plays every living effect and particle style for 20 seconds."],
			W.L["Run test"],
			function() TP.RunTest() end)
		pickerControls.testBtn = btnCtl
	end

	paintPicker()
	return y
end

TP.BuildRow = TP.Build

---------------------------------------------------------------------------
-- /wuber theme test: 20-second living effects & particles showcase
---------------------------------------------------------------------------

local function stopTest()
	testRunning = false
	if testFrame then
		if testFrame.matFX and testFrame.matFX.Stop then pcall(testFrame.matFX.Stop, testFrame.matFX) end
		if testFrame.borderFX and testFrame.borderFX.Stop then pcall(testFrame.borderFX.Stop, testFrame.borderFX) end
		if testFrame.tabFX and testFrame.tabFX.Stop then pcall(testFrame.tabFX.Stop, testFrame.tabFX) end
		if testFrame.rollFX and testFrame.rollFX.Stop then pcall(testFrame.rollFX.Stop, testFrame.rollFX) end
		if testFrame.ctaFX and testFrame.ctaFX.Stop then pcall(testFrame.ctaFX.Stop, testFrame.ctaFX) end
		if testFrame.liqFX and testFrame.liqFX.Stop then pcall(testFrame.liqFX.Stop, testFrame.liqFX) end
		testFrame:SetScript("OnUpdate", nil)
		testFrame:Hide()
	end
end

local function onTestUpdate(_, elapsed)
	if not testRunning or not testFrame or not testFrame:IsVisible() or inCombat() then
		stopTest()
		return
	end
	if stillMode() then
		if testFrame.stageText and reduceMotion() then
			testFrame.stageText:SetText(W.L["Reduce Motion is on: static preview."])
		end
		if testFrame.progFill then
			testFrame.progFill:SetWidth(testFrame.progW)
		end
		testRunning = false
		testFrame:SetScript("OnUpdate", nil)
		return
	end

	testTime = testTime + (elapsed or 0)
	if testTime >= TEST_DURATION then
		stopTest()
		return
	end

	local t = testTime
	local frac = min(1, max(0, t / TEST_DURATION))
	if testFrame.progFill then
		testFrame.progFill:SetWidth(max(2, floor(testFrame.progW * frac)))
	end

	local secLeft = max(0, floor(TEST_DURATION - t + 0.999))
	if secLeft ~= testLastSec then
		testLastSec = secLeft
		if testFrame.timerText then
			testFrame.timerText:SetText(secLeft .. "s")
		end
	end

	local stageIdx = 1
	for i = 1, #TEST_STAGES do
		if t >= TEST_STAGES[i].start and t < TEST_STAGES[i].stop then
			stageIdx = i
			break
		end
	end
	if stageIdx ~= testLastStage then
		testLastStage = stageIdx
		if testFrame.stageText then
			testFrame.stageText:SetText(W.L[TEST_STAGES[stageIdx].title])
		end
		-- Trigger FX.Motion / FX.Particles hooks once per stage change
		local motion = motionAPI()
		local parts = particlesAPI()
		if testFrame.tabFX and type(testFrame.tabFX.SelectIndex) == "function" then
			local tabIdx = (stageIdx <= 2) and 1 or ((stageIdx <= 4) and 2 or 3)
			pcall(testFrame.tabFX.SelectIndex, testFrame.tabFX, tabIdx, 3, false)
		end
		if stageIdx == 1 then
			if testFrame.rollFX and type(testFrame.rollFX.Snap) == "function" then
				pcall(testFrame.rollFX.Snap, testFrame.rollFX, 0)
			end
			if testFrame.liqFX and type(testFrame.liqFX.ShowHover) == "function" then
				pcall(testFrame.liqFX.ShowHover, testFrame.liqFX)
			end
		elseif stageIdx == 2 then
			if testFrame.ctaFX and type(testFrame.ctaFX.Start) == "function" then
				pcall(testFrame.ctaFX.Start, testFrame.ctaFX)
			end
		elseif stageIdx == 3 then
			if motion and type(motion.DriverAccept) == "function" then
				pcall(motion.DriverAccept, testFrame.slideCard, { fromY = -18, duration = 0.38 })
			end
			if testFrame.rollFX and type(testFrame.rollFX.SetValue) == "function" then
				pcall(testFrame.rollFX.SetValue, testFrame.rollFX, 100, 2.4)
			end
		elseif stageIdx == 4 then
			if motion and type(motion.PaidBurst) == "function" then
				pcall(motion.PaidBurst, testFrame.stageBox, 0, 0) -- offsets from the stage's centre
			elseif motion and type(motion.Burst) == "function" then
				pcall(motion.Burst, testFrame.stageBox, 0, 0)
			end
			if motion and type(motion.ReadyFlash) == "function" then
				pcall(motion.ReadyFlash, testFrame.card)
			elseif motion and type(motion.Flash) == "function" then
				pcall(motion.Flash, testFrame.card)
			end
			if parts and testFrame.partsFX and type(parts.Burst) == "function" then
				-- (handle, kind, count, x, y): x and y from the layer's bottom-left corner
				pcall(parts.Burst, testFrame.partsFX, "coin", 14, (testFrame.boxW or 328) * 0.5, (testFrame.boxH or 160) * 0.5)
			end
		end
	end

	-- Stage animations (NEVER Scale on any frame holding text!)
	local localT = t - TEST_STAGES[stageIdx].start
	-- Liquid bottom-edge strip (<= 4 px, non-text height)
	if testFrame.ctaLiquid then
		local lf = (stageIdx == 1) and ((localT * 0.65) % 1.0) or (0.35 + 0.45 * (0.5 + 0.5 * sin(t * 2.2)))
		testFrame.ctaLiquid:SetHeight(max(1, min(4, floor(lf * 4 + 0.5))))
	end
	-- Swirl & glow (non-text alpha/rotation)
	if testFrame.swirl then
		testFrame.swirl:SetAlpha((stageIdx == 2) and 0.9 or 0.4)
		if testFrame.swirl.SetRotation then
			testFrame.swirl:SetRotation(t * 2.2)
		end
	end
	-- Card slide-and-settle (horizontal offset on non-text strip)
	if testFrame.slideCard then
		local sx = 0
		if stageIdx == 3 then
			local p = min(1, localT / 1.2)
			sx = (1 - p) * (1 - p) * 60
		end
		testFrame.slideCard:ClearAllPoints()
		testFrame.slideCard:SetPoint("TOPLEFT", testFrame.stageBox, "TOPLEFT", 14 + sx, -14)
	end
	-- Number count-up (uses RollCounter when available, integer fallback otherwise)
	if stageIdx == 3 and not testFrame.rollFX then
		local val = floor(min(100, (localT / 3.0) * 100))
		if val ~= testLastNum then
			testLastNum = val
			if testFrame.countText then
				testFrame.countText:SetText(val .. "%")
			end
		end
	elseif testLastNum ~= 0 and stageIdx ~= 3 and not testFrame.rollFX then
		testLastNum = 0
		if testFrame.countText then testFrame.countText:SetText("") end
	end
	-- Ready flash / double flash (alpha overlay)
	if testFrame.flash then
		local fa = 0
		if stageIdx == 4 then
			local pulse = sin(localT * 6.28318 * 1.5)
			if pulse > 0 then fa = pulse * 0.35 end
		end
		testFrame.flash:SetAlpha(fa)
	end
	-- Pre-allocated shimmer bar (<= 4 px bottom edge strip)
	if testFrame.shimmer then
		local sp = (t * 0.8) % 1.0
		local sx = sp * (testFrame.ctaW - 24)
		testFrame.shimmer:ClearAllPoints()
		testFrame.shimmer:SetPoint("BOTTOMLEFT", testFrame.cta, "BOTTOMLEFT", sx, 0)
		testFrame.shimmer:SetAlpha(sin(sp * 3.14159) * 0.45)
	end
	-- Pre-allocated particle burst / ambient pool (16 textures)
	local dots = testFrame.dots
	if dots then
		local boost = (stageIdx == 4 or stageIdx == 5) and 1.0 or 0.45
		local f = intensityFactor(intensityLevel())
		if f == 0 then f = 0.65 end -- Showcase still previews particles even when ambient is Off
		for j = 1, #dots do
			local d = dots[j]
			local dp = (t * (0.4 + (j % 5) * 0.14) + j * 0.0625) % 1.0
			local dx = 12 + ((j * 37) % max(20, testFrame.boxW - 24)) + sin(dp * 6.28318 + j) * 8
			local dy = -8 - (1.0 - dp) * (testFrame.boxH - 20)
			d:ClearAllPoints()
			d:SetPoint("TOPLEFT", testFrame.stageBox, "TOPLEFT", dx, dy)
			d:SetAlpha(sin(dp * 3.14159) * 0.9 * boost * f)
		end
	end
end

-- Repaints every colour the showcase set itself (stage, driver card, button, bar, flash, dots) from the active skin,
-- so a text always sits on a panel of the skin it is drawn in (the skin's own text-on-card pairs pass 4.5:1).
local function paintShowcase(f)
	local C = T.C
	if type(C) ~= "table" or not f.boxBg then return end
	local function set(tex, c, mul, a)
		if tex and c then tex:SetColorTexture(c[1] * mul, c[2] * mul, c[3] * mul, a or 1) end
	end
	set(f.boxBg, C.black, 1)
	set(f.scBg, C.card, 1)
	set(f.ctaBg, C.accent, 0.3)
	set(f.ctaLiquid, C.accent, 1, 0.95)
	set(f.flash, C.gold, 1)
	set(f.progBg, C.line, 1)
	set(f.progFill, C.accent, 1)
	if f.swirl and f.swirl.SetVertexColor and C.accent then
		f.swirl:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.85)
	end
	if f.dots then
		for j = 1, #f.dots do
			set(f.dots[j], (j % 3 == 0) and C.gold or C.accent, 1, 0.95)
		end
	end
end

local function buildTestFrame()
	if testFrame then return testFrame end
	local W0, H0 = 360, 290
	local f = CreateFrame("Frame", "WuberThemeTestFrame", UIParent)
	f:SetWidth(W0)
	f:SetHeight(H0)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(130)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:HookScript("OnHide", function()
		if not inCombat() and UI and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
	f:Hide()

	local card = T.Card and T.Card(f, W0, H0, { colour = "panel", radius = 16, border = "accent", shadow = true, solid = true }) or f
	if card ~= f then card:SetAllPoints(f) end
	f.card = card

	local title = T.Text(card, "heading", "white", "LEFT", "bold")
	title:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -14)
	-- the title keeps clear of the countdown (right edge 62 in, about 30 wide) and the X: a longer title in another
	-- language takes a notch smaller size (T.Fit) instead of running into "20s"
	title:SetWidth(W0 - 16 - 62 - 30 - 8)
	title:SetText(W.L["Theme effects showcase"])
	f.title = title

	local timerText = T.Text(card, "sub", "gold", "RIGHT", "bold")
	timerText:SetPoint("TOPRIGHT", card, "TOPRIGHT", -62, -17)
	timerText:SetText("20s")
	f.timerText = timerText

	local stopBtn = T.Pill(card, "X", "dark", 28, 28)
	stopBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
	safeScript(stopBtn, "OnClick", stopTest)
	T.Tip(stopBtn, W.L["Stop"], W.L["Stop the effects showcase."])

	local stageText = T.Text(card, "sub", "muted", "LEFT", "medium")
	stageText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	stageText:SetWidth(W0 - 32)
	stageText:SetText(W.L[TEST_STAGES[1].title])
	f.stageText = stageText

	-- Showcase stage box
	local boxW, boxH = W0 - 32, 160
	local box = CreateFrame("Frame", nil, card)
	box:SetWidth(boxW)
	box:SetHeight(boxH)
	box:SetPoint("TOP", card, "TOP", 0, -64)
	local boxBg = box:CreateTexture(nil, "BACKGROUND", nil, -8)
	boxBg:SetAllPoints(box)
	local cBlack = T.C and T.C.black or { 0.05, 0.05, 0.11 }
	boxBg:SetColorTexture(cBlack[1], cBlack[2], cBlack[3], 1)
	f.boxBg = boxBg
	f.stageBox = box
	f.boxW, f.boxH = boxW, boxH

	-- Particle stage: a plain frame over the stage's own fill and under the cards (which carry every text on opaque
	-- panels). The layer sits one level below it, so it can never be drawn over a text.
	local stageFx = CreateFrame("Frame", nil, box)
	stageFx:SetAllPoints(box)
	stageFx:SetFrameLevel((box:GetFrameLevel() or 1) + 3)
	local partsApi = particlesAPI()
	if partsApi and type(partsApi.Attach) == "function" then
		local okP, hP = pcall(partsApi.Attach, stageFx, {})
		if okP and hP then f.partsFX = hP end
	end

	local slideCard = CreateFrame("Frame", nil, box)
	slideCard:SetWidth(boxW - 28)
	slideCard:SetHeight(52)
	slideCard:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -14)
	if type(slideCard.SetFrameLevel) == "function" then
		slideCard:SetFrameLevel((box:GetFrameLevel() or 1) + 4)
	end
	local scBg = slideCard:CreateTexture(nil, "BACKGROUND")
	scBg:SetAllPoints(slideCard)
	local cCard = T.C and T.C.card or { 0.13, 0.12, 0.23 }
	scBg:SetColorTexture(cCard[1], cCard[2], cCard[3], 1)
	f.scBg = scBg
	f.slideCard = slideCard

	local swirl = slideCard:CreateTexture(nil, "ARTWORK")
	swirl:SetWidth(34)
	swirl:SetHeight(34)
	swirl:SetPoint("LEFT", slideCard, "LEFT", 10, 0)
	local cAcc = T.C and T.C.accent or { 0.66, 0.45, 0.96 }
	if swirl.SetTexture then
		pcall(swirl.SetTexture, swirl, "Interface\\AddOns\\Wuber\\Media\\skins\\glow_halo")
		if swirl.SetBlendMode then pcall(swirl.SetBlendMode, swirl, "ADD") end
		if swirl.SetVertexColor then pcall(swirl.SetVertexColor, swirl, cAcc[1], cAcc[2], cAcc[3], 0.85) end
	end
	f.swirl = swirl

	-- Real Wuber crest logo untouched (never tinted or recoloured)
	local logo = type(T.Tex) == "function" and T.Tex(slideCard, "crest", "ARTWORK", 2) or slideCard:CreateTexture(nil, "ARTWORK", nil, 2)
	if logo then
		if type(T.Tex) ~= "function" and logo.SetTexture then
			pcall(logo.SetTexture, logo, (T.MEDIA or "Interface\\AddOns\\Wuber\\Media\\") .. "crest")
		end
		logo:SetWidth(28)
		logo:SetHeight(28)
		logo:SetPoint("CENTER", swirl, "CENTER", 0, 0)
	end
	f.logo = logo

	local countText = T.Text(slideCard, "heading", "gold", "RIGHT", "bold")
	countText:SetPoint("RIGHT", slideCard, "RIGHT", -12, 0)
	countText:SetText("")
	f.countText = countText

	local ctaW = boxW - 28
	local cta = CreateFrame("Frame", nil, box)
	cta:SetWidth(ctaW)
	cta:SetHeight(32)
	cta:SetPoint("BOTTOM", box, "BOTTOM", 0, 18)
	if type(cta.SetFrameLevel) == "function" then
		cta:SetFrameLevel((box:GetFrameLevel() or 1) + 4)
	end
	local ctaBg = cta:CreateTexture(nil, "BACKGROUND")
	ctaBg:SetAllPoints(cta)
	ctaBg:SetColorTexture(cAcc[1] * 0.3, cAcc[2] * 0.3, cAcc[3] * 0.3, 1)
	f.ctaBg = ctaBg

	local ctaLiquid = cta:CreateTexture(nil, "ARTWORK")
	ctaLiquid:SetPoint("BOTTOMLEFT", cta, "BOTTOMLEFT", 0, 0)
	ctaLiquid:SetPoint("BOTTOMRIGHT", cta, "BOTTOMRIGHT", 0, 0)
	ctaLiquid:SetHeight(3)
	ctaLiquid:SetColorTexture(cAcc[1], cAcc[2], cAcc[3], 0.95)

	local shimmer = cta:CreateTexture(nil, "OVERLAY")
	shimmer:SetWidth(24)
	shimmer:SetHeight(3)
	shimmer:SetPoint("BOTTOMLEFT", cta, "BOTTOMLEFT", 0, 0)
	shimmer:SetColorTexture(1, 1, 1, 0.5)
	shimmer:SetAlpha(0)
	f.cta, f.ctaW, f.ctaLiquid, f.shimmer = cta, ctaW, ctaLiquid, shimmer

	local flash = box:CreateTexture(nil, "BACKGROUND", nil, 2)
	flash:SetAllPoints(box)
	local cGold = T.C and T.C.gold or { 0.98, 0.77, 0.24 }
	flash:SetColorTexture(cGold[1], cGold[2], cGold[3], 1)
	flash:SetAlpha(0)
	f.flash = flash

	-- Pre-allocated 16 particle textures (BACKGROUND behind solid opaque cards)
	local dots = {}
	for j = 1, 16 do
		local d = box:CreateTexture(nil, "BACKGROUND", nil, 3)
		d:SetWidth(4)
		d:SetHeight(4)
		if j % 3 == 0 then
			d:SetColorTexture(cGold[1], cGold[2], cGold[3], 0.95)
		else
			d:SetColorTexture(cAcc[1], cAcc[2], cAcc[3], 0.95)
		end
		d:SetAlpha(0)
		dots[j] = d
	end
	f.dots = dots

	-- Progress bar (non-text width only)
	local progW = W0 - 32
	local progBg = card:CreateTexture(nil, "BACKGROUND")
	progBg:SetWidth(progW)
	progBg:SetHeight(6)
	progBg:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 16, 44)
	local cLine = T.C and T.C.line or { 0.2, 0.19, 0.33 }
	progBg:SetColorTexture(cLine[1], cLine[2], cLine[3], 1)
	f.progBg = progBg

	local progFill = card:CreateTexture(nil, "ARTWORK")
	progFill:SetWidth(2)
	progFill:SetHeight(6)
	progFill:SetPoint("LEFT", progBg, "LEFT", 0, 0)
	progFill:SetColorTexture(cAcc[1], cAcc[2], cAcc[3], 1)
	f.progW, f.progFill = progW, progFill

	local doneBtn = T.Pill(card, W.L["Stop"], "dark", 90, 28)
	doneBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -16, 10)
	safeScript(doneBtn, "OnClick", stopTest)
	T.Tip(doneBtn, W.L["Stop"], W.L["Close the showcase preview."])

	-- Attach showcase tab strip + sliding underline
	local tabBar = CreateFrame("Frame", nil, card)
	tabBar:SetWidth(W0 - 120)
	tabBar:SetHeight(20)
	tabBar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 16, 14)
	f.tabBar = tabBar

	-- Attach living FX handles (nil-safe)
	local motion = motionAPI()
	if motion then
		if type(motion.AttachMaterial) == "function" then
			local okM, hM = pcall(motion.AttachMaterial, box, {})
			if okM and hM then f.matFX = hM end
		end
		if type(motion.AttachBorder) == "function" then
			local okB, hB = pcall(motion.AttachBorder, card, { pad = 4 })
			if okB and hB then f.borderFX = hB end
		end
		if type(motion.AttachTabUnderline) == "function" then
			local okT, hT = pcall(motion.AttachTabUnderline, tabBar, { height = 3 })
			if okT and hT then f.tabFX = hT end
		end
		if type(motion.RollCounter) == "function" then
			local okR, hR = pcall(motion.RollCounter, countText, 0, { fmt = "%d%%", duration = 2.4 })
			if okR and hR then f.rollFX = hR end
		end
		if type(motion.AttachLiquid) == "function" then
			local okL, hL = pcall(motion.AttachLiquid, cta, {})
			if okL and hL then f.liqFX = hL end
		end
		if type(motion.AttachCTA) == "function" then
			local okC, hC = pcall(motion.AttachCTA, cta, {})
			if okC and hC then f.ctaFX = hC end
		end
	end

	f:HookScript("OnHide", function()
		testRunning = false
		if f.matFX and f.matFX.Stop then pcall(f.matFX.Stop, f.matFX) end
		if f.borderFX and f.borderFX.Stop then pcall(f.borderFX.Stop, f.borderFX) end
		if f.tabFX and f.tabFX.Stop then pcall(f.tabFX.Stop, f.tabFX) end
		if f.rollFX and f.rollFX.Stop then pcall(f.rollFX.Stop, f.rollFX) end
		if f.ctaFX and f.ctaFX.Stop then pcall(f.ctaFX.Stop, f.ctaFX) end
		if f.liqFX and f.liqFX.Stop then pcall(f.liqFX.Stop, f.liqFX) end
		f:SetScript("OnUpdate", nil)
	end)

	if type(UISpecialFrames) == "table" then
		local found = false
		for i = 1, #UISpecialFrames do
			if UISpecialFrames[i] == "WuberThemeTestFrame" then found = true break end
		end
		if not found then UISpecialFrames[#UISpecialFrames + 1] = "WuberThemeTestFrame" end
	end

	-- the stage, cards, bar and particle dots take the active skin's colours: now, and on every theme change
	T.OnTheme(f, function() if testFrame == f then paintShowcase(f) end end)
	paintShowcase(f)

	testFrame = f
	return f
end

function TP.RunTest()
	if inCombat() then
		if type(UI.Toast) == "function" then UI.Toast(W.L["Leave combat first"], "warn") end
		return false
	end
	local f = buildTestFrame()
	testTime = 0
	testLastStage = 0
	testLastSec = -1
	testLastNum = -1
	testRunning = true
	if f.stageText then f.stageText:SetText(W.L[TEST_STAGES[1].title]) end
	if f.timerText then f.timerText:SetText("20s") end
	if f.progFill then f.progFill:SetWidth(2) end
	if f.flash then f.flash:SetAlpha(0) end
	paintShowcase(f)
	f:Show()
	if not stillMode() then
		local curSkin = type(T.ThemeId) == "function" and T.ThemeId() or nil
		if f.matFX and f.matFX.SetSkin and curSkin then pcall(f.matFX.SetSkin, f.matFX, curSkin) end
		if f.matFX and f.matFX.Start then pcall(f.matFX.Start, f.matFX) end
		if f.borderFX and f.borderFX.Start then pcall(f.borderFX.Start, f.borderFX) end
		if f.tabFX and f.tabFX.SelectIndex then pcall(f.tabFX.SelectIndex, f.tabFX, 1, 3, true) end
	end
	f:SetScript("OnUpdate", onTestUpdate)
	return true
end

TP.StopTest = stopTest
function TP.IsTesting() return testRunning end
-- the Living skins row's preview area (Settings > This window), or nil before Settings is built: the layout scene scrolls to it
function TP.PreviewHost() return pickerHost end
function TP.GlassRow() return pickerControls.glassRow end
function TP.GlassSlider() return pickerControls.glass end

-- Clean shutdown in combat
W.On("PLAYER_REGEN_DISABLED", function()
	stopDriver()
	stopTest()
end)

Mod.TEST_DURATION = TEST_DURATION
Mod.TEST_STAGES = TEST_STAGES
Mod.INTENSITY_CHOICES = INTENSITY_CHOICES

---------------------------------------------------------------------------
-- The rows of Settings > This window: the size and the height of the window, the effects, the realm type, the language, the
-- streaming switches, wide pages, the theme
---------------------------------------------------------------------------

-- (a block of its own: these rows read the saved data through the settings rows' db, the picker above through its own)
do
local db = RowsMod.db
local set = RowsMod.set
local st = RowsMod.st
local call = RowsMod.call
local row = RowsMod.row
local toggleRow = RowsMod.toggleRow
local section = RowsMod.section
local inCombat = RowsMod.inCombat
local resetDone = RowsMod.resetDone

local REALM_TYPE_LABELS = { PvE = "PvE", PvP = "PvP", RP = "RP", RPPvP = "RP-PvP", HC = "Hardcore" }
local REALM_TYPES = {
	{ id = "PvE", label = "PvE" },
	{ id = "PvP", label = "PvP" },
	{ id = "RP", label = "RP" },
	{ id = "RPPvP", label = "RP-PvP" },
	{ id = "HC", label = "Hardcore" },
}

local function formatRuleset(rs)
	if type(rs) ~= "string" then return nil end
	local reg, typ = rs:match("^([A-Z]+)%-(.+)$")
	if not (reg and typ) then return rs end
	return W.Lf("%s %s", W.L[reg], W.L[REALM_TYPE_LABELS[typ] or typ])
end

local function realmTypeDesc()
	local rs = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
	if not rs then return W.L["Not known"] end
	local label = formatRuleset(rs)
	if type(W.RulesetChosen) == "function" and RowsMod.call(W.RulesetChosen) == true then
		return W.Lf("%s · Set by you.", label)
	end
	return label
end

function Mod.syncRealmType()
	local r = st.realmTypeRow
	if not r then return end
	local rs = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
	local chosen = rs ~= nil and type(W.RulesetChosen) == "function" and RowsMod.call(W.RulesetChosen) == true
	if r.SetSub then r:SetSub(realmTypeDesc()) end
	-- 2.7.1: whenever the game names no realm type, so a wrong remembered one can be put right
	local named = type(W.NamedRuleset) == "function" and RowsMod.call(W.NamedRuleset) or nil
	local canChoose = (rs == nil) or chosen or named == nil
	if r.button then
		r.button:SetShown(canChoose)
		if canChoose and r.SetValue then
			r:SetValue(rs == nil and W.L["Choose"] or W.L["Change"])
		end
	end
end

function Mod.SetRealmTypePickerOpen() end

function Mod.realmTypeRow(parent, y)
	local r, open, picker, regSeg, selRegion
	local function setOpen(want)
		open = want and true or false
		if open then
			local cur = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
			selRegion = (type(cur) == "string" and cur:match("^([A-Z]+)%-")) or "EU"
			if not picker then
				local w = RowsMod.INNER - 28
				picker = CreateFrame("Frame", nil, r)
				picker:SetSize(w, 102)
				regSeg = RowsMod.segmented(picker, {
					{ value = "EU", label = W.L["EU"] },
					{ value = "US", label = W.L["US"] },
				}, selRegion, function(v) selRegion = v end, w, 28)
				regSeg:SetPoint("TOPLEFT", picker, "TOPLEFT", 0, -2)
				regSeg.buttonsByVal = { EU = regSeg.buttons[1], US = regSeg.buttons[2] }
				st.controls.realmTypeRegion = regSeg
				local cols, gap, btnH = 3, 6, 28
				local btnW = math.floor((w - gap * (cols - 1)) / cols)
				local typeBtns = {}
				for i, t in ipairs(REALM_TYPES) do
					local colIdx = (i - 1) % cols
					local rowIdx = math.floor((i - 1) / cols)
					local tb = T.Pill(picker, W.L[t.label], "dark", btnW, btnH)
					tb:SetPoint("TOPLEFT", picker, "TOPLEFT", colIdx * (btnW + gap), -(36 + rowIdx * (btnH + gap)))
					tb.fill:SetColor("raised")
					tb:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
					safeScript(tb, "OnClick", function()
						if type(W.SetRuleset) == "function" then RowsMod.call(W.SetRuleset, selRegion .. "-" .. t.id) end
						setOpen(false)
						Mod.syncRealmType()
						if type(UI.UpdateSettings) == "function" then UI.UpdateSettings() end
					end)
					typeBtns[t.id] = tb
				end
				st.controls.realmTypeTypes = typeBtns
				st.controls.realmTypePicker = picker
			elseif regSeg and regSeg.SetValue then
				regSeg:SetValue(selRegion, true)
			end
		end
		if picker then picker:SetShown(open) end
		r.below = open and picker or nil
		if r.group then r.group:Layout() end
		if type(UI.LayoutSettings) == "function" then UI.LayoutSettings() end
	end
	Mod.SetRealmTypePickerOpen = setOpen
	local realmTip = W.L["The game no longer names your realm. Choose the realm type your character plays on, so Wuber shows drivers and Pioneer Drivers from your own world."]
	r, y = RowsMod.row(parent, y, W.L["Realm type"], realmTypeDesc(), realmTip,
		nil, nil, { right = "button", value = W.L["Choose"], onClick = function() setOpen(not open) end })
	st.realmTypeRow = r
	st.controls.realmTypeBtn = r.button
	Mod.syncRealmType()
	return y
end

function Mod.syncWinHeight()
	local seg = st.controls.winHeight
	if not seg then return end
	local v = db().winHeight == "tall" and "tall" or "normal"
	if seg.value ~= v and seg.SetValue then seg:SetValue(v, true) end
end

-- (2.9.0) "Size": the window's size by name, as the size card asks it (UI.SetSize); one click, the window changes at once.
-- The Window size slider under it stays for any size between.
function Mod.sizeRow(parent, y)
	local sizeTip = W.L["Small, Medium and Large are fixed sizes, and the game's own UI scale makes them smaller or bigger with the rest of your interface. Fit my screen picks a size for your screen by itself."]
	local fitTip = W.L["A size made for your screen by itself."]
	local sr
	sr, y = RowsMod.row(parent, y, W.L["Size"], W.L["Small, Medium, Large, or a size made for your screen."], sizeTip, 84)
	local seg = RowsMod.segmented(sr, {
		{ value = "small", label = W.L["Small"], tip = sizeTip },
		{ value = "medium", label = W.L["Medium"], tip = sizeTip },
		{ value = "large", label = W.L["Large"], tip = sizeTip },
		{ value = "fit", label = W.L["Fit my screen"], tip = fitTip },
	}, UI.SizeChoice and UI.SizeChoice() or "fit", function(v)
		if UI.SetSize then UI.SetSize(v) end
	end, INNER - 12, 30, { byLabel = true, pad = 6 })
	seg:SetPoint("BOTTOMLEFT", sr, "BOTTOMLEFT", 6, 12)
	seg.row = sr
	st.controls.sizeChoice = seg
	return y
end

-- (2.9.0) the sizes by name show the saved ones (the window's, the driving window's), wherever they were set; the slider too
function Mod.syncSizes()
	local c = st.controls or {}
	if c.sizeChoice and UI.SizeChoice and c.sizeChoice.value ~= UI.SizeChoice() then c.sizeChoice:SetValue(UI.SizeChoice()) end
	local dsz = c["drive.miniSize"]
	if dsz and UI.DriveSizeChoice and dsz.value ~= UI.DriveSizeChoice() then dsz:SetValue(UI.DriveSizeChoice()) end
	if c.scale and not c.scale.pending and Mod.scaleNow and math.abs((c.scale.value or 0) - Mod.scaleNow()) > 0.001 then c.scale:Set(Mod.scaleNow()) end
end
W.Listen("SETTINGS", function(key)
	if (key == "scale" or key == "miniScale") and st.panel then Mod.syncSizes() end
end)

function Mod.winHeightRow(parent, y)
	local tip = W.L["Tall makes the window taller so lists show more rows, within your screen height."]
	local hr
	hr, y = RowsMod.row(parent, y, W.L["Window height"], W.L["Taller lists show more rows."], tip, 84)
	local cur = db().winHeight == "tall" and "tall" or "normal"
	local seg = RowsMod.segmented(hr, {
		{ value = "normal", label = W.L["Normal"], tip = tip },
		{ value = "tall", label = W.L["Tall"], tip = tip },
	}, cur, function(v)
		db().winHeight = v == "tall" and "tall" or "normal"
		W.Fire("SETTINGS", "winHeight")
	end, INNER - 28, 30, { byLabel = false })
	seg:SetPoint("BOTTOMLEFT", hr, "BOTTOMLEFT", 16, 12)
	st.controls.winHeight = seg
	return y
end

-- (2.7.1) Effects (Full / Light / Off) on This window: the same W.db.fx setting as Sound and effects.
function Mod.fxRow(parent, y)
	local er; er, y = RowsMod.row(parent, y, W.L["Effects"], W.L["Portals, sparkles and celebrations."], W.L["Full: every effect. Light: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you."], 84)
	local fxTip1, fxTip2, fxTip3 = W.L["Every effect, full screen portals included."], W.L["Effects in the window only, still badges."], W.L["No effects. Calm and quick."]
	local fx = RowsMod.segmented(er, { { value = "full", label = W.L["Full"], tip = fxTip1 }, { value = "light", label = W.L["Light"], tip = fxTip2 }, { value = "off", label = W.L["Off"], tip = fxTip3 } }, T.FxLevel(), function(v) RowsMod.set("fx", v) end, INNER - 28, 30)
	fx:SetPoint("BOTTOMLEFT", er, "BOTTOMLEFT", 16, 12)
	st.controls.fxWindow = fx
	fx.row = er
	local tp = UI.ThemePicker
	if type(tp) == "table" and type(tp.Build) == "function" then
		local ok, ny = pcall(tp.Build, parent, y)
		if ok and type(ny) == "number" then y = ny end
	end
	return y
end

function Mod.scaleNow()
	local s = N(db().scale)
	if s then return s end
	local win = UI.state and UI.state.win
	return win and N(win:GetScale()) or 1
end

-- (2.5.0, the languages) "Show Wuber in English": only on a client whose language Wuber shows to players, so an
-- English client (and one whose language Wuber has no file for) has no such row. It is there whether Wuber shows
-- that language or English right now: it is the way back too. Core/Locale.lua reads the setting at ADDON_LOADED.
local function languageRow(parent, y)
	if not (type(W.Locale.Offered) == "function" and W.Locale.Offered()) then return y end
	y = toggleRow(parent, y, "showEnglish", W.L["Show Wuber in English"], W.L["Wuber's own text in English instead of your game's language; a change takes effect after a /reload."], "",
		function() return db().showEnglish == true end, function(on) set("showEnglish", on and true or nil) end)
	return y
end

-- (2.7.1) "Streaming: hide names": Wuber's own windows show other players as "Rider 1" / "Driver 2" (W.ShowName); off by default.
-- Display only: nothing sent, saved or matched changes. The windows redraw at once.
local function streamRow(parent, y)
	return toggleRow(parent, y, "streamHide", W.L["Streaming: hide names"], W.L["Other players show as Rider 1 or Driver 2 in Wuber."],
		W.L["On: Wuber's own windows show other players as Rider 1, Driver 2 and so on instead of their names, so a stream of your screen does not show them there. A player keeps the same number until you log out. Whispers, invites and trades still use their real names, and the game's own windows and chat do not change. Nothing about it is sent to other players. Off: names show as usual."],
		function() return db().streamHide == true end,
		function(on)
			set("streamHide", on and true or false)
			if type(UI.Refresh) == "function" then UI.Refresh(true) end
		end)
end

-- (2.7.2) "Streaming: login cover marker": UI.StreamMark draws its block while in the world (it listens to SETTINGS).
local function streamMarkRow(parent, y)
	-- (the tooltip is named on the row's own line: the text fit coverage reads it as a tooltip, which sizes itself)
	return toggleRow(parent, y, "streamMark", W.L["Streaming: login cover marker"], W.L["A tiny mark the Wuber Streamer Kit looks for."], W.L["On: while you are in the world, Wuber draws a tiny two-colour block in the top-left corner of the game. The Wuber Streamer Kit looks for it in OBS and shows your game on stream only while the block is there, so the login screen and your account name never reach your viewers. The kit's overlay hides the block. Nothing is sent to other players. Off: no block."],
		function() return db().streamMark == true end, function(on) set("streamMark", on and true or false) end)
end

local function foldDB()
	local d = db()
	return type(d.fold) == "table" and d.fold or {}
end

local function buildWindow8(rest, y)
	local wr
	wr, y = row(rest, y, W.L["Wide pages"], W.L["Some pages open out to two panes."],
		W.L["Auto: pages that need room (the drivers, booking, trips, settings and the Drive screens) open wide when your game window has room. Always narrow: Wuber stays phone-sized. The button at the top of the window opens or closes a page too."], 84)
	local resetW = RowsMod.pillW(W.L["Reset"], 80, 30) -- (gauntlet #43) the label's room is the width less the height: 64 left 34, too little for "Reset" at a big window scale
	local seg = RowsMod.segmented(wr, {
		{ value = "auto", label = W.L["Auto"], tip = W.L["Open wide where it helps, when there is room."] },
		{ value = "narrow", label = W.L["Always narrow"], tip = W.L["Always phone-sized."] },
	}, foldDB().narrow and "narrow" or "auto", function(v)
		if type(UI.WindowWide) == "function" then
			call(UI.WindowWide, v == "auto")
		else
			local d = db()
			if type(d.fold) ~= "table" then d.fold = { v = 1, pages = {} } end
			d.fold.narrow = v == "narrow"
		end
		W.Fire("SETTINGS", "fold")
	end, INNER - 28 - resetW - 8, 30, { byLabel = true }) -- (#266) segments sized by their words: "Always narrow" is the longer one
	seg:SetPoint("BOTTOMLEFT", wr, "BOTTOMLEFT", 16, 12)
	st.controls.foldWide = seg
	local resetBtn = T.Pill(wr, W.L["Reset"], "dark", resetW, 30)
	resetBtn:SetPoint("LEFT", seg, "RIGHT", 8, 0)
	resetBtn.fill:SetColor("raised")
	resetBtn:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(resetBtn, "OnClick", function()
		local F = UI.Fold
		-- (decisions N) what the reset forgets (each page's choice, Always narrow), kept only in the Undo
		local f0, n, pages = foldDB(), 0, {}
		local narrow = f0.narrow == true
		for k, v in pairs(type(f0.pages) == "table" and f0.pages or {}) do pages[k] = v n = n + 1 end
		if narrow then n = n + 1 end
		if type(F) == "table" and type(F.Reset) == "function" then call(F.Reset) end
		if st.controls.foldWide and st.controls.foldWide.SetValue then st.controls.foldWide:SetValue("auto", true) end
		resetDone(n, function()
			local f = foldDB()
			f.pages, f.narrow = pages, narrow
			if type(F) == "table" then call(F.Apply) end
			if st.controls.foldWide and st.controls.foldWide.SetValue then st.controls.foldWide:SetValue(narrow and "narrow" or "auto", true) end
			W.Fire("SETTINGS", "fold")
		end, W.L["Every page is back to Auto"])
	end)
	T.Tip(resetBtn, W.L["Reset"], W.L["Each page remembers whether you opened or closed it with the button at the top. This forgets them all: every page goes back to Auto."])
	st.controls.foldReset = resetBtn
	return y
end

local function themeRow(parent, y)
	local order = type(T.THEME_ORDER) == "table" and T.THEME_ORDER or { "classic" }
	local cols = #order <= 4 and math.max(1, #order) or 3
	local nRows = math.ceil(#order / cols)
	local gapT, btnH, rowGap = 6, 48, 6
	local belowH = nRows * btnH + math.max(0, nRows - 1) * rowGap + 6
	local tr
	tr, y = row(parent, y, W.L["Theme"], W.L["Look of the Wuber window."],
		W.L["Changes the colours of the Wuber window at once without /reload. Pre-baked bezel art, badges and the floating driver button keep their own look."], 54 + belowH)
	local themeCtl = { buttons = {}, byId = {}, value = T.ThemeId and T.ThemeId() or "classic" }
	local btnW = math.floor((INNER - 28 - gapT * math.max(0, cols - 1)) / cols)
	local function paintThemes()
		local cur = type(T.ThemeId) == "function" and T.ThemeId() or "classic"
		themeCtl.value = cur
		for _, tb in ipairs(themeCtl.buttons) do
			local on = tb.themeId == cur
			tb.selected = on
			tb.ring:SetShown(on)
			tb.bg:SetColor((on or tb.hover) and "hover" or "raised")
		end
	end
	themeCtl.Paint = paintThemes
	function themeCtl.SetValue(self, id)
		if type(T.SetTheme) == "function" then T.SetTheme(id) end
		paintThemes()
	end
	for i, tid in ipairs(order) do
		local th = type(T.THEMES) == "table" and T.THEMES[tid]
		if type(th) == "table" and type(th.c) == "table" then
			local colIdx = (i - 1) % cols
			local rowIdx = math.floor((i - 1) / cols)
			local tb = CreateFrame("Button", nil, tr.below)
			tb:SetSize(btnW, btnH)
			tb:SetPoint("TOPLEFT", tr.below, "TOPLEFT", colIdx * (btnW + gapT), -2 - rowIdx * (btnH + rowGap))
			tb:RegisterForClicks("LeftButtonUp")
			tb.themeId, tb.value = tid, tid
			tb.bg = T.Rounded(tb, "raised", 10, "BACKGROUND", 0)
			tb.ring = T.Outline(tb, "accent", 2)
			tb.ring:SetShown(false)
			tb.chosen = tb.ring
			-- Live preview swatch showing this theme's fixed surface, card, accent and gold colours.
			local sw = CreateFrame("Frame", nil, tb)
			sw:SetSize(btnW - 14, 18)
			sw:SetPoint("TOP", tb, "TOP", 0, -6)
			sw.bg = T.Line(sw, { th.c.black[1], th.c.black[2], th.c.black[3], 1 }, 1, "ARTWORK")
			sw.bg:SetAllPoints(sw)
			sw.card = T.Line(sw, { th.c.card[1], th.c.card[2], th.c.card[3], 1 }, 1, "OVERLAY")
			sw.card:SetSize(math.floor((btnW - 14) * 0.48), 10)
			sw.card:SetPoint("LEFT", sw, "LEFT", 4, 0)
			sw.accent = T.Circle(sw, 8, { th.c.accent[1], th.c.accent[2], th.c.accent[3], 1 }, "OVERLAY")
			sw.accent:SetPoint("RIGHT", sw, "RIGHT", -13, 0)
			sw.gold = T.Circle(sw, 8, { th.c.gold[1], th.c.gold[2], th.c.gold[3], 1 }, "OVERLAY")
			sw.gold:SetPoint("RIGHT", sw, "RIGHT", -3, 0)
			tb.swatch = sw
			tb.label = T.Text(tb, "caption", "white", "CENTER", "medium")
			tb.label:SetPoint("BOTTOM", tb, "BOTTOM", 0, 5)
			tb.label:SetWidth(btnW - 8)
			tb.label:SetText(th.name or tid)
			safeScript(tb, "OnEnter", function(self)
				self.hover = true
				self.bg:SetColor("hover")
			end)
			safeScript(tb, "OnLeave", function(self)
				self.hover = nil
				self.bg:SetColor(self.selected and "hover" or "raised")
			end)
			T.Press(tb, { fill = tb.bg })
			safeScript(tb, "OnClick", function(self)
				if type(T.SetTheme) == "function" then T.SetTheme(self.themeId) end
				paintThemes()
				if type(UI.UpdateSettings) == "function" then UI.UpdateSettings() end
			end)
			T.Tip(tb, th.name or tid, W.Lf("%s Applies at once without /reload. Pre-baked bezel art, badges and the floating driver button keep their own look.", th.desc or ""))
			themeCtl.buttons[#themeCtl.buttons + 1] = tb
			themeCtl.byId[tid] = tb
		end
	end
	paintThemes()
	st.controls.theme = themeCtl
	st.themeRow = tr
	return y
end

-- "Wide pages" shows the saved choice
function Mod.syncWidePages()
	local c = st.controls or {}
	local fw = c.foldWide
	if fw then
		local v = foldDB().narrow and "narrow" or "auto"
		if fw.value ~= v then fw:SetValue(v) end
	end
end

Mod.languageRow, Mod.streamRow, Mod.streamMarkRow = languageRow, streamRow, streamMarkRow
Mod.buildWindow8, Mod.themeRow = buildWindow8, themeRow
-- the old names (these stood in UI.Settings.Rows, which loads before this file)
RowsMod.languageRow, RowsMod.streamRow, RowsMod.streamMarkRow = languageRow, streamRow, streamMarkRow
RowsMod.buildWindow8, RowsMod.themeRow = buildWindow8, themeRow

-- the two pages of This window (UI.Settings.Panel calls it with its makePage(page, advanced)); its check and footer are in UI.Settings.Rows
local scaleNow = Mod.scaleNow
function Mod.buildWindowPage(makePage)
	-- This window: always shown
	local winSec = makePage("window", false)
	st.winSec = winSec
	st.rest = winSec
	st.secY.window = { winSec, 0 }
	local y = section(winSec, 6, W.L["This window"])
	y = toggleRow(winSec, y, "advanced", W.L["Advanced mode"], W.L["Every setting, and Wuber's extra tools."],
		W.L["Advanced mode shows every setting, the wide window, crews, statistics and the other extra tools. Turning it off hides them again and changes nothing you have set."],
		function() return type(W.Advanced) == "function" and W.Advanced() == true end,
		function(on)
			if type(W.SetAdvanced) == "function" then W.SetAdvanced(on) end
			UI.UpdateSettings()
		end)
	local wr if Mod.sizeRow then y = Mod.sizeRow(winSec, y) end -- (2.9.0) Size: Small / Medium / Large / Fit my screen
	wr, y = row(winSec, y, W.L["Window size"], W.L["let go to apply"],
		W.L["Makes the Wuber window bigger or smaller."], "slider")
	y = y + RowsMod.grow(wr, 4)
	local resetW = RowsMod.pillW(W.L["Reset"], 64, 26) -- (k4) as wide as its words need, 64 at least
	local sizeSlider = T.Slider(wr, INNER - 28 - resetW - 10, {
		min = 0.6, max = 1.6, step = 0.05, value = scaleNow(),
		format = function(v) return math.floor(v * 100 + 0.5) .. "%" end,
		onChange = function(v) set("scale", v) end, live = false,
	})
	sizeSlider.holder:SetPoint("LEFT", wr.below, "LEFT", 0, 0)
	T.Tip(sizeSlider, W.L["Window size"], W.L["Drag to make the window bigger or smaller."])
	st.controls.scale = sizeSlider
	local resetBtn = T.Pill(wr, W.L["Reset"], "dark", resetW, 26)
	resetBtn:SetPoint("RIGHT", wr.below, "RIGHT", 0, 0)
	resetBtn.fill:SetColor("raised")
	resetBtn:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(resetBtn, "OnClick", function()
		local d = db()
		local pos0, scale0 = d.pos, d.scale -- (decisions N) kept only in the Undo
		d.pos, d.scale = nil, nil
		W.Fire("SETTINGS", "pos")
		W.Fire("SETTINGS", "scale")
		local function putBack()
			d.pos, d.scale = pos0, scale0
			W.Fire("SETTINGS", "pos")
			W.Fire("SETTINGS", "scale")
			st.controls.scale:Set(scaleNow())
			local function place()
				if UI.ApplyScale then UI.ApplyScale() end
				if UI.PlaceWindow then UI.PlaceWindow() end
			end
			if inCombat() and W.AfterCombat then W.AfterCombat(place) else place() end
		end
		local function moveBack()
			local wwin = UI.state and UI.state.win
			if wwin then
				if UI.ApplyScale then UI.ApplyScale() end
				-- the default place keeps clear of the chat box, like a first open
				if not (UI.PlaceWindow and UI.PlaceWindow()) then
					wwin:ClearAllPoints()
					wwin:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
				end
			end
			RowsMod.resetDone((pos0 ~= nil and 1 or 0) + (scale0 ~= nil and 1 or 0), putBack, W.L["Window back in its usual place"])
		end
		st.controls.scale:Set(scaleNow())
		if inCombat() then
			-- (HUNT-59) the window cannot move in a fight: move it after, and only then say it is back
			UI.Toast(W.L["Window moves after combat"], "info")
			if W.AfterCombat then W.AfterCombat(moveBack) end
		else
			moveBack()
		end
	end)
	T.Tip(resetBtn, W.L["Reset"], W.L["Puts the window back at its usual place and size: the middle of the screen, or beside the chat box when the middle would cover it."])
	st.controls.resetPos = resetBtn
	y = Mod.winHeightRow(winSec, y) y = Mod.streamRow(winSec, y) y = Mod.streamMarkRow(winSec, y) y = Mod.themeRow(winSec, y) y = Mod.languageRow(winSec, y) y = Mod.fxRow(winSec, y) y = Mod.realmTypeRow(winSec, y) y = RowsMod.featureRows(winSec, y, "window") winSec.baseH = y + 6 -- (2.5.0) the language row: none on an English client

	-- This window: Advanced (Wide pages)
	local winAdv = makePage("window", true)
	y = 6
	y = buildWindow8(winAdv, y)
	winAdv.baseH = y + 6
end
end -- (the rows of This window)
