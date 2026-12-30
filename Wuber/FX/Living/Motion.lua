-- Module: FX.Living.Motion
-- Purpose: Flat phone-style living motion effects (8 per-skin panel materials, liquid button fills,
--   breathing/sweeping CTA glow, animated borders, spinning portal swirl, spring card slide-and-settle,
--   rolling number counters, sliding tab underlines, Paid coin burst + flash, Ready double-flash + ring,
--   Driver Accept spring-slam + shine, gold shimmer sweep) on ONE shared zero-GC OnUpdate driver.
-- API: W.FX.Motion, M.AttachLiquid, M.AttachCTA, M.AttachPortalSwirl, M.AttachMaterial, M.AttachBorder,
--   M.AttachFrame, M.AttachPhoneArt, M.AttachFlipbook, M.AttachTabUnderline, M.SpringIn, M.CountUp, M.RollCounter, M.Burst,
--   M.PaidBurst, M.ReadyFlash, M.DriverAccept, M.AttachShimmer, M.Flash, M.StopAll, M.Refresh, M.Stats,
--   M.CellCoords, M.MATERIAL_MODES, M.GLASS_LAYER, M.GlassBed, M.LivingGlass
-- Internals: (none)
-- Uses: Theme.Tokens
-- Later: (none)
-- Events: listens On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, On UI_SCALE_CHANGED, On DISPLAY_SIZE_CHANGED, SETTINGS;
--   fires (none)
-- Standalone: no
-- Test: tests/fx/living_fx_test.lua, tests/fx/living_crossfade_test.lua, tests/fx/living_layers_test.lua
-- Also tested in: tests/v3_foundation/living_glass_test.lua
-- From: new (living-themes)
--
-- Performance & safety contract:
--   - Zero per-frame table, string, or closure allocations.
--   - ONE shared driver frame (created hidden) that hides completely when nothing moves.
--   - Nothing animates while hidden, in combat (InCombatLockdown()), or with Reduce Motion on.
--   - NEVER Scale-animates any frame (only Alpha, SetPoint offset, SetRotation, SetTexCoord, Width/Height).
--   - Nil-safe for /reload before TOC reload.

local _, W = ...
local Mod = W.Module("FX.Living.Motion", { "Theme.Tokens" })
local T = W.Theme or {}
local FX = W.FX
if not FX then
	FX = {}
	W.FX = FX
end

local M = {}
FX.Motion = M

local SKIN_DIR = "Interface\\AddOns\\Wuber\\Media\\skins\\"
local SHEET = SKIN_DIR .. "particles_sheet"
local TEX = {
	liquidWave = SKIN_DIR .. "liquid_wave_mask",
	liquidBody = SKIN_DIR .. "liquid_fill_body",
	shimmer = SKIN_DIR .. "shimmer_sweep",
	ctaBorder = SKIN_DIR .. "cta_border_sweep",
	borderGlow = SKIN_DIR .. "skin_border_glow",
	borderRunner = SKIN_DIR .. "border_runner",
	glowHalo = SKIN_DIR .. "glow_halo",
	portalOuter = SKIN_DIR .. "portal_swirl_outer",
	portalInner = SKIN_DIR .. "portal_swirl_inner",
	portalCore = SKIN_DIR .. "portal_core_glow",
	readyRing = SKIN_DIR .. "ready_ring",
	expandingRing = SKIN_DIR .. "expanding_ring",
	coinBurst = SKIN_DIR .. "coin_burst_sheet",
	readyFlash = SKIN_DIR .. "ready_flash_sheet",
	driverAccept = SKIN_DIR .. "driver_accept_sheet",
	sheet = SHEET,
	matArcane = SKIN_DIR .. "mat_arcane_plasma",
	matFel = SKIN_DIR .. "mat_fel_fire",
	matGold = SKIN_DIR .. "mat_liquid_gold",
	matMolten = SKIN_DIR .. "mat_molten_rock",
	matFrost = SKIN_DIR .. "mat_frost_ice",
	matShadow = SKIN_DIR .. "mat_shadow_smoke",
	matNeon = SKIN_DIR .. "mat_midnight_neon",
	matDaylight = SKIN_DIR .. "mat_daylight_sun",
	matColorblind = SKIN_DIR .. "mat_colorblind_safe",
}

-- Particle sheet cells (256x256, 4x4 grid of 64x64 cells, matching art-pipeline contract)
local CELL = {
	ember = 0,
	mote = 1,
	spark = 2,
	streak = 3,
	snow = 4,
	snowDot = 5,
	wisp = 6,
	dust = 7,
	coin = 8,
	coinTilt = 9,
	star = 10,
	diamond = 11,
	sunbeam = 12,
	bubble = 13,
	ring = 14,
	dot = 15,
}
M.CELL = CELL

-- Lazy UV rects for 4x4 particle sheet (small 2px inset avoids neighbor bleed at scale 0.64/1.15; built on first use)
local floor, sin, cos, exp, abs, min, max, pi = math.floor, math.sin, math.cos, math.exp, math.abs, math.min, math.max, math.pi
local format, tostring, pcall, type = string.format, tostring, pcall, type
local twoPi = pi * 2

local SHEET_UV = setmetatable({}, {
	__index = function(t, idx)
		if type(idx) ~= "number" or idx < 0 or idx > 15 then return nil end
		local pad = 2 / 256
		local col = idx % 4
		local row = floor(idx / 4)
		local uv = { col * 0.25 + pad, (col + 1) * 0.25 - pad, row * 0.25 + pad, (row + 1) * 0.25 - pad }
		t[idx] = uv
		return uv
	end,
})

function M.CellCoords(idx)
	local uv = SHEET_UV[idx] or SHEET_UV[0]
	return uv[1], uv[2], uv[3], uv[4]
end

---------------------------------------------------------------------------
-- Small helpers (zero allocations on hot path)
---------------------------------------------------------------------------

local function now()
	if GetTime then
		local v = GetTime()
		if type(v) == "number" then return v end
	end
	return 0
end

local combatFlag = false

local function inCombat()
	if combatFlag then return true end
	if InCombatLockdown and InCombatLockdown() then return true end
	return false
end

local function isReduced()
	if T.ReduceMotion and T.ReduceMotion() then return true end
	local db = W.db
	if type(db) == "table" and db.fx == "off" then return true end
	-- particle Intensity "Off" means fully still, like Reduce motion
	if type(db) == "table" and db.particleIntensity == "off" then return true end
	return false
end

local function blocked()
	return isReduced() or inCombat()
end

local function isIntensityOff()
	local db = W.db
	return type(db) == "table" and db.particleIntensity == "off"
end

local function isFlipbookBlocked()
	return blocked() or isIntensityOff()
end

-- (2.9.2) Moving material layers also stay on a still frame under Effects: Light (db.fx == "light")
local function isLayersBlocked()
	if blocked() then return true end
	local db = W.db
	if type(db) == "table" and db.fx == "light" then return true end
	return false
end

local function isVisible(frame)
	if not frame then return false end
	if type(frame.IsVisible) == "function" then
		local ok, v = pcall(frame.IsVisible, frame)
		if ok then return v == true end
	end
	if type(frame.IsShown) == "function" then
		local ok, v = pcall(frame.IsShown, frame)
		if ok then return v == true end
	end
	return true
end

local function safeSetRotation(tex, rad)
	if tex and type(tex.SetRotation) == "function" then
		pcall(tex.SetRotation, tex, rad)
	end
end

local function setA(obj, a)
	if obj and obj.SetAlpha then obj:SetAlpha(a) end
end

local function setVC(obj, r, g, b, a)
	if obj and obj.SetVertexColor then obj:SetVertexColor(r, g, b, a) end
end

-- (2.9.1, the maintainer: "the animated bits at top seem low fps") a 4x4 flipbook draws frame f on one texture and
-- frame f + 1 on a twin over it, crossfaded by x (0..1, the time between the two frames), so the picture flows at the
-- game's frame rate while the motion keeps the flipbook's speed. The two alphas for a base alpha: ADD sums the two
-- (base * (1 - x) and base * x); BLEND keeps what shows through constant (1 - (1 - a1)(1 - a2) = base), which with
-- the twin on top weights the frames base * (1 - x) and base * x too. No tables: two numbers back.
local function crossfadeAlphas(base, x, additive)
	local a2 = base * x
	if additive then return base - a2, a2 end
	if a2 >= 1 then return 0, a2 end
	local a1 = 1 - (1 - base) / (1 - a2)
	if a1 < 0 then a1 = 0 end
	return a1, a2
end
M.CrossfadeAlphas = crossfadeAlphas

local function safeSetClips(frame)
	if frame and type(frame.SetClipsChildren) == "function" then
		pcall(frame.SetClipsChildren, frame, true)
	end
end

local function safeSetTexture(tex, path, blend, wrapH, wrapV)
	if not tex then return end
	if wrapH then
		local ok = pcall(tex.SetTexture, tex, path, wrapH, wrapV or "CLAMPTOBLACKADDITIVE")
		if not ok then pcall(tex.SetTexture, tex, path) end
		-- (the wrap the texture was given: a REPEAT layer's window may run past 1, tests/theme/living_contrast_test.lua)
		tex.wuberWrap = ok and wrapH or nil
	else
		pcall(tex.SetTexture, tex, path)
		tex.wuberWrap = nil
	end
	if blend and type(tex.SetBlendMode) == "function" then
		pcall(tex.SetBlendMode, tex, blend)
	end
end

local function tokenRGB(role, fbR, fbG, fbB)
	local themeColors = T.C
	local c = type(role) == "table" and role or (themeColors and themeColors[role])
	if type(c) == "table" then
		return c[1] or fbR, c[2] or fbG, c[3] or fbB
	end
	return fbR, fbG, fbB
end

local function clamp01(v)
	if v < 0 then return 0 elseif v > 1 then return 1 end
	return v
end

local function easeOutCubic(k)
	local r = 1 - k
	return 1 - r * r * r
end

local function frameWidth(f, fallback)
	if f and type(f.GetWidth) == "function" then
		local ok, w = pcall(f.GetWidth, f)
		if ok and type(w) == "number" and w > 1 then return w end
	end
	return fallback or 120
end

local function frameHeight(f, fallback)
	if f and type(f.GetHeight) == "function" then
		local ok, h = pcall(f.GetHeight, f)
		if ok and type(h) == "number" and h > 1 then return h end
	end
	return fallback or 32
end

-- Deterministic pseudo-random helper so bursts do not perturb shared math.random ride IDs
local rngSeed = 1337
local function nextRand()
	rngSeed = (rngSeed * 16807) % 2147483647
	return (rngSeed - 1) / 2147483646
end

---------------------------------------------------------------------------
-- Shared zero-GC driver (ONE OnUpdate for all living motion)
---------------------------------------------------------------------------

local driver = nil
local driverShown = false
local activeList = {}
local activeCount = 0
local registry = setmetatable({}, { __mode = "k" }) -- all persistent handles for Refresh / Theme change
local stepDispatch = {} -- kind -> function(h, elapsed, t) -> keepAlive (bool)

local function syncDriver()
	if not driver then return end
	local want = activeCount > 0 and not blocked()
	if want == driverShown then return end
	driverShown = want
	if want then
		driver:Show()
	else
		driver:Hide()
	end
end

local function activate(h)
	if not h or h.active then return end
	if not driver then
		driver = CreateFrame("Frame", nil, UIParent)
		driver:Hide()
		driver:SetScript("OnUpdate", Mod.onUpdate)
	end
	activeCount = activeCount + 1
	activeList[activeCount] = h
	h.active = true
	h.activeIdx = activeCount
	syncDriver()
end

local function deactivate(h)
	if not h or not h.active then return end
	local idx = h.activeIdx
	local last = activeList[activeCount]
	activeList[idx] = last
	if last then last.activeIdx = idx end
	activeList[activeCount] = nil
	activeCount = activeCount - 1
	h.active = false
	h.activeIdx = 0
	syncDriver()
end

local function onUpdate(_, elapsed)
	if blocked() then
		driverShown = false
		if driver then driver:Hide() end
		return
	end
	if type(elapsed) ~= "number" or elapsed < 0 then elapsed = 0 end
	if elapsed > 0.1 then elapsed = 0.1 end
	local t = now()
	local i = 1
	while i <= activeCount do
		local h = activeList[i]
		local fn = h and stepDispatch[h.kind]
		local keep = false
		if fn then
			keep = fn(h, elapsed, t)
		end
		if keep then
			if activeList[i] == h then i = i + 1 end
		elseif h and h.active and activeList[h.activeIdx] == h then
			deactivate(h)
		elseif activeList[i] == h then
			-- Swap-remove without allocating (skip if fn already deactivated or replaced slot i)
			local last = activeList[activeCount]
			activeList[i] = last
			if last then last.activeIdx = i end
			activeList[activeCount] = nil
			activeCount = activeCount - 1
			if h then
				h.active = false
				h.activeIdx = 0
			end
		end
	end
	if activeCount <= 0 then
		activeCount = 0
		driverShown = false
		if driver then driver:Hide() end
	end
end
Mod.onUpdate = onUpdate

local function hookHostVisibility(h, frame)
	if not frame or type(frame.SetScript) ~= "function" then return end
	frame:SetScript("OnShow", function()
		if h.onHostShow then h:onHostShow() end
	end)
	frame:SetScript("OnHide", function()
		deactivate(h)
		if h.onHostHide then h:onHostHide() end
	end)
end

---------------------------------------------------------------------------
-- 1. Liquid bottom-up fill on button hover/press
---------------------------------------------------------------------------

local LiquidProto = {}
LiquidProto.__index = LiquidProto

local MAX_LIQUID_STRIP = 4
local MAX_MOMENT_SEC = 1.45

local function liquidApply(h)
	local p = h.progress
	local hostW = frameWidth(h.host, 140)
	local maxH = min(MAX_LIQUID_STRIP, max(1, h.maxHeight or MAX_LIQUID_STRIP))
	local fillH = min(maxH, maxH * p)
	if fillH < 0.5 then
		h.body:Hide()
		h.wave:Hide()
		h.bodyShown = false
		return
	end
	if not h.bodyShown then
		h.body:Show()
		h.wave:Show()
		h.bodyShown = true
	end
	h.body:SetHeight(fillH)
	setA(h.body, h.alpha * (0.42 + 0.58 * p))
	h.wave:SetWidth(hostW)
	if blocked() then
		h.wave:SetPoint("BOTTOMLEFT", h.body, "TOPLEFT", 0, -2)
		setA(h.wave, h.alpha * (p > 0.05 and p < 0.99 and 0.95 or 0.35 * p))
		h.wave:SetTexCoord(0, 1, 0, 1)
	else
		local u = h.waveOffset
		local wobbleY = -2 + sin(h.wavePhase * 3.8) * 0.5
		if fillH + (2 + wobbleY) > MAX_LIQUID_STRIP then
			wobbleY = MAX_LIQUID_STRIP - fillH - 2
		end
		h.wave:SetPoint("BOTTOMLEFT", h.body, "TOPLEFT", 0, wobbleY)
		setA(h.wave, min(1, h.alpha * (p > 0.04 and p < 0.99 and 1.25 or 0.50 * p)))
		h.wave:SetTexCoord(u, u + 1, 0, 1)
	end
end

stepDispatch.liquid = function(h, elapsed)
	if not isVisible(h.host) then
		return false
	end
	local diff = h.target - h.progress
	if abs(diff) > 0.002 then
		local k = min(1, elapsed * h.speed)
		h.progress = h.progress + diff * k
		h.wobbleBoost = min(1, h.wobbleBoost + abs(diff) * elapsed * 8)
	else
		h.progress = h.target
		h.wobbleBoost = max(0, h.wobbleBoost - elapsed * 2.6)
	end
	local spd = h.waveSpeed * (1 + h.wobbleBoost * 0.9)
	h.waveOffset = h.waveOffset + elapsed * spd
	if h.waveOffset >= 1 then h.waveOffset = h.waveOffset - 1 end
	h.wavePhase = h.wavePhase + elapsed * (2.6 + h.wobbleBoost * 3.0)
	if h.wavePhase > twoPi * 16 then h.wavePhase = h.wavePhase - twoPi * 16 end
	liquidApply(h)
	return h.progress > 0.002 or h.target > 0.002
end

function LiquidProto.SetColor(self, roleOrTbl)
	self.colorRole = roleOrTbl or "accent"
	local r, g, b = tokenRGB(self.colorRole, 0.66, 0.45, 0.96)
	setVC(self.body, r, g, b, 1)
	setVC(self.wave, min(1, r + 0.25), min(1, g + 0.25), min(1, b + 0.25), 1)
end

function LiquidProto:SetProgress(val)
	val = clamp01(tonumber(val) or 0)
	self.target = val
	if blocked() then
		self.progress = val
		liquidApply(self)
		deactivate(self)
		return
	end
	if val > 0 or self.progress > 0 then
		if isVisible(self.host) then activate(self) else liquidApply(self) end
	end
end

function LiquidProto:ShowHover()
	self.target = self.hoverLevel
	if blocked() then
		self.progress = self.hoverLevel
		liquidApply(self)
		return
	end
	if isVisible(self.host) then activate(self) end
end

function LiquidProto:ShowPress()
	self.target = 1
	if blocked() then
		self.progress = 1
		liquidApply(self)
		return
	end
	if isVisible(self.host) then activate(self) end
end

function LiquidProto:HideFill()
	self.target = 0
	if blocked() then
		self.progress = 0
		liquidApply(self)
		deactivate(self)
		return
	end
	if self.progress > 0.002 and isVisible(self.host) then
		activate(self)
	else
		self.progress = 0
		liquidApply(self)
		deactivate(self)
	end
end

function LiquidProto:Stop()
	self.target = 0
	self.progress = 0
	liquidApply(self)
	deactivate(self)
end

function LiquidProto:Refresh()
	self:SetColor(self.colorRole)
	if blocked() then
		self.progress = self.target
		liquidApply(self)
		deactivate(self)
	elseif (self.progress > 0.002 or self.target > 0.002) and isVisible(self.host) then
		activate(self)
	end
end

function LiquidProto:onHostShow()
	if (self.progress > 0.002 or self.target > 0.002) and not blocked() then
		activate(self)
	else
		liquidApply(self)
	end
end

function M.AttachLiquid(btn, opts)
	if not btn then return nil end
	if btn.wuberLiquid then return btn.wuberLiquid end
	opts = opts or {}
	local holder = CreateFrame("Frame", nil, btn)
	holder:SetAllPoints(btn)
	local baseLvl = type(btn.GetFrameLevel) == "function" and (btn:GetFrameLevel() or 1) or 1
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(baseLvl) end
	safeSetClips(holder)

	local body = holder:CreateTexture(nil, "BACKGROUND", nil, 1)
	safeSetTexture(body, TEX.liquidBody, "BLEND")
	body:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
	body:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
	body:SetHeight(1)
	body:Hide()

	local wave = holder:CreateTexture(nil, "BACKGROUND", nil, 2)
	safeSetTexture(wave, TEX.liquidWave, "ADD", "REPEAT", "CLAMPTOBLACKADDITIVE")
	wave:SetHeight(2)
	wave:SetPoint("BOTTOMLEFT", body, "TOPLEFT", 0, -2)
	wave:Hide()

	local h = setmetatable({
		kind = "liquid",
		host = btn,
		holder = holder,
		body = body,
		wave = wave,
		bodyShown = false,
		maxHeight = min(MAX_LIQUID_STRIP, max(1, tonumber(opts.maxHeight) or MAX_LIQUID_STRIP)),
		colorRole = opts.color or "accent",
		alpha = opts.alpha or 0.42,
		hoverLevel = opts.hoverLevel or 0.62,
		speed = opts.speed or 11,
		waveSpeed = opts.waveSpeed or 0.55,
		progress = 0,
		target = 0,
		waveOffset = 0,
		wavePhase = 0,
		wobbleBoost = 0,
		active = false,
		activeIdx = 0,
	}, LiquidProto)
	h:SetColor(h.colorRole)
	hookHostVisibility(h, holder)

	if opts.hookMouse ~= false and type(btn.HookScript) == "function" then
		pcall(btn.HookScript, btn, "OnEnter", function() h:ShowHover() end)
		pcall(btn.HookScript, btn, "OnLeave", function() h:HideFill() end)
		pcall(btn.HookScript, btn, "OnMouseDown", function() h:ShowPress() end)
		pcall(btn.HookScript, btn, "OnMouseUp", function()
			if W.Plain(btn:IsMouseOver()) == true then h:ShowHover() else h:HideFill() end -- (let go beside it: it is not under the mouse)
		end)
	end

	btn.wuberLiquid = h
	registry[h] = true
	return h
end

---------------------------------------------------------------------------
-- 2. Breathing & sweeping glow on the big Request / Go Open CTA button
---------------------------------------------------------------------------

local CTAProto = {}
CTAProto.__index = CTAProto

local function ctaStill(h)
	local a = h.activeOn and (h.baseAlpha * 0.72) or 0
	setA(h.halo, a)
	if h.rim then setA(h.rim, h.activeOn and (h.baseAlpha * 0.85) or 0) end
	if h.activeOn then
		h.halo:Show()
		if h.rim then h.rim:Show() end
	else
		h.halo:Hide()
		if h.rim then h.rim:Hide() end
	end
	h.sweep:Hide()
	h.sweepShown = false
end

stepDispatch.cta = function(h, elapsed, t)
	if not h.activeOn or not isVisible(h.host) then
		return false
	end
	local breathe = 0.5 + 0.5 * sin(t * h.breatheRate + h.phase)
	local a = h.baseAlpha * (0.48 + 0.52 * breathe)
	setA(h.halo, a)
	if h.rim then
		setA(h.rim, min(1, h.baseAlpha * (0.58 + 0.62 * breathe)))
	end

	local w = frameWidth(h.host, 180)
	local period = h.sweepPeriod
	local u = ((t + h.phase) % period) / period
	if u < h.sweepFrac then
		local k = u / h.sweepFrac
		local x = -h.sweepW + (w + h.sweepW * 2) * k
		h.sweep:SetPoint("LEFT", h.clip, "LEFT", x, 0)
		setA(h.sweep, h.sweepAlpha * sin(k * pi))
		if not h.sweepShown then
			h.sweep:Show()
			h.sweepShown = true
		end
	elseif h.sweepShown then
		h.sweep:Hide()
		h.sweepShown = false
	end
	return true
end

function CTAProto:SetColor(glowRole, sweepRole)
	self.glowRole = glowRole or self.glowRole or "gold"
	self.sweepRole = sweepRole or self.sweepRole or "goldLight"
	local gr, gg, gb = tokenRGB(self.glowRole, 0.98, 0.77, 0.24)
	local sr, sg, sb = tokenRGB(self.sweepRole, 1, 0.92, 0.65)
	setVC(self.halo, gr, gg, gb, 1)
	if self.rim then setVC(self.rim, sr, sg, sb, 1) end
	setVC(self.sweep, sr, sg, sb, 1)
end

function CTAProto:SetActive(on)
	self.activeOn = on ~= false
	if not self.activeOn then
		ctaStill(self)
		deactivate(self)
		return
	end
	if blocked() then
		ctaStill(self)
		deactivate(self)
		return
	end
	self.halo:Show()
	if self.rim then self.rim:Show() end
	if isVisible(self.host) then activate(self) end
end

function CTAProto:Start() self:SetActive(true) end
function CTAProto:Stop() self:SetActive(false) end

function CTAProto:Refresh()
	self:SetColor(self.glowRole, self.sweepRole)
	if not self.activeOn then
		ctaStill(self)
		deactivate(self)
	elseif blocked() then
		ctaStill(self)
		deactivate(self)
	elseif isVisible(self.host) then
		self.halo:Show()
		if self.rim then self.rim:Show() end
		activate(self)
	end
end

function CTAProto:onHostShow()
	if self.activeOn and not blocked() then
		self.halo:Show()
		if self.rim then self.rim:Show() end
		activate(self)
	else
		ctaStill(self)
	end
end

function M.AttachCTA(btn, opts)
	if not btn then return nil end
	if btn.wuberCTA then return btn.wuberCTA end
	opts = opts or {}

	local clip = CreateFrame("Frame", nil, btn)
	clip:SetAllPoints(btn)
	local baseLvl = type(btn.GetFrameLevel) == "function" and (btn:GetFrameLevel() or 1) or 1
	if type(clip.SetFrameLevel) == "function" then clip:SetFrameLevel(baseLvl) end
	safeSetClips(clip)

	local pad = opts.pad or 16
	local halo = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
	safeSetTexture(halo, TEX.glowHalo, "ADD")
	halo:SetPoint("TOPLEFT", btn, "TOPLEFT", -pad, pad * 0.7)
	halo:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", pad, -pad * 0.7)
	setA(halo, 0)

	local rim = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
	safeSetTexture(rim, TEX.ctaBorder, "ADD")
	rim:SetPoint("TOPLEFT", btn, "TOPLEFT", -6, 5)
	rim:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 6, -5)
	setA(rim, 0)

	local sweepW = opts.sweepWidth or 72
	local sweep = clip:CreateTexture(nil, "BACKGROUND", nil, 3)
	safeSetTexture(sweep, TEX.shimmer, "ADD")
	sweep:SetWidth(sweepW)
	sweep:SetHeight(3)
	sweep:SetPoint("BOTTOM", clip, "BOTTOM", 0, 0)
	sweep:Hide()

	local h = setmetatable({
		kind = "cta",
		host = btn,
		clip = clip,
		halo = halo,
		rim = rim,
		sweep = sweep,
		glowRole = opts.color or "gold",
		sweepRole = opts.sweepColor or "goldLight",
		baseAlpha = opts.alpha or 0.62,
		sweepAlpha = opts.sweepAlpha or 0.55,
		sweepW = sweepW,
		breatheRate = opts.breatheRate or 2.3,
		sweepPeriod = opts.period or 3.2,
		sweepFrac = opts.sweepFrac or 0.36,
		phase = opts.phase or 0,
		activeOn = opts.start ~= false,
		sweepShown = false,
		active = false,
		activeIdx = 0,
	}, CTAProto)
	h:SetColor(h.glowRole, h.sweepRole)
	hookHostVisibility(h, clip)

	btn.wuberCTA = h
	registry[h] = true
	if h.activeOn then h:Start() else ctaStill(h) end
	return h
end

---------------------------------------------------------------------------
-- 3. Spinning portal swirl behind the logo
---------------------------------------------------------------------------

local SwirlProto = {}
SwirlProto.__index = SwirlProto

local function swirlStill(h)
	safeSetRotation(h.outer, 0)
	safeSetRotation(h.inner, 0)
	setA(h.outer, h.outerAlpha)
	setA(h.inner, h.innerAlpha)
	setA(h.core, h.coreAlpha * 0.75)
end

stepDispatch.swirl = function(h, _, t)
	if not h.activeOn or not isVisible(h.holder) then
		return false
	end
	local aOuter = -((t % h.outerPeriod) / h.outerPeriod) * twoPi
	local aInner = ((t % h.innerPeriod) / h.innerPeriod) * twoPi
	safeSetRotation(h.outer, aOuter)
	safeSetRotation(h.inner, aInner)
	setA(h.core, h.coreAlpha * (0.62 + 0.38 * sin(t * 2.4)))
	return true
end

function SwirlProto:SetColor(accentRole, coreRole)
	self.accentRole = accentRole or self.accentRole or "accent"
	self.coreRole = coreRole or self.coreRole or "glow"
	local ar, ag, ab = tokenRGB(self.accentRole, 0.66, 0.45, 0.96)
	local cr, cg, cb = tokenRGB(self.coreRole, 0.85, 0.65, 1.0)
	setVC(self.outer, ar, ag, ab, 1)
	setVC(self.inner, min(1, ar + 0.14), min(1, ag + 0.14), min(1, ab + 0.14), 1)
	setVC(self.core, cr, cg, cb, 1)
end

function SwirlProto:SetSize(sz)
	sz = tonumber(sz) or 56
	self.holder:SetSize(sz, sz)
	self.outer:SetSize(sz * 1.45, sz * 1.45)
	self.inner:SetSize(sz * 1.08, sz * 1.08)
	self.core:SetSize(sz * 0.92, sz * 0.92)
end

function SwirlProto:Start()
	self.activeOn = true
	if blocked() then
		swirlStill(self)
		deactivate(self)
		return
	end
	if isVisible(self.holder) then activate(self) end
end

function SwirlProto:Stop()
	self.activeOn = false
	swirlStill(self)
	deactivate(self)
end

function SwirlProto:Refresh()
	self:SetColor(self.accentRole, self.coreRole)
	if not self.activeOn or blocked() then
		swirlStill(self)
		deactivate(self)
	elseif isVisible(self.holder) then
		activate(self)
	end
end

function SwirlProto:onHostShow()
	if self.activeOn and not blocked() then
		activate(self)
	else
		swirlStill(self)
	end
end

function M.AttachPortalSwirl(host, opts)
	if not host then return nil end
	if host.wuberSwirl then return host.wuberSwirl end
	opts = opts or {}

	local holder = CreateFrame("Frame", nil, host)
	holder:SetPoint("CENTER", host, "CENTER", opts.x or 0, opts.y or 0)
	local baseLvl = type(host.GetFrameLevel) == "function" and (host:GetFrameLevel() or 2) or 2
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(max(0, baseLvl - 1)) end

	local outer = holder:CreateTexture(nil, "BACKGROUND", nil, -3)
	safeSetTexture(outer, TEX.portalOuter, "ADD")
	outer:SetPoint("CENTER", holder, "CENTER", 0, 0)

	local inner = holder:CreateTexture(nil, "BACKGROUND", nil, -2)
	safeSetTexture(inner, TEX.portalInner, "ADD")
	inner:SetPoint("CENTER", holder, "CENTER", 0, 0)

	local core = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
	safeSetTexture(core, TEX.portalCore, "ADD")
	core:SetPoint("CENTER", holder, "CENTER", 0, 0)

	local h = setmetatable({
		kind = "swirl",
		host = host,
		holder = holder,
		outer = outer,
		inner = inner,
		core = core,
		accentRole = opts.color or "accent",
		coreRole = opts.coreColor or "glow",
		outerAlpha = opts.outerAlpha or 0.55,
		innerAlpha = opts.innerAlpha or 0.65,
		coreAlpha = opts.coreAlpha or 0.5,
		outerPeriod = opts.outerPeriod or 11.0,
		innerPeriod = opts.innerPeriod or 6.5,
		activeOn = opts.start ~= false,
		active = false,
		activeIdx = 0,
	}, SwirlProto)
	h:SetSize(opts.size or 56)
	h:SetColor(h.accentRole, h.coreRole)
	hookHostVisibility(h, holder)

	host.wuberSwirl = h
	registry[h] = true
	if h.activeOn then h:Start() else swirlStill(h) end
	return h
end

---------------------------------------------------------------------------
-- 4. Spring card slide-and-settle (translation + alpha ONLY, never Scale)
---------------------------------------------------------------------------

local SpringProto = {}
SpringProto.__index = SpringProto

local function springPlace(h, dx, dy)
	local f = h.host
	local p, rel, rp, x, y = h.ptP, h.ptRel, h.ptRP, h.ptX, h.ptY
	if not p then return end
	if rel then
		f:SetPoint(p, rel, rp, x + dx, y + dy)
	else
		f:SetPoint(p, x + dx, y + dy)
	end
end

local function springFinish(h)
	springPlace(h, 0, 0)
	setA(h.host, h.targetAlpha)
	h.host.wuberSpring = nil
	if h.onDone then pcall(h.onDone, h.host) end
end

stepDispatch.spring = function(h, elapsed)
	if not isVisible(h.host) then
		springFinish(h)
		return false
	end
	h.elapsed = h.elapsed + elapsed
	local t = h.elapsed
	if t >= h.duration then
		springFinish(h)
		return false
	end
	-- Damped harmonic spring curve (overshoot ~7% then settle cleanly to 1)
	local u = t / h.duration
	local decay = exp(-h.damping * u)
	local osc = cos(h.freq * u)
	local progress = 1 - decay * osc
	local remain = 1 - progress
	springPlace(h, h.fromX * remain, h.fromY * remain)
	setA(h.host, h.targetAlpha * min(1, u * 3.2))
	return true
end

function SpringProto:Stop()
	if self.active then
		deactivate(self)
	end
	springFinish(self)
end

function M.SpringIn(frame, opts)
	if not frame then return nil end
	opts = opts or {}
	if frame.wuberSpring then
		frame.wuberSpring:Stop()
	end
	local p, rel, rp, x, y = "CENTER", nil, "CENTER", 0, 0
	if type(frame.GetPoint) == "function" then
		local ok, a, b, c, d, e = pcall(frame.GetPoint, frame, 1)
		if ok and a then
			p, rel, rp, x, y = a, b, c, d or 0, e or 0
		end
	end
	local targetAlpha = opts.alpha or 1
	if blocked() then
		setA(frame, targetAlpha)
		if type(frame.Show) == "function" then frame:Show() end
		if opts.onDone then pcall(opts.onDone, frame) end
		return nil
	end
	local h = setmetatable({
		kind = "spring",
		host = frame,
		ptP = p,
		ptRel = rel,
		ptRP = rp,
		ptX = x,
		ptY = y,
		fromX = opts.fromX or 0,
		fromY = opts.fromY or -22,
		duration = opts.duration or 0.42,
		damping = opts.damping or 6.5,
		freq = opts.freq or 8.4,
		targetAlpha = targetAlpha,
		elapsed = 0,
		onDone = opts.onDone,
		active = false,
		activeIdx = 0,
	}, SpringProto)
	frame.wuberSpring = h
	springPlace(h, h.fromX, h.fromY)
	setA(frame, 0)
	if type(frame.Show) == "function" then frame:Show() end
	activate(h)
	return h
end

---------------------------------------------------------------------------
-- 5. Number count-ups (SetFormattedText when available -> zero string GC)
---------------------------------------------------------------------------

local CountProto = {}
CountProto.__index = CountProto

local function countWrite(h, val)
	local fs = h.fs
	if h.decimals == 0 then
		val = floor(val + 0.5)
	end
	if val == h.lastVal then return end
	h.lastVal = val
	if h.hasFmtText then
		local ok = pcall(fs.SetFormattedText, fs, h.fmt, val)
		if ok then return end
		h.hasFmtText = false
	end
	pcall(fs.SetText, fs, format(h.fmt, val))
end

local function countFinish(h)
	countWrite(h, h.toVal)
	h.fs.wuberCountUp = nil
	if h.onDone then pcall(h.onDone, h.fs, h.toVal) end
end

stepDispatch.count = function(h, elapsed)
	if not isVisible(h.fs) then
		countFinish(h)
		return false
	end
	h.elapsed = h.elapsed + elapsed
	if h.elapsed >= h.duration then
		countFinish(h)
		return false
	end
	local k = easeOutCubic(h.elapsed / h.duration)
	local v = h.fromVal + (h.toVal - h.fromVal) * k
	countWrite(h, v)
	return true
end

function CountProto:Stop()
	if self.active then deactivate(self) end
	countFinish(self)
end

function M.CountUp(fs, fromVal, toVal, opts)
	if not fs then return nil end
	opts = opts or {}
	fromVal = tonumber(fromVal) or 0
	toVal = tonumber(toVal) or 0
	if fs.wuberCountUp then
		fs.wuberCountUp:Stop()
	end
	local decimals = opts.decimals or 0
	local fmt = opts.fmt or (decimals > 0 and ("%." .. tostring(decimals) .. "f") or "%d")
	local hasFmtText = type(fs.SetFormattedText) == "function"
	if blocked() or fromVal == toVal then
		if hasFmtText then
			local ok = pcall(fs.SetFormattedText, fs, fmt, decimals == 0 and floor(toVal + 0.5) or toVal)
			if not ok then pcall(fs.SetText, fs, format(fmt, toVal)) end
		else
			pcall(fs.SetText, fs, format(fmt, toVal))
		end
		if opts.onDone then pcall(opts.onDone, fs, toVal) end
		return nil
	end
	local h = setmetatable({
		kind = "count",
		fs = fs,
		fromVal = fromVal,
		toVal = toVal,
		duration = opts.duration or 0.55,
		elapsed = 0,
		decimals = decimals,
		fmt = fmt,
		hasFmtText = hasFmtText,
		lastVal = nil,
		onDone = opts.onDone,
		active = false,
		activeIdx = 0,
	}, CountProto)
	fs.wuberCountUp = h
	countWrite(h, fromVal)
	activate(h)
	return h
end

local RollCounterProto = {}
RollCounterProto.__index = RollCounterProto

function RollCounterProto:GetValue()
	return self.toVal
end

function RollCounterProto:Snap(val)
	val = tonumber(val) or 0
	self.fromVal = val
	self.toVal = val
	self.elapsed = self.duration
	deactivate(self)
	countWrite(self, val)
end

function RollCounterProto:SetValue(val, duration)
	val = tonumber(val) or 0
	local cur = self.lastVal
	if cur == nil then cur = self.toVal or 0 end
	if duration then self.duration = duration end
	if blocked() or cur == val then
		self:Snap(val)
		return
	end
	self.fromVal = cur
	self.toVal = val
	self.elapsed = 0
	activate(self)
end

function RollCounterProto:Stop()
	self:Snap(self.toVal)
end

function RollCounterProto:Refresh()
	if blocked() then
		self:Snap(self.toVal)
	end
end

function M.RollCounter(fs, initialVal, opts)
	if not fs then return nil end
	opts = opts or {}
	local initV = tonumber(initialVal) or 0
	local decimals = opts.decimals or 0
	local fmt = opts.fmt or (decimals > 0 and ("%." .. tostring(decimals) .. "f") or "%d")
	local h = setmetatable({
		kind = "count",
		fs = fs,
		fromVal = initV,
		toVal = initV,
		duration = opts.duration or 0.55,
		elapsed = 0,
		decimals = decimals,
		fmt = fmt,
		hasFmtText = type(fs.SetFormattedText) == "function",
		lastVal = nil,
		onDone = opts.onDone,
		active = false,
		activeIdx = 0,
	}, RollCounterProto)
	countWrite(h, initV)
	registry[h] = true
	return h
end

---------------------------------------------------------------------------
-- 6. Coin and spark bursts on ride paid (fixed pre-allocated pool)
---------------------------------------------------------------------------

local MAX_BURST = 32
local burstHost = nil
local burstPool = {}
local burstUsed = 0

-- True when the frame carries a text of its own (a FontString region that is shown and has words).
local function carriesText(frame)
	if not frame or type(frame.GetRegions) ~= "function" then return false end
	local n = select("#", frame:GetRegions())
	for i = 1, n do
		local r = select(i, frame:GetRegions())
		if r and type(r.GetText) == "function" and type(r.IsShown) == "function" and r:IsShown() then
			local txt = r:GetText()
			if type(txt) == "string" and txt ~= "" then return true end
		end
	end
	return false
end

-- Readability hard rule: a burst never draws over a text.
--   * A stage with no text of its own: the host sits on the stage's level (over its panel, under its children,
--     which carry the texts on their own opaque panels) and clips to the stage, so no coin leaves it.
--   * A frame that carries a text itself: the host sits one level BELOW it, so its panel and text are drawn over
--     the coins and they show around the frame only.
local function placeBurstHost(host, parent)
	local target = parent or UIParent
	if host.lastParent ~= target then
		host.lastParent = target
		if type(host.SetParent) == "function" then host:SetParent(target) end
		host:ClearAllPoints()
		host:SetAllPoints(target)
	end
	local pLvl = type(target.GetFrameLevel) == "function" and (target:GetFrameLevel() or 1) or 1
	local own = carriesText(target)
	if type(host.SetFrameLevel) == "function" then
		pcall(host.SetFrameLevel, host, own and max(0, pLvl - 1) or max(0, pLvl))
	end
	if type(host.SetClipsChildren) == "function" then
		pcall(host.SetClipsChildren, host, not own)
	end
end

local function ensureBurstPool(parent)
	if not burstHost then
		burstHost = CreateFrame("Frame", nil, parent or UIParent)
		burstHost:Hide()
		for i = 1, MAX_BURST do
			local tex = burstHost:CreateTexture(nil, "BACKGROUND", nil, 2)
			safeSetTexture(tex, TEX.sheet, "ADD")
			tex:SetSize(14, 14)
			tex:Hide()
			burstPool[i] = {
				tex = tex,
				alive = false,
				x = 0, y = 0,
				vx = 0, vy = 0,
				life = 0, maxLife = 1,
				rot = 0, vrot = 0,
				size = 14,
				gravity = 220,
				r = 1, g = 0.85, b = 0.25,
				anchor = nil,
				ox = 0, oy = 0,
				useCoinSheet = false,
				spinFrames = 0,
				spinRate = 0,
				spinPhase = 0,
				lastCell = -1,
			}
		end
	end
	placeBurstHost(burstHost, parent)
	return burstHost
end

local burstRunner = {
	kind = "burst",
	active = false,
	activeIdx = 0,
}

stepDispatch.burst = function(_, elapsed)
	local remaining = 0
	for i = 1, MAX_BURST do
		local p = burstPool[i]
		if p and p.alive then
			p.life = p.life + elapsed
			if p.life >= p.maxLife then
				p.alive = false
				p.tex:Hide()
				burstUsed = max(0, burstUsed - 1)
			else
				remaining = remaining + 1
				p.vy = p.vy - p.gravity * elapsed
				p.x = p.x + p.vx * elapsed
				p.y = p.y + p.vy * elapsed
				p.rot = p.rot + p.vrot * elapsed
				local u = p.life / p.maxLife
				local a = u < 0.7 and 1 or (1 - (u - 0.7) / 0.3)
				local tx = p.tex
				tx:SetPoint("CENTER", p.anchor or burstHost, "CENTER", p.ox + p.x, p.oy + p.y)
				setA(tx, a)
				if p.spinFrames > 0 then
					local frameIdx = floor((p.life * p.spinRate + p.spinPhase) % p.spinFrames)
					if frameIdx ~= p.lastCell then
						p.lastCell = frameIdx
						local uv = SHEET_UV[frameIdx]
						if uv then tx:SetTexCoord(uv[1], uv[2], uv[3], uv[4]) end
					end
				end
				safeSetRotation(tx, p.rot)
			end
		end
	end
	if remaining == 0 then
		if burstHost then burstHost:Hide() end
		return false
	end
	return true
end

function M.Burst(parent, x, y, opts)
	if blocked() then return nil end
	opts = opts or {}
	local host = ensureBurstPool(parent)
	host:Show()

	local count = min(MAX_BURST, opts.count or 18)
	local coinR, coinG, coinB = tokenRGB(opts.color or "gold", 0.98, 0.77, 0.24)
	local sparkR, sparkG, sparkB = tokenRGB(opts.sparkColor or "goldLight", 1, 0.93, 0.65)
	local speedMin = opts.speedMin or 70
	local speedMax = opts.speedMax or 190
	local ox, oy = x or 0, y or 0
	local spawned = 0

	for i = 1, MAX_BURST do
		if spawned >= count then break end
		local p = burstPool[i]
		if not p.alive then
			p.alive = true
			burstUsed = burstUsed + 1
			local angle = (nextRand() * 1.4 - 0.7) * pi * 0.65 + pi * 0.5
			local spd = speedMin + nextRand() * (speedMax - speedMin)
			p.x, p.y = 0, 0
			p.ox, p.oy = ox, oy
			p.anchor = parent or host
			p.vx = cos(angle) * spd
			p.vy = sin(angle) * spd
			p.life = 0
			p.maxLife = min(MAX_MOMENT_SEC, 0.65 + nextRand() * 0.55)
			p.rot = nextRand() * twoPi
			p.vrot = (nextRand() * 2 - 1) * 5.2
			p.gravity = opts.gravity or 260
			local isCoin = (spawned % 2 == 0)
			local cell = isCoin and (spawned % 4 == 0 and CELL.coin or CELL.coinTilt) or (spawned % 3 == 0 and CELL.star or CELL.spark)
			local uv = SHEET_UV[cell]
			local tx = p.tex
			if p.useCoinSheet then
				safeSetTexture(tx, TEX.sheet, isCoin and "BLEND" or "ADD")
				p.useCoinSheet = false
			end
			p.spinFrames = 0
			p.lastCell = cell
			tx:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
			local sz = isCoin and (12 + nextRand() * 6) or (8 + nextRand() * 7)
			p.size = sz
			tx:SetSize(sz, sz)
			if isCoin then
				setVC(tx, coinR, coinG, coinB, 1)
				if type(tx.SetBlendMode) == "function" then pcall(tx.SetBlendMode, tx, "BLEND") end
			else
				setVC(tx, sparkR, sparkG, sparkB, 1)
				if type(tx.SetBlendMode) == "function" then pcall(tx.SetBlendMode, tx, "ADD") end
			end
			tx:SetPoint("CENTER", p.anchor, "CENTER", ox, oy)
			setA(tx, 1)
			tx:Show()
			spawned = spawned + 1
		end
	end

	if spawned > 0 then activate(burstRunner) end
	return spawned
end

---------------------------------------------------------------------------
-- 6b. 4x4 Flipbook FX core (shared by ambient skin FX & Big Moments)
---------------------------------------------------------------------------

local FlipbookProto = {}
FlipbookProto.__index = FlipbookProto

-- the twin texture over a flipbook's texture (frame f + 1 of the crossfade): same layer, box, blend and tint
local function flipTwin(h, layer, sub)
	local tex = h.tex
	local parent = h.holder or h.host
	local tw = parent:CreateTexture(nil, layer, nil, sub)
	tw:SetAllPoints(tex)
	tw:Hide()
	h.tex2 = tw
	return tw
end

local function flipHide(h)
	h.tex:Hide()
	if h.tex2 then h.tex2:Hide() end
end

-- shown at the frame it stands on (the next step sets the crossfade)
local function flipShow(h)
	setA(h.tex, h.alpha)
	h.tex:Show()
	if h.tex2 then
		setA(h.tex2, 0)
		h.tex2:Show()
	end
end

-- back to frame 0 (and frame 1 on the twin, unseen)
local function flipRewind(h)
	local uv0 = SHEET_UV[0]
	h.tex:SetTexCoord(uv0[1], uv0[2], uv0[3], uv0[4])
	if h.tex2 then
		local uv1 = SHEET_UV[1]
		h.tex2:SetTexCoord(uv1[1], uv1[2], uv1[3], uv1[4])
	end
	h.lastFrame = 0
end

stepDispatch.flipbook = function(h, elapsed)
	if not h.activeOn or not h.boundTex or not isVisible(h.holder or h.host) then
		flipHide(h)
		return false
	end
	if h.respectIntensity and isFlipbookBlocked() then
		flipHide(h)
		return false
	end
	h.elapsed = h.elapsed + elapsed
	local frames = h.frames
	local pos, base, frameIdx, nextIdx
	if h.loop then
		pos = h.elapsed * h.fps
		base = h.alpha
		frameIdx = floor(pos)
		pos = pos - frameIdx
		frameIdx = frameIdx % frames
		nextIdx = (frameIdx + 1) % frames
	else
		if h.elapsed >= h.duration then
			flipHide(h)
			if h.onDone then pcall(h.onDone, h.host) end
			return false
		end
		-- a moment plays its frames once: the first at the start, the last at the end, crossfaded between
		local u = h.elapsed / h.duration
		pos = u * (frames - 1)
		frameIdx = floor(pos)
		if frameIdx >= frames - 1 then frameIdx = frames - 1 pos = frameIdx end
		pos = pos - frameIdx
		nextIdx = frameIdx + 1
		if nextIdx >= frames then nextIdx = frames - 1 end
		base = h.alpha * (u > 0.78 and ((1 - u) / 0.22) or 1)
	end
	if frameIdx ~= h.lastFrame then
		h.lastFrame = frameIdx
		local uv = SHEET_UV[frameIdx] or SHEET_UV[0]
		h.tex:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
		if h.tex2 then
			local un = SHEET_UV[nextIdx] or uv
			h.tex2:SetTexCoord(un[1], un[2], un[3], un[4])
		end
	end
	if h.tex2 then
		local a1, a2 = crossfadeAlphas(base, pos, h.additive)
		setA(h.tex, a1)
		setA(h.tex2, a2)
	elseif not h.loop then
		setA(h.tex, base)
	end
	return true
end

function FlipbookProto:Stop()
	self.activeOn = false
	flipHide(self)
	deactivate(self)
end

local function playMomentFlipbook(frame, slotKey, texPath, opts)
	if not frame or blocked() then return nil end
	opts = opts or {}
	local h = frame[slotKey]
	if not h then
		local tex = frame:CreateTexture(nil, "BACKGROUND", nil, opts.sublevel or 0)
		tex:SetPoint("CENTER", frame, "CENTER", opts.x or 0, opts.y or 0)
		tex:Hide()
		h = setmetatable({
			kind = "flipbook",
			host = frame,
			holder = frame,
			tex = tex,
			boundTex = nil,
			loop = false,
			respectIntensity = false,
			frames = opts.frames or 16,
			fps = 16,
			duration = min(MAX_MOMENT_SEC, opts.duration or 0.72),
			alpha = opts.alpha or 0.92,
			elapsed = 0,
			lastFrame = -1,
			onDone = nil,
			activeOn = false,
			active = false,
			activeIdx = 0,
		}, FlipbookProto)
		flipTwin(h, "BACKGROUND", opts.sublevel or 0)
		frame[slotKey] = h
	end
	if h.boundTex ~= texPath then
		local blend = opts.blend or "ADD"
		safeSetTexture(h.tex, texPath, blend)
		safeSetTexture(h.tex2, texPath, blend)
		h.additive = (blend == "ADD")
		h.boundTex = texPath
	end
	local baseW = frameWidth(frame, 140)
	local baseH = frameHeight(frame, 140)
	local span = opts.size or max(64, min(baseW, baseH) * 1.15)
	h.tex:SetSize(span, span)
	if opts.color then
		local r, g, b = tokenRGB(opts.color, 1, 1, 1)
		setVC(h.tex, r, g, b, 1)
		setVC(h.tex2, r, g, b, 1)
	else
		setVC(h.tex, 1, 1, 1, 1)
		setVC(h.tex2, 1, 1, 1, 1)
	end
	local dur = tonumber(opts.duration) or 0.72
	if dur <= 0.05 then dur = 0.05 end
	if dur > MAX_MOMENT_SEC then dur = MAX_MOMENT_SEC end
	h.duration = dur
	h.frames = opts.frames or 16
	h.alpha = opts.alpha or 0.92
	h.elapsed = 0
	h.onDone = opts.onDone
	h.activeOn = true
	flipRewind(h)
	flipShow(h)
	activate(h)
	return h
end

local function keepCardSolid(frame)
	local bg = type(frame) == "table" and frame.bg
	if type(bg) == "table" and bg.glass then
		bg.glass = nil
		if bg.colour ~= nil and type(bg.SetColor) == "function" then bg:SetColor(bg.colour, bg.alpha) end
	end
end

function M.PaidBurst(frame, x, y, opts)
	if blocked() then return 0 end
	keepCardSolid(frame)
	opts = opts or {}
	local host = ensureBurstPool(frame)
	host:Show()

	local count = min(MAX_BURST, opts.count or 24)
	local speedMin = opts.speedMin or 95
	local speedMax = opts.speedMax or 230
	local ox, oy = x or 0, y or 0
	local spawned = 0

	for i = 1, MAX_BURST do
		if spawned >= count then break end
		local p = burstPool[i]
		if not p.alive then
			p.alive = true
			burstUsed = burstUsed + 1
			local angle = (nextRand() * 1.5 - 0.75) * pi * 0.68 + pi * 0.5
			local spd = speedMin + nextRand() * (speedMax - speedMin)
			p.x, p.y = 0, 0
			p.ox, p.oy = ox, oy
			p.anchor = frame or host
			p.vx = cos(angle) * spd
			p.vy = sin(angle) * spd
			p.life = 0
			p.maxLife = min(MAX_MOMENT_SEC, 0.72 + nextRand() * 0.58)
			p.rot = nextRand() * 0.6 - 0.3
			p.vrot = (nextRand() * 2 - 1) * 3.8
			p.gravity = opts.gravity or 280
			local isCoin = (spawned % 3 ~= 2)
			local tx = p.tex
			if not p.useCoinSheet then
				safeSetTexture(tx, TEX.coinBurst, isCoin and "BLEND" or "ADD")
				p.useCoinSheet = true
			end
			if isCoin then
				local startCell = spawned % 8
				local uv = SHEET_UV[startCell]
				p.spinFrames = 8
				p.spinRate = 11 + nextRand() * 6
				p.spinPhase = startCell
				p.lastCell = startCell
				tx:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
				local sz = 16 + nextRand() * 8
				p.size = sz
				tx:SetSize(sz, sz)
				setVC(tx, 1, 1, 1, 1)
				if type(tx.SetBlendMode) == "function" then pcall(tx.SetBlendMode, tx, "BLEND") end
			else
				local fxCell = 8 + (spawned % 8)
				local uv = SHEET_UV[fxCell]
				p.spinFrames = 0
				p.lastCell = fxCell
				tx:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
				local sz = 11 + nextRand() * 9
				p.size = sz
				tx:SetSize(sz, sz)
				setVC(tx, 1, 0.94, 0.62, 1)
				if type(tx.SetBlendMode) == "function" then pcall(tx.SetBlendMode, tx, "ADD") end
			end
			tx:SetPoint("CENTER", p.anchor, "CENTER", ox, oy)
			setA(tx, 1)
			tx:Show()
			spawned = spawned + 1
		end
	end

	if spawned > 0 then activate(burstRunner) end
	if frame then
		playMomentFlipbook(frame, "wuberPaidFlip", TEX.coinBurst, {
			x = ox,
			y = oy,
			duration = min(MAX_MOMENT_SEC, opts.duration or 0.85),
			alpha = opts.flipAlpha or 0.92,
			blend = "ADD",
			-- (readability) the lowest sub-level, under the host's own panel: the burst shows past the panel's edge only
			sublevel = -8,
		})
	end
	if frame and opts.flash ~= false then
		M.Flash(frame, {
			color = opts.flashColor or "goldLight",
			count = 1,
			duration = min(MAX_MOMENT_SEC, opts.flashDuration or 0.32),
			alpha = opts.flashAlpha or 0.92,
		})
	end
	return spawned
end

---------------------------------------------------------------------------
-- 7. Gold text shimmer sweep
---------------------------------------------------------------------------

local ShimmerProto = {}
ShimmerProto.__index = ShimmerProto

stepDispatch.shimmer = function(h, _, t)
	if not h.activeOn or not isVisible(h.clip) then
		h.tex:Hide()
		h.shown = false
		return false
	end
	local w = frameWidth(h.host, 120)
	local period = h.period
	local u = ((t + h.phase) % period) / period
	if u < h.sweepFrac then
		local k = u / h.sweepFrac
		local x = -h.sweepW + (w + h.sweepW * 2) * k
		h.tex:SetPoint("LEFT", h.clip, "LEFT", x, 0)
		setA(h.tex, h.alpha * sin(k * pi))
		if not h.shown then
			h.tex:Show()
			h.shown = true
		end
	elseif h.shown then
		h.tex:Hide()
		h.shown = false
	end
	return true
end

function ShimmerProto:SetColor(roleOrTbl)
	self.colorRole = roleOrTbl or "goldLight"
	local r, g, b = tokenRGB(self.colorRole, 1, 0.88, 0.45)
	setVC(self.tex, r, g, b, 1)
end

function ShimmerProto:Start()
	self.activeOn = true
	if blocked() then
		self.tex:Hide()
		self.shown = false
		deactivate(self)
		return
	end
	if isVisible(self.clip) then activate(self) end
end

function ShimmerProto:Stop()
	self.activeOn = false
	self.tex:Hide()
	self.shown = false
	deactivate(self)
end

function ShimmerProto:Refresh()
	self:SetColor(self.colorRole)
	if not self.activeOn or blocked() then
		self.tex:Hide()
		self.shown = false
		deactivate(self)
	elseif isVisible(self.clip) then
		activate(self)
	end
end

function ShimmerProto:onHostShow()
	if self.activeOn and not blocked() then
		activate(self)
	end
end

function M.AttachShimmer(host, opts)
	if not host then return nil end
	if host.wuberShimmer then return host.wuberShimmer end
	opts = opts or {}

	local clip = CreateFrame("Frame", nil, host)
	clip:SetAllPoints(host)
	local baseLvl = type(host.GetFrameLevel) == "function" and (host:GetFrameLevel() or 2) or 2
	if type(clip.SetFrameLevel) == "function" then clip:SetFrameLevel(baseLvl) end
	safeSetClips(clip)

	local sweepW = opts.width or 48
	local tex = clip:CreateTexture(nil, "BACKGROUND", nil, 2)
	safeSetTexture(tex, TEX.shimmer, "ADD")
	tex:SetWidth(sweepW)
	tex:SetHeight(3)
	tex:SetPoint("BOTTOM", clip, "BOTTOM", 0, 0)
	tex:Hide()

	local h = setmetatable({
		kind = "shimmer",
		host = host,
		clip = clip,
		tex = tex,
		colorRole = opts.color or "goldLight",
		alpha = opts.alpha or 0.6,
		sweepW = sweepW,
		period = opts.period or 3.6,
		sweepFrac = opts.sweepFrac or 0.34,
		phase = opts.phase or 0,
		activeOn = opts.start ~= false,
		shown = false,
		active = false,
		activeIdx = 0,
	}, ShimmerProto)
	h:SetColor(h.colorRole)
	hookHostVisibility(h, clip)

	host.wuberShimmer = h
	registry[h] = true
	if h.activeOn then h:Start() end
	return h
end

---------------------------------------------------------------------------
-- 8. Ready-flash / double-flash when a driver accepts or a summon is up
---------------------------------------------------------------------------

local FlashProto = {}
FlashProto.__index = FlashProto

stepDispatch.flash = function(h, elapsed)
	if not isVisible(h.host) then
		h.tex:Hide()
		return false
	end
	h.elapsed = h.elapsed + elapsed
	local total = h.duration * h.count + h.gap * (h.count - 1)
	if h.elapsed >= total then
		h.tex:Hide()
		if h.onDone then pcall(h.onDone, h.host) end
		return false
	end
	local cycle = h.duration + h.gap
	local pos = h.elapsed % cycle
	if pos <= h.duration then
		local k = sin((pos / h.duration) * pi)
		setA(h.tex, h.alpha * k)
		h.tex:Show()
	else
		h.tex:Hide()
	end
	return true
end

function FlashProto:Stop()
	self.tex:Hide()
	deactivate(self)
end

function M.Flash(frame, opts)
	if not frame or blocked() then return nil end
	opts = opts or {}
	local tex = frame.wuberFlashTex
	if not tex then
		-- lowest sub-level: the host's own opaque panel (any sub-level above -8) is drawn over it, so the
		-- flash shows around the panel and never behind a text that sits on it (readability hard rule)
		tex = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
		safeSetTexture(tex, TEX.glowHalo, "ADD")
		tex:SetPoint("TOPLEFT", frame, "TOPLEFT", -8, 8)
		tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 8, -8)
		tex:Hide()
		frame.wuberFlashTex = tex
	end
	local r, g, b = tokenRGB(opts.color or "glow", 0.66, 0.45, 0.96)
	setVC(tex, r, g, b, 1)

	local h = frame.wuberFlash
	if not h then
		h = setmetatable({
			kind = "flash",
			host = frame,
			tex = tex,
			active = false,
			activeIdx = 0,
		}, FlashProto)
		frame.wuberFlash = h
	end
	h.duration = opts.duration or 0.24
	h.gap = opts.gap or 0.1
	h.count = opts.count or 2
	local total = h.duration * h.count + h.gap * (h.count - 1)
	if total > MAX_MOMENT_SEC and total > 0 then
		local scale = MAX_MOMENT_SEC / total
		h.duration = h.duration * scale
		h.gap = h.gap * scale
	end
	h.alpha = opts.alpha or 0.85
	h.elapsed = 0
	h.onDone = opts.onDone
	setA(tex, 0)
	tex:Show()
	activate(h)
	return h
end

---------------------------------------------------------------------------
-- 8b. Big Moments: ReadyFlash (double-flash + expanding ring) & DriverAccept (spring-slam + shine)
---------------------------------------------------------------------------

local RingProto = {}
RingProto.__index = RingProto

stepDispatch.ring = function(h, elapsed)
	if not isVisible(h.host) then
		h.tex:Hide()
		return false
	end
	h.elapsed = h.elapsed + elapsed
	if h.elapsed >= h.duration then
		h.tex:Hide()
		if h.onDone then pcall(h.onDone, h.host) end
		return false
	end
	local u = h.elapsed / h.duration
	local k = easeOutCubic(u)
	local sz = h.startSize + (h.endSize - h.startSize) * k
	h.tex:SetSize(sz, sz)
	setA(h.tex, h.alpha * (1 - u) * (1 - u * 0.4))
	return true
end

function RingProto:Stop()
	self.tex:Hide()
	deactivate(self)
end

function M.ReadyFlash(frame, opts)
	if not frame or blocked() then return nil end
	keepCardSolid(frame)
	opts = opts or {}
	M.Flash(frame, {
		color = opts.color or "glow",
		count = opts.count or 2,
		duration = min(MAX_MOMENT_SEC, opts.flashDuration or 0.22),
		gap = opts.gap or 0.09,
		alpha = opts.flashAlpha or 0.9,
	})
	return playMomentFlipbook(frame, "wuberReadyFlip", TEX.readyFlash, {
		duration = min(MAX_MOMENT_SEC, opts.duration or 0.64),
		alpha = opts.alpha or 0.95,
		blend = "ADD",
		sublevel = -8,
		color = opts.ringColor or opts.color,
		onDone = opts.onDone,
	})
end

local ShineProto = {}
ShineProto.__index = ShineProto

stepDispatch.shine = function(h, elapsed)
	if not isVisible(h.clip) then
		h.tex:Hide()
		return false
	end
	h.elapsed = h.elapsed + elapsed
	if h.elapsed >= h.duration then
		h.tex:Hide()
		if h.onDone then pcall(h.onDone, h.host) end
		return false
	end
	local u = h.elapsed / h.duration
	local w = frameWidth(h.host, 180)
	local x = -h.sweepW + (w + h.sweepW * 2) * easeOutCubic(u)
	h.tex:SetPoint("LEFT", h.clip, "LEFT", x, 0)
	setA(h.tex, h.alpha * sin(u * pi))
	return true
end

function ShineProto:Stop()
	self.tex:Hide()
	deactivate(self)
end

function M.DriverAccept(frame, opts)
	if not frame then return nil end
	keepCardSolid(frame)
	opts = opts or {}
	local spring = M.SpringIn(frame, {
		fromX = opts.fromX or 0,
		fromY = opts.fromY or -28,
		duration = min(MAX_MOMENT_SEC, opts.duration or 0.38),
		damping = opts.damping or 5.6,
		freq = opts.freq or 10.2,
		alpha = opts.alpha or 1,
		onDone = opts.onDone,
	})
	if blocked() then return spring end

	playMomentFlipbook(frame, "wuberAcceptFlip", TEX.driverAccept, {
		duration = min(MAX_MOMENT_SEC, opts.flipDuration or 0.72),
		alpha = opts.flipAlpha or 0.92,
		blend = "ADD",
		sublevel = -8, -- (readability) under the host's own panel, as the ready flash
	})

	local clip = frame.wuberAcceptClip
	local tex = frame.wuberAcceptShineTex
	if not clip then
		clip = CreateFrame("Frame", nil, frame)
		clip:SetAllPoints(frame)
		local baseLvl = type(frame.GetFrameLevel) == "function" and (frame:GetFrameLevel() or 2) or 2
		if type(clip.SetFrameLevel) == "function" then clip:SetFrameLevel(baseLvl) end
		safeSetClips(clip)
		tex = clip:CreateTexture(nil, "BACKGROUND", nil, 2)
		safeSetTexture(tex, TEX.shimmer, "ADD")
		tex:SetHeight(3)
		tex:SetPoint("BOTTOM", clip, "BOTTOM", 0, 0)
		tex:Hide()
		frame.wuberAcceptClip = clip
		frame.wuberAcceptShineTex = tex
	end
	local sweepW = opts.sweepWidth or 84
	tex:SetWidth(sweepW)
	local r, g, b = tokenRGB(opts.shineColor or "goldLight", 1, 0.95, 0.72)
	setVC(tex, r, g, b, 1)

	local sh = frame.wuberAcceptShine
	if not sh then
		sh = setmetatable({
			kind = "shine",
			host = frame,
			clip = clip,
			tex = tex,
			active = false,
			activeIdx = 0,
		}, ShineProto)
		frame.wuberAcceptShine = sh
	end
	sh.sweepW = sweepW
	sh.duration = min(MAX_MOMENT_SEC, opts.shineDuration or 0.46)
	sh.alpha = opts.shineAlpha or 0.85
	sh.elapsed = 0
	sh.onDone = nil
	setA(tex, 0)
	tex:Show()
	activate(sh)

	if opts.flash ~= false then
		M.Flash(frame, {
			color = opts.flashColor or "accent",
			count = 1,
			duration = 0.24,
			alpha = opts.flashAlpha or 0.55,
		})
	end
	return sh
end

---------------------------------------------------------------------------
-- 9. Panel material renderer (all 8 living skins, zero-GC per-frame)
---------------------------------------------------------------------------

local MATERIAL_PRESETS = nil
local function ensureMaterialPresets()
	if MATERIAL_PRESETS then return MATERIAL_PRESETS end
	MATERIAL_PRESETS = {
		arcane_plasma   = { tex = TEX.matArcane,   mode = "swirl",        alpha = 0.72, speed = 1.0, blend = "BLEND" },
		arcane          = { tex = TEX.matArcane,   mode = "swirl",        alpha = 0.72, speed = 1.0, blend = "BLEND" },
		fel_fire        = { tex = TEX.matFel,      mode = "flame_lick",   alpha = 0.78, speed = 1.0, blend = "BLEND" },
		fel             = { tex = TEX.matFel,      mode = "flame_lick",   alpha = 0.78, speed = 1.0, blend = "BLEND" },
		liquid_gold     = { tex = TEX.matGold,     mode = "slosh",        alpha = 0.80, speed = 1.0, blend = "BLEND" },
		gold            = { tex = TEX.matGold,     mode = "slosh",        alpha = 0.80, speed = 1.0, blend = "BLEND" },
		molten          = { tex = TEX.matMolten,   mode = "lava_pulse",   alpha = 0.82, speed = 1.0, blend = "BLEND" },
		frost           = { tex = TEX.matFrost,    mode = "frost_creep",  alpha = 0.76, speed = 1.0, blend = "BLEND" },
		shadow          = { tex = TEX.matShadow,   mode = "smoke_drift",  alpha = 0.78, speed = 1.0, blend = "BLEND" },
		midnight_neon   = { tex = TEX.matNeon,     mode = "neon_flicker", alpha = 0.82, speed = 1.0, blend = "BLEND" },
		neon            = { tex = TEX.matNeon,     mode = "neon_flicker", alpha = 0.82, speed = 1.0, blend = "BLEND" },
		daylight_deluxe = { tex = TEX.matDaylight, mode = "sun_sweep",    alpha = 0.72, speed = 1.0, blend = "BLEND" },
		daylight        = { tex = TEX.matDaylight, mode = "sun_sweep",    alpha = 0.72, speed = 1.0, blend = "BLEND" },
		colorblind_safe = { tex = TEX.matColorblind, mode = "swirl",      alpha = 0.52, speed = 0.7, blend = "BLEND" },
		shapes          = { tex = TEX.matColorblind, mode = "swirl",      alpha = 0.52, speed = 0.7, blend = "BLEND" },
	}
	return MATERIAL_PRESETS
end
M.MATERIAL_MODES = {
	"swirl", "flame_lick", "slosh", "lava_pulse", "frost_creep", "smoke_drift", "neon_flicker", "sun_sweep",
}

local function activeSkinId()
	if T and type(T.ThemeId) == "function" then
		local ok, id = pcall(T.ThemeId)
		if ok and type(id) == "string" then return id end
	end
	local db = W.db
	if type(db) == "table" and type(db.theme) == "string" then return db.theme end
	return nil
end

local function isLivingSkinId(id)
	if type(id) ~= "string" or id == "" then return false end
	local skins = T and T.Skins
	if type(skins) == "table" and type(skins.Get) == "function" then
		local ok, def = pcall(skins.Get, id)
		if ok and type(def) == "table" then return true end
	end
	local low = id:lower():gsub("%-", "_"):gsub("_cb$", "")
	local presets = ensureMaterialPresets()
	return presets[id] ~= nil or presets[low] ~= nil
end

local function resolveMaterialPreset(skinId)
	local id = type(skinId) == "string" and skinId or activeSkinId()
	if not id or not isLivingSkinId(id) then
		return nil, "swirl", 0.72, 1.0, "BLEND"
	end
	local presets = ensureMaterialPresets()
	local preset = presets[id]
	if not preset then
		local low = id:lower():gsub("%-", "_"):gsub("_cb$", "")
		preset = presets[low] or presets.arcane_plasma
	end
	local texPath = preset.tex
	local mode = preset.mode
	local skins = T and T.Skins
	if type(skins) == "table" and type(skins.Get) == "function" then
		local ok, def = pcall(skins.Get, id)
		if ok and type(def) == "table" then
			if type(def.materialTex) == "string" and def.materialTex ~= "" then
				texPath = def.materialTex:find("\\") and def.materialTex or (SKIN_DIR .. def.materialTex)
			end
			if type(def.materialAnim) == "string" and def.materialAnim ~= "" then
				mode = def.materialAnim
			end
		end
	end
	return texPath, mode, preset.alpha, preset.speed, preset.blend
end

local LAYER_COUNT = 3

local function resolveMaterialLayers(skinId)
	local id = type(skinId) == "string" and skinId or activeSkinId()
	if not id or not isLivingSkinId(id) then return nil end
	local skins = T and T.Skins
	if type(skins) == "table" and type(skins.Get) == "function" then
		local ok, def = pcall(skins.Get, id)
		if ok and type(def) == "table" and type(def.materialLayers) == "table" and #def.materialLayers > 0 then
			return def.materialLayers
		end
	end
	return nil
end

local MaterialProto = {}
MaterialProto.__index = MaterialProto

local function materialAlphaScale(h)
	if not h.alphaOverride then return 1 end
	local ref = h.defAlpha or 0.72
	if ref <= 0 then return 1 end
	return h.baseAlpha / ref
end

local function isLightSkinId(skinId)
	local id = type(skinId) == "string" and skinId or activeSkinId()
	if type(id) ~= "string" then return false end
	local skins = T and T.Skins
	if type(skins) == "table" and type(skins.Get) == "function" then
		local ok, def = pcall(skins.Get, id)
		if ok and type(def) == "table" then return def.isLight == true end
	end
	return id == "daylight_deluxe" or id == "daylight"
end

local function materialFrameAlpha(h)
	return min(1, (h.isLight and 0.58 or 0.85) * materialAlphaScale(h))
end

local function materialStill(h)
	local layers = h.layers
	if not h.boundTex then
		h.tex:Hide()
		if layers then
			for i = 1, LAYER_COUNT do
				if layers[i] then layers[i]:Hide() end
			end
		end
		return
	end
	if h.hasLayers and layers and h.layerDefs then
		if h.activeOn then
			h.tex:SetTexCoord(0, 1, 0, 1)
			safeSetRotation(h.tex, 0)
			setA(h.tex, materialFrameAlpha(h))
			h.tex:Show()
		else
			h.tex:Hide()
		end
		local defs = h.layerDefs
		local aScale = materialAlphaScale(h)
		for i = 1, LAYER_COUNT do
			local lt, L = layers[i], defs[i]
			if lt then
				if L and h.activeOn then
					lt:SetTexCoord(0, L.scaleU or 1, 0, L.scaleV or 1)
					setA(lt, min(1, (L.alpha or 0.35) * aScale))
					lt:Show()
				else
					lt:Hide()
				end
			end
		end
		return
	end
	if layers then
		for i = 1, LAYER_COUNT do
			if layers[i] then layers[i]:Hide() end
		end
	end
	h.tex:SetTexCoord(0, 1, 0, 1)
	safeSetRotation(h.tex, 0)
	setA(h.tex, h.activeOn and (h.baseAlpha * 0.78) or 0)
	if h.activeOn then h.tex:Show() else h.tex:Hide() end
end

local function showMaterialLayers(h)
	if h.hasLayers and h.layers and h.layerDefs then
		h.tex:SetTexCoord(0, 1, 0, 1)
		safeSetRotation(h.tex, 0)
		setA(h.tex, materialFrameAlpha(h))
		h.tex:Show()
		for i = 1, LAYER_COUNT do
			local lt = h.layers[i]
			if lt then lt:SetShown(h.layerDefs[i] ~= nil) end
		end
	else
		if h.layers then
			for i = 1, LAYER_COUNT do
				if h.layers[i] then h.layers[i]:Hide() end
			end
		end
		h.tex:Show()
	end
end

stepDispatch.material = function(h, elapsed, t)
	if not h.activeOn or not isVisible(h.holder) then
		return false
	end
	if isLayersBlocked() then
		materialStill(h)
		return false
	end
	local mode = h.mode
	local spd = h.speed
	local baseA = h.baseAlpha
	h.age = h.age + elapsed

	if h.hasLayers and h.layers and h.layerDefs then
		local layers = h.layers
		local defs = h.layerDefs
		local lu, lv = h.layerU, h.layerV
		local aScale = materialAlphaScale(h)
		local slosh = (mode == "slosh")
		if slosh then
			if h.hasPos then
				local lx = h.host:GetLeft()
				local ty = h.host:GetTop()
				if type(lx) == "number" and type(ty) == "number" then
					if h.lastLeft ~= nil then
						local dx = lx - h.lastLeft
						local dy = ty - h.lastTop
						if abs(dx) > 0.01 or abs(dy) > 0.01 then
							h.sloshVx = h.sloshVx - dx * 0.012
							h.sloshVy = h.sloshVy - dy * 0.012
						end
					end
					h.lastLeft = lx
					h.lastTop = ty
				end
			end
			h.sloshVx = h.sloshVx + (-h.sloshX * 22 - h.sloshVx * 4.5) * elapsed
			h.sloshVy = h.sloshVy + (-h.sloshY * 22 - h.sloshVy * 4.5) * elapsed
			h.sloshX = max(-0.18, min(0.18, h.sloshX + h.sloshVx * elapsed))
			h.sloshY = max(-0.18, min(0.18, h.sloshY + h.sloshVy * elapsed))
		end
		for i = 1, LAYER_COUNT do
			local lt, L = layers[i], defs[i]
			if lt and L then
				local u = (lu[i] + elapsed * (L.dirU or 0) * spd) % 1
				local v = (lv[i] + elapsed * (L.dirV or 0) * spd) % 1
				lu[i], lv[i] = u, v
				if slosh then
					local k = 0.5 + 0.25 * i
					u = u + h.sloshX * k
					v = v + h.sloshY * k
				end
				lt:SetTexCoord(u, u + (L.scaleU or 1), v, v + (L.scaleV or 1))
				setA(lt, min(1, (L.alpha or 0.35) * aScale))
			end
		end
		return true
	end

	local tex = h.tex

	if mode == "slosh" then
		-- Liquid Gold slosh on window drag/move + gentle liquid undulation
		if h.hasPos then
			local lx = h.host:GetLeft()
			local ty = h.host:GetTop()
			if type(lx) == "number" and type(ty) == "number" then
				if h.lastLeft ~= nil then
					local dx = lx - h.lastLeft
					local dy = ty - h.lastTop
					if abs(dx) > 0.01 or abs(dy) > 0.01 then
						h.sloshVx = h.sloshVx - dx * 0.012
						h.sloshVy = h.sloshVy - dy * 0.012
					end
				end
				h.lastLeft = lx
				h.lastTop = ty
			end
		end
		-- Damped harmonic slosh spring
		h.sloshVx = h.sloshVx + (-h.sloshX * 22 - h.sloshVx * 4.5) * elapsed
		h.sloshVy = h.sloshVy + (-h.sloshY * 22 - h.sloshVy * 4.5) * elapsed
		h.sloshX = max(-0.18, min(0.18, h.sloshX + h.sloshVx * elapsed))
		h.sloshY = max(-0.18, min(0.18, h.sloshY + h.sloshVy * elapsed))
		local idleU = sin(t * 0.85 * spd) * 0.035
		local idleV = cos(t * 0.65 * spd) * 0.025
		local u = h.sloshX + idleU
		local v = h.sloshY + idleV
		tex:SetTexCoord(u, u + 1, v, v + 1)
		local energy = min(1, (abs(h.sloshX) + abs(h.sloshY)) * 6)
		setA(tex, min(1, baseA * (0.82 + 0.14 * sin(t * 1.4) + energy * 0.22)))
	elseif mode == "flame_lick" then
		-- Fel flame lick: rising vertical scroll + horizontal wave lick + ember flicker
		h.scrollV = h.scrollV + elapsed * 0.22 * spd
		if h.scrollV >= 1 then h.scrollV = h.scrollV - 1 end
		local u = sin(t * 2.8 * spd) * 0.045 + sin(t * 5.1 * spd) * 0.018
		local v = h.scrollV
		tex:SetTexCoord(u, u + 1, v, v + 1)
		local flick = 0.78 + 0.14 * sin(t * 6.5) + 0.08 * sin(t * 11.3)
		setA(tex, min(1, baseA * flick))
	elseif mode == "lava_pulse" then
		-- Molten lava crack pulse: deep magma glow throb + slow convection drift
		local pulse = 0.5 + 0.5 * sin(t * 1.65 * spd)
		local glow = 0.52 + 0.48 * pulse * pulse
		local u = sin(t * 0.35 * spd) * 0.02
		local v = cos(t * 0.28 * spd) * 0.02
		tex:SetTexCoord(u, u + 1, v, v + 1)
		setA(tex, min(1, baseA * glow))
	elseif mode == "frost_creep" then
		-- Frost corner creep: crystalline breathing inward/outward around center
		local creep = 0.5 + 0.5 * sin(t * 0.9 * spd)
		local pad = 0.045 * (1 - creep)
		tex:SetTexCoord(pad, 1 - pad, pad, 1 - pad)
		setA(tex, min(1, baseA * (0.70 + 0.30 * creep)))
	elseif mode == "smoke_drift" then
		-- Shadow smoke drift: slow dual-axis eerie drift + soft void breathing
		h.scrollU = h.scrollU + elapsed * 0.032 * spd
		h.scrollV = h.scrollV + elapsed * 0.024 * spd
		if h.scrollU >= 1 then h.scrollU = h.scrollU - 1 end
		if h.scrollV >= 1 then h.scrollV = h.scrollV - 1 end
		local u = h.scrollU + sin(t * 0.55) * 0.025
		local v = h.scrollV
		tex:SetTexCoord(u, u + 1, v, v + 1)
		setA(tex, min(1, baseA * (0.68 + 0.28 * (0.5 + 0.5 * sin(t * 0.85)))))
	elseif mode == "neon_flicker" then
		-- Midnight Neon tube flicker-on startup then steady buzz with micro-flicker
		local age = h.age
		local a
		if age < 0.72 then
			local step = floor(age * 24)
			local on = (step == 1 or step == 3 or step == 6 or step == 7 or step >= 10)
			a = on and baseA or (baseA * 0.14)
		else
			local cycle = (t * 0.7) % 4.5
			local dip = (cycle > 4.25 and cycle < 4.34) or (cycle > 4.39 and cycle < 4.44)
			a = dip and (baseA * 0.38) or (baseA * (0.90 + 0.10 * sin(t * 9.0)))
		end
		tex:SetTexCoord(0, 1, 0, 1)
		setA(tex, min(1, a))
	elseif mode == "sun_sweep" then
		-- Daylight Deluxe sunlit diagonal sweep + warm breathing
		h.scrollU = h.scrollU + elapsed * 0.045 * spd
		if h.scrollU >= 1 then h.scrollU = h.scrollU - 1 end
		local u = h.scrollU
		local v = sin(t * 0.5) * 0.02
		tex:SetTexCoord(u, u + 1, v, v + 1)
		setA(tex, min(1, baseA * (0.74 + 0.26 * (0.5 + 0.5 * sin(t * 1.1)))))
	else
		-- Arcane Plasma swirl: smooth UV drift + gentle cosmic pulse
		h.scrollU = h.scrollU + elapsed * 0.055 * spd
		h.scrollV = h.scrollV + elapsed * 0.038 * spd
		if h.scrollU >= 1 then h.scrollU = h.scrollU - 1 end
		if h.scrollV >= 1 then h.scrollV = h.scrollV - 1 end
		local u = h.scrollU + sin(t * 0.9 * spd) * 0.03
		local v = h.scrollV + cos(t * 0.75 * spd) * 0.03
		tex:SetTexCoord(u, u + 1, v, v + 1)
		setA(tex, min(1, baseA * (0.74 + 0.24 * (0.5 + 0.5 * sin(t * 1.5)))))
	end
	return true
end

function MaterialProto:Nudge(dx, dy)
	if blocked() then return end
	self.sloshVx = self.sloshVx - (tonumber(dx) or 0) * 0.015
	self.sloshVy = self.sloshVy - (tonumber(dy) or 0) * 0.015
end

function MaterialProto:SetMode(mode)
	if type(mode) == "string" and mode ~= "" then
		self.mode = mode
		self.age = 0
	end
end

local function bindMaterialLayers(h, layerDefs, texPath, opts, defBlend)
	if layerDefs and h.layers then
		h.layerDefs = layerDefs
		h.hasLayers = true
		-- (v3) The 2.9.0 framed mat_*.tga stays STILL on TOP (clamped, 0..1); ADD opens the dark middle, MOD keeps light bright.
		local frameBlend = (opts and opts.blend) or (h.isLight and "MOD" or "ADD")
		if h.boundTex ~= texPath or h.boundBlend ~= frameBlend or h.boundWrap ~= false then
			safeSetTexture(h.tex, texPath, frameBlend)
			h.boundTex = texPath
			h.boundBlend = frameBlend
			h.boundWrap = false
		end
		h.tex:SetTexCoord(0, 1, 0, 1)
		safeSetRotation(h.tex, 0)
		setVC(h.tex, 1, 1, 1, 1)
		setA(h.tex, materialFrameAlpha(h))
		for i = 1, LAYER_COUNT do
			local lt, L = h.layers[i], layerDefs[i]
			if lt and L and type(L.tex) == "string" and L.tex ~= "" then
				local lpath = L.tex:find("\\") and L.tex or (SKIN_DIR .. L.tex)
				local lblend = L.blend or defBlend or "ADD"
				if h.layerBound[i] ~= lpath or h.layerBlend[i] ~= lblend then
					safeSetTexture(lt, lpath, lblend, "REPEAT", "REPEAT")
					h.layerBound[i] = lpath
					h.layerBlend[i] = lblend
				end
				setVC(lt, 1, 1, 1, 1)
				lt:SetTexCoord(0, L.scaleU or 1, 0, L.scaleV or 1)
			elseif lt then
				lt:Hide()
			end
		end
		return
	end
	h.layerDefs = nil
	h.hasLayers = false
	if h.layers then
		for i = 1, LAYER_COUNT do
			if h.layers[i] then h.layers[i]:Hide() end
		end
	end
	local fbBlend = (opts and opts.blend) or defBlend
	if h.boundTex ~= texPath or h.boundBlend ~= fbBlend or h.boundWrap ~= true then
		safeSetTexture(h.tex, texPath, fbBlend, "REPEAT", "REPEAT")
		h.boundTex = texPath
		h.boundBlend = fbBlend
		h.boundWrap = true
	end
end

function MaterialProto:SetSkin(skinId, opts)
	opts = opts or {}
	self.skinLocked = (skinId ~= nil)
	local texPath, mode, defAlpha, defSpd, defBlend = resolveMaterialPreset(skinId)
	local layerDefs = resolveMaterialLayers(skinId)
	self.skinId = skinId or activeSkinId()
	self.isLight = isLightSkinId(skinId)
	self.mode = opts.mode or mode
	self.defAlpha = defAlpha
	self.baseAlpha = opts.alpha or self.alphaOverride or defAlpha
	self.speed = opts.speed or self.speedOverride or defSpd
	self.age = 0
	if not texPath then
		self.boundTex = nil
		self.boundBlend = nil
		self.boundWrap = nil
		self.layerDefs = nil
		self.hasLayers = false
		self.tex:Hide()
		if self.layers then
			for i = 1, LAYER_COUNT do
				if self.layers[i] then self.layers[i]:Hide() end
			end
		end
		deactivate(self)
		return
	end
	bindMaterialLayers(self, layerDefs, texPath, opts, defBlend)
	if isLayersBlocked() or not self.activeOn then
		materialStill(self)
		deactivate(self)
	elseif isVisible(self.holder) then
		showMaterialLayers(self)
		activate(self)
	end
end

function MaterialProto:Start()
	self.activeOn = true
	self.age = 0
	if not self.boundTex then
		materialStill(self)
		deactivate(self)
		return
	end
	if isLayersBlocked() then
		materialStill(self)
		deactivate(self)
		return
	end
	showMaterialLayers(self)
	if isVisible(self.holder) then activate(self) end
end

function MaterialProto:Stop()
	self.activeOn = false
	materialStill(self)
	deactivate(self)
end

function MaterialProto:Refresh()
	if not self.skinLocked then
		self:SetSkin(nil)
		self.skinLocked = false
	elseif not self.boundTex or not self.activeOn or isLayersBlocked() then
		materialStill(self)
		deactivate(self)
	elseif isVisible(self.holder) then
		showMaterialLayers(self)
		activate(self)
	end
end

function MaterialProto:onHostShow()
	self.age = 0
	if self.boundTex and self.activeOn and not isLayersBlocked() then
		showMaterialLayers(self)
		activate(self)
	else
		materialStill(self)
	end
end

function M.AttachMaterial(frame, opts)
	if not frame then return nil end
	if frame.wuberMaterial then
		if opts and opts.skin then frame.wuberMaterial:SetSkin(opts.skin, opts) end
		return frame.wuberMaterial
	end
	opts = opts or {}

	local holder = CreateFrame("Frame", nil, frame)
	holder:SetAllPoints(frame)
	local baseLvl = type(frame.GetFrameLevel) == "function" and (frame:GetFrameLevel() or 1) or 1
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(baseLvl + 1) end
	safeSetClips(holder)

	local layers = {}
	for i = 1, LAYER_COUNT do
		local lt = holder:CreateTexture(nil, "BACKGROUND", nil, -8 + i) -- -7, -6, -5 strictly behind still frame
		lt:SetAllPoints(holder)
		lt:Hide()
		layers[i] = lt
	end

	local tex = holder:CreateTexture(nil, "BACKGROUND", nil, -4)
	tex:SetAllPoints(holder)
	tex:Hide()

	local texPath, mode, defAlpha, defSpd, defBlend = resolveMaterialPreset(opts.skin)
	local layerDefs = resolveMaterialLayers(opts.skin)

	local hasPos = type(frame.GetLeft) == "function" and type(frame.GetTop) == "function"
	local initLeft = hasPos and frame:GetLeft() or nil
	local initTop = hasPos and frame:GetTop() or nil

	local h = setmetatable({
		kind = "material",
		host = frame,
		holder = holder,
		tex = tex,
		layers = layers,
		layerDefs = nil,
		hasLayers = false,
		layerU = { 0, 0, 0 },
		layerV = { 0, 0, 0 },
		layerBound = { nil, nil, nil },
		layerBlend = { nil, nil, nil },
		boundTex = nil,
		boundBlend = nil,
		boundWrap = nil,
		isLight = isLightSkinId(opts.skin),
		skinId = opts.skin or activeSkinId(),
		skinLocked = (opts.skin ~= nil),
		mode = opts.mode or mode,
		defAlpha = defAlpha,
		baseAlpha = opts.alpha or defAlpha,
		alphaOverride = opts.alpha,
		speed = opts.speed or defSpd,
		speedOverride = opts.speed,
		hasPos = hasPos,
		lastLeft = type(initLeft) == "number" and initLeft or nil,
		lastTop = type(initTop) == "number" and initTop or nil,
		sloshX = 0,
		sloshY = 0,
		sloshVx = 0,
		sloshVy = 0,
		scrollU = 0,
		scrollV = 0,
		age = 0,
		activeOn = opts.start ~= false,
		active = false,
		activeIdx = 0,
	}, MaterialProto)
	if texPath then
		bindMaterialLayers(h, layerDefs, texPath, opts, defBlend)
	end
	hookHostVisibility(h, holder)
	if type(frame.HookScript) == "function" then
		pcall(frame.HookScript, frame, "OnDragStart", function()
			h:Nudge(-14, 6)
		end)
		pcall(frame.HookScript, frame, "OnDragStop", function()
			h:Nudge(18, -8)
		end)
	end

	frame.wuberMaterial = h
	registry[h] = true
	if h.activeOn and h.boundTex then h:Start() else materialStill(h) end
	return h
end

---------------------------------------------------------------------------
-- 10. Animated borders (running light comet, flicker, breathing glow)
---------------------------------------------------------------------------

local BorderProto = {}
BorderProto.__index = BorderProto

local function normalizeBorderMode(mode)
	if mode == "runner" or mode == "running_light" or mode == "comet" or mode == "swirl" then
		return "running_light"
	elseif mode == "shine" or mode == "sun_sweep" then
		return "shine"
	elseif mode == "flicker" or mode == "neon_flicker" or mode == "flame_lick" then
		return "flicker"
	end
	return "breathe"
end

local function borderStill(h)
	setA(h.glow, h.activeOn and (h.baseAlpha * 0.72) or 0)
	if h.activeOn then h.glow:Show() else h.glow:Hide() end
	h.comet:Hide()
	h.cometShown = false
end

stepDispatch.border = function(h, elapsed, t)
	if not h.activeOn or not isVisible(h.holder) then
		return false
	end
	local mode = h.mode
	local baseA = h.baseAlpha
	if mode == "running_light" then
		local breathe = 0.5 + 0.5 * sin(t * 2.0 + h.phase)
		setA(h.glow, min(1, baseA * (0.48 + 0.48 * breathe)))
		local w = frameWidth(h.host, 200)
		local ht = frameHeight(h.host, 260)
		local perim = (w + ht) * 2
		if perim < 4 then perim = 400 end
		local dist = (((t + h.phase) * h.cometSpeed) % 1) * perim
		local cx, cy, rot
		if dist < w then
			-- Top edge: left -> right
			cx = dist
			cy = ht
			rot = 0
		elseif dist < w + ht then
			-- Right edge: top -> bottom
			cx = w
			cy = ht - (dist - w)
			rot = -1.5708
		elseif dist < w * 2 + ht then
			-- Bottom edge: right -> left
			cx = w - (dist - w - ht)
			cy = 0
			rot = 3.14159
		else
			-- Left edge: bottom -> top
			cx = 0
			cy = dist - w * 2 - ht
			rot = 1.5708
		end
		h.comet:SetPoint("CENTER", h.holder, "BOTTOMLEFT", cx, cy)
		safeSetRotation(h.comet, rot)
		setA(h.comet, min(1, baseA * 1.25))
		if not h.cometShown then
			h.comet:Show()
			h.cometShown = true
		end
	elseif mode == "shine" then
		local breathe = 0.5 + 0.5 * sin(t * 1.6 + h.phase)
		setA(h.glow, min(1, baseA * (0.50 + 0.42 * breathe)))
		local w = frameWidth(h.host, 200)
		local ht = frameHeight(h.host, 260)
		local sweep = ((t + h.phase) * 0.45) % 1.0
		local cx = sweep * w
		local cy = ht - sweep * ht
		h.comet:SetPoint("CENTER", h.holder, "BOTTOMLEFT", cx, cy)
		safeSetRotation(h.comet, -0.7854)
		setA(h.comet, min(1, baseA * sin(sweep * 3.14159) * 1.1))
		if not h.cometShown then
			h.comet:Show()
			h.cometShown = true
		end
	elseif mode == "flicker" then
		if h.cometShown then
			h.comet:Hide()
			h.cometShown = false
		end
		local cycle = (t + h.phase) % 3.6
		local dip = (cycle > 3.35 and cycle < 3.44) or (cycle > 3.49 and cycle < 3.55)
		local a = dip and (baseA * 0.25) or (baseA * (0.76 + 0.24 * (0.5 + 0.5 * sin(t * 12.0))))
		setA(h.glow, min(1, a))
	else
		-- Breathing border glow
		if h.cometShown then
			h.comet:Hide()
			h.cometShown = false
		end
		local breathe = 0.5 + 0.5 * sin(t * h.breatheRate + h.phase)
		setA(h.glow, min(1, baseA * (0.44 + 0.56 * breathe)))
	end
	return true
end

function BorderProto:SetMode(mode)
	self.mode = normalizeBorderMode(mode)
	if blocked() or not self.activeOn then
		borderStill(self)
		deactivate(self)
	elseif isVisible(self.holder) then
		self.glow:Show()
		activate(self)
	end
end

function BorderProto:SetColor(roleOrTbl)
	self.colorRole = roleOrTbl or self.colorRole or "glow"
	local r, g, b = tokenRGB(self.colorRole, 0.72, 0.55, 1.0)
	setVC(self.glow, r, g, b, 1)
	setVC(self.comet, min(1, r + 0.25), min(1, g + 0.25), min(1, b + 0.25), 1)
end

function BorderProto:Start()
	self.activeOn = true
	if blocked() then
		borderStill(self)
		deactivate(self)
		return
	end
	self.glow:Show()
	if isVisible(self.holder) then activate(self) end
end

function BorderProto:Stop()
	self.activeOn = false
	borderStill(self)
	deactivate(self)
end

function BorderProto:Refresh()
	self:SetColor(self.colorRole)
	if not self.activeOn or blocked() then
		borderStill(self)
		deactivate(self)
	elseif isVisible(self.holder) then
		self.glow:Show()
		activate(self)
	end
end

function BorderProto:onHostShow()
	if self.activeOn and not blocked() then
		self.glow:Show()
		activate(self)
	else
		borderStill(self)
	end
end

function M.AttachBorder(frame, opts)
	if not frame then return nil end
	if frame.wuberBorder then
		if opts and opts.mode then frame.wuberBorder:SetMode(opts.mode) end
		if opts and opts.color then frame.wuberBorder:SetColor(opts.color) end
		return frame.wuberBorder
	end
	opts = opts or {}

	local holder = CreateFrame("Frame", nil, frame)
	holder:SetAllPoints(frame)
	-- one level BELOW the host: its panel and the texts on it are drawn over the glow and the runner, which
	-- then show around the panel's edge and never behind or over a text (readability hard rule)
	local baseLvl = type(frame.GetFrameLevel) == "function" and (frame:GetFrameLevel() or 2) or 2
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(max(0, baseLvl - 1)) end

	local pad = opts.pad or 6
	local glow = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
	safeSetTexture(glow, TEX.borderGlow, "ADD")
	glow:SetPoint("TOPLEFT", holder, "TOPLEFT", -pad, pad)
	glow:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", pad, -pad)
	setA(glow, 0)

	local cometSz = opts.cometSize or 48
	local comet = holder:CreateTexture(nil, "BORDER", nil, 0)
	safeSetTexture(comet, TEX.borderRunner, "ADD")
	comet:SetWidth(cometSz)
	comet:SetHeight(14)
	comet:Hide()

	local h = setmetatable({
		kind = "border",
		host = frame,
		holder = holder,
		glow = glow,
		comet = comet,
		mode = normalizeBorderMode(opts.mode or "running_light"),
		colorRole = opts.color or "glow",
		baseAlpha = opts.alpha or 0.72,
		breatheRate = opts.breatheRate or 2.0,
		cometSpeed = opts.cometSpeed or 0.24,
		phase = opts.phase or 0,
		cometShown = false,
		activeOn = opts.start ~= false,
		active = false,
		activeIdx = 0,
	}, BorderProto)
	h:SetColor(h.colorRole)
	hookHostVisibility(h, holder)

	frame.wuberBorder = h
	registry[h] = true
	if h.activeOn then h:Start() else borderStill(h) end
	return h
end

---------------------------------------------------------------------------
-- 11. Sliding tab underline helper
---------------------------------------------------------------------------

local TabUnderlineProto = {}
TabUnderlineProto.__index = TabUnderlineProto

local function tabApply(h)
	local w = max(4, h.curW)
	h.bar:SetWidth(w)
	h.bar:SetPoint("BOTTOMLEFT", h.host, "BOTTOMLEFT", h.curX, h.yOffset)
	h.bar:Show()
	if h.glow then
		h.glow:SetWidth(w + 16)
		h.glow:SetPoint("CENTER", h.bar, "CENTER", 0, 0)
		h.glow:Show()
	end
end

stepDispatch.tabUnderline = function(h, elapsed)
	if not isVisible(h.host) then
		h.curX = h.targetX
		h.curW = h.targetW
		tabApply(h)
		return false
	end
	local dx = h.targetX - h.curX
	local dw = h.targetW - h.curW
	if abs(dx) < 0.35 and abs(dw) < 0.35 then
		h.curX = h.targetX
		h.curW = h.targetW
		tabApply(h)
		return false
	end
	local k = min(1, elapsed * h.speed)
	h.curX = h.curX + dx * k
	h.curW = h.curW + dw * k
	tabApply(h)
	return true
end

function TabUnderlineProto:SetColor(roleOrTbl)
	self.colorRole = roleOrTbl or self.colorRole or "accent"
	local r, g, b = tokenRGB(self.colorRole, 0.66, 0.45, 0.96)
	setVC(self.bar, r, g, b, 1)
	if self.glow then setVC(self.glow, min(1, r + 0.2), min(1, g + 0.2), min(1, b + 0.2), 0.7) end
end

function TabUnderlineProto:SelectRect(x, w, instant)
	x = tonumber(x) or 0
	w = max(8, tonumber(w) or 48)
	self.targetX = x
	self.targetW = w
	if instant or not self.initialized or blocked() or not isVisible(self.host) then
		self.initialized = true
		self.curX = x
		self.curW = w
		tabApply(self)
		deactivate(self)
		return
	end
	activate(self)
end

function TabUnderlineProto:Select(tabBtn, instant)
	if not tabBtn then return end
	local hostL = type(self.host.GetLeft) == "function" and self.host:GetLeft() or nil
	local tabL = type(tabBtn.GetLeft) == "function" and tabBtn:GetLeft() or nil
	local tabW = frameWidth(tabBtn, 64)
	local relX = 0
	if type(hostL) == "number" and type(tabL) == "number" then
		relX = tabL - hostL
	elseif type(tabBtn.GetPoint) == "function" then
		local ok, _, _, _, px = pcall(tabBtn.GetPoint, tabBtn, 1)
		if ok and type(px) == "number" then relX = px end
	end
	self:SelectRect(relX + self.inset, max(8, tabW - self.inset * 2), instant)
end

function TabUnderlineProto:SelectIndex(idx, total, instant)
	idx = max(1, tonumber(idx) or 1)
	total = max(1, tonumber(total) or 1)
	local hostW = frameWidth(self.host, 240)
	local slotW = hostW / total
	self:SelectRect((idx - 1) * slotW + self.inset, max(8, slotW - self.inset * 2), instant)
end

function TabUnderlineProto:Stop()
	self.curX = self.targetX
	self.curW = self.targetW
	if self.initialized then tabApply(self) end
	deactivate(self)
end

function TabUnderlineProto:Refresh()
	self:SetColor(self.colorRole)
	if blocked() then
		self:Stop()
	end
end

function M.AttachTabUnderline(host, opts)
	if not host then return nil end
	if host.wuberTabUnderline then return host.wuberTabUnderline end
	opts = opts or {}

	local holder = CreateFrame("Frame", nil, host)
	holder:SetAllPoints(host)
	local baseLvl = type(host.GetFrameLevel) == "function" and (host:GetFrameLevel() or 2) or 2
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(baseLvl + 2) end

	local bar = holder:CreateTexture(nil, "OVERLAY", nil, 4)
	safeSetTexture(bar, TEX.liquidBody, "BLEND")
	bar:SetHeight(opts.height or 3)
	bar:Hide()

	local glow = holder:CreateTexture(nil, "OVERLAY", nil, 3)
	safeSetTexture(glow, TEX.glowHalo, "ADD")
	glow:SetHeight((opts.height or 3) + 10)
	glow:Hide()

	local h = setmetatable({
		kind = "tabUnderline",
		host = host,
		holder = holder,
		bar = bar,
		glow = glow,
		colorRole = opts.color or "accent",
		height = opts.height or 3,
		yOffset = opts.yOffset or 0,
		inset = opts.inset or 6,
		speed = opts.speed or 14,
		curX = 0,
		curW = 48,
		targetX = 0,
		targetW = 48,
		initialized = false,
		active = false,
		activeIdx = 0,
	}, TabUnderlineProto)
	h:SetColor(h.colorRole)
	hookHostVisibility(h, holder)

	host.wuberTabUnderline = h
	registry[h] = true
	return h
end

---------------------------------------------------------------------------
-- 12. 9-slice painted frame border (outer edge only, never over text)
--   Not for the Wuber window: its square ornate corners would hide the phone's rounded outline. The real phone
--   uses AttachPhoneArt (12b): only the frame's straight edge pieces, inside the bezel.
---------------------------------------------------------------------------

local FrameProto = {}
FrameProto.__index = FrameProto

local FRAME_UV = {
	tl     = { 0,    0.25, 0,    0.25 },
	tr     = { 0.75, 1,    0,    0.25 },
	bl     = { 0,    0.25, 0.75, 1    },
	br     = { 0.75, 1,    0.75, 1    },
	top    = { 0.25, 0.75, 0,    0.25 },
	bottom = { 0.25, 0.75, 0.75, 1    },
	left   = { 0,    0.25, 0.25, 0.75 },
	right  = { 0.75, 1,    0.25, 0.75 },
}

local function resolveFrameTex(skinId)
	local id = type(skinId) == "string" and skinId or activeSkinId()
	if not id or not isLivingSkinId(id) then return nil end
	local skins = T and T.Skins
	if type(skins) == "table" and type(skins.Get) == "function" then
		local ok, def = pcall(skins.Get, id)
		if ok and type(def) == "table" and type(def.frameTex) == "string" and def.frameTex ~= "" then
			return def.frameTex:find("\\") and def.frameTex or (SKIN_DIR .. def.frameTex)
		end
	end
	local low = id:lower():gsub("%-", "_"):gsub("_cb$", "")
	return SKIN_DIR .. "frame_" .. low
end

function FrameProto:SetAlpha(a)
	self.alpha = clamp01(tonumber(a) or 1)
	for _, tex in pairs(self.pieces) do
		setA(tex, self.alpha)
	end
end

function FrameProto:Hide()
	self.visibleOn = false
	for _, tex in pairs(self.pieces) do
		tex:Hide()
	end
end

function FrameProto:Show()
	self.visibleOn = true
	if not self.boundTex then return end
	for _, tex in pairs(self.pieces) do
		tex:Show()
	end
end

function FrameProto:Stop()
	self:Hide()
end

function FrameProto:SetSkin(skinId)
	self.skinLocked = (skinId ~= nil)
	self.skinId = skinId or activeSkinId()
	local texPath = resolveFrameTex(skinId)
	if not texPath then
		self.boundTex = nil
		for _, tex in pairs(self.pieces) do
			tex:Hide()
		end
		return
	end
	if self.boundTex ~= texPath then
		for key, tex in pairs(self.pieces) do
			safeSetTexture(tex, texPath, "BLEND")
			local uv = FRAME_UV[key]
			tex:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
			setA(tex, self.alpha)
		end
		self.boundTex = texPath
	end
	if self.visibleOn then
		for _, tex in pairs(self.pieces) do
			tex:Show()
		end
	end
end

function FrameProto:Refresh()
	if not self.skinLocked then
		self:SetSkin(nil)
		self.skinLocked = false
	elseif self.visibleOn and self.boundTex then
		for _, tex in pairs(self.pieces) do
			tex:Show()
		end
	end
end

function M.AttachFrame(frame, opts)
	if not frame then return nil end
	if frame.wuberFrame then
		if opts and opts.skin then frame.wuberFrame:SetSkin(opts.skin) end
		return frame.wuberFrame
	end
	opts = opts or {}

	local holder = CreateFrame("Frame", nil, frame)
	holder:SetAllPoints(frame)
	if type(holder.EnableMouse) == "function" then pcall(holder.EnableMouse, holder, false) end
	local baseLvl = type(frame.GetFrameLevel) == "function" and (frame:GetFrameLevel() or 1) or 1
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(baseLvl) end

	local corner = opts.corner or 24
	local outset = opts.outset or 6
	local layer = "BORDER"
	local sub = opts.sublevel or -1

	-- 8 outer perimeter pieces only (NO center slice so text/cards are never covered)
	local tl = holder:CreateTexture(nil, layer, nil, sub)
	local tr = holder:CreateTexture(nil, layer, nil, sub)
	local bl = holder:CreateTexture(nil, layer, nil, sub)
	local br = holder:CreateTexture(nil, layer, nil, sub)
	local top = holder:CreateTexture(nil, layer, nil, sub)
	local bottom = holder:CreateTexture(nil, layer, nil, sub)
	local left = holder:CreateTexture(nil, layer, nil, sub)
	local right = holder:CreateTexture(nil, layer, nil, sub)

	tl:SetSize(corner, corner)
	tr:SetSize(corner, corner)
	bl:SetSize(corner, corner)
	br:SetSize(corner, corner)
	tl:SetPoint("TOPLEFT", holder, "TOPLEFT", -outset, outset)
	tr:SetPoint("TOPRIGHT", holder, "TOPRIGHT", outset, outset)
	bl:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", -outset, -outset)
	br:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", outset, -outset)

	top:SetPoint("TOPLEFT", tl, "TOPRIGHT", 0, 0)
	top:SetPoint("TOPRIGHT", tr, "TOPLEFT", 0, 0)
	top:SetHeight(corner)

	bottom:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT", 0, 0)
	bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT", 0, 0)
	bottom:SetHeight(corner)

	left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT", 0, 0)
	left:SetPoint("BOTTOMLEFT", bl, "TOPLEFT", 0, 0)
	left:SetWidth(corner)

	right:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT", 0, 0)
	right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT", 0, 0)
	right:SetWidth(corner)

	local pieces = {
		tl = tl, tr = tr, bl = bl, br = br,
		top = top, bottom = bottom, left = left, right = right,
	}
	for _, tex in pairs(pieces) do
		tex:Hide()
	end

	local h = setmetatable({
		kind = "frame9",
		host = frame,
		holder = holder,
		pieces = pieces,
		boundTex = nil,
		skinId = opts.skin or activeSkinId(),
		skinLocked = (opts.skin ~= nil),
		alpha = opts.alpha or 0.92,
		visibleOn = opts.start ~= false,
	}, FrameProto)

	frame.wuberFrame = h
	registry[h] = true
	h:SetSkin(opts.skin)
	return h
end

---------------------------------------------------------------------------
-- 12b. The real phone's living inner edge (2.9.0, the maintainer: "it will still look like an iphone"; 19 Dec:
--   "The edge of the phone needs to be crisp. It needs to look like the edge of a phone.")
--   A living skin keeps Wuber's handset exactly (body, corners, bezel, shadow, status bar, home bar, layout) and
--   draws NOTHING outside the screen: no glow or halo round the handset.
--   Inside the phone screen (under all text and under the bezel), it paints a thin 2 px
--   multi-colour rising edge along the left and right inner edges (with subtle 2 px corner
--   fade caps), using each skin's multi-colour palette and gliding upward smoothly.
--   Respects Reduce Motion / Intensity Off / combat (still, still drawn) and Daylight UI.
--   The default look (and any non-living theme) shows none of it.
---------------------------------------------------------------------------

local PHONE_RIM_W = 3 -- (2.9.0 RC look, the maintainer: slightly thicker; was 2)
local PHONE_EDGE = { segs = 4, cornerW = 14, insetTop = 22, insetBottom = 33, speedScale = 0.45, alphaDark = 0.90, alphaLight = 0.68 }
local PhoneArtProto = {}
PhoneArtProto.__index = PhoneArtProto

-- a CreateColor colour keeps its parts as fields (r, g, b, a): set them in place, no client call of its own
local function setColorObj(col, r, g, b, a)
	if not col then return end
	col.r, col.g, col.b, col.a = r, g, b, a
end

local function applyGradV(tex, cBot, cTop, br, bg, bb, ba, tr, tg, tb, ta)
	if not tex then return end
	if cBot and cTop and type(tex.SetGradient) == "function" then
		setColorObj(cBot, br, bg, bb, ba)
		setColorObj(cTop, tr, tg, tb, ta)
		if pcall(tex.SetGradient, tex, "VERTICAL", cBot, cTop) then return end
	end
	if type(tex.SetGradientAlpha) == "function" then
		if pcall(tex.SetGradientAlpha, tex, "VERTICAL", br, bg, bb, ba, tr, tg, tb, ta) then return end
	end
	setVC(tex, (br + tr) * 0.5, (bg + tg) * 0.5, (bb + tb) * 0.5, (ba + ta) * 0.5)
end

local function applyGradH(tex, cL, cR, lr, lg, lb, la, rr, rg, rb, ra)
	if not tex then return end
	if cL and cR and type(tex.SetGradient) == "function" then
		setColorObj(cL, lr, lg, lb, la)
		setColorObj(cR, rr, rg, rb, ra)
		if pcall(tex.SetGradient, tex, "HORIZONTAL", cL, cR) then return end
	end
	if type(tex.SetGradientAlpha) == "function" then
		if pcall(tex.SetGradientAlpha, tex, "HORIZONTAL", lr, lg, lb, la, rr, rg, rb, ra) then return end
	end
	setVC(tex, (lr + rr) * 0.5, (lg + rg) * 0.5, (lb + rb) * 0.5, (la + ra) * 0.5)
end

local function fillPaletteStop(dst, src, fbR, fbG, fbB)
	if type(src) == "table" then
		dst[1], dst[2], dst[3] = src[1] or fbR, src[2] or fbG, src[3] or fbB
	else
		dst[1], dst[2], dst[3] = fbR, fbG, fbB
	end
end

local function sampleEdgePalette(pal, pos)
	local n = 4
	local p = pos % n
	if p < 0 then p = p + n end
	local i0 = floor(p) + 1
	local i1 = (i0 % n) + 1
	local f = p - floor(p)
	local c0, c1 = pal[i0], pal[i1]
	return c0[1] + (c1[1] - c0[1]) * f, c0[2] + (c1[2] - c0[2]) * f, c0[3] + (c1[3] - c0[3]) * f
end

local function paintLivingEdge(h, phase)
	if not h.on then return end
	local pal = h.palette
	local a = h.edgeAlpha or PHONE_EDGE.alphaDark
	local n = PHONE_EDGE.segs
	local cols = h.gradCols
	for s = 1, n do
		-- Subtract phase so colour waves rise smoothly UPWARD from bottom (s=1) to top (s=n)
		local p0 = (s - 1) - phase
		local p1 = s - phase
		local br, bg, bb = sampleEdgePalette(pal, p0)
		local tr, tg, tb = sampleEdgePalette(pal, p1)
		local cBot, cTop = cols[s], cols[s + 1]
		applyGradV(h.edgeL[s], cBot, cTop, br, bg, bb, a, tr, tg, tb, a)
		applyGradV(h.edgeR[s], cBot, cTop, br, bg, bb, a, tr, tg, tb, a)
		setA(h.edgeL[s], a)
		setA(h.edgeR[s], a)
	end
	-- Subtle 2 px inner corner fade caps (matching bottom & top colours, fading inward to 0 alpha)
	local br, bg, bb = sampleEdgePalette(pal, -phase)
	local tr, tg, tb = sampleEdgePalette(pal, n - phase)
	local cA, cB = cols[n + 2], cols[n + 3]
	if h.cornerBL then applyGradH(h.cornerBL, cA, cB, br, bg, bb, a * 0.85, br, bg, bb, 0) end
	if h.cornerBR then applyGradH(h.cornerBR, cA, cB, br, bg, bb, 0, br, bg, bb, a * 0.85) end
	if h.cornerTL then applyGradH(h.cornerTL, cA, cB, tr, tg, tb, a * 0.85, tr, tg, tb, 0) end
	if h.cornerTR then applyGradH(h.cornerTR, cA, cB, tr, tg, tb, 0, tr, tg, tb, a * 0.85) end
	h.lastPhase = phase
end

local function layoutLivingEdge(h)
	-- (2.9.0 RC look) the side lines run only along the bezel's straight part: they start and stop where the
	-- handset's round corners begin (corner 56 px from the outline: 22 px into the screen at the top, past the
	-- 26 px status bar and 8 px bezel; 33 px at the bottom, past the 15 px home strip and the bezel)
	local hostH = frameHeight(h.holder, 600)
	local runH = math.max(hostH - PHONE_EDGE.insetTop - PHONE_EDGE.insetBottom, 0)
	local n = PHONE_EDGE.segs
	local segH = runH / n
	for s = 1, n do
		local yBot = PHONE_EDGE.insetBottom + (s - 1) * segH
		local tL, tR = h.edgeL[s], h.edgeR[s]
		tL:ClearAllPoints()
		tL:SetPoint("BOTTOMLEFT", h.holder, "BOTTOMLEFT", 0, yBot)
		tL:SetSize(PHONE_RIM_W, segH + 0.5)
		tR:ClearAllPoints()
		tR:SetPoint("BOTTOMRIGHT", h.holder, "BOTTOMRIGHT", 0, yBot)
		tR:SetSize(PHONE_RIM_W, segH + 0.5)
	end
end

local paintSpots, paintSpotLayers, paintPockets -- (12c, below)
local paintGlass, paintGlassLayers, placeGlass -- (12d, below)

local function phoneArtStill(h)
	if h.on then
		paintLivingEdge(h, 0)
	end
	paintSpotLayers(h, nil)
	paintPockets(h, nil)
	paintGlassLayers(h, nil)
end

stepDispatch.phoneart = function(h, elapsed, t)
	if not h.on or not isVisible(h.holder) then return false end
	if isLayersBlocked() then
		phoneArtStill(h)
		return false
	end
	local phase = (t * h.speed * PHONE_EDGE.speedScale) % PHONE_EDGE.segs
	paintLivingEdge(h, phase)
	paintSpotLayers(h, t)
	paintPockets(h, t)
	if h.glassOn and h.glassFrame and not h.glassPlaced then placeGlass(h) end
	paintGlassLayers(h, t)
	return true
end

function PhoneArtProto:Hide()
	self.on = false
	for i = 1, #self.edgeL do self.edgeL[i]:Hide() end
	for i = 1, #self.edgeR do self.edgeR[i]:Hide() end
	if self.cornerTL then self.cornerTL:Hide() end
	if self.cornerTR then self.cornerTR:Hide() end
	if self.cornerBL then self.cornerBL:Hide() end
	if self.cornerBR then self.cornerBR:Hide() end
	paintSpots(self)
	paintGlass(self)
	deactivate(self)
end

-- a living skin of the registry (T.Skins), never an older theme that only shares a material preset
local function phoneSkin(id)
	local skins = T and T.Skins
	if type(id) ~= "string" or type(skins) ~= "table" or type(skins.Get) ~= "function" then return nil end
	local ok, def = pcall(skins.Get, id)
	if ok and type(def) == "table" then return def end
	return nil
end
M.PhoneSkin = phoneSkin

function PhoneArtProto:Refresh()
	local id = activeSkinId()
	local def = phoneSkin(id)
	if not def then
		self.skinId = nil
		self:Hide()
		return
	end
	self.skinId = id
	self.on = true
	local skins = T and T.Skins
	local ms = (type(skins) == "table" and type(skins.MotionStyle) == "function") and skins.MotionStyle(id) or nil
	local pal = self.palette
	fillPaletteStop(pal[1], ms and ms.liquidBottom, 0.35, 0.20, 0.72)
	fillPaletteStop(pal[2], ms and ms.accent, 0.68, 0.48, 0.96)
	fillPaletteStop(pal[3], ms and ms.glow, 0.76, 0.55, 1.0)
	fillPaletteStop(pal[4], ms and ms.liquidTop, 0.85, 0.70, 1.0)
	self.edgeAlpha = (def.isLight == true) and PHONE_EDGE.alphaLight or PHONE_EDGE.alphaDark
	self.speed = (type(def.borderSpeed) == "number" and def.borderSpeed > 0) and def.borderSpeed or 1.2
	layoutLivingEdge(self)
	for i = 1, #self.edgeL do self.edgeL[i]:Show() end
	for i = 1, #self.edgeR do self.edgeR[i]:Show() end
	-- (2.9.0 RC look, the maintainer) no flat corner pieces: square, they poked into the phone's round corners;
	-- the edge is the two side lines only, ending where the screen ends.
	if self.cornerTL then self.cornerTL:Hide() end
	if self.cornerTR then self.cornerTR:Hide() end
	if self.cornerBL then self.cornerBL:Hide() end
	if self.cornerBR then self.cornerBR:Hide() end
	paintSpots(self)
	paintGlass(self)
	phoneArtStill(self)
	if not isLayersBlocked() and isVisible(self.holder) then activate(self) else deactivate(self) end
end

function PhoneArtProto:Stop()
	deactivate(self)
	phoneArtStill(self)
end

function PhoneArtProto:onHostShow()
	if self.glassOn and self.glassFrame then placeGlass(self) end
	if self.on and not isLayersBlocked() then activate(self) else phoneArtStill(self) end
end

function PhoneArtProto:onHostHide() end

-- win: the app's screen (WuberFrame); ph: the handset outline (UI.Phone's ph). Returns the handle
-- (win.wuberPhoneArt), or nil when the window is missing. Its only textures are the 2 px living edge.
function M.AttachPhoneArt(win, ph)
	if not win or not ph then return nil end
	if win.wuberPhoneArt then
		win.wuberPhoneArt:Refresh()
		return win.wuberPhoneArt
	end
	-- Thin 2 px animated multi-colour inner edge: strictly inside the screen, under every page and under the bezel.
	local holder = CreateFrame("Frame", nil, win)
	holder:SetAllPoints(win)
	if type(holder.EnableMouse) == "function" then pcall(holder.EnableMouse, holder, false) end
	local baseLvl = type(win.GetFrameLevel) == "function" and (win:GetFrameLevel() or 1) or 1
	-- (2.9.1) strictly above glassFrame (base + 1) and below tab bodies (base + 3)
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(baseLvl + 2) end

	local function makeEdgeTex()
		local t = holder:CreateTexture(nil, "BACKGROUND", nil, 0)
		if not pcall(t.SetColorTexture, t, 1, 1, 1, 1) then
			t:SetTexture(T.MEDIA and (T.MEDIA .. "circle") or TEX.liquidBody)
		end
		t:Hide()
		return t
	end
	local edgeL, edgeR = {}, {}
	for s = 1, PHONE_EDGE.segs do
		edgeL[s] = makeEdgeTex()
		edgeR[s] = makeEdgeTex()
	end
	local cornerTL = makeEdgeTex()
	cornerTL:SetPoint("TOPLEFT", holder, "TOPLEFT", PHONE_RIM_W, 0)
	cornerTL:SetSize(PHONE_EDGE.cornerW, PHONE_RIM_W)
	local cornerTR = makeEdgeTex()
	cornerTR:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -PHONE_RIM_W, 0)
	cornerTR:SetSize(PHONE_EDGE.cornerW, PHONE_RIM_W)
	local cornerBL = makeEdgeTex()
	cornerBL:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", PHONE_RIM_W, 0)
	cornerBL:SetSize(PHONE_EDGE.cornerW, PHONE_RIM_W)
	local cornerBR = makeEdgeTex()
	cornerBR:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -PHONE_RIM_W, 0)
	cornerBR:SetSize(PHONE_EDGE.cornerW, PHONE_RIM_W)

	local gradCols = {}
	if type(CreateColor) == "function" then
		for i = 1, PHONE_EDGE.segs + 3 do
			gradCols[i] = CreateColor(1, 1, 1, 1)
		end
	end
	local h = setmetatable({
		kind = "phoneart",
		host = win,
		phone = ph,
		holder = holder,
		edgeL = edgeL,
		edgeR = edgeR,
		cornerTL = cornerTL,
		cornerTR = cornerTR,
		cornerBL = cornerBL,
		cornerBR = cornerBR,
		rimL = edgeL[1],
		rimR = edgeR[1],
		palette = { { 0.4, 0.2, 0.8 }, { 0.7, 0.5, 1 }, { 0.8, 0.6, 1 }, { 0.9, 0.8, 1 } },
		gradCols = gradCols,
		edgeAlpha = PHONE_EDGE.alphaDark,
		speed = 1.2,
		lastPhase = 0,
		on = false,
		active = false,
		activeIdx = 0,
	}, PhoneArtProto)
	if type(win.HookScript) == "function" then
		pcall(win.HookScript, win, "OnSizeChanged", function()
			if h.on then
				layoutLivingEdge(h)
				if h.glassOn and h.glassFrame then
					h.glassPlaced = nil
					placeGlass(h)
					paintGlassLayers(h, nil)
				end
			end
		end)
	end
	hookHostVisibility(h, holder)
	win.wuberPhoneArt = h
	M.phoneArt = h
	registry[h] = true
	h:Refresh()
	return h
end

---------------------------------------------------------------------------
-- 12c. The painted art in the phone's empty places (2.9.0, the maintainer: "the painted art barely shows")
--   A living skin paints its material (mat_<skin>: flames, plasma, lava, frost, smoke) where the screen is empty:
--   the map / header above "Where to?", the Drive page's header round the logo, the empty space under the last
--   card of the Home sheet; plus a few of the skin's painted flipbook pockets in those places.
--   Always UNDER the page's words and cards (the host's BACKGROUND layer, or a frame under its content), never over a
--   text: a band spot ("top" / "bottom") is cut to the empty part of its host, worked out from what the host shows.
--   Dark skins add the art (ADD: the painting's dark middle lets the map or panel through, its painted edges glow);
--   light skins multiply it (MOD: the paper keeps the panel light, the gilded edges show).
--   UI modules name their places with M.ArtSpot(name, host, opts); nothing is made until a living skin is picked,
--   so the default look builds nothing.
---------------------------------------------------------------------------

local spotList = {}
local POCKET = 84
local FLIP_FPS = { low = 7, medium = 10, high = 13 }

local function skinDef(id)
	local def = phoneSkin(id or activeSkinId())
	return def
end

-- the box (l, b, r, t) of what a host shows: its words, and the drawn parts of the frames inside it (the host's own
-- textures are its fill and art, so they do not count); spots' own textures never count
local function contentBox(host, skip)
	local lo, hi = nil, nil
	local function take(rg)
		local okB, b = pcall(rg.GetBottom, rg)
		local okT, t = pcall(rg.GetTop, rg)
		if okB and okT and type(b) == "number" and type(t) == "number" and t > b then
			if not lo or b < lo then lo = b end
			if not hi or t > hi then hi = t end
		end
	end
	local function regions(f, own)
		if type(f.GetRegions) ~= "function" then return end
		local list = { f:GetRegions() }
		for i = 1, #list do
			local rg = list[i]
			if rg and not skip[rg] and isVisible(rg) then
				local ot = type(rg.GetObjectType) == "function" and rg:GetObjectType() or ""
				if ot == "FontString" then
					local txt = rg:GetText()
					if type(txt) == "string" and txt:find("%S") and (rg:GetAlpha() or 1) > 0.05 then take(rg) end
				elseif ot == "Texture" and not own and (rg:GetAlpha() or 1) > 0.05 then
					take(rg)
				end
			end
		end
	end
	local function walk(f, depth)
		if depth > 8 or type(f.GetChildren) ~= "function" then return end
		local kids = { f:GetChildren() }
		for i = 1, #kids do
			local c = kids[i]
			if c and not skip[c] and isVisible(c) then
				regions(c, false)
				walk(c, depth + 1)
			end
		end
	end
	regions(host, true)
	walk(host, 1)
	return lo, hi
end

local function makeSpot(sp)
	if sp.tex then return end
	local host = sp.host
	local o = sp.opts
	local layer, sub = "BACKGROUND", o.sub or 6
	local layerSub = max(-8, sub - 1) -- (v3) drifting layers strictly behind the still 2.9.0 frame
	sp.layers = {}
	sp.layerBound = { nil, nil, nil }
	sp.layerBlend = { nil, nil, nil }
	sp.skip = {}
	for i = 1, LAYER_COUNT do
		local lt = host:CreateTexture(nil, layer, nil, layerSub)
		lt:Hide()
		sp.layers[i] = lt
		sp.skip[lt] = true
	end
	sp.tex = host:CreateTexture(nil, layer, nil, sub)
	sp.tex:Hide()
	sp.skip[sp.tex] = true
	for i = 1, LAYER_COUNT do
		sp.layers[i]:SetAllPoints(sp.tex)
	end
	sp.pockets = {}
	sp.pocketTwins = {} -- (2.9.1) frame f + 1 over each pocket, crossfaded (see crossfadeAlphas)
	for i = 1, (o.pockets or 0) do
		local p = host:CreateTexture(nil, layer, nil, math.min(7, sub))
		p:SetSize(POCKET, POCKET)
		p:Hide()
		sp.pockets[i] = p
		sp.skip[p] = true
		local q = host:CreateTexture(nil, layer, nil, math.min(7, sub))
		q:SetAllPoints(p)
		q:Hide()
		sp.pocketTwins[i] = q
		sp.skip[q] = true
	end
	-- (2.9.0 polish) Smooth top & bottom fade scrims so painted header art integrates cleanly with
	-- the solid status bar strip and blends softly into the page below (no hard square seams).
	local isHeader = (sp.name == "home_map" or o.band == "top" or o.fadeTop)
	local wantBot = (sp.name == "home_map" or o.band == "top" or o.fadeBot)
	local wantTop = isHeader or o.band == "bottom"
	local scrimSub = math.min(7, sub + 1)
	if wantTop then
		local ft = host:CreateTexture(nil, layer, nil, scrimSub)
		if not pcall(ft.SetColorTexture, ft, 1, 1, 1, 1) then
			ft:SetTexture(T.MEDIA and (T.MEDIA .. "circle") or TEX.liquidBody)
		end
		ft:Hide()
		sp.fadeTop = ft
		sp.skip[ft] = true
	end
	if wantBot then
		local fb = host:CreateTexture(nil, layer, nil, scrimSub)
		if not pcall(fb.SetColorTexture, fb, 1, 1, 1, 1) then
			fb:SetTexture(T.MEDIA and (T.MEDIA .. "circle") or TEX.liquidBody)
		end
		fb:Hide()
		sp.fadeBot = fb
		sp.skip[fb] = true
	end
	if type(CreateColor) == "function" and (wantTop or wantBot) then
		sp.fadeC0 = CreateColor(1, 1, 1, 0)
		sp.fadeC1 = CreateColor(1, 1, 1, 1)
	end
end

-- where a spot's art goes now: its whole host (or opts.height from the top), or the empty band of a band spot
local function layoutSpot(sp)
	local host, tex = sp.host, sp.tex
	local o = sp.opts
	tex:ClearAllPoints()
	if o.band then
		local hb, ht = host:GetBottom(), host:GetTop()
		if type(hb) ~= "number" or type(ht) ~= "number" then sp.bandOk = false return end
		local lo, hi = contentBox(host, sp.skip)
		local gap = o.gap or 10
		local h
		if o.band == "bottom" then
			h = (lo or ht) - hb - gap
			tex:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, o.inset or 0)
			tex:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, o.inset or 0)
		else
			h = ht - (hi or hb) - gap
			tex:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
			tex:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0)
		end
		h = floor((h or 0) - (o.inset or 0))
		sp.bandOk = h >= (o.min or 28)
		if sp.bandOk then tex:SetHeight(h) end
	else
		tex:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
		tex:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0)
		local h = type(o.height) == "function" and o.height() or o.height
		if type(h) == "number" then
			tex:SetHeight(h)
		else
			tex:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, 0)
		end
		sp.bandOk = true
	end
	-- the pockets sit in the art's lower corners (o.pocketsAt = "top": its upper corners)
	local s = POCKET
	if sp.bandOk then
		local th = tex:GetHeight()
		if type(th) == "number" and th > 0 and th < s + 8 then s = floor(th - 8) end
	end
	for i, p in ipairs(sp.pockets) do
		p:ClearAllPoints()
		local right = (i % 2 == 0)
		local pt = (o.pocketsAt == "top" and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT")
		p:SetPoint(pt, tex, pt, right and -(o.pocketX or 6) or (o.pocketX or 6), (o.pocketsAt == "top" and -1 or 1) * (o.pocketY or 6))
		p:SetSize(s, s)
	end
	local th = sp.bandOk and tonumber(tex:GetHeight()) or 0
	if sp.fadeTop then
		sp.fadeTop:ClearAllPoints()
		sp.fadeTop:SetPoint("TOPLEFT", tex, "TOPLEFT", 0, 0)
		sp.fadeTop:SetPoint("TOPRIGHT", tex, "TOPRIGHT", 0, 0)
		sp.fadeTop:SetHeight(min(22, max(10, floor((th or 60) * 0.28))))
	end
	if sp.fadeBot then
		sp.fadeBot:ClearAllPoints()
		sp.fadeBot:SetPoint("BOTTOMLEFT", tex, "BOTTOMLEFT", 0, 0)
		sp.fadeBot:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", 0, 0)
		sp.fadeBot:SetHeight(min(34, max(12, floor((th or 60) * 0.36))))
	end
end

-- 12c: makes, paints and places every spot for the active skin (none for the default look)
paintSpots = function(h)
	local def = h.on and skinDef(h.skinId) or nil
	local light = def and def.isLight == true
	for i = 1, #spotList do
		local sp = spotList[i]
		if def and sp.host then
			makeSpot(sp)
			local tex, o = sp.tex, sp.opts
			local layerDefs = type(def.materialLayers) == "table" and #def.materialLayers > 0 and def.materialLayers or nil
			local st = o.strip
			-- (v3) Always keep the 2.9.0 framed mat_*.tga STILL on TOP (clamped, 0..1); ADD on dark, MOD on light.
			local path = SKIN_DIR .. (def.materialTex or "mat_arcane_plasma")
			if sp.boundTex ~= path or sp.light ~= light then
				safeSetTexture(tex, path, light and "MOD" or "ADD")
				sp.boundTex, sp.light = path, light
			end
			if st then tex:SetTexCoord(0, 1, st, 1) else tex:SetTexCoord(0, 1, 0, 1) end
			setVC(tex, 1, 1, 1, 1)
			setA(tex, light and (o.lightAlpha or 0.58) or (o.alpha or 0.85))
			if layerDefs and sp.layers then
				sp.hasLayers = true
				sp.layerDefs = layerDefs
				sp.layerStillKey = nil
				local spotMult = light and (o.lightAlpha or 0.90) or (o.alpha or 1.0)
				for k = 1, LAYER_COUNT do
					local lt, L = sp.layers[k], layerDefs[k]
					if lt and L and type(L.tex) == "string" and L.tex ~= "" then
						local lpath = L.tex:find("\\") and L.tex or (SKIN_DIR .. L.tex)
						local lblend = L.blend or (light and "MOD" or "ADD")
						if sp.layerBound[k] ~= lpath or sp.layerBlend[k] ~= lblend then
							safeSetTexture(lt, lpath, lblend, "REPEAT", "REPEAT")
							sp.layerBound[k], sp.layerBlend[k] = lpath, lblend
						end
						local su, sv = L.scaleU or 1, L.scaleV or 1
						if st then lt:SetTexCoord(0, su, st, st + sv * (1 - st)) else lt:SetTexCoord(0, su, 0, sv) end
						setVC(lt, 1, 1, 1, 1)
						setA(lt, min(1, (L.alpha or 0.35) * spotMult))
					elseif lt then
						lt:Hide()
					end
				end
			else
				sp.hasLayers = false
				sp.layerDefs = nil
				if sp.layers then
					for k = 1, LAYER_COUNT do
						if sp.layers[k] then sp.layers[k]:Hide() end
					end
				end
			end
			local fx = type(def.fxSheet) == "string" and def.fxSheet ~= "" and (SKIN_DIR .. def.fxSheet) or nil
			sp.pocketA = light and 0.60 or 0.80
			sp.pocketAdd = not light
			sp.flipKey = nil -- (the next paint sets the pockets' texture windows again)
			for i, p in ipairs(sp.pockets) do
				local q = sp.pocketTwins[i]
				if fx and (p.boundTex ~= fx or p.light ~= light) then
					safeSetTexture(p, fx, light and "BLEND" or "ADD")
					safeSetTexture(q, fx, light and "BLEND" or "ADD")
					p.boundTex, p.light = fx, light
				end
				setA(p, sp.pocketA)
				setA(q, 0)
			end
			layoutSpot(sp)
			tex:SetShown(sp.bandOk == true)
			if sp.hasLayers and sp.layers then
				for k = 1, LAYER_COUNT do
					if sp.layers[k] then sp.layers[k]:SetShown(sp.bandOk == true and sp.layerDefs[k] ~= nil) end
				end
			end
			for i, p in ipairs(sp.pockets) do
				p:SetShown(fx ~= nil and sp.bandOk == true)
				sp.pocketTwins[i]:SetShown(fx ~= nil and sp.bandOk == true)
			end
			if sp.fadeTop then
				local topRole = (o.band == "bottom") and "panel" or "nightTop"
				local tr, tg, tb = tokenRGB(topRole, 0.08, 0.07, 0.16)
				applyGradV(sp.fadeTop, sp.fadeC0, sp.fadeC1, tr, tg, tb, 0, tr, tg, tb, 0.95)
				sp.fadeTop:SetShown(sp.bandOk == true)
			end
			if sp.fadeBot then
				local botRole = (sp.name == "home_map") and "panel" or "black"
				local br, bg, bb = tokenRGB(botRole, 0.06, 0.06, 0.12)
				applyGradV(sp.fadeBot, sp.fadeC0, sp.fadeC1, br, bg, bb, 0.98, br, bg, bb, 0)
				sp.fadeBot:SetShown(sp.bandOk == true)
			end
		elseif sp.tex then
			sp.tex:Hide()
			if sp.layers then
				for k = 1, LAYER_COUNT do
					if sp.layers[k] then sp.layers[k]:Hide() end
				end
			end
			for i, p in ipairs(sp.pockets) do
				p:Hide()
				sp.pocketTwins[i]:Hide()
			end
			if sp.fadeTop then sp.fadeTop:Hide() end
			if sp.fadeBot then sp.fadeBot:Hide() end
		end
	end
	h.layoutAt = now()
end

-- (2.9.2) Soft drifting 3-layer material UVs on every visible ArtSpot (zero-GC; still frame when t == nil or blocked)
paintSpotLayers = function(h, t)
	if not h.on then return end
	local still = (t == nil) or isLayersBlocked()
	for i = 1, #spotList do
		local sp = spotList[i]
		if sp.hasLayers and sp.layers and sp.layerDefs and sp.bandOk then
			if still then
				if sp.layerStillKey ~= 1 then
					sp.layerStillKey = 1
					local st = sp.opts.strip
					local defs = sp.layerDefs
					for k = 1, LAYER_COUNT do
						local lt, L = sp.layers[k], defs[k]
						if lt and L then
							local su, sv = L.scaleU or 1, L.scaleV or 1
							if st then lt:SetTexCoord(0, su, st, st + sv * (1 - st)) else lt:SetTexCoord(0, su, 0, sv) end
						end
					end
				end
			elseif isVisible(sp.host) then
				sp.layerStillKey = nil
				local st = sp.opts.strip
				local defs = sp.layerDefs
				for k = 1, LAYER_COUNT do
					local lt, L = sp.layers[k], defs[k]
					if lt and L then
						local u = (t * (L.dirU or 0)) % 1
						local v = (t * (L.dirV or 0)) % 1
						local su, sv = L.scaleU or 1, L.scaleV or 1
						if st then lt:SetTexCoord(u, u + su, st + v, st + v + sv * (1 - st)) else lt:SetTexCoord(u, u + su, v, v + sv) end
					end
				end
			end
		end
	end
end

-- the pockets' frame: animated at the Intensity's speed, a still frame when nothing may move (t = nil); every half
-- second the band spots are laid out again (a list that grows or shrinks moves the empty space).
-- (2.9.1) Each pocket crossfades frame f into f + 1 on its twin at every game frame, so the 16 painted frames flow
-- instead of swapping 7 to 13 times a second; the speed of the motion is the same. Still: frame 5, twin unseen.
paintPockets = function(h, t)
	if not h.on then return end
	local db = W.db
	local fps = FLIP_FPS[type(db) == "table" and db.particleIntensity or "medium"] or 10
	local f, x = 5, 0
	if t then
		local pos = t * fps
		f = floor(pos)
		x = pos - f
		f = f % 16
	end
	local uv = SHEET_UV[f]
	-- (the texture windows change only when the frame does: key = f, or -1 when still)
	local key = t and f or -1
	for i = 1, #spotList do
		local sp = spotList[i]
		if sp.pockets then
			local twins = sp.pocketTwins
			local newFrame = sp.flipKey ~= key
			sp.flipKey = key
			local a1, a2 = crossfadeAlphas(sp.pocketA or 0.80, x, sp.pocketAdd ~= false)
			for j, p in ipairs(sp.pockets) do
				local fj = t and ((f + j * 5) % 16) or f
				local q = twins and twins[j]
				if newFrame then
					local u = SHEET_UV[fj] or uv
					p:SetTexCoord(u[1], u[2], u[3], u[4])
					if q then
						local un = SHEET_UV[(fj + 1) % 16] or u
						q:SetTexCoord(un[1], un[2], un[3], un[4])
					end
				end
				setA(p, a1)
				if q then setA(q, a2) end
			end
		end
	end
	local tn = t or now()
	if not h.layoutAt or tn - h.layoutAt > 0.5 or tn < h.layoutAt then
		h.layoutAt = tn
		for i = 1, #spotList do
			local sp = spotList[i]
			if sp.tex and sp.opts.band and isVisible(sp.host) then
				layoutSpot(sp)
				sp.tex:SetShown(sp.bandOk == true)
				if sp.hasLayers and sp.layers then
					for k = 1, LAYER_COUNT do
						if sp.layers[k] then sp.layers[k]:SetShown(sp.bandOk == true and sp.layerDefs and sp.layerDefs[k] ~= nil) end
					end
				end
				for j, p in ipairs(sp.pockets) do
					p:SetShown(p.boundTex ~= nil and sp.bandOk == true)
					sp.pocketTwins[j]:SetShown(p.boundTex ~= nil and sp.bandOk == true)
				end
				if sp.fadeTop then sp.fadeTop:SetShown(sp.bandOk == true) end
				if sp.fadeBot then sp.fadeBot:SetShown(sp.bandOk == true) end
			end
		end
	end
end

-- UI modules name an empty place of the phone for the painted art (made only once a living skin is on).
-- opts: band = "top" | "bottom" (only the host's empty part at that end), height (number or function: from the
-- host's top), strip (the material's lower part only, from v = strip), pockets (0..2 flipbooks), pocketsAt,
-- sub (BACKGROUND sublevel, 7), alpha / lightAlpha, gap, min, inset.
function M.ArtSpot(name, host, opts)
	if not host or type(name) ~= "string" then return nil end
	for i = 1, #spotList do
		if spotList[i].name == name and spotList[i].host == host then return spotList[i] end
	end
	local sp = { name = name, host = host, opts = opts or {} }
	spotList[#spotList + 1] = sp
	-- a band spot is laid out again when its host shows or changes size
	if type(host.HookScript) == "function" then
		pcall(host.HookScript, host, "OnShow", function()
			local hd = M.phoneArt
			if hd and hd.on then paintSpots(hd) end
		end)
	end
	local hd = M.phoneArt
	if hd and hd.on then paintSpots(hd) end
	return sp
end
M.artSpots = spotList

---------------------------------------------------------------------------
-- 12d. Glass (2.9.1): the skin's soft drifting backdrop across the whole screen, behind every tab page
--   With Glass over 0 percent (Settings > This window; T.GlassPercent, a living skin only) the cards' and rows' fills
--   let some of the screen through (Theme.Tokens T.Glass). So that they show the skin and not a plain fill, the
--   screen's inside (the window, between the status bar and the home strip) gets the skin's drifting material: a base
--   of the look's own screen colours (light on Daylight Deluxe, dark on the dark skins) and its three material layers
--   (MOD on the light skin, ADD on the dark ones) at a quiet strength, moving as the ArtSpot layers do (still under
--   Reduce Motion, Intensity Off, Effects Light and in combat). Its own frame sits strictly above the window's opaque
--   screen fill (winLvl + 1), strictly below the 2 px living inner edge (winLvl + 2) and every tab page (winLvl + 3),
--   so it is never buried behind the screen fill and never covers a word. Nothing is made before Glass is first shown;
--   at 0 percent (or the default look) it is hidden.
---------------------------------------------------------------------------

-- (2.9.1 RC) Glass beds: a page's own sheet (Home's drivers sheet, the booking sheet, Driver sub-screens) is a solid
-- fill over the map or console, so the window's backdrop under it never showed through a see-through card. A UI module
-- names such a sheet with M.GlassBed(name, host, opts): while Glass shows, the same three drifting layers are laid on
-- the sheet itself, in its BACKGROUND just over its fill (default sublevel -3; T.Card's fill is -4), so they lie
-- directly under the sheet's cards and words, and over the sheet and the map. Each layer's texture window is the part
-- of the backdrop's window that the sheet covers, so the art runs on from the backdrop without a seam and stays put
-- when the sheet moves. Nothing is made before Glass first shows.
local bedList = {}

local function ensureBed(bd)
	if bd.layers then return end
	local host = bd.host
	local sub = bd.opts.sub or -3
	bd.layers, bd.bound, bd.blend = {}, {}, {}
	for k = 1, LAYER_COUNT do
		local lt = host:CreateTexture(nil, "BACKGROUND", nil, sub)
		lt:SetAllPoints(host)
		lt:Hide()
		lt.wuberGlass = true -- (a drifting Glass layer: tests/theme/living_contrast_test.lua judges its worst moment)
		bd.layers[k] = lt
	end
end

-- the part of the backdrop's window (0..1 each way, v down) that a bed's host covers; 0, 1, 0, 1 before either is placed
local function bedWindow(h, bd)
	local gf, host = h.glassFrame, bd.host
	if not (gf and host) then return 0, 1, 0, 1 end
	local gl, gt, gw, gh = gf:GetLeft(), gf:GetTop(), gf:GetWidth(), gf:GetHeight()
	local l, t, r, b = host:GetLeft(), host:GetTop(), host:GetRight(), host:GetBottom()
	if type(gl) ~= "number" or type(gt) ~= "number" or type(gw) ~= "number" or type(gh) ~= "number" or gw <= 0 or gh <= 0
		or type(l) ~= "number" or type(t) ~= "number" or type(r) ~= "number" or type(b) ~= "number" then
		return 0, 1, 0, 1
	end
	return (l - gl) / gw, (r - gl) / gw, (gt - t) / gh, (gt - b) / gh
end

-- lays every bed's layers at drift t (nil: the still frame); zero-GC. A still bed is set again only when its host moved.
local function paintBeds(h, t)
	local defs = h.glassDefs
	for i = 1, #bedList do
		local bd = bedList[i]
		if bd.on and isVisible(bd.host) then
			local u0, u1, v0, v1 = bedWindow(h, bd)
			if t ~= nil or bd.k0 ~= u0 or bd.k1 ~= u1 or bd.k2 ~= v0 or bd.k3 ~= v1 then
				bd.k0, bd.k1, bd.k2, bd.k3 = u0, u1, v0, v1
				if t ~= nil then bd.k0 = nil end -- (moving: the next still frame is set again)
				for k = 1, LAYER_COUNT do
					local L = defs and defs[k]
					if L then
						local su, sv = L.scaleU or 1, L.scaleV or 1
						local u = t and (t * (L.dirU or 0)) % 1 or 0
						local v = t and (t * (L.dirV or 0)) % 1 or 0
						bd.layers[k]:SetTexCoord(u + su * u0, u + su * u1, v + sv * v0, v + sv * v1)
					end
				end
			end
		end
	end
end

-- binds the backdrop's layers (h.glassDefs, already bound on the backdrop) to every bed, or hides them (off)
local function bindBeds(h, on, light, mult)
	local defs = h.glassDefs
	for i = 1, #bedList do
		local bd = bedList[i]
		if on and defs then
			ensureBed(bd)
			for k = 1, LAYER_COUNT do
				local lt, L = bd.layers[k], defs[k]
				if L and type(L.tex) == "string" and L.tex ~= "" then
					local lpath = L.tex:find("\\") and L.tex or (SKIN_DIR .. L.tex)
					local lblend = L.blend or (light and "MOD" or "ADD")
					if bd.bound[k] ~= lpath or bd.blend[k] ~= lblend then
						safeSetTexture(lt, lpath, lblend, "REPEAT", "REPEAT")
						bd.bound[k], bd.blend[k] = lpath, lblend
					end
					setVC(lt, 1, 1, 1, 1)
					setA(lt, min(1, (L.alpha or 0.35) * mult))
					lt:SetShown(true)
				else
					lt:Hide()
				end
			end
			bd.on, bd.k0 = true, nil
		elseif bd.layers then
			for k = 1, LAYER_COUNT do bd.layers[k]:Hide() end
			bd.on = false
		end
	end
end

-- UI modules name a page's sheet (a solid fill with cards on it) for the Glass layers; opts.sub: the BACKGROUND
-- sublevel (default -3, one over T.Card's fill). Returns the bed.
function M.GlassBed(name, host, opts)
	if not host or type(name) ~= "string" then return nil end
	for i = 1, #bedList do
		if bedList[i].name == name and bedList[i].host == host then return bedList[i] end
	end
	local bd = { name = name, host = host, opts = opts or {} }
	bedList[#bedList + 1] = bd
	host.wuberGlassBed = bd
	if type(host.HookScript) == "function" then
		pcall(host.HookScript, host, "OnShow", function()
			local hd = M.phoneArt
			if hd and hd.on and hd.glassOn then
				bd.k0 = nil
				paintBeds(hd, nil)
			end
		end)
	end
	local hd = M.phoneArt
	if hd and hd.on and hd.glassOn then
		local def = skinDef(hd.skinId)
		local light = def and def.isLight == true
		bindBeds(hd, true, light, light and M.GLASS_LAYER.light or M.GLASS_LAYER.dark)
		paintBeds(hd, nil)
	end
	return bd
end
M.glassBeds = bedList

-- the layers' strength on the backdrop (times each layer's own alpha): clearly visible through Glass cards while
-- every word keeps 4.5:1 (tests/theme/living_contrast_test.lua, Glass 0 and 40 percent)
local GLASS_LAYER = { dark = 0.30, light = 0.55 }
M.GLASS_LAYER = GLASS_LAYER

local function glassPercent()
	if type(T.GlassPercent) == "function" then
		local ok, g = pcall(T.GlassPercent)
		if ok and type(g) == "number" then return g end
	end
	return 0
end

local function ensureGlass(h)
	if h.glassFrame then return end
	local win = h.host
	local f = CreateFrame("Frame", nil, win)
	f:SetAllPoints(win) -- (placeGlass: from the window's top down to its tab bar, once the bar is made)
	if type(f.EnableMouse) == "function" then pcall(f.EnableMouse, f, false) end
	-- (2.9.1) strictly above win (and its BACKGROUND -4 screen fill) and strictly below every tab body (win + 3)
	local lvl = type(win.GetFrameLevel) == "function" and (win:GetFrameLevel() or 1) or 1
	if type(f.SetFrameLevel) == "function" then f:SetFrameLevel(lvl + 1) end
	safeSetClips(f)
	local base = f:CreateTexture(nil, "BACKGROUND", nil, 0)
	if not pcall(base.SetColorTexture, base, 1, 1, 1, 1) then
		base:SetTexture(T.MEDIA and (T.MEDIA .. "circle") or TEX.liquidBody)
	end
	base:SetAllPoints(f)
	local layers = {}
	for k = 1, LAYER_COUNT do
		local lt = f:CreateTexture(nil, "BACKGROUND", nil, k)
		lt:SetAllPoints(f)
		lt:Hide()
		lt.wuberGlass = true -- (a drifting Glass layer: tests/theme/living_contrast_test.lua judges its worst moment)
		layers[k] = lt
	end
	f:Hide()
	h.glassFrame, h.glassBase, h.glassLayers = f, base, layers
	h.glassBound, h.glassBlend = {}, {}
	if type(CreateColor) == "function" then
		h.glassC0, h.glassC1 = CreateColor(0, 0, 0, 1), CreateColor(0, 0, 0, 1)
	end
	local uiApi = W.UI
	if type(uiApi) == "table" and type(uiApi.OnBarSync) == "function" and not h.glassBarHooked then
		h.glassBarHooked = true
		uiApi.OnBarSync(function()
			if h.glassOn and h.glassFrame then
				h.glassPlaced = nil
				placeGlass(h)
			end
		end)
	end
end

-- the backdrop runs from the window's top down to the tab bar's top (the bar is a solid strip of its own, and the
-- window's furniture keeps its place clear: tests/layout/engine.lua "chrome"); the whole window when the bar is away
placeGlass = function(h)
	local f, win = h.glassFrame, h.host
	local uiApi = type(W.UI) == "table" and W.UI or nil
	local ui = uiApi and uiApi.state or nil
	local bar = type(ui) == "table" and (ui.barClip or ui.tabbar) or nil
	local barHidden = uiApi and type(uiApi.TabsHidden) == "function" and uiApi.TabsHidden() == true
	local keyBar = bar
	if barHidden then keyBar = false end
	if h.glassBar == keyBar and h.glassPlaced then return end
	h.glassBar, h.glassPlaced = keyBar, keyBar ~= nil
	f:ClearAllPoints()
	if bar and not barHidden then
		f:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
		f:SetPoint("TOPRIGHT", win, "TOPRIGHT", 0, 0)
		f:SetPoint("BOTTOM", bar, "TOP", 0, 0)
	else
		f:SetAllPoints(win)
	end
end

-- binds the active skin's material to the backdrop and shows it, or hides it (Glass 0, no living skin)
paintGlass = function(h)
	local def = h.on and skinDef(h.skinId) or nil
	local g = def and glassPercent() or 0
	if not def or g <= 0 then
		h.glassOn = false
		if h.glassFrame then h.glassFrame:Hide() end
		bindBeds(h, false)
		return
	end
	ensureGlass(h)
	local win = h.host
	local lvl = type(win.GetFrameLevel) == "function" and (win:GetFrameLevel() or 1) or 1
	if type(h.glassFrame.SetFrameLevel) == "function" then h.glassFrame:SetFrameLevel(lvl + 1) end
	placeGlass(h)
	local light = def.isLight == true
	local br, bg, bb = tokenRGB("black", light and 0.93 or 0.04, light and 0.94 or 0.04, light and 0.96 or 0.09)
	local tr, tg, tb = tokenRGB("nightTop", light and 0.97 or 0.08, light and 0.97 or 0.07, light and 0.99 or 0.16)
	applyGradV(h.glassBase, h.glassC0, h.glassC1, br, bg, bb, 1, tr, tg, tb, 1)
	h.glassBase:Show()
	local layerDefs = type(def.materialLayers) == "table" and #def.materialLayers > 0 and def.materialLayers or nil
	local mult = light and GLASS_LAYER.light or GLASS_LAYER.dark
	h.glassDefs = layerDefs
	h.glassStillKey = nil
	for k = 1, LAYER_COUNT do
		local lt, L = h.glassLayers[k], layerDefs and layerDefs[k]
		if L and type(L.tex) == "string" and L.tex ~= "" then
			local lpath = L.tex:find("\\") and L.tex or (SKIN_DIR .. L.tex)
			local lblend = L.blend or (light and "MOD" or "ADD")
			if h.glassBound[k] ~= lpath or h.glassBlend[k] ~= lblend then
				safeSetTexture(lt, lpath, lblend, "REPEAT", "REPEAT")
				h.glassBound[k], h.glassBlend[k] = lpath, lblend
			end
			lt:SetTexCoord(0, L.scaleU or 1, 0, L.scaleV or 1)
			setVC(lt, 1, 1, 1, 1)
			setA(lt, min(1, (L.alpha or 0.35) * mult))
			lt:Show()
		else
			lt:Hide()
		end
	end
	h.glassFrame:Show()
	h.glassOn = true
	bindBeds(h, true, light, mult)
	paintBeds(h, nil)
end

-- the layers' drift (zero-GC; t == nil: the still frame, set once)
paintGlassLayers = function(h, t)
	if not (h.on and h.glassOn and h.glassDefs) then return end
	if not h.glassPlaced and h.glassFrame then placeGlass(h) end
	local defs = h.glassDefs
	if t == nil or isLayersBlocked() then
		paintBeds(h, nil)
		if h.glassStillKey == 1 then return end
		h.glassStillKey = 1
		for k = 1, LAYER_COUNT do
			local L = defs[k]
			if L then h.glassLayers[k]:SetTexCoord(0, L.scaleU or 1, 0, L.scaleV or 1) end
		end
		return
	end
	h.glassStillKey = nil
	for k = 1, LAYER_COUNT do
		local L = defs[k]
		if L then
			local u = (t * (L.dirU or 0)) % 1
			local v = (t * (L.dirV or 0)) % 1
			h.glassLayers[k]:SetTexCoord(u, u + (L.scaleU or 1), v, v + (L.scaleV or 1))
		end
	end
	paintBeds(h, t)
end

-- the Glass setting changed: the backdrop shows, hides or keeps its look
if type(W.Listen) == "function" then
	W.Listen("SETTINGS", function(key)
		if key ~= "glass" then return end
		local hd = M.phoneArt
		if hd and hd.on then
			paintGlass(hd)
			paintGlassLayers(hd, nil)
		end
	end)
end

---------------------------------------------------------------------------
-- 13. 4x4 Ambient skin flipbook FX (shared zero-GC OnUpdate driver)
---------------------------------------------------------------------------

local function resolveFlipbookTex(skinId)
	local id = type(skinId) == "string" and skinId or activeSkinId()
	if not id or not isLivingSkinId(id) then return nil end
	local skins = T and T.Skins
	if type(skins) == "table" and type(skins.Get) == "function" then
		local ok, def = pcall(skins.Get, id)
		if ok and type(def) == "table" and type(def.fxSheet) == "string" and def.fxSheet ~= "" then
			return def.fxSheet:find("\\") and def.fxSheet or (SKIN_DIR .. def.fxSheet)
		end
	end
	local low = id:lower():gsub("%-", "_"):gsub("_cb$", "")
	return SKIN_DIR .. "fx_" .. low .. "_sheet"
end

function FlipbookProto:SetSkin(skinId, opts)
	opts = opts or {}
	self.skinLocked = (skinId ~= nil or opts.tex ~= nil)
	self.skinId = skinId or activeSkinId()
	local texPath = opts.tex or resolveFlipbookTex(skinId)
	if not texPath then
		self.boundTex = nil
		flipHide(self)
		deactivate(self)
		return
	end
	if self.boundTex ~= texPath then
		local blend = opts.blend or self.blend or "ADD"
		safeSetTexture(self.tex, texPath, blend)
		if self.tex2 then safeSetTexture(self.tex2, texPath, blend) end
		self.additive = (blend == "ADD")
		self.boundTex = texPath
		flipRewind(self)
	end
	if self.activeOn and not (self.respectIntensity and isFlipbookBlocked()) and not blocked() and isVisible(self.holder or self.host) then
		flipShow(self)
		activate(self)
	else
		flipHide(self)
		deactivate(self)
	end
end

function FlipbookProto:Start()
	self.activeOn = true
	if not self.boundTex or blocked() or (self.respectIntensity and isFlipbookBlocked()) then
		flipHide(self)
		deactivate(self)
		return
	end
	if isVisible(self.holder or self.host) then
		flipShow(self)
		activate(self)
	end
end

function FlipbookProto:Refresh()
	if not self.skinLocked and self.loop then
		self:SetSkin(nil)
		self.skinLocked = false
		return
	end
	if not self.activeOn or not self.boundTex or blocked() or (self.respectIntensity and isFlipbookBlocked()) then
		flipHide(self)
		deactivate(self)
	elseif isVisible(self.holder or self.host) then
		flipShow(self)
		activate(self)
	end
end

function FlipbookProto:onHostShow()
	if self.activeOn and self.boundTex and not blocked() and not (self.respectIntensity and isFlipbookBlocked()) then
		flipShow(self)
		activate(self)
	else
		flipHide(self)
	end
end

function FlipbookProto:onHostHide()
	flipHide(self)
end

function M.AttachFlipbook(frame, opts)
	if not frame then return nil end
	if frame.wuberFlipbook then
		if opts and (opts.skin or opts.tex) then
			frame.wuberFlipbook:SetSkin(opts.skin, opts)
		end
		return frame.wuberFlipbook
	end
	opts = opts or {}

	local holder = CreateFrame("Frame", nil, frame)
	holder:SetAllPoints(frame)
	if type(holder.EnableMouse) == "function" then pcall(holder.EnableMouse, holder, false) end
	local baseLvl = type(frame.GetFrameLevel) == "function" and (frame:GetFrameLevel() or 1) or 1
	if type(holder.SetFrameLevel) == "function" then holder:SetFrameLevel(baseLvl) end
	safeSetClips(holder)

	local tex = holder:CreateTexture(nil, "BACKGROUND", nil, opts.sublevel or -3)
	tex:SetAllPoints(holder)
	tex:Hide()

	local h = setmetatable({
		kind = "flipbook",
		host = frame,
		holder = holder,
		tex = tex,
		boundTex = nil,
		blend = opts.blend or "ADD",
		skinId = opts.skin or activeSkinId(),
		skinLocked = (opts.skin ~= nil or opts.tex ~= nil),
		loop = opts.loop ~= false,
		respectIntensity = opts.respectIntensity ~= false,
		frames = opts.frames or 16,
		fps = opts.fps or 12,
		duration = min(MAX_MOMENT_SEC, opts.duration or 1.2),
		alpha = opts.alpha or 0.55,
		elapsed = 0,
		lastFrame = -1,
		onDone = opts.onDone,
		activeOn = opts.start ~= false,
		active = false,
		activeIdx = 0,
	}, FlipbookProto)
	flipTwin(h, "BACKGROUND", opts.sublevel or -3)
	hookHostVisibility(h, holder)

	frame.wuberFlipbook = h
	registry[h] = true
	h:SetSkin(opts.skin, opts)
	return h
end

---------------------------------------------------------------------------
-- 12e. The living theme inside the glass of version 3
--   g = M.LivingGlass(host, opts): the three drifting pictures of a living theme (its skin's materialLayers) on a window's
--   glass of any size, cut to the glass's round corners. host: the frame that draws the glass; the pictures are its own (layer
--   opts.layer "BORDER", sublevels opts.sub 1 and the two above), so the host puts its fill under them and its shades over them.
--   Once per host: the same handle comes back, and takes over the options given this time (what is not given stays). In an
--   ordinary theme nothing is made and nothing is drawn.
--     opts.corner  the glass's corner while it covers the whole host (it then follows the host's size by itself)
--     opts.strength  how strong the layers are, times each layer's own alpha. Unless given: 0.85, in a light theme 0.80. The
--                    look table's sum for readable words over the glass counts with the same (its "win.living")
--     opts.from    the frame g:Shape measures from, when the glass does not begin where the host does: a window the player put
--                    between two pixels has its glass beside itself, by less than one (UI.Phone, Glass.Settle)
--   g:Shape(x, y, w, h, R): the glass is that box, from the top left of opts.from or the host, with that corner; for a glass that
--                    reaches a pixel under its frame. Rounded to whole screen pixels, and again when the window, the interface or the screen
--                    gets another size. Called without numbers it covers the host again.
--   Every layer is seven pieces: four corner squares, each cut by a round mask (one set of masks for all layers), and three plain
--   strips. No frame of its own takes the mouse; nothing is scaled.
--   Effects Full: it drifts in every frame. Calm: slower, and a layer is laid again only when it has moved half a unit, which
--   no eye can tell from every frame. Off, Reduce motion, in a fight: it stands where it is. Hidden: no script runs, and a theme
--   picked meanwhile is loaded when the window is next seen. While it drifts it makes nothing. T.MayMove says which of these it
--   is; until that is there, Effects Light keeps the layers still, as in 2.9.
--   Until the restart that brings the new pictures (T.HasArt) it draws 2.9's own, as strong as 2.9 shows them.
---------------------------------------------------------------------------
do
	local V3 = (T.MEDIA or "") .. "v3\\"
	local UNITS = 520 -- one picture is this wide, at scale 1
	local FULL, CALM, CALM_STEP = 0.6, 0.35, 0.5 -- shares of the skin's own speed; units
	local PIECES = 7
	local START = { 0.10, 0.35, 0.62, 0.20, 0.45, 0.05 } -- where each layer starts (u, v): a picture that is good standing still

	local LivingProto = {}
	LivingProto.__index = LivingProto

	local function newArt()
		if type(T.ART) == "table" and type(T.HasArt) == "function" and T.HasArt() == true then return T.ART end
		return nil
	end
	local function mayDrift(h)
		if blocked() then return "off" end
		if type(T.MayMove) == "function" then
			local ok, v = pcall(T.MayMove, h.host)
			if ok and (v == "full" or v == "calm" or v == "off") then return v end
		end
		return isLayersBlocked() and "off" or "full"
	end
	-- screen pixels in one unit of the host
	local function pixelsOf(host)
		local tall
		if type(GetPhysicalScreenSize) == "function" then
			local _, high = GetPhysicalScreenSize()
			tall = W.Num(high)
		end
		local ok, s = pcall(host.GetEffectiveScale, host)
		s = (ok and W.Num(s) or 1) * (tall and tall > 0 and tall or 768) / 768
		return s > 0 and s or 1
	end

	local show -- (below)
	local function lay(h, k)
		local u, v = h.u[k], h.v[k]
		local ps, at = h.pieces[k], h.span[k]
		for i = 1, h.used do
			local q = i * 4
			ps[i]:SetTexCoord(u + at[q - 3], u + at[q - 2], v + at[q - 1], v + at[q])
		end
	end

	-- where the seven pieces stand, in whole screen pixels; the pieces of no size (a glass as round as it is high) come last
	local function shape(h)
		local host = h.host
		local from = h.box[3] and h.from or host
		local px = pixelsOf(host)
		h.px = px
		local function snap(n) return floor(n * px + 0.5) / px end
		local x, y, w, tall, R = 0, 0, host:GetWidth(), host:GetHeight(), h.corner
		local box = h.box
		if box[3] then x, y, w, tall, R = box[1], box[2], box[3], box[4], box[5] end
		local l, t, r, b = snap(x), snap(y), snap(x + w), snap(y + tall)
		w, tall = max(0, r - l), max(0, b - t)
		R = max(0, min(floor(R * px + 0.5), floor(min(w, tall) * px / 2 + 0.01))) / px
		local A = newArt()
		local n = 0
		local function put(x0, y0, x1, y1, cx, cy)
			if x1 - x0 < 0.001 or y1 - y0 < 0.001 then return end
			n = n + 1
			local mask = h.masks[n] -- (the corners come first, or there are none)
			if cx then
				-- the round mask nearest above this size; its square is that much larger than the disc on it
				local file, more = T.MEDIA .. "circle", 1
				if A and type(A.disc) == "table" then
					local best = 1
					for i = 1, #A.disc, 2 do
						if A.disc[i] >= 2 * R * px * 0.88 then best = i end
					end
					file, more = V3 .. "disc_" .. A.disc[best], A.disc[best + 1] / A.disc[best]
				end
				if mask.wuberFile ~= file then
					mask.wuberFile = file
					safeSetTexture(mask, file, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				end
				mask:SetSize(2 * R * more, 2 * R * more)
				mask:ClearAllPoints()
				mask:SetPoint("CENTER", from, "TOPLEFT", cx, -cy)
			end
			for k = 1, LAYER_COUNT do
				local p, L = h.pieces[k][n], h.defs[k]
				p:ClearAllPoints()
				p:SetPoint("TOPLEFT", from, "TOPLEFT", x0, -y0)
				p:SetSize(x1 - x0, y1 - y0)
				if L then
					local su, sv, at, q = (L.scaleU or 1) / UNITS, (L.scaleV or 1) / UNITS, h.span[k], n * 4
					at[q - 3], at[q - 2], at[q - 1], at[q] = (x0 - l) * su, (x1 - l) * su, (y0 - t) * sv, (y1 - t) * sv
				end
			end
		end
		if R > 0 then
			put(l, t, l + R, t + R, l + R, t + R)
			put(r - R, t, r, t + R, r - R, t + R)
			put(l, b - R, l + R, b, l + R, b - R)
			put(r - R, b - R, r, b, r - R, b - R)
		end
		h.cornered = n == 4
		put(l + R, t, r - R, t + R)
		put(l, t + R, r, b - R)
		put(l + R, b - R, r - R, b)
		h.used = n
		-- (without corners the plain strips use the first pieces: those go without their masks)
		for i = 1, 4 do
			if h.masked[i] ~= h.cornered then
				h.masked[i] = h.cornered
				for k = 1, LAYER_COUNT do
					local p = h.pieces[k][i]
					if h.cornered then p:AddMaskTexture(h.masks[i]) else p:RemoveMaskTexture(h.masks[i]) end
				end
			end
		end
	end

	local function free(t) -- what glides must not jump from pixel to pixel, nor a mask beside the edge it cuts
		if type(t.SetSnapToPixelGrid) == "function" then t:SetSnapToPixelGrid(false) end
		if type(t.SetTexelSnappingBias) == "function" then t:SetTexelSnappingBias(0) end
		return t
	end
	-- The window or a frame round it is scaled, or the screen changes: a unit has another number of pixels. The game tells no
	-- frame of it, so the scale of every frame round the glass is listened to, and nothing has to look again and again.
	local function sizeChanged()
		for h in pairs(registry) do
			if h.kind == "livingglass" and h.on and isVisible(h.watch) and abs(pixelsOf(h.host) - h.px) > 0.0001 then
				shape(h)
				show(h)
			end
		end
	end
	local function safeSizeChanged() W.Safe("living glass", sizeChanged) end
	local listened = setmetatable({}, { __mode = "k" })
	local function listenToScale(frame)
		while type(frame) == "table" do
			if not listened[frame] and type(frame.SetScale) == "function" and type(hooksecurefunc) == "function" then
				listened[frame] = true
				hooksecurefunc(frame, "SetScale", safeSizeChanged)
			end
			frame = type(frame.GetParent) == "function" and frame:GetParent() or nil
		end
	end
	if type(W.On) == "function" then
		W.On("UI_SCALE_CHANGED", safeSizeChanged)
		W.On("DISPLAY_SIZE_CHANGED", safeSizeChanged)
	end

	local function build(h) -- the first time a living theme is seen
		local host = h.host
		listenToScale(host)
		h.pieces, h.masks, h.masked = {}, {}, {}
		for i = 1, 4 do h.masks[i] = free(host:CreateMaskTexture()) end
		for k = 1, LAYER_COUNT do
			local ps = {}
			for i = 1, PIECES do
				local t = free(host:CreateTexture(nil, h.layer, nil, h.sub + k - 1))
				t:Hide()
				t.wuberGlass = true -- (a drifting Glass layer: tests/theme/living_contrast_test.lua judges its worst moment)
				ps[i] = t
			end
			h.pieces[k] = ps
		end
	end

	-- the pictures, their colours and speeds for the theme of now
	local function dress(h, id, def)
		local A = newArt()
		local light = def.isLight == true
		h.defs = def.materialLayers
		for k = 1, LAYER_COUNT do
			local L = h.defs[k]
			local at = L and A and type(A.layer) == "table" and A.layer[id .. "_" .. k] or nil
			local path, blend, r, g, b, a
			if at then
				path, blend, r, g, b = V3 .. at[1], "BLEND", at[2], at[3], at[4]
				a = (L.alpha or 0.35) * (h.strength or light and 0.80 or 0.85)
			elseif L then
				path, blend, r, g, b = L.tex:find("\\") and L.tex or SKIN_DIR .. L.tex, L.blend or light and "MOD" or "ADD", 1, 1, 1
				a = (L.alpha or 0.35) * (light and GLASS_LAYER.light or GLASS_LAYER.dark)
			end
			h.path[k] = path
			for i = 1, PIECES do
				local p = h.pieces[k][i]
				if L then
					if p.wuberFile ~= path or p.wuberBlend ~= blend then
						p.wuberFile, p.wuberBlend = path, blend
						safeSetTexture(p, path, blend, "REPEAT", "REPEAT")
					end
					p:SetVertexColor(r, g, b, 1)
					p:SetAlpha(min(1, a))
				end
			end
		end
	end

	function show(h)
		for k = 1, LAYER_COUNT do
			local on = h.on and h.defs[k] ~= nil
			for i = 1, PIECES do h.pieces[k][i]:SetShown(on and i <= h.used) end
			if on then lay(h, k) end
		end
	end

	-- drifts or stands, as it may now
	local function pace(h)
		local how = h.on and mayDrift(h) or "off"
		h.how = how
		if how == "off" then return deactivate(h) end
		local rate, step = how == "full" and FULL or CALM, how == "full" and 0 or CALM_STEP
		for k = 1, LAYER_COUNT do
			local L = h.defs[k]
			local du, dv = L and (L.dirU or 0) * rate or 0, L and (L.dirV or 0) * rate or 0
			h.du[k], h.dv[k], h.owed[k] = du, dv, 0
			-- how long until it has moved one step
			local fast = L and max(abs(du) / (L.scaleU or 1), abs(dv) / (L.scaleV or 1)) * UNITS or 0
			h.wait[k] = fast > 0 and step / fast or 1e9
		end
		activate(h)
	end

	stepDispatch.livingglass = function(h, elapsed)
		local owed, wait = h.owed, h.wait
		for k = 1, LAYER_COUNT do
			local gone = owed[k] + elapsed
			if gone < wait[k] then
				owed[k] = gone
			else
				owed[k] = 0
				h.u[k] = (h.u[k] + gone * h.du[k]) % 1
				h.v[k] = (h.v[k] + gone * h.dv[k]) % 1
				lay(h, k)
			end
		end
		return true
	end

	-- A look at the theme, the size of a pixel and whether it may move. Hidden, only a note that it has to be done.
	function LivingProto:Refresh()
		if not isVisible(self.watch) then
			deactivate(self)
			return
		end
		local id = activeSkinId()
		local def = phoneSkin(id)
		if def and (type(def.materialLayers) ~= "table" or #def.materialLayers == 0) then def = nil end
		if not def then
			self.on, self.id = false, nil
			deactivate(self)
			if self.pieces then show(self) end
			return
		end
		if not self.pieces then build(self) end
		self.on, self.id = true, id
		dress(self, id, def)
		shape(self)
		show(self)
		pace(self)
	end
	function LivingProto:Shape(x, y, w, h, R)
		local box = self.box
		x, y, w, h = W.Num(x), W.Num(y), W.Num(w), W.Num(h)
		if x and y and w and h then
			box[1], box[2], box[3], box[4], box[5] = x, y, w, h, max(0, W.Num(R) or self.corner)
		else
			box[3] = nil
			if W.Num(R) then self.corner = max(0, R) end
		end
		if self.on and isVisible(self.watch) then
			shape(self)
			show(self)
		end
		return self
	end
	function LivingProto:onHostShow() self:Refresh() end

	-- The options that are given; true when one is another than before.
	local function take(h, opts)
		local corner, strength = max(0, W.Num(opts.corner) or h.corner), W.Num(opts.strength) or h.strength
		local layer, sub = type(opts.layer) == "string" and opts.layer or h.layer, W.Num(opts.sub) or h.sub
		local from = type(opts.from) == "table" and opts.from or h.from
		local moved = layer ~= h.layer or sub ~= h.sub
		if not moved and corner == h.corner and strength == h.strength and from == h.from then return false end
		h.corner, h.strength, h.layer, h.sub, h.from = corner, strength, layer, sub, from
		if moved and h.pieces then
			for k = 1, LAYER_COUNT do
				for i = 1, PIECES do h.pieces[k][i]:SetDrawLayer(layer, sub + k - 1) end
			end
		end
		return true
	end

	function M.LivingGlass(host, opts)
		if not host or type(host.CreateTexture) ~= "function" then return nil end
		opts = type(opts) == "table" and opts or nil
		local made = host.wuberLivingGlass
		if made then
			if opts and take(made, opts) then made:Refresh() end
			return made
		end
		local watch = CreateFrame("Frame", nil, host) -- (draws nothing: it says when the host is seen)
		watch:SetAllPoints(host)
		if type(watch.EnableMouse) == "function" then pcall(watch.EnableMouse, watch, false) end
		local h = setmetatable({
			kind = "livingglass",
			host = host,
			watch = watch,
			layer = "BORDER",
			sub = 1,
			corner = 0,
			box = {},
			used = 0,
			u = { START[1], START[3], START[5] },
			v = { START[2], START[4], START[6] },
			du = { 0, 0, 0 },
			dv = { 0, 0, 0 },
			owed = { 0, 0, 0 },
			wait = { 0, 0, 0 },
			span = { {}, {}, {} },
			path = {},
			on = false,
			active = false,
			activeIdx = 0,
		}, LivingProto)
		if opts then take(h, opts) end
		hookHostVisibility(h, watch)
		pcall(host.HookScript, host, "OnSizeChanged", function()
			if not h.box[3] and h.on and isVisible(watch) then
				shape(h)
				show(h)
			end
		end)
		host.wuberLivingGlass = h
		registry[h] = true
		h:Refresh()
		return h
	end
end

---------------------------------------------------------------------------
-- Lifecycle, theme sync, combat & Reduce Motion handling
---------------------------------------------------------------------------

function M.StopAll()
	if activeCount == 0 and burstUsed == 0 and next(registry) == nil and not driverShown then return end
	local finishing
	for i = 1, activeCount do
		local h = activeList[i]
		if h then
			if (h.kind == "flash" or h.kind == "ring" or h.kind == "shine" or h.kind == "flipbook") and h.tex then
				h.tex:Hide()
				if h.tex2 then h.tex2:Hide() end
			elseif (h.kind == "spring" and h.host and h.host.wuberSpring == h)
				or (h.kind == "count" and h.fs and h.fs.wuberCountUp == h) then
				finishing = finishing or {}
				finishing[#finishing + 1] = h
			end
			h.active = false
			h.activeIdx = 0
		end
		activeList[i] = nil
	end
	activeCount = 0
	if finishing then
		for i = 1, #finishing do
			local h = finishing[i]
			if h.kind == "spring" and h.host and h.host.wuberSpring == h then
				springFinish(h)
			elseif h.kind == "count" and h.fs and h.fs.wuberCountUp == h then
				countFinish(h)
			end
		end
	end
	for i = 1, MAX_BURST do
		local p = burstPool[i]
		if p and p.alive then
			p.alive = false
			p.tex:Hide()
		end
	end
	burstUsed = 0
	if burstHost then burstHost:Hide() end
	for h in pairs(registry) do
		if h.kind == "liquid" then
			h.progress = h.target
			liquidApply(h)
		elseif h.kind == "cta" then
			ctaStill(h)
		elseif h.kind == "swirl" then
			swirlStill(h)
		elseif h.kind == "material" then
			materialStill(h)
		elseif h.kind == "border" then
			borderStill(h)
		elseif h.kind == "flipbook" then
			flipHide(h)
		elseif h.kind == "tabUnderline" then
			h.curX = h.targetX
			h.curW = h.targetW
			if h.initialized then tabApply(h) end
		elseif h.kind == "count" then
			countWrite(h, h.toVal)
		elseif h.kind == "shimmer" then
			h.tex:Hide()
			h.shown = false
		elseif h.kind == "phoneart" then
			-- (a theme change while still: the painted phone follows the theme, still)
			pcall(h.Refresh, h)
		end
	end
	syncDriver()
end

-- the handles whose Refresh is safe while still (they only rebind the skin's art and draw it still when blocked)
local STILL_REBIND = { material = true, frame9 = true, flipbook = true, phoneart = true, livingglass = true }

function M.Refresh()
	if activeCount == 0 and burstUsed == 0 and next(registry) == nil then return end
	if blocked() then
		M.StopAll()
		-- (a skin picked while Reduce motion or particles Off is on: its art is bound and shown still, not left on
		-- the old skin's)
		for h in pairs(registry) do
			if STILL_REBIND[h.kind] and type(h.Refresh) == "function" then pcall(h.Refresh, h) end
		end
		syncDriver()
		return
	end
	for h in pairs(registry) do
		if type(h.Refresh) == "function" then
			pcall(h.Refresh, h)
		end
	end
	syncDriver()
end

function M.Stats()
	local regCount = 0
	for _ in pairs(registry) do regCount = regCount + 1 end
	return {
		active = activeCount,
		driverShown = driverShown,
		inCombat = inCombat(),
		reduceMotion = isReduced(),
		burstUsed = burstUsed,
		burstPool = MAX_BURST,
		registered = regCount,
	}
end

if type(W.On) == "function" then
	W.On("PLAYER_REGEN_DISABLED", function()
		combatFlag = true
		M.StopAll()
	end)
	W.On("PLAYER_REGEN_ENABLED", function()
		combatFlag = false
		M.Refresh()
	end)
end

if type(W.Listen) == "function" then
	W.Listen("SETTINGS", function(key)
		if key == "reduceMotion" or key == "fx" or key == "particleIntensity" or key == "colorblind" or key == "theme" or key == nil then
			M.Refresh()
		end
	end)
end

if type(W.OnLogin) == "function" then
	W.OnLogin(function()
		if type(T.OnTheme) == "function" then
			T.OnTheme(M, function()
				M.Refresh()
			end)
		end
	end)
end
