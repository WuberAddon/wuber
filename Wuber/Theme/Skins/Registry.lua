-- Module: Theme.Skins.Registry
-- Purpose: registry of Living Skins (metadata, colourblind-safe overrides, motion/particle hints)
--   integrated with W.Theme (T.THEMES, T.ApplyTheme, T.SetTheme) without altering T.THEME_ORDER.
-- API: T.Skins, T.Skins.ORDER, T.Skins.MAP, T.Skins.MEDIA, T.Skins.PENDING, T.Skins.Register, T.Skins.Flush, T.Skins.Get,
--   T.Skins.List, T.Skins.Order, T.Skins.Active, T.Skins.Set, T.Skins.Apply, T.Skins.IsColorblind,
--   T.Skins.SetColorblind, T.Skins.ResolveColors, T.Skins.ParticleStyle, T.Skins.MotionStyle,
--   T.Skins.MaterialStyle, T.Skins.Media
-- Internals: hex, shift, clamp01, buildPalette, ensure (one skin built on its first use; T.THEMES looks skins up through it)
-- Uses: Theme.Tokens
-- Later: (none)
-- Events: fires THEME, SETTINGS (on SetColorblind)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
local Mod = W.Module("Theme.Skins.Registry", { "Theme.Tokens" })

local T = W.Theme
local hex = T.Hex

local S = {}
S.MEDIA = T.MEDIA .. "skins\\"
S.ORDER = {}
S.MAP = {}
S.PENDING = {}
local listed = {} -- ids already in S.ORDER

local function clamp01(v)
	if v < 0 then return 0 end
	if v > 1 then return 1 end
	return v
end

local function shift(col, delta)
	return {
		clamp01((col[1] or 0) + delta),
		clamp01((col[2] or 0) + delta),
		clamp01((col[3] or 0) + delta),
		col[4] or 1,
	}
end

local function copyCol(col)
	return { col[1] or 0, col[2] or 0, col[3] or 0, col[4] or 1 }
end

local function buildPalette(raw, isLight)
	local bg = hex(raw.bg)
	local nightTop = hex(raw.nightTop)
	local panel = hex(raw.panel)
	local card = hex(raw.card)
	local hover = hex(raw.hover)
	local line = hex(raw.line)
	local text = hex(raw.text)
	local ink = hex(raw.ink)
	local muted = hex(raw.muted)
	local accent = hex(raw.accent)
	local gold = hex(raw.gold)
	local amber = hex(raw.amber)
	local red = hex(raw.red)
	local border = hex(raw.border)
	local glow = hex(raw.glow)
	local particle = hex(raw.particle)
	return {
		black = bg,
		nightTop = nightTop,
		panel = panel,
		card = card,
		hover = hover,
		line = line,
		raised = copyCol(hover),
		well = shift(bg, isLight and 0.02 or -0.02),
		white = text,
		ink = ink,
		muted = muted,
		accent = accent,
		glow = glow,
		magenta = copyCol(accent),
		teal = isLight and hex("08685F") or hex("33E0CC"),
		gold = gold,
		goldLight = isLight and shift(gold, -0.02) or shift(gold, 0.08),
		goldPress = shift(gold, -0.10),
		goldDeep = isLight and shift(gold, -0.12) or shift(gold, -0.22),
		amber = amber,
		off = shift(muted, isLight and 0.04 or -0.10),
		offText = shift(muted, isLight and 0.06 or -0.08),
		red = red,
		shadow = hex("000000", isLight and 0.25 or 0.65),
		border = border,
		particle = particle,
	}
end

local function buildCB(raw)
	if type(raw) ~= "table" then return nil end
	local out = {}
	for k, v in pairs(raw) do
		if type(v) == "string" then
			out[k] = hex(v)
		end
	end
	return out
end

local function buildLiquid(raw)
	if type(raw) ~= "table" then return nil end
	local out = {}
	for k, v in pairs(raw) do
		if type(v) == "string" then
			out[k] = hex(v)
		end
	end
	return out
end

-- lazy: built on its first use (S.Get, a T.THEMES lookup); S.Flush then puts it in S.ORDER in its declared place
function S.Register(def, lazy)
	if type(def) ~= "table" or type(def.id) ~= "string" or type(def.hex) ~= "table" then
		error("Theme.Skins.Register: invalid skin definition", 2)
	end
	local isLight = def.isLight == true
	local c = buildPalette(def.hex, isLight)
	local cb = buildCB(def.cb)
	local liquid = buildLiquid(def.liquid)
	local entry = {
		id = def.id,
		name = def.name or def.id,
		desc = def.desc or "",
		isSkin = true,
		isLight = isLight,
		badge = def.badge,
		particleKind = def.particleKind or "motes",
		materialTex = def.materialTex or "mat_arcane_plasma",
		materialLayers = def.materialLayers,
		frameTex = def.frameTex or ("frame_" .. def.id),
		fxSheet = def.fxSheet or ("fx_" .. def.id .. "_sheet"),
		materialAnim = def.materialAnim or "swirl",
		materialAlpha = def.materialAlpha or (isLight and 0.58 or 0.70),
		borderMode = def.borderMode or "runner",
		borderSpeed = def.borderSpeed or 1.0,
		particles = def.particles,
		liquid = liquid,
		hex = def.hex,
		c = c,
		cb = cb,
	}
	if not lazy and not listed[def.id] then
		S.ORDER[#S.ORDER + 1] = def.id
		listed[def.id] = true
	end
	S.MAP[def.id] = entry
	if type(T.THEMES) == "table" then
		T.THEMES[def.id] = entry
	end
	return entry
end

local function resolvePending(item)
	if type(item) ~= "table" then return nil end
	if type(item.build) == "function" then
		local ok, def = pcall(item.build)
		item.build = nil
		item.built = true
		return ok and type(def) == "table" and def or nil
	end
	return item
end

-- (2.9.0) Every skin at once: only for the lists (the theme picker, /wuber theme). A login on any look builds no
-- skin it does not show: the nine palettes cost about 80 KB, so each is built on its first use (ensure, below).
function S.Flush()
	local pending = S.PENDING
	if not pending or #pending == 0 then return end
	S.PENDING = {}
	for i = 1, #pending do
		local item = pending[i]
		if type(item) == "table" and type(item.id) == "string" then
			if S.MAP[item.id] and (type(item.build) == "function" or item.built or S.MAP[item.id].hex == item.hex) then -- built early by ensure: now in its place in the list
				if not listed[item.id] then
					S.ORDER[#S.ORDER + 1] = item.id
					listed[item.id] = true
				end
			else
				local def = resolvePending(item)
				if def and type(def.id) == "string" and type(def.hex) == "table" then
					S.Register(def)
				end
			end
		end
	end
end

-- one skin, built the first time something asks for it (nil for a look that is not a skin, such as classic)
local function ensure(id)
	if type(id) ~= "string" then return nil end
	local e = S.MAP[id]
	if e then return e end
	local pending = S.PENDING
	for i = 1, #pending do
		local item = pending[i]
		if type(item) == "table" and item.id == id then
			local def = resolvePending(item)
			if def and type(def.hex) == "table" then return S.Register(def, true) end
		end
	end
	return nil
end

-- T.THEMES[id] builds a skin on its first lookup (and finds it again after a language change refills the table)
-- (T.THEMES is W.LWords' plain table: no metatable of its own)
if type(T.THEMES) == "table" then
	setmetatable(T.THEMES, { __index = function(t, k)
		local e = ensure(k)
		if e then t[k] = e end -- (no __newindex: a plain store)
		return e
	end })
end

function S.Get(id)
	return ensure(id)
end

function S.List()
	S.Flush()
	local out = {}
	for i = 1, #S.ORDER do
		out[i] = S.MAP[S.ORDER[i]]
	end
	return out
end

function S.Order()
	S.Flush()
	local out = {}
	for i = 1, #S.ORDER do
		out[i] = S.ORDER[i]
	end
	return out
end

function S.IsColorblind()
	local db = W.db
	return type(db) == "table" and db.colorblind == true
end

function S.SetColorblind(on)
	on = on and true or false
	local db = W.db
	if type(db) == "table" then
		db.colorblind = on
	end
	if type(T.ApplyTheme) == "function" then
		T.ApplyTheme(T.activeTheme or T.DEFAULT_THEME, true)
	end
	if W.Fire then
		W.Fire("THEME", T.activeTheme or T.DEFAULT_THEME)
		W.Fire("SETTINGS", "colorblind")
	end
	return on
end

local DEFAULT_CB_DARK = {
	amber = hex("E69F00"),
	red = hex("FF780E"),
}
local DEFAULT_CB_LIGHT = {
	amber = hex("945900"),
	red = hex("B04400"),
}

function S.ResolveColors(id, cb)
	local th = type(T.THEMES) == "table" and T.THEMES[id] or nil
	if not th or type(th.c) ~= "table" then return nil end
	local out = {}
	for k, col in pairs(th.c) do
		out[k] = copyCol(col)
	end
	if cb == nil then cb = S.IsColorblind() end
	if cb then
		-- (3.0.0) T.IsLight, not th.isLight: Daylight, Parchment and Rose do not say it themselves and got the dark themes' pale orange
		local over = th.cb or (T.IsLight(id) and DEFAULT_CB_LIGHT or DEFAULT_CB_DARK)
		for k, col in pairs(over) do
			out[k] = copyCol(col)
		end
		if out.red then out.helperRed = copyCol(out.red) end
		if out.amber then out.helperAmber = copyCol(out.amber) end
	end
	return out
end

function S.Active()
	return ensure(T.activeTheme)
end

function S.Apply(id, force)
	return T.ApplyTheme(id, force)
end

function S.Set(id)
	return T.SetTheme(id)
end

function S.ParticleStyle(id)
	local skin = ensure(id or T.activeTheme) or ensure("arcane_plasma")
	local c = S.ResolveColors(skin and skin.id or T.activeTheme) or T.C
	local p = skin and skin.particles or nil
	local fxSheet = skin and skin.fxSheet or "fx_arcane_plasma_sheet"
	return {
		kind = (p and p.kind) or (skin and skin.particleKind) or "motes",
		fxSheet = fxSheet,
		fxSheetPath = S.MEDIA .. fxSheet,
		color = c.particle or c.glow or c.accent,
		accent = c.accent,
		glow = c.glow,
		gold = c.gold,
		isLight = skin and skin.isLight or false,
		mediumCount = p and p.mediumCount or 32,
		highCount = p and p.highCount or 64,
		sizeMin = p and p.sizeMin or 11,
		sizeMax = p and p.sizeMax or 22,
		alphaMin = p and p.alphaMin or 0.44,
		alphaMax = p and p.alphaMax or 0.88,
		speedScale = p and p.speedScale or 1.2,
		burstCount = p and p.burstCount or 28,
	}
end

function S.MotionStyle(id)
	local skin = ensure(id or T.activeTheme) or ensure("arcane_plasma")
	local c = S.ResolveColors(skin and skin.id or T.activeTheme) or T.C
	local cb = S.IsColorblind()
	local liq = skin and skin.liquid or nil
	local lTop = (cb and liq and liq.cbTop) or (liq and liq.top) or c.glow or c.accent
	local lBot = (cb and liq and liq.cbBottom) or (liq and liq.bottom) or c.accent
	local lWave = (cb and liq and liq.cbWave) or (liq and liq.wave) or c.glow or c.gold
	local ctaPulse = (cb and liq and liq.cbCtaPulse) or (liq and liq.ctaPulse) or c.glow or c.accent
	local ctaSweep = (cb and liq and liq.cbCtaSweep) or (liq and liq.ctaSweep) or c.gold or c.glow
	local matTex = skin and skin.materialTex or "mat_arcane_plasma"
	local frameTex = skin and skin.frameTex or "frame_arcane_plasma"
	local fxSheet = skin and skin.fxSheet or "fx_arcane_plasma_sheet"
	return {
		border = c.border or c.line,
		borderMode = skin and skin.borderMode or "runner",
		borderSpeed = skin and skin.borderSpeed or 1.0,
		glow = c.glow or c.accent,
		accent = c.accent,
		gold = c.gold,
		amber = c.amber,
		liquid = lBot,
		liquidTop = lTop,
		liquidBottom = lBot,
		liquidWave = lWave,
		ctaPulse = ctaPulse,
		ctaSweep = ctaSweep,
		sweep = ctaSweep,
		portal = c.glow or c.accent,
		materialTex = matTex,
		materialPath = S.MEDIA .. matTex,
		materialLayers = skin and skin.materialLayers or nil,
		frameTex = frameTex,
		framePath = S.MEDIA .. frameTex,
		fxSheet = fxSheet,
		fxSheetPath = S.MEDIA .. fxSheet,
		materialAnim = skin and skin.materialAnim or "swirl",
		materialAlpha = skin and skin.materialAlpha or 0.70,
		isLight = skin and skin.isLight or false,
	}
end

function S.MaterialStyle(id)
	local skin = ensure(id or T.activeTheme) or ensure("arcane_plasma")
	local matTex = skin and skin.materialTex or "mat_arcane_plasma"
	local frameTex = skin and skin.frameTex or "frame_arcane_plasma"
	local fxSheet = skin and skin.fxSheet or "fx_arcane_plasma_sheet"
	return {
		tex = matTex,
		path = S.MEDIA .. matTex,
		layers = skin and skin.materialLayers or nil,
		frameTex = frameTex,
		framePath = S.MEDIA .. frameTex,
		fxSheet = fxSheet,
		fxSheetPath = S.MEDIA .. fxSheet,
		anim = skin and skin.materialAnim or "swirl",
		alpha = skin and skin.materialAlpha or 0.70,
		borderMode = skin and skin.borderMode or "runner",
		borderSpeed = skin and skin.borderSpeed or 1.0,
		isLight = skin and skin.isLight or false,
	}
end

function S.Media(name)
	if type(name) ~= "string" then return nil end
	return S.MEDIA .. name
end

T.Skins = S
Mod.S = S
