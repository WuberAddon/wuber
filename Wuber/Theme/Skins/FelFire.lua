-- Module: Theme.Skins.FelFire
-- Purpose: Fel Fire living skin definition.
-- API: (registers fel_fire into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.FelFire", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "fel_fire", build = function() return {
	id = "fel_fire",
	name = "Fel Fire",
	desc = "Dark obsidian with rising fel-green embers.",
	particleKind = "embers",
	materialTex = "mat_fel_fire",
	materialLayers = {
		{ tex = "layer_fel_fire_1", dirU = 0.039,  dirV = 0.111, scaleU = 1.00, scaleV = 1.00, alpha = 0.44, blend = "ADD" },
		{ tex = "layer_fel_fire_2", dirU = -0.057, dirV = 0.159, scaleU = 1.10, scaleV = 0.90, alpha = 0.36, blend = "ADD" },
		{ tex = "layer_fel_fire_3", dirU = 0.051,  dirV = 0.213, scaleU = 0.85, scaleV = 1.15, alpha = 0.30, blend = "ADD" },
	},
	frameTex = "frame_fel_fire",
	fxSheet = "fx_fel_fire_sheet",
	materialAnim = "flame_lick",
	materialAlpha = 0.72,
	borderMode = "flicker",
	borderSpeed = 1.45,
	isLight = false,
	hex = {
		bg = "08110D",
		nightTop = "0F2119",
		panel = "11201A",
		card = "182C23",
		hover = "213B2F",
		line = "2E4D3F",
		text = "EBF7F1",
		ink = "0B1712",
		muted = "AACDBD",
		accent = "3CE08E",
		gold = "F9C53E",
		amber = "F9A23E",
		red = "FF6E80",
		border = "39A86C",
		glow = "58F5A6",
		particle = "8BFF5E",
	},
	liquid = {
		top = "8BFF5E",
		bottom = "147A4B",
		wave = "C4FF8A",
		ctaPulse = "58F5A6",
		ctaSweep = "E6FF9E",
		cbTop = "5BD1B2",
		cbBottom = "006B4E",
		cbWave = "A3EAD6",
		cbCtaPulse = "33C69E",
		cbCtaSweep = "DDF7EF",
	},
	particles = {
		kind = "embers",
		mediumCount = 28,
		highCount = 56,
		sizeMin = 11,
		sizeMax = 22,
		alphaMin = 0.50,
		alphaMax = 0.92,
		speedScale = 1.40,
		burstCount = 30,
	},
	cb = {
		accent = "00B584",
		amber = "E69F00",
		red = "FF7609",
		glow = "33C69E",
		particle = "7CE0C3",
	},
} end }
end
