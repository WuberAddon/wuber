-- Module: Theme.Skins.ColorblindSafe
-- Purpose: Colourblind-Safe living skin definition (Okabe-Ito inspired palette).
-- API: (registers colorblind_safe into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.ColorblindSafe", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "colorblind_safe", build = function() return {
	id = "colorblind_safe",
	name = "Colourblind-Safe",
	desc = "High-contrast blue and gold palette with clear shapes.",
	particleKind = "shapes",
	materialTex = "mat_colorblind_safe",
	materialLayers = {
		{ tex = "layer_colorblind_safe_1", dirU = 0.039,  dirV = 0.021,  scaleU = 1.00, scaleV = 1.00, alpha = 0.34, blend = "ADD" },
		{ tex = "layer_colorblind_safe_2", dirU = -0.051, dirV = 0.033,  scaleU = 1.15, scaleV = 0.90, alpha = 0.26, blend = "ADD" },
		{ tex = "layer_colorblind_safe_3", dirU = 0.033,  dirV = -0.057, scaleU = 0.85, scaleV = 1.10, alpha = 0.24, blend = "BLEND" },
	},
	frameTex = "frame_colorblind_safe",
	fxSheet = "fx_colorblind_safe_sheet",
	materialAnim = "swirl",
	materialAlpha = 0.48,
	borderMode = "runner",
	borderSpeed = 1.00,
	isLight = false,
	hex = {
		bg = "080D14",
		nightTop = "101A26",
		panel = "111B28",
		card = "182638",
		hover = "22354D",
		line = "3A5575",
		text = "FFFFFF",
		ink = "08101A",
		muted = "C4D6EB",
		accent = "56B4E9",
		gold = "E69F00",
		amber = "F0E442",
		red = "FF7101",
		border = "56B4E9",
		glow = "80C8F0",
		particle = "F0E442",
	},
	liquid = {
		top = "80C8F0",
		bottom = "005C99",
		wave = "F0E442",
		ctaPulse = "56B4E9",
		ctaSweep = "FFFFFF",
		cbTop = "80C8F0",
		cbBottom = "005C99",
		cbWave = "F0E442",
		cbCtaPulse = "56B4E9",
		cbCtaSweep = "FFFFFF",
	},
	particles = {
		kind = "shapes",
		mediumCount = 24,
		highCount = 48,
		sizeMin = 12,
		sizeMax = 24,
		alphaMin = 0.48,
		alphaMax = 0.90,
		speedScale = 1.15,
		burstCount = 26,
	},
	cb = {
		accent = "56B4E9",
		amber = "F0E442",
		red = "FF7101",
		glow = "80C8F0",
		particle = "F0E442",
	},
} end }
end
