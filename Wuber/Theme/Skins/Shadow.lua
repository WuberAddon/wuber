-- Module: Theme.Skins.Shadow
-- Purpose: Shadow living skin definition.
-- API: (registers shadow into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.Shadow", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "shadow", build = function() return {
	id = "shadow",
	name = "Shadow",
	desc = "Deep void violet with drifting wisps.",
	particleKind = "wisps",
	materialTex = "mat_shadow_smoke",
	materialLayers = {
		{ tex = "layer_shadow_1", dirU = 0.039,  dirV = 0.051,  scaleU = 1.00, scaleV = 1.00, alpha = 0.44, blend = "ADD" },
		{ tex = "layer_shadow_2", dirU = -0.057, dirV = 0.033,  scaleU = 1.15, scaleV = 0.90, alpha = 0.36, blend = "ADD" },
		{ tex = "layer_shadow_3", dirU = 0.069,  dirV = -0.021, scaleU = 0.85, scaleV = 1.15, alpha = 0.28, blend = "ADD" },
	},
	frameTex = "frame_shadow",
	fxSheet = "fx_shadow_sheet",
	materialAnim = "smoke_drift",
	materialAlpha = 0.70,
	borderMode = "breathe",
	borderSpeed = 0.80,
	isLight = false,
	hex = {
		bg = "0A0710",
		nightTop = "170F26",
		panel = "140E20",
		card = "1F1630",
		hover = "2C2042",
		line = "3C2D59",
		text = "F3ECFF",
		ink = "140B21",
		muted = "BBABD5",
		accent = "C066FF",
		gold = "F5C242",
		amber = "F59E3D",
		red = "FF5C8A",
		border = "7E4FB8",
		glow = "D896FF",
		particle = "C996FF",
	},
	liquid = {
		top = "D88AFF",
		bottom = "4A1D7A",
		wave = "F0C9FF",
		ctaPulse = "C066FF",
		ctaSweep = "F5E0FF",
		cbTop = "DE9EC2",
		cbBottom = "7A3B5E",
		cbWave = "F2D4E6",
		cbCtaPulse = "CC79A7",
		cbCtaSweep = "FAECF4",
	},
	particles = {
		kind = "wisps",
		mediumCount = 24,
		highCount = 48,
		sizeMin = 14,
		sizeMax = 28,
		alphaMin = 0.38,
		alphaMax = 0.80,
		speedScale = 1.05,
		burstCount = 24,
	},
	cb = {
		accent = "CC79A7",
		amber = "E69F00",
		red = "E76600",
		glow = "DE9EC2",
		particle = "E6B5D1",
	},
} end }
end
