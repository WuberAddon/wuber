-- Module: Theme.Skins.LiquidGold
-- Purpose: Liquid Gold living skin definition.
-- API: (registers liquid_gold into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.LiquidGold", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "liquid_gold", build = function() return {
	id = "liquid_gold",
	name = "Liquid Gold",
	desc = "Rich bronze-black with shimmering coins.",
	badge = "BALLER",
	particleKind = "coins",
	materialTex = "mat_liquid_gold",
	materialLayers = {
		{ tex = "layer_liquid_gold_1", dirU = 0.057,  dirV = 0.021,  scaleU = 1.00, scaleV = 1.00, alpha = 0.44, blend = "ADD" },
		{ tex = "layer_liquid_gold_2", dirU = -0.039, dirV = 0.051,  scaleU = 1.15, scaleV = 0.95, alpha = 0.34, blend = "ADD" },
		{ tex = "layer_liquid_gold_3", dirU = 0.087,  dirV = -0.033, scaleU = 0.90, scaleV = 1.10, alpha = 0.28, blend = "ADD" },
	},
	frameTex = "frame_liquid_gold",
	fxSheet = "fx_liquid_gold_sheet",
	materialAnim = "slosh",
	materialAlpha = 0.70,
	borderMode = "shine",
	borderSpeed = 1.05,
	isLight = false,
	hex = {
		bg = "0F0C07",
		nightTop = "1E170B",
		panel = "1A140A",
		card = "261E10",
		hover = "352A15",
		line = "4F3E1E",
		text = "FFF7E2",
		ink = "1C1406",
		muted = "CFC09B",
		accent = "F9C53E",
		gold = "FFD866",
		amber = "F59E0B",
		red = "FF6B6B",
		border = "C79A2E",
		glow = "FFE17D",
		particle = "FFD866",
	},
	liquid = {
		top = "FFE87C",
		bottom = "B8760A",
		wave = "FFF6C2",
		ctaPulse = "FFD866",
		ctaSweep = "FFFBE0",
		cbTop = "F7DC6F",
		cbBottom = "9E6B00",
		cbWave = "FCF0B8",
		cbCtaPulse = "F2C14E",
		cbCtaSweep = "FFF8DC",
	},
	particles = {
		kind = "coins",
		mediumCount = 26,
		highCount = 52,
		sizeMin = 12,
		sizeMax = 24,
		alphaMin = 0.48,
		alphaMax = 0.92,
		speedScale = 1.20,
		burstCount = 32,
	},
	cb = {
		accent = "E69F00",
		amber = "F0E442",
		red = "F16A00",
		glow = "F2C14E",
		particle = "F7DC6F",
	},
} end }
end
